"""角色試作：從身體的 BaseColor 找出畫在臉上的眼睛，做一張眼睛遮罩（身體 UV）給 character_body.gdshader。

Tripo 的頭沒有眼球幾何，眼睛是畫在臉上的：沒有濕潤的反光、沒有眼皮的陰影、眼白太亮、不會眨眼，
看起來空洞（2026-11-29 使用者：「眼神表情空洞不自然」）。這張遮罩讓 shader 補上這些：
    R = 眼睛的範圍（橢圓，邊緣柔和）
    G = 眼睛裡的上下位置（0 = 上緣，1 = 下緣）：上眼皮的陰影、眨眼從上往下蓋
    B = 眼睛裡的左右位置（0 = 角色的右邊，1 = 左邊）：眼神光的位置

用法：
    blender --background --factory-startup --python tools/blender/pilot_eyes.py -- <設定.json>

設定：
    {"blend": ".../skin_v1/skinned.blend",      # 有 body_head_lod0 的檔案（靜止姿勢）
     "albedo": ".../lod_v1/body_head_color.png",
     "out": ".../lod_v1/mask_eyes.png",          # pilot_export 會把 lod_dir 的 mask_*.png 一起帶走
     "size": 2048}                               # 可省略：遮罩邊長（和 BaseColor 相同）

步驟：
1. 取臉的正面、眼睛高度一帶（頭頂骨往下 7～14 cm）的三角形，逐一在 UV 上光柵化：每個貼圖像素算出 3D 位置與顏色。
2. 眼白（亮、低彩度）的像素依左右分成兩群，各取 3%～97% 的範圍當作眼睛的橢圓（加 15%；虹膜在眼白之間，自然包進來）。
   不用虹膜的顏色：皮膚的彩度和虹膜差不多，會把整個眼窩算進來（第一次試做半徑 3 cm）。
3. 依 3D 位置寫 R、G、B，往外長 4 個像素蓋住 UV 接縫；另存一張疊在 BaseColor 上的檢查圖（check_<out>.png）與報告（<out>.json：
   眼睛的中心與半徑、eyelid_color = 眼睛外圈皮膚的平均色（眨眼時蓋上的眼皮）、aspect = 眼睛的寬高比）。
"""

import json
import pathlib
import sys

sys.dont_write_bytecode = True  # 不在 tools/ 留下 __pycache__（檔名閘門會擋）

import bpy  # noqa: E402
import numpy as np  # noqa: E402

BODY = "body_head_lod0"
HEAD_TOP_BONE = "mixamorig:HeadTop_End"
BAND_BELOW_TOP_M = (0.07, 0.14)
FRONT_Y_MAX = -0.03  # Blender 的正面是 -Y
SCLERA_V_MIN = 0.70
SCLERA_S_MAX = 0.22
GROW = 1.15
EDGE = 0.25  # 橢圓外緣的柔和寬度（相對半徑）
DILATE_PX = 4  # 遮罩往外長幾個像素：UV 接縫上的空隙在線性取樣時會混進 0，閉眼時看得到細線


def log(msg: str) -> None:
    print(f"[pilot_eyes] {msg}", flush=True)


def load_rgb(path: str) -> np.ndarray:
    img = bpy.data.images.load(str(pathlib.Path(path).resolve()))
    w, h = img.size
    px = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)[:, :, :3]
    return px  # 列 0 = 貼圖底部（Blender 的像素順序）


def hsv(rgb: np.ndarray):
    mx = rgb.max(axis=-1)
    mn = rgb.min(axis=-1)
    s = np.where(mx > 1e-6, (mx - mn) / np.maximum(mx, 1e-6), 0.0)
    return s, mx


def rasterize(tris_uv, tris_xyz, size: int):
    """每個三角形在 UV 上的像素：回傳 (列, 欄, 3D 位置) 陣列。"""
    rows, cols, pos = [], [], []
    for uv, xyz in zip(tris_uv, tris_xyz):
        p = uv * size
        x0, y0 = np.floor(p.min(axis=0)).astype(int)
        x1, y1 = np.ceil(p.max(axis=0)).astype(int)
        xs, ys = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1))
        pts = np.stack([xs.ravel() + 0.5, ys.ravel() + 0.5], axis=1)
        a, b, c = p
        m = np.array([[b[0] - a[0], c[0] - a[0]], [b[1] - a[1], c[1] - a[1]]])
        if abs(np.linalg.det(m)) < 1e-9:
            continue
        lam = np.linalg.solve(m, (pts - a).T).T
        w = np.stack([1 - lam[:, 0] - lam[:, 1], lam[:, 0], lam[:, 1]], axis=1)
        inside = (w >= -1e-4).all(axis=1)
        if not inside.any():
            continue
        w = w[inside]
        q = pts[inside] - 0.5
        rows.append(q[:, 1].astype(int))
        cols.append(q[:, 0].astype(int))
        pos.append(w @ xyz)
    return np.concatenate(rows), np.concatenate(cols), np.concatenate(pos)


def dilate(mask: np.ndarray, steps: int) -> np.ndarray:
    """空的像素拿上下左右鄰居中 R 最大的那個值（三個通道一起），重複 steps 次。"""
    for _ in range(steps):
        best = mask.copy()
        for axis, shift in ((0, 1), (0, -1), (1, 1), (1, -1)):
            moved = np.roll(mask, shift, axis=axis)
            take = (mask[:, :, 0] == 0) & (moved[:, :, 0] > best[:, :, 0])
            best[take] = moved[take]
        mask = best
    return mask


def main() -> int:
    cfg = json.loads(pathlib.Path(sys.argv[sys.argv.index("--") + 1]).read_text(encoding="utf-8"))
    bpy.ops.wm.open_mainfile(filepath=str(pathlib.Path(cfg["blend"]).resolve()))
    body = bpy.data.objects[BODY]
    rig = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    top_z = (rig.matrix_world @ rig.data.bones[HEAD_TOP_BONE].head_local).z
    z_lo, z_hi = top_z - BAND_BELOW_TOP_M[1], top_z - BAND_BELOW_TOP_M[0]
    albedo = load_rgb(cfg["albedo"])
    size = int(cfg.get("size", albedo.shape[0]))
    mw = body.matrix_world
    co = np.array([tuple(mw @ v.co) for v in body.data.vertices])
    uv_layer = body.data.uv_layers.active.data
    body.data.calc_loop_triangles()
    tris_uv, tris_xyz = [], []
    for t in body.data.loop_triangles:
        xyz = co[list(t.vertices)]
        if not ((xyz[:, 2] > z_lo).all() and (xyz[:, 2] < z_hi).all() and (xyz[:, 1] < FRONT_Y_MAX).all()):
            continue
        tris_uv.append(np.array([tuple(uv_layer[li].uv) for li in t.loops]))
        tris_xyz.append(xyz)
    rows, cols, pos = rasterize(tris_uv, tris_xyz, size)
    ok = (rows >= 0) & (rows < size) & (cols >= 0) & (cols < size)
    rows, cols, pos = rows[ok], cols[ok], pos[ok]
    scale = albedo.shape[0] / size
    color = albedo[(rows * scale).astype(int), (cols * scale).astype(int)]
    sat, val = hsv(color)
    eye_px = (val > SCLERA_V_MIN) & (sat < SCLERA_S_MAX)
    # 臉中線附近（鼻樑）與太外側（太陽穴）不算
    eye_px &= (np.abs(pos[:, 0]) > 0.012) & (np.abs(pos[:, 0]) < 0.07)
    log(f"眼白候選 {int(eye_px.sum())} 個像素（臉部範圍 {len(pos)}）")
    mask = np.zeros((size, size, 3), dtype=np.float32)
    report = {"band_z": [round(z_lo, 3), round(z_hi, 3)], "eyes": {}}
    for side, sel in (("right", pos[:, 0] < 0), ("left", pos[:, 0] > 0)):
        cand = pos[eye_px & sel]
        if len(cand) < 50:
            log(f"{side}：找不到眼睛（{len(cand)} 個像素）")
            return 1
        x0, x1 = np.percentile(cand[:, 0], [3, 97])
        z0, z1 = np.percentile(cand[:, 2], [3, 97])
        cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
        rx, rz = (x1 - x0) / 2 * GROW, (z1 - z0) / 2 * GROW
        report["eyes"][side] = {
            "center_m": [round(cx, 4), round(cz, 4)],
            "radius_m": [round(rx, 4), round(rz, 4)],
            "pixels": int(len(cand)),
        }
        d = np.sqrt(((pos[:, 0] - cx) / rx) ** 2 + ((pos[:, 2] - cz) / rz) ** 2)
        w = np.clip((1.0 + EDGE - d) / EDGE, 0.0, 1.0) * sel
        hit = w > 0
        r, c = rows[hit], cols[hit]
        mask[r, c, 0] = np.maximum(mask[r, c, 0], w[hit])
        mask[r, c, 1] = np.clip((cz + rz - pos[hit, 2]) / (2 * rz), 0.0, 1.0)
        mask[r, c, 2] = np.clip((pos[hit, 0] - (cx - rx)) / (2 * rx), 0.0, 1.0)
    mask = dilate(mask, DILATE_PX)
    out = pathlib.Path(cfg["out"]).resolve()
    img = bpy.data.images.new("mask_eyes", size, size, alpha=False, float_buffer=False)
    rgba = np.concatenate([mask, np.ones((size, size, 1), dtype=np.float32)], axis=2)
    img.pixels = rgba.ravel()
    img.filepath_raw = str(out)
    img.file_format = "PNG"
    img.save()
    # 檢查圖：眼睛範圍的外框塗紅，只裁臉的部分
    check = albedo.copy() if albedo.shape[0] == size else albedo
    if albedo.shape[0] == size:
        edge = (mask[:, :, 0] > 0.02) & (mask[:, :, 0] < 0.6)
        check[edge] = [1.0, 0.0, 0.0]
        rr, cc = np.nonzero(mask[:, :, 0] > 0)
        pad = 40
        crop = check[max(rr.min() - pad, 0):rr.max() + pad, max(cc.min() - pad, 0):cc.max() + pad]
        ci = bpy.data.images.new("eyes_check", crop.shape[1], crop.shape[0], alpha=False)
        ci.pixels = np.concatenate([crop, np.ones(crop.shape[:2] + (1,), dtype=np.float32)], axis=2).ravel()
        ci.filepath_raw = str(out.with_name("check_" + out.stem + ".png"))  # 不叫 mask_*：pilot_export 會帶走 mask_*.png
        ci.file_format = "PNG"
        ci.save()
    report["mask_pixels"] = int((mask[:, :, 0] > 0).sum())
    # 眼皮的顏色：兩眼外圈（橢圓距離 1.4～2.0）、不太暗的皮膚像素的中位數
    ring = np.zeros(len(pos), dtype=bool)
    for e in report["eyes"].values():
        (cx, cz), (rx, rz) = e["center_m"], e["radius_m"]
        d = np.sqrt(((pos[:, 0] - cx) / rx) ** 2 + ((pos[:, 2] - cz) / rz) ** 2)
        ring |= (d > 1.4) & (d < 2.0)
    skin = color[ring & (val > 0.35)]
    report["eyelid_color"] = [round(float(x), 4) for x in np.median(skin, axis=0)] if len(skin) else [0.8, 0.6, 0.5]
    radii = [e["radius_m"] for e in report["eyes"].values()]
    report["aspect"] = round(float(np.mean([r[0] / r[1] for r in radii])), 3)
    out.with_suffix(".json").write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")
    log("完成 " + json.dumps(report, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    sys.exit(main())
