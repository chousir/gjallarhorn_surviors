"""軟體／泥怪／漂浮類怪物（floating_slime）極簡 3 核心骨綁骨與蠕動／擠壓拉伸／融塌 4 動作產生器。

用法：
    blender --background --factory-startup --python tools/blender/monster_slime_rig_anim.py -- <recipes/monsters/mob_xxx.json> [--art-source <dir>]

設計原則（對齊 Core_Monster_Pipeline.md §3.1 與 Godot_Monster_QA.json）：
1. 嚴格遵守 slime_max_bones <= 3 規範：僅建置 3 根核心骨（Core／Head／Tail，scale=1.0），
   其中 Core 原點錨定在底面 Z=0、軸向朝 +Z，縮放擠壓拉伸時腹底自然貼實地面不穿地、不浮空。
2. 沿縱軸（-Y 鼻端至 +Y 尾端）以解析式 smoothstep 平滑分配 3 骨權重並轉移至 Horde，
   確保零漏綁、每頂點 <= 3 骨、無跨區撕裂與無皺摺。
3. 僅產出一般小怪 4 支動作（idle／move／attack／death，嚴禁 hit）：
   - idle：重濁呼吸脈動＋頭部低頻晃動探嗅。
   - move：體積守恆蠕動波（前伸拉長 → 中段弓起收縮 → 尾段前拖）與微幅左右蛇行，循環接縫 0°。
   - attack：後縮蓄力昂頭露齒 → 爆發前撲啃咬 → 黏稠回彈穩定。
   - death：受擊抽搐弓背 → 失穩塌陷成低平熔渣泥灘，末幀嚴格貼齊 Z=0（±0.02m）。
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

BLENDER_DIR = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(BLENDER_DIR))
sys.path.insert(0, str(BLENDER_DIR.parent / "pipeline"))

import normalize as nm  # noqa: E402
import pilot_skin as psk  # noqa: E402
import recipe as pr  # noqa: E402
import review_render as rr  # noqa: E402

ROOT_BONE = "Core"
BONE_NAMES = ("Core", "Head", "Tail")
FORBIDDEN_CLIPS = {"hit", "hit_react", "hurt"}


def log(msg: str) -> None:
    print(f"[monster_slime {time.strftime('%H:%M:%S')}] {msg}", flush=True)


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


def _extract_slime_landmarks(obj: bpy.types.Object, height_m: float) -> dict[str, Any]:
    """從正規化軟體泥怪網格（正面 -Y、左 +X、右 -X、底面 Z=0）量測 3 核心骨座標。"""
    v = nm.verts(obj)
    H = max(height_m, 0.2)
    y_min, y_max = float(v[:, 1].min()), float(v[:, 1].max())
    x_min, x_max = float(v[:, 0].min()), float(v[:, 0].max())
    z_min, z_max = float(v[:, 2].min()), float(v[:, 2].max())
    body_len = max(y_max - y_min, H * 0.6)
    body_wid = max(x_max - x_min, H * 0.5)

    # 依質量分佈重心決定 Core 縱向位置（通常偏前半段厚實軀體）
    y_core = float(np.median(v[:, 1]))
    y_head_joint = y_min + 0.36 * body_len
    y_head_tip = y_min + 0.06 * body_len
    y_tail_joint = y_min + 0.62 * body_len
    y_tail_tip = y_max - 0.04 * body_len

    front_slice = v[v[:, 1] <= y_min + 0.25 * body_len]
    rear_slice = v[v[:, 1] >= y_min + 0.72 * body_len]
    z_head_tip = float(np.percentile(front_slice[:, 2], 55)) if len(front_slice) >= 8 else 0.42 * H
    z_tail_tip = float(np.percentile(rear_slice[:, 2], 45)) if len(rear_slice) >= 8 else 0.14 * H

    points = {
        "core_head": np.array([0.0, y_core, 0.0], dtype=np.float32),
        "core_tail": np.array([0.0, y_core, 0.48 * H], dtype=np.float32),
        "head_head": np.array([0.0, y_head_joint, 0.14 * H], dtype=np.float32),
        "head_tail": np.array([0.0, y_head_tip, max(z_head_tip, 0.24 * H)], dtype=np.float32),
        "tail_head": np.array([0.0, y_tail_joint, 0.10 * H], dtype=np.float32),
        "tail_tail": np.array([0.0, y_tail_tip, max(z_tail_tip, 0.08 * H)], dtype=np.float32),
    }
    meta = {
        "y_min": round(y_min, 4),
        "y_max": round(y_max, 4),
        "y_core": round(y_core, 4),
        "body_len_m": round(body_len, 4),
        "body_width_m": round(body_wid, 4),
        "z_min": round(z_min, 4),
        "z_max": round(z_max, 4),
    }
    return {"points": points, "meta": meta}


def build_slime_armature(lm_bundle: dict[str, Any]) -> bpy.types.Object:
    """建立嚴格 3 根核心骨骨架（Core / Head / Tail），scale = (1, 1, 1)。"""
    pts = lm_bundle["points"]
    arm_data = bpy.data.armatures.new("rig")
    rig = bpy.data.objects.new("rig", arm_data)
    bpy.context.scene.collection.objects.link(rig)
    bpy.ops.object.select_all(action="DESELECT")
    rig.select_set(True)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")

    # Core 朝 +Z、+Z_bone 對齊世界 -Y（前向），故區域縮放 (sx, sy, sz) = (左右寬, 上下高, 前後長)
    eb_core = arm_data.edit_bones.new("Core")
    eb_core.head = Vector(pts["core_head"].tolist())
    eb_core.tail = Vector(pts["core_tail"].tolist())
    eb_core.align_roll(Vector((0.0, -1.0, 0.0)))

    eb_head = arm_data.edit_bones.new("Head")
    eb_head.head = Vector(pts["head_head"].tolist())
    eb_head.tail = Vector(pts["head_tail"].tolist())
    eb_head.parent = eb_core
    eb_head.use_connect = False
    eb_head.align_roll(Vector((0.0, 0.0, 1.0)))

    eb_tail = arm_data.edit_bones.new("Tail")
    eb_tail.head = Vector(pts["tail_head"].tolist())
    eb_tail.tail = Vector(pts["tail_tail"].tolist())
    eb_tail.parent = eb_core
    eb_tail.use_connect = False
    eb_tail.align_roll(Vector((0.0, 0.0, 1.0)))

    bpy.ops.object.mode_set(mode="OBJECT")
    for pb in rig.pose.bones:
        pb.rotation_mode = "QUATERNION"
        pb.ik_stretch = 0.0
    rig.scale = (1.0, 1.0, 1.0)
    bpy.context.view_layer.update()

    # 驗證 Core 區域基底符合 (X=世界+X, Y=世界+Z, Z=世界-Y)
    m_core = rig.data.bones["Core"].matrix_local.to_3x3()
    if abs(float(m_core.col[1].dot(Vector((0.0, 0.0, 1.0)))) - 1.0) > 1e-3:
        raise RuntimeError(f"Core 骨軸向異常：{m_core}")
    if abs(float(m_core.col[2].dot(Vector((0.0, -1.0, 0.0)))) - 1.0) > 1e-3:
        raise RuntimeError(f"Core 前向基底異常：{m_core}")
    return rig


def _compute_slime_weights(mesh_obj: bpy.types.Object, y_min: float, y_max: float) -> np.ndarray:
    """沿縱軸（-Y 鼻端 -> +Y 尾端）建立 C1 平滑 3 骨權重矩陣 (N, 3) 對應 (Core, Head, Tail)。"""
    co = psk.world_co(mesh_obj)
    span = max(y_max - y_min, 1e-4)
    u = np.clip((co[:, 1] - y_min) / span, 0.0, 1.0)

    # Head 影響前半（u=0..0.48），Tail 影響後半（u=0.52..1.0），Core 主導中段並平滑過渡全體
    t_h = np.clip((0.48 - u) / (0.48 - 0.14), 0.0, 1.0)
    w_head = t_h * t_h * (3.0 - 2.0 * t_h)

    t_t = np.clip((u - 0.52) / (0.86 - 0.52), 0.0, 1.0)
    w_tail = t_t * t_t * (3.0 - 2.0 * t_t)

    # 頭尾各自保留至少 15% Core 基礎，確保膨脹收縮時中軸不生硬折痕
    w_head = w_head * 0.85
    w_tail = w_tail * 0.85
    w_core = np.clip(1.0 - w_head - w_tail, 0.0, 1.0)

    w = np.stack([w_core, w_head, w_tail], axis=1).astype(np.float32)
    return w


def _apply_clean_weights(
    mesh_obj: bpy.types.Object,
    arm: bpy.types.Object,
    raw_w: np.ndarray,
    max_inf: int,
    min_w: float,
) -> dict[str, Any]:
    """套用權重並嚴格執行 Clean (<min_w) -> Normalize (1.0)，回傳 QA 指標。"""
    n_verts = len(mesh_obj.data.vertices)
    w = raw_w.copy()
    w = np.where(w >= min_w, w, 0.0)
    zero_row = w.sum(axis=1) <= 1e-8
    if zero_row.any():
        w[zero_row, 0] = 1.0
    w /= w.sum(axis=1, keepdims=True)

    psk.attach(mesh_obj, arm)
    mesh_obj.vertex_groups.clear()
    groups = [mesh_obj.vertex_groups.new(name=b) for b in BONE_NAMES]
    for vi in range(n_verts):
        order = np.argsort(-w[vi])[:max_inf]
        vals = w[vi, order]
        vals = np.where(vals >= min_w, vals, 0.0)
        s = float(vals.sum())
        if s <= 1e-8:
            groups[0].add([vi], 1.0, "REPLACE")
        else:
            vals = vals / s
            for k in range(len(order)):
                if float(vals[k]) >= min_w:
                    groups[int(order[k])].add([vi], float(vals[k]), "REPLACE")

    w_chk = psk.weights_matrix(mesh_obj, list(BONE_NAMES))
    row_sums = w_chk.sum(axis=1)
    nz = w_chk > 1e-6
    inf_counts = nz.sum(axis=1)
    min_nz = float(w_chk[nz].min()) if nz.any() else 0.0
    return {
        "verts": n_verts,
        "repaired_unweighted": 0,
        "unweighted_after": int((row_sums <= 1e-4).sum()),
        "max_influences_after": int(inf_counts.max()),
        "min_nonzero_weight": round(min_nz, 4),
        "max_sum_err": round(float(np.abs(row_sums - 1.0).max()), 6),
    }


def skin_slime_lod0_and_horde(
    arm: bpy.types.Object,
    lod0: bpy.types.Object,
    horde: bpy.types.Object,
    lm_meta: dict[str, Any],
    max_inf: int,
    min_w: float,
) -> dict[str, Any]:
    """對 LOD0 建立 3 核心骨解析權重，並以 BVH 最近三角面重心內插同步轉移至 Horde。"""
    y_min = float(lm_meta["y_min"])
    y_max = float(lm_meta["y_max"])
    w_lod0 = _compute_slime_weights(lod0, y_min, y_max)
    lod0_stats = _apply_clean_weights(lod0, arm, w_lod0, max_inf=max_inf, min_w=min_w)

    src_co = psk.world_co(lod0)
    src_w = psk.weights_matrix(lod0, list(BONE_NAMES))
    src_polys = [list(p.vertices) for p in lod0.data.polygons]
    bvh = BVHTree.FromPolygons([Vector(p.tolist()) for p in src_co], src_polys)
    dst_co = psk.world_co(horde)
    dst_w = np.zeros((len(dst_co), len(BONE_NAMES)), dtype=np.float32)
    for vi, p in enumerate(dst_co):
        loc, _, fi, _ = bvh.find_nearest(Vector(p.tolist()))
        if loc is None:
            dst_w[vi, 0] = 1.0
            continue
        poly = src_polys[fi]
        bary = poly_3d_calc([Vector(src_co[idx].tolist()) for idx in poly], loc)
        dst_w[vi] = (src_w[poly] * np.array(bary, dtype=np.float32)[:, None]).sum(0)

    horde_stats = _apply_clean_weights(horde, arm, dst_w, max_inf=max_inf, min_w=min_w)
    return {"mode": "analytic_3core_bvh", "lod0": lod0_stats, "horde": horde_stats}


def _rest_quat_map(rig: bpy.types.Object) -> dict[str, Quaternion]:
    return {b.name: b.matrix_local.to_quaternion().normalized() for b in rig.data.bones}


def _root_local_matrix_inv(rig: bpy.types.Object) -> Any:
    m_local = rig.matrix_world.to_3x3() @ rig.data.bones[ROOT_BONE].matrix_local.to_3x3()
    return m_local.inverted()


def _world_euler_to_bone_local_quat(
    q_rest: Quaternion, pitch_x_deg: float, yaw_z_deg: float, roll_y_deg: float
) -> Quaternion:
    """將世界軸旋轉（+X 俯仰、+Z 偏航、+Y 滾轉）經相似變換轉入骨頭局部四元數。"""
    qx = Quaternion(Vector((1.0, 0.0, 0.0)), math.radians(pitch_x_deg))
    qy = Quaternion(Vector((0.0, 1.0, 0.0)), math.radians(roll_y_deg))
    qz = Quaternion(Vector((0.0, 0.0, 1.0)), math.radians(yaw_z_deg))
    q_world = (qz @ qy @ qx).normalized()
    return (q_rest.inverted() @ q_world @ q_rest).normalized()


def _vol_scale_from_len(len_s: float, height_bias: float = 0.0) -> tuple[float, float, float]:
    """體積近似守恆縮放：給定前後伸長比 len_s，回傳 Core 局部 (寬 sx, 高 sy, 長 sz)。"""
    inv_sqrt = 1.0 / math.sqrt(max(len_s, 0.25))
    sy_h = inv_sqrt * (1.0 + height_bias)
    sx_w = 1.0 / max(len_s * sy_h, 0.25)
    return (sx_w, sy_h, len_s)


def _idle_pose_at(
    t: float, H: float
) -> tuple[tuple[float, float, float], dict[str, tuple[float, float, float]], dict[str, tuple[float, float, float]]]:
    """待機（循環）：沉重岩漿呼吸脈動（膨脹微張＋吐氣沉壓）與低頻頭部微擺探嗅。"""
    w1 = math.sin(2.0 * math.pi * t)
    w2 = math.sin(2.0 * math.pi * t - 0.65)
    c1 = math.cos(2.0 * math.pi * t)

    len_s = 1.0 - 0.045 * w1
    core_sc = _vol_scale_from_len(len_s, height_bias=0.055 * w1)

    rots = {
        "Core": (2.2 * w1, 2.5 * c1, 2.0 * c1),
        "Head": (-5.5 * w1, 6.5 * c1, 2.5 * w2),
        "Tail": (3.5 * w2, -5.0 * c1, -1.5 * c1),
    }
    scales = {
        "Core": core_sc,
        "Head": (1.0 + 0.025 * w1, 1.0 + 0.03 * w1, 1.0 + 0.025 * w1),
        "Tail": (1.0 - 0.02 * w2, 1.0 - 0.03 * w2, 1.0),
    }
    return (0.0, 0.0, 0.0), rots, scales


def _move_pose_at(
    t: float, H: float
) -> tuple[tuple[float, float, float], dict[str, tuple[float, float, float]], dict[str, tuple[float, float, float]]]:
    """移動（蠕動爬行循環）：體積守恆尺蠖／蠕蟲推進波＋微幅左右蛇行（全程貼地、0° 接縫）。

    相位設計（一個完整推進循環）：
    - t ≈ 0.00..0.42：前伸拉長（Core 縱向拉長、Head 往前延展微抬嘴、Tail 錨定微壓）
    - t ≈ 0.42..0.82：中段蠕動拱起＋尾段前拖（Core 縮短拱高變寬、Tail 強力收縮前拉）
    - t ≈ 0.82..1.00：蓄勢貼平回銜起點
    """
    ang = 2.0 * math.pi * t
    # 蠕動主波＋二階諧波營造「前快伸、後穩收」的不對稱肌肉感
    stretch = math.sin(ang) + 0.18 * math.sin(2.0 * ang - 0.35)
    hump = -stretch
    sway = math.sin(ang - 0.45)
    tail_wave = math.sin(ang - 1.55)

    # Core 體積守恆：伸長時變扁窄（len=1.18），收縮時變高寬（len=0.84）
    len_s = 1.0 + 0.16 * stretch
    core_sc = _vol_scale_from_len(len_s, height_bias=0.075 * hump)

    # 身體質心在原地做小幅前後推進震盪（淨位移為 0，表現「先探頭、再拉尾」的尺蠖節奏）
    dy = -0.08 * H * math.sin(ang - 0.30)
    dx = 0.035 * H * sway

    # Head：前伸階段往前拉長並微抬鼻端，收縮階段壓實抓地
    head_reach = 1.0 + 0.15 * math.sin(ang + 0.35)
    head_lat = 1.0 / math.sqrt(max(head_reach, 0.5))
    # Tail：滯後 90° 的收縮拖曳波
    tail_reach = 1.0 - 0.17 * tail_wave
    tail_lat = 1.0 / math.sqrt(max(tail_reach, 0.5))

    # Core 保持 pitch=0 與極小 roll，確保平貼腹底在整個蠕動循環貼地不翹邊
    rots = {
        "Core": (0.0, 6.5 * sway, 1.5 * sway),
        "Head": (-7.5 * max(0.0, math.sin(ang + 0.25)) + 1.5 * max(0.0, -math.sin(ang + 0.25)), 10.0 * sway, 2.0 * sway),
        "Tail": (2.5 * max(0.0, -tail_wave), -12.0 * sway, -2.0 * sway),
    }
    scales = {
        "Core": core_sc,
        "Head": (head_lat, head_reach, head_lat),
        "Tail": (tail_lat, tail_reach, tail_lat),
    }
    return (dx, dy, 0.0), rots, scales


def _attack_pose_at(
    t: float, H: float
) -> tuple[tuple[float, float, float], dict[str, tuple[float, float, float]], dict[str, tuple[float, float, float]]]:
    """攻擊：重濁蓄力後縮昂頭露齒（0..0.34）→ 爆發前撲啃咬（峰值 ~0.46）→ 黏滯回彈（0.55..1.00）。"""
    w_wind = _bell(t, 0.02, 0.26, 0.41)
    w_lunge = _bell(t, 0.31, 0.46, 0.72)
    w_recoil = _bell(t, 0.64, 0.78, 0.96)

    # 蓄力明顯縮短拱高（len=0.78），前撲急劇拉長咬出（len=1.26）
    len_s = 1.0 - 0.22 * w_wind + 0.26 * w_lunge - 0.05 * w_recoil
    h_bias = 0.11 * w_wind - 0.06 * w_lunge + 0.03 * w_recoil
    core_sc = _vol_scale_from_len(len_s, height_bias=h_bias)

    # 蓄力往後縮 (+Y)，撲咬猛烈往前衝 (-Y)，底盤全程貼近地面
    dy = 0.16 * H * w_wind - 0.30 * H * w_lunge + 0.04 * H * w_recoil
    dz = 0.0

    head_reach = 1.0 - 0.08 * w_wind + 0.22 * w_lunge
    head_lat = 1.0 / math.sqrt(max(head_reach, 0.5))
    tail_reach = 1.0 - 0.14 * w_wind + 0.10 * w_lunge
    tail_lat = 1.0 / math.sqrt(max(tail_reach, 0.5))

    # -X 旋轉為抬頭露齒（-Y 轉向 +Z），+X 為低頭猛咬（-Y 轉向 -Z）；尾段下壓穩住重心
    rots = {
        "Core": (-8.0 * w_wind + 3.5 * w_lunge - 1.5 * w_recoil, 0.0, 0.0),
        "Head": (-24.0 * w_wind + 14.0 * w_lunge - 3.0 * w_recoil, 0.0, 0.0),
        "Tail": (4.0 * w_wind - 2.0 * w_lunge, 0.0, 0.0),
    }
    scales = {
        "Core": core_sc,
        "Head": (head_lat * (1.0 + 0.08 * w_wind), head_reach, head_lat * (1.0 + 0.08 * w_wind)),
        "Tail": (tail_lat, tail_reach, tail_lat),
    }
    return (0.0, dy, dz), rots, scales


def _death_pose_at(
    t: float, H: float
) -> tuple[tuple[float, float, float], dict[str, tuple[float, float, float]], dict[str, tuple[float, float, float]]]:
    """死亡：受擊抽搐弓背（0..0.22）→ 熔渣核心崩解塌陷成寬扁泥灘（0.22..0.78）→ 餘震貼地靜止。"""
    w_hit = _bell(t, 0.00, 0.14, 0.34)
    w_melt = _smoothstep(0.18, 0.78, t)
    settle = 0.0
    if 0.68 < t < 0.94:
        u = (t - 0.68) / 0.26
        settle = math.sin(math.pi * u) * math.exp(-3.2 * u)

    # 塌陷時高度壓扁至 0.42 倍，寬度外溢 1.38 倍、長度外擴 1.24 倍（近似體積守恆攤平）
    sy_h = 1.0 + 0.14 * w_hit - 0.58 * w_melt + 0.045 * settle
    sx_w = 1.0 - 0.06 * w_hit + 0.38 * w_melt - 0.02 * settle
    sz_l = 1.0 - 0.08 * w_hit + 0.24 * w_melt - 0.015 * settle

    # 塌陷時維持低平攤開、不翻邊翹起（避免局部浮空陰影縫）
    dy = 0.05 * H * w_hit + 0.06 * H * w_melt
    rots = {
        "Core": (-6.0 * w_hit, 3.0 * w_melt, 3.5 * w_melt - 1.5 * settle),
        "Head": (-16.0 * w_hit + 5.0 * w_melt + 2.0 * settle, 6.0 * w_melt, 2.0 * w_melt),
        "Tail": (6.0 * w_hit - 2.0 * w_melt, -7.0 * w_melt, -2.0 * w_melt),
    }
    scales = {
        "Core": (sx_w, sy_h, sz_l),
        "Head": (1.0 + 0.16 * w_melt, 1.0 + 0.10 * w_melt, max(0.54, 1.0 - 0.42 * w_melt)),
        "Tail": (1.0 + 0.18 * w_melt, 1.0 + 0.14 * w_melt, max(0.52, 1.0 - 0.44 * w_melt)),
    }
    return (0.0, dy, 0.0), rots, scales


def _apply_frame_pose(
    rig: bpy.types.Object,
    q_rest: dict[str, Quaternion],
    root_inv: Any,
    frame: int,
    loc_w: tuple[float, float, float],
    rot_map: dict[str, tuple[float, float, float]],
    scale_map: dict[str, tuple[float, float, float]],
    prev_q: dict[str, Quaternion],
) -> None:
    pb_root = rig.pose.bones[ROOT_BONE]
    pb_root.location = root_inv @ Vector(loc_w)
    pb_root.keyframe_insert("location", frame=frame, group=ROOT_BONE)

    for bname in BONE_NAMES:
        pb = rig.pose.bones[bname]
        px, yz, ry = rot_map.get(bname, (0.0, 0.0, 0.0))
        q = _world_euler_to_bone_local_quat(q_rest[bname], px, yz, ry)
        if bname in prev_q and q.dot(prev_q[bname]) < 0.0:
            q = -q
        prev_q[bname] = q.copy()
        pb.rotation_quaternion = q
        pb.keyframe_insert("rotation_quaternion", frame=frame, group=bname)

        sc = scale_map.get(bname, (1.0, 1.0, 1.0))
        pb.scale = Vector(sc)
        pb.keyframe_insert("scale", frame=frame, group=bname)


def _build_clip_action(
    rig: bpy.types.Object,
    clip_name: str,
    n_steps: int,
    H: float,
    eval_fn: Any,
) -> tuple[bpy.types.Action, Any]:
    q_rest = _rest_quat_map(rig)
    root_inv = _root_local_matrix_inv(rig)
    act = bpy.data.actions.new(name=clip_name)
    rig.animation_data.action = act

    prev_q: dict[str, Quaternion] = {}
    for k in range(n_steps + 1):
        t = k / float(n_steps)
        loc_w, rot_map, scale_map = eval_fn(t, H)
        _apply_frame_pose(rig, q_rest, root_inv, k, loc_w, rot_map, scale_map, prev_q)

    slot = getattr(rig.animation_data, "action_slot", None)
    return act, slot


def _root_local_z_unit(rig: bpy.types.Object) -> Vector:
    m_local = rig.matrix_world.to_3x3() @ rig.data.bones[ROOT_BONE].matrix_local.to_3x3()
    return m_local.inverted() @ Vector((0.0, 0.0, 1.0))


def _ground_slime_clip(
    rig: bpy.types.Object,
    lod0: bpy.types.Object,
    horde: bpy.types.Object,
    act: bpy.types.Action,
    slot: Any,
    clip_name: str,
) -> dict[str, Any]:
    """軟體泥怪貼地校正：idle/move 逐幀貼實 Z=0；attack 防穿地；death 末幀雙層精準貼齊 Z=0。"""
    rig.animation_data.action = act
    if slot is not None:
        rig.animation_data.action_slot = slot
    f0, f1 = int(act.frame_range[0]), int(act.frame_range[1])
    z_vec = _root_local_z_unit(rig)

    min_zs: list[float] = []
    for f in range(f0, f1 + 1):
        bpy.context.scene.frame_set(f)
        min_zs.append(float(psk.evaluated_co(lod0)[:, 2].min()))

    if clip_name in ("idle", "move"):
        for idx, mz in enumerate(min_zs):
            f = f0 + idx
            bpy.context.scene.frame_set(f)
            pb = rig.pose.bones[ROOT_BONE]
            pb.location = pb.location + z_vec * (-mz)
            pb.keyframe_insert("location", frame=f, group=ROOT_BONE)
    elif clip_name == "attack":
        base_dz = -min_zs[0]
        for idx, mz in enumerate(min_zs):
            f = f0 + idx
            dz = base_dz if (mz + base_dz) >= 0.0 else -mz
            bpy.context.scene.frame_set(f)
            pb = rig.pose.bones[ROOT_BONE]
            pb.location = pb.location + z_vec * dz
            pb.keyframe_insert("location", frame=f, group=ROOT_BONE)
    else:
        # death：逐幀平貼地面，末幀以 LOD0 與 Horde 均值精準落於 ±0.02m 內
        bpy.context.scene.frame_set(f1)
        final_lod0 = float(psk.evaluated_co(lod0)[:, 2].min())
        final_horde = float(psk.evaluated_co(horde)[:, 2].min())
        target_final = 0.5 * (final_lod0 + final_horde)
        span = max(f1 - f0, 1)
        for idx, mz in enumerate(min_zs):
            f = f0 + idx
            t = idx / float(span)
            s = _smoothstep(0.65, 1.0, t)
            dz = (-mz) * (1.0 - s) + (-target_final) * s
            if mz + dz < -0.004:
                dz = -mz
            bpy.context.scene.frame_set(f)
            pb = rig.pose.bones[ROOT_BONE]
            pb.location = pb.location + z_vec * dz
            pb.keyframe_insert("location", frame=f, group=ROOT_BONE)

    bpy.context.scene.frame_set(f0)
    z0_after = float(psk.evaluated_co(lod0)[:, 2].min())
    bpy.context.scene.frame_set(f1)
    zf_lod0 = float(psk.evaluated_co(lod0)[:, 2].min())
    zf_horde = float(psk.evaluated_co(horde)[:, 2].min())
    return {
        "frame0_min_z_after_m": round(z0_after, 4),
        "final_min_z_after_m": round(zf_lod0, 4),
        "horde_final_min_z_after_m": round(zf_horde, 4),
    }


def _measure_loop_seam_deg(rig: bpy.types.Object, act: bpy.types.Action, slot: Any) -> float:
    rig.animation_data.action = act
    if slot is not None:
        rig.animation_data.action_slot = slot
    f0, f1 = int(act.frame_range[0]), int(act.frame_range[1])
    bpy.context.scene.frame_set(f0)
    q0 = {b: rig.pose.bones[b].rotation_quaternion.copy().normalized() for b in BONE_NAMES}
    bpy.context.scene.frame_set(f1)
    worst = 0.0
    for b in BONE_NAMES:
        q1 = rig.pose.bones[b].rotation_quaternion.copy().normalized()
        dot = min(1.0, abs(float(q0[b].dot(q1))))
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
        for b in BONE_NAMES:
            q = rig.pose.bones[b].rotation_quaternion.copy().normalized()
            if b in prev:
                dot = min(1.0, abs(float(q.dot(prev[b]))))
                worst = max(worst, math.degrees(2.0 * math.acos(dot)))
            prev[b] = q
    return round(worst, 2)


def _detect_attack_peak(rig: bpy.types.Object, lod0: bpy.types.Object, act: bpy.types.Action, slot: Any) -> int:
    """找出攻擊動作前端最往前探出（-Y 最小）的影格作為命中峰值幀。"""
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
    out_dir: pathlib.Path,
) -> pathlib.Path:
    """輸出 3x3 軟體泥怪關鍵幀接觸表（含 Z=0 地平面檢查蠕動伸展、收縮、撲咬與融塌貼地）。"""
    out_dir.mkdir(parents=True, exist_ok=True)
    horde.hide_render = True
    horde.hide_viewport = True
    lod0.hide_render = False
    lod0.hide_viewport = False

    bpy.ops.mesh.primitive_plane_add(size=6.0, location=(0.0, 0.0, 0.0))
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

    v0 = nm.verts(lod0)
    base_span = float(max(v0[:, 0].max() - v0[:, 0].min(), v0[:, 1].max() - v0[:, 1].min(), v0[:, 2].max() - v0[:, 2].min()))
    base_ortho = base_span * 1.42
    base_center_z = float(v0[:, 2].max()) * 0.45

    shots_spec = [
        ("idle", 0.25, 48.0, 14.0),
        ("attack", 0.26, 76.0, 10.0),
        ("attack", None, 76.0, 10.0),
        ("move", 0.00, 82.0, 8.0),
        ("move", 0.25, 82.0, 8.0),
        ("move", 0.50, 82.0, 8.0),
        ("move", 0.75, 82.0, 8.0),
        ("death", 0.50, 58.0, 18.0),
        ("death", 1.00, 52.0, 26.0),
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
        if cname == "death":
            center = Vector((float(c_mid[0]), float(c_mid[1]), max(float(c_mid[2]), 0.18)))
            ortho_sz = base_span * 1.55
        elif cname == "attack":
            center = Vector((0.0, float(c_mid[1]) * 0.85, max(base_center_z, float(c_mid[2]))))
            ortho_sz = base_span * 1.68
        else:
            center = Vector((0.0, 0.0, base_center_z))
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

    lm_bundle = _extract_slime_landmarks(lod0, height_m)
    rig = build_slime_armature(lm_bundle)
    if len(rig.data.bones) > 3:
        raise RuntimeError(f"floating_slime 骨數違規：{len(rig.data.bones)} > 3")
    log(
        f"3 核心骨建置完成：{len(rig.data.bones)} 骨，scale={tuple(round(x, 4) for x in rig.scale)}，"
        f"身長={lm_bundle['meta']['body_len_m']}m，身寬={lm_bundle['meta']['body_width_m']}m"
    )

    skin_report = skin_slime_lod0_and_horde(
        rig,
        lod0,
        horde,
        lm_bundle["meta"],
        max_inf=min(int(skel_cfg.get("max_influences", 3)), 3),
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
    default_frames = {"idle": 36, "move": 24, "attack": 28, "death": 38}

    clips_report: dict[str, dict[str, Any]] = {}
    built_actions: dict[str, tuple[bpy.types.Action, Any]] = {}

    for cname in ("idle", "move", "attack", "death"):
        cspec = clips_cfg[cname]
        n_steps = int(cspec.get("frames", default_frames[cname]))
        is_loop = bool(cspec.get("loop", cname in ("idle", "move")))
        act, slot = _build_clip_action(rig, cname, n_steps, height_m, eval_table[cname])

        entry: dict[str, Any] = {
            "source": "procedural_slime_peristaltic",
            "loop": is_loop,
            "fps": target_fps,
            "frames": [0, n_steps],
            "travel_yaw_deg": 0.0,
        }
        if cname == "move":
            dur_s = n_steps / float(target_fps)
            default_stride = round(float(prof.get("move_speed_m_s", 2.4)) * dur_s * 0.55, 4)
            entry["stride_m"] = float(cspec.get("stride_m", default_stride))
        else:
            entry["stride_m"] = 0.0

        entry["ground_snap"] = _ground_slime_clip(rig, lod0, horde, act, slot, cname)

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
            f"seam={entry.get('loop_seam_deg', '-')}°, step_max={entry['max_angular_step_deg']}°, "
            f"ground={entry['ground_snap']}"
        )

    contact_sheet = render_anim_contact_sheet(rig, lod0, horde, clips_report, built_actions, anim_dir / "preview")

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
