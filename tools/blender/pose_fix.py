"""角色動作修正層與次級骨烘焙（配方驅動；A-1 封裝既有 pilot_pose 與 secondary_bones）。

用法：
    blender --background --factory-startup --python tools/blender/pose_fix.py -- <char_recipe.json> [--art-source <dir>]
"""

import json
import pathlib
import sys
from typing import Any

sys.dont_write_bytecode = True

import bpy  # noqa: E402

BLENDER_DIR = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(BLENDER_DIR))
sys.path.insert(0, str(BLENDER_DIR.parent / "pipeline"))

import normalize as nm  # noqa: E402
import pilot_export as pe  # noqa: E402
import pilot_pose as pp  # noqa: E402
import recipe as pr  # noqa: E402
import secondary_bones as sb  # noqa: E402


def log(msg: str) -> None:
    print(f"[pose_fix] {msg}", flush=True)


def _part_recipe_paths(char_rec: dict[str, Any]) -> list[pathlib.Path]:
    parts_cfg = char_rec.get("parts", {})
    out: list[pathlib.Path] = []
    for key in ("top", "bottom", "shoes"):
        val = parts_cfg.get(key)
        if isinstance(val, str) and val:
            out.append(pathlib.Path(val))
        elif isinstance(val, list):
            out.extend(pathlib.Path(x) for x in val if isinstance(x, str) and x)
    return out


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
    skirt_cfg = rec.get("skeleton", {}).get("extra_bones", {}).get("skirt", {})
    skirt_on = bool(skirt_cfg.get("enabled", True))
    if skirt_on:
        sb.apply_skirt_overrides(skirt_cfg)

    for pp_path in _part_recipe_paths(rec):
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

    if rig.animation_data is None:
        rig.animation_data_create()

    anim_cfg = rec.get("animations", {})
    clips_cfg = anim_cfg.get("clips", {})
    staff_cfg = anim_cfg.get("staff_check", {"length_m": 1.7, "grip_m": 1.05})
    socket_obj = None
    report: dict[str, Any] = {"clips": {}}

    for clip_name, clip_spec in clips_cfg.items():
        clip_path = str(pathlib.Path(clip_spec["path"]).resolve())
        act, slot = pe.import_action(clip_path, rig)
        act.name = clip_name
        rig.animation_data.action = act
        if slot is not None:
            rig.animation_data.action_slot = slot

        entry: dict[str, Any] = {}
        fix = clip_spec.get("pose_fix")
        if isinstance(fix, dict):
            entry["check_before"] = pp.check_clip(rig, act, body, garments)
            entry["fix"] = pp.fix_clip(rig, act, fix, entry["check_before"]["lean_deg"])
            if "lean_target_deg" in fix:
                entry["fix"]["lean_extra_deg"] = pp.straighten(rig, act, float(fix["lean_target_deg"]))
            if fix.get("staff_left") and socket_obj is None:
                socket_obj = pp.make_socket(rig, act)

        if not isinstance(fix, dict) or fix.get("strip_root_xz", True):
            entry.update(pe.strip_root(rig, act, slot))

        if isinstance(fix, dict) and fix.get("declip", False):
            sides = ["Right"] if fix.get("staff_left") else ["Left", "Right"]
            entry["declip"] = pp.declip_arms(rig, act, body, garments, sides)

        if skirt_on:
            entry["skirt_peak_deg"] = sb.bake_skirt(rig, act)
            if panels:
                entry["leg_poke"] = sb.measure_leg_poke(rig, act, body, panels)

        if isinstance(fix, dict):
            use_sock = socket_obj if fix.get("staff_left") else None
            entry["check_after"] = pp.check_clip(
                rig,
                act,
                body,
                garments,
                use_sock,
                float(staff_cfg.get("length_m", 1.7)),
                float(staff_cfg.get("grip_m", 1.05)),
            )

        report["clips"][clip_name] = entry
        rig.animation_data.action = None
        track = rig.animation_data.nla_tracks.new()
        track.name = clip_name
        strip = track.strips.new(clip_name, int(act.frame_range[0]), act)
        if slot is not None and hasattr(strip, "action_slot"):
            strip.action_slot = slot
        track.mute = False
        log(f"{clip_name}: check_after={entry.get('check_after')} leg_poke={entry.get('leg_poke')}")

    for pb in rig.pose.bones:
        pb.matrix_basis.identity()
    bpy.context.scene.frame_set(0)

    # 移除暫時附加的網格，只保留骨架 + 掛點 + NLA 動作
    for obj in [body, *garments]:
        bpy.data.objects.remove(obj, do_unlink=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(out_blend))
    report_path.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    log(f"完成 → {out_blend}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
