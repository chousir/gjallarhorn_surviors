"""角色試作：裙片骨（pilot_export.py 匯出前呼叫）。腿往前抬時圍裙與長袍下襬跟著被推開，不讓褲子穿出來。

Tripo 的圍裙、長袍下襬與褲子是同一個網格（bottom，一整塊連在一起），權重轉移後圍裙 ≈ 兩條大腿各半：
跑步時往前抬的那條腿走得比圍裙快，大腿從圍裙裡穿出來（2026-11-29 跑步特寫：圍裙上一塊塊灰色的褲子）。
做法是遊戲常見的「裙片骨」，但不用物理，逐格算好寫成關鍵影格：

1. 加骨頭 SkirtFront、SkirtBack，掛在 Hips 底下，支點在兩個髖關節的中點（大腿轉動的軸上，圍裙轉同樣的角度時和大腿的距離不變）；
   SkirtFront 底下再接 SkirtFrontLow，支點在膝蓋的高度（下節往回轉，從膝蓋垂下）。
2. 權重：衣服（bottom 與 top）的頂點依三個條件得到裙片權重 a = 遠離皮膚 × 在髖關節以下 × 在前方（後方）：
   - 離皮膚 FAR_CM（2.5～6 cm 之間平滑過渡）：褲子貼著腿，留在腿上；圍裙與下襬離得遠，交給裙片骨。
   - 高度 HEIGHT_CM：髖關節以上 10 cm 為 0，以下 4 cm 為 1（腰帶附近不動；從 ±6 改上來，大腿根部在圍裙上緣還會頂出來）。
   - 水平方向和正前（正後）的夾角餘弦 REGION_COS：0.6 以上為 1、-0.1 以下為 0（側面也分一些，交界不要太陡）。
   - 權重主要在手臂上的頂點（垂下的袖口）不算。
   沿網格平滑 SMOOTH_ITER 次，再和原本的權重混：新 = 舊 ×（1 − a）+ a × 裙片骨；每頂點最多 4 根、正規化。
3. 每一格：量兩條腿的膝蓋與腳踝相對髖關節往前擺的角度（在骨盆的座標裡：Z 前、Y 上），
   前片轉「最往前的那個角度 − CLEAR_DEG」× GAIN，後片轉「最往後的角度 − CLEAR_DEG」× GAIN，寫成關鍵影格。
   待機時腿幾乎垂直，裙片也幾乎不動。

檢查 leg_poke：腿的皮膚頂點跑到裙片（a > 0.5 的面）外側超過 POKE_CM 的比例（每格的平均與最大）；
裙片附近的邊拉長到 1.5 倍以上的比例（最大的一格；權重交界被撕開時會升高）。
設定 skirt.enabled = false 時只量不改，當作舊權重的對照。
"""

import math

import bpy
import numpy as np
from mathutils import Quaternion, Vector
from mathutils.bvhtree import BVHTree

P = "mixamorig:"
BONES = {"front": P + "SkirtFront", "back": P + "SkirtBack"}
SIDE_BONES = {"side_l": P + "SkirtSideL", "side_r": P + "SkirtSideR"}
# 前片在膝蓋的高度再分一節：上節跟著大腿轉，下節往回轉 HANG 倍，從膝蓋垂下來（整片硬轉時跑步抬腿會把圍裙掀到水平，像旗子）。
FRONT_LOW = P + "SkirtFrontLow"
HANG = 0.76
KNEE_BLEND_CM = 8.0
FAR_CM = (2.5, 6.0)
HEIGHT_CM = (10.0, -4.0)
REGION_COS = (-0.1, 0.6)
# 交界帶要寬、要平滑，並於混合後對裙片交界做完整權重矩陣平滑與低權重裁除，避免跨步撕裂出暗色三角。
SMOOTH_ITER = 12
SMOOTH_FACTOR = 0.5
WEIGHT_SMOOTH_ITER = 10
WEIGHT_SMOOTH_MIN_DIST_CM = 1.8
PRUNE_MIN = 0.02
MAX_INFLUENCES = 4
GAIN = {"front": 1.0, "back": 0.8}
CLEAR_DEG = {"front": 0.0, "back": 10.0}
SIDE_FWD_GAIN = 1.0
SIDE_BWD_GAIN = 0.65
SIDE_FLARE_BASE = 0.0
SIDE_FLARE_START_DEG = 25.0
SIDE_FLARE_GAIN = 0.12
SIDE_FLARE_MAX_DEG = 6.5
LEG_POINTS = ("Leg", "Foot")  # 膝蓋、腳踝
ARM_KEYS = ("Arm", "Hand", "Shoulder")
POKE_CM = 1.0
POKE_NEAR_CM = 10.0
CHECK_STRIDE = 2


def smoothstep(e0: float, e1: float, x: np.ndarray) -> np.ndarray:
    t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def pivot(rig) -> Vector:
    B = rig.data.bones
    hip_y = (B[P + "LeftUpLeg"].head_local.y + B[P + "RightUpLeg"].head_local.y) / 2.0
    return Vector((0.0, hip_y, B[P + "Hips"].head_local.z))


def _knee_y(rig) -> float:
    B = rig.data.bones
    return (B[P + "LeftLeg"].head_local.y + B[P + "RightLeg"].head_local.y) / 2.0


def add_bones(rig, side_guard: bool = False) -> list:
    """加裙片骨（骨架空間，公分）；可選加入左右側護骨 SkirtSideL／SkirtSideR；回傳支點。"""
    piv = pivot(rig)
    bpy.ops.object.select_all(action="DESELECT")
    rig.select_set(True)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    eb = rig.data.edit_bones
    knee = Vector((0.0, _knee_y(rig), piv.z))
    added: list[str] = []
    for name in BONES.values():
        if name not in eb:
            b = eb.new(name)
            b.head = piv
            b.tail = knee
            b.roll = 0.0
            b.parent = eb[P + "Hips"]
            b.use_deform = True
            added.append(name)
    if FRONT_LOW not in eb:
        low = eb.new(FRONT_LOW)
        low.head = knee
        low.tail = knee + Vector((0.0, -20.0, 0.0))
        low.roll = 0.0
        low.parent = eb[BONES["front"]]
        low.use_deform = True
        added.append(FRONT_LOW)
    if side_guard:
        for key, side in (("side_l", "Left"), ("side_r", "Right")):
            name = SIDE_BONES[key]
            if name not in eb:
                up_h = eb[f"{P}{side}UpLeg"].head.copy()
                b = eb.new(name)
                b.head = Vector((up_h.x, piv.y, piv.z))
                b.tail = Vector((up_h.x, knee.y, piv.z))
                b.roll = 0.0
                b.parent = eb[P + "Hips"]
                b.use_deform = True
                added.append(name)
    bpy.ops.object.mode_set(mode="OBJECT")
    for name in (*BONES.values(), FRONT_LOW, *SIDE_BONES.values()):
        if name in rig.pose.bones:
            rig.pose.bones[name].rotation_mode = "QUATERNION"
    return [round(x, 1) for x in piv]


def _neighbors(me) -> list:
    nbr = [[] for _ in range(len(me.vertices))]
    for e in me.edges:
        a, b = e.vertices
        nbr[a].append(b)
        nbr[b].append(a)
    return nbr


def _smooth(a: np.ndarray, nbr: list) -> np.ndarray:
    for _ in range(SMOOTH_ITER):
        mean = np.array([a[n].mean() if n else a[i] for i, n in enumerate(nbr)])
        a = (1.0 - SMOOTH_FACTOR) * a + SMOOTH_FACTOR * mean
    return a


def _has_side_bones(rig) -> bool:
    return all(n in rig.data.bones for n in SIDE_BONES.values())


def weight_skirt(rig, mesh, body, apply: bool = True, side_guard: bool | None = None) -> tuple:
    """依靜止姿勢的位置把衣服的下襬交給裙片骨。回傳（各片的頂點數，裙片頂點的集合）；
    apply = False 只算不寫（量舊權重的穿模當對照）。"""
    use_side = _has_side_bones(rig) if side_guard is None else (bool(side_guard) and _has_side_bones(rig))
    inv = rig.matrix_world.inverted()
    piv = pivot(rig)
    bw = body.matrix_world
    tree = BVHTree.FromPolygons([bw @ v.co for v in body.data.vertices], [p.vertices[:] for p in body.data.polygons])
    me = mesh.data
    mw = mesh.matrix_world
    names = [g.name for g in mesh.vertex_groups]
    n = len(me.vertices)
    dist = np.zeros(n)
    loc = np.zeros((n, 3))
    rest_co = np.zeros((n, 3))
    arm = np.zeros(n, dtype=bool)
    for v in me.vertices:
        w = mw @ v.co
        rest_co[v.index] = tuple(w)
        hit = tree.find_nearest(w)
        dist[v.index] = (hit[3] if hit[0] is not None else 1.0) * 100.0  # 公尺 → 公分
        loc[v.index] = tuple(inv @ w)
        if v.groups:
            top = names[max(v.groups, key=lambda g: g.weight).group]
            arm[v.index] = any(k in top for k in ARM_KEYS)
    far = smoothstep(FAR_CM[0], FAR_CM[1], dist)
    height = smoothstep(HEIGHT_CM[0], HEIGHT_CM[1], loc[:, 1] - piv.y)
    off_x = loc[:, 0] - piv.x
    off_z = loc[:, 2] - piv.z
    rad = np.maximum(np.hypot(off_x, off_z), 1e-6)
    cos_f = off_z / rad
    cos_l = off_x / rad
    nbr = _neighbors(me)
    base = far * height * ~arm
    if use_side:
        wf = smoothstep(REGION_COS[0], min(REGION_COS[1], 0.50), cos_f)
        wb = smoothstep(0.15, 0.70, -cos_f)
        rem = np.clip(1.0 - wf - wb, 0.0, 1.0)
        wl = rem * smoothstep(-0.15, 0.25, cos_l)
        wr = rem * smoothstep(-0.15, 0.25, -cos_l)
        dsum = np.maximum(wf + wb + wl + wr, 1e-6)
        wf, wb, wl, wr = wf / dsum, wb / dsum, wl / dsum, wr / dsum
        parts = {
            "front": _smooth(base * wf, nbr),
            "back": _smooth(base * wb, nbr),
            "side_l": _smooth(base * wl, nbr),
            "side_r": _smooth(base * wr, nbr),
        }
    else:
        parts = {
            "front": _smooth(base * smoothstep(REGION_COS[0], REGION_COS[1], cos_f), nbr),
            "back": _smooth(base * smoothstep(REGION_COS[0], REGION_COS[1], -cos_f), nbr),
        }
    tot_arr = sum(parts.values())
    info = {k: int((arr > 0.5).sum()) for k, arr in parts.items()}
    skirt = {i for i in range(n) if tot_arr[i] > 0.5}
    if not apply:
        return info, skirt

    low_t = smoothstep(KNEE_BLEND_CM, -KNEE_BLEND_CM, loc[:, 1] - _knee_y(rig))
    targets = {
        BONES["front"]: parts["front"] * (1.0 - low_t),
        FRONT_LOW: parts["front"] * low_t,
        BONES["back"]: parts["back"],
    }
    if use_side:
        targets[SIDE_BONES["side_l"]] = parts["side_l"]
        targets[SIDE_BONES["side_r"]] = parts["side_r"]

    for name in targets:
        if mesh.vertex_groups.get(name) is None:
            mesh.vertex_groups.new(name=name)
    all_names = [g.name for g in mesh.vertex_groups]
    b_idx = {name: i for i, name in enumerate(all_names)}
    W = np.zeros((n, len(all_names)), dtype=np.float32)
    for v in me.vertices:
        for g in v.groups:
            W[v.index, g.group] = g.weight

    total = np.clip(tot_arr, 0.0, 1.0)
    scale = np.where(tot_arr > 1e-6, total / np.maximum(tot_arr, 1e-6), 0.0)
    W *= (1.0 - total)[:, None]
    for name, arr in targets.items():
        W[:, b_idx[name]] += arr * scale

    # 僅對中下段裙片（膝蓋上方 20 cm 以下）與側交界做距離加權完整權重平滑，
    # 保護腰帶下方到大腿根部的圍裙上緣不被 Hips 權重稀釋，同時不影響上衣腰襬
    if WEIGHT_SMOOTH_ITER > 0:
        knee_y = _knee_y(rig)
        smooth_top_y = knee_y + 20.0
        zone = (tot_arr > 0.05) & (dist > WEIGHT_SMOOTH_MIN_DIST_CM) & (loc[:, 1] < smooth_top_y)
        for _ in range(2):
            grown = zone.copy()
            for vi in np.flatnonzero(zone):
                for nb in nbr[vi]:
                    if dist[nb] > WEIGHT_SMOOTH_MIN_DIST_CM and loc[nb, 1] < (smooth_top_y + 2.0):
                        grown[nb] = True
            zone = grown
        zone_ids = np.flatnonzero(zone)
        for _ in range(WEIGHT_SMOOTH_ITER):
            W_new = W.copy()
            for vi in zone_ids:
                nbs = nbr[vi]
                if not nbs:
                    continue
                d_nb = np.linalg.norm(rest_co[nbs] - rest_co[vi], axis=1)
                inv_d = 1.0 / np.maximum(d_nb, 0.004)
                avg_w = (W[nbs] * inv_d[:, None]).sum(axis=0) / inv_d.sum()
                W_new[vi] = (1.0 - SMOOTH_FACTOR) * W[vi] + SMOOTH_FACTOR * avg_w
            W = W_new

    # 低權重裁除（< PRUNE_MIN）+ 嚴格每頂點最多 4 骨正規化
    if PRUNE_MIN > 0.0:
        max_w = W.max(axis=1, keepdims=True)
        W = np.where((W >= PRUNE_MIN) | (W >= max_w - 1e-7), W, 0.0)

    top_idx = np.argsort(-W, axis=1)[:, :MAX_INFLUENCES]
    kept = np.take_along_axis(W, top_idx, axis=1)
    s = kept.sum(axis=1, keepdims=True)
    kept = np.where(s > 1e-8, kept / np.maximum(s, 1e-8), 0.0)
    for v in me.vertices:
        i = v.index
        for g in list(v.groups):
            mesh.vertex_groups[g.group].remove([i])
        for k in range(MAX_INFLUENCES):
            val = float(kept[i, k])
            if val > 1e-4:
                mesh.vertex_groups[int(top_idx[i, k])].add([i], val, "REPLACE")
    return info, skirt


def _leg_angles_by_side(rig) -> dict[str, list[float]]:
    """左右兩腿各自膝蓋與腳踝相對髖關節往前擺的角度（度，骨盆靜止座標；正 = 往前）。"""
    hips = rig.pose.bones[P + "Hips"]
    rot = hips.matrix.to_3x3() @ rig.data.bones[P + "Hips"].matrix_local.to_3x3().inverted()
    inv = rot.inverted()
    out: dict[str, list[float]] = {}
    for side in ("Left", "Right"):
        hip = rig.pose.bones[P + side + "UpLeg"].head
        angs = []
        for pt in LEG_POINTS:
            d = inv @ (rig.pose.bones[P + side + pt].head - hip)
            angs.append(math.degrees(math.atan2(d.z, -d.y)))
        out[side] = angs
    return out


def _leg_angles(rig) -> list:
    by_side = _leg_angles_by_side(rig)
    return by_side["Left"] + by_side["Right"]


def bake(rig, act) -> dict:
    """逐格寫裙片骨（含選配左右側護骨）的旋轉。回傳各片的最大角度。"""
    use_side = _has_side_bones(rig)
    names = {**BONES, "low": FRONT_LOW}
    if use_side:
        names.update(SIDE_BONES)
    x_axis = {
        k: (rig.data.bones[n].matrix_local.to_3x3().inverted() @ Vector((1.0, 0.0, 0.0))).normalized()
        for k, n in names.items()
    }
    z_axis = {
        k: (rig.data.bones[n].matrix_local.to_3x3().inverted() @ Vector((0.0, 0.0, 1.0))).normalized()
        for k, n in names.items()
    }
    f0, f1 = (int(x) for x in act.frame_range)
    peak = {"front": 0.0, "back": 0.0}
    if use_side:
        peak["side_l"] = 0.0
        peak["side_r"] = 0.0
    for f in range(f0, f1 + 1):
        bpy.context.scene.frame_set(f)
        by_side = _leg_angles_by_side(rig)
        ang = by_side["Left"] + by_side["Right"]
        front_a = max(0.0, max(ang) - CLEAR_DEG["front"]) * GAIN["front"]
        back_a = max(0.0, -min(ang) - CLEAR_DEG["back"]) * GAIN["back"]
        low_a = -front_a * HANG
        for k, deg in (("front", -front_a), ("low", -low_a), ("back", back_a)):
            pbone = rig.pose.bones[names[k]]
            pbone.rotation_quaternion = Quaternion(x_axis[k], math.radians(deg))
            pbone.keyframe_insert("rotation_quaternion", frame=f, group=names[k])
        peak["front"] = max(peak["front"], front_a)
        peak["back"] = max(peak["back"], back_a)
        if use_side:
            for k, side, sign in (("side_l", "Left", 1.0), ("side_r", "Right", -1.0)):
                fwd, bwd = max(by_side[side]), min(by_side[side])
                if fwd > 0.0:
                    pitch = max(fwd * SIDE_FWD_GAIN, front_a * 0.35)
                else:
                    pitch = bwd * SIDE_BWD_GAIN
                # 僅在大跨步（超過起始門檻）時才微張，避免待機／施法時側襬外撐撞到手與法杖
                stride_drive = max(0.0, max(front_a, -bwd) - SIDE_FLARE_START_DEG)
                flare_mag = min(SIDE_FLARE_MAX_DEG, SIDE_FLARE_BASE + stride_drive * SIDE_FLARE_GAIN)
                flare = sign * flare_mag
                pbone = rig.pose.bones[names[k]]
                pbone.rotation_quaternion = Quaternion(z_axis[k], math.radians(flare)) @ Quaternion(
                    x_axis[k], math.radians(-pitch)
                )
                pbone.keyframe_insert("rotation_quaternion", frame=f, group=names[k])
                peak[k] = max(peak[k], abs(pitch))
    return {k: round(v, 1) for k, v in peak.items()}


def _poke_flags(points: list, verts: list, faces: list, center: Vector) -> list:
    """每個點是否在裙片外側超過 POKE_CM。外側 = 法線轉成「離身體中軸（center 的垂直線）往外」的那一邊，
    不靠面的繞向（減面後的網格繞向不一致）。"""
    tree = BVHTree.FromPolygons(verts, faces)
    centers = [sum((verts[i] for i in f), Vector()) / len(f) for f in faces]
    out = []
    for p in points:
        loc, n, idx, _ = tree.find_nearest(p, POKE_NEAR_CM / 100.0)
        if loc is None:
            out.append(False)
            continue
        radial = centers[idx] - center
        radial.z = 0.0
        if n.dot(radial) < 0.0:
            n = -n
        out.append((p - loc).dot(n) > POKE_CM / 100.0)
    return out


def leg_poke(rig, act, body, panels_by_mesh: list) -> dict:
    """腿的皮膚頂點跑到裙片外側（超過 POKE_CM）的比例；靜止姿勢就在外側的頂點（裙片邊緣旁的腿）不算。
    panels_by_mesh = [(網格, 裙片頂點集合)]（weight_skirt 的回傳）。"""
    names = [g.name for g in body.vertex_groups]
    legs = []
    for v in body.data.vertices:
        if v.groups:
            top = names[max(v.groups, key=lambda g: g.weight).group]
            if top.endswith(("UpLeg", "Leg")):
                legs.append(v.index)
    panels = [(m, [p.vertices[:] for p in m.data.polygons if all(i in skirt for i in p.vertices)]) for m, skirt in panels_by_mesh]
    panels = [(m, f) for m, f in panels if f]
    hips = rig.pose.bones[P + "Hips"]
    rest_center = rig.matrix_world @ hips.bone.head_local
    rest_pts = [body.matrix_world @ body.data.vertices[i].co for i in legs]
    at_rest = [False] * len(legs)
    for m, faces in panels:
        flags = _poke_flags(rest_pts, [m.matrix_world @ v.co for v in m.data.vertices], faces, rest_center)
        at_rest = [a or b for a, b in zip(at_rest, flags)]
    dg = bpy.context.evaluated_depsgraph_get()
    f0, f1 = (int(x) for x in act.frame_range)
    per_frame = []
    # 拉伸：衣服上碰到裙片頂點的邊，長度變成靜止的 1.5 倍以上的比例（權重交界被撕開時會升高）
    edges = []
    for m, skirt in panels_by_mesh:
        e = np.array([ed.vertices[:] for ed in m.data.edges if ed.vertices[0] in skirt or ed.vertices[1] in skirt], dtype=int)
        rest_co = np.array([tuple(m.matrix_world @ v.co) for v in m.data.vertices])
        if len(e):
            edges.append((m, e, np.linalg.norm(rest_co[e[:, 0]] - rest_co[e[:, 1]], axis=1)))
    stretch = []
    for f in range(f0, f1 + 1, CHECK_STRIDE):
        bpy.context.scene.frame_set(f)
        ev = body.evaluated_get(dg)
        pts = [body.matrix_world @ ev.data.vertices[i].co for i in legs]
        center = rig.matrix_world @ hips.head
        poked = [False] * len(legs)
        for m, faces in panels:
            em = m.evaluated_get(dg)
            flags = _poke_flags(pts, [m.matrix_world @ v.co for v in em.data.vertices], faces, center)
            poked = [a or b for a, b in zip(poked, flags)]
        per_frame.append(sum(1 for p, r in zip(poked, at_rest) if p and not r) / max(1, len(legs)))
        over, total = 0, 0
        for m, e, rest_len in edges:
            em = m.evaluated_get(dg)
            co = np.array([tuple(m.matrix_world @ v.co) for v in em.data.vertices])
            ratio = np.linalg.norm(co[e[:, 0]] - co[e[:, 1]], axis=1) / np.maximum(rest_len, 1e-6)
            over += int((ratio > 1.5).sum())
            total += len(e)
        stretch.append(over / max(1, total))
    return {
        "leg_poke_mean_pct": round(100.0 * sum(per_frame) / max(1, len(per_frame)), 1),
        "leg_poke_max_pct": round(100.0 * max(per_frame or [0.0]), 1),
        "legs_outside_at_rest": sum(at_rest),
        "stretch_over_1_5_max_pct": round(100.0 * max(stretch or [0.0]), 2),
    }
