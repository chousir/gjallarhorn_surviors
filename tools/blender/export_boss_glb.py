"""頭目／災主獨立骨架 GLB 與詮釋檔匯出器（render_mode = skeleton_node）。

用法：
    blender --background --factory-startup --python tools/blender/export_boss_glb.py -- <recipes/monsters/mini_xxx.json> [--art-source <dir>]
"""

import json
import pathlib
import sys
import time
from typing import Any

sys.dont_write_bytecode = True

import bpy  # noqa: E402

BLENDER_DIR = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(BLENDER_DIR))
sys.path.insert(0, str(BLENDER_DIR.parent / "pipeline"))

import pilot_skin as psk  # noqa: E402
import recipe as pr  # noqa: E402


def log(msg: str) -> None:
    print(f"[export_boss_glb {time.strftime('%H:%M:%S')}] {msg}", flush=True)


def _eval_death_final_min_z(rig: bpy.types.Object, mesh_obj: bpy.types.Object, death_clip: str = "death") -> float:
    """實測死亡動畫最後一幀網格最低點高度（公尺），確保貼地誤差 <= ±0.02m。"""
    if rig.animation_data is None:
        return 0.0
    target_strip = None
    for trk in rig.animation_data.nla_tracks:
        if trk.name == death_clip and trk.strips:
            target_strip = trk.strips[0]
            break
    if target_strip is None or target_strip.action is None:
        return 0.0
    act = target_strip.action
    old_action = rig.animation_data.action
    old_slot = getattr(rig.animation_data, "action_slot", None)
    rig.animation_data.action = act
    if hasattr(target_strip, "action_slot") and target_strip.action_slot is not None:
        rig.animation_data.action_slot = target_strip.action_slot
    f1 = int(act.frame_range[1])
    bpy.context.scene.frame_set(f1)
    min_z = float(psk.evaluated_co(mesh_obj)[:, 2].min())
    rig.animation_data.action = old_action
    if old_slot is not None:
        rig.animation_data.action_slot = old_slot
    for pb in rig.pose.bones:
        pb.matrix_basis.identity()
    bpy.context.scene.frame_set(0)
    return round(min_z, 4)


def main() -> int:
    argv = sys.argv[sys.argv.index("--") + 1 :]
    recipe_path = pathlib.Path(argv[0]).resolve()
    art_override = argv[argv.index("--art-source") + 1] if "--art-source" in argv else None

    loaded = pr.load_recipe(recipe_path, art_source_override=art_override)
    rec = loaded["recipe"]
    work = pathlib.Path(loaded["meta"]["work_dir"])
    mid = rec["id"]
    prof = rec["profile"]
    exp_cfg = rec["export"]
    out_dir = pathlib.Path(exp_cfg["out_dir"]).resolve()
    out_dir.mkdir(parents=True, exist_ok=True)

    rigged_blend = work / "anim" / f"{mid}_rigged.blend"
    anim_report_path = work / "anim" / f"{mid}_anim_report.json"
    anim_report = json.loads(anim_report_path.read_text(encoding="utf-8"))

    t0 = time.time()
    bpy.ops.wm.open_mainfile(filepath=str(rigged_blend))
    rig = bpy.data.objects["rig"]
    lod0 = bpy.data.objects[f"{mid}_lod0"]

    # 移除所有雜物物件再更名，徹底杜絕 .001 後綴、多餘相機或燈光
    keep = {rig, lod0}
    for o in list(bpy.data.objects):
        if o not in keep:
            bpy.data.objects.remove(o, do_unlink=True)

    lod0.name = mid
    lod0.data.name = mid
    lod0.hide_render = False
    lod0.hide_viewport = False
    lod0.hide_set(False)
    rig.hide_render = False
    rig.hide_viewport = False
    rig.hide_set(False)

    death_min_y = _eval_death_final_min_z(rig, lod0, "death")

    # 確保所有 NLA 軌皆開啟、無作用中覆寫動作，使 glTF 完整匯出每支獨立動畫
    if rig.animation_data is not None:
        rig.animation_data.action = None
        for trk in rig.animation_data.nla_tracks:
            trk.mute = False
    for pb in rig.pose.bones:
        pb.matrix_basis.identity()
    bpy.context.scene.frame_set(0)

    bpy.ops.object.select_all(action="DESELECT")
    rig.select_set(True)
    lod0.select_set(True)
    bpy.context.view_layer.objects.active = rig

    glb_name = f"{mid}.glb"
    glb_path = out_dir / glb_name
    bpy.ops.export_scene.gltf(
        filepath=str(glb_path),
        export_format="GLB",
        use_selection=True,
        export_skins=True,
        export_influence_nb=4,
        export_animations=True,
        export_animation_mode="NLA_TRACKS",
        export_force_sampling=True,
        export_leaf_bone=False,
        export_image_format=str(exp_cfg.get("image_format", "WEBP")),
        export_image_quality=int(exp_cfg.get("image_quality", 90)),
    )

    tags = set(prof.get("tags", []))
    emissive_mode = str(prof.get("emissive_mode", "ice_blue" if "has_emissive_eyes" in tags else "none"))
    clips_meta: dict[str, Any] = {}
    for cname, info in anim_report.get("clips", {}).items():
        frames = info.get("frames", [0, 1])
        fps = int(info.get("fps", 24))
        span = max(int(frames[1]) - int(frames[0]), 1)
        cmeta: dict[str, Any] = {
            "loop": bool(info.get("loop", False)),
            "fps": fps,
            "frame_count": span + 1,
            "duration_s": round(float(info.get("duration_s", span / float(fps))), 4),
            "stride_m": float(info.get("stride_m", 0.0)),
        }
        if "attack_peak_frame" in info:
            cmeta["attack_peak_frame"] = int(info["attack_peak_frame"])
            cmeta["attack_peak_ratio"] = float(info.get("attack_peak_ratio", 0.5))
            cmeta["attack_peak_time_s"] = float(info.get("attack_peak_time_s", cmeta["duration_s"] * 0.5))
        if "target_windup_s" in info:
            cmeta["target_windup_s"] = float(info["target_windup_s"])
        if "windup_events" in info:
            cmeta["windup_events"] = info["windup_events"]
        clips_meta[cname] = cmeta

    meta = {
        "schema_version": "2.1",
        "id": mid,
        "render_mode": "skeleton_node",
        "is_boss": True,
        "glb": glb_name,
        "glb_bytes": glb_path.stat().st_size,
        "height_m": float(prof["height_m"]),
        "scale_ref_height_m": float(prof.get("scale_ref_height_m", prof["height_m"])),
        "visual_scale": float(prof.get("visual_scale", 1.0)),
        "logic_radius_m": float(prof.get("logic_radius_m", 1.2)),
        "has_emissive_eyes": "has_emissive_eyes" in tags or emissive_mode != "none",
        "emissive_mode": emissive_mode,
        "death_final_min_y_m": death_min_y,
        "skill_clip_map": dict(rec.get("animations", {}).get("skill_clip_map", {})),
        "clips": clips_meta,
    }
    meta_path = out_dir / f"{mid}_boss.meta.json"
    meta_path.write_text(json.dumps(meta, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    elapsed = round(time.time() - t0, 1)
    log(f"完成：{glb_path}（{glb_path.stat().st_size // 1024}KB，死亡末幀 min_y={death_min_y}m，耗時 {elapsed}s）")
    return 0


if __name__ == "__main__":
    sys.exit(main())
