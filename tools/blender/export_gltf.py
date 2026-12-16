"""角色分檔與單件 glTF (.glb) 匯出器（支援 split 模式並自動鎖定遮罩無損 .import）。

用法：
    blender --background --factory-startup --python tools/blender/export_gltf.py -- <recipe.json> [--art-source <dir>]
"""

import json
import pathlib
import re
import shutil
import sys
from typing import Any

sys.dont_write_bytecode = True

import bpy  # noqa: E402

BLENDER_DIR = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(BLENDER_DIR))
sys.path.insert(0, str(BLENDER_DIR.parent / "pipeline"))

import normalize as nm  # noqa: E402
import prep_prop as pprop  # noqa: E402
import recipe as pr  # noqa: E402


def log(msg: str) -> None:
    print(f"[export_gltf] {msg}", flush=True)


def ensure_lossless_mask_import(png_path: pathlib.Path) -> None:
    """確保遮罩 PNG 的 Godot .import 鎖定無損、無 mipmap、禁止 VRAM 壓縮。"""
    imp = png_path.with_suffix(".png.import")
    required = {
        "compress/mode": "0",
        "mipmaps/generate": "false",
        "detect_3d/compress_to": "0",
    }
    if imp.is_file():
        text = imp.read_text(encoding="utf-8", errors="ignore")
        for key, val in required.items():
            pat = re.compile(rf"^{re.escape(key)}=.*$", re.MULTILINE)
            if pat.search(text):
                text = pat.sub(f"{key}={val}", text)
            else:
                text = text.rstrip() + f"\n{key}={val}\n"
        imp.write_text(text, encoding="utf-8")
        return
    # 尚未經過 Godot 首次匯入：建立最小 [remap]+[params] 預設，Godot --import 會保留參數並補齊 uid/deps
    preset = (
        '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n'
        "[params]\n\n"
        "compress/mode=0\n"
        "mipmaps/generate=false\n"
        "detect_3d/compress_to=0\n"
    )
    imp.write_text(preset, encoding="utf-8")


def ensure_glb_import_preset(glb_path: pathlib.Path) -> None:
    """確保 .glb 的 Godot .import 鎖定 skins/use_named_skins=true 與 meshes/generate_lods=true。"""
    imp = glb_path.with_suffix(".glb.import")
    required = {
        "meshes/generate_lods": "true",
        "skins/use_named_skins": "true",
    }
    if imp.is_file():
        text = imp.read_text(encoding="utf-8", errors="ignore")
        for key, val in required.items():
            pat = re.compile(rf"^{re.escape(key)}=.*$", re.MULTILINE)
            if pat.search(text):
                text = pat.sub(f"{key}={val}", text)
            else:
                text = text.rstrip() + f"\n{key}={val}\n"
        imp.write_text(text, encoding="utf-8")
        return
    preset = (
        '[remap]\n\nimporter="scene"\nimporter_version=1\ntype="PackedScene"\n\n'
        "[params]\n\n"
        "meshes/generate_lods=true\n"
        "skins/use_named_skins=true\n"
    )
    imp.write_text(preset, encoding="utf-8")


def _export_selected_glb(
    dest: pathlib.Path,
    objects: list[bpy.types.Object],
    active: bpy.types.Object,
    animations: bool,
    image_format: str = "WEBP",
    image_quality: int = 90,
) -> None:
    dest.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    for o in objects:
        o.hide_viewport = False
        o.hide_render = False
        o.hide_set(False)
        o.select_set(True)
    bpy.context.view_layer.objects.active = active
    kwargs: dict[str, Any] = {
        "filepath": str(dest.resolve()),
        "export_format": "GLB",
        "use_selection": True,
        "export_skins": True,
        "export_influence_nb": 4,
        "export_morph": True,
        "export_morph_normal": True,
        "export_morph_tangent": False,
        "export_animations": animations,
        "export_leaf_bone": False,
        "export_image_format": image_format,
        "export_image_quality": int(image_quality),
    }
    if animations:
        kwargs["export_animation_mode"] = "NLA_TRACKS"
        kwargs["export_force_sampling"] = True
    bpy.ops.export_scene.gltf(**kwargs)
    ensure_glb_import_preset(dest)


def _export_part_recipe(loaded: dict[str, Any]) -> int:
    rec = loaded["recipe"]
    work = pathlib.Path(loaded["meta"]["work_dir"])
    shared_dir = nm.shared_body_dir(loaded)
    rid = rec["id"]
    slot = rec["slot"]
    out_glb = work / "export" / f"{rid}.glb"

    if slot == "body":
        # body 併入 body_head；匯出與 head 共用的結果以滿足單步輸出契約
        src_blend = shared_dir / "body_head_skinned.blend"
        if not src_blend.is_file():
            out_glb.parent.mkdir(parents=True, exist_ok=True)
            bpy.ops.wm.open_mainfile(filepath=str(work / "skin" / f"{rid}_skinned.blend"))
            rig = bpy.data.objects["rig"]
            _export_selected_glb(out_glb, [rig], rig, animations=False)
            return 0
        bpy.ops.wm.open_mainfile(filepath=str(src_blend))
        rig = bpy.data.objects["rig"]
        mesh_obj = bpy.data.objects["body_head"]
        _export_selected_glb(out_glb, [rig, mesh_obj], rig, animations=False)
        return 0

    src_blend = (
        shared_dir / "body_head_skinned.blend"
        if slot == "head"
        else work / "skin" / f"{rid}_skinned.blend"
    )
    mesh_name = "body_head" if slot == "head" else rid
    bpy.ops.wm.open_mainfile(filepath=str(src_blend))
    rig = bpy.data.objects["rig"]
    mesh_obj = bpy.data.objects[mesh_name]
    _export_selected_glb(out_glb, [rig, mesh_obj], rig, animations=False)
    log(f"單件匯出完成：{out_glb}（{out_glb.stat().st_size} bytes）")
    return 0


def _collect_wearable_part_paths(char_rec: dict[str, Any]) -> list[pathlib.Path]:
    parts_cfg = char_rec.get("parts", {})
    out: list[pathlib.Path] = []
    for key in ("hair", "headgear", "top", "bottom", "shoes"):
        val = parts_cfg.get(key)
        if isinstance(val, str) and val:
            out.append(pathlib.Path(val))
        elif isinstance(val, list):
            out.extend(pathlib.Path(x) for x in val if isinstance(x, str) and x)
    return out


def _export_character_split(loaded: dict[str, Any], art_override: str | None) -> int:
    rec = loaded["recipe"]
    meta = loaded["meta"]
    proj = pathlib.Path(meta["project_root"])
    work = pathlib.Path(meta["work_dir"])
    shared_dir = nm.shared_body_dir(loaded)

    gender = rec.get("gender", "f")
    rig_id = rec["skeleton"]["rig_id"]
    exp_cfg = rec["export"]
    out_dir = pathlib.Path(exp_cfg["out_dir"]).resolve()
    parts_out_dir = out_dir / "parts"
    out_dir.mkdir(parents=True, exist_ok=True)
    parts_out_dir.mkdir(parents=True, exist_ok=True)
    img_fmt = str(exp_cfg.get("image_format", "WEBP"))
    img_q = int(exp_cfg.get("image_quality", 90))

    manifest: dict[str, Any] = {
        "schema_version": "2.0",
        "id": rec["id"],
        "gender": gender,
        "rig": f"{rig_id}.glb",
        "body_head": f"body_head_{gender}.glb",
        "parts": {},
    }

    # 1. 匯出共用骨架與動作（無網格）
    anim_blend = work / "anim" / f"{rig_id}_anims.blend"
    bpy.ops.wm.open_mainfile(filepath=str(anim_blend))
    rig = bpy.data.objects["rig"]
    sockets = [o for o in bpy.data.objects if o.type == "EMPTY" and o.parent == rig]
    rig_glb = out_dir / f"{rig_id}.glb"
    _export_selected_glb(rig_glb, [rig, *sockets], rig, animations=True, image_format=img_fmt, image_quality=img_q)
    log(f"骨架匯出：{rig_glb.name}（{rig_glb.stat().st_size} bytes，掛點 {[s.name for s in sockets]}）")

    # 2. 匯出基底身體+頭（綁定同名靜止骨架，無動作）與眼睛遮罩
    bpy.ops.wm.open_mainfile(filepath=str(shared_dir / "body_head_skinned.blend"))
    rig = bpy.data.objects["rig"]
    body_obj = bpy.data.objects["body_head"]
    body_glb = out_dir / f"body_head_{gender}.glb"
    _export_selected_glb(body_glb, [rig, body_obj], rig, animations=False, image_format=img_fmt, image_quality=img_q)
    eyes_png = shared_dir / f"body_head_{gender}_mask_eyes.png"
    eyes_json = shared_dir / f"body_head_{gender}_eyes.json"
    if eyes_png.is_file():
        dst_eyes = out_dir / eyes_png.name
        shutil.copyfile(eyes_png, dst_eyes)
        ensure_lossless_mask_import(dst_eyes)
    if eyes_json.is_file():
        shutil.copyfile(eyes_json, out_dir / eyes_json.name)
    log(f"基底身體匯出：{body_glb.name}（{body_glb.stat().st_size} bytes）")

    # 3. 逐件匯出獨立可穿戴部件、遮罩與 .meta.json
    for pp_path in _collect_wearable_part_paths(rec):
        if not pp_path.is_file():
            continue
        p_loaded = pr.load_recipe(pp_path, project_root=proj, art_source_override=art_override)
        p_rec = p_loaded["recipe"]
        p_work = pathlib.Path(p_loaded["meta"]["work_dir"])
        p_id = p_rec["id"]
        p_slot = p_rec["slot"]
        skin_blend = p_work / "skin" / f"{p_id}_skinned.blend"
        if not skin_blend.is_file():
            raise FileNotFoundError(f"找不到已綁骨部件：{skin_blend}")

        bpy.ops.wm.open_mainfile(filepath=str(skin_blend))
        rig = bpy.data.objects["rig"]
        mesh_obj = bpy.data.objects[p_id]
        part_glb = parts_out_dir / f"{p_id}.glb"
        _export_selected_glb(part_glb, [rig, mesh_obj], rig, animations=False, image_format=img_fmt, image_quality=img_q)

        copied_masks: dict[str, str] = {}
        masks_src_dir = p_work / "masks"
        for tag in ("hide", "dye", "scalp", "cap"):
            mp = masks_src_dir / f"{p_id}_mask_{tag}.png"
            if mp.is_file():
                dst_m = parts_out_dir / mp.name
                shutil.copyfile(mp, dst_m)
                ensure_lossless_mask_import(dst_m)
                copied_masks[tag] = mp.name

        shader_cfg = p_rec.get("shader", {})
        hg_cfg = p_rec.get("headgear_rule", {})
        meta_doc: dict[str, Any] = {
            "id": p_id,
            "slot": p_slot,
            "gender": p_rec.get("gender", gender),
            "glb": part_glb.name,
            "masks": copied_masks,
            "dyeable": bool(shader_cfg.get("dyeable", "dye" in copied_masks)),
            "default_tint": shader_cfg.get("default_tint"),
        }
        if hg_cfg:
            meta_doc["hair_mode"] = hg_cfg.get("hair_mode", "cap")
        (parts_out_dir / f"{p_id}.meta.json").write_text(
            json.dumps(meta_doc, ensure_ascii=False, indent=2) + "\n",
            encoding="utf-8",
        )
        manifest["parts"].setdefault(p_slot, []).append(p_id)
        log(f"部件匯出：{part_glb.name}（{part_glb.stat().st_size} bytes，遮罩 {list(copied_masks.keys())}）")

    # 4. 整備手持道具（不降面不重烘，只做握點歸零、AO 下限與 WEBP 匯出）
    props_cfg = rec.get("equipped_props", {})
    if isinstance(props_cfg, dict) and props_cfg:
        pipe_path = pathlib.Path(rec.get("defaults", proj / "pipelines/p1_player.json"))
        ao_floor = 0.4
        if pipe_path.is_file():
            pipe_cfg = json.loads(pipe_path.read_text(encoding="utf-8"))
            ao_floor = float(pipe_cfg.get("pbr_rules", {}).get("ao_floor", 0.4))
        props_out_dir = out_dir / "props"
        manifest["props"] = {}
        for prop_id, spec in props_cfg.items():
            if not isinstance(spec, dict) or not spec.get("glb"):
                continue
            p_meta = pprop.prepare_one_prop(prop_id, spec, props_out_dir, ao_floor, img_fmt, img_q)
            manifest["props"][prop_id] = {
                "glb": f"props/{prop_id}.glb",
                "socket": p_meta["socket"],
            }

    (out_dir / "character_manifest.json").write_text(
        json.dumps(manifest, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )

    # 同步 export_report.json 供 qa_static_matrix 比對 8acba42 基線
    anim_report = work / "anim" / "export_report.json"
    if anim_report.is_file():
        exp_dir = work / "export"
        exp_dir.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(anim_report, exp_dir / "export_report.json")
    log(f"分檔匯出完成 → {out_dir}")
    return 0


def main() -> int:
    argv = sys.argv[sys.argv.index("--") + 1 :]
    recipe_path = pathlib.Path(argv[0]).resolve()
    art_override = argv[2] if len(argv) >= 3 and argv[1] == "--art-source" else None
    loaded = pr.load_recipe(recipe_path, art_source_override=art_override)
    if loaded["recipe"]["kind"] == "part":
        return _export_part_recipe(loaded)
    return _export_character_split(loaded, art_override)


if __name__ == "__main__":
    sys.exit(main())
