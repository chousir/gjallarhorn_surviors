"""怪物單體正規化、雙層減面（LOD0 + 怪群低模）、Smart UV 與 Cycles GPU PBR/AO 烘焙。

用法：
    blender --background --factory-startup --python tools/blender/monster_conform.py -- <recipes/monsters/mob_xxx.json> [--art-source <dir>]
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
from mathutils import Matrix  # noqa: E402

BLENDER_DIR = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(BLENDER_DIR))
sys.path.insert(0, str(BLENDER_DIR.parent / "pipeline"))

import conform as cf  # noqa: E402
import normalize as nm  # noqa: E402
import recipe as pr  # noqa: E402
import review_render as rr  # noqa: E402


def log(msg: str) -> None:
    print(f"[monster_conform {time.strftime('%H:%M:%S')}] {msg}", flush=True)


def import_source_meshes(path: pathlib.Path, name: str) -> list[bpy.types.Object]:
    """匯入來源 GLB，套用世界變換並清除父子關係與非網格物件。"""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(path))
    new = [o for o in bpy.data.objects if o not in before]
    meshes = [o for o in new if o.type == "MESH"]
    if not meshes:
        raise RuntimeError(f"來源 GLB 內找不到網格：{path}")
    for o in new:
        if o.type != "MESH":
            bpy.data.objects.remove(o, do_unlink=True)
    for idx, obj in enumerate(meshes):
        mw = obj.matrix_world.copy()
        obj.parent = None
        obj.data.transform(mw)
        obj.matrix_world = Matrix.Identity(4)
        obj.name = name if len(meshes) == 1 else f"{name}_{idx}"
        obj.data.name = obj.name
    return meshes


def normalize_meshes(meshes: list[bpy.types.Object], front: str, height_m: float) -> dict[str, Any]:
    """統一正面朝 -Y、身高縮放至 height_m、水平置中、腳底貼齊 Z=0。"""
    angle = {"+x": -90.0, "-x": 90.0, "+y": 180.0, "-y": 0.0}[front]
    rot = Matrix.Rotation(math.radians(angle), 4, "Z") if angle != 0.0 else None
    all_v: list[np.ndarray] = []
    for obj in meshes:
        if rot is not None:
            obj.data.transform(rot)
        all_v.append(nm.verts(obj))
    stacked = np.vstack(all_v)
    lo, hi = stacked.min(0), stacked.max(0)
    raw_h = max(float(hi[2] - lo[2]), 1e-6)
    scale = height_m / raw_h
    tx = -(float(lo[0]) + float(hi[0])) * 0.5 * scale
    ty = -(float(lo[1]) + float(hi[1])) * 0.5 * scale
    tz = -float(lo[2]) * scale
    xform = Matrix.Translation((tx, ty, tz)) @ Matrix.Scale(scale, 4)
    norm_v: list[np.ndarray] = []
    for obj in meshes:
        obj.data.transform(xform)
        obj.matrix_world = Matrix.Identity(4)
        norm_v.append(nm.verts(obj))
    nv = np.vstack(norm_v)
    nlo, nhi = nv.min(0), nv.max(0)
    # 估算落地半徑：四足怪涵蓋前後腳掌跨距，雙足怪排除平舉手臂的外展寬度
    lower = nv[nv[:, 2] <= height_m * 0.45]
    if len(lower) > 10:
        footprint_r = float(np.percentile(np.linalg.norm(lower[:, :2], axis=1), 95))
    else:
        footprint_r = float(max(nhi[0] - nlo[0], nhi[1] - nlo[1]) * 0.5)
    return {
        "scale": round(scale, 5),
        "bbox_min": [round(float(x), 4) for x in nlo],
        "bbox_max": [round(float(x), 4) for x in nhi],
        "height_m": round(float(nhi[2] - nlo[2]), 4),
        "footprint_radius_m": round(footprint_r, 4),
    }


def clean_mesh_topology(obj: bpy.types.Object, weld: float = 1e-5) -> dict[str, int]:
    """清理重複頂點、孤立頂點、退化面、真非流形邊（>2 面共用）並統一外法線與三角化。"""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    if weld > 0.0:
        bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=weld)
    bmesh.ops.dissolve_degenerate(bm, dist=1e-4, edges=bm.edges[:])

    # 若存在 >2 面共用的真非流形邊，移除面積最小的多餘內部 fin 面直到為 0
    removed_nm_faces = 0
    for _ in range(8):
        bad_edges = [e for e in bm.edges if len(e.link_faces) > 2]
        if not bad_edges:
            break
        kill_faces: set[Any] = set()
        for e in bad_edges:
            faces_sorted = sorted(e.link_faces, key=lambda f: f.calc_area())
            for f in faces_sorted[: len(faces_sorted) - 2]:
                kill_faces.add(f)
        if not kill_faces:
            break
        bmesh.ops.delete(bm, geom=list(kill_faces), context="FACES")
        removed_nm_faces += len(kill_faces)

    # 移除孤立邊與孤立頂點
    wire_edges = [e for e in bm.edges if len(e.link_faces) == 0]
    if wire_edges:
        bmesh.ops.delete(bm, geom=wire_edges, context="EDGES")
    loose_verts = [v for v in bm.verts if not v.link_faces]
    if loose_verts:
        bmesh.ops.delete(bm, geom=loose_verts, context="VERTS")

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.update()

    bm_chk = bmesh.new()
    bm_chk.from_mesh(obj.data)
    stats = {
        "verts": len(bm_chk.verts),
        "tris": sum(len(f.verts) - 2 for f in bm_chk.faces),
        "true_non_manifold_edges": sum(1 for e in bm_chk.edges if len(e.link_faces) > 2),
        "boundary_edges": sum(1 for e in bm_chk.edges if e.is_boundary),
        "isolated_verts": sum(1 for v in bm_chk.verts if not v.link_faces),
        "removed_nm_faces": removed_nm_faces,
    }
    bm_chk.free()
    return stats


def decimate_preserving_uv(
    src_obj: bpy.types.Object, name: str, target_tris: int
) -> tuple[bpy.types.Object, list[int]]:
    """從已展好 UV 的 LOD0 複製並減面產生怪群低模層，盡量保護 UV 縫，必要時放寬以達預算。"""
    dup_me = src_obj.data.copy()
    dup_me.name = name
    low = bpy.data.objects.new(name, dup_me)
    bpy.context.scene.collection.objects.link(low)

    steps: list[int] = []
    # 先嘗試保護 UV 接縫，若無法降至目標 1.15 倍內則放寬 delimit 確保達標
    for delimit in ({"UV"}, set()):
        for _ in range(6):
            n = cf.tri_count(low)
            steps.append(n)
            if n <= int(target_tris * 1.04):
                break
            mod = low.modifiers.new("dec_horde", "DECIMATE")
            mod.decimate_type = "COLLAPSE"
            mod.ratio = max(target_tris / max(n, 1), 0.15)
            mod.use_collapse_triangulate = True
            if delimit:
                mod.delimit = delimit
            cf._apply_modifier(low, mod)
            n_after = cf.tri_count(low)
            if n_after >= n - 8:
                break
        if cf.tri_count(low) <= int(target_tris * 1.15):
            break

    clean_mesh_topology(low, weld=0.0)
    for poly in low.data.polygons:
        poly.use_smooth = True
    return low, steps


def inspect_normal_blue_mean(img: bpy.types.Image) -> float:
    w, h = img.size
    buf = np.empty(w * h * 4, dtype=np.float32)
    img.pixels.foreach_get(buf)
    arr = buf.reshape(h, w, 4)
    # 排除接近純黑背景（僅統計已烘焙像素）
    valid = (arr[:, :, 0] + arr[:, :, 1] + arr[:, :, 2]) > 0.1
    if not valid.any():
        return 0.0
    return round(float(arr[:, :, 2][valid].mean()), 3)


def inspect_emissive_pixels(img: bpy.types.Image) -> dict[str, Any]:
    """量測 BaseColor 中冰藍眼與炙橘餘燼裂紋的像素比例（供 shader 發光門檻參考）。"""
    w, h = img.size
    buf = np.empty(w * h * 4, dtype=np.float32)
    img.pixels.foreach_get(buf)
    arr = buf.reshape(h, w, 4)
    r, g, b = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2]
    blue_mask = (b > 0.35) & ((b - r) > 0.15) & ((g - r) > 0.06)
    ember_mask = (r > 0.35) & ((r - b) > 0.20) & ((r - g) > 0.08)
    bcnt = int(blue_mask.sum())
    ecnt = int(ember_mask.sum())
    total = max(w * h, 1)
    return {
        "cyan_blue_px": bcnt,
        "cyan_blue_pct": round(bcnt / total * 100.0, 4),
        "ember_orange_px": ecnt,
        "ember_orange_pct": round(ecnt / total * 100.0, 4),
    }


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


def render_lod_compare(
    hi: bpy.types.Object,
    lod0: bpy.types.Object,
    horde: bpy.types.Object | None,
    out_dir: pathlib.Path,
) -> None:
    """輸出 LOD0（與可選 Horde）並排三視角檢查圖，驗證輪廓與 UV 無破綻。"""
    out_dir.mkdir(parents=True, exist_ok=True)
    for obj in (hi, lod0, horde):
        if obj is not None:
            obj.hide_render = True
            obj.hide_viewport = True

    scene = bpy.context.scene
    old_engine = scene.render.engine
    old_world = scene.world
    rr.set_engine(scene, "tex")
    rr.setup_world(scene)
    scene.render.resolution_x = 512
    scene.render.resolution_y = 512
    scene.render.film_transparent = False
    scene.render.image_settings.file_format = "PNG"

    # 主光＋補光讓材質立體度與接縫清楚呈現
    sun_d = bpy.data.lights.new("_cmp_sun", type="SUN")
    sun_d.energy = 2.6
    sun_o = bpy.data.objects.new("_cmp_sun", sun_d)
    sun_o.rotation_euler = (math.radians(48.0), 0.0, math.radians(-35.0))
    scene.collection.objects.link(sun_o)

    from mathutils import Vector

    v0 = nm.verts(lod0)
    center = Vector(((v0[:, 0].min() + v0[:, 0].max()) * 0.5, (v0[:, 1].min() + v0[:, 1].max()) * 0.5, (v0[:, 2].min() + v0[:, 2].max()) * 0.5))
    span_xyz = float(max(v0[:, 0].max() - v0[:, 0].min(), v0[:, 1].max() - v0[:, 1].min(), v0[:, 2].max() - v0[:, 2].min()))
    ortho_sz = span_xyz * 1.18

    targets: list[tuple[str, bpy.types.Object]] = [("lod0", lod0)]
    if horde is not None:
        targets.append(("horde", horde))
    tiles: list[pathlib.Path] = []
    for tag, obj in targets:
        obj.hide_render = False
        obj.hide_viewport = False
        for vname, yaw, pitch in (("front", 0.0, 8.0), ("side", 75.0, 10.0), ("back", 180.0, 8.0)):
            yr, pr_rad = math.radians(yaw), math.radians(pitch)
            direction = Vector((math.sin(yr) * math.cos(pr_rad), -math.cos(yr) * math.cos(pr_rad), math.sin(pr_rad)))
            rr.make_camera(scene, center, direction, ortho_sz)
            p = out_dir / f"{tag}_{vname}.png"
            rr.render(scene, p)
            tiles.append(p)
        obj.hide_render = True
        obj.hide_viewport = True

    _compose_grid(tiles, out_dir / "_lod_compare_grid.png", cols=3)
    bpy.data.objects.remove(sun_o, do_unlink=True)
    bpy.data.lights.remove(sun_d, do_unlink=True)
    scene.world = old_world
    scene.render.engine = old_engine


def main() -> int:
    argv = sys.argv[sys.argv.index("--") + 1 :]
    recipe_path = pathlib.Path(argv[0]).resolve()
    art_override = argv[argv.index("--art-source") + 1] if "--art-source" in argv else None

    loaded = pr.load_recipe(recipe_path, art_source_override=art_override)
    rec = loaded["recipe"]
    work = pathlib.Path(loaded["meta"]["work_dir"])
    lod_dir = work / "lod"
    lod_dir.mkdir(parents=True, exist_ok=True)

    mid = rec["id"]
    prof = rec["profile"]
    src_cfg = rec["source"]
    cfg = rec.get("conform", {})

    height_m = float(prof["height_m"])
    logic_r = float(prof.get("logic_radius_m", 0.5))
    is_boss = bool(prof.get("is_boss", False))
    render_mode = str(prof.get("render_mode", "multimesh_vat"))
    default_lod0 = 30000 if (is_boss or render_mode == "skeleton_node") else 3000
    default_horde = 0 if (is_boss or render_mode == "skeleton_node") else 1200
    default_tex = 2048 if (is_boss or render_mode == "skeleton_node") else 1024
    lod0_target = int(cfg.get("lod0_tris_target", default_lod0))
    horde_target = int(cfg.get("horde_tris_target", default_horde))
    tex_px = int(cfg.get("tex_px", default_tex))
    margin_px = int(cfg.get("bake_margin_px", 16))
    ao_floor = float(cfg.get("ao_floor", 0.4))
    extrusion = float(cfg.get("extrusion", 0.018))
    weld_dist = float(cfg.get("weld_dist", 1e-5))
    inpaint_holes = bool(cfg.get("inpaint_holes", True))

    t0 = time.time()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "GPU"
    scene.cycles.samples = 4
    dev = cf.enable_gpu()

    src_glb = pathlib.Path(src_cfg["glb"]).resolve()
    log(f"匯入高模：{src_glb.name}（裝置：{dev}）")
    srcs = import_source_meshes(src_glb, f"{mid}_hi")
    src_tris = sum(cf.tri_count(o) for o in srcs)
    norm_info = normalize_meshes(srcs, str(src_cfg.get("front", "+x")), height_m)
    log(f"正規化完成：高模 {src_tris} 面，身高 {norm_info['height_m']}m，落地半徑 {norm_info['footprint_radius_m']}m（邏輯半徑 {logic_r}m）")

    # 建置 LOD0 並減面
    lod0 = cf.merged_copy(srcs, f"{mid}_lod0", weld=weld_dist)
    pre_topo = clean_mesh_topology(lod0, weld=0.0)
    dec_steps = cf.decimate(lod0, lod0_target, symmetry=False)
    lod0_topo = clean_mesh_topology(lod0, weld=0.0)
    log(f"LOD0 減面完成：{lod0_topo['tris']} 面（步進 {dec_steps}，真非流形={lod0_topo['true_non_manifold_edges']}，孤立點={lod0_topo['isolated_verts']}）")

    # Smart UV 展開（留較充裕 island/pack margin 供 1024^2 與怪群低模共用）
    cf.select_only([lod0], lod0)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66.0), island_margin=0.004)
    bpy.ops.uv.pack_islands(margin=0.008)
    bpy.ops.object.mode_set(mode="OBJECT")

    # Cycles GPU 烘焙單圖集 PBR + AO + 黑洞修補
    bake_info = cf.bake_pbr_set(
        mid,
        lod0,
        srcs,
        tex_px,
        extrusion,
        margin_px,
        ao_floor,
        lod_dir,
        inpaint_holes=inpaint_holes,
    )
    mat = lod0.data.materials[0]
    nrm_blue_mean = inspect_normal_blue_mean(mat.node_tree.nodes["normal"].image)
    eye_info = inspect_emissive_pixels(mat.node_tree.nodes["color"].image)
    log(f"烘焙完成：AO={bake_info['ao']}，Normal B均值={nrm_blue_mean}，修補黑點={bake_info.get('inpainted_px', 0)}，自發光探測={eye_info}")

    # 怪群低模層：一般 VAT 小怪由 LOD0 保 UV 減面共用單圖集；頭目／災主改由 Godot 自動 LOD 略過
    horde: bpy.types.Object | None = None
    horde_steps: list[int] = []
    horde_topo: dict[str, int] | None = None
    if horde_target > 0:
        horde, horde_steps = decimate_preserving_uv(lod0, f"{mid}_horde", horde_target)
        horde_topo = clean_mesh_topology(horde, weld=0.0)
        log(f"Horde 低模完成：{horde_topo['tris']} 面（步進 {horde_steps}，真非流形={horde_topo['true_non_manifold_edges']}）")
    else:
        log("頭目／獨立骨架模式：略過 Horde 低模（由 Godot 自動生成 LOD）")

    # 渲染並排檢視圖（LOD0 vs Horde，或頭目單層三視角）
    render_lod_compare(srcs[0], lod0, horde, lod_dir / "preview")

    # 隱藏高模、顯示 LOD0（與可選 Horde）後存檔
    for o in srcs:
        o.hide_render = True
        o.hide_viewport = True
    lod0.hide_render = False
    lod0.hide_viewport = False
    if horde is not None:
        horde.hide_render = False
        horde.hide_viewport = False
    nm.pack_all_images()

    out_blend = lod_dir / f"{mid}_lod.blend"
    bpy.ops.wm.save_as_mainfile(filepath=str(out_blend))

    report: dict[str, Any] = {
        "id": mid,
        "render_mode": render_mode,
        "is_boss": is_boss,
        "device": dev,
        "seconds": round(time.time() - t0, 1),
        "src_tris": src_tris,
        "normalize": norm_info,
        "footprint_vs_logic_radius_ratio": round(norm_info["footprint_radius_m"] / max(logic_r, 1e-4), 3),
        "pre_decimate_topo": pre_topo,
        "lod0": {
            "name": lod0.name,
            "decimate_steps": dec_steps,
            **lod0_topo,
            "materials": len(lod0.data.materials),
        },
        "horde": (
            {
                "name": horde.name,
                "decimate_steps": horde_steps,
                **horde_topo,
                "materials": len(horde.data.materials),
                "shared_atlas": True,
            }
            if horde is not None and horde_topo is not None
            else None
        ),
        "bake": bake_info,
        "normal_blue_mean": nrm_blue_mean,
        "emissive_eye_probe": eye_info,
        "blend": str(out_blend),
        "preview_grid": str(lod_dir / "preview" / "_lod_compare_grid.png"),
    }
    report_path = lod_dir / f"{mid}_lod_report.json"
    report_path.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    log(f"完成：{out_blend}（{report['seconds']}s）")
    return 0


if __name__ == "__main__":
    sys.exit(main())
