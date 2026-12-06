"""獨立遮罩產生器（身體隱藏、頭皮、髮型帽線、服裝染色、眼睛），不重跑烘焙即可獨立重跑。

用法：
    blender --background --factory-startup --python tools/blender/gen_masks.py -- <part_recipe.json>
"""

import colorsys
import json
import math
import pathlib
import shutil
import sys
from typing import Any

sys.dont_write_bytecode = True

import bpy  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Vector  # noqa: E402
from mathutils.bvhtree import BVHTree  # noqa: E402
from mathutils.kdtree import KDTree  # noqa: E402

BLENDER_DIR = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(BLENDER_DIR))
sys.path.insert(0, str(BLENDER_DIR.parent / "pipeline"))

import gen_eyes as ge  # noqa: E402
import normalize as nm  # noqa: E402
import recipe as pr  # noqa: E402
import secondary_bones as sb  # noqa: E402

MASK_RES = 512
SCALP_MASK_RES = 1024
HIDE_EXPOSED_M = 0.10
HIDE_DENOISE_M = 0.01
MASK_BLEED_PX = 2
SCALP_DEFAULT_INSET_M = 0.013
SCALP_DEFAULT_FADE_M = 0.004


def log(msg: str) -> None:
    print(f"[gen_masks] {msg}", flush=True)


def _save_mask_float(grid: np.ndarray, path: pathlib.Path) -> None:
    """將 (H, W) 值域 0～1 的浮點遮罩存為灰階 PNG（第 0 列在上方）。"""
    path.parent.mkdir(parents=True, exist_ok=True)
    h, w = grid.shape
    img = bpy.data.images.new(path.stem, w, h, alpha=False)
    img.colorspace_settings.name = "Non-Color"
    px = np.zeros((h, w, 4), np.float32)
    vals = np.clip(grid[::-1], 0.0, 1.0)
    px[..., 0] = vals
    px[..., 1] = vals
    px[..., 2] = vals
    px[..., 3] = 1.0
    img.pixels.foreach_set(px.ravel())
    img.filepath_raw = str(path.resolve())
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)


def _bleed_bool(grid: np.ndarray, covered: np.ndarray, px: int) -> np.ndarray:
    g = grid.copy()
    filled = covered.copy()
    for _ in range(px):
        grown = np.zeros_like(g)
        reach = np.zeros_like(filled)
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            grown |= np.roll(g, (dy, dx), axis=(0, 1))
            reach |= np.roll(filled, (dy, dx), axis=(0, 1))
        new = reach & ~filled
        g[new] = grown[new]
        filled |= new
    return g


def _bleed_float(grid: np.ndarray, covered: np.ndarray, px: int) -> np.ndarray:
    g = grid.copy()
    filled = covered.copy()
    for _ in range(px):
        acc = np.zeros_like(g)
        cnt = np.zeros_like(g)
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            nb_f = np.roll(filled, (dy, dx), axis=(0, 1))
            acc += np.where(nb_f, np.roll(g, (dy, dx), axis=(0, 1)), 0.0)
            cnt += nb_f.astype(np.float32)
        new = (cnt > 0) & ~filled
        g[new] = acc[new] / np.maximum(cnt[new], 1.0)
        filled |= new
    return g


def _texel_samples(mesh_obj: bpy.types.Object, res: int = MASK_RES) -> tuple[np.ndarray, np.ndarray, np.ndarray, np.ndarray]:
    me = mesh_obj.data
    me.calc_loop_triangles()
    uv = me.uv_layers.active.data
    co = np.array([tuple(mesh_obj.matrix_world @ v.co) for v in me.vertices])
    nrm = np.array([tuple(v.normal) for v in me.vertices])
    rows, cols, pos, nor = [], [], [], []
    for tri in me.loop_triangles:
        pts = np.array([(uv[li].uv[0] * res, (1.0 - uv[li].uv[1]) * res) for li in tri.loops])
        x0, y0 = np.maximum(np.floor(pts.min(0)).astype(int), 0)
        x1, y1 = np.minimum(np.ceil(pts.max(0)).astype(int), res - 1)
        if x1 < x0 or y1 < y0:
            continue
        xs, ys = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
        (ax, ay), (bx, by), (cx, cy) = pts
        det = (by - cy) * (ax - cx) + (cx - bx) * (ay - cy)
        if abs(det) < 1e-12:
            continue
        l1 = ((by - cy) * (xs - cx) + (cx - bx) * (ys - cy)) / det
        l2 = ((cy - ay) * (xs - cx) + (ax - cx) * (ys - cy)) / det
        l3 = 1.0 - l1 - l2
        inside = (l1 >= -0.02) & (l2 >= -0.02) & (l3 >= -0.02)
        if not inside.any():
            continue
        lam = np.stack([l1[inside], l2[inside], l3[inside]], 1)
        vi = list(tri.vertices)
        rows.append((ys[inside] - 0.5).astype(int))
        cols.append((xs[inside] - 0.5).astype(int))
        pos.append(lam @ co[vi])
        n = lam @ nrm[vi]
        nor.append(n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9))
    return np.concatenate(rows), np.concatenate(cols), np.concatenate(pos), np.concatenate(nor)


def build_body_hide_mask(
    body: bpy.types.Object,
    garment: bpy.types.Object,
    out_path: pathlib.Path,
    out_m: float = 0.025,
    in_m: float = 0.045,
    opening_m: float = 0.015,
) -> dict[str, Any]:
    rows, cols, pos, nor = _texel_samples(body, MASK_RES)
    dg = bpy.context.evaluated_depsgraph_get()
    tree = BVHTree.FromObject(garment, dg)
    n = len(pos)
    hid = np.zeros(n, bool)
    exposed = np.zeros(n, bool)
    for i in range(n):
        p, d = Vector(pos[i]), Vector(nor[i])
        if tree.ray_cast(p, d, out_m)[0] is not None or tree.ray_cast(p, -d, in_m)[0] is not None:
            hid[i] = True
        elif tree.ray_cast(p, d, HIDE_EXPOSED_M)[0] is None:
            exposed[i] = True
    spared = np.zeros(n, bool)
    idx = np.flatnonzero(exposed)
    if len(idx):
        kd = KDTree(len(idx))
        for k, i in enumerate(idx):
            kd.insert(Vector(pos[i]), k)
        kd.balance()
        for i in np.flatnonzero(hid):
            if kd.find(Vector(pos[i]))[2] < opening_m:
                hid[i] = False
                spared[i] = True
    kd_all = KDTree(n)
    for i, p in enumerate(pos):
        kd_all.insert(Vector(p), i)
    kd_all.balance()
    for i in np.flatnonzero(~hid & ~spared & ~exposed):
        near = [k for _, k, _ in kd_all.find_range(Vector(pos[i]), HIDE_DENOISE_M)]
        if len(near) >= 4 and hid[near].mean() >= 0.5:
            hid[i] = True
    grid = np.zeros((MASK_RES, MASK_RES), bool)
    grid[rows[hid], cols[hid]] = True
    covered = np.zeros((MASK_RES, MASK_RES), bool)
    covered[rows, cols] = True
    grid = _bleed_bool(grid, covered, MASK_BLEED_PX)
    _save_mask_float(grid.astype(np.float32), out_path)
    return {"texels_pct": round(float(hid.sum()) / max(n, 1) * 100.0, 2), "file": out_path.name}


def _neighbors(me: bpy.types.Mesh) -> list[list[int]]:
    nbr: list[list[int]] = [[] for _ in range(len(me.vertices))]
    for e in me.edges:
        a, b = e.vertices
        nbr[a].append(b)
        nbr[b].append(a)
    return nbr


def _close_on_mesh(me: bpy.types.Mesh, hit: np.ndarray, rings: int) -> np.ndarray:
    nbr = _neighbors(me)

    def grow(m: np.ndarray) -> np.ndarray:
        out = m.copy()
        for i in np.flatnonzero(m):
            out[nbr[i]] = True
        return out

    m = hit.copy()
    for _ in range(rings):
        m = grow(m)
    for _ in range(rings):
        m = ~grow(~m)
    return m | hit


def _raster_tri(grid: np.ndarray, pts: np.ndarray) -> None:
    x0, y0 = np.maximum(np.floor(pts.min(0)).astype(int), 0)
    x1, y1 = np.minimum(np.ceil(pts.max(0)).astype(int), grid.shape[0] - 1)
    if x1 < x0 or y1 < y0:
        return
    xs, ys = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
    (ax, ay), (bx, by), (cx, cy) = pts
    det = (by - cy) * (ax - cx) + (cx - bx) * (ay - cy)
    if abs(det) < 1e-12:
        return
    l1 = ((by - cy) * (xs - cx) + (cx - bx) * (ys - cy)) / det
    l2 = ((cy - ay) * (xs - cx) + (ax - cx) * (ys - cy)) / det
    inside = (l1 >= -0.02) & (l2 >= -0.02) & (1.0 - l1 - l2 >= -0.02)
    grid[y0 : y1 + 1, x0 : x1 + 1] |= inside


def _scalp_view_dirs() -> tuple[list[Vector], list[Vector]]:
    """產生正面／斜側面與後方／上方多視角遮蔽檢查射線方向（Blender 世界座標：-Y 朝前，+Z 朝上）。"""
    front_dirs: list[Vector] = []
    for yaw_deg in (-90, -75, -60, -45, -30, -15, 0, 15, 30, 45, 60, 75, 90):
        yr = math.radians(yaw_deg)
        for el_deg in (-35, -15, 0, 15, 35):
            er = math.radians(el_deg)
            ce = math.cos(er)
            front_dirs.append(Vector((math.sin(yr) * ce, -math.cos(yr) * ce, math.sin(er))).normalized())
    other_dirs: list[Vector] = []
    for yaw_deg in (-160, -135, -110, 110, 135, 160, 180):
        yr = math.radians(yaw_deg)
        for el_deg in (-45, -20, 0, 25, 55):
            er = math.radians(el_deg)
            ce = math.cos(er)
            other_dirs.append(Vector((math.sin(yr) * ce, -math.cos(yr) * ce, math.sin(er))).normalized())
    other_dirs.append(Vector((0.0, 0.0, 1.0)))
    return front_dirs, other_dirs


def _keep_exterior_exposed(pos: np.ndarray, occ: np.ndarray, voxel_m: float = 0.005, min_ext_texels: int = 500) -> np.ndarray:
    """以 3D 體素連通分量濾除被髮冠完全包圍的極小分線針孔，僅保留與臉／額／頸相連的真實外部裸露皮膚。"""
    exp_idx = np.flatnonzero(~occ)
    if len(exp_idx) == 0:
        return occ
    keys = np.floor(pos[exp_idx] / voxel_m).astype(np.int32)
    vox_to_indices: dict[tuple[int, int, int], list[int]] = {}
    for local_i, k in enumerate(keys):
        kt = (int(k[0]), int(k[1]), int(k[2]))
        vox_to_indices.setdefault(kt, []).append(int(exp_idx[local_i]))
    visited: set[tuple[int, int, int]] = set()
    offsets = [
        (dx, dy, dz)
        for dx in (-1, 0, 1)
        for dy in (-1, 0, 1)
        for dz in (-1, 0, 1)
        if not (dx == 0 and dy == 0 and dz == 0)
    ]
    out_occ = occ.copy()
    for start in vox_to_indices:
        if start in visited:
            continue
        stack = [start]
        visited.add(start)
        comp_indices: list[int] = []
        while stack:
            cx, cy, cz = stack.pop()
            comp_indices.extend(vox_to_indices[(cx, cy, cz)])
            for dx, dy, dz in offsets:
                nb = (cx + dx, cy + dy, cz + dz)
                if nb in vox_to_indices and nb not in visited:
                    visited.add(nb)
                    stack.append(nb)
        # 僅填回完全被髮殼四面圍住、不連通於外部膚面的微針孔（遠小於任何真實裸露膚區）
        if len(comp_indices) < min_ext_texels:
            out_occ[comp_indices] = True
    return out_occ


def build_scalp_mask(
    body: bpy.types.Object,
    hair: bpy.types.Object,
    out_path: pathlib.Path,
    out_m: float = 0.028,
    close_rings: int = 0,
    face_trim_m: float = 0.035,
    inset_m: float = SCALP_DEFAULT_INSET_M,
    fade_m: float = SCALP_DEFAULT_FADE_M,
    res: int = SCALP_MASK_RES,
) -> dict[str, Any]:
    """以逐 texel 多視角完全遮蔽判定＋實際髮際線 3D 安全內縮（10～15 mm）產生頭皮暗色遮罩。

    不使用 Y/Z 高度切線，也不做整面三角形光柵化或向外擴張模糊，避免額頭裸露皮膚滲色或鋸齒黑邊。
    """
    del close_rings, face_trim_m
    me_h = hair.data
    me_h.calc_loop_triangles()
    mw_h = hair.matrix_world
    h_verts = [mw_h @ v.co for v in me_h.vertices]
    h_co = np.array([tuple(v) for v in h_verts], dtype=np.float32)
    htree = BVHTree.FromPolygons(h_verts, [tuple(t.vertices) for t in me_h.loop_triangles])

    # 以髮型 3D 包圍盒加安全外框限縮射線樣本範圍，同時對全 UV 島建立 covered 供島外 bleed 防接縫掉值
    b_min = h_co.min(0) - 0.08
    b_max = h_co.max(0) + 0.08

    me = body.data
    me.calc_loop_triangles()
    uv = me.uv_layers.active.data
    mw = body.matrix_world
    nmw = mw.to_3x3().inverted_safe().transposed()
    co = np.array([tuple(mw @ v.co) for v in me.vertices], dtype=np.float32)
    nrm = np.array([tuple((nmw @ v.normal).normalized()) for v in me.vertices], dtype=np.float32)

    covered = np.zeros((res, res), bool)
    rows_l: list[np.ndarray] = []
    cols_l: list[np.ndarray] = []
    pos_l: list[np.ndarray] = []
    nor_l: list[np.ndarray] = []
    for tri in me.loop_triangles:
        pts = np.array([(uv[li].uv[0] * res, (1.0 - uv[li].uv[1]) * res) for li in tri.loops])
        x0, y0 = np.maximum(np.floor(pts.min(0)).astype(int), 0)
        x1, y1 = np.minimum(np.ceil(pts.max(0)).astype(int), res - 1)
        if x1 < x0 or y1 < y0:
            continue
        xs, ys = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
        (ax, ay), (bx, by), (cx, cy) = pts
        det = (by - cy) * (ax - cx) + (cx - bx) * (ay - cy)
        if abs(det) < 1e-12:
            continue
        l1 = ((by - cy) * (xs - cx) + (cx - bx) * (ys - cy)) / det
        l2 = ((cy - ay) * (xs - cx) + (ax - cx) * (ys - cy)) / det
        l3 = 1.0 - l1 - l2
        inside = (l1 >= -0.02) & (l2 >= -0.02) & (l3 >= -0.02)
        if not inside.any():
            continue
        r_idx = (ys[inside] - 0.5).astype(int)
        c_idx = (xs[inside] - 0.5).astype(int)
        covered[r_idx, c_idx] = True
        vi = list(tri.vertices)
        tc = co[vi]
        if (tc.max(0) < b_min).any() or (tc.min(0) > b_max).any():
            continue
        lam = np.stack([l1[inside], l2[inside], l3[inside]], 1)
        rows_l.append(r_idx)
        cols_l.append(c_idx)
        pos_l.append(lam @ tc)
        nn = lam @ nrm[vi]
        nor_l.append(nn / np.maximum(np.linalg.norm(nn, axis=1, keepdims=True), 1e-9))

    if not rows_l:
        _save_mask_float(np.zeros((res, res), np.float32), out_path)
        return {"texels_pct": 0.0, "inset_mm": round(inset_m * 1000.0, 2), "res": res, "file": out_path.name}

    rows = np.concatenate(rows_l)
    cols = np.concatenate(cols_l)
    pos = np.concatenate(pos_l)
    nor = np.concatenate(nor_l)

    front_dirs, other_dirs = _scalp_view_dirs()
    n = len(pos)
    occ = np.zeros(n, bool)
    for i in range(n):
        p = Vector(pos[i])
        nv = Vector(nor[i])
        # 射線起點微內縮 0.2mm，避免切齊髮縫溝槽的微米級接觸點跨出髮殼外造成誤判
        pv = p - nv * 0.0002
        # 先確認正上方／外法線近距內確有髮殼緊貼覆蓋，再驗證所有正面、斜側面與周圍視角皆完全遮蔽
        if htree.ray_cast(pv, nv, out_m)[0] is None:
            continue
        is_occ = True
        for vd in front_dirs:
            if nv.dot(vd) > 0.02 and htree.ray_cast(pv, vd, 0.35)[0] is None:
                is_occ = False
                break
        if not is_occ:
            continue
        for vd in other_dirs:
            if nv.dot(vd) > 0.08 and htree.ray_cast(pv, vd, 0.35)[0] is None:
                is_occ = False
                break
        occ[i] = is_occ

    # 僅以連通於外部臉／額／頸的真實裸露皮膚作為髮際線邊界，不讓髮縫內部極微針孔反向挖空頭頂
    occ = _keep_exterior_exposed(pos, occ)

    exp_idx = np.flatnonzero(~occ)
    occ_idx = np.flatnonzero(occ)
    vals = np.zeros(n, np.float32)
    min_inset_mm = 0.0
    if len(occ_idx) and len(exp_idx):
        kd = KDTree(len(exp_idx))
        for k, idx_e in enumerate(exp_idx):
            kd.insert(Vector(pos[idx_e]), k)
        kd.balance()
        dists = np.array([kd.find(Vector(pos[idx_o]))[2] for idx_o in occ_idx], dtype=np.float32)
        t = np.clip((dists - inset_m) / max(fade_m, 1e-4), 0.0, 1.0)
        smooth = t * t * (3.0 - 2.0 * t)
        vals[occ_idx] = np.where(dists >= inset_m, smooth, 0.0)
        kept_d = dists[vals[occ_idx] > 0.0]
        if len(kept_d):
            min_inset_mm = float(kept_d.min()) * 1000.0

    # 採嚴格保守取最小（任一樣本落於裸露區或安全內縮帶內，該 texel 即強制為 0.0），絕不向外滲色
    grid = np.ones((res, res), np.float32)
    touched = np.zeros((res, res), bool)
    touched[rows, cols] = True
    np.minimum.at(grid, (rows, cols), vals)
    grid = np.where(touched, grid, 0.0)
    # 僅往 UV 島外空白背景外擴 2px（防 UV 縫雙線性採樣掉值），絕不改動島內已覆蓋皮膚像素
    grid = _bleed_float(grid, covered, MASK_BLEED_PX)
    _save_mask_float(grid, out_path)
    masked_cnt = int((vals > 0.0).sum())
    return {
        "texels_pct": round(masked_cnt / max(n, 1) * 100.0, 2),
        "masked_texels": masked_cnt,
        "fully_occluded_texels": int(len(occ_idx)),
        "inset_mm": round(inset_m * 1000.0, 2),
        "fade_mm": round(fade_m * 1000.0, 2),
        "min_inset_mm": round(min_inset_mm, 2),
        "res": res,
        "file": out_path.name,
    }


def build_cap_line_mask(
    body: bpy.types.Object,
    hair: bpy.types.Object,
    out_path: pathlib.Path,
    hat_line_below_head_top_m: float = 0.095,
    forehead_offset_m: float = 0.085,
    back_drop_m: float = 0.125,
    soft_band_m: float = 0.012,
) -> dict[str, Any]:
    """在髮型 UV 上計算帽線遮罩（白 = 帽線以上頭冠，戴帽時隱藏；黑 = 帽簷下垂落保留）。"""
    head_co = np.array([tuple(body.matrix_world @ v.co) for v in body.data.vertices])
    top_z = float(head_co[:, 2].max())
    head_band = head_co[head_co[:, 2] > top_z - 0.16]
    y_front = float(np.percentile(head_band[:, 1], 5))
    y_back = float(np.percentile(head_band[:, 1], 95))
    y_mid = (y_front + y_back) * 0.5

    rows, cols, pos, _ = _texel_samples(hair, MASK_RES)
    y = pos[:, 1]
    z = pos[:, 2]
    # 分段線性內插帽線高度：前額（-Y）→ 耳朵中段 → 後腦勺（+Y）
    z_front = top_z - forehead_offset_m
    z_mid = top_z - hat_line_below_head_top_m
    z_back = top_z - back_drop_m
    t_front = np.clip((y - y_front) / max(y_mid - y_front, 1e-4), 0.0, 1.0)
    t_back = np.clip((y - y_mid) / max(y_back - y_mid, 1e-4), 0.0, 1.0)
    z_line = np.where(y <= y_mid, z_front + (z_mid - z_front) * t_front, z_mid + (z_back - z_mid) * t_back)

    half = max(soft_band_m * 0.5, 1e-4)
    val = np.clip((z - (z_line - half)) / (2.0 * half), 0.0, 1.0)

    grid = np.zeros((MASK_RES, MASK_RES), np.float32)
    covered = np.zeros((MASK_RES, MASK_RES), bool)
    grid[rows, cols] = np.maximum(grid[rows, cols], val)
    covered[rows, cols] = True
    grid = _bleed_float(grid, covered, MASK_BLEED_PX)
    _save_mask_float(grid, out_path)
    return {
        "crown_pct": round(float((val > 0.5).mean() * 100.0), 2),
        "z_line_range_m": [round(z_back, 4), round(z_front, 4)],
        "file": out_path.name,
    }


def build_dye_mask(
    color_png: pathlib.Path,
    out_path: pathlib.Path,
    source_hex: str = "#3f6fa8",
    hue_tol_deg: float = 28.0,
) -> dict[str, Any]:
    """從烘焙好的 BaseColor 貼圖萃取目標色相區間的可染色布料遮罩（512²）。"""
    hx = source_hex.lstrip("#")
    tr, tg, tb = (int(hx[i : i + 2], 16) / 255.0 for i in (0, 2, 4))
    target_h = colorsys.rgb_to_hsv(tr, tg, tb)[0] * 360.0

    img = bpy.data.images.load(str(color_png.resolve()))
    w, h = img.size
    px = np.empty(w * h * 4, np.float32)
    img.pixels.foreach_get(px)
    bpy.data.images.remove(img)
    rgb = px.reshape(h, w, 4)[::-1, :, :3]
    # 下採樣至 MASK_RES
    ys = np.arange(MASK_RES) * h // MASK_RES
    xs = np.arange(MASK_RES) * w // MASK_RES
    sub = rgb[np.ix_(ys, xs)]

    r, g, b = sub[..., 0], sub[..., 1], sub[..., 2]
    mx = np.maximum(np.maximum(r, g), b)
    mn = np.minimum(np.minimum(r, g), b)
    delta = mx - mn
    sat = np.where(mx > 1e-6, delta / np.maximum(mx, 1e-6), 0.0)
    hue = np.zeros_like(mx)
    nz = delta > 1e-6
    r_max = nz & (mx == r)
    g_max = nz & (mx == g) & ~r_max
    b_max = nz & ~r_max & ~g_max
    hue[r_max] = (60.0 * (((g[r_max] - b[r_max]) / delta[r_max]) % 6.0))
    hue[g_max] = 60.0 * (((b[g_max] - r[g_max]) / delta[g_max]) + 2.0)
    hue[b_max] = 60.0 * (((r[b_max] - g[b_max]) / delta[b_max]) + 4.0)

    dh = np.abs((hue - target_h + 180.0) % 360.0 - 180.0)
    inner = hue_tol_deg * 0.75
    outer = hue_tol_deg * 1.15
    hue_w = np.clip((outer - dh) / max(outer - inner, 1e-4), 0.0, 1.0)
    sv_ok = np.clip((sat - 0.15) / 0.10, 0.0, 1.0) * np.clip((mx - 0.08) / 0.08, 0.0, 1.0)
    mask = (hue_w * sv_ok).astype(np.float32)
    _save_mask_float(mask, out_path)
    return {
        "source_hex": source_hex,
        "target_hue_deg": round(target_h, 1),
        "dyeable_pct": round(float((mask > 0.5).mean() * 100.0), 2),
        "file": out_path.name,
    }


def main() -> int:
    argv = sys.argv[sys.argv.index("--") + 1 :]
    recipe_path = pathlib.Path(argv[0]).resolve()
    art_override = argv[2] if len(argv) >= 3 and argv[1] == "--art-source" else None
    loaded = pr.load_recipe(recipe_path, art_source_override=art_override)
    rec = loaded["recipe"]
    work = pathlib.Path(loaded["meta"]["work_dir"])
    shared_dir = nm.shared_body_dir(loaded)

    rid = rec["id"]
    slot = rec["slot"]
    gender = rec.get("gender", "f")
    masks_cfg = rec.get("masks", {})

    masks_dir = work / "masks"
    masks_dir.mkdir(parents=True, exist_ok=True)
    report: dict[str, Any] = {"id": rid, "slot": slot, "generated": {}}

    bpy.ops.wm.read_factory_settings(use_empty=True)
    body_lod_blend = shared_dir / "body_head_lod0.blend"

    if masks_cfg.get("eyes_mask", {}).get("enabled"):
        body = nm.append_object(body_lod_blend, "body_head_lod0", "body_head_lod0")
        albedo_png = shared_dir / "body_head_color.png"
        out_png = masks_dir / f"body_head_{gender}_mask_eyes.png"
        out_json = masks_dir / f"body_head_{gender}_eyes.json"
        report["generated"]["eyes"] = ge.generate_eyes_mask(body, albedo_png, out_png, out_json=out_json)
        shutil.copyfile(out_png, shared_dir / out_png.name)
        shutil.copyfile(out_json, shared_dir / out_json.name)

    needs_part_mesh = any(
        masks_cfg.get(k, {}).get("enabled") for k in ("body_hide_mask", "scalp_mask", "cap_line_mask")
    )
    if needs_part_mesh:
        body = nm.append_object(body_lod_blend, "body_head_lod0", "body_head_lod0")
        part_obj = nm.append_object(work / "lod" / f"{rid}_lod0.blend", f"{rid}_lod0", f"{rid}_lod0")

        hide_cfg = masks_cfg.get("body_hide_mask", {})
        if hide_cfg.get("enabled"):
            report["generated"]["hide"] = build_body_hide_mask(
                body,
                part_obj,
                masks_dir / f"{rid}_mask_hide.png",
                out_m=float(hide_cfg.get("out_m", 0.025)),
                in_m=float(hide_cfg.get("in_m", 0.045)),
                opening_m=float(hide_cfg.get("opening_m", 0.015)),
            )

        scalp_cfg = masks_cfg.get("scalp_mask", {})
        if scalp_cfg.get("enabled"):
            # 優先使用實際匯出（含頭皮內縮）的 body_head_skinned.blend 計算遮蔽，冷啟動則以記憶體複本內縮同步對齊
            body_skinned_blend = shared_dir / "body_head_skinned.blend"
            if body_skinned_blend.is_file():
                body_scalp = nm.append_object(body_skinned_blend, "body_head", "body_head_scalp_ref")
            else:
                body_scalp = body.copy()
                body_scalp.data = body.data.copy()
                bpy.context.collection.objects.link(body_scalp)
                sb.recess_scalp_under_hairline(body_scalp, depth_m=0.0040, smooth_rings=4)
            report["generated"]["scalp"] = build_scalp_mask(
                body_scalp,
                part_obj,
                masks_dir / f"{rid}_mask_scalp.png",
                out_m=float(scalp_cfg.get("out_m", 0.028)),
                close_rings=int(scalp_cfg.get("close_rings", 0)),
                face_trim_m=float(scalp_cfg.get("face_trim_m", 0.035)),
                inset_m=float(scalp_cfg.get("inset_m", SCALP_DEFAULT_INSET_M)),
                fade_m=float(scalp_cfg.get("fade_m", SCALP_DEFAULT_FADE_M)),
                res=int(scalp_cfg.get("res", SCALP_MASK_RES)),
            )
            bpy.data.objects.remove(body_scalp, do_unlink=True)

        cap_cfg = masks_cfg.get("cap_line_mask", {})
        if cap_cfg.get("enabled"):
            report["generated"]["cap_line"] = build_cap_line_mask(
                body,
                part_obj,
                masks_dir / f"{rid}_mask_cap.png",
                hat_line_below_head_top_m=float(cap_cfg.get("hat_line_below_head_top_m", 0.095)),
                forehead_offset_m=float(cap_cfg.get("forehead_offset_m", 0.085)),
                back_drop_m=float(cap_cfg.get("back_drop_m", 0.125)),
                soft_band_m=float(cap_cfg.get("soft_band_m", 0.012)),
            )

    dye_cfg = masks_cfg.get("dye_mask", {})
    if dye_cfg.get("enabled"):
        color_png = work / "lod" / f"{rid}_color.png"
        if color_png.is_file():
            report["generated"]["dye"] = build_dye_mask(
                color_png,
                masks_dir / f"{rid}_mask_dye.png",
                source_hex=str(dye_cfg.get("source_hex", "#3f6fa8")),
                hue_tol_deg=float(dye_cfg.get("hue_tol_deg", 28.0)),
            )

    done_path = masks_dir / f"{rid}_masks_done.json"
    done_path.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    log(f"{rid} 完成：{list(report['generated'].keys())}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
