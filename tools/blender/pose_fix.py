"""角色動作重定向、修正層、雙手掛點、離線單臂手持軌道與次級骨烘焙（配方驅動）。

用法：
    blender --background --factory-startup --python tools/blender/pose_fix.py -- <char_recipe.json> [--art-source <dir>]
"""

import json
import math
import pathlib
import sys
from typing import Any

sys.dont_write_bytecode = True

import bpy  # noqa: E402
from mathutils import Euler, Matrix, Vector  # noqa: E402
from mathutils.bvhtree import BVHTree  # noqa: E402

BLENDER_DIR = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(BLENDER_DIR))
sys.path.insert(0, str(BLENDER_DIR.parent / "pipeline"))

import normalize as nm  # noqa: E402
import pilot_export as pe  # noqa: E402
import pilot_pose as pp  # noqa: E402
import recipe as pr  # noqa: E402
import retarget_anim as ra  # noqa: E402
import secondary_bones as sb  # noqa: E402

P = pp.P
# 依掌骨弧度分指捲曲（MCP、PIP、DIP 度），貼合細木杖圓柱握把
FINGER_CURL_BY_NAME: dict[str, tuple[float, float, float]] = {
    "Index": (26.0, 66.0, 70.0),
    "Middle": (30.0, 68.0, 70.0),
    "Ring": (18.0, 56.0, 56.0),
    "Pinky": (8.0, 46.0, 46.0),
}
# 右手大拇指對掌跨壓食指／中指中節背面（度，XYZ 局部歐拉角）；左手自動鏡像為 (rx, -ry, -rz)
THUMB_WRAP_EULER_DEG = (
    (26.0, -18.0, 14.0),
    (-20.0, 0.0, 12.0),
    (-28.0, 0.0, 10.0),
)
STAFF_POSE_R = {
    "upper": (-0.18, -0.97, 0.10),
    "fore": (-0.08, 0.05, 1.0),
    "hand": (0.0, 0.14, 1.0),
    "palm": (1.0, 0.0, 0.0),
}
STAFF_POSE_L = dict(pp.STAFF_POSE)


def log(msg: str) -> None:
    print(f"[pose_fix] {msg}", flush=True)


def _part_recipe_paths(char_rec: dict[str, Any], slots: tuple[str, ...] = ("top", "bottom", "shoes")) -> list[pathlib.Path]:
    parts_cfg = char_rec.get("parts", {})
    out: list[pathlib.Path] = []
    for key in slots:
        val = parts_cfg.get(key)
        if isinstance(val, str) and val:
            out.append(pathlib.Path(val))
        elif isinstance(val, list):
            out.extend(pathlib.Path(x) for x in val if isinstance(x, str) and x)
    return out


def create_sockets(rig: bpy.types.Object, sockets_cfg: list[dict[str, Any]]) -> dict[str, bpy.types.Object]:
    """於靜止骨架建立標準化掛點（Blender +Z = 拇指方向 → glTF +Y；Blender -Y = 掌背方向 → glTF +Z）。"""
    for pb in rig.pose.bones:
        pb.matrix_basis.identity()
    bpy.context.view_layer.update()

    created: dict[str, bpy.types.Object] = {}
    for spec in sockets_cfg:
        name = str(spec["name"])
        bone_name = str(spec["bone"])
        if bone_name not in rig.data.bones:
            log(f"略過不存在的掛點骨頭：{bone_name}")
            continue

        if bone_name.endswith(("RightHand", "LeftHand")):
            side = "Right" if bone_name.endswith("RightHand") else "Left"
            hand_m = rig.data.bones[bone_name].matrix_local
            mid_m = rig.data.bones[f"{P}{side}HandMiddle1"].matrix_local
            palm = hand_m.to_3x3().col[2].normalized()
            fingers = hand_m.to_3x3().col[1].normalized()
            along = float(spec.get("along", pp.GRIP_ALONG))
            palm_cm = float(spec.get("palm_cm", pp.GRIP_PALM_CM))
            grip = hand_m.translation.lerp(mid_m.translation, along) + palm * palm_cm
            thumb_up = (fingers.cross(palm) if side == "Right" else palm.cross(fingers)).normalized()
            outward = (-palm - (-palm).dot(thumb_up) * thumb_up).normalized()
            x_axis = thumb_up.cross(outward).normalized()
            # Blender Z-up 基底 (X=x_axis, Y=-outward=palm, Z=thumb_up) → 匯出 glTF 後 (+Y=拇指朝上, +Z=掌背朝外)
            basis = Matrix((x_axis, -outward, thumb_up)).transposed().to_4x4()
            basis.translation = grip
        else:
            basis = rig.data.bones[bone_name].matrix_local.copy()
            off = spec.get("offset_cm", [0.0, 0.0, 0.0])
            basis.translation = basis.translation + Vector((float(off[0]), float(off[1]), float(off[2])))

        empty = bpy.data.objects.new(name, None)
        bpy.context.scene.collection.objects.link(empty)
        empty.parent = rig
        empty.parent_type = "BONE"
        empty.parent_bone = bone_name
        bpy.context.view_layer.update()
        empty.matrix_world = rig.matrix_world @ basis
        created[name] = empty
    log(f"已建立掛點：{list(created.keys())}")
    return created


def _side_finger_signs(rig: bpy.types.Object, side: str) -> dict[str, float]:
    palm = pp.rest(rig, f"{side}Hand").to_3x3().col[2].normalized()
    signs = {f: pp.curl_sign(rig, f"{side}Hand{f}1", f"{side}Hand{f}3", palm) for f in pp.FINGERS}
    signs["Thumb"] = pp.curl_sign(rig, f"{side}HandThumb2", f"{side}HandThumb3", palm)
    return signs


def _side_arm_bones(rig: bpy.types.Object, side: str) -> list[str]:
    names = [f"{side}Shoulder", f"{side}Arm", f"{side}ForeArm", f"{side}Hand"]
    for f in pp.FINGERS:
        names += [f"{side}Hand{f}{i}" for i in (1, 2, 3)]
    names += [f"{side}HandThumb{i}" for i in (1, 2, 3)]
    return [n for n in names if P + n in rig.pose.bones]


def _apply_side_hold_pose(
    pose: pp.PoseEdit,
    side: str,
    signs: dict[str, float],
    dirs: dict[str, tuple[float, float, float]] | None,
    heading: Vector,
    curl_only: bool = False,
) -> None:
    if not curl_only and dirs is not None:
        upper = pose.from_parent(f"{side}Arm")
        upper.translation = pose.m[f"{side}Arm"].translation
        pose.set(f"{side}Arm", pp.aim(upper, pp.heading_dir(heading, dirs["upper"])))
        fore_dir = pp.heading_dir(heading, dirs["fore"])
        palm_dir = pp.heading_dir(heading, dirs["palm"])
        fore_base = pp.aim(pose.from_parent(f"{side}ForeArm"), fore_dir)
        if abs(fore_dir.dot(palm_dir)) < 0.98:
            # 將前臂旋前／旋後 65% 的軸向扭轉分攤到 ForeArm，避免全部扭轉集中在手腕關節
            fore_full = pp.aim(pose.from_parent(f"{side}ForeArm"), fore_dir, palm_dir)
            fore_q = fore_base.to_quaternion().slerp(fore_full.to_quaternion(), 0.65)
            fore_m = fore_q.to_matrix().to_4x4()
            fore_m.translation = fore_base.translation
            pose.set(f"{side}ForeArm", fore_m)
        else:
            pose.set(f"{side}ForeArm", fore_base)
        hand = pp.aim(
            pose.from_parent(f"{side}Hand"),
            pp.heading_dir(heading, dirs["hand"]),
            palm_dir,
        )
        pose.set(f"{side}Hand", hand)
    for f in pp.FINGERS:
        for i, deg in enumerate(FINGER_CURL_BY_NAME[f], start=1):
            n = f"{side}Hand{f}{i}"
            if n in pose.m:
                rot = Matrix.Rotation(math.radians(deg) * signs[f], 4, "X")
                pose.set(n, pose.from_parent(n, rot))
    sgn = 1.0 if side == "Right" else -1.0
    for i, (rx, ry, rz) in enumerate(THUMB_WRAP_EULER_DEG, start=1):
        n = f"{side}HandThumb{i}"
        if n in pose.m:
            rot = Euler(
                (math.radians(rx), math.radians(ry * sgn), math.radians(rz * sgn)),
                "XYZ",
            ).to_matrix().to_4x4()
            pose.set(n, pose.from_parent(n, rot))


def apply_arm_hold(
    rig: bpy.types.Object,
    act: bpy.types.Action,
    side: str,
    spec: Any,
) -> dict[str, Any] | str:
    """對目前掛載的動作逐格覆寫單手握持姿勢（或僅捲曲手指 curl_only）。"""
    curl_only = spec == "curl_only"
    default_dirs = STAFF_POSE_R if side == "Right" else STAFF_POSE_L
    dirs: dict[str, tuple[float, float, float]] | None = None
    if not curl_only:
        dirs = dict(default_dirs)
        if isinstance(spec, dict):
            dirs.update({k: tuple(float(x) for x in v) for k, v in spec.items()})

    names = ["Hips", *pp.SPINE, *_side_arm_bones(rig, side)]
    names = [n for n in names if P + n in rig.pose.bones]
    signs = _side_finger_signs(rig, side)
    f0, f1 = int(act.frame_range[0]), int(act.frame_range[1])
    frames = []
    for f in range(f0, f1 + 1):
        bpy.context.scene.frame_set(f)
        pose = pp.PoseEdit(rig, names)
        _apply_side_hold_pose(pose, side, signs, dirs, pp.HEADING, curl_only=curl_only)
        frames.append((f, pose))
    prev_q: dict[str, Any] = {}
    for f, pose in frames:
        pose.write(f, prev_q)
    return "curl_only" if curl_only else {k: list(v) for k, v in (dirs or {}).items()}


def bake_hand_layer_action(
    rig: bpy.types.Object,
    base_act: bpy.types.Action,
    base_slot: Any,
    track_name: str,
    side: str,
    dirs_raw: dict[str, Any],
) -> tuple[bpy.types.Action, Any]:
    """依基礎動作每格的肩膀姿勢，烘焙等長且僅含單臂骨鏈的獨立 Action（如 idle@hand_l_shield）。"""
    dirs = {k: tuple(float(x) for x in v) for k, v in dirs_raw.items()}
    rig.animation_data.action = base_act
    if base_slot is not None:
        rig.animation_data.action_slot = base_slot

    arm_bones = _side_arm_bones(rig, side)
    names = ["Hips", *pp.SPINE, *arm_bones]
    names = [n for n in names if P + n in rig.pose.bones]
    write_bones = [n for n in arm_bones if n != f"{side}Shoulder"]
    signs = _side_finger_signs(rig, side)
    f0, f1 = int(base_act.frame_range[0]), int(base_act.frame_range[1])

    # 先讀取基礎動作每格的姿態並計算單臂目標旋轉
    key_data: list[tuple[int, dict[str, Any]]] = []
    prev_q: dict[str, Any] = {}
    for f in range(f0, f1 + 1):
        bpy.context.scene.frame_set(f)
        pose = pp.PoseEdit(rig, names)
        _apply_side_hold_pose(pose, side, signs, dirs, pp.HEADING, curl_only=False)
        frame_quats: dict[str, Any] = {}
        for n in write_bones:
            if n not in pose.changed:
                continue
            b = pp.pb(rig, n)
            parent = b.bone.parent.name[len(P) :]
            parent_m = pose.m[parent] if parent in pose.m else b.parent.matrix
            basis = (parent_m @ pp.rest_rel(rig, n)).inverted() @ pose.m[n]
            q = basis.to_quaternion().normalized()
            if n in prev_q and q.dot(prev_q[n]) < 0.0:
                q.negate()
            prev_q[n] = q
            frame_quats[n] = q
        key_data.append((f, frame_quats))

    # 寫入全新單臂 Action（絕不寫任何軀幹／腿／另一臂的關鍵影格）
    layer_act = bpy.data.actions.new(name=track_name)
    rig.animation_data.action = layer_act
    for n in write_bones:
        pp.pb(rig, n).rotation_mode = "QUATERNION"
    for f, fquats in key_data:
        for n, q in fquats.items():
            b = pp.pb(rig, n)
            b.rotation_quaternion = q
            b.keyframe_insert("rotation_quaternion", frame=f, group=b.name)
    layer_slot = getattr(rig.animation_data, "action_slot", None)
    rig.animation_data.action = None
    return layer_act, layer_slot


def check_staff_hits(
    act: bpy.types.Action,
    body: bpy.types.Object,
    garments: list[bpy.types.Object],
    socket_obj: bpy.types.Object,
    staff_len_m: float,
    grip_m: float,
    axis_col: int = 2,
) -> str:
    """以掛點指定軸向（新標準為 Blender +Z = col 2）量測法杖穿進身體或衣服的格數。"""
    dom = pp.dominant(body)
    arm_set = {i for i, n in enumerate(dom) if any(k in n for k in pp.ARM_BONES)}
    sleeves = [{i for i, n in enumerate(pp.dominant(g)) if any(k in n for k in ("Arm", "Hand"))} for g in garments]
    f0, f1 = int(act.frame_range[0]), int(act.frame_range[1])
    hits = 0
    frames = 0
    for f in range(f0, f1 + 1, pp.CHECK_STRIDE):
        bpy.context.scene.frame_set(f)
        frames += 1
        bv, bp = pp.evaluated(body)
        trees = [BVHTree.FromPolygons(bv, [p for p in bp if not any(i in arm_set for i in p)])]
        for g, sleeve in zip(garments, sleeves):
            gv, gp = pp.evaluated(g)
            trees.append(BVHTree.FromPolygons(gv, [p for p in gp if not all(i in sleeve for i in p)]))
        m = socket_obj.matrix_world
        axis = m.to_3x3().col[axis_col].normalized()
        base = m.translation - axis * grip_m
        hit = False
        for k in range(pp.STAFF_SAMPLES):
            p = base + axis * (staff_len_m * k / (pp.STAFF_SAMPLES - 1))
            for t in trees:
                loc, n, _, _ = t.find_nearest(p, pp.NEAR_M)
                if loc is not None and (p - loc).dot(n) < -pp.INSIDE_M:
                    hit = True
                    break
            if hit:
                break
        hits += int(hit)
    return f"{hits}/{frames}"


def _ease_weight(u: float, kind: str) -> float:
    u = max(0.0, min(1.0, u))
    if kind == "snap_out":
        # 快速向前猛彈：前段急加速、頂點收束
        return 1.0 - (1.0 - u) ** 3
    if kind == "snap_in":
        return u ** 2 * (2.0 - u)
    # 預設平滑緩入緩出（Hermite smoothstep）
    return u * u * (3.0 - 2.0 * u)


def _sample_procedural_kf(keyframes: list[dict[str, Any]], t: float) -> dict[str, Any]:
    """於程序化動作的關鍵影格清單中依時間比例 t（0～1）內插脊椎角與右手姿勢。"""
    kfs = sorted(keyframes, key=lambda k: float(k["t"]))
    if t <= float(kfs[0]["t"]):
        return kfs[0]
    if t >= float(kfs[-1]["t"]):
        return kfs[-1]
    a, b = kfs[0], kfs[-1]
    for i in range(len(kfs) - 1):
        if float(kfs[i]["t"]) <= t <= float(kfs[i + 1]["t"]):
            a, b = kfs[i], kfs[i + 1]
            break
    span = max(float(b["t"]) - float(a["t"]), 1e-6)
    w = _ease_weight((t - float(a["t"])) / span, str(b.get("ease", "smooth")))

    def lerp_f(key: str, default: float = 0.0) -> float:
        return float(a.get(key, default)) * (1.0 - w) + float(b.get(key, default)) * w

    sr_a = a.get("staff_right", {})
    sr_b = b.get("staff_right", {})
    sr_out: dict[str, tuple[float, float, float]] = {}
    for part in ("upper", "fore", "hand", "palm"):
        va = Vector(tuple(float(x) for x in sr_a[part])).normalized()
        vb = Vector(tuple(float(x) for x in sr_b[part])).normalized()
        vm = va.lerp(vb, w)
        if vm.length < 1e-6:
            vm = vb
        else:
            vm.normalize()
        sr_out[part] = (vm.x, vm.y, vm.z)
    return {
        "spine_pitch_deg": lerp_f("spine_pitch_deg", 0.0),
        "spine_yaw_deg": lerp_f("spine_yaw_deg", 0.0),
        "staff_right": sr_out,
    }


def build_procedural_clip(
    rig: bpy.types.Object,
    clip_name: str,
    base_act: bpy.types.Action,
    base_slot: Any,
    clip_spec: dict[str, Any],
) -> tuple[bpy.types.Action, Any, dict[str, Any]]:
    """以已完成校準的基礎動作（如 idle）前段為底，逐格烘焙快速前揮施法動作（保持左手與雙腳平穩）。"""
    n_frames = max(int(clip_spec.get("frames", 25)), 5)
    keyframes = list(clip_spec.get("keyframes", []))
    if not keyframes:
        raise ValueError(f"procedural_from_clip 缺少 keyframes：{clip_name}")

    # 先從基礎動作讀取前 n_frames 格的全身骨骼狀態（左手與下半身原樣保留）
    rig.animation_data.action = base_act
    if base_slot is not None:
        rig.animation_data.action_slot = base_slot
    f_base0 = int(base_act.frame_range[0])
    f_base1 = int(base_act.frame_range[1])

    all_bones = [b.name for b in rig.pose.bones]
    edit_names = ["Hips", *pp.SPINE, "Neck", "Head", *_side_arm_bones(rig, "Right")]
    edit_names = [n for n in edit_names if P + n in rig.pose.bones]
    signs_r = _side_finger_signs(rig, "Right")

    sampled: list[tuple[int, dict[str, Any], Vector, dict[str, Any]]] = []
    for idx in range(n_frames):
        src_f = min(f_base0 + idx, f_base1)
        bpy.context.scene.frame_set(src_f)
        # 擷取基礎動作全部骨頭的局部旋轉與 Hips 位移
        base_quats: dict[str, Any] = {}
        for bname in all_bones:
            pb = rig.pose.bones[bname]
            if pb.rotation_mode == "QUATERNION":
                base_quats[bname] = pb.rotation_quaternion.copy()
            else:
                base_quats[bname] = pb.rotation_euler.to_quaternion()
        hips_loc = rig.pose.bones[P + "Hips"].location.copy()

        # 於骨架空間套用上半身微前傾／微轉體（頭與視線保持看向前方）與右手快速揮杖
        t = idx / max(n_frames - 1, 1)
        kf = _sample_procedural_kf(keyframes, t)
        pose = pp.PoseEdit(rig, edit_names)
        orig_head = pose.m["Head"].to_3x3().copy() if "Head" in pose.m else None

        pitch_deg = float(kf.get("spine_pitch_deg", 0.0))
        yaw_deg = float(kf.get("spine_yaw_deg", 0.0))
        if abs(pitch_deg) > 1e-4:
            lat_axis = pp.rest_delta(rig, pose.m, "Hips") @ Vector((1.0, 0.0, 0.0))
            for s in pp.SPINE:
                pose.apply(
                    s,
                    pp.pivot_rotation(pose.m[s].translation, lat_axis, math.radians(pitch_deg) / len(pp.SPINE)),
                )
        if abs(yaw_deg) > 1e-4:
            up_axis = Vector((0.0, 1.0, 0.0))
            for s in pp.SPINE:
                pose.apply(
                    s,
                    pp.pivot_rotation(pose.m[s].translation, up_axis, math.radians(yaw_deg) / len(pp.SPINE)),
                )
        if orig_head is not None and (abs(pitch_deg) > 1e-4 or abs(yaw_deg) > 1e-4):
            pp.keep_head(pose, orig_head)

        _apply_side_hold_pose(pose, "Right", signs_r, kf["staff_right"], pp.HEADING, curl_only=False)

        # 將修改後的骨頭換回局部四元數並覆蓋 base_quats
        for n in edit_names:
            if n not in pose.changed:
                continue
            b = pp.pb(rig, n)
            parent = b.bone.parent.name[len(P) :]
            parent_m = pose.m[parent] if parent in pose.m else b.parent.matrix
            basis = (parent_m @ pp.rest_rel(rig, n)).inverted() @ pose.m[n]
            base_quats[P + n] = basis.to_quaternion().normalized()
        sampled.append((idx + 1, base_quats, hips_loc, kf))

    new_act = bpy.data.actions.new(name=clip_name)
    rig.animation_data.action = new_act
    for bname in all_bones:
        rig.pose.bones[bname].rotation_mode = "QUATERNION"
    prev_q: dict[str, Any] = {}
    for frame_i, quats, hips_loc, _ in sampled:
        hips_pb = rig.pose.bones[P + "Hips"]
        hips_pb.location = hips_loc
        hips_pb.keyframe_insert("location", frame=frame_i, group=hips_pb.name)
        for bname, q in quats.items():
            q_use = q.copy()
            if bname in prev_q and q_use.dot(prev_q[bname]) < 0.0:
                q_use.negate()
            prev_q[bname] = q_use
            pb = rig.pose.bones[bname]
            pb.rotation_quaternion = q_use
            pb.keyframe_insert("rotation_quaternion", frame=frame_i, group=pb.name)
    new_slot = getattr(rig.animation_data, "action_slot", None)
    info = {
        "procedural_from": str(clip_spec.get("base_clip", "idle")),
        "frames": [1, n_frames],
        "keyframes": len(keyframes),
    }
    return new_act, new_slot, info


def _push_nla_track(rig: bpy.types.Object, track_name: str, act: bpy.types.Action, slot: Any) -> None:
    track = rig.animation_data.nla_tracks.new()
    track.name = track_name
    strip = track.strips.new(track_name, int(act.frame_range[0]), act)
    if slot is not None and hasattr(strip, "action_slot"):
        strip.action_slot = slot
    track.mute = False


def main() -> int:
    argv = sys.argv[sys.argv.index("--") + 1 :]
    recipe_path = pathlib.Path(argv[0]).resolve()
    art_override = argv[2] if len(argv) >= 3 and argv[1] == "--art-source" else None
    loaded = pr.load_recipe(recipe_path, art_source_override=art_override)
    rec = loaded["recipe"]
    meta = loaded["meta"]
    proj = pathlib.Path(meta["project_root"])
    work = pathlib.Path(meta["work_dir"])
    shared_dir = nm.shared_body_dir(loaded)

    rig_id = rec["skeleton"]["rig_id"]
    anim_dir = work / "anim"
    anim_dir.mkdir(parents=True, exist_ok=True)
    out_blend = anim_dir / f"{rig_id}_anims.blend"
    report_path = anim_dir / "export_report.json"

    bpy.ops.wm.open_mainfile(filepath=str(shared_dir / "rig_template.blend"))
    rig = bpy.data.objects["rig"]
    mbody = bpy.data.objects.get("mixamo_body_ref")
    if mbody is not None:
        bpy.data.objects.remove(mbody, do_unlink=True)

    # 先於靜止姿建立全部標準掛點（socket_hand_r、socket_hand_l、socket_head）
    sockets = create_sockets(rig, rec.get("skeleton", {}).get("sockets", []))

    # 附加已綁骨的 body_head 與全部服裝（declip_arms 取全服裝聯集、leg_poke 量裙片穿出）
    body = nm.append_object(shared_dir / "body_head_skinned.blend", "body_head", "body_head")
    mw_b = body.matrix_world.copy()
    body.parent = rig
    body.matrix_world = mw_b
    for mod in body.modifiers:
        if mod.type == "ARMATURE":
            mod.object = rig

    garments: list[bpy.types.Object] = []
    panels: list[tuple[bpy.types.Object, Any]] = []
    extra_bones = rec.get("skeleton", {}).get("extra_bones", {})
    skirt_cfg = extra_bones.get("skirt", {}) if isinstance(extra_bones, dict) else {}
    hair_long_cfg = extra_bones.get("hair_long", {}) if isinstance(extra_bones, dict) else {}
    skirt_on = bool(skirt_cfg.get("enabled", True))
    hair_long_on = bool(hair_long_cfg.get("enabled", False)) and bool(sb.has_hair_bones(rig, hair_long_cfg))
    if skirt_on:
        sb.apply_skirt_overrides(skirt_cfg)

    for pp_path in _part_recipe_paths(rec, ("top", "bottom", "shoes")):
        if not pp_path.is_file():
            continue
        p_loaded = pr.load_recipe(pp_path, project_root=proj, art_source_override=art_override)
        p_rec = p_loaded["recipe"]
        p_work = pathlib.Path(p_loaded["meta"]["work_dir"])
        p_id = p_rec["id"]
        skin_blend = p_work / "skin" / f"{p_id}_skinned.blend"
        if not skin_blend.is_file():
            continue
        g_obj = nm.append_object(skin_blend, p_id, p_id)
        mw_g = g_obj.matrix_world.copy()
        g_obj.parent = rig
        g_obj.matrix_world = mw_g
        for mod in g_obj.modifiers:
            if mod.type == "ARMATURE":
                mod.object = rig
        garments.append(g_obj)
        if skirt_on and p_rec.get("skin", {}).get("skirt_participate"):
            p_skirt = p_rec.get("skin", {}).get("skirt")
            merged_skirt = {**skirt_cfg, **(p_skirt if isinstance(p_skirt, dict) else {})}
            _, verts = sb.weight_skirt(rig, g_obj, body, apply=False, skirt_cfg=merged_skirt)
            panels.append((g_obj, verts))

    # 附加已綁骨的長髮與頭飾供動作穿模量測（hair_in_body_pct / hair_cap_poke_pct）
    hair_checks: list[tuple[bpy.types.Object, pathlib.Path | None]] = []
    headgear_objs: list[bpy.types.Object] = []
    extra_objs: list[bpy.types.Object] = []
    for pp_path in _part_recipe_paths(rec, ("hair", "headgear")):
        if not pp_path.is_file():
            continue
        p_loaded = pr.load_recipe(pp_path, project_root=proj, art_source_override=art_override)
        p_rec = p_loaded["recipe"]
        p_work = pathlib.Path(p_loaded["meta"]["work_dir"])
        p_id = p_rec["id"]
        skin_blend = p_work / "skin" / f"{p_id}_skinned.blend"
        if not skin_blend.is_file():
            continue
        obj = nm.append_object(skin_blend, p_id, p_id)
        mw_o = obj.matrix_world.copy()
        obj.parent = rig
        obj.matrix_world = mw_o
        for mod in obj.modifiers:
            if mod.type == "ARMATURE":
                mod.object = rig
        extra_objs.append(obj)
        if p_rec["slot"] == "headgear":
            headgear_objs.append(obj)
        elif p_rec["slot"] == "hair" and p_rec.get("skin", {}).get("mode") == "hair_long":
            cap_p = p_work / "masks" / f"{p_id}_mask_cap.png"
            hair_checks.append((obj, cap_p if cap_p.is_file() else None))

    if rig.animation_data is None:
        rig.animation_data_create()

    anim_cfg = rec.get("animations", {})
    clips_cfg = anim_cfg.get("clips", {})
    hand_layers_cfg = anim_cfg.get("hand_layers", {})
    staff_cfg = anim_cfg.get("staff_check", {"length_m": 1.648, "grip_m": 1.005})
    staff_sock_r = sockets.get("socket_hand_r")
    staff_sock_l = sockets.get("socket_hand_l") or sockets.get("staff_socket")

    report: dict[str, Any] = {"bone_count": len(rig.data.bones), "clips": {}, "hand_layers": []}
    baked_clips: dict[str, tuple[bpy.types.Action, Any]] = {}
    primary_hat = headgear_objs[0] if headgear_objs else None

    def _run_hair_bake_and_check(act_obj: bpy.types.Action, entry_dict: dict[str, Any], chk_dict: dict[str, Any]) -> None:
        if hair_long_on:
            entry_dict["hair_peak_deg"] = sb.bake_hair_bones(
                rig,
                act_obj,
                hair_long_cfg,
                hair_objs=[h_obj for h_obj, _ in hair_checks],
                body_obj=body,
                garments=garments,
            )
        if hair_checks:
            worst_body = 0.0
            worst_cap: float | None = None
            for h_obj, cap_p in hair_checks:
                hp = sb.measure_hair_poke(
                    rig, act_obj, h_obj, body, garments, headgear_obj=primary_hat, cap_mask_path=cap_p
                )
                worst_body = max(worst_body, float(hp.get("hair_in_body_pct", 0.0)))
                if "hair_cap_poke_pct" in hp:
                    worst_cap = max(worst_cap or 0.0, float(hp["hair_cap_poke_pct"]))
            chk_dict["hair_in_body_pct"] = round(worst_body, 2)
            if worst_cap is not None:
                chk_dict["hair_cap_poke_pct"] = round(worst_cap, 2)

    for clip_name, clip_spec in clips_cfg.items():
        src_type = str(clip_spec.get("source_type", "mixamo_fbx"))
        if src_type == "procedural_from_clip":
            base_name = str(clip_spec.get("base_clip", "idle"))
            if base_name not in baked_clips:
                raise RuntimeError(f"procedural_from_clip '{clip_name}' 依賴的基礎片段 '{base_name}' 尚未建立")
            b_act, b_slot = baked_clips[base_name]
            act, slot, proc_info = build_procedural_clip(rig, clip_name, b_act, b_slot, clip_spec)
            rig.animation_data.action = act
            if slot is not None:
                rig.animation_data.action_slot = slot
            entry: dict[str, Any] = {"procedural": proc_info}
            if skirt_on:
                entry["skirt_peak_deg"] = sb.bake_skirt(rig, act)
                if panels:
                    entry["leg_poke"] = sb.measure_leg_poke(rig, act, body, panels)
            chk = pp.check_clip(rig, act, body, garments)
            _run_hair_bake_and_check(act, entry, chk)
            if staff_sock_r is not None and float(staff_cfg.get("length_m", 0.0)) > 0.0:
                chk["staff_hit_frames"] = check_staff_hits(
                    act,
                    body,
                    garments,
                    staff_sock_r,
                    float(staff_cfg.get("length_m", 1.648)),
                    float(staff_cfg.get("grip_m", 1.005)),
                    axis_col=2,
                )
            entry["check_after"] = chk
            entry["anatomy"] = ra.check_anatomy(rig, act)
            report["clips"][clip_name] = entry
            baked_clips[clip_name] = (act, slot)
            rig.animation_data.action = None
            _push_nla_track(rig, clip_name, act, slot)
            log(f"{clip_name}: check_after={entry.get('check_after')} leg_poke={entry.get('leg_poke')} anatomy={entry['anatomy']}")
            continue

        clip_path = str(pathlib.Path(clip_spec["path"]).resolve())
        act, slot, rt_info = ra.import_retargeted_action(clip_path, rig, clip_name)
        rig.animation_data.action = act
        if slot is not None:
            rig.animation_data.action_slot = slot

        entry = {"retarget": rt_info}
        fix = clip_spec.get("pose_fix")
        if isinstance(fix, dict):
            entry["check_before"] = pp.check_clip(rig, act, body, garments)
            # 先執行通用體態修正（挺直、頭仰角、非持杖手外張）
            base_fix = {k: v for k, v in fix.items() if k not in ("staff_right", "staff_left")}
            if fix.get("staff_left"):
                base_fix["staff_left"] = fix["staff_left"]
            # 若右手持杖，arm_out 只套用到左手（稍後右手由 apply_arm_hold 寫入）
            entry["fix"] = pp.fix_clip(rig, act, base_fix, entry["check_before"]["lean_deg"])
            if "lean_target_deg" in fix:
                entry["fix"]["lean_extra_deg"] = pp.straighten(rig, act, float(fix["lean_target_deg"]))
            if fix.get("staff_right"):
                entry["fix"]["staff_right"] = apply_arm_hold(rig, act, "Right", fix["staff_right"])

        if not isinstance(fix, dict) or fix.get("strip_root_xz", True):
            entry.update(pe.strip_root(rig, act, slot))

        if isinstance(fix, dict) and fix.get("declip", False):
            if fix.get("staff_right") and fix.get("staff_right") != "curl_only":
                sides = ["Left"]
            elif fix.get("staff_left"):
                sides = ["Right"]
            else:
                sides = ["Left", "Right"]
            entry["declip"] = pp.declip_arms(rig, act, body, garments, sides)

        if skirt_on:
            entry["skirt_peak_deg"] = sb.bake_skirt(rig, act)
            if panels:
                entry["leg_poke"] = sb.measure_leg_poke(rig, act, body, panels)

        if isinstance(fix, dict):
            chk = pp.check_clip(rig, act, body, garments)
            _run_hair_bake_and_check(act, entry, chk)
            # 依右手或左手掛點以新標準軸向（Blender +Z = col 2）量測杖穿模
            use_sock = staff_sock_r if fix.get("staff_right") else (staff_sock_l if fix.get("staff_left") else None)
            if use_sock is not None and float(staff_cfg.get("length_m", 0.0)) > 0.0:
                chk["staff_hit_frames"] = check_staff_hits(
                    act,
                    body,
                    garments,
                    use_sock,
                    float(staff_cfg.get("length_m", 1.648)),
                    float(staff_cfg.get("grip_m", 1.005)),
                    axis_col=2,
                )
            entry["check_after"] = chk
        else:
            chk_extra: dict[str, Any] = {}
            _run_hair_bake_and_check(act, entry, chk_extra)
            if chk_extra:
                entry["check_after"] = chk_extra

        entry["anatomy"] = ra.check_anatomy(rig, act)
        report["clips"][clip_name] = entry
        baked_clips[clip_name] = (act, slot)
        rig.animation_data.action = None
        _push_nla_track(rig, clip_name, act, slot)
        log(f"{clip_name}: check_after={entry.get('check_after')} leg_poke={entry.get('leg_poke')} anatomy={entry['anatomy']}")

    # 離線逐格烘焙單臂手持軌道（如 idle@hand_l_shield、run@hand_l_shield）
    for layer_name, layer_spec in hand_layers_cfg.items():
        if not isinstance(layer_spec, dict) or layer_name.startswith("_"):
            continue
        side_raw = str(layer_spec.get("side", "left")).lower()
        side = "Right" if side_raw == "right" else "Left"
        clip_poses = layer_spec.get("clip_poses", {})
        for cname, pose_dirs in clip_poses.items():
            if cname not in baked_clips:
                continue
            b_act, b_slot = baked_clips[cname]
            # Godot 匯入 glTF 動畫名會把 @ 轉成底線，改採雙底線 __ 確保 Blender／glTF／Godot 同名
            tname = f"{cname}__{layer_name}"
            l_act, l_slot = bake_hand_layer_action(rig, b_act, b_slot, tname, side, pose_dirs)
            _push_nla_track(rig, tname, l_act, l_slot)
            report["hand_layers"].append(tname)
            log(f"單臂軌道烘焙完成：{tname}")

    for pb in rig.pose.bones:
        pb.matrix_basis.identity()
    bpy.context.scene.frame_set(0)

    # 移除暫時附加的網格，只保留骨架 + 掛點 + NLA 動作
    for obj in [body, *garments, *extra_objs]:
        bpy.data.objects.remove(obj, do_unlink=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(out_blend))
    report_path.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    log(f"完成 → {out_blend}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
