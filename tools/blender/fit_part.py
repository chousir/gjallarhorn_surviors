"""單件角色部件對齊與正規化（配方驅動；重組自 pilot_assemble.py 與 pilot_fit_head.py）。

用法：
    blender --background --factory-startup --python tools/blender/fit_part.py -- <part_recipe.json>
"""

import json
import math
import pathlib
import sys
from typing import Any

sys.dont_write_bytecode = True

import bpy  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402
from mathutils.bvhtree import BVHTree  # noqa: E402

BLENDER_DIR = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(BLENDER_DIR))
sys.path.insert(0, str(BLENDER_DIR.parent / "pipeline"))

import normalize as nm  # noqa: E402
import recipe as pr  # noqa: E402

SAMPLES_SRC = 3000
SAMPLES_DST = 12000
ICP_ITERS = 30
INSIDE_PENALTY = 0.05


def log(msg: str) -> None:
    print(f"[fit_part] {msg}", flush=True)


def icp(
    src: np.ndarray,
    dst: np.ndarray,
    dst_n: np.ndarray,
    s: float,
    t: np.ndarray,
    keep: float,
    cover: np.ndarray | None = None,
    yaw_only: bool = False,
    floor: float | None = None,
    fix_scale: bool = False,
) -> dict[str, Any]:
    r = np.eye(3)
    for _ in range(ICP_ITERS):
        cur = (s * (r @ src.T)).T + t
        idx, dist = nm.nearest(cur, dst)
        k = dist <= np.quantile(dist, keep)
        a, b = cur[k], dst[idx[k]]
        if cover is not None:
            cidx, cdist = nm.nearest(cover, cur)
            ck = cdist <= np.quantile(cdist, 0.9)
            a = np.concatenate([a, cur[cidx[ck]]])
            b = np.concatenate([b, cover[ck]])
        ds, dr, dt = nm.umeyama(a, b)
        if fix_scale:
            ds, dt = 1.0, b.mean(0) - dr @ a.mean(0)
        s, r, t = ds * s, dr @ r, ds * (dr @ t) + dt
        if yaw_only:
            yaw = math.atan2(r[1, 0], r[0, 0])
            r = np.array(
                [
                    [math.cos(yaw), -math.sin(yaw), 0.0],
                    [math.sin(yaw), math.cos(yaw), 0.0],
                    [0.0, 0.0, 1.0],
                ]
            )
        if floor is not None:
            t[2] += floor - float(((s * (r @ src.T)).T + t)[:, 2].min())
    cur = (s * (r @ src.T)).T + t
    idx, dist = nm.nearest(cur, dst)
    signed = ((cur - dst[idx]) * dst_n[idx]).sum(1)
    inside = float((signed < -0.004).mean())
    trimmed = float(np.median(dist[dist <= np.quantile(dist, keep)]))
    cov_med = None
    if cover is not None:
        _, cdist = nm.nearest(cover, cur)
        cov_med = float(np.median(cdist))
    score = trimmed + inside * INSIDE_PENALTY + (cov_med or 0.0)
    return {
        "s": s,
        "r": r,
        "t": t,
        "inside": inside,
        "trimmed_med": trimmed,
        "cover_med": cov_med,
        "score": score,
    }


def fit_mesh(
    rng: np.random.Generator,
    obj: bpy.types.Object,
    target_v: np.ndarray,
    target_n: np.ndarray,
    init_s: float,
    anchor: str,
    anchor_z: float,
    keep: float,
    offset: float,
    cover: np.ndarray | None = None,
    subset: np.ndarray | None = None,
    yaw_only: bool = False,
    floor: float | None = None,
    center_on: np.ndarray | None = None,
    muls: tuple[float, ...] = (0.92, 1.0, 1.08),
    fix_scale: bool = False,
    fit_subset: np.ndarray | None = None,
) -> dict[str, Any]:
    allv = nm.verts(obj)
    sel = np.ones(len(allv), bool) if subset is None else subset
    v = allv[sel]
    v_fit = allv[fit_subset] if fit_subset is not None else v
    lo, hi = v_fit.min(0), v_fit.max(0)
    center = (lo + hi) / 2
    tgt = target_v + target_n * offset
    cov = None
    if cover is not None:
        cov = nm.sample(rng, target_v[cover] + target_n[cover] * offset, 2500)
    results = []
    for mul in muls:
        s = init_s * mul
        ref_z = hi[2] if anchor == "top" else lo[2]
        tz = anchor_z - ref_z * s
        z0, z1 = lo[2] * s + tz - 0.05, hi[2] * s + tz + 0.05
        m = (tgt[:, 2] > z0) & (tgt[:, 2] < z1)
        if center_on is not None:
            m &= center_on
        idx = np.flatnonzero(m)
        if len(idx) == 0:
            idx = np.arange(len(tgt))
        if len(idx) > SAMPLES_DST:
            idx = rng.choice(idx, SAMPLES_DST, replace=False)
        dst, dst_n = tgt[idx], target_n[idx]
        t = np.array([float(dst[:, 0].mean()) - center[0] * s, float(dst[:, 1].mean()) - center[1] * s, tz])
        res = icp(nm.sample(rng, v_fit, SAMPLES_SRC), dst, dst_n, s, t, keep, cov, yaw_only, floor, fix_scale)
        res["mul"] = float(mul)
        results.append(res)
    best = min(results, key=lambda x: x["score"])
    new = (best["s"] * (best["r"] @ v.T)).T + best["t"]
    allv[sel] = new
    obj.data.vertices.foreach_set("co", allv.astype(np.float32).ravel())
    obj.data.update()
    euler = Matrix([list(row) for row in best["r"]]).to_euler()
    return {
        "init_scale": round(float(init_s), 5),
        "scale": round(float(best["s"]), 5),
        "rotation_deg": [round(math.degrees(x), 2) for x in euler],
        "translation_m": [round(float(x), 4) for x in best["t"]],
        "trimmed_median_mm": round(best["trimmed_med"] * 1000, 2),
        "cover_median_mm": None if best["cover_med"] is None else round(best["cover_med"] * 1000, 2),
        "inside_pct": round(best["inside"] * 100, 2),
    }


def _smoothstep(x: np.ndarray) -> np.ndarray:
    x = np.clip(x, 0.0, 1.0)
    return x * x * (3.0 - 2.0 * x)


def _axis_xz(pts: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    c = pts[:, [0, 2]].mean(0)
    _, _, vt = np.linalg.svd(pts[:, [0, 2]] - c, full_matrices=False)
    d = vt[0] if vt[0][1] < 0 else -vt[0]
    return c, d


def _limb_centers(pts: np.ndarray, sign: float, z_lo: float, z_hi: float, gap: float = 0.015) -> np.ndarray:
    out = []
    side = pts[pts[:, 0] * sign > 0.03]
    for z in np.arange(z_lo, z_hi, 0.01):
        sl = side[np.abs(side[:, 2] - z) < 0.005]
        if len(sl) < 10:
            continue
        order = np.argsort(sl[:, 0] * sign)
        xs = sl[order, 0] * sign
        cut = np.flatnonzero(np.diff(xs) > gap)
        if len(cut) == 0:
            continue
        arm_sl = sl[order[cut[-1] + 1 :]]
        x_mid = float((arm_sl[:, 0].min() + arm_sl[:, 0].max()) * 0.5)
        y_mid = float((arm_sl[:, 1].min() + arm_sl[:, 1].max()) * 0.5)
        out.append((x_mid, y_mid, float(z)))
    return np.array(out)


def _line_angle(c: np.ndarray) -> tuple[float, float, float]:
    a, b = np.polyfit(c[:, 2], c[:, 0], 1)
    return math.degrees(math.atan(abs(a))), float(a), float(b)


def repose_sleeves(obj: bpy.types.Object, vb: np.ndarray, lm: dict[str, float]) -> dict[str, Any]:
    v = nm.verts(obj)
    shoulder_z = lm["top"] - 0.31 * lm["top"] / 1.70
    z_lo, z_hi = lm["waist"] - 0.05, shoulder_z - 0.10
    z_lo_y, z_hi_y = lm["waist"] - 0.14, shoulder_z - 0.08
    out: dict[str, Any] = {}
    for side, sign in (("right", -1.0), ("left", 1.0)):
        ca = _limb_centers(vb, sign, z_lo, z_hi)
        cs = _limb_centers(v, sign, z_lo, z_hi)
        if len(ca) < 5 or len(cs) < 5:
            out[side] = {"skipped": True, "arm_rows": len(ca), "sleeve_rows": len(cs)}
            continue
        arm_deg, aa, ba = _line_angle(ca)
        slv_deg, as_, bs = _line_angle(cs)
        pivot = np.array([aa * shoulder_z + ba, shoulder_z])
        da = np.array([-aa, -1.0]) / math.hypot(aa, 1.0)
        ds_ = np.array([-as_, -1.0]) / math.hypot(as_, 1.0)
        phi = math.atan2(ds_[0] * da[1] - ds_[1] * da[0], ds_[0] * da[0] + ds_[1] * da[1])
        rel = v[:, [0, 2]] - pivot
        along = rel @ ds_
        ang = np.degrees(np.arctan2(np.abs(rel[:, 0]), -rel[:, 1]))
        outward = rel[:, 0] * sign > 0
        w = _smoothstep((ang - 6.0) / 10.0) * _smoothstep((along + 0.03) / 0.10) * outward
        c, s_ = np.cos(phi * w), np.sin(phi * w)
        x = c * rel[:, 0] - s_ * rel[:, 1]
        z = s_ * rel[:, 0] + c * rel[:, 1]
        v[:, 0] = np.where(w > 0, pivot[0] + x, v[:, 0])
        v[:, 2] = np.where(w > 0, pivot[1] + z, v[:, 2])

        # 前後方向（Y 軸）對齊：比對上臂至手腕上方（避開拇指）各層中心，以端點夾持線性內插消除袖筒前後偏移
        ca_y = _limb_centers(vb, sign, z_lo_y, z_hi_y)
        cs_y = _limb_centers(v, sign, z_lo_y, z_hi_y)
        y_shift_wrist_mm = 0.0
        if len(ca_y) >= 3 and len(cs_y) >= 3:
            zs_m, dys_m = [], []
            for row_s in cs_y:
                j = int(np.argmin(np.abs(ca_y[:, 2] - row_s[2])))
                if abs(ca_y[j, 2] - row_s[2]) < 0.006:
                    zs_m.append(row_s[2])
                    dys_m.append(ca_y[j, 1] - row_s[1])
            if len(zs_m) >= 3:
                zs_arr = np.array(zs_m)
                dys_arr = np.array(dys_m)
                k = min(5, len(dys_arr))
                if k % 2 == 0:
                    k = max(1, k - 1)
                pad = k // 2
                dys_sm = np.convolve(np.pad(dys_arr, pad, mode="edge"), np.ones(k) / k, mode="valid")
                rel_after = v[:, [0, 2]] - pivot
                along_after = rel_after @ da
                ang_after = np.degrees(np.arctan2(np.abs(rel_after[:, 0]), -rel_after[:, 1]))
                outward_after = rel_after[:, 0] * sign > 0
                wy = _smoothstep((ang_after - 6.0) / 10.0) * _smoothstep((along_after + 0.03) / 0.10) * outward_after
                dy_v = np.interp(v[:, 2], zs_arr, dys_sm)
                v[:, 1] = np.where(wy > 0, v[:, 1] + dy_v * wy, v[:, 1])
                y_shift_wrist_mm = round(float(dys_sm[0]) * 1000.0, 1)

        after = _limb_centers(v, sign, z_lo, z_hi)
        out[side] = {
            "arm_deg": round(arm_deg, 1),
            "sleeve_deg": round(slv_deg, 1),
            "rotated_deg": round(math.degrees(phi), 1),
            "residual_deg": round(_line_angle(after)[0] - arm_deg, 1) if len(after) >= 5 else None,
            "y_shift_wrist_mm": y_shift_wrist_mm,
        }
    obj.data.vertices.foreach_set("co", v.astype(np.float32).ravel())
    obj.data.update()
    return out


def repose_legs(obj: bpy.types.Object, vb: np.ndarray, height: float) -> dict[str, Any]:
    v = nm.verts(obj)
    hip_z, crotch_z = 0.53 * height, 0.47 * height
    lo_z = float(v[:, 2].min()) + 0.02
    out: dict[str, Any] = {}
    for side, sign in (("right", -1.0), ("left", 1.0)):
        leg = vb[(vb[:, 0] * sign > 0.03) & (vb[:, 2] > lo_z) & (vb[:, 2] < 0.26 * height)]
        pant = v[(v[:, 0] * sign > 0.03) & (v[:, 2] > lo_z) & (v[:, 2] < 0.26 * height)]
        if len(leg) < 50 or len(pant) < 50:
            out[side] = {"skipped": True}
            continue
        cl, dl = _axis_xz(leg)
        cp, _ = _axis_xz(pant)
        pivot = cl + (hip_z - cl[1]) / dl[1] * dl
        dir_p = (cp - pivot) / np.linalg.norm(cp - pivot)
        dir_l = (cl - pivot) / np.linalg.norm(cl - pivot)
        phi = math.atan2(dir_p[0] * dir_l[1] - dir_p[1] * dir_l[0], dir_p[0] * dir_l[0] + dir_p[1] * dir_l[1])
        rel = v[:, [0, 2]] - pivot
        w = _smoothstep((crotch_z - v[:, 2]) / 0.12) * _smoothstep(v[:, 0] * sign / 0.05)
        c, s_ = np.cos(phi * w), np.sin(phi * w)
        x = c * rel[:, 0] - s_ * rel[:, 1]
        z = s_ * rel[:, 0] + c * rel[:, 1]
        v[:, 0] = np.where(w > 0, pivot[0] + x, v[:, 0])
        v[:, 2] = np.where(w > 0, pivot[1] + z, v[:, 2])
        out[side] = {
            "leg_center_x": round(float(cl[0]), 3),
            "pant_center_x": round(float(cp[0]), 3),
            "rotated_deg": round(math.degrees(phi), 1),
        }
    obj.data.vertices.foreach_set("co", v.astype(np.float32).ravel())
    obj.data.update()
    return out


def fit_headgear_crown(
    hat: bpy.types.Object,
    head_v: np.ndarray,
    head_top_z: float,
    fit_cfg: dict[str, Any],
) -> dict[str, Any]:
    """以「光頭 + 固定頭髮淨空包絡」定位頭飾（先偵測帽簷→帽冠拐點量取真實帽帶內徑，避開寬帽簷與仰角干擾）。"""
    clearance = float(fit_cfg.get("head_clearance_m", 0.018))
    seat_below = float(fit_cfg.get("seat_below_head_top_m", 0.085))
    pitch_deg = float(fit_cfg.get("pitch_deg", -6.0))
    scale_lo, scale_hi = fit_cfg.get("scale_range", [0.95, 1.25])

    # 在原始水平姿態下，沿高度分 25 層掃描切片半徑，偵測「寬帽簷 → 帽冠底座（帽帶）」陡降拐點
    v0 = nm.verts(hat)
    z0_min, z0_max = float(v0[:, 2].min()), float(v0[:, 2].max())
    h0 = max(z0_max - z0_min, 1e-4)
    slices: list[tuple[float, float, float, float, float]] = []
    for k in range(25):
        za = z0_min + h0 * (k / 25.0)
        zb = z0_min + h0 * ((k + 1) / 25.0)
        sl = v0[(v0[:, 2] >= za) & (v0[:, 2] <= zb)]
        if len(sl) < 16:
            continue
        rx_k = float(np.ptp(sl[:, 0])) * 0.5
        ry_k = float(np.ptp(sl[:, 1])) * 0.5
        cx_k = float((sl[:, 0].min() + sl[:, 0].max()) * 0.5)
        cy_k = float((sl[:, 1].min() + sl[:, 1].max()) * 0.5)
        slices.append((0.5 * (za + zb), rx_k, ry_k, cx_k, cy_k))

    max_rx_idx = max(range(len(slices)), key=lambda i: slices[i][1]) if slices else 0
    max_rx = slices[max_rx_idx][1] if slices else max(float(np.ptp(v0[:, 0])) * 0.5, 1e-4)

    # 寬帽簷帽：在最寬帽簷上方尋找第一個 rx 收斂至 <= 0.65 * max_rx 的帽冠底座（皮革帽帶處）
    crown_idx: int | None = None
    for i in range(max_rx_idx + 1, len(slices) - 1):
        if slices[i][1] <= max_rx * 0.65:
            crown_idx = i
            break

    if crown_idx is not None:
        # 往帽帶中段取穩定帽冠寬（避免剛離開前帽簷時 ry 偏大），同時記錄帽帶底緣高度 rim_z
        band_idx = min(crown_idx + 1, len(slices) - 1)
        upper_idx = min(crown_idx + 2, len(slices) - 1)
        rim_z = slices[crown_idx][0]
        crown_rx = 0.5 * (slices[band_idx][1] + slices[upper_idx][1])
        crown_ry = min(slices[band_idx][2], slices[upper_idx][2])
        crown_cx = slices[band_idx][3]
        crown_cy = slices[band_idx][4]
        detect_mode = "brim_knee"
    else:
        # 無寬帽簷（如鋼盔／圓帽）：改量下段 35% 的 24 扇區內環
        cx_h0 = float((v0[:, 0].min() + v0[:, 0].max()) * 0.5)
        cy_h0 = float((v0[:, 1].min() + v0[:, 1].max()) * 0.5)
        lower = v0[v0[:, 2] <= z0_min + h0 * 0.35]
        rel_xy = lower[:, :2] - np.array([cx_h0, cy_h0])
        radii = np.hypot(rel_xy[:, 0], rel_xy[:, 1])
        ang = np.arctan2(rel_xy[:, 1], rel_xy[:, 0])
        inner_pts = []
        for k in range(24):
            a0 = -math.pi + (2.0 * math.pi * k) / 24.0
            a1 = -math.pi + (2.0 * math.pi * (k + 1)) / 24.0
            sel = (ang >= a0) & (ang < a1)
            if sel.any():
                inner_pts.append(lower[sel][int(np.argmin(radii[sel]))])
        inner_arr = np.array(inner_pts) if len(inner_pts) >= 8 else lower
        crown_rx = float(np.ptp(inner_arr[:, 0])) * 0.5
        crown_ry = float(np.ptp(inner_arr[:, 1])) * 0.5
        if crown_rx < max_rx * 0.15:
            mid = v0[(v0[:, 2] >= z0_min + h0 * 0.25) & (v0[:, 2] <= z0_min + h0 * 0.55)]
            crown_rx = max(float(np.ptp(mid[:, 0])) * 0.5, 1e-4)
            crown_ry = max(float(np.ptp(mid[:, 1])) * 0.5, 1e-4)
            rim_z = float(np.percentile(lower[:, 2], 20))
        else:
            rim_z = float(np.median(inner_arr[:, 2]))
        crown_cx, crown_cy = cx_h0, cy_h0
        detect_mode = "inner_ring"

    # 以帽帶中心 (crown_cx, crown_cy, rim_z) 為樞軸套用配戴仰角（確保帽帶位置不因旋轉漂移）
    if abs(pitch_deg) > 1e-4:
        pivot = np.array([crown_cx, crown_cy, rim_z])
        rot_x = Matrix.Rotation(math.radians(pitch_deg), 4, "X")
        tf = Matrix.Translation(pivot.tolist()) @ rot_x @ Matrix.Translation((-pivot).tolist())
        hat.data.transform(tf)

    # 計算光頭於帽線高度與頭冠區的外廓（加上固定頭髮包絡淨空）
    seat_z = head_top_z - seat_below
    crown_band = head_v[(head_v[:, 2] >= seat_z - 0.015) & (head_v[:, 2] <= seat_z + 0.025)]
    if len(crown_band) < 30:
        crown_band = head_v[head_v[:, 2] >= head_top_z - 0.14]
    hx_mid = float((crown_band[:, 0].min() + crown_band[:, 0].max()) * 0.5)
    hy_mid = float((crown_band[:, 1].min() + crown_band[:, 1].max()) * 0.5)
    target_rx = float(np.ptp(crown_band[:, 0])) * 0.5 + clearance
    target_ry = float(np.ptp(crown_band[:, 1])) * 0.5 + clearance

    # 頭冠防穿模檢查點：涵蓋額頭眉上至後腦勺（seat_z 以上全部頭骨 + 1.8 cm 頭髮淨空）
    upper_head = head_v[head_v[:, 2] > seat_z + 0.005]
    hc = np.array([hx_mid, hy_mid, seat_z])
    rad_dir = upper_head - hc
    rad_dir = rad_dir / np.maximum(np.linalg.norm(rad_dir, axis=1, keepdims=True), 1e-6)
    envelope_pts = upper_head + rad_dir * clearance
    if len(envelope_pts) > 900:
        step = max(1, len(envelope_pts) // 900)
        envelope_pts = envelope_pts[::step]

    # 建立下採樣後的帽子網格供快速精準 360° 射線防穿模檢查（可捕捉額頭正面穿出前帽帶）
    vh = nm.verts(hat)
    raw_tris = [p.vertices[:] for p in hat.data.polygons]
    # 建完整 BVH 在原始帽子座標系，查詢時只需把頭心與包絡點反變換回帽子座標（0 重建成本，100% 精準！）
    hat_bvh = BVHTree.FromPolygons([Vector(p.tolist()) for p in vh], raw_tris)

    init_s = max(target_rx / max(crown_rx, 1e-4), (target_ry * 0.96) / max(crown_ry, 1e-4))
    head_ray_origin = np.array([hx_mid, hy_mid, seat_z + 0.015], dtype=np.float64)
    env_dirs = envelope_pts - head_ray_origin
    env_dists = np.linalg.norm(env_dirs, axis=1)
    valid_env = env_dists > 1e-4
    env_pts_v = envelope_pts[valid_env]
    env_dirs_u = env_dirs[valid_env] / env_dists[valid_env, None]
    env_dists_v = env_dists[valid_env]
    # 額頭正面（-Y）權重加倍，嚴格保護前額與帽帶扣環不被額頭穿破
    front_env_mask = env_pts_v[:, 1] < hy_mid - 0.02

    def _ray_hits_outer_shell(orig: Vector, u_dir: Vector, max_d: float) -> bool:
        """從頭心沿 u_dir 射出，跳過實心帽封底隔板（法線朝下且背對射線），判定是否在抵達包絡點前穿出帽壁。"""
        cur_o = orig
        rem = max_d
        eps = 0.002 * inv_s
        for _ in range(4):
            h_loc, h_nrm, _, h_dist = hat_bvh.ray_cast(cur_o, u_dir, rem)
            if h_loc is None:
                return False
            # 實心封底隔板：底面法線朝下且與射線反向（射線由帽外下方進入封底），穿透後繼續找外殼
            if h_nrm.z < -0.45 and h_nrm.dot(u_dir) < -0.1:
                step_d = h_dist + eps
                if step_d >= rem:
                    return False
                cur_o = h_loc + u_dir * eps
                rem -= step_d
                continue
            return h_dist < rem - eps
        return False

    best: dict[str, Any] | None = None
    for mul in np.linspace(float(scale_lo), float(scale_hi), 7):
        s = init_s * float(mul)
        inv_s = 1.0 / max(s, 1e-6)
        for dy in (-0.055, -0.045, -0.035, -0.025, -0.015, -0.005, 0.005):
            for dz in (-0.010, -0.002, 0.006, 0.014, 0.024):
                tz = (seat_z + dz) - rim_z * s
                tx = hx_mid - crown_cx * s
                ty = (hy_mid + dy) - crown_cy * s
                t_vec = np.array([tx, ty, tz], dtype=np.float64)
                orig_local = Vector(((head_ray_origin - t_vec) * inv_s).tolist())
                poke = 0
                front_poke = 0
                for idx_e in range(len(env_pts_v)):
                    d_loc = float(env_dists_v[idx_e] * inv_s)
                    u_vec = Vector(env_dirs_u[idx_e].tolist())
                    if _ray_hits_outer_shell(orig_local, u_vec, d_loc):
                        poke += 1
                        if front_env_mask[idx_e]:
                            front_poke += 1
                poke_pct = 100.0 * poke / max(len(env_pts_v), 1)
                front_pct = 100.0 * front_poke / max(int(front_env_mask.sum()), 1)
                score = poke_pct * 25.0 + front_pct * 60.0 + abs(float(mul) - 1.08) * 5.0 + abs(dy + 0.02) * 16.0 + abs(dz - 0.008) * 28.0
                if best is None or score < best["score"]:
                    best = {
                        "score": score,
                        "s": s,
                        "mul": float(mul),
                        "t": t_vec,
                        "dy": dy,
                        "dz": dz,
                        "poke_pct": poke_pct,
                        "front_poke_pct": front_pct,
                    }

    assert best is not None
    new_v = vh * best["s"] + best["t"]
    hat.data.vertices.foreach_set("co", new_v.astype(np.float32).ravel())
    hat.data.update()
    return {
        "detect_mode": detect_mode,
        "init_scale": round(float(init_s), 5),
        "scale": round(float(best["s"]), 5),
        "scale_mul": round(float(best["mul"]), 3),
        "pitch_deg": round(pitch_deg, 2),
        "seat_z_m": round(seat_z + best["dz"], 4),
        "dy_m": round(float(best["dy"]), 4),
        "target_radius_mm": [round(target_rx * 1000.0, 1), round(target_ry * 1000.0, 1)],
        "inner_radius_mm": [round(crown_rx * best["s"] * 1000.0, 1), round(crown_ry * best["s"] * 1000.0, 1)],
        "head_envelope_poke_pct": round(float(best["poke_pct"]), 2),
        "front_envelope_poke_pct": round(float(best["front_poke_pct"]), 2),
        "translation_m": [round(float(x), 4) for x in best["t"]],
    }


def _smooth_grid_2d(grid: np.ndarray, iters: int = 6) -> np.ndarray:
    """以可分離 3-tap 濾波平滑 2D 位移場，讓鄰近髮束平順過渡不產生折階。"""
    out = grid.astype(np.float32, copy=True)
    for _ in range(iters):
        p = np.pad(out, ((1, 1), (0, 0)), mode="edge")
        out = 0.25 * p[:-2] + 0.5 * p[1:-1] + 0.25 * p[2:]
        p = np.pad(out, ((0, 0), (1, 1)), mode="edge")
        out = 0.25 * p[:, :-2] + 0.5 * p[:, 1:-1] + 0.25 * p[:, 2:]
    return out


def _sample_grid_bilinear(
    grid: np.ndarray,
    x: np.ndarray,
    z: np.ndarray,
    x0: float,
    z0: float,
    step: float,
) -> np.ndarray:
    nx, nz = grid.shape
    fx = np.clip((x - x0) / step, 0.0, nx - 1.0001)
    fz = np.clip((z - z0) / step, 0.0, nz - 1.0001)
    ix = fx.astype(np.int32)
    iz = fz.astype(np.int32)
    tx = fx - ix
    tz = fz - iz
    return (
        grid[ix, iz] * (1.0 - tx) * (1.0 - tz)
        + grid[ix + 1, iz] * tx * (1.0 - tz)
        + grid[ix, iz + 1] * (1.0 - tx) * tz
        + grid[ix + 1, iz + 1] * tx * tz
    )


def drape_long_hair_over_body(
    hair: bpy.types.Object,
    shared_dir: pathlib.Path,
    work_parts_root: pathlib.Path,
    lm: dict[str, float],
    head_cy: float,
    fit_cfg: dict[str, Any],
) -> dict[str, Any]:
    """對過肩長髮執行 3D 局部鄰域體積保持解穿：以身體與上衣外法線逐步推出，僅於同髮束 3.5 cm 內平滑擴散不壓扁波浪。"""
    vh = nm.verts(hair)
    neck_z = float(lm["neck_mid"])
    if float(vh[:, 2].min()) >= neck_z - 0.03:
        return {"skipped": True, "reason": "short_hair"}

    colliders: list[tuple[bpy.types.Object, float]] = []
    temp_objs: list[bpy.types.Object] = []
    body_ref = shared_dir / "body_ref.blend"
    body_verts = None
    if body_ref.is_file():
        b_obj = nm.append_object(body_ref, "body", "_drape_body_tmp")
        body_verts = nm.verts(b_obj)
        colliders.append((b_obj, float(fit_cfg.get("body_clearance_m", 0.018))))
        temp_objs.append(b_obj)

    garment_ids = fit_cfg.get("drape_garments", ["top_robe_f"])
    cloth_clear = float(fit_cfg.get("garment_clearance_m", 0.016))
    for gid in garment_ids:
        cand_lod = work_parts_root / gid / "lod" / f"{gid}_lod0.blend"
        cand_fit = work_parts_root / gid / "fit" / f"{gid}.blend"
        src_p = cand_lod if cand_lod.is_file() else (cand_fit if cand_fit.is_file() else None)
        if src_p is None:
            continue
        obj_name = f"{gid}_lod0" if src_p == cand_lod else gid
        try:
            g_obj = nm.append_object(src_p, obj_name, f"_drape_{gid}_tmp")
            colliders.append((g_obj, cloth_clear))
            temp_objs.append(g_obj)
        except KeyError:
            pass

    if not colliders:
        return {"skipped": True, "reason": "no_colliders"}

    trees: list[tuple[BVHTree, float]] = []
    for obj, clr in colliders:
        vs = [obj.matrix_world @ v.co for v in obj.data.vertices]
        ps = [p.vertices[:] for p in obj.data.polygons]
        trees.append((BVHTree.FromPolygons(vs, ps), clr))

    # 計算軀幹每層高度中心 Y（作為深層點外推備援軸線）
    torso_cy = head_cy + 0.015
    if body_verts is not None:
        tb = body_verts[(body_verts[:, 2] > neck_z - 0.25) & (body_verts[:, 2] < neck_z) & (np.abs(body_verts[:, 0]) < 0.14)]
        if len(tb) > 20:
            torso_cy = float((tb[:, 1].min() + tb[:, 1].max()) * 0.5)

    # 將低於後頸的長髮頂點以 1.2 cm 體素聚類（約 1,500～3,000 個代表點，快速且與拓樸一致）
    active_mask = vh[:, 2] < neck_z + 0.03
    act_idx = np.flatnonzero(active_mask)
    act_pts = vh[act_idx]
    vox_size = 0.012
    keys = np.floor(act_pts / vox_size).astype(np.int32)
    uniq_keys, inv = np.unique(keys, axis=0, return_inverse=True)
    n_vox = len(uniq_keys)
    counts = np.bincount(inv, minlength=n_vox).astype(np.float32)
    centers = np.zeros((n_vox, 3), dtype=np.float32)
    for ax in range(3):
        centers[:, ax] = np.bincount(inv, weights=act_pts[:, ax], minlength=n_vox) / np.maximum(counts, 1.0)

    # 預建同髮束局部鄰域權重矩陣（僅連通歐氏距離 < 3.8 cm 的體素，絕不跨胸背互污染）
    spread_r = 0.038
    diff_c = centers[:, None, :] - centers[None, :, :]
    dist2_c = (diff_c * diff_c).sum(axis=2)
    sigma2 = (spread_r * 0.45) ** 2
    W_loc = np.where(dist2_c <= spread_r * spread_r, np.exp(-0.5 * dist2_c / sigma2), 0.0).astype(np.float32)
    W_loc_norm = W_loc / np.maximum(W_loc.sum(axis=1, keepdims=True), 1e-8)

    # 高度過渡權重：頸部上方 2 cm 以上鎖定為 0，以下 5.5 cm 平滑達 1.0
    z_w = _smoothstep((neck_z + 0.02 - centers[:, 2]) / 0.065).astype(np.float32)

    cur_c = centers.copy()
    total_disp = np.zeros((n_vox, 3), dtype=np.float32)
    for _it in range(6):
        step_push = np.zeros((n_vox, 3), dtype=np.float32)
        for vi in range(n_vox):
            if z_w[vi] <= 1e-4:
                continue
            p = Vector(cur_c[vi].tolist())
            best_need = 0.0
            best_vec = np.zeros(3, dtype=np.float32)
            for tr, clr in trees:
                loc, nrm, _, dist = tr.find_nearest(p, 0.07)
                if loc is None:
                    continue
                sd = float((p - loc).dot(nrm))
                if sd < clr:
                    need = clr - sd
                    if need > best_need:
                        best_need = need
                        # 若深埋體內超過 2 cm，用表面外法線並融合由軀幹中軸往外的方向避免法線反轉
                        dir_v = np.array([nrm.x, nrm.y, nrm.z], dtype=np.float32)
                        if sd < -0.015:
                            rad = np.array([cur_c[vi, 0], cur_c[vi, 1] - torso_cy, 0.15 if cur_c[vi, 2] > neck_z - 0.08 else 0.0], dtype=np.float32)
                            rn = float(np.linalg.norm(rad))
                            if rn > 1e-4:
                                rad /= rn
                                if float(np.dot(dir_v, rad)) < 0.2:
                                    dir_v = rad
                        # 抑制向下推（避免把肩膀上的髮束壓進肩下），保持自然順垂或微抬過肩
                        if dir_v[2] < -0.15:
                            dir_v[2] = -0.15
                            dn = float(np.linalg.norm(dir_v))
                            if dn > 1e-6:
                                dir_v /= dn
                        best_vec = dir_v * min(need, 0.032)
            step_push[vi] = best_vec * z_w[vi]

        if float(np.linalg.norm(step_push, axis=1).max()) < 0.0008:
            break
        # 體積保持擴散：把內壁的外推向量平順擴散至同髮束 3.8 cm 內的外壁（取局部最大幅值方向保持厚度）
        smooth_push = W_loc_norm @ step_push
        # 確保侵入點本身至少推進 step_push，而相鄰外壁跟著平順同步平移 85% 維持厚度
        mag_raw = np.linalg.norm(step_push, axis=1, keepdims=True)
        mag_sm = np.linalg.norm(smooth_push, axis=1, keepdims=True)
        # 對周圍無侵入的外壁以鄰近最大推量（帶高斯衰減）帶動整束平移
        neigh_max = np.zeros_like(step_push)
        for ax in range(3):
            pos_part = np.maximum(step_push[:, ax], 0.0)
            neg_part = np.minimum(step_push[:, ax], 0.0)
            max_p = (W_loc * pos_part[None, :]).max(axis=1)
            min_n = (W_loc * neg_part[None, :]).min(axis=1)
            neigh_max[:, ax] = np.where(max_p >= -min_n, max_p, min_n)
        combined = np.where(mag_raw > 1e-4, np.maximum(mag_raw, mag_sm) * (step_push / np.maximum(mag_raw, 1e-6)), neigh_max * 0.92)
        # 再做兩次局部平均消除任何局部鋸齒
        combined = W_loc_norm @ combined
        combined = W_loc_norm @ combined
        combined *= z_w[:, None]
        cur_c += combined
        total_disp += combined

    # 最後對體素位移場再平滑一次並映射回原始百萬面頂點（按各頂點所在體素與相鄰體素套用）
    total_disp = W_loc_norm @ total_disp
    vh_disp = total_disp[inv]
    # 頭頸交界按每頂點精確 Z 再乘一次 smoothstep 消除體素邊界階梯
    v_zw = _smoothstep((neck_z + 0.02 - act_pts[:, 2]) / 0.065).astype(np.float32)
    vh[act_idx] = act_pts + vh_disp * v_zw[:, None]
    hair.data.vertices.foreach_set("co", vh.astype(np.float32).ravel())
    hair.data.update()

    for obj in temp_objs:
        me = obj.data
        bpy.data.objects.remove(obj, do_unlink=True)
        if me.users == 0:
            bpy.data.meshes.remove(me, do_unlink=True)

    disp_mm = np.linalg.norm(total_disp, axis=1) * 1000.0
    return {
        "colliders": len(trees),
        "voxels": n_vox,
        "max_push_mm": round(float(disp_mm.max()) if len(disp_mm) else 0.0, 1),
        "p95_push_mm": round(float(np.percentile(disp_mm, 95)) if len(disp_mm) else 0.0, 1),
        "moved_verts": int((np.linalg.norm(vh_disp, axis=1) > 0.001).sum()),
    }


def declip_hair_face_ears(
    hair: bpy.types.Object,
    head_obj: bpy.types.Object,
    lm: dict[str, float],
    head_cy: float,
    clearance_m: float = 0.0045,
) -> dict[str, Any]:
    """對長髮的側臉頰與耳周段執行 3D 局部鄰域體積保持解穿，消除鬢角穿臉／穿耳（不動頭頂分線）。"""
    vh = nm.verts(hair)
    neck_z = float(lm["neck_mid"])
    top_z = float(lm["top"])
    if float(vh[:, 2].min()) >= neck_z - 0.03:
        return {"skipped": True, "reason": "short_hair"}

    z_lo = neck_z + 0.01
    z_hi = top_z - 0.058
    y_hi = head_cy + 0.035
    active_mask = (vh[:, 2] >= z_lo) & (vh[:, 2] <= z_hi) & (vh[:, 1] <= y_hi)
    act_idx = np.flatnonzero(active_mask)
    if len(act_idx) == 0:
        return {"skipped": True, "reason": "no_face_side_verts"}

    h_vs = [head_obj.matrix_world @ v.co for v in head_obj.data.vertices]
    h_ps = [p.vertices[:] for p in head_obj.data.polygons]
    head_tree = BVHTree.FromPolygons(h_vs, h_ps)

    act_pts = vh[act_idx]
    vox_size = 0.008
    keys = np.floor(act_pts / vox_size).astype(np.int32)
    uniq_keys, inv = np.unique(keys, axis=0, return_inverse=True)
    n_vox = len(uniq_keys)
    counts = np.bincount(inv, minlength=n_vox).astype(np.float32)
    centers = np.zeros((n_vox, 3), dtype=np.float32)
    for ax in range(3):
        centers[:, ax] = np.bincount(inv, weights=act_pts[:, ax], minlength=n_vox) / np.maximum(counts, 1.0)

    spread_r = 0.024
    diff_c = centers[:, None, :] - centers[None, :, :]
    dist2_c = (diff_c * diff_c).sum(axis=2)
    sigma2 = (spread_r * 0.45) ** 2
    W_loc = np.where(dist2_c <= spread_r * spread_r, np.exp(-0.5 * dist2_c / sigma2), 0.0).astype(np.float32)
    W_loc_norm = W_loc / np.maximum(W_loc.sum(axis=1, keepdims=True), 1e-8)

    w_top = _smoothstep((z_hi - centers[:, 2]) / 0.025)
    w_bot = _smoothstep((centers[:, 2] - z_lo) / 0.025)
    w_back = _smoothstep((y_hi - centers[:, 1]) / 0.022)
    zone_w = (w_top * w_bot * w_back).astype(np.float32)

    cur_c = centers.copy()
    total_disp = np.zeros((n_vox, 3), dtype=np.float32)
    for _it in range(6):
        step_push = np.zeros((n_vox, 3), dtype=np.float32)
        for vi in range(n_vox):
            if zone_w[vi] <= 1e-4:
                continue
            p = Vector(cur_c[vi].tolist())
            loc, nrm, _, _ = head_tree.find_nearest(p, 0.035)
            if loc is None:
                continue
            sd = float((p - loc).dot(nrm))
            if sd < clearance_m:
                need = clearance_m - sd
                dir_v = np.array([nrm.x, nrm.y, nrm.z], dtype=np.float32)
                if sd < -0.004:
                    rad = np.array([cur_c[vi, 0], cur_c[vi, 1] - head_cy, 0.0], dtype=np.float32)
                    rn = float(np.linalg.norm(rad))
                    if rn > 1e-4:
                        rad /= rn
                        if float(np.dot(dir_v, rad)) < 0.25:
                            dir_v = rad
                dir_v[2] = float(np.clip(dir_v[2], -0.15, 0.20))
                dn = float(np.linalg.norm(dir_v))
                if dn > 1e-6:
                    dir_v /= dn
                step_push[vi] = dir_v * min(need, 0.014) * zone_w[vi]

        if float(np.linalg.norm(step_push, axis=1).max()) < 0.0005:
            break
        smooth_push = W_loc_norm @ step_push
        mag_raw = np.linalg.norm(step_push, axis=1, keepdims=True)
        mag_sm = np.linalg.norm(smooth_push, axis=1, keepdims=True)
        neigh_max = np.zeros_like(step_push)
        for ax in range(3):
            pos_part = np.maximum(step_push[:, ax], 0.0)
            neg_part = np.minimum(step_push[:, ax], 0.0)
            max_p = (W_loc * pos_part[None, :]).max(axis=1)
            min_n = (W_loc * neg_part[None, :]).min(axis=1)
            neigh_max[:, ax] = np.where(max_p >= -min_n, max_p, min_n)
        combined = np.where(
            mag_raw > 1e-4,
            np.maximum(mag_raw, mag_sm) * (step_push / np.maximum(mag_raw, 1e-6)),
            neigh_max * 0.90,
        )
        combined = W_loc_norm @ combined
        combined *= zone_w[:, None]
        cur_c += combined
        total_disp += combined

    total_disp = W_loc_norm @ total_disp
    vh_disp = total_disp[inv]
    v_w = (
        _smoothstep((z_hi - act_pts[:, 2]) / 0.025)
        * _smoothstep((act_pts[:, 2] - z_lo) / 0.025)
        * _smoothstep((y_hi - act_pts[:, 1]) / 0.022)
    ).astype(np.float32)
    vh[act_idx] = act_pts + vh_disp * v_w[:, None]
    hair.data.vertices.foreach_set("co", vh.astype(np.float32).ravel())
    hair.data.update()

    disp_mm = np.linalg.norm(total_disp, axis=1) * 1000.0
    return {
        "voxels": n_vox,
        "max_push_mm": round(float(disp_mm.max()) if len(disp_mm) else 0.0, 1),
        "pushed_voxels": int((disp_mm > 0.8).sum()),
    }


def ensure_hair_crown_clearance(
    hair: bpy.types.Object,
    head_obj: bpy.types.Object,
    lm: dict[str, float],
    head_cy: float,
    scalp_recess_m: float = 0.0040,
    min_clearance_m: float = 0.0020,
) -> dict[str, Any]:
    """僅微幅抬起仍低於內縮後頭皮的極局部深度分線凹槽，消除無帽露頭皮同時保持原始渾圓頭頂輪廓。"""
    vh = nm.verts(hair)
    top_z = float(lm["top"])
    active_mask = vh[:, 2] >= top_z - 0.11
    act_idx = np.flatnonzero(active_mask)
    if len(act_idx) == 0:
        return {"skipped": True, "reason": "no_crown_verts"}

    h_co = nm.verts(head_obj)
    h_nrm = nm.normals(head_obj)
    t_f = np.clip((h_co[:, 1] - (-0.05)) / 0.05, 0.0, 1.0)
    t_b = np.clip((h_co[:, 1] - 0.0) / 0.045, 0.0, 1.0)
    zf_f = (top_z - 0.068) * (1.0 - t_f) + (top_z - 0.088) * t_f
    zf = np.where(h_co[:, 1] <= 0.0, zf_f, (top_z - 0.088) * (1.0 - t_b) + (top_z - 0.172) * t_b)
    ear_ex = (np.abs(h_co[:, 0]) > 0.068) & (h_co[:, 2] < top_z - 0.072)
    in_scalp = (h_co[:, 2] >= zf) & (~ear_ex)
    recess_w = _smoothstep((h_co[:, 2] - zf) / 0.015) * (~ear_ex).astype(np.float32)
    h_recessed = h_co - h_nrm * (scalp_recess_m * recess_w[:, None])
    h_ps = [p.vertices[:] for p in head_obj.data.polygons]
    head_tree = BVHTree.FromPolygons([Vector(p.tolist()) for p in h_recessed], h_ps)

    act_pts = vh[act_idx]
    vox_size = 0.007
    keys = np.floor(act_pts / vox_size).astype(np.int32)
    uniq_keys, inv = np.unique(keys, axis=0, return_inverse=True)
    n_vox = len(uniq_keys)
    counts = np.bincount(inv, minlength=n_vox).astype(np.float32)
    centers = np.zeros((n_vox, 3), dtype=np.float32)
    for ax in range(3):
        centers[:, ax] = np.bincount(inv, weights=act_pts[:, ax], minlength=n_vox) / np.maximum(counts, 1.0)

    spread_r = 0.016
    diff_c = centers[:, None, :] - centers[None, :, :]
    dist2_c = (diff_c * diff_c).sum(axis=2)
    sigma2 = (spread_r * 0.45) ** 2
    W_loc = np.where(dist2_c <= spread_r * spread_r, np.exp(-0.5 * dist2_c / sigma2), 0.0).astype(np.float32)
    W_loc_norm = W_loc / np.maximum(W_loc.sum(axis=1, keepdims=True), 1e-8)

    z_w = _smoothstep((centers[:, 2] - (top_z - 0.105)) / 0.020).astype(np.float32)
    hc = np.array([0.0, head_cy, top_z - 0.115], dtype=np.float32)
    cur_c = centers.copy()
    total_disp = np.zeros((n_vox, 3), dtype=np.float32)
    for _it in range(4):
        step_push = np.zeros((n_vox, 3), dtype=np.float32)
        for vi in range(n_vox):
            if z_w[vi] <= 1e-4:
                continue
            p = Vector(cur_c[vi].tolist())
            loc, nrm, _, _ = head_tree.find_nearest(p, 0.022)
            if loc is None:
                continue
            sd = float((p - loc).dot(nrm))
            if sd < min_clearance_m:
                need = min_clearance_m - sd
                dir_v = np.array([nrm.x, nrm.y, nrm.z], dtype=np.float32)
                rad = cur_c[vi] - hc
                rn = float(np.linalg.norm(rad))
                if rn > 1e-4:
                    rad /= rn
                    if float(np.dot(dir_v, rad)) < 0.35:
                        dir_v = rad
                step_push[vi] = dir_v * min(need, 0.004) * z_w[vi]
        if float(np.linalg.norm(step_push, axis=1).max()) < 0.0002:
            break
        # 僅溫和局部平滑（不對整個頭頂做全域膨脹），維持原有自然渾圓頭型
        smooth_push = W_loc_norm @ step_push
        mag_raw = np.linalg.norm(step_push, axis=1, keepdims=True)
        combined = np.where(mag_raw > 1e-4, step_push, smooth_push * 0.75)
        combined = W_loc_norm @ combined
        combined *= z_w[:, None]
        cur_c += combined
        total_disp += combined

    total_disp = W_loc_norm @ total_disp
    vh_disp = total_disp[inv]
    v_zw = _smoothstep((act_pts[:, 2] - (top_z - 0.105)) / 0.020).astype(np.float32)
    vh[act_idx] = act_pts + vh_disp * v_zw[:, None]
    hair.data.vertices.foreach_set("co", vh.astype(np.float32).ravel())
    hair.data.update()

    disp_mm = np.linalg.norm(total_disp, axis=1) * 1000.0
    return {
        "voxels": n_vox,
        "scalp_verts_checked": int(in_scalp.sum()),
        "max_push_mm": round(float(disp_mm.max()) if len(disp_mm) else 0.0, 1),
        "pushed_voxels": int((disp_mm > 0.4).sum()),
    }


def _load_shared_landmarks(shared_dir: pathlib.Path) -> dict[str, Any]:
    lm_path = shared_dir / "body_landmarks.json"
    if not lm_path.is_file():
        raise FileNotFoundError(f"找不到共用身體地標檔，請先執行 body 部件的 normalize_fit：{lm_path}")
    return json.loads(lm_path.read_text(encoding="utf-8"))


def main() -> int:
    argv = sys.argv[sys.argv.index("--") + 1 :]
    recipe_path = pathlib.Path(argv[0]).resolve()
    art_override = argv[2] if len(argv) >= 3 and argv[1] == "--art-source" else None
    loaded = pr.load_recipe(recipe_path, art_source_override=art_override)
    rec = loaded["recipe"]
    work = pathlib.Path(loaded["meta"]["work_dir"])
    shared_dir = nm.shared_body_dir(loaded)
    shared_dir.mkdir(parents=True, exist_ok=True)

    rid = rec["id"]
    slot = rec["slot"]
    src = rec["source"]
    fit_cfg = rec.get("fit", {})
    method = fit_cfg.get("method", "")
    raw_glb = pathlib.Path(src["raw_glb"]).resolve()
    front = src.get("front_axis", "+x")

    fit_dir = work / "fit"
    fit_dir.mkdir(parents=True, exist_ok=True)
    out_blend = fit_dir / f"{rid}.blend"
    report_path = fit_dir / f"{rid}_fit_report.json"

    rng = np.random.default_rng(11)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    report: dict[str, Any] = {"id": rid, "slot": slot, "method": method}

    if slot == "body" or method == "base_body_normalize":
        height = float(fit_cfg.get("height_m", 1.70))
        body = nm.import_one(raw_glb, "body")
        nm.to_front_minus_y(body, front)
        sb = nm.normalize_body_height(body, height)
        vb = nm.verts(body)
        lm = nm.body_landmarks(vb, height)
        report["height_m"] = height
        report["body_scale"] = round(sb, 5)
        report["landmarks"] = {k: round(v, 4) for k, v in lm.items()}
        nm.pack_all_images()
        bpy.ops.wm.save_as_mainfile(filepath=str(shared_dir / "body_ref.blend"))
        (shared_dir / "body_landmarks.json").write_text(
            json.dumps({"height_m": height, "landmarks": lm}, ensure_ascii=False, indent=2) + "\n",
            encoding="utf-8",
        )
        bpy.ops.wm.save_as_mainfile(filepath=str(out_blend))

    elif slot == "head" or method == "head_trimmed_icp_neck_bridge":
        lm_doc = _load_shared_landmarks(shared_dir)
        lm = lm_doc["landmarks"]
        body = nm.append_object(shared_dir / "body_ref.blend", "body", "body")
        vb = nm.verts(body)
        nb = nm.normals(body)

        head = nm.import_one(raw_glb, "head")
        nm.to_front_minus_y(head, front)
        vh = nm.verts(head)
        top_h = float(vh[:, 2].max())
        s0 = nm.head_max_width(vb, lm["top"], nm.HEAD_REGION_M) / nm.head_max_width(
            vh, top_h, float(np.ptp(vh[:, 2])) * 0.45
        )
        reg_b = vb[vb[:, 2] > lm["top"] - nm.HEAD_REGION_M]
        nreg_b = nb[vb[:, 2] > lm["top"] - nm.HEAD_REGION_M]
        reg_h = vh[vh[:, 2] > top_h - nm.HEAD_REGION_M / s0]
        t0 = np.array([reg_b[:, 0].mean(), reg_b[:, 1].mean(), lm["top"]]) - s0 * np.array(
            [reg_h[:, 0].mean(), reg_h[:, 1].mean(), top_h]
        )
        sel = rng.choice(len(reg_b), min(SAMPLES_DST, len(reg_b)), replace=False)
        hres = icp(nm.sample(rng, reg_h, SAMPLES_SRC), reg_b[sel], nreg_b[sel], s0, t0, 0.7)
        head.data.transform(nm.to_matrix(hres["s"], hres["r"], hres["t"]))
        vh = nm.verts(head)

        prof = []
        for z in np.arange(lm["top"] - 0.27, lm["top"] - 0.215, 0.0025):
            rb_, rh_ = nm.ring_radius(vb, z, 0.003), nm.ring_radius(vh, z, 0.003)
            prof.append((abs(rh_ - rb_), float(z), rb_, rh_))
        best_cut = min(prof)
        z_cut = best_cut[1]
        report["head"] = {
            "scale": round(float(hres["s"]), 5),
            "trimmed_median_mm": round(hres["trimmed_med"] * 1000, 2),
        }
        report["neck"] = {
            "z_cut": round(z_cut, 4),
            "body_radius_mm": round(best_cut[2] * 1000, 1),
            "head_radius_mm": round(best_cut[3] * 1000, 1),
        }

        # 儲存完整對齊的頭給髮型／頭飾當參考，再切脖子存成 fit/<head>.blend（含切開的 body 與 head）
        nm.pack_all_images()
        body.hide_viewport = True
        bpy.ops.wm.save_as_mainfile(filepath=str(shared_dir / "head_ref.blend"))
        body.hide_viewport = False
        lm_doc["z_cut"] = z_cut
        (shared_dir / "body_landmarks.json").write_text(
            json.dumps(lm_doc, ensure_ascii=False, indent=2) + "\n",
            encoding="utf-8",
        )
        nm.cut(body, z_cut, keep_above=False)
        nm.cut(head, z_cut - 0.015, keep_above=True)
        bpy.ops.wm.save_as_mainfile(filepath=str(out_blend))

    elif slot == "hair" or method == "hair_scale_sweep":
        lm_doc = _load_shared_landmarks(shared_dir)
        lm = lm_doc["landmarks"]
        head = nm.append_object(shared_dir / "head_ref.blend", "head", "head_ref")
        vh = nm.verts(head)
        nh = nm.normals(head)

        hair = nm.import_one(raw_glb, rid)
        nm.to_front_minus_y(hair, front)
        vhair = nm.verts(hair)
        scalp = vh[:, 2] > lm["top"] - 0.11
        head_w = float(np.ptp(vh[scalp][:, 0]))
        h_hair = float(np.ptp(vhair[:, 2]))
        z_hi_hair = float(vhair[:, 2].max())
        top_band = vhair[vhair[:, 2] >= z_hi_hair - h_hair * 0.18]
        top_w = float(np.ptp(top_band[:, 0])) if len(top_band) >= 30 else float(np.ptp(vhair[:, 0]))
        fit_sub: np.ndarray | None = None
        if h_hair > top_w * 1.45:
            # 過肩長髮：只以頭冠段量寬度與做 ICP 對齊，避免下方寬大波浪拉偏縮放與頭位
            fit_sub = vhair[:, 2] >= z_hi_hair - top_w * 0.68
            crown_w = float(np.ptp(vhair[fit_sub][:, 0]))
        else:
            crown_w = float(np.ptp(vhair[:, 0]))
        init = head_w / max(crown_w, 1e-6)
        crown = vh[scalp][:, 2] > lm["top"] - 0.06
        lo_s, hi_s = fit_cfg.get("scale_range", [1.0, 1.35])
        steps = max(int(fit_cfg.get("steps", 8)), 2)
        muls = tuple(round(float(x), 4) for x in np.linspace(lo_s, hi_s, min(steps, 8)))
        offset = float(fit_cfg.get("offset_m", 0.003))
        report["fit"] = fit_mesh(
            rng,
            hair,
            vh[scalp],
            nh[scalp],
            init,
            "top",
            lm["top"] + 0.012,
            0.4,
            offset,
            cover=crown,
            muls=muls,
            fix_scale=True,
            fit_subset=fit_sub,
        )
        head_cy = float((vh[scalp, 1].min() + vh[scalp, 1].max()) * 0.5)
        if fit_cfg.get("crown_clearance", True):
            report["crown_clearance"] = ensure_hair_crown_clearance(
                hair,
                head,
                lm,
                head_cy,
                scalp_recess_m=float(fit_cfg.get("scalp_recess_m", 0.0040)),
                min_clearance_m=float(fit_cfg.get("crown_clearance_m", 0.0020)),
            )
        if fit_cfg.get("drape_over_body", True):
            report["face_ear_declip"] = declip_hair_face_ears(
                hair, head, lm, head_cy, clearance_m=float(fit_cfg.get("face_clearance_m", 0.0045))
            )
            report["drape"] = drape_long_hair_over_body(
                hair, shared_dir, work.parent, lm, head_cy, fit_cfg
            )
        bpy.data.objects.remove(head, do_unlink=True)
        nm.pack_all_images()
        bpy.ops.wm.save_as_mainfile(filepath=str(out_blend))

    elif slot == "headgear" or method == "headgear_crown_fit":
        lm_doc = _load_shared_landmarks(shared_dir)
        lm = lm_doc["landmarks"]
        head = nm.append_object(shared_dir / "head_ref.blend", "head", "head_ref")
        vh = nm.verts(head)

        hat = nm.import_one(raw_glb, rid)
        nm.to_front_minus_y(hat, front)
        report["fit"] = fit_headgear_crown(hat, vh, float(lm["top"]), fit_cfg)
        bpy.data.objects.remove(head, do_unlink=True)
        nm.pack_all_images()
        bpy.ops.wm.save_as_mainfile(filepath=str(out_blend))

    elif slot in ("top", "bottom") or method == "garment_icp_cover":
        lm_doc = _load_shared_landmarks(shared_dir)
        lm = lm_doc["landmarks"]
        height = float(lm_doc["height_m"])
        body = nm.append_object(shared_dir / "body_ref.blend", "body", "body_ref")
        vb = nm.verts(body)
        nb = nm.normals(body)

        obj = nm.import_one(raw_glb, rid)
        nm.to_front_minus_y(obj, front)
        v = nm.verts(obj)
        offset = float(fit_cfg.get("layer_offset_m", 0.004))
        if slot == "top":
            init = ((lm["neck_mid"] + 0.02) - (lm["waist"] - 0.12)) / max(float(np.ptp(v[:, 2])), 1e-6)
            cover = (vb[:, 2] > lm["waist"]) & (vb[:, 2] < lm["neck_mid"] - 0.03) & (np.abs(vb[:, 0]) < 0.14)
            anchor_z = lm["neck_mid"] + 0.02
        else:
            init = ((lm["waist"] + 0.01) - (lm["ankle"] - 0.01)) / max(float(np.ptp(v[:, 2])), 1e-6)
            cover = (vb[:, 2] > lm["waist"] - 0.25) & (vb[:, 2] < lm["waist"]) & (np.abs(vb[:, 0]) < 0.2)
            anchor_z = lm["waist"] + 0.01

        report["fit"] = fit_mesh(rng, obj, vb, nb, init, "top", anchor_z, 0.5, min(offset, 0.004), cover=cover)
        if fit_cfg.get("auto_align_sleeves"):
            report["sleeves"] = repose_sleeves(obj, vb, lm)
        if fit_cfg.get("auto_align_legs"):
            report["legs"] = repose_legs(obj, vb, height)
        bpy.data.objects.remove(body, do_unlink=True)
        nm.pack_all_images()
        bpy.ops.wm.save_as_mainfile(filepath=str(out_blend))

    elif slot == "shoes" or method == "shoes_split_ground":
        lm_doc = _load_shared_landmarks(shared_dir)
        lm = lm_doc["landmarks"]
        body = nm.append_object(shared_dir / "body_ref.blend", "body", "body_ref")
        vb = nm.verts(body)
        nb = nm.normals(body)

        obj = nm.import_one(raw_glb, rid)
        nm.to_front_minus_y(obj, front)
        v = nm.verts(obj)
        ground_z = float(fit_cfg.get("ground_z_m", 0.0))
        mid_x = (v[:, 0].min() + v[:, 0].max()) / 2.0
        subs = {"right": v[:, 0] < mid_x, "left": v[:, 0] >= mid_x}
        report["shoes"] = {}
        for side, sign in (("right", -1.0), ("left", 1.0)):
            sub = subs[side]
            boot = v[sub]
            init = lm["foot_len"] * 1.08 / max(float(np.ptp(boot[:, 1])), 1e-6)
            foot = (vb[:, 2] < 0.10) & (vb[:, 0] * sign > 0)
            cover_foot = foot & (vb[:, 2] < 0.06)
            report["shoes"][side] = fit_mesh(
                rng,
                obj,
                vb,
                nb,
                init,
                "bottom",
                ground_z,
                0.5,
                0.004,
                cover=cover_foot,
                subset=sub,
                yaw_only=True,
                floor=ground_z,
                center_on=foot,
            )
            v = nm.verts(obj)
        bpy.data.objects.remove(body, do_unlink=True)
        nm.pack_all_images()
        bpy.ops.wm.save_as_mainfile(filepath=str(out_blend))

    else:
        raise SystemExit(f"尚未實作的對齊方法：{method}（slot={slot}）")

    report_path.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    log(f"{rid} 完成 → {out_blend}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
