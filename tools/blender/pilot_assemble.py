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


def icp(src: np.ndarray, dst: np.ndarray, dst_n: np.ndarray, s: float, t: np.ndarray, keep: float) -> dict:
    r = np.eye(3)
    for _ in range(ICP_ITERS):
        cur = (s * (r @ src.T)).T + t
        idx, dist = nearest(cur, dst)
        k = dist <= np.quantile(dist, keep)
        ds, dr, dt = fh.umeyama(cur[k], dst[idx[k]])
        s, r, t = ds * s, dr @ r, ds * (dr @ t) + dt
    cur = (s * (r @ src.T)).T + t
    idx, dist = nearest(cur, dst)
    signed = ((cur - dst[idx]) * dst_n[idx]).sum(1)
    inside = float((signed < -0.004).mean())
    trimmed = float(np.median(dist[dist <= np.quantile(dist, keep)]))
    return {"s": s, "r": r, "t": t, "inside": inside, "trimmed_med": trimmed, "score": trimmed + inside * INSIDE_PENALTY}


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


def fit_part(rng, obj, target_v, target_n, init_s: float, anchor: str, anchor_z: float, keep: float, offset: float) -> dict:
    v = fh.verts(obj)
    lo, hi = v.min(0), v.max(0)
    center = (lo + hi) / 2
    tgt = target_v + target_n * offset
    results = []
    for mul in (0.92, 1.0, 1.08):
        s = init_s * mul
        ref_z = hi[2] if anchor == "top" else lo[2]
        tz = anchor_z - ref_z * s
        # 依初估的高度挑出目標點，水平位置對齊這些點的中心
        z0, z1 = lo[2] * s + tz - 0.05, hi[2] * s + tz + 0.05
        idx = np.flatnonzero((tgt[:, 2] > z0) & (tgt[:, 2] < z1))
        if len(idx) > SAMPLES_DST:
            idx = rng.choice(idx, SAMPLES_DST, replace=False)
        dst, dst_n = tgt[idx], target_n[idx]
        t = np.array([float(dst[:, 0].mean()) - center[0] * s, float(dst[:, 1].mean()) - center[1] * s, tz])
        src = sample(rng, v, SAMPLES_SRC)
        res = icp(src, dst, dst_n, s, t, keep)
        res["mul"] = mul
        results.append(res)
    best = min(results, key=lambda x: x["score"])
    obj.data.transform(to_matrix(best["s"], best["r"], best["t"]))
    euler = Matrix([list(row) for row in best["r"]]).to_euler()
    return {
        "init_scale": round(init_s, 5),
        "scale": round(float(best["s"]), 5),
        "rotation_deg": [round(math.degrees(x), 2) for x in euler],
        "translation_m": [round(float(x), 4) for x in best["t"]],
        "trimmed_median_mm": round(best["trimmed_med"] * 1000, 2),
        "inside_pct": round(best["inside"] * 100, 2),
        "tried": [
            {"mul": x["mul"], "score_mm": round(x["score"] * 1000, 2), "inside_pct": round(x["inside"] * 100, 2)}
            for x in results
        ],
    }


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
        init = head_w * 1.25 / float(np.ptp(vhair[:, 0]))
        report["hair"] = fit_part(rng, hair, vh[scalp], nh[scalp], init, "top", lm["top"] + 0.012, 0.4, 0.003)

    if "top" in objs:
        o = objs["top"]
        v = fh.verts(o)
        init = ((lm["neck_mid"] + 0.02) - (lm["waist"] - 0.12)) / float(np.ptp(v[:, 2]))
        report["top"] = fit_part(rng, o, vb, nb, init, "top", lm["neck_mid"] + 0.02, 0.5, 0.004)

    if "bottom" in objs:
        o = objs["bottom"]
        v = fh.verts(o)
        init = ((lm["waist"] + 0.01) - (lm["ankle"] - 0.01)) / float(np.ptp(v[:, 2]))
        report["bottom"] = fit_part(rng, o, vb, nb, init, "top", lm["waist"] + 0.01, 0.5, 0.004)

    if "shoes" in objs:
        o = objs["shoes"]
        v = fh.verts(o)
        init = lm["foot_len"] * 1.08 / float(np.ptp(v[:, 1]))
        report["shoes"] = fit_part(rng, o, vb, nb, init, "bottom", 0.0, 0.5, 0.004)

    (out / "fit_parts.json").write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")
    print("ASSEMBLE", json.dumps(report, ensure_ascii=False))

    cut(body, z_cut, keep_above=False)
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
