"""次級骨（裙片骨、選配左右側護骨與過肩長髮骨）建立、權重分配、逐格烘焙與穿模量測。"""

import math
import pathlib
import sys
from typing import Any

sys.dont_write_bytecode = True

import bpy  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Quaternion, Vector  # noqa: E402
from mathutils.bvhtree import BVHTree  # noqa: E402

BLENDER_DIR = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(BLENDER_DIR))

import pilot_skirt as ps  # noqa: E402

P = ps.P
DEFAULT_HAIR_BONES = ("HairBackUpper", "HairBackLower", "HairFrontL", "HairFrontR")
HAIR_IN_BODY_TOL_M = 0.003
HAIR_CAP_TOL_M = 0.003
HAIR_CHECK_STRIDE = 2


def _prefixed(name: str) -> str:
    return name if name.startswith(P) else P + name


def apply_skirt_overrides(skirt_cfg: dict[str, Any]) -> None:
    """套用配方中的裙片常數覆寫（far_cm、height_cm、smooth_iter、weight_smooth_iter、prune_min 等）。"""
    for key, value in skirt_cfg.items():
        if key in ("enabled", "front_segments", "back_segments", "side_guard"):
            continue
        attr = key.upper()
        if hasattr(ps, attr):
            setattr(ps, attr, tuple(value) if isinstance(value, list) else value)


def ensure_skirt_bones(rig: Any, skirt_cfg: dict[str, Any] | None = None) -> list[float]:
    if skirt_cfg:
        apply_skirt_overrides(skirt_cfg)
    side_guard = bool((skirt_cfg or {}).get("side_guard", False))
    need_side = side_guard and not ps._has_side_bones(rig)
    if ps.BONES["front"] in rig.data.bones and not need_side:
        return [0.0, 0.0, 0.0]
    return ps.add_bones(rig, side_guard=side_guard)


def weight_skirt(
    rig: Any,
    garment: Any,
    body: Any,
    apply: bool = True,
    skirt_cfg: dict[str, Any] | None = None,
):
    if skirt_cfg:
        apply_skirt_overrides(skirt_cfg)
    side_guard = skirt_cfg.get("side_guard") if isinstance(skirt_cfg, dict) and "side_guard" in skirt_cfg else None
    return ps.weight_skirt(rig, garment, body, apply=apply, side_guard=side_guard)


def bake_skirt(rig: Any, act: Any) -> dict[str, float]:
    return ps.bake(rig, act)


def measure_leg_poke(rig: Any, act: Any, body: Any, panels: list[Any]) -> dict[str, Any]:
    return ps.leg_poke(rig, act, body, panels)


def ensure_hair_bones(rig: Any, hair_cfg: dict[str, Any] | None = None) -> list[str]:
    """於共用骨架加入過肩長髮次級骨（背部兩段 + 選配胸前左右兩束，全掛於 Spine2）。"""
    cfg = hair_cfg or {}
    if not cfg.get("enabled", False):
        return []
    raw_names = cfg.get("bones", list(DEFAULT_HAIR_BONES))
    bone_names = [_prefixed(str(b)) for b in raw_names]
    if all(b in rig.data.bones for b in bone_names):
        return bone_names

    below_neck = float(cfg.get("below_neck_offset_cm", 2.0))
    bpy.ops.object.select_all(action="DESELECT")
    rig.select_set(True)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    eb = rig.data.edit_bones
    parent_bone = eb.get(P + "Spine2") or eb.get(P + "Neck")
    neck_h = eb[P + "Neck"].head.copy()
    spine1_h = eb[P + "Spine1"].head.copy()
    spine2_h = eb[P + "Spine2"].head.copy() if (P + "Spine2") in eb else spine1_h.copy()
    hips_h = eb[P + "Hips"].head.copy()

    # 骨架空間：X 左、Y 上、Z 前（背部在 -Z、胸前在 +Z）
    upper_head = Vector((0.0, neck_h.y - below_neck, neck_h.z - 8.5))
    mid_pt = Vector((0.0, 0.5 * (spine2_h.y + spine1_h.y), neck_h.z - 12.5))
    lower_tail = Vector((0.0, hips_h.y - 5.0, neck_h.z - 14.5))

    prev_back = parent_bone
    back_idx = 0
    for bname in bone_names:
        if bname in eb:
            if "Front" not in bname:
                prev_back = eb[bname]
                back_idx += 1
            continue
        b = eb.new(bname)
        short = bname.split(":")[-1]
        if short == "HairFrontL" or short == "HairFrontR":
            # 胸前左右長髮束骨：掛於 Spine2，樞軸設於耳後肩頂上方（-Z 偏後），繞 -X 前抬時可順鎖骨斜面自然托離肩領與上臂
            sign_x = 1.0 if short.endswith("L") else -1.0
            b.head = Vector((sign_x * 7.5, neck_h.y + 1.5, neck_h.z - 2.0))
            b.tail = Vector((sign_x * 10.5, spine1_h.y + 5.0, neck_h.z + 11.0))
            b.parent = parent_bone
        else:
            if back_idx == 0:
                b.head = upper_head
                b.tail = mid_pt
            elif back_idx == 1:
                b.head = mid_pt
                b.tail = lower_tail
            else:
                prev_dir = prev_back.tail - prev_back.head
                b.head = prev_back.tail.copy()
                b.tail = prev_back.tail + prev_dir * 0.7
            b.parent = prev_back
            prev_back = b
            back_idx += 1
        b.roll = 0.0
        b.use_deform = True

    bpy.ops.object.mode_set(mode="OBJECT")
    for bname in bone_names:
        if bname in rig.pose.bones:
            rig.pose.bones[bname].rotation_mode = "QUATERNION"
    return bone_names


def has_hair_bones(rig: Any, hair_cfg: dict[str, Any] | None = None) -> list[str]:
    raw_names = (hair_cfg or {}).get("bones", list(DEFAULT_HAIR_BONES))
    bone_names = [_prefixed(str(b)) for b in raw_names]
    return [b for b in bone_names if b in rig.data.bones]


def weight_long_hair(
    rig: Any,
    hair_obj: Any,
    skin_cfg: dict[str, Any],
    max_inf: int = 4,
) -> dict[str, Any]:
    """過肩長髮綁骨權重：頭冠剛體綁 Head；過肩背段動態分給 HairBackUpper/Lower；胸前過鎖骨雙束綁 HairFrontL/R（無前骨時退回 Spine2）。"""
    rigid_bone = _prefixed(str(skin_cfg.get("rigid_bone", "mixamorig:Head")))
    sec_raw = skin_cfg.get("secondary_bones", list(DEFAULT_HAIR_BONES))
    sec_bones = [_prefixed(str(b)) for b in sec_raw]
    back_bones = [b for b in sec_bones if "Front" not in b and b in rig.data.bones]
    front_l = next((b for b in sec_bones if b.endswith("HairFrontL") and b in rig.data.bones), None)
    front_r = next((b for b in sec_bones if b.endswith("HairFrontR") and b in rig.data.bones), None)
    if rigid_bone not in rig.data.bones or not back_bones:
        raise RuntimeError(f"骨架缺少長髮基礎骨骼：rigid={rigid_bone} back={back_bones}")

    below_neck_m = float(skin_cfg.get("long_start_below_neck_m", 0.02))
    mw_rig = rig.matrix_world
    neck_w = mw_rig @ rig.data.bones[P + "Neck"].head_local
    head_w = mw_rig @ rig.data.bones[rigid_bone].head_local
    upper_w = mw_rig @ rig.data.bones[back_bones[0]].tail_local

    me = hair_obj.data
    mw = hair_obj.matrix_world
    co = np.array([tuple(mw @ v.co) for v in me.vertices], dtype=np.float32)
    n = len(co)

    # 世界座標正面為 -Y，背部為 +Y；耳中以上保持 100% Head 剛體，耳下開始平滑交給肩／背次級骨避免轉頭把長髮硬拖進鎖骨
    start_z = float(neck_w.z) - below_neck_m
    t_long_back = ps.smoothstep(start_z + 0.045, start_z - 0.055, co[:, 2])
    t_back = ps.smoothstep(float(head_w.y) - 0.005, float(head_w.y) + 0.04, co[:, 1])
    w_back_total = t_long_back * t_back

    # 胸前過鎖骨雙束：自耳下（neck_z + 6.5 cm）過渡至肩頂（neck_z - 0.5 cm）全交給 HairFrontL/R，避免 Head 轉動將肩上髮段壓進衣領
    t_long_front = ps.smoothstep(float(neck_w.z) + 0.065, float(neck_w.z) - 0.005, co[:, 2])
    w_front_total = t_long_front * (1.0 - t_back)

    nbr = ps._neighbors(me)
    for _ in range(6):
        mb = np.array([w_back_total[nb].mean() if nb else w_back_total[i] for i, nb in enumerate(nbr)], dtype=np.float32)
        mf = np.array([w_front_total[nb].mean() if nb else w_front_total[i] for i, nb in enumerate(nbr)], dtype=np.float32)
        w_back_total = 0.5 * w_back_total + 0.5 * mb
        w_front_total = 0.5 * w_front_total + 0.5 * mf

    # 強制耳中／帽線以上完全為 Head 剛體，確保戴帽時帽內頭冠頂點零偏移
    above_crown = co[:, 2] > float(neck_w.z) + 0.085
    w_back_total = np.where(above_crown, 0.0, w_back_total)
    w_front_total = np.where(above_crown, 0.0, w_front_total)
    tot_sec = np.maximum(w_back_total + w_front_total, 1.0)
    w_back_total = w_back_total / tot_sec
    w_front_total = w_front_total / tot_sec
    w_head = np.maximum(0.0, 1.0 - w_back_total - w_front_total)

    # 動態決定背部上／下段分界（確保肩胛長髮與及腰長髮的下擺皆能吃到 HairBackLower 波浪）
    back_mask = w_back_total > 0.25
    back_z_min = float(co[back_mask, 2].min()) if back_mask.any() else float(upper_w.z)
    split_z = max(float(upper_w.z), 0.5 * (start_z + back_z_min))
    band_half = max(0.035, 0.28 * (start_z - back_z_min))

    bone_list: list[str] = [rigid_bone]
    cols: list[np.ndarray] = [w_head]

    if len(back_bones) >= 2:
        t_low = ps.smoothstep(split_z + band_half, split_z - band_half, co[:, 2])
        bone_list.extend([back_bones[0], back_bones[1]])
        cols.extend([w_back_total * (1.0 - t_low), w_back_total * t_low])
        lower_col_idx = 2
    else:
        bone_list.append(back_bones[0])
        cols.append(w_back_total)
        lower_col_idx = -1

    # 胸前束分配至左右前束骨（無前骨時自動退回 Spine2 維持防穿胸）
    front_l_bone = front_l or (P + "Spine2")
    front_r_bone = front_r or (P + "Spine2")
    t_left = ps.smoothstep(float(head_w.x) - 0.02, float(head_w.x) + 0.02, co[:, 0])
    if front_l_bone == front_r_bone:
        bone_list.append(front_l_bone)
        cols.append(w_front_total)
    else:
        bone_list.extend([front_l_bone, front_r_bone])
        cols.extend([w_front_total * t_left, w_front_total * (1.0 - t_left)])

    W = np.stack(cols, axis=1)
    W = np.where(W >= 0.01, W, 0.0)
    s = W.sum(axis=1, keepdims=True)
    W = np.where(s > 1e-8, W / np.maximum(s, 1e-8), np.eye(1, len(bone_list), 0))

    hair_obj.vertex_groups.clear()
    groups = [hair_obj.vertex_groups.new(name=b) for b in bone_list]
    top_idx = np.argsort(-W, axis=1)[:, :max_inf]
    for vi in range(n):
        for k in range(min(max_inf, len(bone_list))):
            j = int(top_idx[vi, k])
            val = float(W[vi, j])
            if val > 1e-4:
                groups[j].add([vi], val, "REPLACE")

    return {
        "verts": n,
        "unweighted": 0,
        "rigid_bone": rigid_bone,
        "secondary_bones": bone_list[1:],
        "secondary_verts": int((w_back_total > 0.1).sum()),
        "lower_verts": int((W[:, lower_col_idx] > 0.3).sum()) if lower_col_idx >= 0 else 0,
        "front_verts": int((w_front_total > 0.1).sum()),
        "split_z_m": round(split_z, 3),
    }


def _circular_smooth(arr: np.ndarray, passes: int = 3) -> np.ndarray:
    """首尾循環 3-tap 平滑，確保動作循環接縫零跳動。"""
    if len(arr) <= 2:
        return arr.copy()
    # 循環動作尾格與首格同姿，僅對前 N-1 格做循環濾波再回寫尾格
    core = arr[:-1].astype(np.float64, copy=True)
    for _ in range(passes):
        core = 0.25 * np.roll(core, 1) + 0.5 * core + 0.25 * np.roll(core, -1)
    out = np.empty_like(arr, dtype=np.float64)
    out[:-1] = core
    out[-1] = core[0]
    return out


def _collect_hair_declip_groups(
    rig: Any,
    hair_objs: list[Any],
    back_bones: list[str],
    front_l: str | None,
    front_r: str | None,
) -> list[tuple[Any, np.ndarray, np.ndarray, np.ndarray, np.ndarray]]:
    """整理各長髮物件過肩頂點清單及其對應的背／左前／右前束歸屬遮罩。"""
    mw_rig = rig.matrix_world
    neck_z = float((mw_rig @ rig.data.bones[P + "Neck"].head_local).z)
    out = []
    for h_obj in hair_objs:
        rest_co = np.array([tuple(h_obj.matrix_world @ v.co) for v in h_obj.data.vertices])
        long_ids = np.flatnonzero(rest_co[:, 2] < neck_z)
        if len(long_ids) == 0:
            continue
        vg_name = {g.index: g.name for g in h_obj.vertex_groups}
        back_set = set(back_bones)
        m_back = np.zeros(len(long_ids), dtype=bool)
        m_fl = np.zeros(len(long_ids), dtype=bool)
        m_fr = np.zeros(len(long_ids), dtype=bool)
        for idx, vi in enumerate(long_ids):
            wb = wfl = wfr = 0.0
            for ge in h_obj.data.vertices[int(vi)].groups:
                gn = vg_name.get(ge.group, "")
                if gn in back_set:
                    wb += ge.weight
                elif front_l and gn == front_l:
                    wfl += ge.weight
                elif front_r and gn == front_r:
                    wfr += ge.weight
            if wfl >= 0.25 and wfl >= wb and wfl >= wfr:
                m_fl[idx] = True
            elif wfr >= 0.25 and wfr >= wb and wfr >= wfl:
                m_fr[idx] = True
            elif wb >= 0.20:
                m_back[idx] = True
        out.append((h_obj, long_ids, m_back, m_fl, m_fr))
    return out


def bake_hair_bones(
    rig: Any,
    act: Any,
    hair_cfg: dict[str, Any] | None = None,
    hair_objs: list[Any] | None = None,
    body_obj: Any | None = None,
    garments: list[Any] | None = None,
) -> dict[str, float]:
    """依每格 Spine2 前傾、Head 俯仰／轉頭與跑步跨步幅度，逐格烘焙雙向過肩長髮骨（循環無縫＋跟隨波浪＋碰撞回饋避讓）。"""
    bone_names = has_hair_bones(rig, hair_cfg)
    if not bone_names:
        return {}
    x_axes = {
        bn: (rig.data.bones[bn].matrix_local.to_3x3().inverted() @ Vector((1.0, 0.0, 0.0))).normalized()
        for bn in bone_names
    }
    y_axes = {
        bn: (rig.data.bones[bn].matrix_local.to_3x3().inverted() @ Vector((0.0, 1.0, 0.0))).normalized()
        for bn in bone_names
    }
    z_axes = {
        bn: (rig.data.bones[bn].matrix_local.to_3x3().inverted() @ Vector((0.0, 0.0, 1.0))).normalized()
        for bn in bone_names
    }

    back_bones = [b for b in bone_names if "Front" not in b]
    front_l = next((b for b in bone_names if b.endswith("HairFrontL")), None)
    front_r = next((b for b in bone_names if b.endswith("HairFrontR")), None)

    spine2_rest_inv = rig.data.bones[P + "Spine2"].matrix_local.to_3x3().inverted()
    head_rest_inv = rig.data.bones[P + "Head"].matrix_local.to_3x3().inverted()
    f0, f1 = (int(x) for x in act.frame_range)
    frames = list(range(f0, f1 + 1))
    n_frames = len(frames)
    span = max(f1 - f0, 1)
    # 依動作總長決定微風循環整數週期（長待機多週期、短跑步 1 週期，首尾嚴格連續）
    cycles = max(1, int(round(span / 45.0))) if span > 40 else 1

    # 第一階段：計算全動作流暢循環微風＋跟隨波浪基礎曲線
    upper_back_arr = np.zeros(n_frames, dtype=np.float64)
    upper_yaw_arr = np.zeros(n_frames, dtype=np.float64)
    lower_back_arr = np.zeros(n_frames, dtype=np.float64)
    lower_yaw_arr = np.zeros(n_frames, dtype=np.float64)
    fl_lift_arr = np.zeros(n_frames, dtype=np.float64)
    fl_roll_arr = np.zeros(n_frames, dtype=np.float64)
    fr_lift_arr = np.zeros(n_frames, dtype=np.float64)
    fr_roll_arr = np.zeros(n_frames, dtype=np.float64)

    for fi, f in enumerate(frames):
        bpy.context.scene.frame_set(f)
        phase = 2.0 * math.pi * cycles * ((f - f0) / span)

        s2_rot = rig.pose.bones[P + "Spine2"].matrix.to_3x3() @ spine2_rest_inv
        s2_up = s2_rot @ Vector((0.0, 1.0, 0.0))
        spine_pitch = math.degrees(math.atan2(s2_up.z, max(s2_up.y, 1e-4)))

        h_rot = rig.pose.bones[P + "Head"].matrix.to_3x3() @ head_rest_inv
        rel_h = s2_rot.inverted() @ h_rot
        h_fwd = rel_h @ Vector((0.0, 0.0, 1.0))
        head_pitch = math.degrees(math.atan2(h_fwd.y, max(h_fwd.z, 1e-4)))
        head_yaw = math.degrees(math.atan2(h_fwd.x, max(h_fwd.z, 1e-4)))

        leg_angs = ps._leg_angles(rig)
        stride_amp = max(0.0, max(leg_angs) - min(leg_angs))
        is_fast = stride_amp > 20.0

        # 背部上段：待機保持自然垂落＋微風輕擺（不翹鴨尾），跑步時隨前傾與跨步向後波浪飄揚
        breeze_u = (3.0 if is_fast else 1.4) * math.sin(phase)
        breeze_yaw = (3.5 if is_fast else 1.8) * math.sin(phase + 0.6)
        base_lift = 2.5 if not is_fast else 8.5
        upper_back = max(
            1.0,
            min(
                32.0,
                0.60 * max(0.0, spine_pitch)
                + 0.20 * max(0.0, -head_pitch)
                + (0.16 if is_fast else 0.04) * stride_amp
                + base_lift
                + breeze_u,
            ),
        )
        upper_yaw = max(-14.0, min(14.0, head_yaw * 0.25 + breeze_yaw))
        upper_back_arr[fi] = upper_back
        upper_yaw_arr[fi] = upper_yaw

        if len(back_bones) >= 2:
            wave_l = (5.0 if is_fast else 2.2) * math.sin(phase - 0.9)
            wave_l_yaw = (4.0 if is_fast else 1.8) * math.cos(phase - 0.8)
            lower_back_arr[fi] = max(
                -6.0,
                min(26.0, (0.30 if is_fast else 0.14) * upper_back + (0.10 if is_fast else 0.0) * stride_amp - 1.5 + wave_l),
            )
            lower_yaw_arr[fi] = max(-12.0, min(12.0, head_yaw * 0.16 + wave_l_yaw))

        for side_bone, arm_name, sgn, ph_off, lift_arr, roll_arr in (
            (front_l, P + "LeftArm", 1.0, 0.0, fl_lift_arr, fl_roll_arr),
            (front_r, P + "RightArm", -1.0, 1.1, fr_lift_arr, fr_roll_arr),
        ):
            if side_bone is None:
                continue
            arm_fwd = 0.0
            if arm_name in rig.pose.bones:
                pb_arm = rig.pose.bones[arm_name]
                a_dir = (pb_arm.tail - pb_arm.head).normalized()
                a_local = s2_rot.inverted() @ a_dir
                arm_fwd = max(0.0, math.degrees(math.atan2(a_local.z, max(-a_local.y, 0.15))))
            # 負繞 X 使胸前垂束順鎖骨斜面往前上方托離衣領與胸衣
            lift_fwd = -(
                5.5
                + 0.42 * max(0.0, spine_pitch)
                + 0.16 * arm_fwd
                + 0.08 * stride_amp
                + (2.4 if is_fast else 1.3) * math.sin(phase - 0.5 + ph_off)
            )
            lift_arr[fi] = max(-24.0, min(-3.5, lift_fwd))
            roll_arr[fi] = max(-12.0, min(12.0, (2.0 if is_fast else 0.9) * math.cos(phase - 0.4 + ph_off)))

    def _apply_frame_pose(fi: int) -> None:
        if back_bones:
            b0 = back_bones[0]
            rig.pose.bones[b0].rotation_quaternion = Quaternion(y_axes[b0], math.radians(upper_yaw_arr[fi])) @ Quaternion(
                x_axes[b0], math.radians(upper_back_arr[fi])
            )
        if len(back_bones) >= 2:
            b1 = back_bones[1]
            rig.pose.bones[b1].rotation_quaternion = Quaternion(y_axes[b1], math.radians(lower_yaw_arr[fi])) @ Quaternion(
                x_axes[b1], math.radians(lower_back_arr[fi])
            )
        if front_l is not None:
            rig.pose.bones[front_l].rotation_quaternion = Quaternion(z_axes[front_l], math.radians(fl_roll_arr[fi])) @ Quaternion(
                x_axes[front_l], math.radians(fl_lift_arr[fi])
            )
        if front_r is not None:
            rig.pose.bones[front_r].rotation_quaternion = Quaternion(z_axes[front_r], math.radians(fr_roll_arr[fi])) @ Quaternion(
                x_axes[front_r], math.radians(fr_lift_arr[fi])
            )

    # 第二階段：若提供長髮與身體／服裝碰撞體，執行碰撞回饋避讓（採樣解算 → 內插 → 循環時間平滑，兼顧零穿模與絲滑飄逸）
    declip_max_deg = 0.0
    if hair_objs and body_obj is not None:
        h_groups = _collect_hair_declip_groups(rig, hair_objs, back_bones, front_l, front_r)
        if h_groups:
            colliders = [body_obj, *(garments or [])]
            # 依動作長度自動選取採樣步距（短動作每 2 格，長動作每 6 格），再線性內插至全格
            sample_step = 2 if n_frames <= 60 else max(4, n_frames // 45)
            sample_fis = sorted(set(list(range(0, n_frames, sample_step)) + [n_frames - 1]))
            d_ub = np.zeros(len(sample_fis), dtype=np.float64)
            d_fl_l = np.zeros(len(sample_fis), dtype=np.float64)
            d_fl_r = np.zeros(len(sample_fis), dtype=np.float64)
            d_fr_l = np.zeros(len(sample_fis), dtype=np.float64)
            d_fr_r = np.zeros(len(sample_fis), dtype=np.float64)

            # 留 1.5 mm 安全餘量，確保循環平滑後仍穩穩低於穿模門檻
            check_tol = HAIR_IN_BODY_TOL_M - 0.0015
            for si, fi in enumerate(sample_fis):
                bpy.context.scene.frame_set(frames[fi])
                dg = bpy.context.evaluated_depsgraph_get()
                trees = []
                for obj in colliders:
                    ev = obj.evaluated_get(dg)
                    mw = obj.matrix_world
                    trees.append(BVHTree.FromPolygons([mw @ v.co for v in ev.data.vertices], [p.vertices[:] for p in ev.data.polygons]))

                cur_ub = cur_fll = cur_flr = cur_frl = cur_frr = 0.0
                for _step in range(8):
                    # 暫時套用目前增量並評估長髮網格
                    upper_back_arr[fi] += cur_ub
                    fl_lift_arr[fi] += cur_fll
                    fl_roll_arr[fi] += cur_flr
                    fr_lift_arr[fi] += cur_frl
                    fr_roll_arr[fi] += cur_frr
                    _apply_frame_pose(fi)
                    # 還原基礎值，避免重複累加
                    upper_back_arr[fi] -= cur_ub
                    fl_lift_arr[fi] -= cur_fll
                    fl_roll_arr[fi] -= cur_flr
                    fr_lift_arr[fi] -= cur_frl
                    fr_roll_arr[fi] -= cur_frr
                    bpy.context.view_layer.update()
                    dg = bpy.context.evaluated_depsgraph_get()

                    hit_b = hit_fl = hit_fr = 0
                    fl_nx = fr_nx = 0.0
                    for h_obj, long_ids, m_back, m_fl, m_fr in h_groups:
                        ev_h = h_obj.evaluated_get(dg)
                        hmw = h_obj.matrix_world
                        for idx, vi in enumerate(long_ids):
                            p = hmw @ ev_h.data.vertices[int(vi)].co
                            for tr in trees:
                                loc, nrm, _, _ = tr.find_nearest(p, 0.04)
                                if loc is not None and (p - loc).dot(nrm) < -check_tol:
                                    if m_fl[idx]:
                                        hit_fl += 1
                                        fl_nx += float(nrm.x)
                                    elif m_fr[idx]:
                                        hit_fr += 1
                                        fr_nx += float(nrm.x)
                                    elif m_back[idx]:
                                        hit_b += 1
                                    break
                    changed = False
                    if hit_b > 1 and cur_ub < 20.0:
                        cur_ub = min(20.0, cur_ub + 3.0)
                        changed = True
                    if hit_fl > 1 and front_l is not None and (cur_fll > -26.0 or abs(cur_flr) < 16.0):
                        cur_fll = max(-26.0, cur_fll - 3.0)
                        if abs(fl_nx) > 0.15 * hit_fl:
                            # 順著碰撞面外法線 X 分量微調側擺（nrm.x > 0 往左外擺 +Z；nrm.x < 0 往胸內 -Z）
                            cur_flr = max(-16.0, min(16.0, cur_flr + (2.0 if fl_nx > 0.0 else -2.0)))
                        changed = True
                    if hit_fr > 1 and front_r is not None and (cur_frl > -26.0 or abs(cur_frr) < 16.0):
                        cur_frl = max(-26.0, cur_frl - 3.0)
                        if abs(fr_nx) > 0.15 * hit_fr:
                            cur_frr = max(-16.0, min(16.0, cur_frr + (2.0 if fr_nx > 0.0 else -2.0)))
                        changed = True
                    if not changed:
                        break
                d_ub[si] = cur_ub
                d_fl_l[si] = cur_fll
                d_fl_r[si] = cur_flr
                d_fr_l[si] = cur_frl
                d_fr_r[si] = cur_frr

            xs = np.arange(n_frames, dtype=np.float64)
            sx = np.array(sample_fis, dtype=np.float64)
            smooth_passes = 4 if n_frames > 40 else 2
            du_full = _circular_smooth(np.interp(xs, sx, d_ub), passes=smooth_passes)
            dfll_full = _circular_smooth(np.interp(xs, sx, d_fl_l), passes=smooth_passes)
            dflr_full = _circular_smooth(np.interp(xs, sx, d_fl_r), passes=smooth_passes)
            dfrl_full = _circular_smooth(np.interp(xs, sx, d_fr_l), passes=smooth_passes)
            dfrr_full = _circular_smooth(np.interp(xs, sx, d_fr_r), passes=smooth_passes)

            # 取平滑值與原採樣插值較安全的一側（避免平滑過度把高峰削回穿模），再輕微平滑一次
            upper_back_arr = np.clip(upper_back_arr + np.maximum(du_full, np.interp(xs, sx, d_ub) * 0.85), 1.0, 42.0)
            fl_lift_arr = np.clip(fl_lift_arr + np.minimum(dfll_full, np.interp(xs, sx, d_fl_l) * 0.85), -42.0, -3.5)
            fl_roll_arr = np.clip(fl_roll_arr + dflr_full, -20.0, 20.0)
            fr_lift_arr = np.clip(fr_lift_arr + np.minimum(dfrl_full, np.interp(xs, sx, d_fr_l) * 0.85), -42.0, -3.5)
            fr_roll_arr = np.clip(fr_roll_arr + dfrr_full, -20.0, 20.0)
            declip_max_deg = float(max(np.abs(du_full).max(), np.abs(dfll_full).max(), np.abs(dfrl_full).max()))

    # 第三階段：逐格寫入關鍵影格
    peak_upper = 0.0
    peak_lower = 0.0
    peak_front = 0.0
    for fi, f in enumerate(frames):
        _apply_frame_pose(fi)
        if back_bones:
            b0 = back_bones[0]
            rig.pose.bones[b0].keyframe_insert("rotation_quaternion", frame=f, group=b0)
            peak_upper = max(peak_upper, abs(float(upper_back_arr[fi])))
        if len(back_bones) >= 2:
            b1 = back_bones[1]
            rig.pose.bones[b1].keyframe_insert("rotation_quaternion", frame=f, group=b1)
            peak_lower = max(peak_lower, abs(float(lower_back_arr[fi])))
        if front_l is not None:
            rig.pose.bones[front_l].keyframe_insert("rotation_quaternion", frame=f, group=front_l)
            peak_front = max(peak_front, abs(float(fl_lift_arr[fi])), abs(float(fl_roll_arr[fi])))
        if front_r is not None:
            rig.pose.bones[front_r].keyframe_insert("rotation_quaternion", frame=f, group=front_r)
            peak_front = max(peak_front, abs(float(fr_lift_arr[fi])), abs(float(fr_roll_arr[fi])))

    out = {
        "upper_peak_deg": round(peak_upper, 1),
        "lower_peak_deg": round(peak_lower, 1),
        "front_peak_deg": round(peak_front, 1),
    }
    if declip_max_deg > 0.0:
        out["declip_peak_deg"] = round(declip_max_deg, 1)
    return out


def _load_cap_hidden_verts(hair_obj: Any, cap_mask_path: pathlib.Path | None) -> np.ndarray:
    """依帽線遮罩 PNG 找出戴帽時已被 shader 隱藏的髮型頂點（cap_mask > 0.5）。"""
    n = len(hair_obj.data.vertices)
    hidden = np.zeros(n, dtype=bool)
    if cap_mask_path is None or not cap_mask_path.is_file():
        return hidden
    img = bpy.data.images.load(str(cap_mask_path.resolve()), check_existing=False)
    w, h = img.size
    buf = np.empty(w * h * 4, dtype=np.float32)
    img.pixels.foreach_get(buf)
    bpy.data.images.remove(img, do_unlink=True)
    grid = buf.reshape(h, w, 4)[:, :, 0]
    uv = hair_obj.data.uv_layers.active.data
    votes = np.zeros(n, dtype=np.float32)
    counts = np.zeros(n, dtype=np.float32)
    for poly in hair_obj.data.polygons:
        for vi, li in zip(poly.vertices, poly.loop_indices):
            u, v = uv[li].uv
            col = int(np.clip(u * w, 0, w - 1))
            row = int(np.clip(v * h, 0, h - 1))
            votes[vi] += float(grid[row, col])
            counts[vi] += 1.0
    avg = votes / np.maximum(counts, 1.0)
    return avg > 0.5


def measure_hair_poke(
    rig: Any,
    act: Any,
    hair_obj: Any,
    body_obj: Any,
    garments: list[Any],
    headgear_obj: Any | None = None,
    cap_mask_path: pathlib.Path | None = None,
) -> dict[str, float]:
    """量測過肩長髮穿進上衣／身體背部的最大格比例（hair_in_body_pct）與戴帽穿頂比例（hair_cap_poke_pct）。"""
    mw_rig = rig.matrix_world
    neck_z = float((mw_rig @ rig.data.bones[P + "Neck"].head_local).z)
    rest_co = np.array([tuple(hair_obj.matrix_world @ v.co) for v in hair_obj.data.vertices])
    long_ids = np.flatnonzero(rest_co[:, 2] < neck_z)
    cap_hidden = _load_cap_hidden_verts(hair_obj, cap_mask_path)

    dg = bpy.context.evaluated_depsgraph_get()
    f0, f1 = (int(x) for x in act.frame_range)
    max_body_pct = 0.0
    max_cap_pct = 0.0

    # 先找出靜止姿勢就在外圍的遮罩過濾，只檢驗實際動作中的穿入
    colliders = [body_obj, *garments]
    for f in range(f0, f1 + 1, HAIR_CHECK_STRIDE):
        bpy.context.scene.frame_set(f)
        ev_hair = hair_obj.evaluated_get(dg)
        h_mw = hair_obj.matrix_world
        h_pts = [h_mw @ v.co for v in ev_hair.data.vertices]

        if len(long_ids) > 0:
            trees = []
            for obj in colliders:
                ev = obj.evaluated_get(dg)
                mw = obj.matrix_world
                vs = [mw @ v.co for v in ev.data.vertices]
                ps_ = [p.vertices[:] for p in ev.data.polygons]
                trees.append(BVHTree.FromPolygons(vs, ps_))
            inside_cnt = 0
            for vi in long_ids:
                p = h_pts[int(vi)]
                for tr in trees:
                    loc, nrm, _, dist = tr.find_nearest(p, 0.04)
                    if loc is not None and (p - loc).dot(nrm) < -HAIR_IN_BODY_TOL_M:
                        inside_cnt += 1
                        break
            max_body_pct = max(max_body_pct, 100.0 * inside_cnt / max(len(long_ids), 1))

        if headgear_obj is not None:
            ev_hat = headgear_obj.evaluated_get(dg)
            hmw = headgear_obj.matrix_world
            hat_vs = [hmw @ v.co for v in ev_hat.data.vertices]
            hat_ps = [p.vertices[:] for p in ev_hat.data.polygons]
            hat_tree = BVHTree.FromPolygons(hat_vs, hat_ps)
            # 由當格 Head 骨推算顱骨中心與上軸，用射線判定未隱藏髮點是否穿出帽冠外殼
            pb_head = rig.pose.bones[P + "Head"]
            head_base = mw_rig @ pb_head.head
            head_up = ((mw_rig @ pb_head.tail) - head_base).normalized()
            head_center = head_base + head_up * 0.085

            visible_crown = 0
            poke_cnt = 0
            for vi, p in enumerate(h_pts):
                if cap_hidden[vi]:
                    continue
                delta = p - head_center
                dist_p = delta.length
                if dist_p < 1e-4:
                    continue
                # 只檢驗顱骨中心附近至上方（排除垂在頸背與帽簷下方的長髮）
                rel_up = delta.dot(head_up)
                if rel_up < -0.02:
                    continue
                visible_crown += 1
                direction = delta / dist_p
                # 跳過實心帽封底隔板（法線朝下且背對射線），只計算真正穿出帽冠外殼的點
                cur_o = head_center
                rem = dist_p
                hit_outer = None
                for _ in range(4):
                    h_loc, h_nrm, _, h_dist = hat_tree.ray_cast(cur_o, direction, rem)
                    if h_loc is None:
                        break
                    if h_nrm.dot(head_up) < -0.45 and h_nrm.dot(direction) < -0.1:
                        step_d = h_dist + 0.002
                        if step_d >= rem:
                            break
                        cur_o = h_loc + direction * 0.002
                        rem -= step_d
                        continue
                    if h_dist < rem - HAIR_CAP_TOL_M:
                        hit_outer = h_loc
                    break
                if hit_outer is not None:
                    # 排除寬帽簷外緣（距頭心水平距離 > 14.5 cm 的帽簷不視為穿帽冠）
                    hit_radial = (hit_outer - head_center) - head_up * (hit_outer - head_center).dot(head_up)
                    if hit_radial.length <= 0.145:
                        poke_cnt += 1
            if visible_crown > 0:
                max_cap_pct = max(max_cap_pct, 100.0 * poke_cnt / visible_crown)

    out = {"hair_in_body_pct": round(max_body_pct, 2)}
    if headgear_obj is not None:
        out["hair_cap_poke_pct"] = round(max_cap_pct, 2)
    return out
