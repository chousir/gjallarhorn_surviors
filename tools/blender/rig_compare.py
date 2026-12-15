"""比較 Mixamo 自動綁骨與 Tripo 綁骨：UV 是否保留、骨架差多少、同一組動作下的變形。

D:/blender/blender.exe --background --factory-startup --python tools/blender/rig_compare.py -- <lod0.glb> <tripo_rig.glb> <out_dir> <Mixamo 綁好的身體.fbx> <動作.fbx> [<動作.fbx> ...]

- Mixamo 的動作檔不帶網格：動作套到「綁好的身體」的骨架上，再逐骨換算成世界空間的相對轉動套到 Tripo 骨架。
- 每個動作取 4 格，各出一張全身（左 Mixamo、右 Tripo）與上半身、下半身特寫（closeup/）。
- compare.json：UV 誤差、靜止姿勢的關節位置差（rot_deg 是匯入器給骨頭的軸向不同造成的，不代表幾何差異）、
  每格的邊長拉伸（|log(長度比)| 的 p99、最大值、超過 1.5 倍的比例）、各骨頭主導的頂點數。
- 2026-11-29 試作的結果見 docs/reports/pilot-character-f.md 第 10 節。
"""

import json
import math
import pathlib
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.kdtree import KDTree

argv = sys.argv[sys.argv.index("--") + 1 :]
LOD0, TRIPO, OUT = argv[0], argv[1], pathlib.Path(argv[2])
ANIMS = argv[3:]
OUT.mkdir(parents=True, exist_ok=True)
report = {}


def loops_world(obj, scale=1.0):
    me = obj.data
    uv = me.uv_layers.active.data
    mw = obj.matrix_world
    pos = [(mw @ me.vertices[l.vertex_index].co) * scale for l in me.loops]
    return pos, [tuple(uv[i].uv) for i in range(len(me.loops))]


def uv_check(ref_pos, ref_uv, pos, uvs):
    kd = KDTree(len(ref_pos))
    for i, p in enumerate(ref_pos):
        kd.insert(p, i)
    kd.balance()
    errs, far = [], 0
    for p, u in zip(pos, uvs):
        hits = kd.find_range(p, 1e-3)
        if not hits:
            far += 1
            continue
        errs.append(min(math.dist(u, ref_uv[i]) for _, i, _ in hits))
    e = np.array(errs)
    return {"loops": len(pos), "no_pos_match": far, "uv_err_max": float(e.max()), "uv_err_p99": float(np.percentile(e, 99)),
            "uv_err_gt_1e-3": int((e > 1e-3).sum())}


def import_glb(path):
    before = set(bpy.context.scene.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    return [o for o in bpy.context.scene.objects if o not in before]


def import_fbx(path):
    before = set(bpy.context.scene.objects)
    bpy.ops.import_scene.fbx(filepath=path)
    return [o for o in bpy.context.scene.objects if o not in before]


def pick(objs, kind):
    return [o for o in objs if o.type == kind]


def weight_stats(mesh):
    names = [g.name for g in mesh.vertex_groups]
    dom = {}
    for v in mesh.data.vertices:
        if v.groups:
            g = max(v.groups, key=lambda g: g.weight)
            dom[names[g.group]] = dom.get(names[g.group], 0) + 1
    return dict(sorted(dom.items(), key=lambda kv: -kv[1]))


bpy.ops.wm.read_factory_settings(use_empty=True)
ref = pick(import_glb(LOD0), "MESH")[0]
ref_pos, ref_uv = loops_world(ref)
HEIGHT = max(p.z for p in ref_pos)
bpy.data.objects.remove(ref)

# Tripo：輸出被正規化成高 1，乘回 1.701
tobjs = import_glb(TRIPO)
tarm = pick(tobjs, "ARMATURE")[0]
tmesh = [m for m in pick(tobjs, "MESH") if m.vertex_groups][0]
for o in pick(tobjs, "MESH"):
    if o is not tmesh:
        report["tripo_extra_mesh"] = o.name
        bpy.data.objects.remove(o)
scale_t = HEIGHT / max((tmesh.matrix_world @ v.co).z for v in tmesh.data.vertices)
report["tripo_scale"] = scale_t
report["uv_tripo"] = uv_check(ref_pos, ref_uv, *loops_world(tmesh, scale_t))
report["weights_tripo"] = weight_stats(tmesh)
tarm.scale = (tarm.scale[0] * scale_t,) * 3
bpy.context.view_layer.update()

frames_report = []
MIXAMO_BODY = ANIMS.pop(0)
bobjs = import_fbx(MIXAMO_BODY)
aarm = pick(bobjs, "ARMATURE")[0]
amesh = pick(bobjs, "MESH")[0]
report["uv_mixamo"] = uv_check(ref_pos, ref_uv, *loops_world(amesh))
report["weights_mixamo"] = weight_stats(amesh)
report["mixamo_body_has_action"] = bool(aarm.animation_data and aarm.animation_data.action)
# 靜止姿勢的骨架比較：同名骨頭的關節位置與朝向（朝向一樣 → Mixamo 動作可直接套在 Tripo 骨架上）
rest = {}
rsa, rst = aarm.matrix_world.to_3x3().normalized(), tarm.matrix_world.to_3x3().normalized()
for b in tarm.data.bones:
    if b.name not in aarm.data.bones:
        rest[b.name] = "missing_in_mixamo"
        continue
    ab = aarm.data.bones[b.name]
    pa = aarm.matrix_world @ ab.head_local
    pt = tarm.matrix_world @ b.head_local
    qa = (rsa @ ab.matrix_local.to_3x3()).normalized().to_quaternion()
    qt = (rst @ b.matrix_local.to_3x3()).normalized().to_quaternion()
    rest[b.name] = {"pos_cm": round((pa - pt).length * 100, 1), "rot_deg": round(math.degrees(qa.rotation_difference(qt).angle), 1)}
report["rest_compare"] = rest
vals = [v for v in rest.values() if isinstance(v, dict)]
report["rest_summary"] = {"pos_cm_max": max(v["pos_cm"] for v in vals), "rot_deg_max": max(v["rot_deg"] for v in vals),
                          "rot_deg_median": sorted(v["rot_deg"] for v in vals)[len(vals) // 2]}


def edge_len(coords, edges):
    return np.linalg.norm(coords[edges[:, 0]] - coords[edges[:, 1]], axis=1)


def rest_data(obj):
    me = obj.data
    e = np.array([ed.vertices[:] for ed in me.edges])
    co = np.array([v.co[:] for v in me.vertices])
    return e, edge_len(co, e)


def strain(obj, rd):
    e, l0 = rd
    ev = obj.evaluated_get(bpy.context.evaluated_depsgraph_get())
    co = np.array([v.co[:] for v in ev.data.vertices])
    r = np.abs(np.log(np.maximum(edge_len(co, e), 1e-9) / np.maximum(l0, 1e-9)))
    return {"p99": round(float(np.percentile(r, 99)), 3), "max": round(float(r.max()), 2),
            "frac_gt_0.4": round(float((r > math.log(1.5)).mean()) * 100, 3)}


rd_a, rd_t = rest_data(amesh), rest_data(tmesh)
strain_rows = []
for ai, anim in enumerate(ANIMS):
    aobjs = import_fbx(anim)
    src = pick(aobjs, "ARMATURE")[0]
    act = src.animation_data.action
    if aarm.animation_data is None:
        aarm.animation_data_create()
    aarm.animation_data.action = act
    if hasattr(src.animation_data, "action_slot") and src.animation_data.action_slot is not None:
        aarm.animation_data.action_slot = src.animation_data.action_slot
    for o in aobjs:
        bpy.data.objects.remove(o)
    f0, f1 = int(act.frame_range[0]), int(act.frame_range[1])
    sa = aarm.matrix_world
    st = tarm.matrix_world
    rot_sa = sa.to_3x3().normalized()
    rot_st = st.to_3x3().normalized()
    order = [b.name for b in tarm.data.bones]  # 父先於子
    offset = Vector((0.9, 0, 0))
    tarm.location = offset
    for k in range(4):
        f = round(f0 + (f1 - f0) * (k + 1) / 5)
        bpy.context.scene.frame_set(f)
        for pb in tarm.pose.bones:
            pb.matrix_basis = Matrix.Identity(4)
        bpy.context.view_layer.update()
        for name in order:
            if name not in aarm.pose.bones:
                continue
            apb, tpb = aarm.pose.bones[name], tarm.pose.bones[name]
            rest_w = rot_sa @ apb.bone.matrix_local.to_3x3()
            pose_w = rot_sa @ apb.matrix.to_3x3()
            delta = pose_w.normalized() @ rest_w.normalized().inverted()
            trest_w = rot_st @ tpb.bone.matrix_local.to_3x3().normalized()
            tgt = rot_st.inverted() @ (delta @ trest_w)
            if tpb.parent is None:
                head_w = sa @ apb.head + offset
                pos = st.inverted() @ head_w
            else:
                pos = tpb.matrix.translation.copy()
            tpb.matrix = Matrix.Translation(pos) @ tgt.to_4x4()
            bpy.context.view_layer.update()
        stem = pathlib.Path(anim).stem.replace(" ", "_")
        render_path = OUT / f"{ai:02d}_{stem}_f{f:03d}.png"
        frames_report.append(str(render_path.name))
        # 相機：正面偏右 30 度，看兩隻
        scene = bpy.context.scene
        cam = scene.camera
        if cam is None:
            cam_data = bpy.data.cameras.new("cam")
            cam_data.type = "ORTHO"
            cam_data.ortho_scale = 2.6
            cam = bpy.data.objects.new("cam", cam_data)
            scene.collection.objects.link(cam)
            scene.camera = cam
            scene.render.engine = "BLENDER_WORKBENCH"
            scene.display.shading.light = "STUDIO"
            scene.display.shading.color_type = "TEXTURE"
            scene.display.shading.show_cavity = True
            scene.render.resolution_x, scene.render.resolution_y = 1400, 1100
            scene.render.film_transparent = False
        hip = sa @ aarm.pose.bones[order[0]].head
        center = Vector((hip.x + 0.45, hip.y, 0.95 if hip.z > 0.6 else hip.z + 0.4))
        d = Vector((math.sin(math.radians(25)), -math.cos(math.radians(25)), 0.12)).normalized()
        cam.location = center + d * 6
        cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = str(render_path)
        bpy.ops.render.render(write_still=True)
        strain_rows.append({"frame": render_path.stem, "mixamo": strain(amesh, rd_a), "tripo": strain(tmesh, rd_t)})
        # 特寫：上半身（肩、肘）與下半身（髖、膝）
        for part, bone in (("upper", "mixamorig:Spine2"), ("lower", "mixamorig:Hips")):
            c = sa @ aarm.pose.bones[bone].head
            cam.data.ortho_scale = 1.5
            cc = Vector((c.x + 0.45, c.y, c.z - (0.25 if part == "lower" else 0)))
            cam.location = cc + d * 6
            scene.render.filepath = str(OUT / "closeup" / f"{render_path.stem}_{part}.png")
            bpy.ops.render.render(write_still=True)
        cam.data.ortho_scale = 2.6
    tarm.location = (0, 0, 0)

report["renders"] = frames_report
report["strain"] = strain_rows
(OUT / "compare.json").write_text(json.dumps(report, ensure_ascii=False, indent=1), encoding="utf-8")
print("REPORT", json.dumps({k: v for k, v in report.items() if not k.startswith("weights") and k not in ("rest_compare", "strain", "renders")}, ensure_ascii=False))
for row in strain_rows:
    print("STRAIN", row["frame"], "mixamo", row["mixamo"], "tripo", row["tripo"])
worst = sorted(((v["rot_deg"], k) for k, v in rest.items() if isinstance(v, dict)), reverse=True)[:8]
print("REST_WORST_ROT", worst)
for k in ("weights_mixamo", "weights_tripo"):
    print(k, list(report[k].items())[:14], "n_bones", len(report[k]))
