"""角色試作：Mixamo 動作的修正層與檢查（pilot_export.py 匯出前逐個片段呼叫）。

Mixamo 的動作是給瘦的假人做的：手臂貼著身體走，穿上法袍與圍裙後手會陷進衣服裡；法術包的待機是彎腰的備戰姿勢
（2026-11-29 使用者試玩：「手都會在身體裡」「可以不要駝背嗎」「左手有拿杖」）。這裡在骨架上疊一層固定的修正，
每一格重新算、寫回關鍵影格，不手動調動作：

- lean_target_deg：先量這個片段「頭在骨盆前方」的平均前傾角，超過目標的部分平均分給 Spine、Spine1、Spine2 往後轉；
  頭的朝向保持原樣（差的角度一半給 Neck、一半給 Head），否則挺直後兩眼看天（2026-11-29 跑步）。
- head_pitch_deg：臉朝向的平均仰角（正 = 抬頭）調到這個值，差的角度固定加在每一格（Neck 四成、Head 六成），
  動作原本的點頭擺動不變。Mixamo 的待機下巴抬高、兩眼看著觀眾頭頂，從俯視鏡頭看是眼神放空（2026-11-29）。
- arm_out_deg：上臂繞胸口的前後軸往外張（左右對稱），讓手離開衣服。
- staff_left：左手改成固定的握杖姿勢（相對角色的正前方與世界的上，見 HEADING：上臂、前臂、手指的方向與掌心朝向，可逐片段指定），手指彎起來；
  在左手掌心放一個掛點 `staff_socket`（Y 軸 = 杖的方向 = 掌心 × 手指，也就是拇指那一側），
  Godot 匯入後是 LeftHand 底下的 BoneAttachment3D。杖相對手固定，所以杖的角度由手的朝向決定：
  手指往前略往上 → 杖頂略往後（待機、施法，杖底落在腳前）；手指往前下 → 杖頂往前（跑步時斜拿，杖底離開腳）。

骨架空間（Mixamo FBX 匯入後）：X = 角色的左、Y = 上、Z = 前，單位公分（骨架縮放 0.01）。

檢查（修正前後各量一次，寫進匯出報告）：
- lean_deg：頭在骨盆前方的平均前傾角。
- head_pitch_deg：臉朝向的平均仰角。
- arm_in_cloth：前臂與手的頂點在衣服或軀幹表面之下超過 1 cm 的比例（每格的平均、最大與最大的那一格）。
  衣服的袖子（權重主要在手臂骨頭上的面）不算：前臂本來就在袖子裡。
- staff_hits：杖的軸線上取樣點落在衣服或身體裡的格數。
"""

import math

import bpy
from mathutils import Matrix, Quaternion, Vector
from mathutils.bvhtree import BVHTree

P = "mixamorig:"
SPINE = ("Spine", "Spine1", "Spine2")
FINGERS = ("Index", "Middle", "Ring", "Pinky")
# 握杖姿勢的預設（朝向座標：X 左、Y 上、Z 前，見 heading_dir；左手）；staff_left 給字典時逐項覆寫（upper、fore、hand、palm）。
STAFF_POSE = {"upper": (0.18, -0.97, 0.10), "fore": (0.08, 0.05, 1.0), "hand": (0.0, 0.14, 1.0), "palm": (-1.0, 0.0, 0.0)}
# 手指每一節彎的角度（度）；拇指只彎後兩節。
FINGER_CURL_DEG = (70.0, 80.0, 55.0)
THUMB_CURL_DEG = (0.0, 30.0, 30.0)
# 掛點：手掌中心（手腕到中指根部的 55%）往掌心方向 2.5 cm。
GRIP_ALONG = 0.55
GRIP_PALM_CM = 2.5
# 檢查：表面之下超過這個距離算陷進去；只看離表面這麼近的頂點。
INSIDE_M = 0.01
NEAR_M = 0.05
CHECK_STRIDE = 2
STAFF_SAMPLES = 24
ARM_BONES = ("ForeArm", "Hand")


def pb(rig, name: str):
    return rig.pose.bones[P + name]


def rest(rig, name: str) -> Matrix:
    return rig.data.bones[P + name].matrix_local


def rest_rel(rig, name: str) -> Matrix:
    """子骨頭相對父骨頭的靜止變換（basis 為單位矩陣時，子 = 父的姿勢 @ 這個）。"""
    b = rig.data.bones[P + name]
    return b.parent.matrix_local.inverted() @ b.matrix_local


def pivot_rotation(pivot: Vector, axis: Vector, angle: float) -> Matrix:
    return Matrix.Translation(pivot) @ Matrix.Rotation(angle, 4, axis.normalized()) @ Matrix.Translation(-pivot)


def keep_head(pose: "PoseEdit", original: Matrix) -> None:
    """把頭轉回 original（骨架空間的 3×3）的朝向：一半給 Neck、剩下的給 Head。"""
    for bone, share in (("Neck", 0.5), ("Head", 1.0)):
        if bone not in pose.m:
            return
        now = pose.m["Head"].to_3x3()
        delta = (original @ now.inverted()).to_quaternion()
        part = Quaternion().slerp(delta, share)
        pivot = pose.m[bone].translation
        pose.apply(bone, Matrix.Translation(pivot) @ part.to_matrix().to_4x4() @ Matrix.Translation(-pivot))


def rest_delta(rig, pose: dict, name: str) -> Matrix:
    """骨頭目前相對靜止的旋轉（骨架空間）：把靜止時的方向轉成現在的方向。"""
    return pose[name].to_3x3() @ rest(rig, name).to_3x3().inverted()


def tracked_bones(rig) -> list:
    """會被修正或用來算修正的骨頭（父在前）。"""
    names = ["Hips", *SPINE, "Neck", "Head", "LeftShoulder", "LeftArm", "LeftForeArm", "LeftHand", "RightShoulder", "RightArm"]
    for f in FINGERS:
        names += [f"LeftHand{f}{i}" for i in (1, 2, 3)]
    names += [f"LeftHandThumb{i}" for i in (1, 2, 3)]
    return [n for n in names if P + n in rig.pose.bones]


def descendants(rig, name: str, names: list) -> list:
    root = rig.data.bones[P + name]
    return [n for n in names if n == name or root in rig.data.bones[P + n].parent_recursive]


class PoseEdit:
    """一格的姿勢：骨架空間矩陣，改父骨頭時子骨頭跟著動（不靠 depsgraph 重算）。"""

    def __init__(self, rig, names: list):
        self.rig = rig
        self.names = names
        self.m = {n: pb(rig, n).matrix.copy() for n in names}
        self.kids = {n: descendants(rig, n, names) for n in names}
        self.changed = set()

    def apply(self, name: str, world: Matrix) -> None:
        for n in self.kids[name]:
            self.m[n] = world @ self.m[n]
            self.changed.add(n)

    def set(self, name: str, matrix: Matrix) -> None:
        self.apply(name, matrix @ self.m[name].inverted())

    def from_parent(self, name: str, basis: Matrix = None) -> Matrix:
        """以父骨頭現在的姿勢、靜止關係與 basis 算出這根骨頭的矩陣。"""
        parent = self.rig.data.bones[P + name].parent.name[len(P):]
        m = self.m[parent] @ rest_rel(self.rig, name)
        return m @ basis if basis is not None else m

    def write(self, frame: int, prev_q: dict) -> None:
        """把改過的骨頭換回 basis，插入旋轉關鍵影格。"""
        for n in self.names:
            if n not in self.changed:
                continue
            b = pb(self.rig, n)
            parent = b.bone.parent.name[len(P):]
            parent_m = self.m[parent] if parent in self.m else b.parent.matrix
            basis = (parent_m @ rest_rel(self.rig, n)).inverted() @ self.m[n]
            q = basis.to_quaternion()
            if n in prev_q and q.dot(prev_q[n]) < 0.0:
                q.negate()
            prev_q[n] = q
            if b.rotation_mode == "QUATERNION":
                b.rotation_quaternion = q
                b.keyframe_insert("rotation_quaternion", frame=frame, group=b.name)
            else:
                b.rotation_euler = q.to_euler(b.rotation_mode)
                b.keyframe_insert("rotation_euler", frame=frame, group=b.name)


def travel_yaw(rig, act):
    """片段的根位移方向（度，0 = 角色的正前方 +Z）；位移不到 0.5 m（原地動作）時 None。要在拿掉根位移之前量。
    用來擋錯片段：2026-11-29 選的「sword and shield run (2)」其實是倒退跑（往 -Z 跑、腳尖朝 +Z）。"""
    f0, f1 = (int(x) for x in act.frame_range)
    hips = pb(rig, "Hips")
    bpy.context.scene.frame_set(f0)
    start = hips.head.copy()
    bpy.context.scene.frame_set(f1)
    drift = hips.head - start
    drift.y = 0.0
    if drift.length < 50.0:  # 公分
        return None
    return math.degrees(math.atan2(drift.x, drift.z))


# 握杖姿勢的參考方向：角色的正前方（模型 +Z，遊戲裡的面向）與世界的上。不用胸口或骨盆：
# 杖拿在身側，不該跟著軀幹與骨盆的扭轉晃；施法動作的骨盆會轉開 30～50°，跑步會左右扭 20°。
HEADING = Vector((0.0, 0.0, 1.0))


def heading_dir(heading: Vector, v) -> Vector:
    """朝向座標（X 左、Y = 世界的上、Z = heading）裡的方向 → 骨架空間。"""
    up = Vector((0.0, 1.0, 0.0))
    left = up.cross(heading)
    return (left * v[0] + up * v[1] + heading * v[2]).normalized()


def aim(matrix: Matrix, target: Vector, palm: Vector = None) -> Matrix:
    """把骨頭的 Y 軸轉向 target（最小擺動）；給 palm 時再繞 Y 轉，使 Z 軸朝 palm。"""
    rot = matrix.to_3x3()
    swing = rot.col[1].normalized().rotation_difference(target).to_matrix()
    rot = swing @ rot
    if palm is not None:
        y = rot.col[1].normalized()
        want = (palm - palm.dot(y) * y).normalized()
        z = rot.col[2].normalized()
        ang = z.angle(want)
        if z.cross(want).dot(y) < 0.0:
            ang = -ang
        rot = Matrix.Rotation(ang, 3, y) @ rot
    out = rot.to_4x4()
    out.translation = matrix.translation
    return out


def curl_sign(rig, first: str, tip: str, palm: Vector) -> float:
    """手指繞自己的 X 軸轉正角或負角，哪一個讓指尖往掌心靠。"""
    r = rest(rig, first)
    tip_local = r.inverted() @ rig.data.bones[P + tip].tail_local
    best = 1.0
    best_dot = -1e9
    for s in (1.0, -1.0):
        moved = r @ (Matrix.Rotation(math.radians(60.0) * s, 4, "X") @ tip_local)
        d = (moved - rig.data.bones[P + tip].tail_local).dot(palm)
        if d > best_dot:
            best, best_dot = s, d
    return best


def staff_hold(pose: PoseEdit, signs: dict, dirs: dict, heading: Vector) -> None:
    upper = pose.from_parent("LeftArm")
    upper.translation = pose.m["LeftArm"].translation
    pose.set("LeftArm", aim(upper, heading_dir(heading, dirs["upper"])))
    pose.set("LeftForeArm", aim(pose.from_parent("LeftForeArm"), heading_dir(heading, dirs["fore"])))
    hand = aim(pose.from_parent("LeftHand"), heading_dir(heading, dirs["hand"]), heading_dir(heading, dirs["palm"]))
    pose.set("LeftHand", hand)
    for f in FINGERS:
        for i, deg in enumerate(FINGER_CURL_DEG, start=1):
            n = f"LeftHand{f}{i}"
            if n in pose.m:
                rot = Matrix.Rotation(math.radians(deg) * signs[f], 4, "X")
                pose.set(n, pose.from_parent(n, rot))
    for i, deg in enumerate(THUMB_CURL_DEG, start=1):
        n = f"LeftHandThumb{i}"
        if n in pose.m and deg > 0.0:
            rot = Matrix.Rotation(math.radians(deg) * signs["Thumb"], 4, "X")
            pose.set(n, pose.from_parent(n, rot))


def finger_signs(rig) -> dict:
    palm = rest(rig, "LeftHand").to_3x3().col[2].normalized()
    signs = {f: curl_sign(rig, f"LeftHand{f}1", f"LeftHand{f}3", palm) for f in FINGERS}
    signs["Thumb"] = curl_sign(rig, "LeftHandThumb2", "LeftHandThumb3", palm)
    return signs


def fix_clip(rig, act, fix: dict, lean_deg: float) -> dict:
    """在 rig 目前的動作上疊修正並寫回關鍵影格。回傳實際用的角度。"""
    names = tracked_bones(rig)
    back = max(0.0, lean_deg - float(fix.get("lean_target_deg", 90.0)))
    arm_out = float(fix.get("arm_out_deg", 0.0))
    staff = bool(fix.get("staff_left", False))
    dirs = dict(STAFF_POSE)
    if isinstance(fix.get("staff_left"), dict):
        dirs.update({k: tuple(v) for k, v in fix["staff_left"].items()})
    signs = finger_signs(rig) if staff else {}
    heading = HEADING
    travel = travel_yaw(rig, act)
    nod = 0.0
    if "head_pitch_deg" in fix:
        nod = clip_head_pitch(rig, act) - float(fix["head_pitch_deg"])  # 正 = 要低頭的角度
        if abs(nod) < 1.0:
            nod = 0.0
    f0, f1 = (int(x) for x in act.frame_range)
    frames = []
    for f in range(f0, f1 + 1):
        bpy.context.scene.frame_set(f)
        pose = PoseEdit(rig, names)
        if back > 0.0:
            head = pose.m["Head"].to_3x3() if "Head" in pose.m else None
            for s in SPINE:
                axis = rest_delta(rig, pose.m, "Hips") @ Vector((1.0, 0.0, 0.0))
                pose.apply(s, pivot_rotation(pose.m[s].translation, axis, -math.radians(back) / len(SPINE)))
            if head is not None:
                keep_head(pose, head)
        if arm_out > 0.0:
            fwd = rest_delta(rig, pose.m, "Spine2") @ Vector((0.0, 0.0, 1.0))
            for side, sign in (("Left", 1.0), ("Right", -1.0)):
                if side == "Left" and staff:
                    continue
                n = f"{side}Arm"
                pose.apply(n, pivot_rotation(pose.m[n].translation, fwd, sign * math.radians(arm_out)))
        if staff:
            staff_hold(pose, signs, dirs, heading)
        if nod != 0.0:
            for bone, share in (("Neck", 0.4), ("Head", 0.6)):
                lat = rest_delta(rig, pose.m, "Head") @ Vector((1.0, 0.0, 0.0))
                pose.apply(bone, pivot_rotation(pose.m[bone].translation, lat, math.radians(nod) * share))
        frames.append((f, pose))
    prev_q = {}
    for f, pose in frames:
        pose.write(f, prev_q)
    out = {"lean_back_deg": round(back, 1), "arm_out_deg": arm_out, "staff_left": dirs if staff else False,
           "head_nod_deg": round(nod, 1)}
    if travel is not None:
        out["travel_yaw_deg"] = round(travel, 1)
        if abs(travel) > 30.0:
            print(f"[pilot_pose] 警告：{act.name} 的根位移往 {travel:.0f}°（不是往前），檢查是不是選錯片段", flush=True)
    return out


def straighten(rig, act, target_deg: float, passes: int = 3) -> list:
    """只挺直：轉 Spine 的支點不在骨盆，一次轉不到目標，量了再補（最多 passes 次，差 1° 以內停）。"""
    done = []
    for _ in range(passes):
        lean = clip_lean(rig, act)
        if lean - target_deg <= 1.0:
            break
        done.append(fix_clip(rig, act, {"lean_target_deg": target_deg}, lean)["lean_back_deg"])
    return done


def make_socket(rig, act) -> bpy.types.Object:
    """在左手掌心放杖的掛點（Empty，父 = LeftHand 骨頭）：Y = 掌心 × 手指（拇指那一側），Z = 手指。"""
    bpy.context.scene.frame_set(int(act.frame_range[0]))
    hand = pb(rig, "LeftHand").matrix
    mid = pb(rig, "LeftHandMiddle1").matrix.translation
    palm = hand.to_3x3().col[2].normalized()
    fingers = hand.to_3x3().col[1].normalized()
    grip = hand.translation.lerp(mid, GRIP_ALONG) + palm * GRIP_PALM_CM
    up = palm.cross(fingers).normalized()
    z = (fingers - fingers.dot(up) * up).normalized()
    x = up.cross(z).normalized()
    basis = Matrix((x, up, z)).transposed().to_4x4()
    basis.translation = grip
    empty = bpy.data.objects.new("staff_socket", None)
    bpy.context.scene.collection.objects.link(empty)
    empty.parent = rig
    empty.parent_type = "BONE"
    empty.parent_bone = P + "LeftHand"
    bpy.context.view_layer.update()
    empty.matrix_world = rig.matrix_world @ basis
    return empty


# ---------- 檢查 ----------


def lean_of(rig) -> float:
    P_ = rig.pose.bones
    up = Vector((0.0, 1.0, 0.0))
    hips = P_[P + "Hips"].head
    head = P_[P + "Head"].head
    lat = P_[P + "LeftUpLeg"].head - P_[P + "RightUpLeg"].head
    lat = (lat - lat.dot(up) * up).normalized()
    fwd = up.cross(lat)
    if fwd.dot(Vector((0.0, 0.0, 1.0))) < 0.0:
        fwd = -fwd
    return math.degrees(math.atan2((head - hips).dot(fwd), max((head - hips).dot(up), 1e-6)))


def head_pitch_of(rig) -> float:
    """臉的朝向（Head 骨靜止時的 +Z）的仰角，正 = 抬頭。"""
    m = rig.pose.bones[P + "Head"].matrix.to_3x3() @ rig.data.bones[P + "Head"].matrix_local.to_3x3().inverted()
    f = m @ Vector((0.0, 0.0, 1.0))
    return math.degrees(math.atan2(f.y, math.hypot(f.x, f.z)))


def clip_head_pitch(rig, act) -> float:
    f0, f1 = (int(x) for x in act.frame_range)
    vals = []
    for f in range(f0, f1 + 1):
        bpy.context.scene.frame_set(f)
        vals.append(head_pitch_of(rig))
    return sum(vals) / len(vals)


def clip_lean(rig, act) -> float:
    f0, f1 = (int(x) for x in act.frame_range)
    vals = []
    for f in range(f0, f1 + 1):
        bpy.context.scene.frame_set(f)
        vals.append(lean_of(rig))
    return sum(vals) / len(vals)


def evaluated(obj):
    dg = bpy.context.evaluated_depsgraph_get()
    ev = obj.evaluated_get(dg)
    mw = obj.matrix_world
    return [mw @ v.co for v in ev.data.vertices], [p.vertices[:] for p in ev.data.polygons]


def dominant(obj) -> list:
    names = [g.name for g in obj.vertex_groups]
    out = []
    for v in obj.data.vertices:
        out.append(names[max(v.groups, key=lambda g: g.weight).group].split(":")[-1] if v.groups else "")
    return out


def check_clip(rig, act, body, garments: list, socket=None, staff_len_m: float = 0.0, grip_m: float = 0.0) -> dict:
    dom = dominant(body)
    arm_idx = [i for i, n in enumerate(dom) if any(k in n for k in ARM_BONES)]
    arm_set = set(arm_idx)
    sleeves = []
    for g in garments:
        gd = dominant(g)
        sleeves.append({i for i, n in enumerate(gd) if any(k in n for k in ("Arm", "Hand"))})
    f0, f1 = (int(x) for x in act.frame_range)
    per_frame = []
    frame_ids = []
    staff_hits = 0
    frames = 0
    for f in range(f0, f1 + 1, CHECK_STRIDE):
        bpy.context.scene.frame_set(f)
        frames += 1
        bv, bp = evaluated(body)
        trees = [BVHTree.FromPolygons(bv, [p for p in bp if not any(i in arm_set for i in p)])]
        for g, sleeve in zip(garments, sleeves):
            gv, gp = evaluated(g)
            trees.append(BVHTree.FromPolygons(gv, [p for p in gp if not all(i in sleeve for i in p)]))
        inside = 0
        for i in arm_idx:
            for t in trees:
                loc, n, _, d = t.find_nearest(bv[i], NEAR_M)
                if loc is not None and (bv[i] - loc).dot(n) < -INSIDE_M:
                    inside += 1
                    break
        per_frame.append(inside / max(1, len(arm_idx)))
        frame_ids.append(f)
        if socket is not None and staff_len_m > 0.0:
            m = socket.matrix_world
            axis = m.to_3x3().col[1].normalized()
            base = m.translation - axis * grip_m
            hit = False
            for k in range(STAFF_SAMPLES):
                p = base + axis * (staff_len_m * k / (STAFF_SAMPLES - 1))
                for t in trees:
                    loc, n, _, d = t.find_nearest(p, NEAR_M)
                    if loc is not None and (p - loc).dot(n) < -INSIDE_M:
                        hit = True
                        break
                if hit:
                    break
            staff_hits += int(hit)
    return {
        "lean_deg": round(clip_lean(rig, act), 1),
        "head_pitch_deg": round(clip_head_pitch(rig, act), 1),
        "arm_in_cloth_mean_pct": round(100.0 * sum(per_frame) / max(1, len(per_frame)), 1),
        "arm_in_cloth_max_pct": round(100.0 * max(per_frame or [0.0]), 1),
        "arm_in_cloth_worst_frame": frame_ids[per_frame.index(max(per_frame))] if per_frame else None,
        "staff_hit_frames": f"{staff_hits}/{frames}" if socket is not None else None,
    }


# ---------- 自動解穿模 ----------

DECLIP_STRIDE = 2
DECLIP_MARGIN_M = 0.015
DECLIP_FALLOFF = (1.0, 0.8, 0.5, 0.2)  # 相鄰取樣格的修正比例（緩入緩出，不降低峰值）
DECLIP_PASSES = 6
DECLIP_MAX_DEG = 35.0
# 解穿模的量測範圍比檢查大：陷進去超過 5 cm 的頂點在 NEAR_M 內找不到表面，會被當成沒穿。
DECLIP_NEAR_M = 0.10
# 陷進去超過這個深度才推：手自然垂下時會貼著外套下襬（1 cm 內），推開反而像稻草人（2026-11-29 待機）。
DECLIP_DEPTH_M = 0.015


def _arm_trees(body, garments, arm_set, sleeves):
    bv, bp = evaluated(body)
    trees = [BVHTree.FromPolygons(bv, [p for p in bp if not any(i in arm_set for i in p)])]
    for g, sleeve in zip(garments, sleeves):
        gv, gp = evaluated(g)
        trees.append(BVHTree.FromPolygons(gv, [p for p in gp if not all(i in sleeve for i in p)]))
    return bv, trees


def declip_arms(rig, act, body, garments, sides: list) -> dict:
    """手或前臂陷進衣服、軀幹時，把上臂繞肩膀轉，讓陷進去的部分沿表面法線退出來（加 1.5 cm）：
    推的方向 = 從身體中軸（骨盆到脖子的直線）水平往外指向陷進去部分的重心，推的距離 = 最深的深度。
    （用表面法線會在衣襬一帶來回彈：外套前襟、圍裙、褲子幾層疊在一起，最近的面常是錯的那一層。）
    每隔 DECLIP_STRIDE 格量一次，修正量往前後擴散（DECLIP_FALLOFF）再內插到每一格，量完再修，最多 DECLIP_PASSES 次。"""
    dom = dominant(body)
    side_idx = {s: [i for i, n in enumerate(dom) if n.startswith(s) and any(k in n for k in ARM_BONES)] for s in sides}
    arm_set = {i for ids in side_idx.values() for i in ids}
    sleeves = []
    for g in garments:
        gd = dominant(g)
        sleeves.append({i for i, n in enumerate(gd) if any(k in n for k in ("Arm", "Hand"))})
    to_arm = rig.matrix_world.inverted()
    f0, f1 = (int(x) for x in act.frame_range)
    samples = list(range(f0, f1 + 1, DECLIP_STRIDE))
    if samples[-1] != f1:
        samples.append(f1)
    names = tracked_bones(rig)
    report = {"passes": []}
    for _ in range(DECLIP_PASSES):
        need = {s: {} for s in sides}
        worst = 0.0
        for f in samples:
            bpy.context.scene.frame_set(f)
            bv, trees = _arm_trees(body, garments, arm_set, sleeves)
            for s in sides:
                deepest = 0.0
                push = Vector((0.0, 0.0, 0.0))
                centroid = Vector((0.0, 0.0, 0.0))
                weight = 0.0
                for i in side_idx[s]:
                    for t in trees:
                        loc, n, _, d = t.find_nearest(bv[i], DECLIP_NEAR_M)
                        if loc is None:
                            continue
                        depth = -(bv[i] - loc).dot(n)
                        if depth > DECLIP_DEPTH_M:
                            deepest = max(deepest, depth)
                            push += n * depth
                            centroid += bv[i] * depth
                            weight += depth
                            break
                if weight <= 0.0 or push.length < 1e-9:
                    continue
                worst = max(worst, deepest)
                shoulder = rig.matrix_world @ pb(rig, f"{s}Arm").head
                point = centroid / weight
                hips = rig.matrix_world @ pb(rig, "Hips").head
                neck = rig.matrix_world @ pb(rig, "Neck").head
                axis_dir = (neck - hips).normalized()
                rel = point - hips
                radial = rel - rel.dot(axis_dir) * axis_dir
                if radial.length < 1e-6:
                    continue
                r = point - shoulder
                v = radial.normalized() * (deepest + DECLIP_MARGIN_M)
                axis = r.cross(v)
                if axis.length < 1e-9 or r.length < 1e-6:
                    continue
                angle = min(v.length / r.length, math.radians(DECLIP_MAX_DEG))
                axis_arm = (to_arm.to_3x3() @ axis).normalized()
                need[s][f] = axis_arm * angle
        report["passes"].append(round(worst * 100.0, 1))
        if not any(need.values()):
            break
        per_frame = {s: _spread(need[s], samples, f0, f1) for s in sides}
        frames = []
        for f in range(f0, f1 + 1):
            if not any(per_frame[s][f].length > 1e-6 for s in sides):
                continue
            bpy.context.scene.frame_set(f)
            pose = PoseEdit(rig, names)
            for s in sides:
                rv = per_frame[s][f]
                if rv.length > 1e-6:
                    n = f"{s}Arm"
                    pose.apply(n, pivot_rotation(pose.m[n].translation, rv.normalized(), rv.length))
            frames.append((f, pose))
        prev_q = {}
        for f, pose in frames:
            pose.write(f, prev_q)
    report["worst_depth_cm_by_pass"] = report.pop("passes")
    return report


def _spread(need: dict, samples: list, f0: int, f1: int) -> dict:
    """取樣格的旋轉向量 → 每一格：先往鄰近取樣格擴散（取量大的），再線性內插。"""
    spread = {}
    for k, f in enumerate(samples):
        best = Vector((0.0, 0.0, 0.0))
        for j, g in enumerate(samples):
            dist = abs(j - k)
            if g in need and dist < len(DECLIP_FALLOFF):
                cand = need[g] * DECLIP_FALLOFF[dist]
                if cand.length > best.length:
                    best = cand
        spread[f] = best
    out = {}
    for f in range(f0, f1 + 1):
        lo = max(g for g in samples if g <= f)
        hi = min(g for g in samples if g >= f)
        t = 0.0 if hi == lo else (f - lo) / (hi - lo)
        out[f] = spread[lo].lerp(spread[hi], t)
    return out
