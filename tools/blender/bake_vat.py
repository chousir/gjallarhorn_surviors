"""怪物 UV2 頂點動畫貼圖（VAT）離線烘焙與靜態 GLB 匯出器（支援 LOD0 + 怪群低模雙層）。

用法：
    blender --background --factory-startup --python tools/blender/bake_vat.py -- <recipes/monsters/mob_xxx.json> [--art-source <dir>]

設計原則：
1. 每個頂點以 UV2.x = (vi + 0.5) / tex_w 精準定址，不依賴會被 glTF/Godot 重排的 VERTEX_ID。
2. 座標轉換嚴格對齊 Blender -> glTF/Godot（export_yup=True）：(bx, by, bz) -> (bx, bz, -by)。
3. 輸出 HALF-FLOAT EXR（無損 ZIP），儲存相對於靜止姿的位移 delta 與變形後法線，並鎖定 Godot 無損／無 mipmap `.import`。
4. 靜態 GLB 強制鎖定 `meshes/create_shadow_meshes=false`，讓陰影通道同步跟隨 VAT 變形。
"""

import json
import pathlib
import re
import sys
import time
from typing import Any

sys.dont_write_bytecode = True

import bpy  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Matrix  # noqa: E402

BLENDER_DIR = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(BLENDER_DIR))
sys.path.insert(0, str(BLENDER_DIR.parent / "pipeline"))

import recipe as pr  # noqa: E402

CLIP_ORDER = ("idle", "move", "attack", "death")


def log(msg: str) -> None:
    print(f"[bake_vat {time.strftime('%H:%M:%S')}] {msg}", flush=True)


def _upsert_import_file(path: pathlib.Path, header: str, required: dict[str, str]) -> None:
    if path.is_file():
        text = path.read_text(encoding="utf-8", errors="ignore")
        for key, val in required.items():
            pat = re.compile(rf"^{re.escape(key)}=.*$", re.MULTILINE)
            if pat.search(text):
                text = pat.sub(f"{key}={val}", text)
            else:
                text = text.rstrip() + f"\n{key}={val}\n"
        path.write_text(text, encoding="utf-8")
        return
    lines = [header.rstrip(), "", "[params]", ""]
    for key, val in required.items():
        lines.append(f"{key}={val}")
    path.write_text("\n".join(lines) + "\n", encoding="utf-8")


def ensure_vat_exr_import(exr_path: pathlib.Path) -> None:
    """鎖定 VAT EXR 為無損、無 mipmap、禁止 3D 自動轉 VRAM 壓縮。"""
    imp = exr_path.with_suffix(".exr.import")
    header = '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"'
    required = {
        "compress/mode": "0",
        "mipmaps/generate": "false",
        "detect_3d/compress_to": "0",
        "process/hdr_clamp_exposure": "false",
        "process/fix_alpha_border": "false",
    }
    _upsert_import_file(imp, header, required)


def ensure_vat_glb_import(glb_path: pathlib.Path) -> None:
    """鎖定靜態 VAT 怪物 GLB 關閉 create_shadow_meshes 與自動 LOD，確保陰影跟隨頂點位移。"""
    imp = glb_path.with_suffix(".glb.import")
    header = '[remap]\n\nimporter="scene"\nimporter_version=1\ntype="PackedScene"'
    required = {
        "meshes/create_shadow_meshes": "false",
        "meshes/generate_lods": "false",
        "meshes/ensure_tangents": "true",
    }
    _upsert_import_file(imp, header, required)


def _save_exr(arr_top_down: np.ndarray, dest: pathlib.Path) -> None:
    """將上到下 (H, W, 4) float32 陣列存成 16-bit Half-Float 無損 ZIP EXR。"""
    dest.parent.mkdir(parents=True, exist_ok=True)
    h, w, _ = arr_top_down.shape
    # Blender 影像緩衝區是下到上，翻轉後寫入 EXR 會還原為第 0 列在頂端（對應 Godot texelFetch y=0）
    bottom_up = arr_top_down[::-1, :, :].astype(np.float32, copy=False)
    img = bpy.data.images.new(dest.stem, width=w, height=h, alpha=True, float_buffer=True)
    img.colorspace_settings.name = "Non-Color"
    img.pixels.foreach_set(bottom_up.ravel())
    scene = bpy.context.scene
    s_img = scene.render.image_settings
    vs = scene.view_settings
    old_fmt = s_img.file_format
    old_depth = s_img.color_depth
    old_codec = s_img.exr_codec
    old_mode = s_img.color_mode
    old_vt = vs.view_transform
    old_look = vs.look
    old_exp = vs.exposure
    old_gam = vs.gamma
    s_img.file_format = "OPEN_EXR"
    s_img.color_depth = "16"
    s_img.exr_codec = "ZIP"
    s_img.color_mode = "RGBA"
    vs.view_transform = "Raw"
    vs.look = "None"
    vs.exposure = 0.0
    vs.gamma = 1.0
    try:
        img.save_render(filepath=str(dest.resolve()), scene=scene)
    finally:
        s_img.file_format = old_fmt
        s_img.color_depth = old_depth
        s_img.exr_codec = old_codec
        s_img.color_mode = old_mode
        vs.view_transform = old_vt
        vs.look = old_look
        vs.exposure = old_exp
        vs.gamma = old_gam
        bpy.data.images.remove(img, do_unlink=True)
    ensure_vat_exr_import(dest)


def _world_pos_and_nrm_godot(obj: bpy.types.Object) -> tuple[np.ndarray, np.ndarray]:
    """讀取當前 depsgraph 評估後的頂點位置與法線，轉成 Godot/glTF 座標 (x, z, -y)。"""
    dg = bpy.context.evaluated_depsgraph_get()
    ev = obj.evaluated_get(dg)
    me = ev.to_mesh()
    n = len(me.vertices)
    pos = np.empty(n * 3, dtype=np.float32)
    nrm = np.empty(n * 3, dtype=np.float32)
    me.vertices.foreach_get("co", pos)
    me.vertices.foreach_get("normal", nrm)
    ev.to_mesh_clear()

    pos = pos.reshape(n, 3)
    nrm = nrm.reshape(n, 3)
    mw = np.array(obj.matrix_world, dtype=np.float32)
    rot = mw[:3, :3]
    trans = mw[:3, 3]
    pos_w = pos @ rot.T + trans
    nrm_w = nrm @ rot.T
    norms = np.linalg.norm(nrm_w, axis=1, keepdims=True)
    nrm_w /= np.maximum(norms, 1e-8)

    # Blender (x, y, z) -> glTF/Godot (x, z, -y)
    pos_gd = np.stack([pos_w[:, 0], pos_w[:, 2], -pos_w[:, 1]], axis=1)
    nrm_gd = np.stack([nrm_w[:, 0], nrm_w[:, 2], -nrm_w[:, 1]], axis=1)
    return pos_gd, nrm_gd


def _find_clip_action(rig: bpy.types.Object, clip_name: str) -> tuple[bpy.types.Action, Any]:
    if rig.animation_data:
        for tr in rig.animation_data.nla_tracks:
            if tr.name == clip_name and tr.strips:
                st = tr.strips[0]
                return st.action, getattr(st, "action_slot", None)
    act = bpy.data.actions.get(clip_name)
    if act is None:
        raise KeyError(f"找不到動作片段：{clip_name}")
    return act, None


def _bake_single_lod(
    rig: bpy.types.Object,
    mesh_obj: bpy.types.Object,
    lod_tag: str,
    mid: str,
    clip_specs: list[tuple[str, bpy.types.Action, Any, bool, int]],
    out_dir: pathlib.Path,
    img_fmt: str,
    img_q: int,
) -> dict[str, Any]:
    """為單一層網格（LOD0 或 Horde）烘焙 VAT EXR 並匯出含 UV2 的靜態 GLB。"""
    # 1. 先切回靜止姿，讀取基準位置
    rig.animation_data.action = None
    for pb in rig.pose.bones:
        pb.matrix_basis.identity()
    bpy.context.view_layer.update()
    rest_pos_gd, _ = _world_pos_and_nrm_godot(mesh_obj)
    n_verts = len(rest_pos_gd)
    n_tris = sum(len(p.vertices) - 2 for p in mesh_obj.data.polygons)
    if n_verts > 4096:
        raise ValueError(f"{mesh_obj.name} 頂點數 {n_verts} 超過單列 VAT 上限 4096")

    total_rows = sum(item[4] for item in clip_specs)
    pos_tex = np.zeros((total_rows, n_verts, 4), dtype=np.float32)
    nrm_tex = np.zeros((total_rows, n_verts, 4), dtype=np.float32)
    pos_tex[:, :, 3] = 1.0
    nrm_tex[:, :, 3] = 1.0

    # 2. 逐片段逐幀評估變形並寫入 VAT 矩陣
    row = 0
    clip_ranges: dict[str, dict[str, Any]] = {}
    max_abs_delta = 0.0
    death_final_min_y = None
    for cname, act, slot, is_loop, frame_count in clip_specs:
        rig.animation_data.action = act
        if slot is not None:
            rig.animation_data.action_slot = slot
        f0 = int(act.frame_range[0])
        start_row = row
        for k in range(frame_count):
            bpy.context.scene.frame_set(f0 + k)
            p_gd, n_gd = _world_pos_and_nrm_godot(mesh_obj)
            delta = p_gd - rest_pos_gd
            pos_tex[row, :, :3] = delta
            nrm_tex[row, :, :3] = n_gd
            max_abs_delta = max(max_abs_delta, float(np.abs(delta).max()))
            if cname == "death" and k == frame_count - 1:
                death_final_min_y = round(float(p_gd[:, 1].min()), 4)
            row += 1
        clip_ranges[cname] = {
            "start_row": start_row,
            "frame_count": frame_count,
            "loop": is_loop,
        }

    # 切回靜止姿
    rig.animation_data.action = None
    for pb in rig.pose.bones:
        pb.matrix_basis.identity()
    bpy.context.view_layer.update()

    # 3. 儲存無損 Half-Float EXR（位置位移 + 變形法線）
    pos_exr = out_dir / f"{mid}_{lod_tag}_vat_pos.exr"
    nrm_exr = out_dir / f"{mid}_{lod_tag}_vat_nrm.exr"
    _save_exr(pos_tex, pos_exr)
    _save_exr(nrm_tex, nrm_exr)

    # 4. 建立無骨架、含 UV2 定址的乾淨靜態網格複本並匯出 GLB（暫改原網格名避免 Blender 加 .001）
    orig_obj_name = mesh_obj.name
    orig_me_name = mesh_obj.data.name
    mesh_obj.name = f"_rigged_{orig_obj_name}"
    mesh_obj.data.name = f"_rigged_{orig_me_name}"
    static_me = mesh_obj.data.copy()
    static_me.name = f"{mid}_{lod_tag}"
    mw = mesh_obj.matrix_world.copy()
    static_me.transform(mw)

    # 確保 UV1 存在並新增 UV2（UVMap_VAT）：u = (vi + 0.5) / tex_w
    while len(static_me.uv_layers) > 1:
        static_me.uv_layers.remove(static_me.uv_layers[-1])
    uv2 = static_me.uv_layers.new(name="UVMap_VAT")
    inv_w = 1.0 / float(n_verts)
    for li, loop in enumerate(static_me.loops):
        vi = loop.vertex_index
        uv2.data[li].uv = ((vi + 0.5) * inv_w, 0.5)

    static_obj = bpy.data.objects.new(f"{mid}_{lod_tag}", static_me)
    static_obj.matrix_world = Matrix.Identity(4)
    bpy.context.scene.collection.objects.link(static_obj)
    for poly in static_me.polygons:
        poly.use_smooth = True

    glb_path = out_dir / f"{mid}_{lod_tag}.glb"
    bpy.ops.object.select_all(action="DESELECT")
    static_obj.select_set(True)
    bpy.context.view_layer.objects.active = static_obj
    bpy.ops.export_scene.gltf(
        filepath=str(glb_path.resolve()),
        export_format="GLB",
        use_selection=True,
        export_skins=False,
        export_morph=False,
        export_animations=False,
        export_texcoords=True,
        export_normals=True,
        export_tangents=True,
        export_image_format=img_fmt,
        export_image_quality=int(img_q),
    )
    ensure_vat_glb_import(glb_path)

    bpy.data.objects.remove(static_obj, do_unlink=True)
    bpy.data.meshes.remove(static_me, do_unlink=True)
    mesh_obj.name = orig_obj_name
    mesh_obj.data.name = orig_me_name

    return {
        "glb": glb_path.name,
        "glb_bytes": glb_path.stat().st_size,
        "vat_pos": pos_exr.name,
        "vat_pos_bytes": pos_exr.stat().st_size,
        "vat_nrm": nrm_exr.name,
        "vat_nrm_bytes": nrm_exr.stat().st_size,
        "vertex_count": n_verts,
        "tri_count": n_tris,
        "tex_size": [n_verts, total_rows],
        "max_abs_delta_m": round(max_abs_delta, 4),
        "death_final_min_y_m": death_final_min_y,
        "clips": clip_ranges,
    }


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
    vat_cfg = rec.get("vat", {})
    out_dir = pathlib.Path(exp_cfg["out_dir"]).resolve()
    out_dir.mkdir(parents=True, exist_ok=True)

    rig_blend = work / "anim" / f"{mid}_rigged.blend"
    anim_report_path = work / "anim" / f"{mid}_anim_report.json"
    anim_report = json.loads(anim_report_path.read_text(encoding="utf-8"))

    t0 = time.time()
    bpy.ops.wm.open_mainfile(filepath=str(rig_blend))
    rig = bpy.data.objects["rig"]
    lod0 = bpy.data.objects[f"{mid}_lod0"]
    horde = bpy.data.objects[f"{mid}_horde"]

    # 取消所有 NLA track 的靜音干擾，評估期間直接指派 action
    if rig.animation_data:
        for tr in rig.animation_data.nla_tracks:
            tr.mute = True

    fps = int(vat_cfg.get("fps", rec["animations"].get("fps", 24)))
    clip_specs: list[tuple[str, bpy.types.Action, Any, bool, int]] = []
    clips_meta: dict[str, Any] = {}
    row_cursor = 0
    for idx, cname in enumerate(CLIP_ORDER):
        act, slot = _find_clip_action(rig, cname)
        cinfo = anim_report["clips"][cname]
        is_loop = bool(cinfo.get("loop", cname in ("idle", "move")))
        f0, f1 = int(act.frame_range[0]), int(act.frame_range[1])
        # 循環片段去掉與首幀重合的最後一幀，確保環繞內插無停頓
        frame_count = (f1 - f0) if is_loop else (f1 - f0 + 1)
        frame_count = max(frame_count, 2)
        clip_specs.append((cname, act, slot, is_loop, frame_count))
        dur_s = frame_count / float(fps)
        cmeta: dict[str, Any] = {
            "clip_id": idx,
            "start_row": row_cursor,
            "frame_count": frame_count,
            "loop": is_loop,
            "duration_s": round(dur_s, 4),
        }
        if cname == "move":
            stride_m = float(cinfo.get("stride_m", 1.8))
            cmeta["stride_m"] = stride_m
            cmeta["clip_speed_m_s"] = round(stride_m / max(dur_s, 1e-4), 4)
        if cname == "attack":
            cmeta["attack_peak_frame"] = int(cinfo.get("attack_peak_frame", frame_count // 2))
            cmeta["attack_peak_ratio"] = float(cinfo.get("attack_peak_ratio", 0.5))
        clips_meta[cname] = cmeta
        row_cursor += frame_count

    img_fmt = str(exp_cfg.get("image_format", "WEBP"))
    img_q = int(exp_cfg.get("image_quality", 90))

    log(f"開始烘焙 {mid} VAT（共 {row_cursor} 列 @{fps}fps）...")
    lod0_info = _bake_single_lod(rig, lod0, "lod0", mid, clip_specs, out_dir, img_fmt, img_q)
    log(
        f"LOD0 VAT 完成：{lod0_info['tri_count']} 面 / {lod0_info['vertex_count']} 點，"
        f"GLB={lod0_info['glb_bytes']//1024}KB，POS EXR={lod0_info['vat_pos_bytes']//1024}KB，"
        f"死亡末幀 min_y={lod0_info['death_final_min_y_m']}m"
    )
    horde_info = _bake_single_lod(rig, horde, "horde", mid, clip_specs, out_dir, img_fmt, img_q)
    log(
        f"Horde VAT 完成：{horde_info['tri_count']} 面 / {horde_info['vertex_count']} 點，"
        f"GLB={horde_info['glb_bytes']//1024}KB，POS EXR={horde_info['vat_pos_bytes']//1024}KB，"
        f"死亡末幀 min_y={horde_info['death_final_min_y_m']}m"
    )

    has_eyes = "has_emissive_eyes" in prof.get("tags", [])
    emissive_mode = str(prof.get("emissive_mode", "ice_blue" if has_eyes else "none"))
    meta_doc: dict[str, Any] = {
        "schema_version": "2.0",
        "monster_id": mid,
        "render_mode": "multimesh_vat",
        "archetype": prof["archetype"],
        "fps": fps,
        "total_rows": row_cursor,
        "height_m": float(prof["height_m"]),
        "scale_ref_height_m": float(prof.get("scale_ref_height_m", prof["height_m"])),
        "visual_scale": float(prof.get("visual_scale", 1.0)),
        "hover_z_m": float(prof.get("hover_z_m", 0.0)),
        "logic_radius_m": float(prof["logic_radius_m"]),
        "has_emissive_eyes": has_eyes,
        "emissive_mode": emissive_mode,
        "horde_switch_threshold": int(vat_cfg.get("horde_switch_threshold", 120)),
        "corpse_pool_capacity": int(vat_cfg.get("corpse_pool_capacity", 96)),
        "corpse_fade_delay_s": float(vat_cfg.get("corpse_fade_delay_s", 1.2)),
        "corpse_fade_duration_s": float(vat_cfg.get("corpse_fade_duration_s", 0.8)),
        "clips": clips_meta,
        "lod0": {k: v for k, v in lod0_info.items() if k != "clips"},
        "horde": {k: v for k, v in horde_info.items() if k != "clips"},
        "bake_seconds": round(time.time() - t0, 1),
    }
    meta_path = out_dir / f"{mid}_vat.meta.json"
    meta_path.write_text(json.dumps(meta_doc, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    log(f"寫入 VAT 詮釋檔：{meta_path}（耗時 {meta_doc['bake_seconds']}s）")
    return 0


if __name__ == "__main__":
    sys.exit(main())
