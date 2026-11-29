"""角色試作：綁好權重的角色 + Mixamo 動作 → 給 Godot 的一個 .glb 與身體遮罩。

用法：
    blender --background --factory-startup --python tools/blender/pilot_export.py -- <設定.json>

設定：
    {"skinned": ".../skin_v1/skinned.blend",          # pilot_skin.py 的輸出
     "lod_dir": ".../lod_v1",                         # 遮罩 PNG 的位置（mask_hide_*.png、mask_scalp_*.png）
     "out": "<專案>/assets/models/review/pilot_f",
     "name": "pilot_f",
     "clips": {"idle": ".../great sword idle.fbx", "run": ".../Standing Run Forward.fbx", ...},
     "image_format": "WEBP",                          # 可省略：AUTO（PNG）、JPEG、WEBP
     "pose_fix": {"idle": {"lean_target_deg": 5, "arm_out_deg": 8, "staff_left": true, "declip": false}, ...},  # 可省略（pilot_pose.py）
     "staff": {"length_m": 1.7, "grip_m": 1.05},      # 杖長與握點離杖底的距離（只用於檢查；杖由 Godot 掛上）
     "skirt": {"enabled": true}}                       # 可省略：裙片骨（pilot_skirt.py）；false 只量腿穿出裙片的比例；
                                                       # 其他鍵覆寫 pilot_skirt 的常數（"smooth_iter": 10、"clear_deg": {...}）

步驟：
1. 開 skinned.blend，只留骨架 `rig` 與 `*_lod0`（改名成部件 ID：body_head、hair、top、bottom、shoes）。
   骨架保持 Mixamo 的 0.01 縮放：角色與動作出自同一副骨架，Hips 的位移單位才會一致（08 4.5）。
2. 每個動作：匯入 FBX、把動作接到 `rig`；有 pose_fix 時先量、再疊修正層（pilot_pose.py：挺直、手臂外張、左手握杖），
   第一個握杖的片段在左手掌心放掛點 `staff_socket`；拿掉 Hips 的水平根位移；片段設 declip 時再自動解手臂穿模（只給揮手幅度大的施法用；待機會被推成稻草人）（減掉從第一格到最後一格的線性漂移與起點偏移，
   保留原地的晃動），放進一條以片段名稱命名的 NLA 軌。
   有 skirt 設定時，開始前先加裙片骨並重分下襬的權重；每個片段最後逐格寫裙片骨的角度，量腿穿出裙片的比例（leg_poke）。
3. 匯出 GLB：NLA 軌各成一個動畫、每頂點 4 根骨頭、不匯出葉骨。
4. 遮罩（mask_*.png）與遮罩的說明（mask_*.json，例如 pilot_eyes.py 的眼皮顏色）複製到 out，檔名加上 `<name>_`。
5. 報告：每個片段的長度、根位移拿掉前後的水平範圍、修正前後的檢查（前傾角、手臂陷進衣服的比例、杖穿模的格數）、檔案大小。
"""

import json
import pathlib
import shutil
import sys

sys.dont_write_bytecode = True  # 不在 tools/ 留下 __pycache__（檔名閘門會擋）

import bpy  # noqa: E402
from mathutils import Vector  # noqa: E402

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import pilot_pose as pp  # noqa: E402
import pilot_skirt as ps  # noqa: E402

HIPS = "mixamorig:Hips"
PARTS = ("body_head", "hair", "top", "bottom", "shoes")


def log(msg: str) -> None:
    print(f"[pilot_export] {msg}", flush=True)


def import_action(path: str, rig):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=path)
    new = [o for o in bpy.data.objects if o not in before]
    src = next(o for o in new if o.type == "ARMATURE")
    act = src.animation_data.action
    slot = getattr(src.animation_data, "action_slot", None)
    for o in new:
        bpy.data.objects.remove(o, do_unlink=True)
    return act, slot


def hips_world(rig, frame: int) -> Vector:
    bpy.context.scene.frame_set(frame)
    return rig.matrix_world @ rig.pose.bones[HIPS].head


def action_fcurves(act, slot):
    """Blender 4.4 以後的 layered action 要從 channelbag 取 fcurve；舊格式直接 act.fcurves。"""
    if hasattr(act, "layers") and act.layers:
        for layer in act.layers:
            for strip in layer.strips:
                bag = strip.channelbag(slot) if slot is not None else None
                if bag is not None:
                    return bag.fcurves
    return act.fcurves


def strip_root(rig, act, slot) -> dict:
    hips = rig.pose.bones[HIPS]
    m = rig.matrix_world.to_3x3() @ hips.bone.matrix_local.to_3x3()
    vertical = max(range(3), key=lambda i: abs(m.col[i].normalized().z))
    horiz = [i for i in range(3) if i != vertical]
    f0, f1 = (int(x) for x in act.frame_range)
    before = [hips_world(rig, f) for f in (f0, (f0 + f1) // 2, f1)]
    path = f'pose.bones["{HIPS}"].location'
    curves = {fc.array_index: fc for fc in action_fcurves(act, slot) if fc.data_path == path}
    for i in horiz:
        fc = curves.get(i)
        if fc is None or len(fc.keyframe_points) < 2:
            continue
        kps = fc.keyframe_points
        t0, t1 = kps[0].co.x, kps[-1].co.x
        v0, v1 = kps[0].co.y, kps[-1].co.y
        for kp in kps:
            k = (kp.co.x - t0) / max(t1 - t0, 1e-6)
            d = v0 + (v1 - v0) * k
            kp.co.y -= d
            kp.handle_left.y -= d
            kp.handle_right.y -= d
        fc.update()
    after = [hips_world(rig, f) for f in (f0, (f0 + f1) // 2, f1)]

    def span(ps):
        return round(max((p.xy - ps[0].xy).length for p in ps), 3)

    return {"frames": [f0, f1], "vertical_axis": vertical, "drift_before_m": span(before), "drift_after_m": span(after)}


def main() -> int:
    cfg = json.loads(pathlib.Path(sys.argv[sys.argv.index("--") + 1]).read_text(encoding="utf-8"))
    out = pathlib.Path(cfg["out"]).resolve()
    out.mkdir(parents=True, exist_ok=True)
    name = cfg["name"]
    bpy.ops.wm.open_mainfile(filepath=str(pathlib.Path(cfg["skinned"]).resolve()))
    rig = bpy.data.objects["rig"]
    lows = {p: bpy.data.objects.get(f"{p}_lod0") for p in PARTS}
    keep = {rig} | {o for o in lows.values() if o is not None}
    # 先刪掉其他物件（lod.blend 裡的高模就叫 hair、top…），再改名，否則會變成 hair.001
    for o in list(bpy.data.objects):
        if o not in keep:
            bpy.data.objects.remove(o, do_unlink=True)
    for part, o in lows.items():
        if o is not None:
            o.name = part
            o.data.name = part
            o.hide_render = False
            o.hide_viewport = False
            o.hide_set(False)
            assert o.name == part, f"改名失敗：{o.name}"
    if rig.animation_data is None:
        rig.animation_data_create()
    report = {"clips": {}}
    fixes = cfg.get("pose_fix", {})
    staff = cfg.get("staff", {})
    body = bpy.data.objects["body_head"]
    garments = [bpy.data.objects[p] for p in ("top", "bottom", "shoes") if p in bpy.data.objects]
    socket = None
    skirt_cfg = cfg.get("skirt")
    panels = []
    if skirt_cfg is not None:
        on = bool(skirt_cfg.get("enabled", True))
        # 其他鍵覆寫 pilot_skirt 的同名常數（小寫，例如 "clear_deg": {"front": 8, "back": 10}）
        for key, value in skirt_cfg.items():
            if key != "enabled" and hasattr(ps, key.upper()):
                setattr(ps, key.upper(), tuple(value) if isinstance(value, list) else value)
        if on:
            report["skirt_pivot_cm"] = ps.add_bones(rig)
        report["skirt_vertices"] = {}
        for p in ("bottom", "top"):
            if p in bpy.data.objects:
                info, verts = ps.weight_skirt(rig, bpy.data.objects[p], body, apply=on)
                report["skirt_vertices"][p] = info
                panels.append((bpy.data.objects[p], verts))
        log(f"裙片：{report['skirt_vertices']}")
    for clip, path in cfg["clips"].items():
        act, slot = import_action(path, rig)
        act.name = clip
        rig.animation_data.action = act
        if slot is not None:
            rig.animation_data.action_slot = slot
        entry = {}
        fix = fixes.get(clip)
        if fix is not None:
            entry["check_before"] = pp.check_clip(rig, act, body, garments)
            entry["fix"] = pp.fix_clip(rig, act, fix, entry["check_before"]["lean_deg"])
            if "lean_target_deg" in fix:
                entry["fix"]["lean_extra_deg"] = pp.straighten(rig, act, float(fix["lean_target_deg"]))
            if fix.get("staff_left") and socket is None:
                socket = pp.make_socket(rig, act)
                keep.add(socket)
        entry.update(strip_root(rig, act, slot))
        if fix is not None and fix.get("declip", False):
            sides = ["Right"] if fix.get("staff_left") else ["Left", "Right"]
            entry["declip"] = pp.declip_arms(rig, act, body, garments, sides)
        if skirt_cfg is not None:
            if skirt_cfg.get("enabled", True):
                entry["skirt_peak_deg"] = ps.bake(rig, act)
            entry["leg_poke"] = ps.leg_poke(rig, act, body, panels)
        if fix is not None:
            use = socket if fix.get("staff_left") else None
            entry["check_after"] = pp.check_clip(
                rig, act, body, garments, use, float(staff.get("length_m", 0.0)), float(staff.get("grip_m", 0.0))
            )
        report["clips"][clip] = entry
        rig.animation_data.action = None
        track = rig.animation_data.nla_tracks.new()
        track.name = clip
        strip = track.strips.new(clip, int(act.frame_range[0]), act)
        if slot is not None and hasattr(strip, "action_slot"):
            strip.action_slot = slot
        track.mute = False
        log(f"{clip}: {report['clips'][clip]}")
    for pb in rig.pose.bones:
        pb.matrix_basis.identity()
    bpy.context.scene.frame_set(0)

    bpy.ops.object.select_all(action="DESELECT")
    for o in keep:
        o.select_set(True)
    bpy.context.view_layer.objects.active = rig
    glb = out / f"{name}.glb"
    bpy.ops.export_scene.gltf(
        filepath=str(glb),
        export_format="GLB",
        use_selection=True,
        export_skins=True,
        export_influence_nb=4,
        export_animations=True,
        export_animation_mode="NLA_TRACKS",
        export_force_sampling=True,
        export_leaf_bone=False,
        export_image_format=cfg.get("image_format", "AUTO"),
        export_image_quality=90,
    )
    lod_dir = pathlib.Path(cfg["lod_dir"]).resolve()
    for p in sorted(lod_dir.glob("mask_*.png")) + sorted(lod_dir.glob("mask_*.json")):
        shutil.copyfile(p, out / f"{name}_{p.name}")
    report["glb_bytes"] = glb.stat().st_size
    report["masks"] = [f"{name}_{p.name}" for p in sorted(lod_dir.glob("mask_*.png"))]
    (out / f"{name}_export_report.json").write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")
    log("完成 " + json.dumps(report, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    sys.exit(main())
