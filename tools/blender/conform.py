"""單件部件減面、Smart UV 展開、Cycles GPU PBR 烘焙（margin=16px）與 AO 烘焙。

用法：
    blender --background --factory-startup --python tools/blender/conform.py -- <part_recipe.json> [--ao-only]
"""

import json
import math
import pathlib
import sys
import time
from typing import Any

sys.dont_write_bytecode = True

import bmesh  # noqa: E402
import bpy  # noqa: E402
import numpy as np  # noqa: E402

BLENDER_DIR = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(BLENDER_DIR))
sys.path.insert(0, str(BLENDER_DIR.parent / "pipeline"))

import normalize as nm  # noqa: E402
import recipe as pr  # noqa: E402

AO_DISTANCE_M = 0.2
AO_SAMPLES = 64


def log(msg: str) -> None:
    print(f"[conform {time.strftime('%H:%M:%S')}] {msg}", flush=True)


def enable_gpu() -> str:
    prefs = bpy.context.preferences.addons["cycles"].preferences
    for kind in ("OPTIX", "CUDA"):
        try:
            prefs.compute_device_type = kind
        except TypeError:
            continue
        prefs.get_devices()
        devs = [d for d in prefs.devices if d.type == kind]
        if devs:
            for d in prefs.devices:
                d.use = d.type == kind
            return kind
    return "CPU"


def tri_count(obj: bpy.types.Object) -> int:
    return sum(len(p.vertices) - 2 for p in obj.data.polygons)


def remove_loose_verts(obj: bpy.types.Object) -> int:
    """移除沒有連到任何面的孤立頂點，確保 C 層孤立頂點閘門為 0。"""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    loose = [v for v in bm.verts if not v.link_faces]
    removed = len(loose)
    if loose:
        bmesh.ops.delete(bm, geom=loose, context="VERTS")
        bm.to_mesh(obj.data)
    bm.free()
    return removed


def merged_copy(srcs: list[bpy.types.Object], name: str, weld: float = 0.0) -> bpy.types.Object:
    bm = bmesh.new()
    for o in srcs:
        bm.from_mesh(o.data)
    if weld > 0.0:
        bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=weld)
    loose = [v for v in bm.verts if not v.link_faces]
    if loose:
        bmesh.ops.delete(bm, geom=loose, context="VERTS")
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.clear()
    obj = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def _boundary_loops(bm: bmesh.types.BMesh) -> list[tuple[list[Any], float, float]]:
    edges = [e for e in bm.edges if e.is_boundary]
    parent: dict[int, int] = {}

    def find(a: int) -> int:
        while parent.setdefault(a, a) != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a

    for e in edges:
        parent[find(e.verts[0].index)] = find(e.verts[1].index)
    groups: dict[int, list[Any]] = {}
    for e in edges:
        groups.setdefault(find(e.verts[0].index), []).append(e)
    out = []
    for g in groups.values():
        z = sum((e.verts[0].co.z + e.verts[1].co.z) / 2.0 for e in g) / len(g)
        out.append((g, z, sum(e.calc_length() for e in g)))
    return out


def weld_neck(obj: bpy.types.Object, z_cut: float) -> dict[str, Any]:
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bm.verts.ensure_lookup_table()
    loops = [lp for lp in _boundary_loops(bm) if abs(lp[1] - z_cut) < 0.03]
    loops.sort(key=lambda lp: -lp[2])
    info: dict[str, Any] = {
        "candidates": [(round(lp[1], 4), round(lp[2], 3), len(lp[0])) for lp in loops[:4]]
    }
    if len(loops) >= 2:
        res = bmesh.ops.bridge_loops(bm, edges=loops[0][0] + loops[1][0])
        info["bridged_faces"] = len(res["faces"])
        band = [v for v in bm.verts if abs(v.co.z - z_cut) < 0.015]
        for _ in range(6):
            bmesh.ops.smooth_vert(bm, verts=band, factor=0.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)
        info["smoothed_verts"] = len(band)
    loose = [v for v in bm.verts if not v.link_faces]
    if loose:
        bmesh.ops.delete(bm, geom=loose, context="VERTS")
    bm.to_mesh(obj.data)
    bm.free()
    return info


def _apply_modifier(obj: bpy.types.Object, mod: bpy.types.Modifier) -> None:
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(obj.evaluated_get(dg))
    old = obj.data
    obj.modifiers.remove(mod)
    obj.data = me
    bpy.data.meshes.remove(old)


def decimate(obj: bpy.types.Object, target: int, symmetry: bool = False) -> list[int]:
    steps: list[int] = []
    while True:
        n = tri_count(obj)
        steps.append(n)
        if n <= target * 1.03 or len(steps) > 8:
            remove_loose_verts(obj)
            return steps
        mod = obj.modifiers.new("dec", "DECIMATE")
        mod.decimate_type = "COLLAPSE"
        mod.ratio = max(target / n, 0.1)
        mod.use_collapse_triangulate = True
        if symmetry:
            mod.use_symmetry = True
            mod.symmetry_axis = "X"
        _apply_modifier(obj, mod)


def select_only(objs: list[bpy.types.Object], active: bpy.types.Object) -> None:
    for o in bpy.context.view_layer.objects:
        o.select_set(False)
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = active


def unwrap_smart_uv(obj: bpy.types.Object) -> None:
    select_only([obj], obj)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66.0), island_margin=0.002)
    bpy.ops.uv.pack_islands(margin=0.004)
    bpy.ops.object.mode_set(mode="OBJECT")


def _new_image(name: str, size: int, color: bool) -> bpy.types.Image:
    img = bpy.data.images.new(name, size, size, alpha=False)
    img.colorspace_settings.name = "sRGB" if color else "Non-Color"
    return img


def add_occlusion(mat: bpy.types.Material) -> None:
    nt = mat.node_tree
    if any(n.type == "GROUP" and n.node_tree and n.node_tree.name == "glTF Material Output" for n in nt.nodes):
        return
    ng = bpy.data.node_groups.get("glTF Material Output")
    if ng is None:
        ng = bpy.data.node_groups.new("glTF Material Output", "ShaderNodeTree")
        ng.interface.new_socket("Occlusion", in_out="INPUT", socket_type="NodeSocketFloat")
    grp = nt.nodes.new("ShaderNodeGroup")
    grp.node_tree = ng
    sep = next(n for n in nt.nodes if n.type == "SEPARATE_COLOR")
    nt.links.new(sep.outputs["Red"], grp.inputs["Occlusion"])


def build_low_material(name: str, imgs: dict[str, bpy.types.Image]) -> bpy.types.Material:
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    nodes = {}
    for key, img in imgs.items():
        n = nt.nodes.new("ShaderNodeTexImage")
        n.image = img
        n.name = key
        nodes[key] = n
    nt.links.new(nodes["color"].outputs["Color"], bsdf.inputs["Base Color"])
    sep = nt.nodes.new("ShaderNodeSeparateColor")
    nt.links.new(nodes["orm"].outputs["Color"], sep.inputs["Color"])
    nt.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
    nt.links.new(sep.outputs["Blue"], bsdf.inputs["Metallic"])
    nm_node = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(nodes["normal"].outputs["Color"], nm_node.inputs["Color"])
    nt.links.new(nm_node.outputs["Normal"], bsdf.inputs["Normal"])
    add_occlusion(mat)
    return mat


def _source_images(mat: bpy.types.Material) -> dict[str, Any]:
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")

    def upstream_image(sock: Any) -> Any:
        stack = [sock]
        while stack:
            s = stack.pop()
            for link in s.links:
                n = link.from_node
                if n.type == "TEX_IMAGE":
                    return n
                stack.extend(i for i in n.inputs if i.is_linked)
        return None

    return {
        "color": upstream_image(bsdf.inputs["Base Color"]),
        "orm": upstream_image(bsdf.inputs["Roughness"]) or upstream_image(bsdf.inputs["Metallic"]),
    }


def _set_emission_source(mats: list[bpy.types.Material], key: str) -> list[Any]:
    saved = []
    for mat in mats:
        nt = mat.node_tree
        out = next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL" and n.is_active_output)
        prev = out.inputs["Surface"].links[0].from_socket if out.inputs["Surface"].is_linked else None
        em = nt.nodes.new("ShaderNodeEmission")
        img = _source_images(mat).get(key)
        if img is not None:
            nt.links.new(img.outputs["Color"], em.inputs["Color"])
        else:
            em.inputs["Color"].default_value = (1.0, 0.5, 0.0, 1.0) if key == "orm" else (0.5, 0.5, 0.5, 1.0)
        nt.links.new(em.outputs["Emission"], out.inputs["Surface"])
        saved.append((mat, out, prev, em))
    return saved


def _restore_sources(saved: list[Any]) -> None:
    for mat, out, prev, em in saved:
        nt = mat.node_tree
        if prev is not None:
            nt.links.new(prev, out.inputs["Surface"])
        nt.nodes.remove(em)


def _save_png(img: bpy.types.Image, path: pathlib.Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    img.filepath_raw = str(path.resolve())
    img.file_format = "PNG"
    img.save()


def bake_pass(
    low: bpy.types.Object,
    srcs: list[bpy.types.Object],
    mat: bpy.types.Material,
    key: str,
    kind: str,
    extrusion: float,
    margin_px: int,
) -> None:
    nt = mat.node_tree
    for n in nt.nodes:
        n.select = False
    node = nt.nodes[key]
    node.select = True
    nt.nodes.active = node
    scene = bpy.context.scene
    b = scene.render.bake
    b.use_selected_to_active = True
    b.cage_extrusion = extrusion
    b.max_ray_distance = extrusion * 2.5
    b.margin = int(margin_px)
    b.target = "IMAGE_TEXTURES"
    if kind == "NORMAL":
        b.normal_space = "TANGENT"
        b.normal_r, b.normal_g, b.normal_b = "POS_X", "POS_Y", "POS_Z"
    select_only(srcs, low)
    bpy.ops.object.bake(type=kind)


def bake_ao(
    name: str,
    low: bpy.types.Object,
    srcs: list[bpy.types.Object],
    mat: bpy.types.Material,
    extrusion: float,
    margin_px: int,
    ao_floor: float,
    out_dir: pathlib.Path,
) -> dict[str, Any]:
    scene = bpy.context.scene
    keep = set(srcs) | {low}
    hidden = [o for o in scene.objects if o.type == "MESH" and o not in keep and not o.hide_render]
    for o in hidden:
        o.hide_render = True
    shown = [o for o in keep if o.hide_render]
    for o in shown:
        o.hide_render = False
    flags = ("visible_diffuse", "visible_glossy", "visible_shadow", "visible_transmission")
    saved_flags = {f: getattr(low, f) for f in flags}
    for f in flags:
        setattr(low, f, False)
    if scene.world is None:
        scene.world = bpy.data.worlds.new("bake_world")
    old_dist, old_samples = scene.world.light_settings.distance, scene.cycles.samples
    scene.world.light_settings.distance = AO_DISTANCE_M
    scene.cycles.samples = AO_SAMPLES
    orm = mat.node_tree.nodes["orm"].image
    w, h = orm.size
    ao_img = bpy.data.images.new(f"{name}_ao", w, h, alpha=False)
    ao_img.colorspace_settings.name = "Non-Color"
    node = mat.node_tree.nodes.new("ShaderNodeTexImage")
    node.image = ao_img
    node.name = "ao"
    try:
        bake_pass(low, srcs, mat, "ao", "AO", extrusion, margin_px)
    finally:
        mat.node_tree.nodes.remove(node)
        for o in hidden:
            o.hide_render = False
        for o in shown:
            o.hide_render = True
        for f, v in saved_flags.items():
            setattr(low, f, v)
        scene.world.light_settings.distance = old_dist
        scene.cycles.samples = old_samples
    a = np.empty(w * h * 4, np.float32)
    ao_img.pixels.foreach_get(a)
    o = np.empty(w * h * 4, np.float32)
    orm.pixels.foreach_get(o)
    baked = a[0::4] > 0.0
    o[0::4] = np.where(baked, np.maximum(a[0::4], ao_floor), 1.0)
    orm.pixels.foreach_set(o)
    orm.update()
    _save_png(orm, out_dir / f"{name}_orm.png")
    if orm.packed_file is not None:
        orm.pack()
    _save_png(ao_img, out_dir / f"{name}_ao.png")
    vals = a[0::4][baked]
    bpy.data.images.remove(ao_img)
    return {
        "ao_mean": round(float(vals.mean()), 3) if len(vals) else 1.0,
        "ao_p05": round(float(np.percentile(vals, 5)), 3) if len(vals) else 1.0,
        "floored_pct": round(float((vals < ao_floor).mean() * 100), 1) if len(vals) else 0.0,
    }


def _inpaint_black_bake_holes(imgs: dict[str, bpy.types.Image], passes: int = 16, thresh: float = 0.015) -> int:
    """修補 Cycles 烘焙射線漏打中產生的孤立純黑小洞與 UV 接縫黑邊（以有效鄰域均值同步填補 color／orm／normal）。"""
    col_img = imgs["color"]
    w, h = col_img.size
    buf_c = np.empty(w * h * 4, dtype=np.float32)
    col_img.pixels.foreach_get(buf_c)
    c_arr = buf_c.reshape(h, w, 4)

    valid = c_arr[:, :, :3].max(axis=2) >= thresh
    init_invalid = int((~valid).sum())
    if init_invalid == 0 or not valid.any():
        return 0

    aux_arrs: dict[str, np.ndarray] = {}
    for k in ("orm", "normal"):
        if k in imgs and imgs[k].size[0] == w and imgs[k].size[1] == h:
            b = np.empty(w * h * 4, dtype=np.float32)
            imgs[k].pixels.foreach_get(b)
            aux_arrs[k] = b.reshape(h, w, 4)

    filled_total = 0
    for _ in range(passes):
        acc_c = np.zeros((h, w, 3), dtype=np.float32)
        acc_aux = {k: np.zeros((h, w, 3), dtype=np.float32) for k in aux_arrs}
        cnt = np.zeros((h, w), dtype=np.float32)
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (1, -1), (-1, 1), (-1, -1)):
            nb_v = np.roll(valid, (dy, dx), axis=(0, 1))
            w_dir = 1.0 if (dy == 0 or dx == 0) else 0.5
            wf = nb_v.astype(np.float32) * w_dir
            acc_c += np.roll(c_arr[:, :, :3], (dy, dx), axis=(0, 1)) * wf[:, :, None]
            for k, arr in aux_arrs.items():
                acc_aux[k] += np.roll(arr[:, :, :3], (dy, dx), axis=(0, 1)) * wf[:, :, None]
            cnt += wf
        fill = (~valid) & (cnt > 0.0)
        n_fill = int(fill.sum())
        if n_fill == 0:
            break
        inv_cnt = 1.0 / np.maximum(cnt[fill], 1e-6)
        c_arr[fill, :3] = acc_c[fill] * inv_cnt[:, None]
        c_arr[fill, 3] = 1.0
        for k, arr in aux_arrs.items():
            arr[fill, :3] = acc_aux[k][fill] * inv_cnt[:, None]
            arr[fill, 3] = 1.0
        valid |= fill
        filled_total += n_fill

    col_img.pixels.foreach_set(c_arr.ravel())
    col_img.update()
    for k, arr in aux_arrs.items():
        imgs[k].pixels.foreach_set(arr.ravel())
        imgs[k].update()
    return filled_total


def bake_pbr_set(
    part_name: str,
    low: bpy.types.Object,
    srcs: list[bpy.types.Object],
    tex_px: int,
    extrusion: float,
    margin_px: int,
    ao_floor: float,
    out_dir: pathlib.Path,
    inpaint_holes: bool = False,
) -> dict[str, Any]:
    imgs = {
        "color": _new_image(f"{part_name}_color", tex_px, True),
        "orm": _new_image(f"{part_name}_orm", tex_px, False),
        "normal": _new_image(f"{part_name}_normal", tex_px, False),
    }
    mat = build_low_material(f"{part_name}_mat", imgs)
    low.data.materials.clear()
    low.data.materials.append(mat)
    for poly in low.data.polygons:
        poly.use_smooth = True
    src_mats = list({m for o in srcs for m in o.data.materials if m})
    bake_pass(low, srcs, mat, "normal", "NORMAL", extrusion, margin_px)
    for key in ("color", "orm"):
        saved = _set_emission_source(src_mats, key)
        bake_pass(low, srcs, mat, key, "EMIT", extrusion, margin_px)
        _restore_sources(saved)
    inpainted = _inpaint_black_bake_holes(imgs, passes=max(margin_px, 16)) if inpaint_holes else 0
    for key, img in imgs.items():
        _save_png(img, out_dir / f"{part_name}_{key}.png")
    ao_info = bake_ao(part_name, low, srcs, mat, extrusion, margin_px, ao_floor, out_dir)
    for img in imgs.values():
        img.pack()
    out = {"tex_px": tex_px, "margin_px": margin_px, "ao": ao_info}
    if inpainted:
        out["inpainted_px"] = inpainted
    return out


def main() -> int:
    argv = sys.argv[sys.argv.index("--") + 1 :]
    recipe_path = pathlib.Path(argv[0]).resolve()
    ao_only = "--ao-only" in argv
    art_override = None
    if "--art-source" in argv:
        art_override = argv[argv.index("--art-source") + 1]

    loaded = pr.load_recipe(recipe_path, art_source_override=art_override)
    rec = loaded["recipe"]
    work = pathlib.Path(loaded["meta"]["work_dir"])
    shared_dir = nm.shared_body_dir(loaded)
    shared_dir.mkdir(parents=True, exist_ok=True)

    rid = rec["id"]
    slot = rec["slot"]
    lod_cfg = rec.get("lod0", {})
    tris_target = int(lod_cfg.get("tris_target", 6000))
    tex_px = int(lod_cfg.get("tex_px", 1024))
    margin_px = int(lod_cfg.get("bake_margin_px", 16))
    ao_floor = float(lod_cfg.get("ao_floor", 0.4))
    extrusion = float(lod_cfg.get("extrusion", 0.012))

    fit_blend = work / "fit" / f"{rid}.blend"
    lod_dir = work / "lod"
    lod_dir.mkdir(parents=True, exist_ok=True)
    out_blend = lod_dir / f"{rid}_lod0.blend"
    report_path = lod_dir / f"{rid}_lod_report.json"

    t0 = time.time()
    if ao_only and out_blend.is_file():
        bpy.ops.wm.open_mainfile(filepath=str(out_blend))
        scene = bpy.context.scene
        scene.render.engine = "CYCLES"
        scene.cycles.device = "GPU"
        dev = enable_gpu()
        mesh_name = "body_head_lod0" if slot == "head" else f"{rid}_lod0"
        low = bpy.data.objects[mesh_name]
        srcs = [o for o in scene.objects if o.type == "MESH" and o != low]
        out_name = "body_head" if slot == "head" else rid
        ao_info = bake_ao(out_name, low, srcs, low.data.materials[0], extrusion, margin_px, ao_floor, lod_dir)
        bpy.ops.wm.save_as_mainfile(filepath=str(out_blend))
        if slot == "head":
            bpy.ops.wm.save_as_mainfile(filepath=str(shared_dir / "body_head_lod0.blend"))
        log(f"{rid} ao_only 完成（{dev}）：{ao_info}")
        return 0

    bpy.ops.wm.open_mainfile(filepath=str(fit_blend))
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "GPU"
    scene.cycles.samples = 4
    dev = enable_gpu()
    report: dict[str, Any] = {"id": rid, "slot": slot, "device": dev}

    if slot == "body":
        body_src = bpy.data.objects["body"]
        lm_path = shared_dir / "body_landmarks.json"
        if lm_path.is_file():
            lm_doc = json.loads(lm_path.read_text(encoding="utf-8"))
            if "z_cut" in lm_doc:
                nm.cut(body_src, float(lm_doc["z_cut"]), keep_above=False)
        report["src_tris"] = tri_count(body_src)
        low = merged_copy([body_src], f"{rid}_lod0", weld=1e-5)
        report["decimate_steps"] = decimate(low, tris_target, symmetry=False)
        report["tris"] = tri_count(low)
        body_src.hide_render = True
        body_src.hide_viewport = True
        bpy.ops.wm.save_as_mainfile(filepath=str(out_blend))
        # 另存乾淨的減面身體供 head 步驟 bridge 接頸與合併烘焙
        low.name = "body_decimated"
        low.data.name = "body_decimated"
        for o in list(bpy.data.objects):
            if o != low:
                bpy.data.objects.remove(o, do_unlink=True)
        bpy.ops.wm.save_as_mainfile(filepath=str(shared_dir / "body_decimated.blend"))
        report["seconds"] = round(time.time() - t0, 1)
        report_path.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        log(f"{rid} 減面完成：{report['tris']} 面（{report['seconds']}s）")
        return 0

    if slot == "head":
        # fit/<head>.blend 內已包含切好的高模 body 與 head
        body_hi = bpy.data.objects["body"]
        head_hi = bpy.data.objects["head"]
        z_cut = float(max(v.co.z for v in body_hi.data.vertices))
        head_piece = merged_copy([head_hi], "head_tmp", weld=1e-5)
        nm.cut(head_piece, z_cut, keep_above=True)
        head_steps = decimate(head_piece, tris_target, symmetry=False)

        body_dec_path = shared_dir / "body_decimated.blend"
        if body_dec_path.is_file():
            body_piece = nm.append_object(body_dec_path, "body_decimated", "body_tmp")
            body_steps = [tri_count(body_piece)]
        else:
            body_piece = merged_copy([body_hi], "body_tmp", weld=1e-5)
            body_steps = decimate(body_piece, 5000, symmetry=False)

        low = merged_copy([body_piece, head_piece], "body_head_lod0")
        bpy.data.objects.remove(body_piece, do_unlink=True)
        bpy.data.objects.remove(head_piece, do_unlink=True)
        report["weld"] = weld_neck(low, z_cut)
        report["decimate_steps"] = {"body": body_steps, "head": head_steps}
        report["tris"] = tri_count(low)
        unwrap_smart_uv(low)
        bake_info = bake_pbr_set(
            "body_head",
            low,
            [body_hi, head_hi],
            tex_px,
            extrusion,
            margin_px,
            ao_floor,
            shared_dir,
            inpaint_holes=True,
        )
        report.update(bake_info)
        for o in (body_hi, head_hi):
            o.hide_render = True
            o.hide_viewport = True
        bpy.ops.wm.save_as_mainfile(filepath=str(shared_dir / "body_head_lod0.blend"))
        bpy.ops.wm.save_as_mainfile(filepath=str(out_blend))
        select_only([low], low)
        bpy.ops.export_scene.fbx(
            filepath=str(shared_dir / "body_head_mixamo.fbx"),
            use_selection=True,
            path_mode="COPY",
            embed_textures=True,
            apply_unit_scale=True,
        )
        report["seconds"] = round(time.time() - t0, 1)
        report_path.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        log(f"body_head 烘焙完成：{report['tris']} 面，AO={report['ao']}（{report['seconds']}s）")
        return 0

    # 一般可穿戴部件（hair / headgear / top / bottom / shoes）
    src_obj = bpy.data.objects.get(rid) or next(o for o in scene.objects if o.type == "MESH")
    report["src_tris"] = tri_count(src_obj)
    low = merged_copy([src_obj], f"{rid}_lod0", weld=1e-5)
    report["decimate_steps"] = decimate(low, tris_target, symmetry=False)
    report["tris"] = tri_count(low)
    unwrap_smart_uv(low)
    bake_info = bake_pbr_set(rid, low, [src_obj], tex_px, extrusion, margin_px, ao_floor, lod_dir)
    report.update(bake_info)
    src_obj.hide_render = True
    src_obj.hide_viewport = True
    bpy.ops.wm.save_as_mainfile(filepath=str(out_blend))
    report["seconds"] = round(time.time() - t0, 1)
    report_path.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    log(f"{rid} 烘焙完成：{report['tris']} 面，AO={report['ao']}（{report['seconds']}s）")
    return 0


if __name__ == "__main__":
    sys.exit(main())
