"""角色試作：衣服與頭髮掛到 Mixamo 骨架上（權重轉移），套動作看穿模與隱藏遮罩。

用法：
    blender --background --factory-startup --python tools/blender/pilot_skin.py -- <設定.json>

設定：
    {"lod": ".../lod_v1/lod.blend",                    # pilot_lod.py 的輸出（*_lod0 與 body_preview）
     "mixamo_body": ".../rigged/<pack>/body_head_mixamo.fbx",   # Mixamo 綁好的身體（With Skin）
     "out": "...",
     "rigid": {"hair": "mixamorig:Head"},              # 整件只跟一根骨頭的部件
     "max_influences": 4,
     "poses": [{"anim": ".../great sword slash.fbx", "frames": [16]}, ...]}

步驟：
1. 開 lod.blend，匯入 Mixamo 的身體與骨架（骨架縮放 0.01，網格是公分；不改它）。
2. 身體：Mixamo 網格的權重依頂點位置（完全重合）複製到 LOD0 身體與檢視用的 body_preview（貼圖帶遮罩）。
3. 衣服：依「部位」限制的權重轉移。部位 = 軀幹、左右手臂、左右腿。每個衣服頂點量到各部位最近骨段的距離 d_r，
   距離在最近的 REGION_TIE 倍內的部位都算；每個部位各自從身體上同部位的頂點取最近 8 個做距離反比加權，
   再依 1/d_r^4 把幾個部位混起來（兩腿之間的裙片 ≈ 兩條大腿各半，不會沿中線被拉開）。
   直接取最近的皮膚會讓垂下的袖口抓到大腿或腰的權重，抬手時被撕開（08 4.5）。
   但貼著皮膚的布要和皮膚一起動：離皮膚 NEAR_SKIN_M 內的頂點直接取最近那個面的權重（重心內插），
   FAR_SKIN_M 外用部位規則，中間線性混合（只用部位規則時，肋骨旁的上衣拿到平均 0.29 的手臂權重，
   抬手時皮膚從側面穿出、手往後擺時側面被拉開看得到背景；2026-11-29）。平滑只做在遠的那一帶。
   來源權重先限制成每頂點 max_influences 根再正規化，布和皮膚用同一組數字變形。
4. `rigid` 的部件整件綁一根骨頭。
5. 全部 Limit Total（max_influences）+ 正規化（Godot 預設每頂點 4 根）。
6. 每個姿勢：套動作、跳到該格、算圖（貼圖：正面 3/4、背面、上半身與下半身特寫；素模：正面 3/4）。
   數字：每件衣服的邊長拉伸（|log 長度比| 的 p99、超過 1.5 倍的比例）、
   身體「沒被遮罩隱藏、卻跑到衣服外面」的頂點數（相對於靜止姿勢多出來的）。
7. 存 skinned.blend 與 skin_report.json。
"""

import json
import math
import pathlib
import sys

sys.dont_write_bytecode = True  # 不在 tools/ 留下 __pycache__（檔名閘門會擋）

import bpy  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Vector  # noqa: E402
from mathutils.bvhtree import BVHTree  # noqa: E402
from mathutils.interpolate import poly_3d_calc  # noqa: E402
from mathutils.kdtree import KDTree  # noqa: E402

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import pilot_lod as pl  # noqa: E402
import review_render as rr  # noqa: E402

GARMENTS = ("top", "bottom", "shoes")
K_NEAREST = 8
REGION_TIE = 1.6  # 部位的骨段距離在最近的 1.6 倍內就一起混
SMOOTH_ITER = 3
NEAR_SKIN_M = 0.02  # 離皮膚這麼近的布直接用皮膚的權重
FAR_SKIN_M = 0.04  # 這麼遠以外只用部位規則
SMOOTH_FACTOR = 0.5
POKE_OUT_M = 0.003  # 身體頂點跑到衣服表面外 3 mm 才算穿出
POKE_NEAR_M = 0.03  # 只看離衣服 3 cm 內的身體頂點
MASK_RES = 512


def log(msg: str) -> None:
    print(f"[pilot_skin] {msg}", flush=True)


def region_of(bone: str) -> str:
    b = bone.split(":")[-1]
    for side in ("Left", "Right"):
        if b.startswith(side):
            rest = b[len(side):]
            if rest.startswith(("Arm", "ForeArm", "Hand")):
                return f"arm_{side[0].lower()}"
            if rest.startswith(("UpLeg", "Leg", "Foot", "Toe")):
                return f"leg_{side[0].lower()}"
    return "core"


def world_co(obj) -> np.ndarray:
    mw = obj.matrix_world
    return np.array([(mw @ v.co)[:] for v in obj.data.vertices])


def weights_matrix(obj, bones: list) -> np.ndarray:
    idx = {b: i for i, b in enumerate(bones)}
    names = [g.name for g in obj.vertex_groups]
    w = np.zeros((len(obj.data.vertices), len(bones)), np.float32)
    for v in obj.data.vertices:
        for g in v.groups:
            j = idx.get(names[g.group])
            if j is not None:
                w[v.index, j] = g.weight
    return w


def set_weights(obj, bones: list, w: np.ndarray, max_inf: int) -> dict:
    """寫入頂點群組：每頂點只留最大的 max_inf 個，再正規化。回傳統計。"""
    obj.vertex_groups.clear()
    groups = [obj.vertex_groups.new(name=b) for b in bones]
    top = np.argsort(-w, axis=1)[:, :max_inf]
    kept = np.take_along_axis(w, top, axis=1)
    s = kept.sum(1, keepdims=True)
    zero = (s[:, 0] <= 1e-8)
    kept = np.where(s > 1e-8, kept / np.maximum(s, 1e-8), 0.0)
    for vi in range(len(w)):
        for k in range(max_inf):
            if kept[vi, k] > 1e-4:
                groups[top[vi, k]].add([vi], float(kept[vi, k]), "REPLACE")
    return {"verts": len(w), "unweighted": int(zero.sum()), "max_before_limit": int((w > 1e-4).sum(1).max())}


def bone_segments(arm, bones: list) -> tuple:
    mw = arm.matrix_world
    a = np.array([(mw @ arm.data.bones[b].head_local)[:] for b in bones])
    b = np.array([(mw @ arm.data.bones[b].tail_local)[:] for b in bones])
    return a, b


def seg_dist(p: np.ndarray, a: np.ndarray, b: np.ndarray) -> np.ndarray:
    """p: (n,3)；a、b: (m,3) → (n,m) 點到線段的距離。"""
    ab = b - a
    t = np.einsum("nmk,mk->nm", p[:, None, :] - a[None], ab) / np.maximum((ab * ab).sum(1), 1e-12)
    t = np.clip(t, 0.0, 1.0)
    q = a[None] + t[..., None] * ab[None]
    return np.linalg.norm(p[:, None, :] - q, axis=2)


def neighbors(me) -> list:
    nbr = [[] for _ in me.vertices]
    for e in me.edges:
        i, j = e.vertices
        nbr[i].append(j)
        nbr[j].append(i)
    return nbr


def limit_normalize(w: np.ndarray, k: int) -> np.ndarray:
    top = np.argsort(-w, axis=1)[:, :k]
    out = np.zeros_like(w)
    np.put_along_axis(out, top, np.take_along_axis(w, top, axis=1), axis=1)
    return out / np.maximum(out.sum(1, keepdims=True), 1e-8)


def transfer(garment, body_co: np.ndarray, body_w: np.ndarray, bones: list, seg: tuple, body_polys: list) -> tuple:
    regions = sorted(set(region_of(b) for b in bones))
    dom = np.array([region_of(bones[j]) for j in body_w.argmax(1)])
    trees = {}
    for r in regions:
        ids = np.flatnonzero(dom == r)
        kd = KDTree(len(ids))
        for i in ids:
            kd.insert(body_co[i], int(i))
        kd.balance()
        trees[r] = kd
    # 只用真的有權重的骨頭的骨段決定部位（指尖、HeadTop_End 這類末端骨不算）
    used = np.flatnonzero(body_w.max(0) > 0.05)
    seg_regions = np.array([region_of(bones[j]) for j in used])
    g_co = world_co(garment)
    d = seg_dist(g_co, seg[0][used], seg[1][used])
    reg_d = {r: d[:, seg_regions == r].min(1) for r in regions if (seg_regions == r).any()}
    out = np.zeros((len(g_co), len(bones)), np.float32)
    for vi, p in enumerate(g_co):
        d0 = min(rd[vi] for rd in reg_d.values())
        mix = {r: 1.0 / max(rd[vi], 1e-3) ** 4 for r, rd in reg_d.items() if rd[vi] <= d0 * REGION_TIE}
        total = sum(mix.values())
        for r, f in mix.items():
            cand = trees[r].find_n(Vector(p), K_NEAREST)
            ws = np.array([1.0 / (c[2] + 1e-3) ** 2 for c in cand])
            out[vi] += (f / total) * (body_w[[c[1] for c in cand]] * ws[:, None]).sum(0) / ws.sum()
    # 貼著皮膚的部分：最近的身體面，重心內插
    bvh = BVHTree.FromPolygons([Vector(p) for p in body_co], body_polys)
    near = np.zeros_like(out)
    t = np.ones(len(g_co))
    for vi, p in enumerate(g_co):
        loc, _, fi, dist = bvh.find_nearest(Vector(p))
        if loc is None:
            continue
        t[vi] = min(max((dist - NEAR_SKIN_M) / (FAR_SKIN_M - NEAR_SKIN_M), 0.0), 1.0)
        poly = body_polys[fi]
        bary = poly_3d_calc([Vector(body_co[i]) for i in poly], loc)
        near[vi] = (body_w[list(poly)] * np.array(bary)[:, None]).sum(0)
    out = (1 - t[:, None]) * near + t[:, None] * out
    nbr = neighbors(garment.data)
    far = t > 0
    for _ in range(SMOOTH_ITER):
        avg = np.array([out[n].mean(0) if n else out[i] for i, n in enumerate(nbr)])
        out = np.where(far[:, None], (1 - SMOOTH_FACTOR) * out + SMOOTH_FACTOR * avg, out)
    return out, t


def copy_by_position(dst, src_co: np.ndarray, src_w: np.ndarray) -> np.ndarray:
    kd = KDTree(len(src_co))
    for i, p in enumerate(src_co):
        kd.insert(p, i)
    kd.balance()
    out = np.zeros((len(dst.data.vertices), src_w.shape[1]), np.float32)
    worst = 0.0
    for vi, p in enumerate(world_co(dst)):
        _, j, dist = kd.find(Vector(p))
        worst = max(worst, dist)
        out[vi] = src_w[j]
    return out, worst


def attach(obj, arm) -> None:
    mw = obj.matrix_world.copy()
    obj.parent = arm
    obj.matrix_world = mw
    for m in [m for m in obj.modifiers if m.type == "ARMATURE"]:
        obj.modifiers.remove(m)
    mod = obj.modifiers.new("armature", "ARMATURE")
    mod.object = arm


def evaluated_co(obj) -> np.ndarray:
    ev = obj.evaluated_get(bpy.context.evaluated_depsgraph_get())
    mw = obj.matrix_world
    return np.array([(mw @ v.co)[:] for v in ev.data.vertices])


def stretch(obj, rest_co: np.ndarray) -> dict:
    e = np.array([ed.vertices[:] for ed in obj.data.edges])
    l0 = np.linalg.norm(rest_co[e[:, 0]] - rest_co[e[:, 1]], axis=1)
    co = evaluated_co(obj)
    l1 = np.linalg.norm(co[e[:, 0]] - co[e[:, 1]], axis=1)
    r = np.abs(np.log(np.maximum(l1, 1e-9) / np.maximum(l0, 1e-9)))
    return {"p99": round(float(np.percentile(r, 99)), 3), "pct_gt_1.5x": round(float((r > math.log(1.5)).mean() * 100), 2)}


def visible_verts(body, union: np.ndarray) -> np.ndarray:
    """身體頂點是否「看得到」：它周圍的面有任何一個面中心不在遮罩裡。"""
    me = body.data
    uv = me.uv_layers.active.data
    vis = np.zeros(len(me.vertices), bool)
    for poly in me.polygons:
        u = sum(uv[li].uv[0] for li in poly.loop_indices) / poly.loop_total
        v = sum(uv[li].uv[1] for li in poly.loop_indices) / poly.loop_total
        x = min(max(int(u * MASK_RES), 0), MASK_RES - 1)
        y = min(max(int((1.0 - v) * MASK_RES), 0), MASK_RES - 1)
        if not union[y, x]:
            vis[list(poly.vertices)] = True
    return vis


def pokes(body, garments: list, vis: np.ndarray) -> np.ndarray:
    """看得到的身體頂點，跑到某件衣服表面外 POKE_OUT_M 以上（且離衣服 POKE_NEAR_M 內）→ True。"""
    co = evaluated_co(body)
    out = np.zeros(len(co), bool)
    dg = bpy.context.evaluated_depsgraph_get()
    for g in garments:
        ev = g.evaluated_get(dg)
        mw = g.matrix_world
        verts = [mw @ v.co for v in ev.data.vertices]
        polys = [p.vertices[:] for p in ev.data.polygons]
        bvh = BVHTree.FromPolygons(verts, polys)
        for i in np.flatnonzero(vis):
            hit = bvh.find_nearest(Vector(co[i]), POKE_NEAR_M)
            if hit[0] is None:
                continue
            q, n = hit[0], hit[1]
            if (Vector(co[i]) - q).dot(n) > POKE_OUT_M:
                out[i] = True
    return out


def load_mask(p: pathlib.Path) -> np.ndarray:
    """遮罩 PNG → (MASK_RES, MASK_RES) 的 bool，第 0 列在上面（和 pilot_lod 的格子相同）。"""
    img = bpy.data.images.load(str(p))
    w, h = img.size
    px = np.empty(w * h * 4, np.float32)
    img.pixels.foreach_get(px)
    m = px.reshape(h, w, 4)[::-1, :, 0] > 0.5
    ys = np.arange(MASK_RES) * h // MASK_RES
    xs = np.arange(MASK_RES) * w // MASK_RES
    return m[np.ix_(ys, xs)]


def load_mask_union(lod_dir: pathlib.Path) -> np.ndarray:
    union = np.zeros((MASK_RES, MASK_RES), bool)
    for g in GARMENTS:
        p = lod_dir / f"mask_hide_{g}.png"
        if p.exists():
            union |= load_mask(p)
    return union


def apply_action(arm, anim_path: str):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=anim_path)
    new = [o for o in bpy.data.objects if o not in before]
    src = next(o for o in new if o.type == "ARMATURE")
    act = src.animation_data.action
    if arm.animation_data is None:
        arm.animation_data_create()
    arm.animation_data.action = act
    slot = getattr(src.animation_data, "action_slot", None)
    if slot is not None:
        arm.animation_data.action_slot = slot
    for o in new:
        bpy.data.objects.remove(o, do_unlink=True)
    return act


def render_pose(scene, out: pathlib.Path, stem: str, arm, objs: dict) -> list:
    hips = arm.matrix_world @ arm.pose.bones["mixamorig:Hips"].head
    spine = arm.matrix_world @ arm.pose.bones["mixamorig:Spine2"].head
    q3 = Vector((0.65, -0.75, 0.12))
    shots = [
        ("tex", "full_3q", Vector((hips.x, hips.y, 0.88)), q3, 1.95),
        ("tex", "full_back", Vector((hips.x, hips.y, 0.88)), Vector((0, 1, 0.05)), 1.95),
        ("tex", "upper_3q", spine, q3, 0.75),
        ("tex", "lower_3q", Vector((hips.x, hips.y, hips.z - 0.3)), q3, 0.95),
        ("clay", "full_3q", Vector((hips.x, hips.y, 0.88)), q3, 1.95),
    ]
    files = []
    for mode, name, c, d, size in shots:
        for o in scene.objects:
            if o.type == "MESH":
                o.hide_render = o not in objs[mode]
        rr.set_engine(scene, mode)
        rr.make_camera(scene, c, d, size)
        p = out / f"{stem}_{name}_{mode}.png"
        rr.render(scene, p)
        files.append(p.name)
    return files


def main() -> int:
    cfg = json.loads(pathlib.Path(sys.argv[sys.argv.index("--") + 1]).read_text(encoding="utf-8"))
    out = pathlib.Path(cfg["out"]).resolve()
    out.mkdir(parents=True, exist_ok=True)
    lod = pathlib.Path(cfg["lod"]).resolve()
    max_inf = int(cfg.get("max_influences", 4))
    bpy.ops.wm.open_mainfile(filepath=str(lod))
    scene = bpy.context.scene
    scene.render.resolution_x = 1024
    scene.render.resolution_y = 1024
    rr.setup_world(scene)
    report = {"parts": {}, "poses": []}

    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=str(pathlib.Path(cfg["mixamo_body"]).resolve()))
    new = [o for o in bpy.data.objects if o not in before]
    arm = next(o for o in new if o.type == "ARMATURE")
    mbody = next(o for o in new if o.type == "MESH")
    arm.name = "rig"
    if arm.animation_data:
        arm.animation_data.action = None
    for pb in arm.pose.bones:
        pb.matrix_basis.identity()
    bpy.context.view_layer.update()
    bones = [b.name for b in arm.data.bones]
    body_co = world_co(mbody)
    body_w = limit_normalize(weights_matrix(mbody, bones), max_inf)
    body_polys = [p.vertices[:] for p in mbody.data.polygons]
    seg = bone_segments(arm, bones)
    mbody.hide_render = True
    mbody.hide_viewport = True

    body = bpy.data.objects["body_head_lod0"]
    for nm in ("body_preview", "body_preview_clay"):  # 舊的檢視複本：遮罩圖沒存進 lod.blend，重建
        o = bpy.data.objects.get(nm)
        if o is not None:
            bpy.data.objects.remove(o, do_unlink=True)
    skinned = {}
    w, worst = copy_by_position(body, body_co, body_w)
    st = set_weights(body, bones, w, max_inf)
    st["position_match_max_mm"] = round(worst * 1000, 3)
    report["parts"]["body_head"] = st
    attach(body, arm)
    skinned["body_head_lod0"] = body
    log(f"body_head: {st}")
    union = load_mask_union(lod.parent)
    scalp = None
    sp = lod.parent / "mask_scalp_hair.png"
    if sp.exists() and "hair_color" in bpy.data.images:
        scalp = (load_mask(sp), pl.mean_color(bpy.data.images["hair_color"]))
    tex_body, clay_body = pl.preview_body(body, [union], scalp)
    skinned["body_preview"], skinned["body_preview_clay"] = tex_body, clay_body

    for part, bone in cfg.get("rigid", {}).items():
        o = bpy.data.objects[f"{part}_lod0"]
        w = np.zeros((len(o.data.vertices), len(bones)), np.float32)
        w[:, bones.index(bone)] = 1.0
        report["parts"][part] = set_weights(o, bones, w, max_inf) | {"rigid": bone}
        attach(o, arm)
        skinned[part] = o
    for part in GARMENTS:
        o = bpy.data.objects.get(f"{part}_lod0")
        if o is None:
            continue
        w, t = transfer(o, body_co, body_w, bones, seg, body_polys)
        st = set_weights(o, bones, w, max_inf)
        st["near_skin_pct"] = round(float((t == 0).mean() * 100), 1)
        st["far_pct"] = round(float((t == 1).mean() * 100), 1)
        dom = np.array([region_of(bones[j]) for j in w.argmax(1)])
        st["regions"] = {r: int((dom == r).sum()) for r in sorted(set(dom))}
        report["parts"][part] = st
        attach(o, arm)
        skinned[part] = o
        log(f"{part}: {st}")
    bpy.context.view_layer.update()

    garments = [skinned[g] for g in GARMENTS if g in skinned]
    vis = visible_verts(body, union)
    rest = {n: evaluated_co(o) for n, o in skinned.items()}
    base_poke = pokes(body, garments, vis)
    report["rest_visible_body_verts"] = int(vis.sum())
    report["rest_pokes"] = int(base_poke.sum())

    others = [skinned[n] for n in skinned if not n.startswith("body")]
    objs = {"tex": [skinned.get("body_preview", body)] + others, "clay": [skinned.get("body_preview_clay", body)] + others}
    for o in scene.objects:
        if o.type == "MESH" and o not in objs["tex"] and o not in objs["clay"]:
            o.hide_render = True
    pl.pack_generated_images()
    bpy.ops.wm.save_as_mainfile(filepath=str(out / "skinned.blend"))
    report["renders"] = render_pose(scene, out, "rest", arm, objs)

    for pose in cfg.get("poses", []):
        act = apply_action(arm, pose["anim"])
        stem0 = pathlib.Path(pose["anim"]).stem.replace(" ", "_")
        for f in pose["frames"]:
            scene.frame_set(int(f))
            bpy.context.view_layer.update()
            pk = pokes(body, garments, vis)
            row = {"pose": f"{stem0}_f{int(f):03d}", "action": act.name,
                   "new_pokes": int((pk & ~base_poke).sum()),
                   "stretch": {n: stretch(skinned[n], rest[n]) for n in ("top", "bottom", "shoes") if n in skinned}}
            row["renders"] = render_pose(scene, out, row["pose"], arm, objs)
            report["poses"].append(row)
            log(f"{row['pose']}: pokes +{row['new_pokes']} stretch {row['stretch']}")
    (out / "skin_report.json").write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")
    log("完成")
    return 0


if __name__ == "__main__":
    sys.exit(main())
