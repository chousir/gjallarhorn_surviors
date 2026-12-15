"""飛禽／有翼怪物（渡鴉、鷹身女妖、飛龍等）自動綁骨、解剖防污染蒙皮與生物力學 4 動作產生器。

用法：
    blender --background --factory-startup --python tools/blender/monster_winged_rig_anim.py -- <recipes/monsters/mob_xxx.json> [--art-source <dir>]

設計原則（對齊 Core_Monster_Pipeline.md §3.1 與 Godot_Monster_QA.json）：
1. 零額外 AI 綁骨積分：依正規化飛禽展翼網格（正面 -Y、左翼 +X、右翼 -X、上 +Z）自動量測
   胸骨、頸頭喙、雙翼四段（肩／上臂／前臂／初級飛羽）、尾扇與雙爪，建立對稱 19 骨飛禽骨架（scale=1.0）。
2. 所有關節皆為純旋轉（非根骨 0 Location/Scale 曲線、ik_stretch=0.0），外翼採 65° 相位滯後與上拍折腕，
   重現真實鳥類下拍展翼推力與上拍折翼切風的空氣力學節奏。
3. 飛行類（winged）待機／飛行／俯衝攻擊豁免貼地並維持於 hover_z_m 懸空高度；死亡則由空中失速墜落並
   嚴格貼齊地面 Z=0（±0.02m），與 bake_vat.py、check_monster.py 完全相容。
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
from mathutils import Quaternion, Vector  # noqa: E402
from mathutils.bvhtree import BVHTree  # noqa: E402
from mathutils.interpolate import poly_3d_calc  # noqa: E402
from mathutils.kdtree import KDTree  # noqa: E402

BLENDER_DIR = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(BLENDER_DIR))
sys.path.insert(0, str(BLENDER_DIR.parent / "pipeline"))

import normalize as nm  # noqa: E402
import pilot_skin as psk  # noqa: E402
import recipe as pr  # noqa: E402
import review_render as rr  # noqa: E402

ROOT_BONE = "Thorax"
FORBIDDEN_CLIPS = {"hit", "hit_react", "hurt"}


def log(msg: str) -> None:
    print(f"[monster_winged {time.strftime('%H:%M:%S')}] {msg}", flush=True)


def _select_only(objs: list[bpy.types.Object], active: bpy.types.Object) -> None:
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.hide_viewport = False
        o.hide_render = False
        o.hide_set(False)
        o.select_set(True)
    bpy.context.view_layer.objects.active = active


def _smoothstep(edge0: float, edge1: float, x: float) -> float:
    if edge1 <= edge0:
        return 1.0 if x >= edge1 else 0.0
    t = max(0.0, min(1.0, (x - edge0) / (edge1 - edge0)))
    return t * t * (3.0 - 2.0 * t)


def _bell(t: float, a: float, peak: float, b: float) -> float:
    if t <= a or t >= b:
        return 0.0
    if t <= peak:
        return _smoothstep(a, peak, t)
    return 1.0 - _smoothstep(peak, b, t)


def _ensure_min_len(head: np.ndarray, tail: np.ndarray, fallback_dir: np.ndarray, min_len: float) -> np.ndarray:
    d = tail - head
    ln = float(np.linalg.norm(d))
    if ln < min_len:
        n = fallback_dir / max(float(np.linalg.norm(fallback_dir)), 1e-6)
        return head + n * min_len
    return tail


def _band_median(v: np.ndarray, mask: np.ndarray, fallback: np.ndarray) -> np.ndarray:
    pts = v[mask]
    if len(pts) < 4:
        return fallback.copy()
    return np.median(pts, axis=0)


def _extract_winged_landmarks(obj: bpy.types.Object, height_m: float) -> dict[str, Any]:
    """從正規化展翼飛禽網格（正面 -Y、左翼 +X、右翼 -X、上 +Z）量測胸軀、雙翼、頸頭、尾扇與雙爪地標。"""
    v = nm.verts(obj)
    H = max(height_m, 0.2)
    x_min, x_max = float(v[:, 0].min()), float(v[:, 0].max())
    y_min, y_max = float(v[:, 1].min()), float(v[:, 1].max())
    z_min, z_max = float(v[:, 2].min()), float(v[:, 2].max())
    wingspan = max(x_max - x_min, H * 1.1)
    half_span = 0.5 * wingspan
    body_len = max(y_max - y_min, H * 0.8)

    # 中軸軀幹切片（排除遠端雙翼）
    core_w = max(0.14 * half_span, 0.09 * H)
    torso = v[np.abs(v[:, 0]) <= core_w]
    if len(torso) < 20:
        torso = v

    # 胸軀中段（排除最前端喙尖與最後端尾羽與最底部腳爪）
    t_mid = torso[(torso[:, 1] > y_min + 0.20 * body_len) & (torso[:, 1] < y_min + 0.62 * body_len)]
    if len(t_mid) < 12:
        t_mid = torso
    z_belly = float(np.percentile(t_mid[:, 2], 18))
    z_back = float(np.percentile(t_mid[:, 2], 88))
    z_thorax = 0.5 * (z_belly + z_back)
    y_thorax = float(np.median(t_mid[:, 1]))

    # 頸與頭喙（最前方 -Y 區）
    y_neck = y_min + 0.24 * body_len
    y_head = y_min + 0.13 * body_len
    neck_pt = _band_median(torso, np.abs(torso[:, 1] - y_neck) <= 0.06 * body_len, np.array([0.0, y_neck, z_thorax + 0.08 * H]))
    head_pt = _band_median(torso, np.abs(torso[:, 1] - y_head) <= 0.06 * body_len, np.array([0.0, y_head, z_thorax + 0.12 * H]))
    beak_pts = torso[torso[:, 1] <= y_min + 0.06 * body_len]
    beak_z = float(np.median(beak_pts[:, 2])) if len(beak_pts) >= 3 else float(head_pt[2]) - 0.02 * H

    # 尾扇（最後方 +Y 區）
    y_tail_base = y_min + 0.58 * body_len
    y_tail_mid = y_min + 0.78 * body_len
    tail_base_pt = _band_median(
        torso, np.abs(torso[:, 1] - y_tail_base) <= 0.07 * body_len, np.array([0.0, y_tail_base, z_thorax - 0.05 * H])
    )
    tail_mid_pt = _band_median(
        torso, np.abs(torso[:, 1] - y_tail_mid) <= 0.08 * body_len, np.array([0.0, y_tail_mid, z_thorax - 0.10 * H])
    )
    tail_tip_pts = torso[torso[:, 1] >= y_max - 0.08 * body_len]
    tail_tip_z = float(np.median(tail_tip_pts[:, 2])) if len(tail_tip_pts) >= 3 else float(tail_mid_pt[2]) - 0.04 * H

    lm: dict[str, np.ndarray] = {
        "thorax": np.array([0.0, y_thorax, z_thorax], dtype=np.float32),
        "neck": np.array([0.0, float(neck_pt[1]), float(neck_pt[2])], dtype=np.float32),
        "head": np.array([0.0, float(head_pt[1]), float(head_pt[2])], dtype=np.float32),
        "beak": np.array([0.0, y_min, beak_z], dtype=np.float32),
        "tail_base": np.array([0.0, float(tail_base_pt[1]), float(tail_base_pt[2])], dtype=np.float32),
        "tail_mid": np.array([0.0, float(tail_mid_pt[1]), float(tail_mid_pt[2])], dtype=np.float32),
        "tail_tip": np.array([0.0, y_max, tail_tip_z], dtype=np.float32),
    }

    # 雙翼四段（對稱量測後左右鏡像確保完美對稱）
    wing_ratios = (0.14, 0.36, 0.64, 0.96)
    wing_pts_sym: list[np.ndarray] = []
    for r in wing_ratios:
        ax = r * half_span
        band = v[np.abs(np.abs(v[:, 0]) - ax) <= 0.055 * half_span]
        if len(band) >= 6:
            # 沿前緣偏上（翼骨所在位置：前 32% Y 與高 60% Z）
            wy = float(np.percentile(band[:, 1], 32))
            wz = float(np.percentile(band[:, 2], 60))
        else:
            wy = y_thorax + 0.05 * body_len
            wz = z_thorax + 0.10 * H
        wing_pts_sym.append(np.array([ax, wy, wz], dtype=np.float32))

    # 雙爪（中軸下腹下方）
    low_pts = torso[torso[:, 2] <= z_min + 0.28 * H]
    if len(low_pts) >= 8:
        leg_x = max(float(np.percentile(np.abs(low_pts[:, 0]), 70)), 0.045 * H)
        leg_y = float(np.median(low_pts[:, 1]))
    else:
        leg_x = 0.065 * H
        leg_y = y_thorax + 0.06 * body_len
    leg_x = min(leg_x, 0.14 * H)

    for side, s in (("L", 1.0), ("R", -1.0)):
        lm[f"wing_sh_{side}"] = np.array([s * wing_pts_sym[0][0], wing_pts_sym[0][1], wing_pts_sym[0][2]], dtype=np.float32)
        lm[f"wing_el_{side}"] = np.array([s * wing_pts_sym[1][0], wing_pts_sym[1][1], wing_pts_sym[1][2]], dtype=np.float32)
        lm[f"wing_wr_{side}"] = np.array([s * wing_pts_sym[2][0], wing_pts_sym[2][1], wing_pts_sym[2][2]], dtype=np.float32)
        lm[f"wing_tip_{side}"] = np.array([s * wing_pts_sym[3][0], wing_pts_sym[3][1], wing_pts_sym[3][2]], dtype=np.float32)

        lm[f"leg_hip_{side}"] = np.array([s * leg_x, leg_y, max(z_belly, z_min + 0.24 * H)], dtype=np.float32)
        lm[f"leg_ankle_{side}"] = np.array([s * leg_x, leg_y + 0.01 * H, z_min + 0.11 * H], dtype=np.float32)
        lm[f"leg_claw_{side}"] = np.array([s * leg_x, leg_y - 0.03 * H, z_min + 0.01 * H], dtype=np.float32)

    meta = {
        "wingspan_m": round(wingspan, 4),
        "half_span_m": round(half_span, 4),
        "body_len_m": round(body_len, 4),
        "core_half_w_m": round(core_w, 4),
        "y_thorax": round(y_thorax, 4),
        "y_neck": round(float(lm["neck"][1]), 4),
        "y_tail_base": round(float(lm["tail_base"][1]), 4),
        "z_belly": round(z_belly, 4),
        "z_thorax": round(z_thorax, 4),
        "z_min": round(z_min, 4),
        "z_max": round(z_max, 4),
    }
    return {"points": lm, "meta": meta}


def build_winged_armature(lm_bundle: dict[str, Any]) -> bpy.types.Object:
    """建立對稱 19 骨飛禽骨架（Thorax / Neck / Head / TailBase / TailFan / 2×Wing(4) / 2×Leg(2)）。"""
    p = lm_bundle["points"]
    arm_data = bpy.data.armatures.new("rig")
    rig = bpy.data.objects.new("rig", arm_data)
    bpy.context.scene.collection.objects.link(rig)
    _select_only([rig], rig)
    bpy.ops.object.mode_set(mode="EDIT")

    created: dict[str, bpy.types.EditBone] = {}

    def add_bone(
        name: str,
        head: np.ndarray,
        tail: np.ndarray,
        parent_name: str | None,
        connect: bool,
        fb_dir: tuple[float, float, float],
    ) -> bpy.types.EditBone:
        eb = arm_data.edit_bones.new(name)
        t_fixed = _ensure_min_len(head, tail, np.array(fb_dir, dtype=np.float32), 0.035)
        eb.head = Vector(head.tolist())
        eb.tail = Vector(t_fixed.tolist())
        if parent_name is not None:
            eb.parent = created[parent_name]
            eb.use_connect = connect
        created[name] = eb
        return eb

    add_bone("Thorax", p["thorax"], p["neck"], None, False, (0.0, -1.0, 0.0))
    add_bone("Neck", p["neck"], p["head"], "Thorax", True, (0.0, -1.0, 0.2))
    add_bone("Head", p["head"], p["beak"], "Neck", True, (0.0, -1.0, 0.0))

    add_bone("TailBase", p["tail_base"], p["tail_mid"], "Thorax", False, (0.0, 1.0, -0.1))
    add_bone("TailFan", p["tail_mid"], p["tail_tip"], "TailBase", True, (0.0, 1.0, -0.1))

    for side, s in (("L", 1.0), ("R", -1.0)):
        add_bone(f"WingShoulder_{side}", p["thorax"], p[f"wing_sh_{side}"], "Thorax", False, (s, 0.0, 0.1))
        add_bone(f"WingUpper_{side}", p[f"wing_sh_{side}"], p[f"wing_el_{side}"], f"WingShoulder_{side}", True, (s, 0.0, 0.1))
        add_bone(f"WingFore_{side}", p[f"wing_el_{side}"], p[f"wing_wr_{side}"], f"WingUpper_{side}", True, (s, 0.0, 0.0))
        add_bone(f"WingHand_{side}", p[f"wing_wr_{side}"], p[f"wing_tip_{side}"], f"WingFore_{side}", True, (s, 0.0, 0.0))

        add_bone(f"Leg_{side}", p[f"leg_hip_{side}"], p[f"leg_ankle_{side}"], "Thorax", False, (0.0, 0.0, -1.0))
        add_bone(f"Talon_{side}", p[f"leg_ankle_{side}"], p[f"leg_claw_{side}"], f"Leg_{side}", True, (0.0, -0.2, -1.0))

    bpy.ops.object.mode_set(mode="OBJECT")
    for pb in rig.pose.bones:
        pb.rotation_mode = "QUATERNION"
        pb.ik_stretch = 0.0
    rig.scale = (1.0, 1.0, 1.0)
    bpy.context.view_layer.update()
    return rig


def _clean_and_enforce_winged_weights(
    mesh_obj: bpy.types.Object,
    arm: bpy.types.Object,
    lm_meta: dict[str, Any],
    max_inf: int = 4,
    min_w: float = 0.01,
    smooth_iter: int = 2,
) -> dict[str, Any]:
    """飛禽解剖防跨區權重清理（隔離左右翼、尾扇、頭頸與雙爪）＋ Limit(4)/Clean(0.01)/Normalize(1.0)。"""
    bones = [b.name for b in arm.data.bones]
    b_idx = {n: i for i, n in enumerate(bones)}
    co = psk.world_co(mesh_obj)
    n_verts = len(co)
    w = psk.weights_matrix(mesh_obj, bones)

    core_w = float(lm_meta["core_half_w_m"])
    y_neck = float(lm_meta["y_neck"])
    y_tail_base = float(lm_meta["y_tail_base"])
    z_belly = float(lm_meta["z_belly"])

    def _idx(prefixes: tuple[str, ...]) -> list[int]:
        return [b_idx[b] for b in bones if b.startswith(prefixes)]

    wl_idx = _idx(("WingShoulder_L", "WingUpper_L", "WingFore_L", "WingHand_L"))
    wr_idx = _idx(("WingShoulder_R", "WingUpper_R", "WingFore_R", "WingHand_R"))
    head_idx = _idx(("Neck", "Head"))
    tail_idx = _idx(("TailBase", "TailFan"))
    leg_idx = _idx(("Leg_", "Talon_"))

    def _zero(mask: np.ndarray, cols: list[int]) -> None:
        if cols and mask.any():
            w[np.ix_(mask, cols)] = 0.0

    # 1. 左右翼嚴格隔離對側與頭尾腿
    left_wing = co[:, 0] > core_w * 1.12
    right_wing = co[:, 0] < -core_w * 1.12
    _zero(left_wing, wr_idx + head_idx + tail_idx + leg_idx)
    _zero(right_wing, wl_idx + head_idx + tail_idx + leg_idx)

    # 2. 頭部與尾扇、雙爪隔離外翼權重
    head_zone = (np.abs(co[:, 0]) <= core_w * 1.25) & (co[:, 1] < y_neck)
    _zero(head_zone, wl_idx + wr_idx + tail_idx + leg_idx)

    tail_zone = (np.abs(co[:, 0]) <= core_w * 2.0) & (co[:, 1] > y_tail_base + 0.04)
    _zero(tail_zone, wl_idx + wr_idx + head_idx + leg_idx)

    leg_zone = (np.abs(co[:, 0]) <= core_w * 1.15) & (co[:, 2] < z_belly - 0.02)
    _zero(leg_zone, wl_idx + wr_idx + head_idx + tail_idx)

    # 3. 回填任何無權重頂點（先找最近已綁頂點，備援最近骨段）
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

    # 4. 正規化與鄰域平滑
    w /= np.maximum(w.sum(axis=1, keepdims=True), 1e-8)
    nbr = psk.neighbors(mesh_obj.data)
    for _ in range(smooth_iter):
        avg = np.array([w[n].mean(0) if n else w[i] for i, n in enumerate(nbr)], dtype=np.float32)
        w = 0.74 * w + 0.26 * avg

    # 5. Limit Total (4) -> Clean (<0.01) -> Normalize All (1.0)
    top = np.argsort(-w, axis=1)[:, :max_inf]
    kept = np.take_along_axis(w, top, axis=1)
    kept = np.where(kept >= min_w, kept, 0.0)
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


def skin_winged_lod0_and_horde(
    arm: bpy.types.Object,
    lod0: bpy.types.Object,
    horde: bpy.types.Object,
    lm_meta: dict[str, Any],
    max_inf: int,
    min_w: float,
) -> dict[str, Any]:
    """對 LOD0 執行熱權重與飛禽防跨區清理，並以 BVH 最近三角面重心內插轉移至 Horde。"""
    _select_only([lod0, arm], arm)
    try:
        bpy.ops.object.parent_set(type="ARMATURE_AUTO")
        heat_ok = True
    except RuntimeError as exc:
        log(f"ARMATURE_AUTO 失敗（改用距離權重備援）：{exc}")
        psk.attach(lod0, arm)
        heat_ok = False

    lod0_stats = _clean_and_enforce_winged_weights(lod0, arm, lm_meta, max_inf=max_inf, min_w=min_w, smooth_iter=2)

    bones = [b.name for b in arm.data.bones]
    src_co = psk.world_co(lod0)
    src_w = psk.weights_matrix(lod0, bones)
    src_polys = [list(p.vertices) for p in lod0.data.polygons]
    bvh = BVHTree.FromPolygons([Vector(p.tolist()) for p in src_co], src_polys)
    dst_co = psk.world_co(horde)
    dst_w = np.zeros((len(dst_co), len(bones)), dtype=np.float32)
    for vi, pt in enumerate(dst_co):
        loc, _, fi, _ = bvh.find_nearest(Vector(pt.tolist()))
        if loc is None:
            continue
        poly = src_polys[fi]
        bary = poly_3d_calc([Vector(src_co[idx].tolist()) for idx in poly], loc)
        dst_w[vi] = (src_w[poly] * np.array(bary, dtype=np.float32)[:, None]).sum(0)

    psk.attach(horde, arm)
    psk.set_weights(horde, bones, dst_w, max_inf)
    horde_stats = _clean_and_enforce_winged_weights(horde, arm, lm_meta, max_inf=max_inf, min_w=min_w, smooth_iter=1)
    return {"heat_ok": heat_ok, "lod0": lod0_stats, "horde": horde_stats}


def _rest_quat_map(rig: bpy.types.Object) -> dict[str, Quaternion]:
    return {b.name: b.matrix_local.to_quaternion().normalized() for b in rig.data.bones}


def _root_local_matrix_inv(rig: bpy.types.Object) -> Any:
    m_local = rig.matrix_world.to_3x3() @ rig.data.bones[ROOT_BONE].matrix_local.to_3x3()
    return m_local.inverted()


def _world_euler_to_bone_local_quat(
    q_rest: Quaternion, pitch_x_deg: float, yaw_z_deg: float, roll_y_deg: float
) -> Quaternion:
    qx = Quaternion(Vector((1.0, 0.0, 0.0)), math.radians(pitch_x_deg))
    qy = Quaternion(Vector((0.0, 1.0, 0.0)), math.radians(roll_y_deg))
    qz = Quaternion(Vector((0.0, 0.0, 1.0)), math.radians(yaw_z_deg))
    q_world = (qz @ qy @ qx).normalized()
    return (q_rest.inverted() @ q_world @ q_rest).normalized()


def _wing_rot_map(
    flap_sh: float,
    flap_up: float,
    flap_fore: float,
    flap_hand: float,
    sweep_up: float,
    sweep_fore: float,
    twist_up: float,
    twist_hand: float,
) -> dict[str, tuple[float, float, float]]:
    """對稱雙翼旋轉映射：flap > 0 向下拍、sweep > 0 向後掠、twist > 0 前緣下壓。"""
    out: dict[str, tuple[float, float, float]] = {}
    for side, s in (("L", 1.0), ("R", -1.0)):
        out[f"WingShoulder_{side}"] = (0.0, s * (sweep_up * 0.25), s * flap_sh)
        out[f"WingUpper_{side}"] = (twist_up, s * sweep_up, s * flap_up)
        out[f"WingFore_{side}"] = (twist_hand * 0.45, s * sweep_fore, s * flap_fore)
        out[f"WingHand_{side}"] = (twist_hand, s * (sweep_fore * 0.35), s * flap_hand)
    return out


def _idle_pose_at(
    t: float, H: float, hover_z: float
) -> tuple[tuple[float, float, float], dict[str, tuple[float, float, float]]]:
    """空中懸停待機（循環）：軀幹微昂、大角度穩健振翅懸停、尾扇下壓穩定、頭部微掃視。"""
    ang = 2.0 * math.pi * t
    w_down = math.sin(ang)
    w_fore = math.sin(ang - 0.95)
    w_hand = math.sin(ang - 1.40)

    # 下拍推力使身體略升、上拍略降（自然滯後）
    dz = hover_z + 0.055 * H * math.sin(ang - 0.65)
    dy = 0.025 * H * math.cos(ang)

    # 下拍展翼有力、上拍前臂與飛羽順勢微折減少空氣阻力
    up_fold = max(0.0, -w_down)
    rots: dict[str, tuple[float, float, float]] = {
        "Thorax": (-14.0 - 4.0 * w_down, 0.0, 1.5 * math.sin(ang)),
        "Neck": (8.0 + 3.0 * w_down, 6.0 * math.sin(ang * 0.5), 0.0),
        "Head": (6.0 + 1.5 * w_down, 5.0 * math.cos(ang), 0.0),
        "TailBase": (-14.0 - 5.0 * w_down, 0.0, 0.0),
        "TailFan": (-10.0 - 6.0 * w_fore, 0.0, 0.0),
    }
    rots.update(
        _wing_rot_map(
            flap_sh=6.0 * w_down + 4.0,
            flap_up=26.0 * w_down + 10.0,
            flap_fore=20.0 * w_fore + 10.0 * up_fold + 4.0,
            flap_hand=24.0 * w_hand + 12.0 * up_fold,
            sweep_up=-6.0 * w_down + 8.0 * up_fold,
            sweep_fore=12.0 * up_fold - 4.0 * max(0.0, w_down),
            twist_up=10.0 * w_down,
            twist_hand=14.0 * w_fore,
        )
    )
    for side in ("L", "R"):
        rots[f"Leg_{side}"] = (14.0 + 4.0 * w_down, 0.0, 0.0)
        rots[f"Talon_{side}"] = (12.0 - 5.0 * w_down, 0.0, 0.0)
    return (0.0, dy, dz), rots


def _move_pose_at(
    t: float, H: float, hover_z: float
) -> tuple[tuple[float, float, float], dict[str, tuple[float, float, float]]]:
    """高速前飛（循環）：流線俯衝平飛、強勁下拍＋折腕上拍切風（65° 外翼相位滯後）、雙爪後收。"""
    ang = 2.0 * math.pi * t
    w_down = math.sin(ang) + 0.14 * math.sin(2.0 * ang - 0.3)
    w_fore = math.sin(ang - 1.05)
    w_hand = math.sin(ang - 1.55)
    up_fold = max(0.0, -math.sin(ang))

    # 前飛略高於待機高度並隨推力上下波動
    dz = hover_z + 0.06 * H + 0.075 * H * math.sin(ang - 0.70)
    dy = -0.04 * H * math.sin(ang - 0.40)

    rots: dict[str, tuple[float, float, float]] = {
        "Thorax": (9.0 - 5.5 * w_down, 0.0, 0.0),
        "Neck": (-6.0 + 4.0 * w_down, 0.0, 0.0),
        "Head": (-3.0 + 1.5 * w_down, 0.0, 0.0),
        "TailBase": (4.0 + 6.5 * w_down, 0.0, 0.0),
        "TailFan": (3.0 + 7.5 * w_fore, 0.0, 0.0),
    }
    rots.update(
        _wing_rot_map(
            flap_sh=8.0 * w_down + 5.0,
            flap_up=34.0 * w_down + 12.0,
            flap_fore=24.0 * w_fore + 16.0 * up_fold + 6.0,
            flap_hand=30.0 * w_hand + 18.0 * up_fold,
            sweep_up=6.0 + 14.0 * up_fold - 8.0 * max(0.0, w_down),
            sweep_fore=16.0 * up_fold - 5.0 * max(0.0, w_down),
            twist_up=14.0 * w_down,
            twist_hand=18.0 * w_fore,
        )
    )
    # 飛行中雙爪流線後收緊貼尾下
    for side in ("L", "R"):
        rots[f"Leg_{side}"] = (48.0 + 5.0 * w_down, 0.0, 0.0)
        rots[f"Talon_{side}"] = (26.0, 0.0, 0.0)
    return (0.0, dy, dz), rots


def _attack_pose_at(
    t: float, H: float, hover_z: float
) -> tuple[tuple[float, float, float], dict[str, tuple[float, float, float]]]:
    """俯衝爪擊／啄擊：高舉雙翼拉升蓄力（0..0.32）→ 掠翼前撲下衝啄抓（峰值 ~0.46）→ 大拍拉回懸停。"""
    base_loc, base_r = _idle_pose_at(0.0, H, hover_z)
    w_wind = _bell(t, 0.02, 0.24, 0.38)
    w_strike = _bell(t, 0.28, 0.46, 0.68)
    w_pull = _bell(t, 0.56, 0.74, 0.96)

    dy = 0.26 * H * w_wind - 0.52 * H * w_strike + 0.08 * H * w_pull
    dz = base_loc[2] + 0.24 * H * w_wind - 0.44 * H * w_strike + 0.06 * H * w_pull

    add: dict[str, tuple[float, float, float]] = {
        "Thorax": (-18.0 * w_wind + 28.0 * w_strike - 12.0 * w_pull, 0.0, 0.0),
        "Neck": (-10.0 * w_wind - 16.0 * w_strike + 6.0 * w_pull, 0.0, 0.0),
        "Head": (-8.0 * w_wind - 12.0 * w_strike + 4.0 * w_pull, 0.0, 0.0),
        "TailBase": (-18.0 * w_wind + 20.0 * w_strike - 10.0 * w_pull, 0.0, 0.0),
        "TailFan": (-14.0 * w_wind + 16.0 * w_strike - 8.0 * w_pull, 0.0, 0.0),
    }
    add.update(
        _wing_rot_map(
            flap_sh=-10.0 * w_wind + 4.0 * w_strike + 10.0 * w_pull,
            flap_up=-36.0 * w_wind - 8.0 * w_strike + 42.0 * w_pull,
            flap_fore=-14.0 * w_wind + 18.0 * w_strike + 24.0 * w_pull,
            flap_hand=-10.0 * w_wind + 24.0 * w_strike + 20.0 * w_pull,
            sweep_up=-10.0 * w_wind + 34.0 * w_strike - 6.0 * w_pull,
            sweep_fore=8.0 * w_wind + 24.0 * w_strike,
            twist_up=-12.0 * w_wind + 16.0 * w_strike + 14.0 * w_pull,
            twist_hand=-10.0 * w_wind + 18.0 * w_strike + 16.0 * w_pull,
        )
    )
    # 蓄力縮爪，俯衝瞬間雙爪猛力往前下方探出抓擊
    for side in ("L", "R"):
        add[f"Leg_{side}"] = (26.0 * w_wind - 62.0 * w_strike + 10.0 * w_pull, 0.0, 0.0)
        add[f"Talon_{side}"] = (20.0 * w_wind - 34.0 * w_strike, 0.0, 0.0)

    merged: dict[str, tuple[float, float, float]] = {}
    for k in set(base_r) | set(add):
        b = base_r.get(k, (0.0, 0.0, 0.0))
        a = add.get(k, (0.0, 0.0, 0.0))
        merged[k] = (b[0] + a[0], b[1] + a[1], b[2] + a[2])
    return (0.0, dy, dz), merged


def _death_pose_at(
    t: float, H: float, hover_z: float
) -> tuple[tuple[float, float, float], dict[str, tuple[float, float, float]]]:
    """受擊失速墜地：空中抽搐仰翻（0..0.20）→ 重力下墜滾落（0.20..0.70）→ 撲地彈震靜止貼地（0.70..1.00）。"""
    base_loc, base_r = _idle_pose_at(0.0, H, hover_z)
    w_hit = _bell(t, 0.00, 0.14, 0.30)
    w_fall = _smoothstep(0.16, 0.72, t)
    # 重力二次方下落曲線更有失重墜落感
    grav = w_fall * w_fall
    settle = 0.0
    if 0.68 < t < 0.94:
        u = (t - 0.68) / 0.26
        settle = math.sin(math.pi * u) * math.exp(-3.2 * u)

    dy = 0.12 * H * w_hit + 0.35 * H * w_fall
    dz = base_loc[2] * (1.0 - grav) + 0.08 * H * w_hit + 0.04 * H * settle

    # 墜地後俯臥平貼地面，頭頸側轉貼頰不以鳥喙垂直撐地，雙翼自然攤平貼地不翹起
    add: dict[str, tuple[float, float, float]] = {
        "Thorax": (-14.0 * w_hit + 12.0 * w_fall - 3.0 * settle, 12.0 * w_fall, 6.0 * w_fall - 2.0 * settle),
        "Neck": (-14.0 * w_hit + 2.0 * w_fall + 2.0 * settle, 24.0 * w_fall, 0.0),
        "Head": (-10.0 * w_hit + 2.0 * w_fall + 2.0 * settle, 30.0 * w_fall, 18.0 * w_fall),
        "TailBase": (-10.0 * w_hit + 14.0 * w_fall, -8.0 * w_fall, 0.0),
        "TailFan": (-8.0 * w_hit + 10.0 * w_fall, -6.0 * w_fall, 0.0),
    }
    # 抵銷靜止姿 +25° 上反角與微側傾，使雙翼皆自然癱軟平鋪於地面
    add["WingShoulder_L"] = (0.0, 14.0 * w_fall, -10.0 * w_hit + 16.0 * w_fall)
    add["WingUpper_L"] = (6.0 * w_fall, 24.0 * w_fall, -22.0 * w_hit + 32.0 * w_fall - 4.0 * settle)
    add["WingFore_L"] = (4.0 * w_fall, 20.0 * w_fall, -10.0 * w_hit + 12.0 * w_fall)
    add["WingHand_L"] = (0.0, 12.0 * w_fall, 4.0 * w_fall)

    add["WingShoulder_R"] = (0.0, -18.0 * w_fall, 10.0 * w_hit - 12.0 * w_fall)
    add["WingUpper_R"] = (6.0 * w_fall, -30.0 * w_fall, 20.0 * w_hit - 24.0 * w_fall + 4.0 * settle)
    add["WingFore_R"] = (4.0 * w_fall, -26.0 * w_fall, 12.0 * w_hit - 10.0 * w_fall)
    add["WingHand_R"] = (0.0, -16.0 * w_fall, -4.0 * w_fall)

    for side in ("L", "R"):
        add[f"Leg_{side}"] = (-14.0 * w_hit + 58.0 * w_fall, 0.0, 0.0)
        add[f"Talon_{side}"] = (16.0 * w_fall, 0.0, 0.0)

    merged: dict[str, tuple[float, float, float]] = {}
    for k in set(base_r) | set(add):
        b = base_r.get(k, (0.0, 0.0, 0.0))
        a = add.get(k, (0.0, 0.0, 0.0))
        merged[k] = (b[0] + a[0], b[1] + a[1], b[2] + a[2])
    return (0.0, dy, dz), merged


def _apply_frame_pose(
    rig: bpy.types.Object,
    q_rest: dict[str, Quaternion],
    root_inv: Any,
    frame: int,
    loc_w: tuple[float, float, float],
    rot_map: dict[str, tuple[float, float, float]],
    prev_q: dict[str, Quaternion],
) -> None:
    pb_root = rig.pose.bones[ROOT_BONE]
    pb_root.location = root_inv @ Vector(loc_w)
    pb_root.keyframe_insert("location", frame=frame, group=ROOT_BONE)

    for bname, pb in rig.pose.bones.items():
        px, yz, ry = rot_map.get(bname, (0.0, 0.0, 0.0))
        q = _world_euler_to_bone_local_quat(q_rest[bname], px, yz, ry)
        if bname in prev_q and q.dot(prev_q[bname]) < 0.0:
            q = -q
        prev_q[bname] = q.copy()
        pb.rotation_quaternion = q
        pb.keyframe_insert("rotation_quaternion", frame=frame, group=bname)


def _strip_non_root_loc_scale(act: bpy.types.Action) -> int:
    """刪除所有非根骨骼的 Location／Scale F-Curve，確保翼長與骨長 100% 鎖定。"""
    removed = 0
    for layer in getattr(act, "layers", []):
        for strip in getattr(layer, "strips", []):
            for cb in getattr(strip, "channelbags", []):
                to_kill = []
                for fc in cb.fcurves:
                    dp = fc.data_path
                    if dp.startswith('pose.bones["'):
                        bname = dp.split('"')[1]
                        prop = dp.rsplit(".", 1)[-1]
                        if bname != ROOT_BONE and prop in ("location", "scale"):
                            to_kill.append(fc)
                for fc in to_kill:
                    cb.fcurves.remove(fc)
                    removed += 1
    return removed


def _build_clip_action(
    rig: bpy.types.Object,
    clip_name: str,
    n_steps: int,
    H: float,
    hover_z: float,
    eval_fn: Any,
) -> tuple[bpy.types.Action, Any]:
    q_rest = _rest_quat_map(rig)
    root_inv = _root_local_matrix_inv(rig)
    act = bpy.data.actions.new(name=clip_name)
    rig.animation_data.action = act

    prev_q: dict[str, Quaternion] = {}
    for k in range(n_steps + 1):
        t = k / float(n_steps)
        loc_w, rot_map = eval_fn(t, H, hover_z)
        _apply_frame_pose(rig, q_rest, root_inv, k, loc_w, rot_map, prev_q)

    _strip_non_root_loc_scale(act)
    slot = getattr(rig.animation_data, "action_slot", None)
    return act, slot


def _root_local_z_unit(rig: bpy.types.Object) -> Vector:
    m_local = rig.matrix_world.to_3x3() @ rig.data.bones[ROOT_BONE].matrix_local.to_3x3()
    return m_local.inverted() @ Vector((0.0, 0.0, 1.0))


def _ensure_flight_clearance(
    rig: bpy.types.Object, lod0: bpy.types.Object, act: bpy.types.Action, slot: Any, min_clear_m: float
) -> dict[str, float]:
    """確保飛行與俯衝影格翼尖與鳥爪都不會穿入地面（保持 >= min_clear_m）。"""
    rig.animation_data.action = act
    if slot is not None:
        rig.animation_data.action_slot = slot
    f0, f1 = int(act.frame_range[0]), int(act.frame_range[1])
    z_vec = _root_local_z_unit(rig)
    min_zs: list[float] = []
    for f in range(f0, f1 + 1):
        bpy.context.scene.frame_set(f)
        min_zs.append(float(psk.evaluated_co(lod0)[:, 2].min()))
    lowest = min(min_zs)
    dz = max(0.0, min_clear_m - lowest)
    if dz > 1e-4:
        for f in range(f0, f1 + 1):
            bpy.context.scene.frame_set(f)
            pb = rig.pose.bones[ROOT_BONE]
            pb.location = pb.location + z_vec * dz
            pb.keyframe_insert("location", frame=f, group=ROOT_BONE)
    bpy.context.scene.frame_set(f0)
    return {
        "min_z_before_m": round(lowest, 4),
        "lift_m": round(dz, 4),
        "min_z_after_m": round(lowest + dz, 4),
    }


def _apply_death_ground_snap(
    rig: bpy.types.Object,
    lod0: bpy.types.Object,
    horde: bpy.types.Object,
    act: bpy.types.Action,
    slot: Any,
) -> dict[str, Any]:
    """墜地死亡末幀嚴格貼齊地面 Z=0（±0.02m），下落段不穿地。"""
    rig.animation_data.action = act
    if slot is not None:
        rig.animation_data.action_slot = slot
    f0, f1 = int(act.frame_range[0]), int(act.frame_range[1])
    z_vec = _root_local_z_unit(rig)

    min_zs_before: list[float] = []
    for f in range(f0, f1 + 1):
        bpy.context.scene.frame_set(f)
        min_zs_before.append(float(psk.evaluated_co(lod0)[:, 2].min()))

    bpy.context.scene.frame_set(f1)
    final_lod0 = float(psk.evaluated_co(lod0)[:, 2].min())
    final_horde = float(psk.evaluated_co(horde)[:, 2].min())
    target_final = 0.5 * (final_lod0 + final_horde)
    span = max(f1 - f0, 1)

    for idx, mz in enumerate(min_zs_before):
        f = f0 + idx
        t = idx / float(span)
        s = _smoothstep(0.45, 0.90, t)
        dz = (-target_final) * s
        if mz + dz < -0.004:
            dz = -mz
        if abs(dz) > 1e-5:
            bpy.context.scene.frame_set(f)
            pb = rig.pose.bones[ROOT_BONE]
            pb.location = pb.location + z_vec * dz
            pb.keyframe_insert("location", frame=f, group=ROOT_BONE)

    bpy.context.scene.frame_set(f1)
    after_lod0 = float(psk.evaluated_co(lod0)[:, 2].min())
    after_horde = float(psk.evaluated_co(horde)[:, 2].min())
    return {
        "final_min_z_before_m": round(final_lod0, 4),
        "final_min_z_after_m": round(after_lod0, 4),
        "horde_final_min_z_after_m": round(after_horde, 4),
    }


def _measure_loop_seam_deg(rig: bpy.types.Object, act: bpy.types.Action, slot: Any) -> float:
    rig.animation_data.action = act
    if slot is not None:
        rig.animation_data.action_slot = slot
    f0, f1 = int(act.frame_range[0]), int(act.frame_range[1])
    bpy.context.scene.frame_set(f0)
    q0 = {b.name: b.rotation_quaternion.copy().normalized() for b in rig.pose.bones}
    bpy.context.scene.frame_set(f1)
    worst = 0.0
    for b in rig.pose.bones:
        q1 = b.rotation_quaternion.copy().normalized()
        dot = min(1.0, abs(float(q0[b.name].dot(q1))))
        worst = max(worst, math.degrees(2.0 * math.acos(dot)))
    return round(worst, 4)


def _max_angular_step_deg(rig: bpy.types.Object, act: bpy.types.Action, slot: Any) -> float:
    rig.animation_data.action = act
    if slot is not None:
        rig.animation_data.action_slot = slot
    f0, f1 = int(act.frame_range[0]), int(act.frame_range[1])
    prev: dict[str, Quaternion] = {}
    worst = 0.0
    for f in range(f0, f1 + 1):
        bpy.context.scene.frame_set(f)
        for pb in rig.pose.bones:
            q = pb.rotation_quaternion.copy().normalized()
            if pb.name in prev:
                dot = min(1.0, abs(float(q.dot(prev[pb.name]))))
                worst = max(worst, math.degrees(2.0 * math.acos(dot)))
            prev[pb.name] = q
    return round(worst, 2)


def _detect_attack_peak(rig: bpy.types.Object, lod0: bpy.types.Object, act: bpy.types.Action, slot: Any) -> int:
    """找出俯衝撲抓最往前探出（-Y 最小）的影格作為命中峰值幀。"""
    rig.animation_data.action = act
    if slot is not None:
        rig.animation_data.action_slot = slot
    f0, f1 = int(act.frame_range[0]), int(act.frame_range[1])
    best_f = (f0 + f1) // 2
    best_y = 1e9
    for f in range(f0, f1 + 1):
        bpy.context.scene.frame_set(f)
        front_y = float(psk.evaluated_co(lod0)[:, 1].min())
        if front_y < best_y:
            best_y = front_y
            best_f = f
    return best_f - f0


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


def render_anim_contact_sheet(
    rig: bpy.types.Object,
    lod0: bpy.types.Object,
    horde: bpy.types.Object,
    clips_info: dict[str, dict[str, Any]],
    actions: dict[str, tuple[bpy.types.Action, Any]],
    hover_z: float,
    out_dir: pathlib.Path,
) -> pathlib.Path:
    """輸出 3x3 飛禽關鍵幀接觸表（含 Z=0 地平面檢查懸停高度、振翅四相、俯衝爪擊與墜地貼地）。"""
    out_dir.mkdir(parents=True, exist_ok=True)
    horde.hide_render = True
    horde.hide_viewport = True
    lod0.hide_render = False
    lod0.hide_viewport = False

    bpy.ops.mesh.primitive_plane_add(size=7.0, location=(0.0, 0.0, 0.0))
    floor = bpy.context.active_object
    floor.name = "_qa_floor"
    fmat = bpy.data.materials.new("_qa_floor_mat")
    if not fmat.node_tree:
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

    v0 = nm.verts(lod0)
    base_span = float(max(v0[:, 0].max() - v0[:, 0].min(), v0[:, 1].max() - v0[:, 1].min(), v0[:, 2].max() - v0[:, 2].min()))
    base_ortho = max(base_span * 1.45, hover_z * 2.4)

    shots_spec = [
        ("idle", 0.25, 38.0, 14.0),
        ("attack", 0.24, 65.0, 10.0),
        ("attack", None, 65.0, 10.0),
        ("move", 0.00, 52.0, 14.0),
        ("move", 0.25, 52.0, 14.0),
        ("move", 0.50, 52.0, 14.0),
        ("move", 0.75, 52.0, 14.0),
        ("death", 0.50, 52.0, 16.0),
        ("death", 1.00, 48.0, 24.0),
    ]

    tiles: list[pathlib.Path] = []
    for idx, (cname, ratio, yaw, pitch) in enumerate(shots_spec):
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
        c_mid = 0.5 * (co_f.min(0) + co_f.max(0))
        if cname == "death" and ratio == 1.0:
            center = Vector((float(c_mid[0]), float(c_mid[1]), max(float(c_mid[2]), 0.16)))
            ortho_sz = base_span * 1.38
        else:
            center = Vector((0.0, float(c_mid[1]) * 0.4, max(float(c_mid[2]) * 0.72, 0.45)))
            ortho_sz = base_ortho

        yr, pr_rad = math.radians(yaw), math.radians(pitch)
        direction = Vector((math.sin(yr) * math.cos(pr_rad), -math.cos(yr) * math.cos(pr_rad), math.sin(pr_rad)))
        rr.make_camera(scene, center, direction, ortho_sz)
        out_p = out_dir / f"{idx:02d}_{cname}_{frame:03d}.png"
        rr.render(scene, out_p)
        tiles.append(out_p)

    grid_path = out_dir / "_anim_contact_sheet.png"
    _compose_grid(tiles, grid_path, cols=3)

    for o in list(bpy.data.objects):
        if o.type in ("CAMERA", "LIGHT") or o.name == "_qa_floor":
            bpy.data.objects.remove(o, do_unlink=True)
    bpy.data.lights.remove(sun_d, do_unlink=True)
    scene.world = old_world
    scene.render.engine = old_engine
    rig.animation_data.action = None
    for pb in rig.pose.bones:
        pb.matrix_basis.identity()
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
    mid = rec["id"]
    lod_blend = work / "lod" / f"{mid}_lod.blend"
    anim_dir = work / "anim"
    anim_dir.mkdir(parents=True, exist_ok=True)

    prof = rec["profile"]
    height_m = float(prof["height_m"])
    hover_z = float(prof.get("hover_z_m", 0.85))
    is_boss = bool(prof.get("is_boss", False))
    skel_cfg = rec.get("skeleton", {})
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
    horde = bpy.data.objects[f"{mid}_horde"]
    for o in list(bpy.data.objects):
        if o not in (lod0, horde):
            bpy.data.objects.remove(o, do_unlink=True)

    lm_bundle = _extract_winged_landmarks(lod0, height_m)
    rig = build_winged_armature(lm_bundle)
    log(
        f"飛禽骨架建置完成：{len(rig.data.bones)} 骨，scale={tuple(round(x, 4) for x in rig.scale)}，"
        f"翼展={lm_bundle['meta']['wingspan_m']}m，懸停高度={hover_z}m"
    )

    skin_report = skin_winged_lod0_and_horde(
        rig,
        lod0,
        horde,
        lm_bundle["meta"],
        max_inf=int(skel_cfg.get("max_influences", 4)),
        min_w=float(skel_cfg.get("clean_min_weight", 0.01)),
    )
    log(f"蒙皮完成：LOD0={skin_report['lod0']}，Horde={skin_report['horde']}")

    if rig.animation_data is None:
        rig.animation_data_create()
    bpy.context.scene.render.fps = target_fps

    eval_table = {
        "idle": _idle_pose_at,
        "move": _move_pose_at,
        "attack": _attack_pose_at,
        "death": _death_pose_at,
    }
    default_frames = {"idle": 24, "move": 16, "attack": 26, "death": 36}

    clips_report: dict[str, dict[str, Any]] = {}
    built_actions: dict[str, tuple[bpy.types.Action, Any]] = {}

    for cname in ("idle", "move", "attack", "death"):
        cspec = clips_cfg[cname]
        n_steps = int(cspec.get("frames", default_frames[cname]))
        is_loop = bool(cspec.get("loop", cname in ("idle", "move")))
        act, slot = _build_clip_action(rig, cname, n_steps, height_m, hover_z, eval_table[cname])

        entry: dict[str, Any] = {
            "source": "procedural_winged_avian",
            "loop": is_loop,
            "fps": target_fps,
            "frames": [0, n_steps],
            "travel_yaw_deg": 0.0,
        }
        if cname == "move":
            dur_s = n_steps / float(target_fps)
            default_stride = round(float(prof.get("move_speed_m_s", 4.2)) * dur_s, 4)
            entry["stride_m"] = float(cspec.get("stride_m", default_stride))
        else:
            entry["stride_m"] = 0.0

        if cname == "death":
            entry["ground_snap"] = _apply_death_ground_snap(rig, lod0, horde, act, slot)
        else:
            min_clear = 0.22 if cname == "attack" else 0.45
            entry["flight_clearance"] = _ensure_flight_clearance(rig, lod0, act, slot, min_clear)

        if is_loop:
            entry["loop_seam_deg"] = _measure_loop_seam_deg(rig, act, slot)

        if cname == "attack":
            peak_f = _detect_attack_peak(rig, lod0, act, slot)
            entry["attack_peak_frame"] = peak_f
            entry["attack_peak_ratio"] = round(peak_f / max(n_steps, 1), 3)

        entry["max_angular_step_deg"] = _max_angular_step_deg(rig, act, slot)
        clips_report[cname] = entry
        built_actions[cname] = (act, slot)

        rig.animation_data.action = None
        track = rig.animation_data.nla_tracks.new()
        track.name = cname
        strip = track.strips.new(cname, 0, act)
        if slot is not None and hasattr(strip, "action_slot"):
            strip.action_slot = slot
        track.mute = False
        log(
            f"動作 {cname}: {n_steps + 1}f @{target_fps}fps, stride={entry['stride_m']}m, "
            f"seam={entry.get('loop_seam_deg', '-')}°, step_max={entry['max_angular_step_deg']}°"
        )

    contact_sheet = render_anim_contact_sheet(rig, lod0, horde, clips_report, built_actions, hover_z, anim_dir / "preview")

    for pb in rig.pose.bones:
        pb.matrix_basis.identity()
    bpy.context.scene.frame_set(0)
    nm.pack_all_images()

    out_blend = anim_dir / f"{mid}_rigged.blend"
    bpy.ops.wm.save_as_mainfile(filepath=str(out_blend))

    report = {
        "id": mid,
        "archetype": prof["archetype"],
        "seconds": round(time.time() - t0, 1),
        "skeleton": {
            "bones": len(rig.data.bones),
            "scale": [round(float(x), 4) for x in rig.scale],
            "meta": lm_bundle["meta"],
            "landmarks": {k: [round(float(x), 4) for x in val] for k, val in lm_bundle["points"].items()},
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
