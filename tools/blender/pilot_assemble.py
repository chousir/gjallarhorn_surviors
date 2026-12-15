"""角色試作：把身體、頭、頭髮、上衣、下衣、鞋子對齊組成一個角色，輸出量測與檢視算圖。

用法：
    blender --background --factory-startup --python tools/blender/pilot_assemble.py -- <設定.json>

設定（路徑都是絕對路徑）：
    {"out": "...", "height": 1.70, "front": "+x",
     "body": "...glb", "head": "...glb", "hair": "...glb",
     "top": "...glb", "bottom": "...glb", "shoes": "...glb"}

做法：
- 身體：轉成正面朝 -Y、縮放到身高、腳底在 z=0。量出脖子中段、腰（軀幹最窄處）、腳踝、腳長。
- 頭：同 pilot_fit_head.py（寬度初估 + 截尾 ICP）。切口選在下巴與脖子底之間、頭和身體脖子半徑最接近的高度。
- 頭髮對頭、衣服對身體：依部件的「地標」初估位置與縮放，再跑相似變換的截尾 ICP，
  目標點是身體（或頭）表面沿法線往外推幾公釐；試三個初始縮放，取分數最好的。
  分數 = 截尾後的距離中位數 + 穿進身體的點的比例 × 懲罰。
- 輸出 fit_parts.json、assembly.blend 與算圖。
"""

import json
import math
import pathlib
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

sys.dont_write_bytecode = True  # 不在 tools/ 留下 __pycache__（檔名閘門會擋）
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import pilot_fit_head as fh  # noqa: E402
import review_render as rr  # noqa: E402

SAMPLES_SRC = 3000
SAMPLES_DST = 12000
ICP_ITERS = 30
INSIDE_PENALTY = 0.05  # 每 100% 穿進身體的點，等於多 5 cm 的距離


def nearest(src: np.ndarray, dst: np.ndarray) -> tuple:
    idx = np.empty(len(src), dtype=np.int64)
    dist = np.empty(len(src))
    for a in range(0, len(src), 200):
        d = ((src[a : a + 200, None, :] - dst[None, :, :]) ** 2).sum(-1)
        j = d.argmin(1)
        idx[a : a + 200] = j
        dist[a : a + 200] = np.sqrt(d[np.arange(len(j)), j])
    return idx, dist


def normals(obj: bpy.types.Object) -> np.ndarray:
    n = np.empty(len(obj.data.vertices) * 3, dtype=np.float64)
    obj.data.vertex_normals.foreach_get("vector", n)
    return n.reshape(-1, 3)


def sample(rng, arr: np.ndarray, n: int) -> np.ndarray:
    return arr if len(arr) <= n else arr[rng.choice(len(arr), n, replace=False)]


def icp(src, dst, dst_n, s, t, keep, cover=None, yaw_only=False, floor=None, fix_scale=False) -> dict:
    """相似變換的截尾 ICP。

    cover：必須被部件蓋住的目標點（例如頭頂、軀幹）。每輪也從這些點找最近的部件點，一起解變換，
    避免部件縮小到只貼著一部分。yaw_only：只留繞 Z 的旋轉。floor：部件最低點固定在這個高度。
    """
    r = np.eye(3)
    for _ in range(ICP_ITERS):
        cur = (s * (r @ src.T)).T + t
        idx, dist = nearest(cur, dst)
        k = dist <= np.quantile(dist, keep)
        a, b = cur[k], dst[idx[k]]
        if cover is not None:
            cidx, cdist = nearest(cover, cur)
            ck = cdist <= np.quantile(cdist, 0.9)
            a = np.concatenate([a, cur[cidx[ck]]])
            b = np.concatenate([b, cover[ck]])
        ds, dr, dt = fh.umeyama(a, b)
        if fix_scale:
            ds, dt = 1.0, b.mean(0) - dr @ a.mean(0)
        s, r, t = ds * s, dr @ r, ds * (dr @ t) + dt
        if yaw_only:
            yaw = math.atan2(r[1, 0], r[0, 0])
            r = np.array([[math.cos(yaw), -math.sin(yaw), 0], [math.sin(yaw), math.cos(yaw), 0], [0, 0, 1]])
        if floor is not None:
            t[2] += floor - float(((s * (r @ src.T)).T + t)[:, 2].min())
    cur = (s * (r @ src.T)).T + t
    idx, dist = nearest(cur, dst)
    signed = ((cur - dst[idx]) * dst_n[idx]).sum(1)
    inside = float((signed < -0.004).mean())
    trimmed = float(np.median(dist[dist <= np.quantile(dist, keep)]))
    cov_med = None
    if cover is not None:
        _, cdist = nearest(cover, cur)
        cov_med = float(np.median(cdist))
    score = trimmed + inside * INSIDE_PENALTY + (cov_med or 0.0)
    return {"s": s, "r": r, "t": t, "inside": inside, "trimmed_med": trimmed, "cover_med": cov_med, "score": score}


def to_matrix(s: float, r: np.ndarray, t: np.ndarray) -> Matrix:
    m = Matrix.Identity(4)
    for i in range(3):
        for j in range(3):
            m[i][j] = s * r[i, j]
        m[i][3] = float(t[i])
    return m


def body_landmarks(vb: np.ndarray, height: float) -> dict:
    top = float(vb[:, 2].max())
    torso = vb[np.abs(vb[:, 0]) < 0.17]
    best = (1e9, 0.0)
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
        "foot_len": float(np.ptp(feet[:, 1])),
    }


def fit_part(rng, obj, target_v, target_n, init_s, anchor, anchor_z, keep, offset, cover=None,
             subset=None, yaw_only=False, floor=None, center_on=None, muls=(0.92, 1.0, 1.08),
             fix_scale=False) -> dict:
    allv = fh.verts(obj)
    sel = np.ones(len(allv), bool) if subset is None else subset
    v = allv[sel]
    lo, hi = v.min(0), v.max(0)
    center = (lo + hi) / 2
    tgt = target_v + target_n * offset
    cov = None
    if cover is not None:
        cov = sample(rng, target_v[cover] + target_n[cover] * offset, 2500)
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
        if len(idx) > SAMPLES_DST:
            idx = rng.choice(idx, SAMPLES_DST, replace=False)
        dst, dst_n = tgt[idx], target_n[idx]
        t = np.array([float(dst[:, 0].mean()) - center[0] * s, float(dst[:, 1].mean()) - center[1] * s, tz])
        res = icp(sample(rng, v, SAMPLES_SRC), dst, dst_n, s, t, keep, cov, yaw_only, floor, fix_scale)
        res["mul"] = mul
        results.append(res)
    best = min(results, key=lambda x: x["score"])
    new = (best["s"] * (best["r"] @ v.T)).T + best["t"]
    allv[sel] = new
    obj.data.vertices.foreach_set("co", allv.astype(np.float32).ravel())
    obj.data.update()
    euler = Matrix([list(row) for row in best["r"]]).to_euler()
    return {
        "init_scale": round(init_s, 5),
        "scale": round(float(best["s"]), 5),
        "rotation_deg": [round(math.degrees(x), 2) for x in euler],
        "translation_m": [round(float(x), 4) for x in best["t"]],
        "trimmed_median_mm": round(best["trimmed_med"] * 1000, 2),
        "cover_median_mm": None if best["cover_med"] is None else round(best["cover_med"] * 1000, 2),
        "inside_pct": round(best["inside"] * 100, 2),
        "tried": [
            {"mul": round(x["mul"], 3), "score_mm": round(x["score"] * 1000, 2), "inside_pct": round(x["inside"] * 100, 2)}
            for x in results
        ],
    }


def axis_xz(pts: np.ndarray) -> tuple:
    """XZ 平面上的主軸：回傳 (中心, 往下的單位方向)。"""
    c = pts[:, [0, 2]].mean(0)
    _, _, vt = np.linalg.svd(pts[:, [0, 2]] - c, full_matrices=False)
    d = vt[0] if vt[0][1] < 0 else -vt[0]
    return c, d


def smoothstep(x: np.ndarray) -> np.ndarray:
    x = np.clip(x, 0.0, 1.0)
    return x * x * (3 - 2 * x)


def limb_centers(pts: np.ndarray, sign: float, z_lo: float, z_hi: float, gap: float = 0.015) -> np.ndarray:
    """逐層（1 cm）取最外側那一段的中心 (x, z)：手臂與軀幹分開的高度，最外側那段就是手臂（或袖子）。"""
    out = []
    side = pts[pts[:, 0] * sign > 0.03]
    for z in np.arange(z_lo, z_hi, 0.01):
        xs = np.sort(side[np.abs(side[:, 2] - z) < 0.005][:, 0] * sign)
        if len(xs) < 10:
            continue
        cut = np.flatnonzero(np.diff(xs) > gap)
        if len(cut) == 0:
            continue  # 這一層手臂和軀幹連在一起
        run = xs[cut[-1] + 1 :]
        out.append(((run[0] + run[-1]) / 2 * sign, z))
    return np.array(out)


def line_angle(c: np.ndarray) -> tuple:
    """中心點擬合 x = a·z + b；回傳 (和垂直線的夾角°（往外為正，不分左右）, a, b)。"""
    a, b = np.polyfit(c[:, 1], c[:, 0], 1)
    return math.degrees(math.atan(abs(a))), float(a), float(b)


def repose_sleeves(obj, vb: np.ndarray, lm: dict) -> dict:
    """袖子和手臂的角度不同（參考圖的姿勢不一樣）：袖子繞肩膀轉到手臂的角度，轉完再量一次殘差。

    主軸：腋下到腰之間逐層取最外側那段的中心（limb_centers），和 tools/tripo/check_pose.py 的 2D 量法相同。
    肩點 = 身體手臂主軸在肩高的位置。權重：從肩點看出去和垂直線的夾角 6°→16° 漸增（軀幹側面不動），
    沿袖子方向離肩點 -3 cm→+7 cm 漸增（肩頭不動）。只在 XZ 平面（正面看）轉。
    """
    v = fh.verts(obj)
    shoulder_z = lm["top"] - 0.31 * lm["top"] / 1.70
    z_lo, z_hi = lm["waist"] - 0.05, shoulder_z - 0.10
    out = {}
    for side, sign in (("right", -1.0), ("left", 1.0)):
        ca = limb_centers(vb, sign, z_lo, z_hi)
        cs = limb_centers(v, sign, z_lo, z_hi)
        if len(ca) < 5 or len(cs) < 5:
            out[side] = {"skipped": True, "arm_rows": len(ca), "sleeve_rows": len(cs)}
            continue
        arm_deg, aa, ba = line_angle(ca)
        slv_deg, as_, bs = line_angle(cs)
        pivot = np.array([aa * shoulder_z + ba, shoulder_z])
        da = np.array([-aa, -1.0]) / math.hypot(aa, 1.0)  # 往下的方向
        ds_ = np.array([-as_, -1.0]) / math.hypot(as_, 1.0)
        phi = math.atan2(ds_[0] * da[1] - ds_[1] * da[0], ds_[0] * da[0] + ds_[1] * da[1])
        rel = v[:, [0, 2]] - pivot
        along = rel @ ds_
        ang = np.degrees(np.arctan2(np.abs(rel[:, 0]), -rel[:, 1]))
        outward = rel[:, 0] * sign > 0
        w = smoothstep((ang - 6.0) / 10.0) * smoothstep((along + 0.03) / 0.10) * outward
        c, s_ = np.cos(phi * w), np.sin(phi * w)
        x = c * rel[:, 0] - s_ * rel[:, 1]
        z = s_ * rel[:, 0] + c * rel[:, 1]
        v[:, 0] = np.where(w > 0, pivot[0] + x, v[:, 0])
        v[:, 2] = np.where(w > 0, pivot[1] + z, v[:, 2])
        after = limb_centers(v, sign, z_lo, z_hi)
        out[side] = {
            "arm_deg": round(arm_deg, 1),
            "sleeve_deg": round(slv_deg, 1),
            "rotated_deg": round(math.degrees(phi), 1),
            "residual_deg": round(line_angle(after)[0] - arm_deg, 1) if len(after) >= 5 else None,
            "pivot_xz": [round(float(pivot[0]), 3), round(float(pivot[1]), 3)],
            "rows": [len(ca), len(cs)],
            "moved_verts_pct": round(float((w > 0.01).mean()) * 100, 1),
        }
    obj.data.vertices.foreach_set("co", v.astype(np.float32).ravel())
    obj.data.update()
    return out


def repose_legs(obj, vb: np.ndarray, height: float) -> dict:
    """褲管和腿的站姿不同：褲管繞髖關節（正面看）轉到腿的角度。

    腿與褲管的主軸都只取膝蓋以下（下衣在膝蓋以上有圍裙片與側片）。權重：胯下往下 12 cm 漸增，
    中線兩側 5 cm 內漸增（前後的圍裙片中間不撕開）。
    """
    v = fh.verts(obj)
    hip_z, crotch_z = 0.53 * height, 0.47 * height
    lo_z = float(v[:, 2].min()) + 0.02
    out = {}
    for side, sign in (("right", -1.0), ("left", 1.0)):
        leg = vb[(vb[:, 0] * sign > 0.03) & (vb[:, 2] > lo_z) & (vb[:, 2] < 0.26 * height)]
        pant = v[(v[:, 0] * sign > 0.03) & (v[:, 2] > lo_z) & (v[:, 2] < 0.26 * height)]
        if len(leg) < 50 or len(pant) < 50:
            out[side] = {"skipped": True}
            continue
        cl, dl = axis_xz(leg)
        cp, dp = axis_xz(pant)
        pivot = cl + (hip_z - cl[1]) / dl[1] * dl
        # 褲管的主軸換成通過髖關節、方向同 dp 的線，再算要轉的角度：用褲管中心相對髖關節的方向
        dir_p = (cp - pivot) / np.linalg.norm(cp - pivot)
        dir_l = (cl - pivot) / np.linalg.norm(cl - pivot)
        phi = math.atan2(dir_p[0] * dir_l[1] - dir_p[1] * dir_l[0], dir_p[0] * dir_l[0] + dir_p[1] * dir_l[1])
        rel = v[:, [0, 2]] - pivot
        w = smoothstep((crotch_z - v[:, 2]) / 0.12) * smoothstep(v[:, 0] * sign / 0.05)
        c, s_ = np.cos(phi * w), np.sin(phi * w)
        x = c * rel[:, 0] - s_ * rel[:, 1]
        z = s_ * rel[:, 0] + c * rel[:, 1]
        v[:, 0] = np.where(w > 0, pivot[0] + x, v[:, 0])
        v[:, 2] = np.where(w > 0, pivot[1] + z, v[:, 2])
        out[side] = {
            "leg_center_x": round(float(cl[0]), 3),
            "pant_center_x": round(float(cp[0]), 3),
            "rotated_deg": round(math.degrees(phi), 1),
            "pivot_xz": [round(float(pivot[0]), 3), round(float(pivot[1]), 3)],
        }
    obj.data.vertices.foreach_set("co", v.astype(np.float32).ravel())
    obj.data.update()
    return out


def hide_body(body, garments: list, z_max: float, out_m: float = 0.025, in_m: float = 0.03) -> dict:
    """刪掉被衣服蓋住或穿出衣服的身體頂點：沿法線往外 out_m 內、或往內 in_m 內碰到衣服就刪。"""
    depsgraph = bpy.context.evaluated_depsgraph_get()
    trees = [BVHTree.FromObject(g, depsgraph) for g in garments]
    me = body.data
    co = fh.verts(body)
    n = normals(body)
    gone = np.zeros(len(co), bool)
    for i in np.flatnonzero(co[:, 2] < z_max):
        p, d = Vector(co[i]), Vector(n[i])
        for t in trees:
            if t.ray_cast(p, d, out_m)[0] is not None or t.ray_cast(p, -d, in_m)[0] is not None:
                gone[i] = True
                break
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.verts.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[bm.verts[i] for i in np.flatnonzero(gone)], context="VERTS")
    bm.to_mesh(me)
    bm.free()
    return {"deleted_verts": int(gone.sum()), "deleted_pct": round(float(gone.mean()) * 100, 1)}


def leg_spacing(obj, vb: np.ndarray) -> dict:
    """褲腳與身體腳踝的左右中心（z 0.08～0.14 m），量站姿差多少。"""
    v = fh.verts(obj)
    res = {}
    for name, pts in (("body", vb), ("bottom", v)):
        band = pts[(pts[:, 2] > 0.08) & (pts[:, 2] < 0.14)]
        if len(band) == 0:
            res[name] = None
            continue
        res[name] = [round(float(band[band[:, 0] < 0][:, 0].mean()), 3) if (band[:, 0] < 0).any() else None,
                     round(float(band[band[:, 0] >= 0][:, 0].mean()), 3) if (band[:, 0] >= 0).any() else None]
    return res


def cut(obj, z: float, keep_above: bool) -> None:
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    gone = [v for v in bm.verts if (v.co.z < z) == keep_above]
    bmesh.ops.delete(bm, geom=gone, context="VERTS")
    bm.to_mesh(obj.data)
    bm.free()


def main() -> int:
    cfg = json.loads(pathlib.Path(sys.argv[sys.argv.index("--") + 1]).read_text(encoding="utf-8"))
    out = pathlib.Path(cfg["out"])
    out.mkdir(parents=True, exist_ok=True)
    height = float(cfg.get("height", 1.70))
    front = cfg.get("front", "+x")
    rng = np.random.default_rng(11)
    bpy.ops.wm.read_factory_settings(use_empty=True)

    objs = {}
    for key in ("body", "head", "hair", "top", "bottom", "shoes"):
        if cfg.get(key):
            objs[key] = fh.import_one(pathlib.Path(cfg[key]), key)
            fh.to_front_minus_y(objs[key], front)

    body = objs["body"]
    vb = fh.verts(body)
    lo, hi = vb.min(0), vb.max(0)
    sb = height / (hi[2] - lo[2])
    body.data.transform(
        Matrix.Translation((-(lo[0] + hi[0]) / 2 * sb, -(lo[1] + hi[1]) / 2 * sb, -lo[2] * sb)) @ Matrix.Scale(sb, 4)
    )
    vb = fh.verts(body)
    nb = normals(body)
    lm = body_landmarks(vb, height)
    report = {"height_m": height, "body_scale": round(sb, 5), "landmarks": {k: round(v, 4) for k, v in lm.items()}}

    # 頭：寬度初估 + 截尾 ICP（只用頭頂到下巴）
    head = objs["head"]
    vh = fh.verts(head)
    top_h = float(vh[:, 2].max())
    s0 = fh.head_max_width(vb, lm["top"], fh.HEAD_REGION_M) / fh.head_max_width(vh, top_h, float(np.ptp(vh[:, 2])) * 0.45)
    reg_b = vb[vb[:, 2] > lm["top"] - fh.HEAD_REGION_M]
    nreg_b = nb[vb[:, 2] > lm["top"] - fh.HEAD_REGION_M]
    reg_h = vh[vh[:, 2] > top_h - fh.HEAD_REGION_M / s0]
    t0 = np.array([reg_b[:, 0].mean(), reg_b[:, 1].mean(), lm["top"]]) - s0 * np.array(
        [reg_h[:, 0].mean(), reg_h[:, 1].mean(), top_h]
    )
    sel = rng.choice(len(reg_b), min(SAMPLES_DST, len(reg_b)), replace=False)
    hres = icp(sample(rng, reg_h, SAMPLES_SRC), reg_b[sel], nreg_b[sel], s0, t0, 0.7)
    head.data.transform(to_matrix(hres["s"], hres["r"], hres["t"]))
    vh = fh.verts(head)
    nh = normals(head)
    report["head"] = {"scale": round(float(hres["s"]), 5), "trimmed_median_mm": round(hres["trimmed_med"] * 1000, 2)}

    # 脖子切口：下巴到脖子底之間，兩邊半徑最接近的高度
    prof = []
    for z in np.arange(lm["top"] - 0.27, lm["top"] - 0.215, 0.0025):
        rb_, rh_ = fh.ring_radius(vb, z, 0.003), fh.ring_radius(vh, z, 0.003)
        prof.append((abs(rh_ - rb_), float(z), rb_, rh_))
    best_cut = min(prof)
    z_cut = best_cut[1]
    report["neck"] = {
        "z_cut": round(z_cut, 4),
        "body_radius_mm": round(best_cut[2] * 1000, 1),
        "head_radius_mm": round(best_cut[3] * 1000, 1),
        "profile_mm": [[round(p[1], 4), round(p[2] * 1000, 1), round(p[3] * 1000, 1)] for p in prof[::4]],
    }

    # 頭髮對頭頂（耳朵以上），目標往外推 3 mm，保留最近的 40%（內側）
    if "hair" in objs:
        hair = objs["hair"]
        vhair = fh.verts(hair)
        scalp = vh[:, 2] > lm["top"] - 0.11
        head_w = float(np.ptp(vh[scalp][:, 0]))
        # 頭髮有厚度：讓 ICP 自己解縮放會把外層也拉向頭皮而縮小。改成固定縮放掃一輪（頭寬的 1.0～1.35 倍），
        # 每個縮放只解剛體，取「穿進頭 + 頭頂沒蓋到」最少的
        init = head_w / float(np.ptp(vhair[:, 0]))
        crown = vh[scalp][:, 2] > lm["top"] - 0.06
        report["hair"] = fit_part(
            rng, hair, vh[scalp], nh[scalp], init, "top", lm["top"] + 0.012, 0.4, 0.003, cover=crown,
            muls=tuple(np.round(np.arange(1.0, 1.36, 0.05), 3)), fix_scale=True,
        )

    if "top" in objs:
        o = objs["top"]
        v = fh.verts(o)
        init = ((lm["neck_mid"] + 0.02) - (lm["waist"] - 0.12)) / float(np.ptp(v[:, 2]))
        torso = (vb[:, 2] > lm["waist"]) & (vb[:, 2] < lm["neck_mid"] - 0.03) & (np.abs(vb[:, 0]) < 0.14)
        report["top"] = fit_part(rng, o, vb, nb, init, "top", lm["neck_mid"] + 0.02, 0.5, 0.004, cover=torso)
        report["top"]["sleeves"] = repose_sleeves(o, vb, lm)

    if "bottom" in objs:
        o = objs["bottom"]
        v = fh.verts(o)
        init = ((lm["waist"] + 0.01) - (lm["ankle"] - 0.01)) / float(np.ptp(v[:, 2]))
        hips = (vb[:, 2] > lm["waist"] - 0.25) & (vb[:, 2] < lm["waist"]) & (np.abs(vb[:, 0]) < 0.2)
        report["bottom"] = fit_part(rng, o, vb, nb, init, "top", lm["waist"] + 0.01, 0.5, 0.004, cover=hips)

    if "shoes" in objs:
        o = objs["shoes"]
        v = fh.verts(o)
        # 兩隻分開對：各自對自己的腳，鞋底固定在 z=0，只允許偏航
        report["shoes"] = {}
        mid_x = (v[:, 0].min() + v[:, 0].max()) / 2  # 先分好兩隻：對完一隻後中心會移動
        subs = {"right": v[:, 0] < mid_x, "left": v[:, 0] >= mid_x}
        for side, sign in (("right", -1.0), ("left", 1.0)):
            sub = subs[side]
            boot = v[sub]
            init = lm["foot_len"] * 1.08 / float(np.ptp(boot[:, 1]))
            foot = (vb[:, 2] < 0.10) & (vb[:, 0] * sign > 0)
            cover_foot = foot & (vb[:, 2] < 0.06)
            report["shoes"][side] = fit_part(
                rng, o, vb, nb, init, "bottom", 0.0, 0.5, 0.004, cover=cover_foot,
                subset=sub, yaw_only=True, floor=0.0, center_on=foot,
            )
            v = fh.verts(o)
    if "bottom" in objs:
        report["bottom"]["legs"] = repose_legs(objs["bottom"], vb, height)

    (out / "fit_parts.json").write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")
    print("ASSEMBLE", json.dumps(report, ensure_ascii=False))

    cut(body, z_cut, keep_above=False)
    # v4 的試驗：直接刪掉被衣服蓋住的身體。正式做法是 pilot_lod.py 的隱藏遮罩（身體不刪任何面），預設關閉
    if cfg.get("hide_body", False):
        gs = [objs[k] for k in ("top", "bottom", "shoes") if k in objs]
        report["hide_body"] = hide_body(body, gs, z_cut)
        (out / "fit_parts.json").write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")
        print("HIDE", json.dumps(report["hide_body"]))
    cut(head, z_cut - 0.015, keep_above=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(out / "assembly.blend"))

    scene = bpy.context.scene
    scene.render.resolution_x = 1024
    scene.render.resolution_y = 1024
    rr.setup_world(scene)
    fwd, left, back = Vector((0, -1, 0)), Vector((1, 0, 0)), Vector((0, 1, 0))
    q3 = Vector((0.65, -0.75, 0.12))
    mid = Vector((0, 0, height / 2))
    hc = Vector((0, float(vh[:, 1].mean()), lm["top"] - 0.12))
    wc = Vector((0, 0, lm["waist"]))
    fc = Vector((0, float(vb[vb[:, 2] < 0.1][:, 1].mean()), 0.08))
    shots = [
        ("full_front", mid, fwd, height * 1.08),
        ("full_left", mid, left, height * 1.08),
        ("full_back", mid, back, height * 1.08),
        ("full_3q", mid, q3, height * 1.08),
        ("head_3q", hc, q3, 0.36),
        ("head_front", hc, fwd, 0.36),
        ("head_back", hc, back, 0.36),
        ("waist_front", wc, fwd, 0.5),
        ("waist_left", wc, left, 0.5),
        ("feet_3q", fc, q3, 0.45),
    ]
    for mode in ("tex", "clay"):
        rr.set_engine(scene, mode)
        for name, c, d, size in shots:
            rr.make_camera(scene, c, d, size)
            rr.render(scene, out / f"{name}_{mode}.png")
    return 0


if __name__ == "__main__":
    sys.exit(main())
