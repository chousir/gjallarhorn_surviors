"""通用 3D 網格正規化與幾何工具（合併自 pilot_fit_head.py 與 pilot_assemble.py）。"""

import math
import pathlib
import sys
from typing import Any

sys.dont_write_bytecode = True

import bmesh  # noqa: E402
import bpy  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Matrix  # noqa: E402

HEAD_REGION_M = 0.21


def shared_body_dir(loaded: dict[str, Any]) -> pathlib.Path:
    """回傳同一 worktree、同一性別共用的基底參考目錄（body_ref / head_ref / body_head_lod0）。"""
    meta = loaded["meta"]
    gender = loaded["recipe"].get("gender", "f")
    return (
        pathlib.Path(meta["art_source"])
        / "_pipeline_work"
        / meta["worktree_name"]
        / "shared"
        / f"body_head_{gender}"
    ).resolve()


def import_one(path: pathlib.Path, name: str) -> bpy.types.Object:
    """匯入單一 GLB 網格、套用世界變換至頂點、清除父子關係與殘留燈光攝影機。"""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(path))
    new = [o for o in bpy.data.objects if o not in before]
    meshes = [o for o in new if o.type == "MESH"]
    if len(meshes) != 1:
        raise SystemExit(f"{path} 應該只有一個網格，找到 {len(meshes)}")
    obj = meshes[0]
    mw = obj.matrix_world.copy()
    obj.parent = None
    obj.data.transform(mw)
    obj.matrix_world = Matrix.Identity(4)
    for o in new:
        if o is not obj:
            bpy.data.objects.remove(o, do_unlink=True)
    obj.name = name
    obj.data.name = name
    return obj


def to_front_minus_y(obj: bpy.types.Object, front: str) -> None:
    angle = {"+x": -90.0, "-x": 90.0, "+y": 180.0, "-y": 0.0}[front]
    if angle != 0.0:
        obj.data.transform(Matrix.Rotation(math.radians(angle), 4, "Z"))


def verts(obj: bpy.types.Object) -> np.ndarray:
    co = np.empty(len(obj.data.vertices) * 3, dtype=np.float64)
    obj.data.vertices.foreach_get("co", co)
    return co.reshape(-1, 3)


def normals(obj: bpy.types.Object) -> np.ndarray:
    n = np.empty(len(obj.data.vertices) * 3, dtype=np.float64)
    obj.data.vertex_normals.foreach_get("vector", n)
    return n.reshape(-1, 3)


def sample(rng: np.random.Generator, arr: np.ndarray, n: int) -> np.ndarray:
    return arr if len(arr) <= n else arr[rng.choice(len(arr), n, replace=False)]


def nearest(src: np.ndarray, dst: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    idx = np.empty(len(src), dtype=np.int64)
    dist = np.empty(len(src))
    for a in range(0, len(src), 200):
        d = ((src[a : a + 200, None, :] - dst[None, :, :]) ** 2).sum(-1)
        j = d.argmin(1)
        idx[a : a + 200] = j
        dist[a : a + 200] = np.sqrt(d[np.arange(len(j)), j])
    return idx, dist


def umeyama(src: np.ndarray, dst: np.ndarray) -> tuple[float, np.ndarray, np.ndarray]:
    mu_s, mu_d = src.mean(0), dst.mean(0)
    s_c, d_c = src - mu_s, dst - mu_d
    cov = d_c.T @ s_c / len(src)
    u, d, vt = np.linalg.svd(cov)
    sgn = np.eye(3)
    if np.linalg.det(u) * np.linalg.det(vt) < 0:
        sgn[2, 2] = -1
    r = u @ sgn @ vt
    var_s = (s_c**2).sum() / len(src)
    s = float(np.trace(np.diag(d) @ sgn) / max(var_s, 1e-12))
    t = mu_d - s * r @ mu_s
    return s, r, t


def to_matrix(s: float, r: np.ndarray, t: np.ndarray) -> Matrix:
    m = Matrix.Identity(4)
    for i in range(3):
        for j in range(3):
            m[i][j] = s * r[i, j]
        m[i][3] = float(t[i])
    return m


def head_max_width(v: np.ndarray, top: float, depth: float) -> float:
    best = 0.0
    for z0 in np.linspace(top - depth, top, 40):
        layer = v[np.abs(v[:, 2] - z0) < depth / 80]
        if len(layer) > 20:
            best = max(best, float(np.ptp(layer[:, 0])))
    return best


def ring_radius(v: np.ndarray, z: float, band: float) -> float:
    layer = v[np.abs(v[:, 2] - z) < band]
    if len(layer) == 0:
        return 0.05
    c = layer[:, :2].mean(0)
    return float(np.median(np.linalg.norm(layer[:, :2] - c, axis=1)))


def body_landmarks(vb: np.ndarray, height: float) -> dict[str, float]:
    top = float(vb[:, 2].max())
    torso = vb[np.abs(vb[:, 0]) < 0.17]
    best = (1e9, 0.62 * height)
    for z in np.arange(0.55 * height, 0.70 * height, 0.005):
        layer = torso[np.abs(torso[:, 2] - z) < 0.003]
        if len(layer) > 50:
            w = float(np.ptp(layer[:, 0]))
            best = min(best, (w, float(z)))
    feet = vb[vb[:, 2] < 0.04 * height]
    return {
        "top": top,
        "neck_mid": top - 0.245 * height / 1.70,
        "waist": best[1],
        "ankle": 0.045 * height,
        "foot_len": float(np.ptp(feet[:, 1])) if len(feet) > 0 else 0.23,
    }


def normalize_body_height(body: bpy.types.Object, height: float) -> float:
    """縮放身體至目標身高、水平置中、腳底歸零於 Z=0。回傳縮放倍率。"""
    vb = verts(body)
    lo, hi = vb.min(0), vb.max(0)
    sb = height / max(float(hi[2] - lo[2]), 1e-6)
    body.data.transform(
        Matrix.Translation((-(lo[0] + hi[0]) / 2 * sb, -(lo[1] + hi[1]) / 2 * sb, -lo[2] * sb))
        @ Matrix.Scale(sb, 4)
    )
    return sb


def cut(obj: bpy.types.Object, z: float, keep_above: bool) -> None:
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    gone = [v for v in bm.verts if (v.co.z < z) == keep_above]
    bmesh.ops.delete(bm, geom=gone, context="VERTS")
    bm.to_mesh(obj.data)
    bm.free()


def pack_all_images() -> None:
    for img in bpy.data.images:
        if img.packed_file is None:
            try:
                img.pack()
            except RuntimeError:
                pass


def append_object(blend_path: pathlib.Path, obj_name: str, new_name: str | None = None) -> bpy.types.Object:
    """從另一個 .blend 檔案附加指定名稱的物件並連結至當前場景；清除連帶引入的重複父節點。"""
    before = set(bpy.data.objects)
    with bpy.data.libraries.load(str(blend_path), link=False) as (data_from, data_to):
        if obj_name not in data_from.objects:
            raise KeyError(f"{blend_path} 中找不到物件 {obj_name}（現有：{list(data_from.objects)}）")
        data_to.objects = [obj_name]
    added = [o for o in bpy.data.objects if o not in before]
    obj = next((o for o in added if o.name == obj_name), None)
    if obj is None:
        obj = next((o for o in added if o.name.startswith(obj_name + ".")), added[0])
    mw = obj.matrix_world.copy()
    if obj.parent in added:
        obj.parent = None
        obj.matrix_world = mw
    for extra in added:
        if extra is not obj:
            bpy.data.objects.remove(extra, do_unlink=True)
    if obj.name not in bpy.context.scene.collection.objects:
        bpy.context.scene.collection.objects.link(obj)
    if new_name:
        obj.name = new_name
    return obj
