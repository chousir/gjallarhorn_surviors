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
FORBIDDEN_HAIR_BONE_KEYS = ("Shoulder", "Clavicle", "Arm", "ForeArm", "Hand")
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
    head_top_bone = rig.data.bones.get(P + "HeadTop_End")
    head_top_z = (
        float((mw_rig @ head_top_bone.head_local).z)
        if head_top_bone is not None
        else float((mw_rig @ rig.data.bones[rigid_bone].tail_local).z)
    )
    # 以頭頂至頸根的實際解剖高度（基準約 0.277 m）計算比例尺，避免任何固定身高常數
    s_head = max(0.45, (head_top_z - float(neck_w.z)) / 0.277)

    me = hair_obj.data
    mw = hair_obj.matrix_world
    co = np.array([tuple(mw @ v.co) for v in me.vertices], dtype=np.float32)
    n = len(co)

    # 世界座標正面為 -Y，背部為 +Y；耳中以上保持 100% Head 剛體，耳下開始平滑交給肩／背次級骨避免轉頭把長髮硬拖進鎖骨
    start_z = float(neck_w.z) - below_neck_m * s_head
    t_long_back = ps.smoothstep(start_z + 0.045 * s_head, start_z - 0.055 * s_head, co[:, 2])
    t_back = ps.smoothstep(float(head_w.y) - 0.005 * s_head, float(head_w.y) + 0.040 * s_head, co[:, 1])
    w_back_total = t_long_back * t_back

    # 胸前過鎖骨雙束：自鎖骨上方至胸前採相對頭高平滑漸層過渡給 HairFrontL/R，
    # 並做 12 輪拓撲平滑（Limit Total 4、Clean、Normalize All），徹底消除鎖骨折角與波浪鋸齒扭曲
    t_long_front = ps.smoothstep(float(neck_w.z) + 0.065 * s_head, float(neck_w.z) - 0.045 * s_head, co[:, 2])
    w_front_total = t_long_front * (1.0 - t_back)

    nbr = ps._neighbors(me)
    for _ in range(12):
        mb = np.array([w_back_total[nb].mean() if nb else w_back_total[i] for i, nb in enumerate(nbr)], dtype=np.float32)
        mf = np.array([w_front_total[nb].mean() if nb else w_front_total[i] for i, nb in enumerate(nbr)], dtype=np.float32)
        w_back_total = 0.5 * w_back_total + 0.5 * mb
        w_front_total = 0.5 * w_front_total + 0.5 * mf

    # 強制耳中／耳周與頭頂髮際線（z >= neck_z + 0.289 * head_span）100% 鎖死給 Head 剛體，零次級骨滲漏
    above_crown = co[:, 2] >= float(neck_w.z) + 0.080 * s_head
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

    # 胸前束分配至左右前束骨（無前骨時自動退回 Spine2），嚴禁任何手臂／肩膀骨骼介入
    front_l_bone = front_l or (P + "Spine2")
    front_r_bone = front_r or (P + "Spine2")
    t_left = ps.smoothstep(float(head_w.x) - 0.02, float(head_w.x) + 0.02, co[:, 0])
    if front_l_bone == front_r_bone:
        bone_list.append(front_l_bone)
        cols.append(w_front_total)
    else:
        bone_list.extend([front_l_bone, front_r_bone])
        cols.extend([w_front_total * t_left, w_front_total * (1.0 - t_left)])

    # 強制濾除任何肩膀／鎖骨／上臂／前臂／手掌骨骼（權重完全歸零），僅保留 Head／Spine2／專屬 Hair 骨
    keep_cols = [
        (b, c)
        for b, c in zip(bone_list, cols)
        if not any(kw in b for kw in FORBIDDEN_HAIR_BONE_KEYS)
    ]
    bone_list = [b for b, _ in keep_cols]
    W = np.stack([c for _, c in keep_cols], axis=1)
    # 嚴格執行 Limit Total (<= max_inf=4) → Clean (< 0.01) → Normalize All (sum == 1.0)
    k_lim = min(max_inf, len(bone_list))
    top_idx = np.argsort(-W, axis=1)[:, :k_lim]
    W_lim = np.zeros_like(W)
    np.put_along_axis(W_lim, top_idx, np.take_along_axis(W, top_idx, axis=1), axis=1)
    W_lim = np.where(W_lim >= 0.01, W_lim, 0.0)
    s = W_lim.sum(axis=1, keepdims=True)
    W = np.where(s > 1e-8, W_lim / np.maximum(s, 1e-8), np.eye(1, len(bone_list), 0))

    hair_obj.vertex_groups.clear()
    groups = [hair_obj.vertex_groups.new(name=b) for b in bone_list]
    for vi in range(n):
        for j in range(len(bone_list)):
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


def _smooth_declip_envelope(raw: np.ndarray, positive: bool, passes: int = 4, pad_deg: float = 2.0) -> np.ndarray:
    """建立防回穿且無尖銳跳變的循環平滑包絡：先於觸碰區預留安全餘量，再做寬平滑避免二次削峰。"""
    if len(raw) <= 2 or float(np.abs(raw).max()) < 1e-6:
        return raw.copy()
    work = raw.astype(np.float64, copy=True)
    # 僅在需要避讓的影格加上安全餘量，抵銷最終 2 輪柔化對峰值的微幅拉低
    active = work > 0.5 if positive else work < -0.5
    work = np.where(active, work + (pad_deg if positive else -pad_deg), work)
    for _ in range(4):
        sm = _circular_smooth(work, passes=passes)
        work = np.maximum(work, sm) if positive else np.minimum(work, sm)
    return _circular_smooth(work, passes=2)


def _smooth_signed_envelope(raw: np.ndarray, passes: int = 5) -> np.ndarray:
    """對正負雙向側擺避讓曲線各自做保底包絡平滑，避免平滑削峰導致前辮回穿擺臂。"""
    pos = _smooth_declip_envelope(np.maximum(raw, 0.0), positive=True, passes=passes, pad_deg=1.0)
    neg = _smooth_declip_envelope(np.minimum(raw, 0.0), positive=False, passes=passes, pad_deg=1.0)
    return pos + neg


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
            if wfl >= 0.35 and wfl >= wb and wfl >= wfr:
                m_fl[idx] = True
            elif wfr >= 0.35 and wfr >= wb and wfr >= wfl:
                m_fr[idx] = True
            elif wb >= 0.45:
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

    # 第一階段：先收集全片段姿勢訊號並做時間阻尼濾波，避免逐格門檻切換造成單格暴跳與果凍波浪
    spine_p_raw = np.zeros(n_frames, dtype=np.float64)
    head_p_raw = np.zeros(n_frames, dtype=np.float64)
    head_y_raw = np.zeros(n_frames, dtype=np.float64)
    stride_raw = np.zeros(n_frames, dtype=np.float64)
    arm_l_raw = np.zeros(n_frames, dtype=np.float64)
    arm_r_raw = np.zeros(n_frames, dtype=np.float64)

    for fi, f in enumerate(frames):
        bpy.context.scene.frame_set(f)
        s2_rot = rig.pose.bones[P + "Spine2"].matrix.to_3x3() @ spine2_rest_inv
        s2_up = s2_rot @ Vector((0.0, 1.0, 0.0))
        spine_p_raw[fi] = math.degrees(math.atan2(s2_up.z, max(s2_up.y, 1e-4)))

        h_rot = rig.pose.bones[P + "Head"].matrix.to_3x3() @ head_rest_inv
        rel_h = s2_rot.inverted() @ h_rot
        h_fwd = rel_h @ Vector((0.0, 0.0, 1.0))
        head_p_raw[fi] = math.degrees(math.atan2(h_fwd.y, max(h_fwd.z, 1e-4)))
        head_y_raw[fi] = math.degrees(math.atan2(h_fwd.x, max(h_fwd.z, 1e-4)))

        leg_angs = ps._leg_angles(rig)
        stride_raw[fi] = max(0.0, max(leg_angs) - min(leg_angs))

        for arm_name, target_arr in ((P + "LeftArm", arm_l_raw), (P + "RightArm", arm_r_raw)):
            if arm_name in rig.pose.bones:
                pb_arm = rig.pose.bones[arm_name]
                a_dir = (pb_arm.tail - pb_arm.head).normalized()
                a_local = s2_rot.inverted() @ a_dir
                target_arr[fi] = max(0.0, math.degrees(math.atan2(a_local.z, max(-a_local.y, 0.15))))

    # 以整段動作的跨步 90 百分位決定連續奔跑係數（待機／施法=0.0、跑步=1.0），徹底消除 20° 硬門檻反覆切換
    clip_stride_p90 = float(np.percentile(stride_raw, 90))
    run_factor = max(0.0, min(1.0, (clip_stride_p90 - 30.0) / 40.0))
    drv_passes = 4 if n_frames <= 60 else 8
    spine_p_s = _circular_smooth(spine_p_raw, passes=drv_passes)
    head_p_s = _circular_smooth(head_p_raw, passes=drv_passes)
    head_y_s = _circular_smooth(head_y_raw, passes=drv_passes)
    stride_s = _circular_smooth(stride_raw, passes=drv_passes)
    stride_mean = float(stride_s.mean())
    arm_l_s = _circular_smooth(arm_l_raw, passes=drv_passes)
    arm_r_s = _circular_smooth(arm_r_raw, passes=drv_passes)

    upper_back_arr = np.zeros(n_frames, dtype=np.float64)
    upper_yaw_arr = np.zeros(n_frames, dtype=np.float64)
    lower_back_arr = np.zeros(n_frames, dtype=np.float64)
    lower_yaw_arr = np.zeros(n_frames, dtype=np.float64)
    # 胸前左右辮改用 (rx>=0 向後／自然下垂, ry 繞肩側向後收, rz 順胸廓外貼)，嚴禁負 X 水平前翹
    fl_pitch_arr = np.zeros(n_frames, dtype=np.float64)
    fl_yaw_arr = np.zeros(n_frames, dtype=np.float64)
    fl_roll_arr = np.zeros(n_frames, dtype=np.float64)
    fr_pitch_arr = np.zeros(n_frames, dtype=np.float64)
    fr_yaw_arr = np.zeros(n_frames, dtype=np.float64)
    fr_roll_arr = np.zeros(n_frames, dtype=np.float64)

    for fi, f in enumerate(frames):
        phase = 2.0 * math.pi * cycles * ((f - f0) / span)
        sp = float(spine_p_s[fi])
        hp = float(head_p_s[fi])
        hy = float(head_y_s[fi])
        st_dev = float(stride_s[fi]) - stride_mean

        # 高剛性＋高阻尼後段長髮：跑步維持穩定後掠角＋極微幅跟隨起伏，徹底去除整陀波浪感
        breeze_u = (0.45 + 0.55 * run_factor) * math.sin(phase)
        breeze_yaw = (0.60 + 0.65 * run_factor) * math.sin(phase + 0.6)
        base_lift = 1.5 + 11.0 * run_factor
        stride_drag = run_factor * (0.055 * stride_mean + 0.012 * st_dev)
        upper_back = max(
            1.0,
            min(
                24.0,
                0.35 * max(0.0, sp)
                + 0.12 * max(0.0, -hp)
                + stride_drag
                + base_lift
                + breeze_u,
            ),
        )
        upper_yaw = max(-6.0, min(6.0, hy * 0.16 + breeze_yaw))
        upper_back_arr[fi] = upper_back
        upper_yaw_arr[fi] = upper_yaw

        if len(back_bones) >= 2:
            # 髮尾僅做克制的延遲微飄（擺幅 <= ±2°），保留層次感但不再像果凍波浪甩動
            wave_l = (0.65 + 1.10 * run_factor) * math.sin(phase - 0.85)
            wave_l_yaw = (0.55 + 0.85 * run_factor) * math.cos(phase - 0.75)
            lower_back_arr[fi] = max(
                -2.5,
                min(10.0, (0.08 + 0.12 * run_factor) * upper_back + wave_l),
            )
            lower_yaw_arr[fi] = max(-5.0, min(5.0, hy * 0.10 + wave_l_yaw))

        for side_bone, sgn, ph_off, pitch_arr, yaw_arr, roll_arr in (
            (front_l, 1.0, 0.0, fl_pitch_arr, fl_yaw_arr, fl_roll_arr),
            (front_r, -1.0, 1.1, fr_pitch_arr, fr_yaw_arr, fr_roll_arr),
        ):
            if side_bone is None:
                continue
            # 跑步風阻應將前辮自然下垂並微向後飄（+rx >= 1.0°、-sgn*ry 順鎖骨收貼、+sgn*rz 外貼胸廓避讓），嚴禁負 X 前翹
            pitch_arr[fi] = max(
                1.0,
                min(
                    8.0,
                    1.5 + 1.5 * run_factor + (0.25 + 0.40 * run_factor) * math.sin(phase - 0.5 + ph_off),
                ),
            )
            # 當該側胸廓前扭（sgn * hy > 0）時微調偏航貼合鎖骨弧面，避免過度內轉造成下擺前翹
            chest_twist_fwd = max(0.0, sgn * hy)
            yaw_mag = 1.5 + 5.5 * run_factor + 0.20 * chest_twist_fwd * run_factor + (0.30 + 0.45 * run_factor) * math.cos(phase - 0.4 + ph_off)
            yaw_arr[fi] = -sgn * max(0.0, min(12.5, yaw_mag))
            roll_mag = 1.5 + 4.0 * run_factor + (0.25 + 0.35 * run_factor) * math.sin(phase - 0.3 + ph_off)
            roll_arr[fi] = sgn * max(0.0, min(8.5, roll_mag))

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
            rig.pose.bones[front_l].rotation_quaternion = (
                Quaternion(y_axes[front_l], math.radians(fl_yaw_arr[fi]))
                @ Quaternion(z_axes[front_l], math.radians(fl_roll_arr[fi]))
                @ Quaternion(x_axes[front_l], math.radians(fl_pitch_arr[fi]))
            )
        if front_r is not None:
            rig.pose.bones[front_r].rotation_quaternion = (
                Quaternion(y_axes[front_r], math.radians(fr_yaw_arr[fi]))
                @ Quaternion(z_axes[front_r], math.radians(fr_roll_arr[fi]))
                @ Quaternion(x_axes[front_r], math.radians(fr_pitch_arr[fi]))
            )

    # 第二階段：精細逐格碰撞回饋避讓（前辮僅以「繞肩向後偏航 ry + 順胸外貼 rz」避讓，嚴禁負 X 往前拉翹）
    declip_max_deg = 0.0
    if hair_objs and body_obj is not None:
        h_groups = _collect_hair_declip_groups(rig, hair_objs, back_bones, front_l, front_r)
        if h_groups:
            colliders = [body_obj, *(garments or [])]
            sample_step = 1 if n_frames <= 35 else max(4, n_frames // 55)
            sample_fis = sorted(set(list(range(0, n_frames, sample_step)) + [n_frames - 1]))
            d_ub = np.zeros(len(sample_fis), dtype=np.float64)
            d_fl_y = np.zeros(len(sample_fis), dtype=np.float64)
            d_fl_r = np.zeros(len(sample_fis), dtype=np.float64)
            d_fr_y = np.zeros(len(sample_fis), dtype=np.float64)
            d_fr_r = np.zeros(len(sample_fis), dtype=np.float64)

            check_tol = HAIR_IN_BODY_TOL_M - 0.0018
            for si, fi in enumerate(sample_fis):
                bpy.context.scene.frame_set(frames[fi])
                dg = bpy.context.evaluated_depsgraph_get()
                trees = []
                for obj in colliders:
                    ev = obj.evaluated_get(dg)
                    mw = obj.matrix_world
                    trees.append(BVHTree.FromPolygons([mw @ v.co for v in ev.data.vertices], [p.vertices[:] for p in ev.data.polygons]))

                cur_ub = cur_fly = cur_flr = cur_fry = cur_frr = 0.0
                for _step in range(14):
                    upper_back_arr[fi] += cur_ub
                    fl_yaw_arr[fi] += cur_fly
                    fl_roll_arr[fi] += cur_flr
                    fr_yaw_arr[fi] += cur_fry
                    fr_roll_arr[fi] += cur_frr
                    _apply_frame_pose(fi)
                    upper_back_arr[fi] -= cur_ub
                    fl_yaw_arr[fi] -= cur_fly
                    fl_roll_arr[fi] -= cur_flr
                    fr_yaw_arr[fi] -= cur_fry
                    fr_roll_arr[fi] -= cur_frr
                    bpy.context.view_layer.update()
                    dg = bpy.context.evaluated_depsgraph_get()

                    hit_b = hit_fl = hit_fr = 0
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
                                    elif m_fr[idx]:
                                        hit_fr += 1
                                    elif m_back[idx]:
                                        hit_b += 1
                                    break
                    changed = False
                    if hit_b > 2 and cur_ub < 12.0:
                        cur_ub = min(12.0, cur_ub + 1.5)
                        changed = True
                    # 左前辮：僅以鎖骨弧面收貼（cur_fly < 0）與外貼胸廓（cur_flr > 0）微幅避讓，絕不負 X 向前拉起
                    if hit_fl > 4 and front_l is not None and (cur_fly > -6.0 or cur_flr < 3.5):
                        cur_fly = max(-6.0, cur_fly - 1.5)
                        cur_flr = min(3.5, cur_flr + 1.0)
                        changed = True
                    # 右前辮：對稱收貼（cur_fry > 0）與外貼胸廓（cur_frr < 0），絕不負 X 向前拉起
                    if hit_fr > 4 and front_r is not None and (cur_fry < 6.0 or cur_frr > -3.5):
                        cur_fry = min(6.0, cur_fry + 1.5)
                        cur_frr = max(-3.5, cur_frr - 1.0)
                        changed = True
                    if not changed:
                        break
                d_ub[si] = cur_ub
                d_fl_y[si] = cur_fly
                d_fl_r[si] = cur_flr
                d_fr_y[si] = cur_fry
                d_fr_r[si] = cur_frr

            xs = np.arange(n_frames, dtype=np.float64)
            sx = np.array(sample_fis, dtype=np.float64)
            env_passes = 8
            du_full = _smooth_declip_envelope(np.interp(xs, sx, d_ub), positive=True, passes=env_passes)
            dfly_full = _smooth_declip_envelope(np.interp(xs, sx, d_fl_y), positive=False, passes=env_passes, pad_deg=0.8)
            dflr_full = _smooth_declip_envelope(np.interp(xs, sx, d_fl_r), positive=True, passes=env_passes, pad_deg=0.6)
            dfry_full = _smooth_declip_envelope(np.interp(xs, sx, d_fr_y), positive=True, passes=env_passes, pad_deg=0.8)
            dfrr_full = _smooth_declip_envelope(np.interp(xs, sx, d_fr_r), positive=False, passes=env_passes, pad_deg=0.6)

            upper_back_arr = np.clip(upper_back_arr + du_full, 1.0, 30.0)
            fl_yaw_arr = np.clip(fl_yaw_arr + dfly_full, -14.0, 0.0)
            fl_roll_arr = np.clip(fl_roll_arr + dflr_full, 0.0, 9.5)
            fr_yaw_arr = np.clip(fr_yaw_arr + dfry_full, 0.0, 14.0)
            fr_roll_arr = np.clip(fr_roll_arr + dfrr_full, -9.5, 0.0)
            declip_max_deg = float(max(np.abs(du_full).max(), np.abs(dfly_full).max(), np.abs(dfry_full).max()))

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
            peak_front = max(peak_front, abs(float(fl_pitch_arr[fi])), abs(float(fl_yaw_arr[fi])), abs(float(fl_roll_arr[fi])))
        if front_r is not None:
            rig.pose.bones[front_r].keyframe_insert("rotation_quaternion", frame=f, group=front_r)
            peak_front = max(peak_front, abs(float(fr_pitch_arr[fi])), abs(float(fr_yaw_arr[fi])), abs(float(fr_roll_arr[fi])))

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


def recess_scalp_under_hairline(
    body_obj: Any,
    depth_m: float = 0.0040,
    smooth_rings: int = 4,
) -> dict[str, Any]:
    """將髮際線以內頭皮頂點沿法線反方向內縮 2～4 mm，邊界採多環平滑衰減避免斷層（不動額頭、臉部與雙耳）。"""
    me = body_obj.data
    co = np.array([tuple(v.co) for v in me.vertices], dtype=np.float32)
    nrm = np.array([tuple(v.normal) for v in me.vertices], dtype=np.float32)
    top_z = float(co[:, 2].max())
    body_h = float(top_z - co[:, 2].min())
    # 以角色實際身高相對 1.70 m 比例縮放頭顱解剖界線，避免寫死單一身高常數
    s = max(0.45, body_h / 1.70)
    y = co[:, 1]
    z = co[:, 2]

    t_front = np.clip((y - (-0.050 * s)) / (0.050 * s), 0.0, 1.0)
    t_back = np.clip((y - 0.0) / (0.045 * s), 0.0, 1.0)
    z_floor_front = (top_z - 0.068 * s) * (1.0 - t_front) + (top_z - 0.088 * s) * t_front
    z_floor = np.where(y <= 0.0, z_floor_front, (top_z - 0.088 * s) * (1.0 - t_back) + (top_z - 0.172 * s) * t_back)
    ear_excl = (np.abs(co[:, 0]) > 0.068 * s) & (z < top_z - 0.072 * s)
    face_lock = ((y < -0.055 * s) & (z < top_z - 0.076 * s)) | ear_excl | (z < top_z - 0.190 * s)
    core = (z >= z_floor) & (~face_lock)

    w = core.astype(np.float32)
    nbr = ps._neighbors(me)
    for _ in range(max(1, int(smooth_rings))):
        avg = np.array([w[nb].mean() if nb else w[i] for i, nb in enumerate(nbr)], dtype=np.float32)
        w = 0.5 * w + 0.5 * avg
        w = np.where(face_lock, 0.0, w)
    # 髮際線內核心保持滿額內縮，邊界平順衰減至 0
    inner_core = (z >= z_floor + 0.015 * s) & (~face_lock)
    w = np.where(inner_core, np.maximum(w, 1.0), w)
    for _ in range(2):
        avg = np.array([w[nb].mean() if nb else w[i] for i, nb in enumerate(nbr)], dtype=np.float32)
        w = np.where(face_lock, 0.0, 0.5 * w + 0.5 * avg)

    # 正規化頂點法線並沿反法線方向內縮
    n_len = np.linalg.norm(nrm, axis=1, keepdims=True)
    u_nrm = nrm / np.maximum(n_len, 1e-6)
    new_co = co - u_nrm * (float(depth_m) * w[:, None])
    me.vertices.foreach_set("co", new_co.astype(np.float32).ravel())
    me.update()

    disp_mm = np.linalg.norm(new_co - co, axis=1) * 1000.0
    return {
        "depth_mm": round(float(depth_m) * 1000.0, 2),
        "smooth_rings": int(smooth_rings),
        "core_verts": int(inner_core.sum()),
        "affected_verts": int((disp_mm > 0.05).sum()),
        "max_recess_mm": round(float(disp_mm.max()) if len(disp_mm) else 0.0, 2),
    }


def _ray_hat_outer_shell(
    hat_tree: BVHTree,
    origin: Vector,
    direction: Vector,
    max_dist: float,
    up_axis: Vector,
) -> tuple[Vector | None, Vector | None, float]:
    """從 origin 沿 direction 射線尋找帽子外殼交點，自動穿透實心帽封底隔板。"""
    cur_o = origin
    rem = max_dist
    for _ in range(6):
        h_loc, h_nrm, _, h_dist = hat_tree.ray_cast(cur_o, direction, rem)
        if h_loc is None:
            return None, None, 0.0
        # 跳過實心帽底面封口（法線朝下）與帽內壁（法線背對向外射線，代表射線剛進入帽殼而非穿出外表面）
        if h_nrm.dot(up_axis) < -0.45 or h_nrm.dot(direction) < -0.05:
            step_d = h_dist + 0.002
            if step_d >= rem:
                return None, None, 0.0
            cur_o = h_loc + direction * 0.002
            rem -= step_d
            continue
        return h_loc, h_nrm, (h_loc - origin).length
    return None, None, 0.0


def build_hat_shrink_shape_key(
    hair_obj: Any,
    hat_obj: Any,
    body_obj: Any | None = None,
    key_name: str = "hat_shrink",
    safety_margin_m: float = 0.0055,
) -> dict[str, Any]:
    """建立戴帽形變壓縮 Shape Key（hat_shrink）：不隱藏任何頂點，平滑內縮頭冠與後帽簷干涉區並保持側鬢角拓撲連續。"""
    me = hair_obj.data
    mw = hair_obj.matrix_world
    mw_inv = mw.inverted()
    n = len(me.vertices)
    base_co = np.array([tuple(mw @ v.co) for v in me.vertices], dtype=np.float64)

    hat_vs = [hat_obj.matrix_world @ v.co for v in hat_obj.data.vertices]
    hat_ps = [p.vertices[:] for p in hat_obj.data.polygons]
    hat_tree = BVHTree.FromPolygons(hat_vs, hat_ps)
    hat_arr = np.array([tuple(v) for v in hat_vs], dtype=np.float64)
    hat_z_min = float(hat_arr[:, 2].min())

    # 計算頭心與頭蓋骨中心（若提供 body_obj 則取精確頭骨中心與身高比例尺）
    if body_obj is not None:
        b_co = np.array([tuple(body_obj.matrix_world @ v.co) for v in body_obj.data.vertices], dtype=np.float64)
        top_z = float(b_co[:, 2].max())
        s = max(0.45, float(top_z - b_co[:, 2].min()) / 1.70)
        hb = b_co[b_co[:, 2] >= top_z - 0.14 * s]
        hx_mid = float((hb[:, 0].min() + hb[:, 0].max()) * 0.5)
        hy_mid = float((hb[:, 1].min() + hb[:, 1].max()) * 0.5)
        body_tree = BVHTree.FromPolygons(
            [body_obj.matrix_world @ v.co for v in body_obj.data.vertices],
            [p.vertices[:] for p in body_obj.data.polygons],
        )
    else:
        top_z = float(base_co[:, 2].max())
        s = max(0.45, top_z / 1.70)
        hx_mid = 0.0
        hy_mid = 0.008 * s
        body_tree = None

    hc = Vector((hx_mid, hy_mid, top_z - 0.115 * s))
    # 多頭心保護：同時覆蓋頭蓋骨中心、中後部與 Head 骨中心，確保後腦帽帶凹腰與後帽簷邊緣 0 漏網
    hc_mid = Vector((hx_mid, hy_mid + 0.022 * s, top_z - 0.135 * s))
    hc_bone = Vector((hx_mid, hy_mid + 0.056 * s, top_z - 0.155 * s))
    ray_origins = (hc, hc_mid, hc_bone)
    up_z = Vector((0.0, 0.0, 1.0))

    # 臉頰兩側垂落鬢角與後頸的相對高度界線（全依 top_z 與身高比例 s 計算，不寫死單一角色絕對座標）
    side_guard_z = top_z - 0.126 * s
    neck_guard_z = top_z - 0.166 * s
    side_strand_t = np.clip((base_co[:, 2] - side_guard_z) / (0.050 * s), 0.0, 1.0)
    side_strand_w = side_strand_t * side_strand_t * (3.0 - 2.0 * side_strand_t)
    # 後腦與低垂髮段（y >= hy_mid + 0.015*s）：在後帽簷最底緣以下平滑衰減至 0
    back_t = np.clip((base_co[:, 2] - (hat_z_min - 0.030 * s)) / (0.055 * s), 0.0, 1.0)
    back_w = back_t * back_t * (3.0 - 2.0 * back_t)
    # 前後方向融合（耳側與耳後連續無階梯）
    fb_t = np.clip((base_co[:, 1] - (hy_mid - 0.015 * s)) / (0.045 * s), 0.0, 1.0)
    fb_s = fb_t * fb_t * (3.0 - 2.0 * fb_t)
    allow_w = (1.0 - fb_s) * side_strand_w + fb_s * back_w

    # 預先偵測每個頂點是否位於帽子覆蓋內或穿出帽子外殼，求得目標內縮位置
    target = base_co.copy()
    nbr = ps._neighbors(me)

    def _enforce_hat_clearance(pts: np.ndarray, margin: float) -> tuple[np.ndarray, int, float]:
        """強制所有受帽子覆蓋的頂點位於帽子外殼往內至少 margin，回傳（修正後座標、剩餘穿帽點數、最小安全間距 mm）。"""
        out_pts = pts.copy()
        poke_cnt = 0
        min_gap_mm = 999.0
        for i in range(n):
            if allow_w[i] <= 1e-4:
                continue
            p = Vector(out_pts[i].tolist())
            d = p - hc
            dist_p = d.length
            if dist_p < 1e-4:
                continue
            u = d / dist_p

            # 1. 迭代兩輪同時滿足所有頭心視角（頭蓋骨中心、中後部與 Head 骨中心）均位於帽外殼往內 >= margin
            for _sub in range(2):
                for ray_origin in ray_origins:
                    d = p - ray_origin
                    dist_p = d.length
                    if dist_p < 1e-4:
                        continue
                    u = d / dist_p
                    h_loc, h_nrm, hat_d = _ray_hat_outer_shell(hat_tree, ray_origin, u, dist_p + margin + 0.025, up_z)
                    if h_loc is None:
                        continue
                    gap = hat_d - dist_p
                    if gap < margin:
                        new_r = max(0.042 * s, hat_d - margin - 0.002)
                        cand = ray_origin + u * new_r
                        w_eff = 1.0 if gap < 0.002 else float(allow_w[i])
                        p_new = p.lerp(cand, w_eff)
                        out_pts[i] = (p_new.x, p_new.y, p_new.z)
                        p = p_new
                        dist_p = (p - ray_origin).length
                        gap = hat_d - dist_p
                    if _sub == 1:
                        if gap < 0.0:
                            poke_cnt += 1
                        min_gap_mm = min(min_gap_mm, gap * 1000.0)

            # 2. 補充檢測前額／側帽簷垂直向上距離（防止前額扣環右下方與帽簷底面過近造成微穿模）
            if p.z >= side_guard_z and p.y <= hy_mid + 0.010 * s:
                loc_n, nrm_n, _, dist_n = hat_tree.find_nearest(p, margin + 0.012)
                if loc_n is not None and dist_n < margin:
                    if nrm_n.z > -0.40:
                        u_in = (hc - p).normalized()
                        push = (margin - dist_n) + 0.0015
                        p_new = p + u_in * (push * float(allow_w[i]))
                        out_pts[i] = (p_new.x, p_new.y, p_new.z)

            # 3. 保護後頸：僅在推離後頸後仍同時通過全部頭心安全間距（>= 4.5 mm）時才微退，絕不推回穿帽
            if body_tree is not None and out_pts[i, 2] < neck_guard_z:
                pb = Vector(out_pts[i].tolist())
                loc_b, nrm_b, _, _ = body_tree.find_nearest(pb, 0.025)
                if loc_b is not None:
                    sd_b = float((pb - loc_b).dot(nrm_b))
                    if sd_b < 0.002:
                        p_out = pb + nrm_b * (0.002 - sd_b)
                        safe_all = True
                        for origin_pt in ray_origins:
                            d_chk = p_out - origin_pt
                            if d_chk.length < 1e-4:
                                continue
                            hl2, _, hd2 = _ray_hat_outer_shell(hat_tree, origin_pt, d_chk.normalized(), d_chk.length + margin, up_z)
                            if hl2 is not None and (hd2 - d_chk.length) < 0.0045:
                                safe_all = False
                                break
                        if safe_all:
                            out_pts[i] = (p_out.x, p_out.y, p_out.z)
        return out_pts, poke_cnt, min_gap_mm

    # 先執行一次強制內縮，再做 6 輪碰撞安全拉普拉斯平滑，確保無折痕且 100% 滿足安全間距
    target, _, _ = _enforce_hat_clearance(target, safety_margin_m)
    for _ in range(6):
        disp = target - base_co
        avg_disp = np.array([disp[nb].mean(0) if nb else disp[i] for i, nb in enumerate(nbr)], dtype=np.float64)
        # 邊界區平滑融合，核心大壓縮區僅微平滑避免回彈
        sm_disp = 0.55 * disp + 0.45 * avg_disp
        sm_disp *= allow_w[:, None]
        target = base_co + sm_disp
        target, _, _ = _enforce_hat_clearance(target, safety_margin_m)

    # 最終驗算（使用精確安全間距檢查）
    final_pokes = 0
    final_min_gap = 999.0
    checked_in_hat = 0
    for i in range(n):
        if allow_w[i] <= 0.05:
            continue
        p = Vector(target[i].tolist())
        d = p - hc
        dist_p = d.length
        if dist_p < 1e-4:
            continue
        hl, _, hd = _ray_hat_outer_shell(hat_tree, hc, d / dist_p, dist_p + 0.03, up_z)
        if hl is not None:
            checked_in_hat += 1
            gap_mm = (hd - dist_p) * 1000.0
            if gap_mm < 0.0:
                final_pokes += 1
            final_min_gap = min(final_min_gap, gap_mm)

    # 寫入 Blender Shape Key（Basis 維持原樣，hat_shrink 預設權重 0.0）
    if me.shape_keys is None:
        hair_obj.shape_key_add(name="Basis", from_mix=False)
    sk = me.shape_keys.key_blocks.get(key_name)
    if sk is None:
        sk = hair_obj.shape_key_add(name=key_name, from_mix=False)
    sk.value = 0.0
    sk.slider_min = 0.0
    sk.slider_max = 1.0
    local_target = np.array([tuple(mw_inv @ Vector(p.tolist())) for p in target], dtype=np.float32)
    sk.data.foreach_set("co", local_target.ravel())
    me.update()

    disp_mm = np.linalg.norm(target - base_co, axis=1) * 1000.0
    return {
        "key_name": key_name,
        "safety_margin_mm": round(safety_margin_m * 1000.0, 2),
        "moved_verts": int((disp_mm > 0.2).sum()),
        "max_shrink_mm": round(float(disp_mm.max()) if len(disp_mm) else 0.0, 2),
        "checked_in_hat": checked_in_hat,
        "hat_pokes_after": final_pokes,
        "min_clearance_mm": round(final_min_gap, 2) if checked_in_hat > 0 else None,
    }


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
    hat_sk = (
        hair_obj.data.shape_keys.key_blocks.get("hat_shrink")
        if hair_obj.data.shape_keys is not None
        else None
    )
    use_hat_shrink = hat_sk is not None
    cap_hidden = np.zeros(len(hair_obj.data.vertices), dtype=bool) if use_hat_shrink else _load_cap_hidden_verts(hair_obj, cap_mask_path)

    dg = bpy.context.evaluated_depsgraph_get()
    f0, f1 = (int(x) for x in act.frame_range)
    max_body_pct = 0.0
    max_cap_pct = 0.0

    # 先找出靜止姿勢就在外圍的遮罩過濾，只檢驗實際動作中的穿入
    colliders = [body_obj, *garments]
    for f in range(f0, f1 + 1, HAIR_CHECK_STRIDE):
        if use_hat_shrink:
            hat_sk.value = 0.0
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
            if use_hat_shrink:
                hat_sk.value = 1.0
                bpy.context.view_layer.update()
                dg = bpy.context.evaluated_depsgraph_get()
                ev_hair = hair_obj.evaluated_get(dg)
                h_pts = [h_mw @ v.co for v in ev_hair.data.vertices]
            ev_hat = headgear_obj.evaluated_get(dg)
            hmw = headgear_obj.matrix_world
            hat_vs = [hmw @ v.co for v in ev_hat.data.vertices]
            hat_ps = [p.vertices[:] for p in ev_hat.data.polygons]
            hat_tree = BVHTree.FromPolygons(hat_vs, hat_ps)
            # 由當格 Head 骨推算顱骨中心與上軸，用射線判定髮點是否穿出帽冠或後帽簷外殼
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
                rel_up = delta.dot(head_up)
                if rel_up < (-0.12 if use_hat_shrink else -0.02):
                    continue
                visible_crown += 1
                direction = delta / dist_p
                hit_outer, _, hit_d = _ray_hat_outer_shell(hat_tree, head_center, direction, dist_p, head_up)
                if hit_outer is not None and hit_d < dist_p - HAIR_CAP_TOL_M:
                    if use_hat_shrink:
                        poke_cnt += 1
                    else:
                        hit_radial = (hit_outer - head_center) - head_up * (hit_outer - head_center).dot(head_up)
                        if hit_radial.length <= 0.145:
                            poke_cnt += 1
            if visible_crown > 0:
                max_cap_pct = max(max_cap_pct, 100.0 * poke_cnt / visible_crown)
            if use_hat_shrink:
                hat_sk.value = 0.0

    if use_hat_shrink:
        hat_sk.value = 0.0
    out = {"hair_in_body_pct": round(max_body_pct, 2)}
    if headgear_obj is not None:
        out["hair_cap_poke_pct"] = round(max_cap_pct, 2)
    return out
