"""通用世界空間逐骨動作重定向（支援 Mixamo T-Pose FBX、Tripo GLB、影片動捕 FBX → A-Pose 目標骨架）。

核心原理：
1. 解決 Mixamo Without-Skin／預設假人動作一律採 T-Pose 靜止骨架，但角色蒙皮骨架為 A-Pose（手臂下垂約 58°）
   與骨頭 Roll 差異的問題。
2. 先將目標骨架各骨頭沿最小擺動（rotation_difference）對齊至來源靜止骨方向（建立對齊基準 R_dst_ref），
   再逐格套用來源骨頭的世界空間相對旋轉 ΔR = R_src_pose · R_src_rest⁻¹（對骨頭 Roll 完全不變）：
   R_dst_pose(f) = ΔR(f) · R_dst_ref。
3. 骨盆（Hips）位移依雙方靜止骨盆高度比縮放，並提供人體解剖合理性自動檢查（偵測手臂反折跨中線、手位高度等）。
"""

import math
import pathlib
import sys
from typing import Any

sys.dont_write_bytecode = True

import bpy  # noqa: E402
from mathutils import Matrix, Quaternion, Vector  # noqa: E402

HIPS_BONE = "mixamorig:Hips"
CHECK_LIMBS = (
    "mixamorig:LeftArm",
    "mixamorig:RightArm",
    "mixamorig:LeftForeArm",
    "mixamorig:RightForeArm",
)


def log(msg: str) -> None:
    print(f"[retarget_anim] {msg}", flush=True)


def _import_source_armature(anim_path: pathlib.Path) -> tuple[bpy.types.Object, list[bpy.types.Object]]:
    before = set(bpy.data.objects)
    ext = anim_path.suffix.lower()
    if ext == ".fbx":
        bpy.ops.import_scene.fbx(filepath=str(anim_path))
    elif ext in (".glb", ".gltf"):
        bpy.ops.import_scene.gltf(filepath=str(anim_path))
    else:
        raise ValueError(f"不支援的動作來源格式：{anim_path}")
    new_objs = [o for o in bpy.data.objects if o not in before]
    arm = next((o for o in new_objs if o.type == "ARMATURE"), None)
    if arm is None:
        raise RuntimeError(f"動作檔內找不到骨架：{anim_path}")
    return arm, new_objs


def _ordered_common_bones(dst: bpy.types.Object, src: bpy.types.Object) -> list[str]:
    src_names = set(src.data.bones.keys())
    ordered: list[str] = []
    seen: set[str] = set()

    def visit(bone: bpy.types.Bone) -> None:
        if bone.name in seen:
            return
        if bone.parent is not None:
            visit(bone.parent)
        seen.add(bone.name)
        if bone.name in src_names:
            ordered.append(bone.name)

    for b in dst.data.bones:
        visit(b)
    return ordered


def _max_rest_diff_deg(dst: bpy.types.Object, src: bpy.types.Object) -> float:
    dst_m3 = dst.matrix_world.to_3x3().normalized()
    src_m3 = src.matrix_world.to_3x3().normalized()
    worst = 0.0
    for name in CHECK_LIMBS:
        if name not in dst.data.bones or name not in src.data.bones:
            continue
        dr = dst_m3 @ dst.data.bones[name].matrix_local.to_3x3()
        sr = src_m3 @ src.data.bones[name].matrix_local.to_3x3()
        # 同時量骨軸方向差與法線（roll）差
        for col_idx in (1, 2):
            dot = max(-1.0, min(1.0, float(dr.col[col_idx].normalized().dot(sr.col[col_idx].normalized()))))
            worst = max(worst, math.degrees(math.acos(dot)))
    return worst


def import_retargeted_action(
    anim_path: str | pathlib.Path,
    dst_rig: bpy.types.Object,
    clip_name: str,
) -> tuple[bpy.types.Action, Any, dict[str, Any]]:
    """匯入動作檔並逐格重定向至 dst_rig，回傳 (action, action_slot, retarget_report)。"""
    src_path = pathlib.Path(anim_path).resolve()
    src_arm, imported_objs = _import_source_armature(src_path)
    if src_arm.animation_data is None or src_arm.animation_data.action is None:
        raise RuntimeError(f"動作檔內無 Action：{src_path}")
    src_act = src_arm.animation_data.action
    src_slot = getattr(src_arm.animation_data, "action_slot", None)
    f0, f1 = int(src_act.frame_range[0]), int(src_act.frame_range[1])

    # 先將雙方歸零到各自靜止姿，量測靜止世界旋轉與骨盆高度
    src_arm.animation_data.action = None
    for pb in src_arm.pose.bones:
        pb.matrix_basis.identity()
    if dst_rig.animation_data is None:
        dst_rig.animation_data_create()
    dst_rig.animation_data.action = None
    for pb in dst_rig.pose.bones:
        pb.matrix_basis.identity()
    bpy.context.view_layer.update()

    rest_diff = _max_rest_diff_deg(dst_rig, src_arm)
    common = _ordered_common_bones(dst_rig, src_arm)
    dst_mw = dst_rig.matrix_world.copy()
    dst_mw_inv = dst_mw.inverted()
    dst_m3 = dst_mw.to_3x3().normalized()
    dst_m3_inv = dst_m3.inverted()
    src_mw = src_arm.matrix_world.copy()
    src_m3 = src_mw.to_3x3().normalized()

    src_rest_w: dict[str, Matrix] = {}
    dst_ref_w: dict[str, Matrix] = {}
    for name in common:
        sr = src_m3 @ src_arm.data.bones[name].matrix_local.to_3x3()
        dr = dst_m3 @ dst_rig.data.bones[name].matrix_local.to_3x3()
        src_rest_w[name] = sr
        q_align = dr.col[1].normalized().rotation_difference(sr.col[1].normalized())
        dst_ref_w[name] = q_align.to_matrix() @ dr

    hips_scale = 1.0
    src_hips_rest_w = Vector((0.0, 0.0, 0.0))
    dst_hips_rest_w = Vector((0.0, 0.0, 0.0))
    dst_hips_inv = Matrix.Identity(4)
    has_hips = HIPS_BONE in common
    if has_hips:
        src_hips_rest_w = src_mw @ src_arm.data.bones[HIPS_BONE].head_local
        dst_hips_rest_w = dst_mw @ dst_rig.data.bones[HIPS_BONE].head_local
        hips_scale = float(dst_hips_rest_w.z) / max(float(src_hips_rest_w.z), 1e-4)
        dst_hips_inv = dst_rig.data.bones[HIPS_BONE].matrix_local.inverted()

    # 還原來源動作並建立目標新 Action
    src_arm.animation_data.action = src_act
    if src_slot is not None:
        src_arm.animation_data.action_slot = src_slot

    new_act = bpy.data.actions.new(name=clip_name)
    dst_rig.animation_data.action = new_act
    new_slot = getattr(dst_rig.animation_data, "action_slot", None)
    for name in common:
        dst_rig.pose.bones[name].rotation_mode = "QUATERNION"

    prev_q: dict[str, Quaternion] = {}
    foot_min_z = 999.0
    foot_bones = [
        b
        for b in ("mixamorig:LeftFoot", "mixamorig:RightFoot", "mixamorig:LeftToeBase", "mixamorig:RightToeBase")
        if b in dst_rig.pose.bones
    ]

    for f in range(f0, f1 + 1):
        bpy.context.scene.frame_set(f)
        dst_pose_rig: dict[str, Matrix] = {}
        for name in common:
            sp = src_arm.pose.bones[name]
            s_pose_w = src_m3 @ sp.matrix.to_3x3()
            delta_w = s_pose_w @ src_rest_w[name].inverted()
            target_w = delta_w @ dst_ref_w[name]
            target_rig = dst_m3_inv @ target_w
            db = dst_rig.data.bones[name]
            if db.parent is not None and db.parent.name in dst_pose_rig:
                parent_rig = dst_pose_rig[db.parent.name]
                rest_rel = db.parent.matrix_local.to_3x3().inverted() @ db.matrix_local.to_3x3()
                basis = (parent_rig @ rest_rel).inverted() @ target_rig
            else:
                basis = db.matrix_local.to_3x3().inverted() @ target_rig
            dst_pose_rig[name] = target_rig
            q = basis.to_quaternion().normalized()
            if name in prev_q and q.dot(prev_q[name]) < 0.0:
                q.negate()
            prev_q[name] = q
            pb = dst_rig.pose.bones[name]
            pb.rotation_quaternion = q
            pb.keyframe_insert("rotation_quaternion", frame=f, group=name)

        if has_hips:
            src_hips_w = src_mw @ src_arm.pose.bones[HIPS_BONE].head
            delta_hips_w = (src_hips_w - src_hips_rest_w) * hips_scale
            dst_hips_target_rig = dst_mw_inv @ (dst_hips_rest_w + delta_hips_w)
            pb_h = dst_rig.pose.bones[HIPS_BONE]
            pb_h.location = dst_hips_inv @ dst_hips_target_rig
            pb_h.keyframe_insert("location", frame=f, group=HIPS_BONE)

        if f == f0 or f == (f0 + f1) // 2 or f == f1:
            bpy.context.view_layer.update()
            for fb in foot_bones:
                z_val = float((dst_mw @ dst_rig.pose.bones[fb].head).z)
                foot_min_z = min(foot_min_z, z_val)

    new_slot = getattr(dst_rig.animation_data, "action_slot", None)

    # 清除暫時匯入的來源骨架、雜項網格與舊 Action
    for obj in imported_objs:
        if obj.name in bpy.data.objects:
            bpy.data.objects.remove(obj, do_unlink=True)
    if src_act.users == 0:
        bpy.data.actions.remove(src_act, do_unlink=True)

    info = {
        "retargeted": True,
        "rest_diff_deg": round(rest_diff, 1),
        "common_bones": len(common),
        "hips_scale": round(hips_scale, 4),
        "frames": [f0, f1],
        "foot_min_z_cm": round(foot_min_z * 100.0, 2) if foot_min_z < 900.0 else None,
    }
    log(f"{clip_name}: rest_diff={info['rest_diff_deg']}° bones={len(common)} hips_scale={info['hips_scale']} foot_z={info['foot_min_z_cm']}cm")
    return new_act, new_slot, info


def check_anatomy(rig: bpy.types.Object, act: bpy.types.Action, stride: int = 2) -> dict[str, Any]:
    """檢查手臂關節合理性：偵測手臂異常反折到背後跨過身體中線，並回報雙手高度區間。"""
    f0, f1 = int(act.frame_range[0]), int(act.frame_range[1])
    mw = rig.matrix_world
    r_cross_behind = 0
    l_cross_behind = 0
    r_z_vals: list[float] = []
    l_z_vals: list[float] = []
    frames = 0
    for f in range(f0, f1 + 1, max(1, stride)):
        bpy.context.scene.frame_set(f)
        frames += 1
        spine = mw @ rig.pose.bones["mixamorig:Spine2"].head
        rh = mw @ rig.pose.bones["mixamorig:RightHand"].head
        lh = mw @ rig.pose.bones["mixamorig:LeftHand"].head
        r_z_vals.append(float(rh.z))
        l_z_vals.append(float(lh.z))
        # Blender 世界座標：+X = 角色左側、-Y = 角色正前方、+Y = 背後
        # 右手跨到左半身（X > spine.x + 0.05）且位於軀幹後方（Y > spine.y + 0.04）即為反折背後異常
        if rh.x > spine.x + 0.05 and rh.y > spine.y + 0.04:
            r_cross_behind += 1
        if lh.x < spine.x - 0.05 and lh.y > spine.y + 0.04:
            l_cross_behind += 1
    return {
        "frames_checked": frames,
        "right_hand_behind_cross_frames": r_cross_behind,
        "left_hand_behind_cross_frames": l_cross_behind,
        "right_hand_z_range_m": [round(min(r_z_vals), 3), round(max(r_z_vals), 3)] if r_z_vals else None,
        "left_hand_z_range_m": [round(min(l_z_vals), 3), round(max(l_z_vals), 3)] if l_z_vals else None,
    }
