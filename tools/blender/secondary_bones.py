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
DEFAULT_HAIR_BONES = ("HairBackUpper", "HairBackLower")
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
    """於共用骨架加入過肩長髮次級骨（預設 mixamorig:HairBackUpper／HairBackLower，掛於 Spine2）。"""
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
    hips_h = eb[P + "Hips"].head.copy()

    # 骨架空間：X 左、Y 上、Z 前（背部在 -Z），後移 8.5～14.5 cm 繞過立領與背部法袍
    spine2_h = eb[P + "Spine2"].head.copy() if (P + "Spine2") in eb else spine1_h.copy()
    upper_head = Vector((0.0, neck_h.y - below_neck, neck_h.z - 8.5))
    mid_pt = Vector((0.0, 0.5 * (spine2_h.y + spine1_h.y), neck_h.z - 12.5))
    lower_tail = Vector((0.0, hips_h.y - 5.0, neck_h.z - 14.5))

    prev_eb = parent_bone
    seg_pts = [upper_head, mid_pt, lower_tail]
    for idx, bname in enumerate(bone_names):
        if bname in eb:
            prev_eb = eb[bname]
            continue
        b = eb.new(bname)
        if idx == 0:
            b.head = seg_pts[0]
            b.tail = seg_pts[1]
        elif idx == 1:
            b.head = seg_pts[1]
            b.tail = seg_pts[2]
        else:
            prev_dir = (prev_eb.tail - prev_eb.head)
            b.head = prev_eb.tail.copy()
            b.tail = prev_eb.tail + prev_dir * 0.7
        b.roll = 0.0
        b.parent = prev_eb
        b.use_deform = True
        prev_eb = b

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
    """過肩長髮綁骨權重：頭冠與臉側前束剛體綁 Head，後頸以下過肩段平滑過渡至 HairBackUpper／HairBackLower。"""
    rigid_bone = _prefixed(str(skin_cfg.get("rigid_bone", "mixamorig:Head")))
    sec_raw = skin_cfg.get("secondary_bones", list(DEFAULT_HAIR_BONES))
    sec_bones = [_prefixed(str(b)) for b in sec_raw]
    missing = [b for b in [rigid_bone, *sec_bones] if b not in rig.data.bones]
    if missing:
        raise RuntimeError(f"骨架缺少長髮骨骼：{missing}")

    below_neck_m = float(skin_cfg.get("long_start_below_neck_m", 0.02))
    mw_rig = rig.matrix_world
    neck_w = mw_rig @ rig.data.bones[P + "Neck"].head_local
    head_w = mw_rig @ rig.data.bones[rigid_bone].head_local
    upper_w = mw_rig @ rig.data.bones[sec_bones[0]].tail_local

    me = hair_obj.data
    mw = hair_obj.matrix_world
    co = np.array([tuple(mw @ v.co) for v in me.vertices], dtype=np.float32)
    n = len(co)

    # 世界座標正面為 -Y，背部為 +Y；高於脖子或位於臉側前束（y < neck_y + 0.01）保持 100% Head 剛體
    start_z = float(neck_w.z) - below_neck_m
    mid_z = float(upper_w.z)
    # 高度過渡（0 = 頭冠／後頸，1 = 過肩背部段）
    t_long = ps.smoothstep(start_z + 0.03, start_z - 0.08, co[:, 2])
    # 前後遮罩：避開耳前與胸前臉側修飾髮束（y > head_y + 0.015 才進背部次級骨）
    t_back = ps.smoothstep(float(head_w.y) - 0.01, float(head_w.y) + 0.04, co[:, 1])
    w_sec = t_long * t_back

    nbr = ps._neighbors(me)
    for _ in range(6):
        mean = np.array([w_sec[nb].mean() if nb else w_sec[i] for i, nb in enumerate(nbr)], dtype=np.float32)
        w_sec = 0.5 * w_sec + 0.5 * mean
    # 強制帽線／後頸以上完全為 Head 剛體，避免戴帽時帽內頂點偏移
    w_sec = np.where(co[:, 2] > float(neck_w.z) + 0.02, 0.0, w_sec)

    w_head = 1.0 - w_sec
    if len(sec_bones) >= 2:
        t_low = ps.smoothstep(mid_z + 0.06, mid_z - 0.06, co[:, 2])
        w_upper = w_sec * (1.0 - t_low)
        w_lower = w_sec * t_low
        bone_list = [rigid_bone, sec_bones[0], sec_bones[1]]
        W = np.stack([w_head, w_upper, w_lower], axis=1)
    else:
        bone_list = [rigid_bone, sec_bones[0]]
        W = np.stack([w_head, w_sec], axis=1)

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
        "secondary_bones": sec_bones,
        "secondary_verts": int((w_sec > 0.1).sum()),
        "lower_verts": int((W[:, -1] > 0.3).sum()) if len(sec_bones) >= 2 else 0,
    }


def bake_hair_bones(rig: Any, act: Any, hair_cfg: dict[str, Any] | None = None) -> dict[str, float]:
    """依每格 Spine2 前傾、Head 俯仰／轉頭與跑步跨步幅度，逐格烘焙過肩長髮次級骨防止穿背。"""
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

    spine2_rest_inv = rig.data.bones[P + "Spine2"].matrix_local.to_3x3().inverted()
    head_rest_inv = rig.data.bones[P + "Head"].matrix_local.to_3x3().inverted()
    f0, f1 = (int(x) for x in act.frame_range)
    peak_upper = 0.0
    peak_lower = 0.0

    for f in range(f0, f1 + 1):
        bpy.context.scene.frame_set(f)
        # Spine2 世界空間前傾角（度；前傾時原本地面垂向 +Y 往前 +Z 傾）
        s2_rot = rig.pose.bones[P + "Spine2"].matrix.to_3x3() @ spine2_rest_inv
        s2_up = s2_rot @ Vector((0.0, 1.0, 0.0))
        spine_pitch = math.degrees(math.atan2(s2_up.z, max(s2_up.y, 1e-4)))

        # Head 相對 Spine2 的俯仰與轉頭角
        h_rot = rig.pose.bones[P + "Head"].matrix.to_3x3() @ head_rest_inv
        rel_h = s2_rot.inverted() @ h_rot
        h_fwd = rel_h @ Vector((0.0, 0.0, 1.0))
        head_pitch = math.degrees(math.atan2(h_fwd.y, max(h_fwd.z, 1e-4)))
        head_yaw = math.degrees(math.atan2(h_fwd.x, max(h_fwd.z, 1e-4)))

        # 跑步步伐張幅驅動輕微後飄
        leg_angs = ps._leg_angles(rig)
        stride_amp = max(0.0, max(leg_angs) - min(leg_angs))

        # 繞 +X 正轉把往下的長髮往後（-Z 背部外側）輕揚，抵銷身體前傾並留背部淨空
        upper_back = max(2.0, min(32.0, 0.58 * max(0.0, spine_pitch) + 0.25 * max(0.0, -head_pitch) + 0.12 * stride_amp + 2.5))
        upper_yaw = max(-14.0, min(14.0, head_yaw * 0.28))

        pb0 = rig.pose.bones[bone_names[0]]
        pb0.rotation_quaternion = Quaternion(y_axes[bone_names[0]], math.radians(upper_yaw)) @ Quaternion(
            x_axes[bone_names[0]], math.radians(upper_back)
        )
        pb0.keyframe_insert("rotation_quaternion", frame=f, group=bone_names[0])
        peak_upper = max(peak_upper, upper_back)

        if len(bone_names) >= 2:
            # 下段髮尾在高速跨步時略飄揚、待機時自然重力垂落
            lower_back = max(-12.0, min(24.0, 0.28 * upper_back + 0.10 * stride_amp - 4.0))
            lower_yaw = max(-10.0, min(10.0, head_yaw * 0.15))
            pb1 = rig.pose.bones[bone_names[1]]
            pb1.rotation_quaternion = Quaternion(y_axes[bone_names[1]], math.radians(lower_yaw)) @ Quaternion(
                x_axes[bone_names[1]], math.radians(lower_back)
            )
            pb1.keyframe_insert("rotation_quaternion", frame=f, group=bone_names[1])
            peak_lower = max(peak_lower, abs(lower_back))

    return {"upper_peak_deg": round(peak_upper, 1), "lower_peak_deg": round(peak_lower, 1)}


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
                hit_loc, _, _, hit_dist = hat_tree.ray_cast(head_center, direction, dist_p)
                if hit_loc is not None and hit_dist < dist_p - HAIR_CAP_TOL_M:
                    # 排除寬帽簷外緣（距頭心水平距離 > 14 cm 的帽簷不視為穿帽冠）
                    hit_radial = (hit_loc - head_center) - head_up * (hit_loc - head_center).dot(head_up)
                    if hit_radial.length <= 0.145:
                        poke_cnt += 1
            if visible_crown > 0:
                max_cap_pct = max(max_cap_pct, 100.0 * poke_cnt / visible_crown)

    out = {"hair_in_body_pct": round(max_body_pct, 2)}
    if headgear_obj is not None:
        out["hair_cap_poke_pct"] = round(max_cap_pct, 2)
    return out
