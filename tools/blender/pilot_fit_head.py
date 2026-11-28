"""角色試作：把獨立生成的頭對齊到身體上，輸出變換、量測與檢視算圖。

用法：
    blender --background --factory-startup --python tools/blender/pilot_fit_head.py --
        <身體.glb> <頭.glb> <輸出資料夾> [--height 1.70] [--front +x]

步驟：
1. 兩個模型都轉成正面朝 -Y（Tripo 的輸出朝 +X），身體縮放到 --height 公尺、腳底在 z=0、水平置中。
2. 初估：頭的最大寬度（只看頭部，不含肩膀）對齊身體頭部的最大寬度，頭頂對齊頭頂。
3. 修正：截尾 ICP（相似變換：縮放 + 旋轉 + 平移），只用兩邊「頭頂到下巴」的點；
   每輪丟掉最遠的 30% 配對（身體自帶的臉有破面）。
4. 量測：ICP 殘差、在切口高度兩邊脖子的平均半徑。
5. 輸出 fit_head.json、assembly.blend（身體切掉頭 + 對齊後的頭）與檢視算圖。
"""

import json
import math
import pathlib
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

sys.dont_write_bytecode = True  # 不在 tools/ 留下 __pycache__（檔名閘門會擋）
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import review_render as rr  # noqa: E402

HEAD_REGION_M = 0.21  # 頭頂往下多少公尺算「頭」（到下巴附近）
ICP_ITERS = 40
ICP_KEEP = 0.7
SAMPLES = 6000


def parse_args() -> dict:
    argv = sys.argv[sys.argv.index("--") + 1 :]
    opts = {"--height": "1.70", "--front": "+x"}
    pos = []
    i = 0
    while i < len(argv):
        if argv[i] in opts:
            opts[argv[i]] = argv[i + 1]
            i += 2
        else:
            pos.append(argv[i])
            i += 1
    return {
        "body": pathlib.Path(pos[0]).resolve(),
        "head": pathlib.Path(pos[1]).resolve(),
        "out": pathlib.Path(pos[2]).resolve(),
        "height": float(opts["--height"]),
        "front": opts["--front"],
    }


def import_one(path: pathlib.Path, name: str) -> bpy.types.Object:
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
    return obj


def to_front_minus_y(obj: bpy.types.Object, front: str) -> None:
    angle = {"+x": -90.0, "-x": 90.0, "+y": 180.0, "-y": 0.0}[front]
    obj.data.transform(Matrix.Rotation(math.radians(angle), 4, "Z"))


def verts(obj: bpy.types.Object) -> np.ndarray:
    co = np.empty(len(obj.data.vertices) * 3, dtype=np.float64)
    obj.data.vertices.foreach_get("co", co)
    return co.reshape(-1, 3)


def head_max_width(v: np.ndarray, top: float, depth: float) -> float:
    """頭頂往下 depth 範圍內，每一層的 X 寬度取最大（耳朵的高度）。"""
    best = 0.0
    for z0 in np.linspace(top - depth, top, 40):
        layer = v[np.abs(v[:, 2] - z0) < depth / 80]
        if len(layer) > 20:
            best = max(best, float(np.ptp(layer[:, 0])))
    return best


def nearest(src: np.ndarray, dst: np.ndarray) -> tuple:
    idx = np.empty(len(src), dtype=np.int64)
    dist = np.empty(len(src))
    for a in range(0, len(src), 500):
        d = ((src[a : a + 500, None, :] - dst[None, :, :]) ** 2).sum(-1)
        j = d.argmin(1)
        idx[a : a + 500] = j
        dist[a : a + 500] = np.sqrt(d[np.arange(len(j)), j])
    return idx, dist


def umeyama(src: np.ndarray, dst: np.ndarray) -> tuple:
    mu_s, mu_d = src.mean(0), dst.mean(0)
    s_c, d_c = src - mu_s, dst - mu_d
    cov = d_c.T @ s_c / len(src)
    u, d, vt = np.linalg.svd(cov)
    sgn = np.eye(3)
    if np.linalg.det(u) * np.linalg.det(vt) < 0:
        sgn[2, 2] = -1
    r = u @ sgn @ vt
    var_s = (s_c**2).sum() / len(src)
    s = float(np.trace(np.diag(d) @ sgn) / var_s)
    t = mu_d - s * r @ mu_s
    return s, r, t


def ring_radius(v: np.ndarray, z: float, band: float) -> float:
    layer = v[np.abs(v[:, 2] - z) < band]
    c = layer[:, :2].mean(0)
    return float(np.median(np.linalg.norm(layer[:, :2] - c, axis=1)))


def main() -> int:
    a = parse_args()
    a["out"].mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    rng = np.random.default_rng(7)

    body = import_one(a["body"], "body_f")
    head = import_one(a["head"], "head_f")
    for o in (body, head):
        to_front_minus_y(o, a["front"])

    vb = verts(body)
    lo, hi = vb.min(0), vb.max(0)
    s_body = a["height"] / (hi[2] - lo[2])
    m = Matrix.Translation((-(lo[0] + hi[0]) / 2 * s_body, -(lo[1] + hi[1]) / 2 * s_body, -lo[2] * s_body))
    body.data.transform(m @ Matrix.Scale(s_body, 4))
    vb = verts(body)
    top_b = float(vb[:, 2].max())

    vh = verts(head)
    top_h = float(vh[:, 2].max())
    hh = float(np.ptp(vh[:, 2]))
    w_body = head_max_width(vb, top_b, HEAD_REGION_M)
    w_head = head_max_width(vh, top_h, hh * 0.45)
    s0 = w_body / w_head
    reg_b = vb[vb[:, 2] > top_b - HEAD_REGION_M]
    reg_h0 = vh[vh[:, 2] > top_h - HEAD_REGION_M / s0]
    c_b = np.array([reg_b[:, 0].mean(), reg_b[:, 1].mean(), top_b])
    c_h = np.array([reg_h0[:, 0].mean(), reg_h0[:, 1].mean(), top_h])
    t0 = c_b - s0 * c_h

    src = reg_h0[rng.choice(len(reg_h0), min(SAMPLES, len(reg_h0)), replace=False)]
    dst = reg_b[rng.choice(len(reg_b), min(SAMPLES, len(reg_b)), replace=False)]
    s, r, t = s0, np.eye(3), t0
    history = []
    for _ in range(ICP_ITERS):
        cur = (s * (r @ src.T)).T + t
        idx, dist = nearest(cur, dst)
        keep = dist <= np.quantile(dist, ICP_KEEP)
        ds, dr, dt = umeyama(cur[keep], dst[idx[keep]])
        s, r, t = ds * s, dr @ r, ds * (dr @ t) + dt
        history.append(float(np.sqrt((dist[keep] ** 2).mean())))
    cur = (s * (r @ src.T)).T + t
    _, dist = nearest(cur, dst)

    tm = Matrix.Identity(4)
    for i in range(3):
        for j in range(3):
            tm[i][j] = s * r[i, j]
        tm[i][3] = t[i]
    head.data.transform(tm)
    vh = verts(head)

    # 切口：身體的頭頂往下 0.27 m（脖子中段，法袍的立領蓋得到的高度）
    z_cut = top_b - 0.27
    neck = {
        "z_cut": round(z_cut, 4),
        "body_radius_mm": round(ring_radius(vb, z_cut, 0.004) * 1000, 1),
        "head_radius_mm": round(ring_radius(vh, z_cut, 0.004) * 1000, 1),
    }
    neck["diff_mm"] = round(neck["head_radius_mm"] - neck["body_radius_mm"], 1)

    euler = Matrix([list(row) for row in r]).to_euler()
    result = {
        "body_scale": round(float(s_body), 5),
        "height_m": a["height"],
        "head_initial_scale": round(float(s0), 5),
        "head_scale": round(float(s), 5),
        "head_rotation_deg": [round(math.degrees(x), 2) for x in euler],
        "head_translation_m": [round(float(x), 4) for x in t],
        "icp_rms_mm_first_last": [round(history[0] * 1000, 2), round(history[-1] * 1000, 2)],
        "median_dist_mm": round(float(np.median(dist)) * 1000, 2),
        "p90_dist_mm": round(float(np.quantile(dist, 0.9)) * 1000, 2),
        "neck": neck,
    }
    (a["out"] / "fit_head.json").write_text(json.dumps(result, ensure_ascii=False, indent=2), encoding="utf-8")
    print("FIT", json.dumps(result, ensure_ascii=False))

    # 身體切掉切口以上，頭切掉切口往下 2 cm 以下（留一點重疊）
    for obj, keep_above, z in ((body, False, z_cut), (head, True, z_cut - 0.02)):
        bm = bmesh.new()
        bm.from_mesh(obj.data)
        gone = [v for v in bm.verts if (v.co.z < z) == keep_above]
        bmesh.ops.delete(bm, geom=gone, context="VERTS")
        bm.to_mesh(obj.data)
        bm.free()
    bpy.ops.wm.save_as_mainfile(filepath=str(a["out"] / "assembly.blend"))

    scene = bpy.context.scene
    scene.render.resolution_x = 1024
    scene.render.resolution_y = 1024
    rr.setup_world(scene)
    hc = Vector((0.0, float(vh[:, 1].mean()), top_b - 0.14))
    nc = Vector((0.0, float(vb[:, 1][np.abs(vb[:, 2] - z_cut) < 0.01].mean()), z_cut))
    front, left, back = Vector((0, -1, 0)), Vector((1, 0, 0)), Vector((0, 1, 0))
    three_q = Vector((0.7, -0.7, 0.1))
    shots = [
        ("head_front", hc, front, 0.42),
        ("head_left", hc, left, 0.42),
        ("head_3q", hc, three_q, 0.42),
        ("head_back", hc, back, 0.42),
        ("neck_front", nc, front, 0.16),
        ("neck_left", nc, left, 0.16),
        ("neck_back", nc, back, 0.16),
        ("full_front", Vector((0, 0, a["height"] / 2)), front, a["height"] * 1.08),
    ]
    for mode in ("clay", "tex"):
        rr.set_engine(scene, mode)
        for name, c, d, size in shots:
            rr.make_camera(scene, c, d, size)
            rr.render(scene, a["out"] / f"{name}_{mode}.png")
    return 0


if __name__ == "__main__":
    sys.exit(main())
