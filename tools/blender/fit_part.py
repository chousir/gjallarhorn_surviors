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
from mathutils import Matrix  # noqa: E402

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
) -> dict[str, Any]:
    allv = nm.verts(obj)
    sel = np.ones(len(allv), bool) if subset is None else subset
    v = allv[sel]
    lo, hi = v.min(0), v.max(0)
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
        res = icp(nm.sample(rng, v, SAMPLES_SRC), dst, dst_n, s, t, keep, cov, yaw_only, floor, fix_scale)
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
        init = head_w / max(float(np.ptp(vhair[:, 0])), 1e-6)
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
        )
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
