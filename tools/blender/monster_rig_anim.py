"""怪物自動綁骨（Mixamo 65 骨 A-Pose 適配）、權重清理、4 動作重定向與死亡貼地修正。

用法：
    blender --background --factory-startup --python tools/blender/monster_rig_anim.py -- <recipes/monsters/mob_xxx.json> [--art-source <dir>]
"""

import json
import math
import pathlib
import sys
import time
from typing import Any

sys.dont_write_bytecode = True

import bpy  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Matrix, Quaternion, Vector  # noqa: E402
from mathutils.bvhtree import BVHTree  # noqa: E402
from mathutils.interpolate import poly_3d_calc  # noqa: E402
from mathutils.kdtree import KDTree  # noqa: E402

BLENDER_DIR = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(BLENDER_DIR))
sys.path.insert(0, str(BLENDER_DIR.parent / "pipeline"))

import normalize as nm  # noqa: E402
import pilot_export as pe  # noqa: E402
import pilot_skin as psk  # noqa: E402
import recipe as pr  # noqa: E402
import retarget_anim as ra  # noqa: E402
import review_render as rr  # noqa: E402

HIPS_BONE = "mixamorig:Hips"
FORBIDDEN_CLIPS = {"hit", "hit_react", "hurt"}


def log(msg: str) -> None:
    print(f"[monster_rig_anim {time.strftime('%H:%M:%S')}] {msg}", flush=True)


def _select_only(objs: list[bpy.types.Object], active: bpy.types.Object) -> None:
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.hide_viewport = False
        o.hide_render = False
        o.hide_set(False)
        o.select_set(True)
    bpy.context.view_layer.objects.active = active


def _import_donor_armature(fbx_path: pathlib.Path) -> bpy.types.Object:
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=str(fbx_path))
    new = [o for o in bpy.data.objects if o not in before]
    arm = next((o for o in new if o.type == "ARMATURE"), None)
    if arm is None:
        raise RuntimeError(f"骨架範本找不到 ARMATURE：{fbx_path}")
    for o in new:
        if o is not arm:
            bpy.data.objects.remove(o, do_unlink=True)
    if arm.animation_data is not None:
        if arm.animation_data.action is not None:
            act = arm.animation_data.action
            arm.animation_data.action = None
            if act.users == 0:
                bpy.data.actions.remove(act, do_unlink=True)
        arm.animation_data_clear()
    arm.name = "rig"
    arm.data.name = "rig"
    return arm


def _median_band(v: np.ndarray, mask: np.ndarray, fallback: np.ndarray) -> np.ndarray:
    pts = v[mask]
    if len(pts) < 5:
        return fallback.copy()
    return np.median(pts, axis=0)


def _extract_humanoid_landmarks(
    obj: bpy.types.Object,
    height_m: float,
    has_backpack: bool = False,
    body_height_ratio: float = 1.0,
    torso_width_scale: float = 1.0,
    arm_pose: str = "auto",
) -> dict[str, np.ndarray]:
    """從正規化後的類人形網格（正面 -Y、Z∈[0, H]）自動量測身體與四肢關節中心點。"""
    v = nm.verts(obj)
    H = height_m * max(0.65, min(1.0, body_height_ratio))
    # 體型較高的頭目（>1.95m）或寬肩石像按比例縮放水平遮罩門檻；一般小怪維持 1.0 不變
    s_w = ((H / 1.7) * torso_width_scale) if (height_m > 1.95 or abs(torso_width_scale - 1.0) > 1e-3) else 1.0

    # 1. 軀幹中心線（|x| < 0.16 * s_w；若背負背簍／背包則避開背後突出體積，以胸前表面＋半胸厚定脊椎 Y）
    torso = np.abs(v[:, 0]) < (0.16 * s_w)

    def _torso_mid_y(z_center: float, half_band: float, avoid_back: bool = False) -> float:
        pts = v[torso & (np.abs(v[:, 2] - z_center) < half_band)]
        if len(pts) < 6:
            return 0.0
        front_y = float(np.percentile(pts[:, 1], 5))
        if avoid_back:
            return front_y + 0.068 * H
        return 0.5 * (front_y + float(np.percentile(pts[:, 1], 95)))

    hips_y = _torso_mid_y(0.54 * H, 0.04 * H, avoid_back=has_backpack)
    chest_y = _torso_mid_y(0.76 * H, 0.04 * H, avoid_back=has_backpack)

    # 若背負背簍，建立排除背後突出體積的前身遮罩，避免雙臂肩點、骨盆與頸部誤抓背簍邊緣
    body_front = (v[:, 1] < chest_y + 0.095 * H) if has_backpack else np.ones(len(v), dtype=bool)

    # 找頸部最窄處（z ∈ [0.80H, 0.87H]；重裝高聳肩岩巨像改以頭窩寬度隔離肩岩）
    neck_region = ((np.abs(v[:, 0]) < 0.095 * height_m) if arm_pose == "vertical" else torso) & body_front
    best_neck = (1e9, 0.84 * H, chest_y)
    for frac in np.linspace(0.80, 0.87, 15):
        z0 = frac * H
        sl = v[neck_region & (np.abs(v[:, 2] - z0) < 0.015 * max(s_w, 1.0))]
        if len(sl) > 8:
            span = float(np.ptp(sl[:, 0]))
            if span < best_neck[0]:
                best_neck = (span, z0, float(np.median(sl[:, 1])))
    neck_z = best_neck[1]
    head_c = _median_band(v, neck_region & (v[:, 2] > neck_z + 0.03 * max(s_w, 1.0)), np.array([0.0, chest_y, 0.92 * H]))
    # 排除背部毛披肩／羽領造成頸部中位數嚴重後偏，以胸椎與頭心連線定頸部前後位置
    head_y = float(np.clip(float(head_c[1]), chest_y - 0.06 * H, chest_y + 0.04 * H))
    neck_y = 0.5 * (chest_y + head_y)

    lm: dict[str, np.ndarray] = {
        "hips": np.array([0.0, hips_y, 0.53 * H]),
        "spine": np.array([0.0, hips_y * 0.7 + chest_y * 0.3, 0.61 * H]),
        "spine1": np.array([0.0, hips_y * 0.35 + chest_y * 0.65, 0.69 * H]),
        "spine2": np.array([0.0, chest_y, 0.76 * H]),
        "neck": np.array([0.0, neck_y, neck_z]),
        "head": np.array([0.0, head_y, neck_z + 0.045 * H]),
        "head_top": np.array([0.0, head_y, height_m]),
    }

    # 2. 雙腿中心線（左 +X、右 -X）
    for side, s in (("Left", 1.0), ("Right", -1.0)):
        side_m = ((s * v[:, 0]) > 0.025 * s_w) & body_front
        # 限制腿部最大 X 避免抓到垂下的雙手（重裝垂臂巨像嚴格切在手臂內側空隙內）
        leg_x_max = (0.175 * height_m) if arm_pose == "vertical" else (0.32 * s_w)
        leg_m = side_m & (np.abs(v[:, 0]) < leg_x_max)
        ankle_med = _median_band(v, leg_m & (v[:, 2] >= 0.04 * H) & (v[:, 2] <= 0.10 * H), np.array([s * 0.13 * s_w, 0.02, 0.06 * H]))
        knee_med = _median_band(v, leg_m & (np.abs(v[:, 2] - 0.28 * H) < 0.035 * H), np.array([s * 0.12 * s_w, 0.01, 0.28 * H]))
        hip_med = _median_band(v, leg_m & (np.abs(v[:, 2] - 0.49 * H) < 0.035 * H), np.array([s * 0.105 * s_w, hips_y, 0.49 * H]))
        # 股骨頭不超過骨盆寬度上限
        hip_cap = (0.115 * height_m) if arm_pose == "vertical" else (0.125 * s_w)
        hip_x = s * min(abs(float(hip_med[0])), hip_cap)
        foot_pts = v[leg_m & (v[:, 2] <= 0.045 * H)]
        toe_y = float(np.percentile(foot_pts[:, 1], 12)) if len(foot_pts) > 5 else -0.09 * s_w
        toe_end_y = float(foot_pts[:, 1].min()) if len(foot_pts) > 5 else -0.15 * s_w

        lm[f"{side}UpLeg"] = np.array([hip_x, float(hip_med[1]), 0.51 * H])
        lm[f"{side}Leg"] = np.array([float(knee_med[0]), float(knee_med[1]), 0.285 * H])
        lm[f"{side}Foot"] = np.array([float(ankle_med[0]), float(ankle_med[1]) + 0.015 * s_w, 0.055 * H])
        lm[f"{side}ToeBase"] = np.array([float(ankle_med[0]), toe_y, 0.012 * max(s_w, 1.0)])
        lm[f"{side}ToeEnd"] = np.array([float(ankle_med[0]), toe_end_y, 0.008 * max(s_w, 1.0)])

    # 3. 雙臂中軸線（精準適配 A-Pose／T-Pose 或重裝垂臂巨像的沿 Z 軸切片）
    for side, s in (("Left", 1.0), ("Right", -1.0)):
        ax = s * v[:, 0]
        if arm_pose == "vertical":
            def _arm_at_z(zf: float, x_min_f: float = 0.18) -> np.ndarray:
                zt = zf * height_m
                band = v[body_front & (ax > x_min_f * height_m) & (np.abs(v[:, 2] - zt) <= 0.032 * height_m)]
                if len(band) < 4:
                    return np.array([s * 0.25 * height_m, chest_y, zt], dtype=np.float64)
                return np.median(band, axis=0)

            p_sh = _arm_at_z(0.72, 0.165)
            p_sh[0] = s * min(abs(float(p_sh[0])), 0.215 * height_m)
            p_sh[1] = float(np.clip(float(p_sh[1]), chest_y - 0.04 * height_m, chest_y + 0.05 * height_m))
            p_elbow = _arm_at_z(0.57, 0.18)
            p_wrist = _arm_at_z(0.42, 0.18)
            p_hand_end = _arm_at_z(0.31, 0.18)
            lm[f"{side}Shoulder"] = np.array([s * 0.08 * height_m, chest_y, 0.77 * height_m])
        else:
            # 過濾出該側手臂頂點（排除軀幹與下半身裙襬/雙腿與背後背簍）
            arm_mask = body_front & (
                ((ax > 0.185 * s_w) & (v[:, 2] > 0.62 * H) & (v[:, 2] < 0.80 * H if body_height_ratio < 0.98 else v[:, 2] < 0.85 * H))
                | ((ax > 0.255 * s_w) & (v[:, 2] > 0.34 * H) & (v[:, 2] <= 0.62 * H))
            )
            arm_pts = v[arm_mask]
            if len(arm_pts) < 20:
                raise RuntimeError(f"無法偵測 {side} 手臂頂點（點數={len(arm_pts)}）")
            x_max = float(np.percentile(s * arm_pts[:, 0], 99.2))
            x_sh = 0.185 * s_w

            def _arm_at_frac(f: float, half_w: float = 0.03) -> np.ndarray:
                xt = x_sh + f * (x_max - x_sh)
                hw = half_w * max(s_w, 1.0)
                band = arm_pts[np.abs(s * arm_pts[:, 0] - xt) <= hw]
                if len(band) < 4:
                    band = arm_pts[np.argsort(np.abs(s * arm_pts[:, 0] - xt))[:8]]
                return np.median(band, axis=0)

            p_sh = _arm_at_frac(0.05, 0.035)
            # 肩關節球心放在肩甲下方偏內側，並限制 Y 不被背部羽披肩／毛領往後拉偏
            p_sh[0] = s * 0.175 * s_w
            p_sh[1] = float(np.clip(float(p_sh[1]), chest_y - 0.035 * H, chest_y + 0.045 * H))
            p_sh[2] = float(np.clip(float(p_sh[2]), 0.74 * H, neck_z - 0.045 * max(s_w, 1.0)))
            p_wrist = _arm_at_frac(0.79, 0.035)
            p_hand_end = _arm_at_frac(0.95, 0.03)
            p_elbow = _arm_at_frac(0.42, 0.035)
            # 重型肩甲外擴可能把 42% 截面的中位數 Z 拉高，限制手肘落在肩腕連線 ±0.035H 內
            z_line = float(p_sh[2]) + 0.45 * (float(p_wrist[2]) - float(p_sh[2]))
            if p_elbow[2] > z_line + 0.035 * H:
                xt_e = x_sh + 0.42 * (x_max - x_sh)
                low_band = arm_pts[
                    (np.abs(s * arm_pts[:, 0] - xt_e) <= 0.04 * max(s_w, 1.0))
                    & (arm_pts[:, 2] <= z_line + 0.06 * H)
                ]
                if len(low_band) >= 4:
                    p_elbow = np.median(low_band, axis=0)
                p_elbow[2] = float(np.clip(float(p_elbow[2]), z_line - 0.035 * H, z_line + 0.035 * H))
            lm[f"{side}Shoulder"] = np.array([s * 0.05 * s_w, chest_y, neck_z - 0.055 * max(s_w, 1.0)])
        lm[f"{side}Arm"] = p_sh
        lm[f"{side}ForeArm"] = p_elbow
        lm[f"{side}Hand"] = p_wrist
        lm[f"{side}HandEnd"] = p_hand_end

    # 對稱化 X/Y/Z 確保左右關節嚴格對稱，避免綁骨出現非對稱偏差
    sym_keys = ("UpLeg", "Leg", "Foot", "ToeBase", "ToeEnd", "Shoulder", "Arm", "ForeArm", "Hand", "HandEnd")
    for k in sym_keys:
        pl = lm[f"Left{k}"]
        pr_pt = lm[f"Right{k}"]
        ax = 0.5 * (abs(pl[0]) + abs(pr_pt[0]))
        ay = 0.5 * (pl[1] + pr_pt[1])
        az = 0.5 * (pl[2] + pr_pt[2])
        lm[f"Left{k}"] = np.array([ax, ay, az])
        lm[f"Right{k}"] = np.array([-ax, ay, az])

    return lm


def fit_mixamo_skeleton_to_mesh(
    arm: bpy.types.Object,
    mesh_obj: bpy.types.Object,
    height_m: float,
    has_backpack: bool = False,
    body_height_ratio: float = 1.0,
    torso_width_scale: float = 1.0,
    arm_pose: str = "auto",
) -> dict[str, Any]:
    """將 Mixamo 65 骨靜止骨架的 Edit Bones 精準貼合到目標怪物網格中軸線（保留 scale=0.01）。"""
    lm = _extract_humanoid_landmarks(
        mesh_obj,
        height_m,
        has_backpack=has_backpack,
        body_height_ratio=body_height_ratio,
        torso_width_scale=torso_width_scale,
        arm_pose=arm_pose,
    )
    mw = arm.matrix_world.copy()
    mw_inv = mw.inverted()

    def w2l(pt: np.ndarray) -> Vector:
        return mw_inv @ Vector((float(pt[0]), float(pt[1]), float(pt[2])))

    _select_only([arm], arm)
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm.data.edit_bones

    # 先記錄原始左右手掌基準，讓所有手指骨跟著手掌剛性平移＋旋轉
    old_hand_info: dict[str, tuple[Vector, Vector, float]] = {}
    for side in ("Left", "Right"):
        hb = eb.get(f"mixamorig:{side}Hand")
        if hb is not None:
            old_h = mw @ hb.head.copy()
            old_t = mw @ hb.tail.copy()
            old_dir = (old_t - old_h).normalized()
            old_len = max((old_t - old_h).length, 1e-4)
            old_hand_info[side] = (old_h, old_dir, old_len)

    # 先解除骨頭 connected 狀態以便自由精準定位每個關節，並保留父子階層
    for b in eb:
        b.use_connect = False

    bone_pairs: list[tuple[str, str, str]] = [
        ("mixamorig:Hips", "hips", "spine"),
        ("mixamorig:Spine", "spine", "spine1"),
        ("mixamorig:Spine1", "spine1", "spine2"),
        ("mixamorig:Spine2", "spine2", "neck"),
        ("mixamorig:Neck", "neck", "head"),
        ("mixamorig:Head", "head", "head_top"),
    ]
    for side in ("Left", "Right"):
        bone_pairs.extend(
            [
                (f"mixamorig:{side}Shoulder", f"{side}Shoulder", f"{side}Arm"),
                (f"mixamorig:{side}Arm", f"{side}Arm", f"{side}ForeArm"),
                (f"mixamorig:{side}ForeArm", f"{side}ForeArm", f"{side}Hand"),
                (f"mixamorig:{side}Hand", f"{side}Hand", f"{side}HandEnd"),
                (f"mixamorig:{side}UpLeg", f"{side}UpLeg", f"{side}Leg"),
                (f"mixamorig:{side}Leg", f"{side}Leg", f"{side}Foot"),
                (f"mixamorig:{side}Foot", f"{side}Foot", f"{side}ToeBase"),
                (f"mixamorig:{side}ToeBase", f"{side}ToeBase", f"{side}ToeEnd"),
            ]
        )

    for bname, kh, kt in bone_pairs:
        if bname in eb:
            eb[bname].head = w2l(lm[kh])
            eb[bname].tail = w2l(lm[kt])

    # 頭頂末端骨與腳尖末端骨延續父骨方向
    if "mixamorig:HeadTop_End" in eb:
        ht = lm["head_top"]
        eb["mixamorig:HeadTop_End"].head = w2l(ht)
        eb["mixamorig:HeadTop_End"].tail = w2l(ht + np.array([0.0, 0.0, 0.12]))
    for side in ("Left", "Right"):
        te_name = f"mixamorig:{side}Toe_End"
        if te_name in eb:
            te = lm[f"{side}ToeEnd"]
            eb[te_name].head = w2l(te)
            eb[te_name].tail = w2l(te + np.array([0.0, -0.05, 0.0]))

    # 所有手指骨隨手掌剛性對齊並縮放至手掌長度
    for side in ("Left", "Right"):
        if side not in old_hand_info:
            continue
        old_h, old_dir, old_len = old_hand_info[side]
        new_h = Vector(lm[f"{side}Hand"].tolist())
        new_t = Vector(lm[f"{side}HandEnd"].tolist())
        new_dir = (new_t - new_h).normalized()
        new_len = max((new_t - new_h).length, 1e-4)
        rot_q = old_dir.rotation_difference(new_dir)
        scale_f = min(max(new_len / old_len, 0.65), 1.45)
        prefix = f"mixamorig:{side}Hand"
        for b in eb:
            if b.name.startswith(prefix) and b.name != prefix:
                wh = mw @ b.head
                wt = mw @ b.tail
                nh = new_h + (rot_q @ (wh - old_h)) * scale_f
                nt = new_h + (rot_q @ (wt - old_h)) * scale_f
                b.head = mw_inv @ nh
                b.tail = mw_inv @ nt

    # 重算乾淨一致的骨軸 Roll（retarget_anim 對 Roll 完全不變，乾淨 Roll 有利蒙皮）
    bpy.ops.armature.select_all(action="SELECT")
    bpy.ops.armature.calculate_roll(type="GLOBAL_POS_Y")
    bpy.ops.object.mode_set(mode="OBJECT")

    return {k: [round(float(x), 4) for x in v] for k, v in lm.items()}


def _clean_and_enforce_weights(
    mesh_obj: bpy.types.Object,
    arm: bpy.types.Object,
    height_m: float,
    max_inf: int = 4,
    min_w: float = 0.01,
    smooth_iter: int = 2,
    backpack_y_min: float | None = None,
    torso_width_scale: float = 1.0,
    crotch_split_ratio: float = 0.44,
    arm_pose: str = "auto",
) -> dict[str, Any]:
    """對蒙皮權重執行解剖分區防污染、鄰域平滑、Limit Total 4、Clean 0.01 與 Normalize 1.0。"""
    bones = [b.name for b in arm.data.bones]
    w = psk.weights_matrix(mesh_obj, bones)
    co = psk.world_co(mesh_obj)
    n_verts = len(co)
    s_w = ((height_m / 1.7) * torso_width_scale) if (height_m > 1.95 or abs(torso_width_scale - 1.0) > 1e-3) else 1.0

    # 1. 解剖防跨肢污染：手臂骨禁染下軀幹，左右腿禁跨中線互染
    l_arm_idx = [i for i, b in enumerate(bones) if any(k in b for k in ("LeftArm", "LeftForeArm", "LeftHand"))]
    r_arm_idx = [i for i, b in enumerate(bones) if any(k in b for k in ("RightArm", "RightForeArm", "RightHand"))]
    l_leg_idx = [i for i, b in enumerate(bones) if any(k in b for k in ("LeftUpLeg", "LeftLeg", "LeftFoot", "LeftToe"))]
    r_leg_idx = [i for i, b in enumerate(bones) if any(k in b for k in ("RightUpLeg", "RightLeg", "RightFoot", "RightToe"))]

    torso_low = (co[:, 2] < 0.62 * height_m) & (np.abs(co[:, 0]) < 0.21 * s_w)
    if l_arm_idx:
        w[np.ix_(torso_low, l_arm_idx)] = 0.0
    if r_arm_idx:
        w[np.ix_(torso_low, r_arm_idx)] = 0.0
    # 嚴格清除左臂染右半身、右臂染左半身
    if l_arm_idx:
        w[np.ix_(co[:, 0] < -0.02, l_arm_idx)] = 0.0
    if r_arm_idx:
        w[np.ix_(co[:, 0] > 0.02, r_arm_idx)] = 0.0
    # 雙腿分開區嚴禁互染（穿戰裙／長袍者將分開高度降至裙襬下緣，並替裙中縫補柔和 Hips 權重防撕扯）
    below_crotch = co[:, 2] < crotch_split_ratio * height_m
    if l_leg_idx:
        w[np.ix_(below_crotch & (co[:, 0] < -0.025), l_leg_idx)] = 0.0
    if r_leg_idx:
        w[np.ix_(below_crotch & (co[:, 0] > 0.025), r_leg_idx)] = 0.0
    # 重裝高肩岩垂臂巨像：避免頭部拉扯兩側巨岩肩甲、也避免腿骨與垂墜巨拳跨空隙互染
    if arm_pose == "vertical":
        head_idx = [i for i, b in enumerate(bones) if any(k in b for k in ("Head", "Neck"))]
        if head_idx:
            w[np.ix_(np.abs(co[:, 0]) > 0.105 * height_m, head_idx)] = 0.0
        low_arms = (co[:, 2] < 0.48 * height_m) & (np.abs(co[:, 0]) > 0.178 * height_m)
        if l_leg_idx:
            w[np.ix_(low_arms, l_leg_idx)] = 0.0
        if r_leg_idx:
            w[np.ix_(low_arms, r_leg_idx)] = 0.0
        low_legs = (co[:, 2] < 0.50 * height_m) & (np.abs(co[:, 0]) < 0.172 * height_m)
        if l_arm_idx:
            w[np.ix_(low_legs, l_arm_idx)] = 0.0
        if r_arm_idx:
            w[np.ix_(low_legs, r_arm_idx)] = 0.0
    if crotch_split_ratio < 0.42 and HIPS_BONE in bones:
        hips_idx = bones.index(HIPS_BONE)
        skirt_mid = (
            (co[:, 2] >= crotch_split_ratio * height_m)
            & (co[:, 2] <= 0.50 * height_m)
            & (np.abs(co[:, 0]) < 0.14 * s_w)
        )
        if skirt_mid.any():
            # 戰裙中央跨縫改以骨盆主導、微跟雙腿，大幅減少奔跑跨步時的裙擺拉絲
            w[skirt_mid, :] *= 0.45
            w[skirt_mid, hips_idx] += 0.55
        if crotch_split_ratio < 0.28:
            # 過膝長袍的中央垂帶禁染小腿與腳踝骨，避免跨步時袍襬被小腿往前頂成尖角
            shin_idx = [
                i
                for i, b in enumerate(bones)
                if any(k in b for k in ("LeftLeg", "RightLeg", "LeftFoot", "RightFoot", "Toe"))
            ]
            lu_idx = bones.index("mixamorig:LeftUpLeg") if "mixamorig:LeftUpLeg" in bones else -1
            ru_idx = bones.index("mixamorig:RightUpLeg") if "mixamorig:RightUpLeg" in bones else -1
            robe_strip = (
                (co[:, 2] >= crotch_split_ratio * height_m)
                & (co[:, 2] <= 0.46 * height_m)
                & (np.abs(co[:, 0]) < 0.095 * s_w)
            )
            if robe_strip.any() and shin_idx:
                w[np.ix_(robe_strip, shin_idx)] = 0.0
                if lu_idx >= 0 and ru_idx >= 0:
                    w[robe_strip, :] *= 0.25
                    w[robe_strip, hips_idx] += 0.35
                    w[robe_strip, lu_idx] += 0.20
                    w[robe_strip, ru_idx] += 0.20
    # 若背負剛性背簍／背包，將背後突出區域剛性鎖定至上胸椎（Spine2），避免揮臂拉扯變形
    if backpack_y_min is not None and "mixamorig:Spine2" in bones:
        sp2_idx = bones.index("mixamorig:Spine2")
        pack_mask = (
            (co[:, 1] > backpack_y_min)
            & (co[:, 2] >= 0.50 * height_m)
            & (co[:, 2] <= 0.92 * height_m)
            & (np.abs(co[:, 0]) < 0.28 * height_m)
        )
        if pack_mask.any():
            w[pack_mask, :] = 0.0
            w[pack_mask, sp2_idx] = 1.0

    # 2. 檢查並回填熱權重漏綁的頂點（先找最近已綁頂點，最後備援最近骨段）
    sums = w.sum(axis=1)
    missing = np.flatnonzero(sums <= 1e-6)
    repaired_unweighted = len(missing)
    if repaired_unweighted > 0:
        valid = np.flatnonzero(sums > 1e-6)
        if len(valid) >= 6:
            kd = KDTree(len(valid))
            for vi in valid:
                kd.insert(Vector(co[vi].tolist()), int(vi))
            kd.balance()
            for vi in missing:
                cands = kd.find_n(Vector(co[vi].tolist()), 6)
                ws = np.array([1.0 / (c[2] + 1e-3) ** 2 for c in cands], dtype=np.float32)
                w[vi] = (w[[c[1] for c in cands]] * ws[:, None]).sum(0) / ws.sum()
        else:
            seg_a, seg_b = psk.bone_segments(arm, bones)
            d = psk.seg_dist(co[missing], seg_a, seg_b)
            nearest_b = d.argmin(axis=1)
            for k, vi in enumerate(missing):
                w[vi, nearest_b[k]] = 1.0

    # 先正規化再做微平滑消除鋸齒
    w /= np.maximum(w.sum(axis=1, keepdims=True), 1e-8)
    nbr = psk.neighbors(mesh_obj.data)
    for _ in range(smooth_iter):
        avg = np.array([w[n].mean(0) if n else w[i] for i, n in enumerate(nbr)], dtype=np.float32)
        w = 0.72 * w + 0.28 * avg

    # 3. 嚴格執行 Limit Total (4) -> Clean (<0.01) -> Normalize All (1.0)
    top = np.argsort(-w, axis=1)[:, :max_inf]
    kept = np.take_along_axis(w, top, axis=1)
    kept = np.where(kept >= min_w, kept, 0.0)
    # 若全被清零，保留最強單骨 1.0
    zero_row = kept.sum(axis=1) <= 1e-8
    if zero_row.any():
        kept[zero_row, 0] = 1.0
    kept /= kept.sum(axis=1, keepdims=True)

    mesh_obj.vertex_groups.clear()
    groups = [mesh_obj.vertex_groups.new(name=b) for b in bones]
    for vi in range(n_verts):
        for k in range(max_inf):
            val = float(kept[vi, k])
            if val >= min_w:
                groups[int(top[vi, k])].add([vi], val, "REPLACE")

    # 讀回驗證（確定性 QA 斷言）
    w_chk = psk.weights_matrix(mesh_obj, bones)
    row_sums = w_chk.sum(axis=1)
    nz = w_chk > 1e-6
    inf_counts = nz.sum(axis=1)
    min_nz = float(w_chk[nz].min()) if nz.any() else 0.0
    return {
        "verts": n_verts,
        "repaired_unweighted": repaired_unweighted,
        "unweighted_after": int((row_sums <= 1e-4).sum()),
        "max_influences_after": int(inf_counts.max()),
        "min_nonzero_weight": round(min_nz, 4),
        "max_sum_err": round(float(np.abs(row_sums - 1.0).max()), 6),
    }


def skin_lod0_and_horde(
    arm: bpy.types.Object,
    lod0: bpy.types.Object,
    horde: bpy.types.Object | None,
    height_m: float,
    max_inf: int,
    min_w: float,
    backpack_y_min: float | None = None,
    torso_width_scale: float = 1.0,
    crotch_split_ratio: float = 0.44,
    arm_pose: str = "auto",
) -> dict[str, Any]:
    """對 LOD0 執行自動熱權重與清理；若有 Horde 低模則以最近表面重心轉移權重。"""
    # 只對真正需要變形的骨頭開啟 use_deform（排除末端 _End 骨）
    for b in arm.data.bones:
        b.use_deform = not b.name.endswith("_End")

    _select_only([lod0, arm], arm)
    try:
        bpy.ops.object.parent_set(type="ARMATURE_AUTO")
        heat_ok = True
    except RuntimeError as exc:
        log(f"ARMATURE_AUTO 失敗（改用距離權重備援）：{exc}")
        psk.attach(lod0, arm)
        heat_ok = False

    lod0_stats = _clean_and_enforce_weights(
        lod0,
        arm,
        height_m,
        max_inf=max_inf,
        min_w=min_w,
        smooth_iter=2,
        backpack_y_min=backpack_y_min,
        torso_width_scale=torso_width_scale,
        crotch_split_ratio=crotch_split_ratio,
        arm_pose=arm_pose,
    )

    if horde is None:
        return {"heat_ok": heat_ok, "lod0": lod0_stats, "horde": None}

    # 轉移至 Horde 低模（最近三角面重心內插，確保與 LOD0 變形完全一致）
    bones = [b.name for b in arm.data.bones]
    src_co = psk.world_co(lod0)
    src_w = psk.weights_matrix(lod0, bones)
    src_polys = [list(p.vertices) for p in lod0.data.polygons]
    bvh = BVHTree.FromPolygons([Vector(p.tolist()) for p in src_co], src_polys)
    dst_co = psk.world_co(horde)
    dst_w = np.zeros((len(dst_co), len(bones)), dtype=np.float32)
    for vi, p in enumerate(dst_co):
        loc, _, fi, _ = bvh.find_nearest(Vector(p.tolist()))
        if loc is None:
            continue
        poly = src_polys[fi]
        bary = poly_3d_calc([Vector(src_co[idx].tolist()) for idx in poly], loc)
        dst_w[vi] = (src_w[poly] * np.array(bary, dtype=np.float32)[:, None]).sum(0)

    psk.attach(horde, arm)
    psk.set_weights(horde, bones, dst_w, max_inf)
    horde_stats = _clean_and_enforce_weights(
        horde,
        arm,
        height_m,
        max_inf=max_inf,
        min_w=min_w,
        smooth_iter=1,
        backpack_y_min=backpack_y_min,
        torso_width_scale=torso_width_scale,
        crotch_split_ratio=crotch_split_ratio,
    )

    return {"heat_ok": heat_ok, "lod0": lod0_stats, "horde": horde_stats}


def _resample_action_to_fps(
    rig: bpy.types.Object,
    src_act: bpy.types.Action,
    src_slot: Any,
    clip_name: str,
    src_fps: float,
    dst_fps: float,
    max_src_frames: int | None = None,
) -> tuple[bpy.types.Action, Any, int]:
    """將重定向後的動作均勻重採樣至固定 FPS（如 24fps），並從第 0 幀起始。"""
    f0, f1 = int(src_act.frame_range[0]), int(src_act.frame_range[1])
    if max_src_frames is not None and (f1 - f0) > max_src_frames:
        f1 = f0 + max_src_frames
    dur_s = max((f1 - f0) / max(src_fps, 1.0), 1.0 / dst_fps)
    n_steps = max(2, int(round(dur_s * dst_fps)))

    rig.animation_data.action = src_act
    if src_slot is not None:
        rig.animation_data.action_slot = src_slot

    bones = [pb.name for pb in rig.pose.bones if pb.name.startswith("mixamorig:")]
    sampled_rot: dict[str, list[Quaternion]] = {b: [] for b in bones}
    sampled_hips: list[Vector] = []

    for k in range(n_steps + 1):
        t = k / float(n_steps)
        src_f = f0 + t * (f1 - f0)
        f_int = int(math.floor(src_f))
        sub = src_f - f_int
        bpy.context.scene.frame_set(f_int, subframe=sub)
        for b in bones:
            q = rig.pose.bones[b].rotation_quaternion.copy().normalized()
            if sampled_rot[b] and q.dot(sampled_rot[b][-1]) < 0.0:
                q.negate()
            sampled_rot[b].append(q)
        sampled_hips.append(rig.pose.bones[HIPS_BONE].location.copy())

    new_act = bpy.data.actions.new(name=clip_name)
    rig.animation_data.action = new_act
    for k in range(n_steps + 1):
        for b in bones:
            pb = rig.pose.bones[b]
            pb.rotation_mode = "QUATERNION"
            pb.rotation_quaternion = sampled_rot[b][k]
            pb.keyframe_insert("rotation_quaternion", frame=k, group=b)
        pb_h = rig.pose.bones[HIPS_BONE]
        pb_h.location = sampled_hips[k]
        pb_h.keyframe_insert("location", frame=k, group=HIPS_BONE)

    new_slot = getattr(rig.animation_data, "action_slot", None)
    rig.animation_data.action = None
    if src_act.users == 0:
        bpy.data.actions.remove(src_act, do_unlink=True)
    return new_act, new_slot, n_steps


def _blend_loop_seam(rig: bpy.types.Object, act: bpy.types.Action, slot: Any, blend_frames: int = 4) -> float:
    """平滑收尾關鍵影格使循環末幀完全閉合至首幀（誤差 <= 0.1°）。"""
    f0, f1 = int(act.frame_range[0]), int(act.frame_range[1])
    span = f1 - f0
    if span <= blend_frames:
        return 0.0
    rig.animation_data.action = act
    if slot is not None:
        rig.animation_data.action_slot = slot
    bones = [pb.name for pb in rig.pose.bones if pb.name.startswith("mixamorig:")]

    bpy.context.scene.frame_set(f0)
    q0 = {b: rig.pose.bones[b].rotation_quaternion.copy().normalized() for b in bones}
    h0 = rig.pose.bones[HIPS_BONE].location.copy()

    bpy.context.scene.frame_set(f1)
    q1 = {b: rig.pose.bones[b].rotation_quaternion.copy().normalized() for b in bones}
    h1 = rig.pose.bones[HIPS_BONE].location.copy()

    # 逐骨平滑收斂至 q0 與 h0
    for k in range(1, blend_frames + 1):
        f = f1 - blend_frames + k
        w = k / float(blend_frames)
        w = w * w * (3.0 - 2.0 * w)
        bpy.context.scene.frame_set(f)
        for b in bones:
            cur = rig.pose.bones[b].rotation_quaternion.copy().normalized()
            tgt = q0[b].copy()
            if cur.dot(tgt) < 0.0:
                tgt.negate()
            blended = cur.slerp(tgt, w)
            rig.pose.bones[b].rotation_quaternion = blended
            rig.pose.bones[b].keyframe_insert("rotation_quaternion", frame=f, group=b)
        cur_h = rig.pose.bones[HIPS_BONE].location.copy()
        rig.pose.bones[HIPS_BONE].location = cur_h.lerp(h0, w)
        rig.pose.bones[HIPS_BONE].keyframe_insert("location", frame=f, group=HIPS_BONE)

    # 實測最終首尾誤差
    bpy.context.scene.frame_set(f0)
    qa = {b: rig.pose.bones[b].rotation_quaternion.copy().normalized() for b in bones}
    bpy.context.scene.frame_set(f1)
    max_deg = 0.0
    for b in bones:
        qb = rig.pose.bones[b].rotation_quaternion.copy().normalized()
        dot = min(1.0, abs(float(qa[b].dot(qb))))
        max_deg = max(max_deg, math.degrees(2.0 * math.acos(dot)))
    return round(max_deg, 4)


def _measure_hips_motion(rig: bpy.types.Object, act: bpy.types.Action, slot: Any) -> dict[str, float]:
    """量測移動軌跡步長 stride_m 與偏移角 travel_yaw_deg（移除水平根位移前執行）。"""
    rig.animation_data.action = act
    if slot is not None:
        rig.animation_data.action_slot = slot
    f0, f1 = int(act.frame_range[0]), int(act.frame_range[1])
    bpy.context.scene.frame_set(f0)
    p0 = rig.matrix_world @ rig.pose.bones[HIPS_BONE].head
    bpy.context.scene.frame_set(f1)
    p1 = rig.matrix_world @ rig.pose.bones[HIPS_BONE].head
    d = p1 - p0
    stride_m = math.hypot(float(d.x), float(d.y))
    # 正前方為 -Y，因此前進偏角為 atan2(dx, -dy)
    yaw_deg = abs(math.degrees(math.atan2(float(d.x), -float(d.y)))) if stride_m > 0.05 else 0.0
    return {"stride_m": round(stride_m, 4), "travel_yaw_deg": round(yaw_deg, 2)}


def _detect_attack_peak_frame(rig: bpy.types.Object, act: bpy.types.Action, slot: Any) -> int:
    """偵測攻擊動作的峰值命中幀（取右手最前伸 -Y 與揮動速度綜合高峰）。"""
    rig.animation_data.action = act
    if slot is not None:
        rig.animation_data.action_slot = slot
    f0, f1 = int(act.frame_range[0]), int(act.frame_range[1])
    mw = rig.matrix_world
    pts: list[Vector] = []
    for f in range(f0, f1 + 1):
        bpy.context.scene.frame_set(f)
        pts.append(mw @ rig.pose.bones["mixamorig:RightHand"].head)
    # 排除前 20% 蓄力與後 20% 收招，找最前伸（-Y 最大）且速度快的位置
    lo = f0 + int((f1 - f0) * 0.22)
    hi = f0 + int((f1 - f0) * 0.80)
    best_f = (f0 + f1) // 2
    best_score = -1e9
    for f in range(lo, hi + 1):
        idx = f - f0
        p = pts[idx]
        spd = (pts[min(idx + 1, len(pts) - 1)] - pts[max(idx - 1, 0)]).length
        score = -float(p.y) + 0.6 * float(spd)
        if score > best_score:
            best_score = score
            best_f = f
    return best_f


def _hips_local_z_unit(rig: bpy.types.Object) -> Vector:
    """回傳在 Hips 局部 location 空間中，讓世界座標上升 +1.0 公尺所需的位移向量（已內含 rig.scale=0.01）。"""
    hips_b = rig.pose.bones[HIPS_BONE]
    # rig.matrix_world.to_3x3() 已包含 0.01 縮放，取逆即把世界公尺直接轉成骨盆公分局部量
    m_local = rig.matrix_world.to_3x3() @ hips_b.bone.matrix_local.to_3x3()
    return m_local.inverted() @ Vector((0.0, 0.0, 1.0))


def _ground_standing_feet(
    rig: bpy.types.Object, mesh_obj: bpy.types.Object, act: bpy.types.Action, slot: Any
) -> dict[str, float]:
    """站立／移動／攻擊動作的常數 Z 校正：使整段動作腳底貼齊 Z=0（不懸浮、不陷地）。"""
    rig.animation_data.action = act
    if slot is not None:
        rig.animation_data.action_slot = slot
    f0, f1 = int(act.frame_range[0]), int(act.frame_range[1])
    z_vec = _hips_local_z_unit(rig)
    min_zs: list[float] = []
    for f in range(f0, f1 + 1):
        bpy.context.scene.frame_set(f)
        min_zs.append(float(psk.evaluated_co(mesh_obj)[:, 2].min()))
    # 取第 10 百分位最低點貼齊 Z=0（讓著地支撐腳剛好踩實地面）
    foot_z = float(np.percentile(min_zs, 10))
    dz = -foot_z
    for f in range(f0, f1 + 1):
        bpy.context.scene.frame_set(f)
        pb = rig.pose.bones[HIPS_BONE]
        pb.location = pb.location + z_vec * dz
        pb.keyframe_insert("location", frame=f, group=HIPS_BONE)
    bpy.context.scene.frame_set(f0)
    z_after = float(psk.evaluated_co(mesh_obj)[:, 2].min())
    return {"foot_z_before_m": round(foot_z, 4), "offset_m": round(dz, 4), "frame0_min_z_after_m": round(z_after, 4)}


def _apply_death_ground_snap(
    rig: bpy.types.Object, mesh_obj: bpy.types.Object, act: bpy.types.Action, slot: Any
) -> dict[str, Any]:
    """RULE_MOB_DEATH_GROUND_SNAP：量測死亡各幀最低點，平滑補齊 Z 偏移使末幀貼齊 Z=0 ±0.02m 且不穿地。"""
    rig.animation_data.action = act
    if slot is not None:
        rig.animation_data.action_slot = slot
    f0, f1 = int(act.frame_range[0]), int(act.frame_range[1])

    z_world_in_local = _hips_local_z_unit(rig)

    min_zs_before: list[float] = []
    for f in range(f0, f1 + 1):
        bpy.context.scene.frame_set(f)
        co = psk.evaluated_co(mesh_obj)
        min_zs_before.append(float(co[:, 2].min()))

    final_before = min_zs_before[-1]
    span = max(f1 - f0, 1)

    # 先將倒地後半程過渡到末幀剛好貼地，再抬升任何穿破地面的影格
    dz_per_frame: list[float] = []
    for idx, mz in enumerate(min_zs_before):
        t = idx / float(span)
        s = min(max((t - 0.30) / 0.70, 0.0), 1.0)
        s = s * s * (3.0 - 2.0 * s)
        dz = -final_before * s
        if mz + dz < -0.005:
            dz = -mz
        dz_per_frame.append(dz)

    for idx, dz in enumerate(dz_per_frame):
        f = f0 + idx
        bpy.context.scene.frame_set(f)
        pb = rig.pose.bones[HIPS_BONE]
        pb.location = pb.location + z_world_in_local * dz
        pb.keyframe_insert("location", frame=f, group=HIPS_BONE)

    bpy.context.scene.frame_set(f1)
    co_after = psk.evaluated_co(mesh_obj)
    final_after = float(co_after[:, 2].min())
    min_all_after = 999.0
    for f in range(f0, f1 + 1, 2):
        bpy.context.scene.frame_set(f)
        min_all_after = min(min_all_after, float(psk.evaluated_co(mesh_obj)[:, 2].min()))

    return {
        "final_min_z_before_m": round(final_before, 4),
        "final_min_z_after_m": round(final_after, 4),
        "worst_floor_clip_after_m": round(min_all_after, 4),
    }


def _max_angular_step_deg(rig: bpy.types.Object, act: bpy.types.Action, slot: Any) -> float:
    rig.animation_data.action = act
    if slot is not None:
        rig.animation_data.action_slot = slot
    f0, f1 = int(act.frame_range[0]), int(act.frame_range[1])
    key_bones = [
        b
        for b in (
            "mixamorig:Hips",
            "mixamorig:Spine1",
            "mixamorig:LeftArm",
            "mixamorig:RightArm",
            "mixamorig:LeftUpLeg",
            "mixamorig:RightUpLeg",
        )
        if b in rig.pose.bones
    ]
    prev: dict[str, Quaternion] = {}
    worst = 0.0
    for f in range(f0, f1 + 1):
        bpy.context.scene.frame_set(f)
        for b in key_bones:
            q = rig.pose.bones[b].rotation_quaternion.copy().normalized()
            if b in prev:
                dot = min(1.0, abs(float(q.dot(prev[b]))))
                worst = max(worst, math.degrees(2.0 * math.acos(dot)))
            prev[b] = q
    return round(worst, 2)


def _compose_grid(tiles: list[pathlib.Path], dest: pathlib.Path, cols: int) -> None:
    if not tiles:
        return
    imgs = [rr._load_rgba(p) for p in tiles]
    th, tw = imgs[0].shape[:2]
    rows = (len(imgs) + cols - 1) // cols
    canvas = np.full((rows * th, cols * tw, 4), (0.14, 0.14, 0.16, 1.0), dtype=np.float32)
    for idx, im in enumerate(imgs):
        r, c = divmod(idx, cols)
        canvas[r * th : (r + 1) * th, c * tw : (c + 1) * tw] = im
    rr._save_rgba(canvas, dest)


def _telegraph_curve(u: float, ease_power: float = 1.8) -> float:
    """頭目前搖蓄力停頓單調曲線：快舉蓄力 → 中後段張力停頓讓紅圈填滿 → 末段爆發揮擊。"""
    u = min(max(u, 0.0), 1.0)
    # 以分段三次 Hermite 曲線構成嚴格單調映射：(0,0)->(0.35,0.56)->(0.80,0.72)->(1,1)
    # ease_power 越大，中段蓄力停頓越明顯
    hold = min(max((ease_power - 1.0) / 1.5, 0.0), 1.0)
    y1 = 0.35 + 0.21 * hold
    y2 = 0.80 - 0.08 * hold
    pts = ((0.0, 0.0), (0.35, y1), (0.80, y2), (1.0, 1.0))
    for i in range(len(pts) - 1):
        x0, v0 = pts[i]
        x1, v1 = pts[i + 1]
        if u <= x1 or i == len(pts) - 2:
            t = (u - x0) / max(x1 - x0, 1e-6)
            s = t * t * (3.0 - 2.0 * t)
            # 與線性混合確保端點斜率平順不卡頓
            return v0 + (v1 - v0) * (0.35 * t + 0.65 * s)
    return 1.0


def _remap_boss_telegraph_windup(
    rig: bpy.types.Object,
    src_act: bpy.types.Action,
    src_slot: Any,
    clip_name: str,
    peak_frame: int,
    target_fps: int,
    target_windup_s: float,
    ease_power: float = 1.8,
) -> tuple[bpy.types.Action, Any, int, int]:
    """RULE_BOSS_TELEGRAPH_CURVE_REMAP：重映射前搖蓄力停頓曲線，使峰值命中幀精準對齊 target_windup_s。"""
    f0, f1 = int(src_act.frame_range[0]), int(src_act.frame_range[1])
    peak_src = min(max(peak_frame, f0 + 2), f1 - 2)
    new_peak = max(3, int(round(target_windup_s * target_fps)))
    tail_len = max(4, f1 - peak_src)
    new_total = new_peak + tail_len

    rig.animation_data.action = src_act
    if src_slot is not None:
        rig.animation_data.action_slot = src_slot

    bones = [pb.name for pb in rig.pose.bones if pb.name.startswith("mixamorig:")]
    sampled_rot: dict[str, list[Quaternion]] = {b: [] for b in bones}
    sampled_hips: list[Vector] = []

    for k in range(new_total + 1):
        if k <= new_peak:
            u = k / float(new_peak)
            src_f = f0 + _telegraph_curve(u, ease_power) * (peak_src - f0)
        else:
            u_tail = (k - new_peak) / float(tail_len)
            src_f = peak_src + u_tail * (f1 - peak_src)
        f_int = int(math.floor(src_f))
        sub = src_f - f_int
        bpy.context.scene.frame_set(f_int, subframe=sub)
        for b in bones:
            q = rig.pose.bones[b].rotation_quaternion.copy().normalized()
            if sampled_rot[b] and q.dot(sampled_rot[b][-1]) < 0.0:
                q.negate()
            sampled_rot[b].append(q)
        sampled_hips.append(rig.pose.bones[HIPS_BONE].location.copy())

    old_name = src_act.name
    src_act.name = f"{old_name}_pre_remap"
    new_act = bpy.data.actions.new(name=clip_name)
    rig.animation_data.action = new_act
    for k in range(new_total + 1):
        for b in bones:
            pb = rig.pose.bones[b]
            pb.rotation_mode = "QUATERNION"
            pb.rotation_quaternion = sampled_rot[b][k]
            pb.keyframe_insert("rotation_quaternion", frame=k, group=b)
        pb_h = rig.pose.bones[HIPS_BONE]
        pb_h.location = sampled_hips[k]
        pb_h.keyframe_insert("location", frame=k, group=HIPS_BONE)

    new_slot = getattr(rig.animation_data, "action_slot", None)
    rig.animation_data.action = None
    if src_act.users == 0:
        bpy.data.actions.remove(src_act, do_unlink=True)
    return new_act, new_slot, new_total, new_peak


def render_anim_contact_sheet(
    rig: bpy.types.Object,
    lod0: bpy.types.Object,
    horde: bpy.types.Object | None,
    clips_info: dict[str, dict[str, Any]],
    actions: dict[str, tuple[bpy.types.Action, Any]],
    out_dir: pathlib.Path,
    height_m: float = 1.7,
) -> pathlib.Path:
    """輸出動作關鍵幀接觸表（支援小怪 4 動作與頭目多招式，含地面參考板檢視貼地與肢體變形）。"""
    out_dir.mkdir(parents=True, exist_ok=True)
    if horde is not None:
        horde.hide_render = True
        horde.hide_viewport = True
    lod0.hide_render = False
    lod0.hide_viewport = False

    # 加入 Z=0 半灰參考地面以便肉眼檢查腳底與死亡貼地
    bpy.ops.mesh.primitive_plane_add(size=max(5.0, height_m * 3.5), location=(0.0, 0.0, 0.0))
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
    scene.render.resolution_x = 480
    scene.render.resolution_y = 480
    scene.render.film_transparent = False
    scene.render.image_settings.file_format = "PNG"

    sun_d = bpy.data.lights.new("_anim_sun", type="SUN")
    sun_d.energy = 2.6
    sun_o = bpy.data.objects.new("_anim_sun", sun_d)
    sun_o.rotation_euler = (math.radians(48.0), 0.0, math.radians(-35.0))
    scene.collection.objects.link(sun_o)

    shots_spec: list[tuple[str, float | None, float, float]] = [
        ("idle", 0.30, 35.0, 12.0),
        ("move", 0.00, 65.0, 10.0),
        ("move", 0.25, 65.0, 10.0),
        ("move", 0.50, 65.0, 10.0),
        ("move", 0.75, 65.0, 10.0),
    ]
    atk_names = [k for k in actions if k == "attack" or k.startswith("attack_")]
    for aname in atk_names:
        shots_spec.append((aname, None, 40.0, 12.0))
    shots_spec.extend([
        ("death", 0.50, 75.0, 12.0),
        ("death", 1.00, 75.0, 14.0),
    ])

    tiles: list[pathlib.Path] = []
    for cname, ratio, yaw, pitch in shots_spec:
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
        # 死亡末幀自動以實際網格中心對焦，確保整具屍體與地面接觸線清楚入鏡
        if cname == "death":
            co_f = psk.evaluated_co(lod0)
            c_mid = 0.5 * (co_f.min(0) + co_f.max(0))
            center = Vector((float(c_mid[0]), float(c_mid[1]), max(float(c_mid[2]), 0.30)))
            ortho_sz = max(2.6, height_m * 1.48)
        else:
            center = Vector((0.0, 0.0, height_m * 0.50))
            ortho_sz = max(2.2, height_m * 1.30)
        yr, pr_rad = math.radians(yaw), math.radians(pitch)
        direction = Vector((math.sin(yr) * math.cos(pr_rad), -math.cos(yr) * math.cos(pr_rad), math.sin(pr_rad)))
        rr.make_camera(scene, center, direction, ortho_sz)
        out_p = out_dir / f"{cname}_{frame:03d}.png"
        rr.render(scene, out_p)
        tiles.append(out_p)

    grid_path = out_dir / "_anim_contact_sheet.png"
    _compose_grid(tiles, grid_path, cols=4)

    for o in list(bpy.data.objects):
        if o.type in ("CAMERA", "LIGHT") or o.name == "_qa_floor":
            bpy.data.objects.remove(o, do_unlink=True)
    bpy.data.lights.remove(sun_d, do_unlink=True)
    scene.world = old_world
    scene.render.engine = old_engine
    rig.animation_data.action = None
    for pb in rig.pose.bones:
        pb.matrix_basis.identity()
    if horde is not None:
        horde.hide_render = False
        horde.hide_viewport = False
    return grid_path


def main() -> int:
    argv = sys.argv[sys.argv.index("--") + 1 :]
    recipe_path = pathlib.Path(argv[0]).resolve()
    art_override = argv[argv.index("--art-source") + 1] if "--art-source" in argv else None

    loaded = pr.load_recipe(recipe_path, art_source_override=art_override)
    rec = loaded["recipe"]
    work = pathlib.Path(loaded["meta"]["work_dir"])
    lod_blend = work / "lod" / f"{rec['id']}_lod.blend"
    anim_dir = work / "anim"
    anim_dir.mkdir(parents=True, exist_ok=True)

    mid = rec["id"]
    prof = rec["profile"]
    height_m = float(prof["height_m"])
    is_boss = bool(prof.get("is_boss", False))
    skel_cfg = rec["skeleton"]
    anim_cfg = rec["animations"]
    target_fps = int(anim_cfg.get("fps", 24))
    clips_cfg: dict[str, Any] = anim_cfg["clips"]

    if not is_boss:
        bad = [k for k in clips_cfg if k.lower() in FORBIDDEN_CLIPS]
        if bad:
            raise ValueError(f"一般小怪禁止獨立受擊動畫：{bad}")
        for req in ("idle", "move", "attack", "death"):
            if req not in clips_cfg:
                raise ValueError(f"一般小怪缺少必要動作片段：{req}")

    t0 = time.time()
    bpy.ops.wm.open_mainfile(filepath=str(lod_blend))
    lod0 = bpy.data.objects[f"{mid}_lod0"]
    horde = bpy.data.objects.get(f"{mid}_horde")
    # 移除高模避免綁骨檔肥大
    keep_objs = {lod0} | ({horde} if horde is not None else set())
    for o in list(bpy.data.objects):
        if o not in keep_objs:
            bpy.data.objects.remove(o, do_unlink=True)

    donor_fbx = pathlib.Path(skel_cfg["donor_fbx"]).resolve()
    has_backpack = bool(skel_cfg.get("has_backpack", False))
    body_height_ratio = float(skel_cfg.get("body_height_ratio", 1.0))
    torso_width_scale = float(skel_cfg.get("torso_width_scale", 1.0))
    arm_pose = str(skel_cfg.get("arm_pose", "auto"))
    log(
        f"載入骨架範本：{donor_fbx.name}（has_backpack={has_backpack}，"
        f"body_height_ratio={body_height_ratio}，torso_width_scale={torso_width_scale}，arm_pose={arm_pose}）"
    )
    rig = _import_donor_armature(donor_fbx)
    lm_report = fit_mixamo_skeleton_to_mesh(
        rig,
        lod0,
        height_m,
        has_backpack=has_backpack,
        body_height_ratio=body_height_ratio,
        torso_width_scale=torso_width_scale,
        arm_pose=arm_pose,
    )
    log(f"骨架已自動適配至 {mid}（骨數={len(rig.data.bones)}，scale={tuple(round(x, 4) for x in rig.scale)}）")

    crotch_split_ratio = float(skel_cfg.get("crotch_split_ratio", 0.44))
    backpack_y_min = (float(lm_report["spine2"][1]) + 0.085 * height_m) if has_backpack else None
    skin_report = skin_lod0_and_horde(
        rig,
        lod0,
        horde,
        height_m,
        max_inf=int(skel_cfg.get("max_influences", 4)),
        min_w=float(skel_cfg.get("clean_min_weight", 0.01)),
        backpack_y_min=backpack_y_min,
        torso_width_scale=torso_width_scale,
        crotch_split_ratio=crotch_split_ratio,
        arm_pose=arm_pose,
    )
    log(f"蒙皮完成：LOD0={skin_report['lod0']}，Horde={skin_report['horde']}")

    if rig.animation_data is None:
        rig.animation_data_create()
    bpy.context.scene.render.fps = target_fps

    clips_report: dict[str, dict[str, Any]] = {}
    built_actions: dict[str, tuple[bpy.types.Action, Any]] = {}

    for cname, cspec in clips_cfg.items():
        cpath = pathlib.Path(cspec["path"]).resolve()
        act_raw, slot_raw, retarget_info = ra.import_retargeted_action(cpath, rig, f"{cname}_raw")
        src_fps = 30.0
        max_sf = cspec.get("max_src_frames")
        act, slot, n_steps = _resample_action_to_fps(
            rig,
            act_raw,
            slot_raw,
            cname,
            src_fps,
            float(target_fps),
            max_src_frames=int(max_sf) if max_sf is not None else None,
        )
        rig.animation_data.action = act
        if slot is not None:
            rig.animation_data.action_slot = slot

        entry: dict[str, Any] = {
            "source": cpath.name,
            "loop": bool(cspec.get("loop", False)),
            "fps": target_fps,
            "frames": [0, n_steps],
            "retarget": retarget_info,
        }
        motion = _measure_hips_motion(rig, act, slot)
        entry.update(motion)

        if bool(cspec.get("strip_root_xy", True)):
            entry["strip_root"] = pe.strip_root(rig, act, slot)

        if bool(cspec.get("ground_snap", False)):
            entry["ground_snap"] = _apply_death_ground_snap(rig, lod0, act, slot)
        else:
            entry["ground_feet"] = _ground_standing_feet(rig, lod0, act, slot)

        if entry["loop"]:
            entry["loop_seam_deg"] = _blend_loop_seam(rig, act, slot, blend_frames=4)

        is_atk_clip = cname == "attack" or cname.startswith("attack_")
        if is_atk_clip:
            peak_f = _detect_attack_peak_frame(rig, act, slot)
            telegraph_s = cspec.get("telegraph_windup_s")
            if telegraph_s is not None and float(telegraph_s) > 0.0:
                ease_p = float(cspec.get("windup_hold_ease_power", 1.8))
                act, slot, n_steps, peak_f = _remap_boss_telegraph_windup(
                    rig, act, slot, cname, peak_f, target_fps, float(telegraph_s), ease_power=ease_p
                )
                rig.animation_data.action = act
                if slot is not None:
                    rig.animation_data.action_slot = slot
                entry["frames"] = [0, n_steps]
                entry["target_windup_s"] = round(float(telegraph_s), 4)
            dur_s = n_steps / float(target_fps)
            peak_t = peak_f / float(target_fps)
            entry["attack_peak_frame"] = peak_f
            entry["attack_peak_ratio"] = round(peak_f / max(n_steps, 1), 3)
            entry["attack_peak_time_s"] = round(peak_t, 4)
            entry["duration_s"] = round(dur_s, 4)
            if is_boss:
                hitbox_window = float(cspec.get("hitbox_window_s", 0.25))
                entry["windup_events"] = {
                    "on_attack_windup": 0.0,
                    "on_hitbox_enable": round(peak_t, 4),
                    "on_hitbox_disable": round(min(dur_s, peak_t + hitbox_window), 4),
                }
        else:
            entry["duration_s"] = round(n_steps / float(target_fps), 4)

        entry["max_angular_step_deg"] = _max_angular_step_deg(rig, act, slot)
        entry["anatomy"] = ra.check_anatomy(rig, act, stride=2)

        clips_report[cname] = entry
        built_actions[cname] = (act, slot)

        # 存入 NLA Track
        rig.animation_data.action = None
        track = rig.animation_data.nla_tracks.new()
        track.name = cname
        strip = track.strips.new(cname, 0, act)
        if slot is not None and hasattr(strip, "action_slot"):
            strip.action_slot = slot
        track.mute = False
        log(f"動作 {cname}: {n_steps + 1}f @{target_fps}fps, stride={entry['stride_m']}m, yaw={entry['travel_yaw_deg']}°, step_max={entry['max_angular_step_deg']}°")

    # 渲染動作接觸表供視覺審核
    contact_sheet = render_anim_contact_sheet(
        rig, lod0, horde, clips_report, built_actions, anim_dir / "preview", height_m=height_m
    )

    for pb in rig.pose.bones:
        pb.matrix_basis.identity()
    bpy.context.scene.frame_set(0)
    nm.pack_all_images()

    out_blend = anim_dir / f"{mid}_rigged.blend"
    bpy.ops.wm.save_as_mainfile(filepath=str(out_blend))

    report = {
        "id": mid,
        "seconds": round(time.time() - t0, 1),
        "skeleton": {
            "bones": len(rig.data.bones),
            "scale": [round(float(x), 4) for x in rig.scale],
            "landmarks": lm_report,
        },
        "skin": skin_report,
        "clips": clips_report,
        "blend": str(out_blend),
        "contact_sheet": str(contact_sheet),
    }
    report_path = anim_dir / f"{mid}_anim_report.json"
    report_path.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    log(f"完成：{out_blend}（{report['seconds']}s）")
    return 0


if __name__ == "__main__":
    sys.exit(main())
