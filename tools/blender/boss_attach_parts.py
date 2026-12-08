"""災主多部件減面、共用 2048 ORM 烘焙、剛性單骨綁定（王冠／巨劍）與合併匯出前處理。

用法：
    blender --background --factory-startup --python tools/blender/boss_attach_parts.py -- <recipes/monsters/boss_xxx.json> [--art-source <dir>]
"""

import json
import math
import pathlib
import sys
import time
from typing import Any

sys.dont_write_bytecode = True

import bmesh  # noqa: E402
import bpy  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Matrix, Quaternion, Vector  # noqa: E402

BLENDER_DIR = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(BLENDER_DIR))
sys.path.insert(0, str(BLENDER_DIR.parent / "pipeline"))

import conform as cf  # noqa: E402
import monster_conform as mc  # noqa: E402
import monster_rig_anim as mra  # noqa: E402
import normalize as nm  # noqa: E402
import pilot_skin as psk  # noqa: E402
import recipe as pr  # noqa: E402
import review_render as rr  # noqa: E402


def log(msg: str) -> None:
    print(f"[boss_attach_parts {time.strftime('%H:%M:%S')}] {msg}", flush=True)


def _mesh_verts_world(obj: bpy.types.Object) -> np.ndarray:
    co = np.empty(len(obj.data.vertices) * 3, dtype=np.float32)
    obj.data.vertices.foreach_get("co", co)
    v = co.reshape(-1, 3)
    mw = np.array(obj.matrix_world, dtype=np.float32)
    vh = np.hstack([v, np.ones((len(v), 1), dtype=np.float32)]) @ mw.T
    return vh[:, :3]


def _prepare_part_high_and_low(
    part: dict[str, Any],
    work_x_offset: float,
    weld_dist: float,
) -> tuple[list[bpy.types.Object], bpy.types.Object, dict[str, Any]]:
    """匯入單一配件高模、朝向正規化、粗縮放至真實公尺尺度並平移到隔離烘焙區，再減面清拓撲。"""
    pname = str(part["name"])
    kind = str(part["kind"])
    glb_path = pathlib.Path(part["glb"]).resolve()
    front = str(part.get("front", "+x"))
    tris_target = int(part.get("tris_target", 4000))

    srcs = mc.import_source_meshes(glb_path, f"_part_hi_{pname}")
    angle = {"+x": -90.0, "-x": 90.0, "+y": 180.0, "-y": 0.0}[front]
    rot = Matrix.Rotation(math.radians(angle), 4, "Z") if angle != 0.0 else None

    all_v: list[np.ndarray] = []
    for o in srcs:
        if rot is not None:
            o.data.transform(rot)
        all_v.append(nm.verts(o))
    stacked = np.vstack(all_v)
    lo, hi = stacked.min(0), stacked.max(0)
    raw_h = max(float(hi[2] - lo[2]), 1e-6)

    # 先以真實目標尺度正規化（確保 Cycles AO 0.2m 採樣距離與 extrusion 物理正確）
    if kind == "greatsword":
        target_h = float(part.get("length_m", 2.95))
    else:
        target_h = float(part.get("bake_height_m", 0.52))
    scale = target_h / raw_h
    cx = (float(lo[0]) + float(hi[0])) * 0.5
    cy = (float(lo[1]) + float(hi[1])) * 0.5
    cz = float(lo[2])
    xf = (
        Matrix.Translation((work_x_offset, 0.0, 0.0))
        @ Matrix.Scale(scale, 4)
        @ Matrix.Translation((-cx, -cy, -cz))
    )
    for o in srcs:
        o.data.transform(xf)
        o.matrix_world = Matrix.Identity(4)

    low = cf.merged_copy(srcs, f"_part_low_{pname}", weld=weld_dist)
    mc.clean_mesh_topology(low, weld=0.0)
    steps = cf.decimate(low, tris_target, symmetry=False)
    topo = mc.clean_mesh_topology(low, weld=0.0)
    for poly in low.data.polygons:
        poly.use_smooth = True

    # 建立分件頂點群組，供共用 UV 烘焙後無損拆回各部件
    vg = low.vertex_groups.new(name=f"_part_tag_{pname}")
    vg.add(list(range(len(low.data.vertices))), 1.0, "REPLACE")

    log(
        f"配件 {pname}（{kind}）：高模 {sum(cf.tri_count(o) for o in srcs)} 面 → "
        f"低模 {topo['tris']} 面（步進 {steps}，nm={topo['true_non_manifold_edges']}，iso={topo['isolated_verts']}）"
    )
    return srcs, low, topo


def _split_part_from_atlas(
    atlas_obj: bpy.types.Object,
    part_name: str,
    work_x_offset: float,
    uv_name: str,
) -> bpy.types.Object:
    """從共用圖集低模中依頂點群組無損抽出單一配件，保留 UV 與材質並移回原點。"""
    tag = f"_part_tag_{part_name}"
    vg_idx = atlas_obj.vertex_groups[tag].index

    dup_me = atlas_obj.data.copy()
    dup_me.name = f"_part_baked_{part_name}"
    part_obj = bpy.data.objects.new(f"_part_baked_{part_name}", dup_me)
    bpy.context.scene.collection.objects.link(part_obj)

    # 複製頂點群組表並只保留屬於此部件的頂點
    for src_vg in atlas_obj.vertex_groups:
        part_obj.vertex_groups.new(name=src_vg.name)

    keep_verts: set[int] = set()
    for v in atlas_obj.data.vertices:
        for g in v.groups:
            if g.group == vg_idx and g.weight > 0.5:
                keep_verts.add(v.index)
                break

    bm = bmesh.new()
    bm.from_mesh(part_obj.data)
    bm.verts.ensure_lookup_table()
    kill_verts = [v for v in bm.verts if v.index not in keep_verts]
    if kill_verts:
        bmesh.ops.delete(bm, geom=kill_verts, context="VERTS")
    bm.to_mesh(part_obj.data)
    bm.free()
    part_obj.data.update()

    # 清除暫用分件群組並統一同名 UV 層，避免合併到本體時分裂成兩張 UV
    part_obj.vertex_groups.clear()
    if part_obj.data.uv_layers:
        part_obj.data.uv_layers[0].name = uv_name

    # 移回原點 (0, 0, 0)
    part_obj.data.transform(Matrix.Translation((-work_x_offset, 0.0, 0.0)))
    part_obj.matrix_world = Matrix.Identity(4)
    return part_obj


def _align_helmet_to_head(
    part_obj: bpy.types.Object,
    lod0: bpy.types.Object,
    landmarks: dict[str, Any],
    height_m: float,
    part_cfg: dict[str, Any],
) -> dict[str, Any]:
    """量測本體頭骨與王冠帽體區間，精準縮放並套合至 mixamorig:Head 靜止姿。"""
    body_v = nm.verts(lod0)
    neck_z = float(landmarks.get("neck", [0.0, 0.0, height_m * 0.86])[2])
    head_mask = (body_v[:, 2] >= neck_z) & (np.abs(body_v[:, 0]) <= height_m * 0.14)
    skull_v = body_v[head_mask]
    if len(skull_v) < 20:
        skull_v = body_v[body_v[:, 2] >= height_m * 0.86]

    # 以頭骨中上段（臉頰至頭頂）量測實際寬度與前後中心，避免肩領干擾
    skull_z_min = float(skull_v[:, 2].min())
    skull_z_max = float(skull_v[:, 2].max())
    skull_mid_v = skull_v[skull_v[:, 2] >= skull_z_min + (skull_z_max - skull_z_min) * 0.30]
    skull_w = float(np.percentile(skull_mid_v[:, 0], 98) - np.percentile(skull_mid_v[:, 0], 2))
    skull_x_mid = float(0.5 * (skull_mid_v[:, 0].min() + skull_mid_v[:, 0].max()))
    skull_y_mid = float(0.5 * (skull_mid_v[:, 1].min() + skull_mid_v[:, 1].max()))

    cv = nm.verts(part_obj)
    clo, chi = cv.min(0), cv.max(0)
    cext = chi - clo
    # 取帽碗區間 z_frac 0.22..0.52（排除向後上展開的雙角），對齊帽體寬度與中心
    bowl_lo_z = float(clo[2] + cext[2] * 0.22)
    bowl_hi_z = float(clo[2] + cext[2] * 0.52)
    bowl_v = cv[(cv[:, 2] >= bowl_lo_z) & (cv[:, 2] <= bowl_hi_z)]
    bowl_w = float(bowl_v[:, 0].max() - bowl_v[:, 0].min())
    bowl_x_mid = float(0.5 * (bowl_v[:, 0].min() + bowl_v[:, 0].max()))
    bowl_y_mid = float(0.5 * (bowl_v[:, 1].min() + bowl_v[:, 1].max()))
    bowl_dome_frac = float(part_cfg.get("dome_z_frac", 0.66))
    bowl_dome_z = float(clo[2] + cext[2] * bowl_dome_frac)

    width_ratio = float(part_cfg.get("width_ratio", 1.38))
    scale = (skull_w * width_ratio) / max(bowl_w, 1e-4)
    y_off = float(part_cfg.get("y_offset_m", -0.01))
    z_off = float(part_cfg.get("z_offset_m", 0.02))
    pitch_deg = float(part_cfg.get("pitch_deg", 0.0))

    pivot = Vector((bowl_x_mid, bowl_y_mid, bowl_dome_z))
    target = Vector((skull_x_mid, skull_y_mid + y_off, skull_z_max + z_off))
    rot_p = Matrix.Rotation(math.radians(pitch_deg), 4, "X") if abs(pitch_deg) > 1e-4 else Matrix.Identity(4)
    xf = Matrix.Translation(target) @ rot_p @ Matrix.Scale(scale, 4) @ Matrix.Translation(-pivot)
    part_obj.data.transform(xf)
    part_obj.matrix_world = Matrix.Identity(4)

    nv = nm.verts(part_obj)
    info = {
        "skull_width_m": round(skull_w, 4),
        "skull_z_range_m": [round(skull_z_min, 4), round(skull_z_max, 4)],
        "bowl_width_before_m": round(bowl_w, 4),
        "scale_applied": round(scale, 4),
        "crown_z_range_m": [round(float(nv[:, 2].min()), 4), round(float(nv[:, 2].max()), 4)],
    }
    log(f"王冠對齊完成：{info}")
    return info


def _find_nla_action(rig: bpy.types.Object, clip_name: str) -> tuple[bpy.types.Action, Any]:
    for trk in rig.animation_data.nla_tracks:
        if trk.name == clip_name and trk.strips:
            st = trk.strips[0]
            return st.action, getattr(st, "action_slot", None)
    raise RuntimeError(f"找不到 NLA 動作軌：{clip_name}")


def _align_greatsword_to_hands(
    part_obj: bpy.types.Object,
    rig: bpy.types.Object,
    part_cfg: dict[str, Any],
) -> dict[str, Any]:
    """依目標動畫（預設 idle 第 0 幀）雙手實際握持線精準定位巨劍，再反推回右手靜止姿剛性綁定。"""
    bone_name = str(part_cfg.get("bone", "mixamorig:RightHand"))
    offhand_name = str(part_cfg.get("offhand_bone", "mixamorig:LeftHand"))
    length_m = float(part_cfg.get("length_m", 2.95))
    grip_ratio = float(part_cfg.get("grip_ratio", 0.27))
    align_clip = str(part_cfg.get("align_clip", "idle"))
    align_frame = int(part_cfg.get("align_frame", 0))
    blade_roll_deg = float(part_cfg.get("blade_roll_deg", 0.0))
    palm_lerp = float(part_cfg.get("palm_lerp", 0.35))

    # 1. 將巨劍正規化至局部握把原點：+Z 為劍柄→劍尖，+X 為劍身寬面（開刃方向），+Y 為劍面法線
    #    注意：在 _prepare_part_high_and_low 已執行過 +X→-Y (-90° Z) 旋轉，因此原始寬刃 (±Y) 已對齊至 ±X
    sv = nm.verts(part_obj)
    slo, shi = sv.min(0), sv.max(0)
    sext = shi - slo
    cur_len = max(float(sext[2]), 1e-4)
    scale = length_m / cur_len
    cx = float(0.5 * (slo[0] + shi[0]))
    cy = float(0.5 * (slo[1] + shi[1]))
    grip_z = float(slo[2] + cur_len * grip_ratio)
    # 判斷寬刃軸是 X 還是 Y（取劍身上段 z_frac 0.55..0.85 實測，避免任何軸向猜測）
    blade_sl = sv[(sv[:, 2] >= slo[2] + cur_len * 0.55) & (sv[:, 2] <= slo[2] + cur_len * 0.85)]
    bw_x = float(blade_sl[:, 0].max() - blade_sl[:, 0].min())
    bw_y = float(blade_sl[:, 1].max() - blade_sl[:, 1].min())
    edge_rot = Matrix.Identity(4)
    if bw_x > bw_y:
        # 把寬刃軸轉到局部 +Y（+X 平面法線、+Y 刃口、+Z 劍尖）
        edge_rot = Matrix.Rotation(math.radians(90.0), 4, "Z")
    part_obj.data.transform(edge_rot @ Matrix.Scale(scale, 4) @ Matrix.Translation((-cx, -cy, -grip_z)))
    part_obj.matrix_world = Matrix.Identity(4)

    # 2. 在 align_clip 的 align_frame 實測雙手掌心世界位置
    act, slot = _find_nla_action(rig, align_clip)
    old_act = rig.animation_data.action
    old_slot = getattr(rig.animation_data, "action_slot", None)
    rig.animation_data.action = act
    if slot is not None:
        rig.animation_data.action_slot = slot
    bpy.context.scene.frame_set(align_frame)

    mw = rig.matrix_world.copy()
    mw_inv = mw.inverted()
    pb_rh = rig.pose.bones[bone_name]
    pb_lh = rig.pose.bones[offhand_name]
    b_rh = rig.data.bones[bone_name]

    p_rh = mw @ pb_rh.head.lerp(pb_rh.tail, palm_lerp)
    p_lh = mw @ pb_lh.head.lerp(pb_lh.tail, palm_lerp)
    hand_dist = float((p_rh - p_lh).length)

    # 劍軸（劍柄→劍尖）沿 LeftHand → RightHand 延伸，使雙手牢牢握住同一條劍柄
    z_axis = (p_rh - p_lh).normalized()
    # 預設刃口朝角色正前方 (-Y) 投影到垂直於劍軸的平面，讓揮斬劈砍刃面始終朝前
    ref_fwd = Vector((0.0, -1.0, 0.0))
    proj = ref_fwd - z_axis * ref_fwd.dot(z_axis)
    if proj.length < 1e-4:
        ref_fwd = Vector((1.0, 0.0, 0.0))
        proj = ref_fwd - z_axis * ref_fwd.dot(z_axis)
    y_axis = proj.normalized()
    x_axis = y_axis.cross(z_axis).normalized()
    y_axis = z_axis.cross(x_axis).normalized()

    if abs(blade_roll_deg) > 1e-4:
        q_roll = Matrix.Rotation(math.radians(blade_roll_deg), 3, z_axis)
        x_axis = (q_roll @ x_axis).normalized()
        y_axis = (q_roll @ y_axis).normalized()

    # 建構目標姿勢下的武器世界變換矩陣
    m_pose_w = Matrix((
        (x_axis.x, y_axis.x, z_axis.x, p_rh.x),
        (x_axis.y, y_axis.y, z_axis.y, p_rh.y),
        (x_axis.z, y_axis.z, z_axis.z, p_rh.z),
        (0.0, 0.0, 0.0, 1.0),
    ))

    # 計算 RightHand 骨頭從 Rest 到 Pose 的精確世界蒙皮矩陣，並反推 Rest 姿武器矩陣
    t_skin_w = mw @ pb_rh.matrix @ b_rh.matrix_local.inverted() @ mw_inv
    m_rest_w = t_skin_w.inverted() @ m_pose_w

    # 還原骨架至靜止姿
    rig.animation_data.action = old_act
    if old_slot is not None:
        rig.animation_data.action_slot = old_slot
    for pb in rig.pose.bones:
        pb.matrix_basis.identity()
    bpy.context.scene.frame_set(0)

    part_obj.data.transform(m_rest_w)
    part_obj.matrix_world = Matrix.Identity(4)

    info = {
        "align_clip": align_clip,
        "align_frame": align_frame,
        "length_m": round(length_m, 4),
        "grip_ratio": grip_ratio,
        "hand_dist_m": round(hand_dist, 4),
        "p_rh_world": [round(float(c), 4) for c in p_rh],
        "p_lh_world": [round(float(c), 4) for c in p_lh],
        "blade_axis_pose": [round(float(c), 4) for c in z_axis],
        "blade_roll_deg": blade_roll_deg,
    }
    log(f"巨劍雙手軸向對齊完成：{info}")
    return info


def _assign_rigid_bone(part_obj: bpy.types.Object, bone_name: str) -> None:
    part_obj.vertex_groups.clear()
    vg = part_obj.vertex_groups.new(name=bone_name)
    vg.add(list(range(len(part_obj.data.vertices))), 1.0, "REPLACE")


def _audit_skin_weights(obj: bpy.types.Object) -> dict[str, Any]:
    unweighted = 0
    max_inf = 0
    min_nz = 1.0
    max_sum_err = 0.0
    for v in obj.data.vertices:
        ws = [g.weight for g in v.groups if g.weight > 0.0]
        if not ws:
            unweighted += 1
            continue
        max_inf = max(max_inf, len(ws))
        min_nz = min(min_nz, min(ws))
        max_sum_err = max(max_sum_err, abs(sum(ws) - 1.0))
    return {
        "verts": len(obj.data.vertices),
        "repaired_unweighted": 0,
        "unweighted_after": unweighted,
        "max_influences_after": max_inf,
        "min_nonzero_weight": round(float(min_nz), 4),
        "max_sum_err": round(float(max_sum_err), 6),
    }


def _vert_indices_by_material(obj: bpy.types.Object, mat_index: int) -> np.ndarray:
    """依材質槽索引取得屬於該組件（如 0=本體、1=配件）的頂點索引陣列。"""
    vset: set[int] = set()
    for poly in obj.data.polygons:
        if poly.material_index == mat_index:
            vset.update(poly.vertices)
    return np.array(sorted(vset), dtype=np.int32)


def _vert_indices_by_bone(obj: bpy.types.Object, bone_name: str, min_w: float = 0.99) -> np.ndarray:
    """取得剛性綁定於指定骨頭（權重 >= min_w）的頂點索引陣列（如巨劍）。"""
    vg = obj.vertex_groups.get(bone_name)
    if vg is None:
        return np.array([], dtype=np.int32)
    idx = vg.index
    out: list[int] = []
    for v in obj.data.vertices:
        for g in v.groups:
            if g.group == idx and g.weight >= min_w:
                out.append(v.index)
                break
    return np.array(out, dtype=np.int32)


def _ground_walk_per_frame(
    rig: bpy.types.Object,
    lod0: bpy.types.Object,
    body_idx: np.ndarray,
    act: bpy.types.Action,
    slot: Any,
) -> dict[str, Any]:
    """為移動循環逐幀補齊支撐腳貼地 Z 偏移（平滑循環濾波），徹底消除步態半程懸浮。"""
    rig.animation_data.action = act
    if slot is not None:
        rig.animation_data.action_slot = slot
    f0, f1 = int(act.frame_range[0]), int(act.frame_range[1])
    z_unit = mra._hips_local_z_unit(rig)

    min_zs: list[float] = []
    for f in range(f0, f1 + 1):
        bpy.context.scene.frame_set(f)
        co = psk.evaluated_co(lod0)
        min_zs.append(float(co[body_idx, 2].min()))

    # 以循環平滑（頭尾相接）計算每幀貼地補正，避免硬切抖動且保持首尾完全閉合
    n = len(min_zs)
    span = max(n - 1, 1)
    raw_dz = [-z for z in min_zs]
    smooth_dz: list[float] = []
    for i in range(n):
        j_prev = (i - 1) % span
        j_curr = i % span
        j_next = (i + 1) % span
        val = 0.25 * raw_dz[j_prev] + 0.50 * raw_dz[j_curr] + 0.25 * raw_dz[j_next]
        # 確保不穿破 Z=0 地面
        if min_zs[i] + val < -0.005:
            val = -min_zs[i]
        smooth_dz.append(val)
    smooth_dz[-1] = smooth_dz[0]

    for i, dz in enumerate(smooth_dz):
        f = f0 + i
        bpy.context.scene.frame_set(f)
        pb = rig.pose.bones[mra.HIPS_BONE]
        pb.location = pb.location + z_unit * dz
        pb.keyframe_insert("location", frame=f, group=mra.HIPS_BONE)

    after_zs: list[float] = []
    for f in range(f0, f1 + 1):
        bpy.context.scene.frame_set(f)
        after_zs.append(float(psk.evaluated_co(lod0)[body_idx, 2].min()))
    return {
        "before_min_max_m": [round(min(min_zs), 4), round(max(min_zs), 4)],
        "after_min_max_m": [round(min(after_zs), 4), round(max(after_zs), 4)],
    }


def _ground_death_body_and_weapon(
    rig: bpy.types.Object,
    lod0: bpy.types.Object,
    body_idx: np.ndarray,
    weapon_idx: np.ndarray,
    act: bpy.types.Action,
    slot: Any,
    weapon_bone: str = "mixamorig:RightHand",
) -> dict[str, Any]:
    """先讓倒地本體末幀精準貼齊 Z=0，再平滑旋轉持武手腕使巨劍平放於地面上方，杜絕本體浮空或武器穿地。"""
    rig.animation_data.action = act
    if slot is not None:
        rig.animation_data.action_slot = slot
    f0, f1 = int(act.frame_range[0]), int(act.frame_range[1])
    z_unit = mra._hips_local_z_unit(rig)

    # 1. 僅以本體頂點重作平滑貼地（讓背甲與靴底自然貼齊地面 Z=0）
    body_zs: list[float] = []
    for f in range(f0, f1 + 1):
        bpy.context.scene.frame_set(f)
        body_zs.append(float(psk.evaluated_co(lod0)[body_idx, 2].min()))
    final_body = body_zs[-1]
    span = max(f1 - f0, 1)
    for i, bz in enumerate(body_zs):
        t = i / float(span)
        s = min(max((t - 0.30) / 0.70, 0.0), 1.0)
        s = s * s * (3.0 - 2.0 * s)
        dz = -final_body * s
        if bz + dz < -0.004:
            dz = -bz
        f = f0 + i
        bpy.context.scene.frame_set(f)
        pb = rig.pose.bones[mra.HIPS_BONE]
        pb.location = pb.location + z_unit * dz
        pb.keyframe_insert("location", frame=f, group=mra.HIPS_BONE)

    # 2. 逐幀檢查巨劍最低點，若穿入地面則繞水平軸最小角度上抬手腕讓劍身自然平躺於地
    fixed_frames = 0
    if len(weapon_idx) > 0 and weapon_bone in rig.pose.bones:
        mw = rig.matrix_world.copy()
        mw3 = mw.to_3x3().normalized()
        up = Vector((0.0, 0.0, 1.0))
        pb_w = rig.pose.bones[weapon_bone]
        # 記錄各幀所需的最小水平上抬量，先偵測再平滑套用
        for f in range(f0, f1 + 1):
            bpy.context.scene.frame_set(f)
            co = psk.evaluated_co(lod0)
            w_co = co[weapon_idx]
            w_min = float(w_co[:, 2].min())
            if w_min >= 0.005:
                continue
            p_hand = mw @ pb_w.head
            deep_i = int(np.argmin(w_co[:, 2]))
            p_deep = Vector((float(w_co[deep_i, 0]), float(w_co[deep_i, 1]), float(w_co[deep_i, 2])))
            v_deep = p_deep - p_hand
            axis = v_deep.cross(up)
            if axis.length < 1e-4:
                axis = Vector((1.0, 0.0, 0.0))
            else:
                axis.normalize()

            rel = w_co - np.array([p_hand.x, p_hand.y, p_hand.z], dtype=np.float32)

            def min_z_at(deg: float) -> float:
                rm = np.array(Matrix.Rotation(math.radians(deg), 3, axis), dtype=np.float32)
                rot_z = rel @ rm[2, :] + float(p_hand.z)
                return float(rot_z.min())

            # 掃描正負方向找出使整體巨劍最低點 >= 0.012m 的最小轉角
            best_deg: float | None = None
            for sign in (1.0, -1.0):
                lo_d, hi_d = 0.0, 95.0
                # 先粗掃找到能抬高至 >= 0.012 的最小區間
                found_hi = None
                for step_d in range(5, 96, 5):
                    if min_z_at(sign * step_d) >= 0.012:
                        found_hi = float(step_d)
                        lo_d = float(step_d - 5)
                        break
                if found_hi is None:
                    continue
                hi_d = found_hi
                for _ in range(12):
                    mid_d = 0.5 * (lo_d + hi_d)
                    if min_z_at(sign * mid_d) >= 0.012:
                        hi_d = mid_d
                    else:
                        lo_d = mid_d
                cand = sign * hi_d
                if best_deg is None or abs(cand) < abs(best_deg):
                    best_deg = cand

            if best_deg is None:
                # 退回搜尋 0..180° 內最低點最高者
                grid = [(d, min_z_at(float(d))) for d in range(-120, 121, 5)]
                best_deg = float(max(grid, key=lambda x: x[1])[0])

            q_world = Quaternion(axis, math.radians(best_deg))
            m_bone_w = mw3 @ pb_w.matrix.to_3x3()
            q_local = (m_bone_w.inverted() @ q_world.to_matrix() @ m_bone_w).to_quaternion()
            pb_w.rotation_mode = "QUATERNION"
            pb_w.rotation_quaternion = (pb_w.rotation_quaternion @ q_local).normalized()
            pb_w.keyframe_insert("rotation_quaternion", frame=f, group=weapon_bone)
            fixed_frames += 1

    bpy.context.scene.frame_set(f1)
    co_after = psk.evaluated_co(lod0)
    final_body_after = float(co_after[body_idx, 2].min())
    final_weapon_after = float(co_after[weapon_idx, 2].min()) if len(weapon_idx) > 0 else 0.0
    final_total_after = float(co_after[:, 2].min())
    return {
        "final_body_min_z_m": round(final_body_after, 4),
        "final_weapon_min_z_m": round(final_weapon_after, 4),
        "final_total_min_z_m": round(final_total_after, 4),
        "weapon_wrist_adjusted_frames": fixed_frames,
    }


def _render_assembled_contact_sheet(
    rig: bpy.types.Object,
    lod0: bpy.types.Object,
    clips_info: dict[str, dict[str, Any]],
    out_dir: pathlib.Path,
    height_m: float,
) -> pathlib.Path:
    """重新渲染含王冠與巨劍的完整動作接觸表，動態放大鏡頭確保 6m 巨劍完整入鏡。"""
    out_dir.mkdir(parents=True, exist_ok=True)
    lod0.hide_render = False
    lod0.hide_viewport = False

    bpy.ops.mesh.primitive_plane_add(size=max(8.0, height_m * 5.0), location=(0.0, 0.0, 0.0))
    floor = bpy.context.active_object
    floor.name = "_qa_floor"
    fmat = bpy.data.materials.new("_qa_floor_mat")
    fmat.use_nodes = True
    bsdf = fmat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (0.20, 0.21, 0.23, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.88
    floor.data.materials.append(fmat)

    scene = bpy.context.scene
    old_engine = scene.render.engine
    old_world = scene.world
    rr.set_engine(scene, "tex")
    rr.setup_world(scene)
    scene.render.resolution_x = 512
    scene.render.resolution_y = 512
    scene.render.film_transparent = False
    scene.render.image_settings.file_format = "PNG"

    sun_d = bpy.data.lights.new("_anim_sun", type="SUN")
    sun_d.energy = 2.6
    sun_o = bpy.data.objects.new("_anim_sun", sun_d)
    sun_o.rotation_euler = (math.radians(48.0), 0.0, math.radians(-35.0))
    scene.collection.objects.link(sun_o)

    actions: dict[str, tuple[bpy.types.Action, Any]] = {}
    for trk in rig.animation_data.nla_tracks:
        if trk.strips and trk.strips[0].action is not None:
            actions[trk.name] = (trk.strips[0].action, getattr(trk.strips[0], "action_slot", None))

    shots_spec: list[tuple[str, float | None, float, float]] = [
        ("idle", 0.30, 35.0, 12.0),
        ("idle", 0.30, -35.0, 12.0),
        ("move", 0.00, 60.0, 10.0),
        ("move", 0.50, 60.0, 10.0),
    ]
    atk_names = [k for k in ("attack_cone", "attack_pounce", "attack_slam", "attack_summon") if k in actions]
    for aname in atk_names:
        shots_spec.append((aname, None, 40.0, 12.0))
    shots_spec.extend([
        ("death", 0.50, 70.0, 14.0),
        ("death", 1.00, 70.0, 16.0),
    ])

    tiles: list[pathlib.Path] = []
    for idx, (cname, ratio, yaw, pitch) in enumerate(shots_spec):
        if cname not in actions:
            continue
        act, slot = actions[cname]
        rig.animation_data.action = act
        if slot is not None:
            rig.animation_data.action_slot = slot
        f0, f1 = int(act.frame_range[0]), int(act.frame_range[1])
        if ratio is None:
            frame = int(clips_info[cname].get("attack_peak_frame", (f0 + f1) // 2))
        else:
            frame = f0 + int(round((f1 - f0) * ratio))
        bpy.context.scene.frame_set(frame)
        co_f = psk.evaluated_co(lod0)
        lo_f, hi_f = co_f.min(0), co_f.max(0)
        c_mid = 0.5 * (lo_f + hi_f)
        span_xyz = float(max(hi_f[0] - lo_f[0], hi_f[1] - lo_f[1], hi_f[2] - lo_f[2]))
        center = Vector((float(c_mid[0]), float(c_mid[1]), max(float(c_mid[2]), 0.45)))
        ortho_sz = max(height_m * 1.45, span_xyz * 1.18)

        yr, pr_rad = math.radians(yaw), math.radians(pitch)
        direction = Vector((math.sin(yr) * math.cos(pr_rad), -math.cos(yr) * math.cos(pr_rad), math.sin(pr_rad)))
        rr.make_camera(scene, center, direction, ortho_sz)
        out_p = out_dir / f"assembled_{idx:02d}_{cname}_{frame:03d}.png"
        rr.render(scene, out_p)
        tiles.append(out_p)

    # 追加一張頭冠與胸口特寫正面圖，細查王冠貼合與眼距
    act_i, slot_i = actions["idle"]
    rig.animation_data.action = act_i
    if slot_i is not None:
        rig.animation_data.action_slot = slot_i
    bpy.context.scene.frame_set(0)
    co_i = psk.evaluated_co(lod0)
    top_z = float(co_i[:, 2].max())
    center_head = Vector((0.0, -0.05, height_m * 0.88))
    rr.make_camera(scene, center_head, Vector((0.18, -0.97, 0.14)).normalized(), max(1.15, (top_z - height_m * 0.65) * 1.45))
    head_p = out_dir / "assembled_head_closeup.png"
    rr.render(scene, head_p)
    tiles.append(head_p)

    grid_path = out_dir / "_anim_contact_sheet.png"
    mra._compose_grid(tiles, grid_path, cols=4)

    for o in list(bpy.data.objects):
        if o.type in ("CAMERA", "LIGHT") or o.name == "_qa_floor":
            bpy.data.objects.remove(o, do_unlink=True)
    bpy.data.lights.remove(sun_d, do_unlink=True)
    scene.world = old_world
    scene.render.engine = old_engine
    rig.animation_data.action = None
    for pb in rig.pose.bones:
        pb.matrix_basis.identity()
    bpy.context.scene.frame_set(0)
    return grid_path


def main() -> int:
    argv = sys.argv[sys.argv.index("--") + 1 :]
    recipe_path = pathlib.Path(argv[0]).resolve()
    art_override = argv[argv.index("--art-source") + 1] if "--art-source" in argv else None
    pose_only = "--pose-only" in argv

    loaded = pr.load_recipe(recipe_path, art_source_override=art_override)
    rec = loaded["recipe"]
    work = pathlib.Path(loaded["meta"]["work_dir"])
    mid = rec["id"]
    prof = rec["profile"]
    height_m = float(prof["height_m"])
    parts_cfg = rec.get("parts", {})
    items: list[dict[str, Any]] = list(parts_cfg.get("items", []))
    if not items:
        raise RuntimeError(f"配方 {mid} 缺少 parts.items")

    tex_px = int(parts_cfg.get("tex_px", 2048))
    margin_px = int(parts_cfg.get("bake_margin_px", 24))
    ao_floor = float(parts_cfg.get("ao_floor", 0.4))
    extrusion = float(parts_cfg.get("extrusion", 0.018))
    weld_dist = float(rec.get("conform", {}).get("weld_dist", 1e-5))

    anim_dir = work / "anim"
    lod_dir = work / "lod"
    parts_bake_dir = lod_dir / "parts_bake"
    parts_bake_dir.mkdir(parents=True, exist_ok=True)

    rigged_blend = anim_dir / f"{mid}_rigged.blend"
    body_backup_blend = anim_dir / f"{mid}_rigged_body_only.blend"
    lod_report_path = lod_dir / f"{mid}_lod_report.json"
    anim_report_path = anim_dir / f"{mid}_anim_report.json"

    lod_report = json.loads(lod_report_path.read_text(encoding="utf-8"))
    anim_report = json.loads(anim_report_path.read_text(encoding="utf-8"))
    t0 = time.time()

    if pose_only:
        bpy.ops.wm.open_mainfile(filepath=str(rigged_blend))
        rig = bpy.data.objects["rig"]
        lod0 = bpy.data.objects[f"{mid}_lod0"]
        log(f"以 --pose-only 載入已組裝模型：{rigged_blend.name}")
    else:
        # 首次執行先備份純本體綁骨檔，重複微調配件位置時直接由純本體檔重組，不會重複疊加！
        if not body_backup_blend.is_file():
            import shutil

            shutil.copy2(rigged_blend, body_backup_blend)
            log(f"已備份純本體綁骨檔：{body_backup_blend.name}")

        bpy.ops.wm.open_mainfile(filepath=str(body_backup_blend))
        scene = bpy.context.scene
        scene.render.engine = "CYCLES"
        scene.cycles.device = "GPU"
        scene.cycles.samples = 4
        dev = cf.enable_gpu()

        rig = bpy.data.objects["rig"]
        lod0 = bpy.data.objects[f"{mid}_lod0"]
        uv_name = lod0.data.uv_layers[0].name if lod0.data.uv_layers else "UVMap"
        landmarks = anim_report["skeleton"]["landmarks"]

        # 暫時隱藏本體與骨架，避免干擾配件 Cycles 烘焙射線與 AO
        lod0.hide_render = True
        lod0.hide_viewport = True
        rig.hide_render = True

        all_hi: list[bpy.types.Object] = []
        part_lows: list[bpy.types.Object] = []
        part_offsets: dict[str, float] = {}
        part_topos: dict[str, dict[str, Any]] = {}

        for idx, part in enumerate(items):
            x_off = 12.0 * (idx + 1)
            part_offsets[part["name"]] = x_off
            hi_objs, low_obj, topo = _prepare_part_high_and_low(part, x_off, weld_dist)
            all_hi.extend(hi_objs)
            part_lows.append(low_obj)
            part_topos[part["name"]] = topo

        # 合併所有配件低模做一次共用 Smart UV 與單圖集 2048 ORM Cycles GPU 烘焙
        cf.select_only(part_lows, part_lows[0])
        if len(part_lows) > 1:
            bpy.ops.object.join()
        atlas_low = bpy.context.view_layer.objects.active
        atlas_low.name = f"_{mid}_parts_atlas"

        cf.select_only([atlas_low], atlas_low)
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.uv.smart_project(angle_limit=math.radians(66.0), island_margin=0.004)
        bpy.ops.uv.pack_islands(margin=0.008)
        bpy.ops.object.mode_set(mode="OBJECT")

        log(f"開始共用配件圖集烘焙（{tex_px}²，裝置：{dev}）")
        parts_bake_info = cf.bake_pbr_set(
            f"{mid}_parts",
            atlas_low,
            all_hi,
            tex_px,
            extrusion,
            margin_px,
            ao_floor,
            parts_bake_dir,
            inpaint_holes=True,
        )
        parts_mat = atlas_low.data.materials[0]
        parts_nrm_b = mc.inspect_normal_blue_mean(parts_mat.node_tree.nodes["normal"].image)
        parts_emissive = mc.inspect_emissive_pixels(parts_mat.node_tree.nodes["color"].image)
        log(
            f"配件圖集烘焙完成：AO={parts_bake_info['ao']}，Normal B={parts_nrm_b}，"
            f"自發光探測={parts_emissive}"
        )

        # 清除配件高模，還原本體可見性
        for o in all_hi:
            if o.name in bpy.data.objects:
                bpy.data.objects.remove(o, do_unlink=True)
        lod0.hide_render = False
        lod0.hide_viewport = False
        rig.hide_render = False

        # 依分件群組拆回獨立配件、對齊至骨架並賦予剛性單骨權重
        aligned_parts: list[bpy.types.Object] = []
        align_reports: dict[str, Any] = {}
        for part in items:
            pname = str(part["name"])
            kind = str(part["kind"])
            bone_name = str(part["bone"])
            pobj = _split_part_from_atlas(atlas_low, pname, part_offsets[pname], uv_name)
            if kind == "helmet":
                align_reports[pname] = _align_helmet_to_head(pobj, lod0, landmarks, height_m, part)
            elif kind == "greatsword":
                align_reports[pname] = _align_greatsword_to_hands(pobj, rig, part)
            else:
                raise ValueError(f"不支援的配件類型：{kind}")
            _assign_rigid_bone(pobj, bone_name)
            aligned_parts.append(pobj)

        bpy.data.objects.remove(atlas_low, do_unlink=True)

        # 合併配件進本體 lod0（確保最終僅 1 個 Skinned Mesh、2 張材質槽）
        cf.select_only([lod0] + aligned_parts, lod0)
        bpy.ops.object.join()

        # 確認合併後拓撲與蒙皮權重衛生
        bm_chk = bmesh.new()
        bm_chk.from_mesh(lod0.data)
        final_topo = {
            "verts": len(bm_chk.verts),
            "tris": sum(len(f.verts) - 2 for f in bm_chk.faces),
            "true_non_manifold_edges": sum(1 for e in bm_chk.edges if len(e.link_faces) > 2),
            "boundary_edges": sum(1 for e in bm_chk.edges if e.is_boundary),
            "isolated_verts": sum(1 for v in bm_chk.verts if not v.link_faces),
        }
        bm_chk.free()
        final_skin = _audit_skin_weights(lod0)
        mat_count = len(lod0.data.materials)
        log(
            f"合併完成：總面數={final_topo['tris']}（本體+配件），材質數={mat_count}，"
            f"nm={final_topo['true_non_manifold_edges']}，iso={final_topo['isolated_verts']}，"
            f"蒙皮={final_skin}"
        )

        lod_report["lod0"]["verts"] = final_topo["verts"]
        lod_report["lod0"]["tris"] = final_topo["tris"]
        lod_report["lod0"]["true_non_manifold_edges"] = final_topo["true_non_manifold_edges"]
        lod_report["lod0"]["isolated_verts"] = final_topo["isolated_verts"]
        lod_report["lod0"]["materials"] = mat_count
        lod_report["parts"] = {
            "tex_px": tex_px,
            "bake": parts_bake_info,
            "normal_blue_mean": parts_nrm_b,
            "emissive_probe": parts_emissive,
            "topos": part_topos,
            "alignment": align_reports,
        }
        lod_report_path.write_text(json.dumps(lod_report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        anim_report["skin"]["lod0"] = final_skin

    # 1. 移動步態逐幀貼地（消除雙足半程懸浮，保持循環首尾閉合）
    body_idx = _vert_indices_by_material(lod0, 0)
    weapon_item = next((p for p in items if p.get("kind") == "greatsword"), None)
    weapon_bone = str(weapon_item.get("bone", "mixamorig:RightHand")) if weapon_item else "mixamorig:RightHand"
    parts_idx = _vert_indices_by_material(lod0, 1)
    weapon_bone_idx = _vert_indices_by_bone(lod0, weapon_bone, min_w=0.99)
    weapon_idx = np.intersect1d(parts_idx, weapon_bone_idx)

    move_act, move_slot = _find_nla_action(rig, "move")
    move_ground = _ground_walk_per_frame(rig, lod0, body_idx, move_act, move_slot)
    anim_report["clips"]["move"]["ground_walk_per_frame"] = move_ground
    log(f"移動逐幀貼地完成：{move_ground}")

    # 2. 死亡本體+王冠貼地 + 持武手腕平滑平放巨劍（本體與王冠角不穿地、巨劍平躺地面上方）
    all_idx = np.arange(len(lod0.data.vertices), dtype=np.int32)
    body_crown_idx = np.setdiff1d(all_idx, weapon_idx) if len(weapon_idx) > 0 else body_idx
    death_act, death_slot = _find_nla_action(rig, "death")
    death_ground = _ground_death_body_and_weapon(
        rig, lod0, body_crown_idx, weapon_idx, death_act, death_slot, weapon_bone=weapon_bone
    )
    anim_report["clips"]["death"]["ground_snap_assembled"] = death_ground
    log(f"死亡貼地與巨劍平放完成：{death_ground}")

    rig.animation_data.action = None
    for pb in rig.pose.bones:
        pb.matrix_basis.identity()
    bpy.context.scene.frame_set(0)

    # 重新渲染完整組裝版動作接觸表（含頭部王冠特寫與 6m 巨劍全貌）
    contact_sheet = _render_assembled_contact_sheet(
        rig, lod0, anim_report["clips"], anim_dir / "preview", height_m=height_m
    )

    nm.pack_all_images()
    bpy.ops.wm.save_as_mainfile(filepath=str(rigged_blend))

    anim_report["contact_sheet"] = str(contact_sheet)
    anim_report["parts_assembled"] = True
    anim_report_path.write_text(json.dumps(anim_report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    log(f"完成：{rigged_blend}（耗時 {round(time.time() - t0, 1)}s）")
    return 0


if __name__ == "__main__":
    sys.exit(main())
