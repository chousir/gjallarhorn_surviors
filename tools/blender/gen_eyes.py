"""參數化眼睛遮罩產生器（重組自 pilot_eyes.py，支援配方驅動與男女通用）。

用法：
    blender --background --factory-startup --python tools/blender/gen_eyes.py -- <body_lod0.blend> <albedo.png> <out_mask_eyes.png> [size]
"""

import json
import pathlib
import sys
from typing import Any

sys.dont_write_bytecode = True

import bpy  # noqa: E402
import numpy as np  # noqa: E402

HEAD_TOP_BONE = "mixamorig:HeadTop_End"
BAND_BELOW_TOP_M = (0.07, 0.14)
FRONT_Y_MAX = -0.03
SCLERA_V_MIN = 0.70
SCLERA_S_MAX = 0.22
IRIS_RADIUS_MIN_M = 0.0040
IRIS_RADIUS_MAX_M = 0.0070
GROW = 1.15
EDGE = 0.25
DILATE_PX = 4


def log(msg: str) -> None:
    print(f"[gen_eyes] {msg}", flush=True)


def _load_rgb(path: pathlib.Path) -> np.ndarray:
    img = bpy.data.images.load(str(path.resolve()))
    w, h = img.size
    px = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)[:, :, :3]
    return px


def _hsv(rgb: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    mx = rgb.max(axis=-1)
    mn = rgb.min(axis=-1)
    s = np.where(mx > 1e-6, (mx - mn) / np.maximum(mx, 1e-6), 0.0)
    return s, mx


def _rasterize(tris_uv: list[np.ndarray], tris_xyz: list[np.ndarray], size: int) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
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
        w = np.stack([1.0 - lam[:, 0] - lam[:, 1], lam[:, 0], lam[:, 1]], axis=1)
        inside = (w >= -1e-4).all(axis=1)
        if not inside.any():
            continue
        w = w[inside]
        q = pts[inside] - 0.5
        rows.append(q[:, 1].astype(int))
        cols.append(q[:, 0].astype(int))
        pos.append(w @ xyz)
    return np.concatenate(rows), np.concatenate(cols), np.concatenate(pos)


def _dilate(mask: np.ndarray, steps: int) -> np.ndarray:
    for _ in range(steps):
        best = mask.copy()
        for axis, shift in ((0, 1), (0, -1), (1, 1), (1, -1)):
            moved = np.roll(mask, shift, axis=axis)
            take = (mask[:, :, 0] == 0) & (moved[:, :, 0] > best[:, :, 0])
            best[take] = moved[take]
        mask = best
    return mask


def generate_eyes_mask(
    body_obj: bpy.types.Object,
    albedo_path: pathlib.Path,
    out_png: pathlib.Path,
    out_json: pathlib.Path | None = None,
    size: int | None = None,
    rig: bpy.types.Object | None = None,
) -> dict[str, Any]:
    """對已載入的 body_head 物件產生眼睛遮罩 PNG 與說明 JSON。"""
    mw = body_obj.matrix_world
    co = np.array([tuple(mw @ v.co) for v in body_obj.data.vertices])
    if rig is not None and HEAD_TOP_BONE in rig.data.bones:
        top_z = float((rig.matrix_world @ rig.data.bones[HEAD_TOP_BONE].head_local).z)
    else:
        top_z = float(co[:, 2].max()) - 0.008
    z_lo, z_hi = top_z - BAND_BELOW_TOP_M[1], top_z - BAND_BELOW_TOP_M[0]

    albedo = _load_rgb(albedo_path)
    res = int(size or albedo.shape[0])
    uv_layer = body_obj.data.uv_layers.active.data
    body_obj.data.calc_loop_triangles()
    tris_uv, tris_xyz = [], []
    for t in body_obj.data.loop_triangles:
        xyz = co[list(t.vertices)]
        if not ((xyz[:, 2] > z_lo).all() and (xyz[:, 2] < z_hi).all() and (xyz[:, 1] < FRONT_Y_MAX).all()):
            continue
        tris_uv.append(np.array([tuple(uv_layer[li].uv) for li in t.loops]))
        tris_xyz.append(xyz)
    if not tris_uv:
        raise RuntimeError("臉部眼睛高度帶找不到正面三角形")

    rows, cols, pos = _rasterize(tris_uv, tris_xyz, res)
    ok = (rows >= 0) & (rows < res) & (cols >= 0) & (cols < res)
    rows, cols, pos = rows[ok], cols[ok], pos[ok]
    scale = albedo.shape[0] / res
    color = albedo[(rows * scale).astype(int), (cols * scale).astype(int)]
    sat, val = _hsv(color)
    eye_px = (val > SCLERA_V_MIN) & (sat < SCLERA_S_MAX)
    eye_px &= (np.abs(pos[:, 0]) > 0.012) & (np.abs(pos[:, 0]) < 0.07)
    log(f"眼白候選 {int(eye_px.sum())} 個像素（臉部範圍 {len(pos)}）")

    mask = np.zeros((res, res, 3), dtype=np.float32)
    report: dict[str, Any] = {"band_z": [round(z_lo, 3), round(z_hi, 3)], "eyes": {}}
    lum_all = color @ np.array([0.299, 0.587, 0.114], dtype=np.float32)
    sclera_v_med = float(np.median(val[eye_px])) if eye_px.any() else SCLERA_V_MIN
    sclera_s_med = float(np.median(sat[eye_px])) if eye_px.any() else SCLERA_S_MAX

    iris_centers_local: list[list[float]] = []
    iris_radii_norm: list[float] = []
    for side, sel in (("right", pos[:, 0] < 0), ("left", pos[:, 0] > 0)):
        cand = pos[eye_px & sel]
        if len(cand) < 50:
            raise RuntimeError(f"{side}：找不到眼睛（僅 {len(cand)} 像素）")
        x0, x1 = np.percentile(cand[:, 0], [3, 97])
        z0, z1 = np.percentile(cand[:, 2], [3, 97])
        cx, cz = (x0 + x1) / 2.0, (z0 + z1) / 2.0
        rx, rz = (x1 - x0) / 2.0 * GROW, (z1 - z0) / 2.0 * GROW

        d = np.sqrt(((pos[:, 0] - cx) / rx) ** 2 + ((pos[:, 2] - cz) / rz) ** 2)
        # 在眼裂中央區域量測虹膜中心與半徑（避開上睫毛與內外眼角）
        inside = sel & (d < 0.88)
        p_in = pos[inside]
        gx_in = (p_in[:, 0] - (cx - rx)) / (2.0 * rx)
        gy_in = (cz + rz - p_in[:, 2]) / (2.0 * rz)
        val_in = val[inside]
        sat_in = sat[inside]
        lum_in = lum_all[inside]
        iris_sel = (
            (gx_in > 0.20)
            & (gx_in < 0.80)
            & (gy_in > 0.16)
            & (gy_in < 0.90)
            & ((val_in < sclera_v_med - 0.12) | (sat_in > sclera_s_med + 0.12))
        )
        if int(iris_sel.sum()) >= 16:
            p_iris = p_in[iris_sel]
            l_iris = lum_in[iris_sel]
            pupil_sel = l_iris <= np.percentile(l_iris, 25)
            ix = float(np.median(p_iris[pupil_sel, 0]))
            iz = float(np.median(p_iris[pupil_sel, 2]))
            ir_dist = np.hypot(p_iris[:, 0] - ix, p_iris[:, 2] - iz)
            ir_r = float(np.clip(np.percentile(ir_dist, 88), IRIS_RADIUS_MIN_M, IRIS_RADIUS_MAX_M))
        else:
            ix, iz = float(cx), float(cz)
            ir_r = float(np.clip(rz * 1.15, IRIS_RADIUS_MIN_M, IRIS_RADIUS_MAX_M))
        iris_local = [
            round(float((ix - (cx - rx)) / (2.0 * rx)), 4),
            round(float((cz + rz - iz) / (2.0 * rz)), 4),
        ]
        iris_r_norm = round(float(ir_r / (2.0 * rz)), 4)
        iris_centers_local.append(iris_local)
        iris_radii_norm.append(iris_r_norm)

        report["eyes"][side] = {
            "center_m": [round(float(cx), 4), round(float(cz), 4)],
            "radius_m": [round(float(rx), 4), round(float(rz), 4)],
            "iris_center_m": [round(ix, 4), round(iz, 4)],
            "iris_radius_m": round(ir_r, 4),
            "iris_local": iris_local,
            "iris_radius_norm": iris_r_norm,
            "pixels": int(len(cand)),
        }
        w = np.clip((1.0 + EDGE - d) / EDGE, 0.0, 1.0) * sel
        hit = w > 0
        r, c = rows[hit], cols[hit]
        mask[r, c, 0] = np.maximum(mask[r, c, 0], w[hit])
        mask[r, c, 1] = np.clip((cz + rz - pos[hit, 2]) / (2.0 * rz), 0.0, 1.0)
        mask[r, c, 2] = np.clip((pos[hit, 0] - (cx - rx)) / (2.0 * rx), 0.0, 1.0)

    mask = _dilate(mask, DILATE_PX)
    out_png.parent.mkdir(parents=True, exist_ok=True)
    img = bpy.data.images.new(out_png.stem, res, res, alpha=False, float_buffer=False)
    rgba = np.concatenate([mask, np.ones((res, res, 1), dtype=np.float32)], axis=2)
    img.pixels.foreach_set(rgba.ravel())
    img.filepath_raw = str(out_png.resolve())
    img.file_format = "PNG"
    img.save()

    report["mask_pixels"] = int((mask[:, :, 0] > 0).sum())
    ring = np.zeros(len(pos), dtype=bool)
    for e in report["eyes"].values():
        (cx, cz), (rx, rz) = e["center_m"], e["radius_m"]
        d = np.sqrt(((pos[:, 0] - cx) / rx) ** 2 + ((pos[:, 2] - cz) / rz) ** 2)
        ring |= (d > 1.4) & (d < 2.0)
    skin = color[ring & (val > 0.35)]
    report["eyelid_color"] = (
        [round(float(x), 4) for x in np.median(skin, axis=0)] if len(skin) else [0.8, 0.6, 0.5]
    )
    radii = [e["radius_m"] for e in report["eyes"].values()]
    report["aspect"] = round(float(np.mean([r[0] / r[1] for r in radii])), 3)
    report["iris_center_local"] = [
        round(float(np.mean([c[0] for c in iris_centers_local])), 4),
        round(float(np.mean([c[1] for c in iris_centers_local])), 4),
    ]
    report["iris_radius"] = round(float(np.mean(iris_radii_norm)), 4)
    json_dest = out_json or out_png.with_suffix(".json")
    json_dest.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    log("完成 " + json.dumps(report, ensure_ascii=False))
    return report


def main() -> int:
    argv = sys.argv[sys.argv.index("--") + 1 :]
    blend_path = pathlib.Path(argv[0]).resolve()
    albedo_path = pathlib.Path(argv[1]).resolve()
    out_png = pathlib.Path(argv[2]).resolve()
    size = int(argv[3]) if len(argv) >= 4 else None
    bpy.ops.wm.open_mainfile(filepath=str(blend_path))
    body = bpy.data.objects.get("body_head_lod0") or bpy.data.objects.get("body_head")
    if body is None:
        raise SystemExit(f"在 {blend_path} 找不到 body_head_lod0 或 body_head")
    rig = next((o for o in bpy.data.objects if o.type == "ARMATURE"), None)
    generate_eyes_mask(body, albedo_path, out_png, size=size, rig=rig)
    return 0


if __name__ == "__main__":
    sys.exit(main())
