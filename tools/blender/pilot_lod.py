"""角色試作：組裝好的高模 → 遊戲用的 LOD0（減面、UV、烘焙）、身體隱藏遮罩、匯出。

用法：
    blender --background --factory-startup --python tools/blender/pilot_lod.py -- <設定.json>

設定：
    {"assembly": ".../assembly.blend",   # pilot_assemble.py 的輸出（物件 body、head、hair、top、bottom、shoes）
     "out": "...",
     "only": ["body_head"],              # 可省略：只做這些部件
     "parts": {"body_head": {"src": ["body", "head"], "tris": [8000, 5000], "tex": 2048, "weld_neck": true},
               "hair": {"src": ["hair"], "tris": 7000, "tex": 1024}, ...}}

每個部件：
1. 每個來源各自複製、分段減面（每次最多減到 1/10）到 `tris`（一個數字，或每個來源各一個）。
2. 合併。`weld_neck`（身體 + 頭）：頭在身體的切口高度再切一次，兩個脖子的開口用 bridge 接成一個網格。
   不用體素重建：Tripo 的網格有上萬條開放的邊（小破洞），體素化會從破洞漏掉，整個模型變成碎片（2026-11-28 試過）。
3. Smart UV 展開與排列。
4. Cycles（GPU）從高模烘到低模：法線（切線空間、OpenGL +Y）、BaseColor、ORM（後兩者把來源材質的貼圖暫時接到 Emission 再烘）。
5. AO：只用這個部件自己的高模烘（其他部件不擋：衣服可以換，身體不能有衣服的影子），距離 AO_DISTANCE_M，
   取 max(AO, AO_FLOOR) 寫進 ORM 的 R（Tripo 的材質沒有 AO，原本 R 全是 1；2026-11-29）。另存原始的 `<部件>_ao.png` 給人看。
6. 低模的材質：BaseColor + ORM（R 遮蔽、G 粗糙、B 金屬）+ 法線，貼圖存 PNG；匯出 `<部件>.glb`。

`"ao_only": true`：讀已烘好的 `lod.blend`，只補烘 AO、重新匯出 glb，遮罩與算圖照 masks_only 重跑。

全部部件做完後（設定裡有 body_head 與衣服時）：
- 身體隱藏遮罩：每件衣服在身體 UV 上畫一張遮罩（`mask_hide_<部件>.png`，白 = 穿上時隱藏）。判斷：身體頂點沿法線往外 2.5 cm、
  往內 4.5 cm 內碰到這件衣服（逐像素，見 08 4.2）。遊戲裡由身體的 shader 取樣遮罩捨棄像素，所以不依賴頂點順序，任何衣服都能換。
- 頭皮遮罩：頭上被頭髮蓋住的區域（`mask_scalp_<髮型>.png`），遊戲裡染成髮色，補頭髮沒蓋滿的縫；額頭朝前的部分除外（瀏海縫裡該是皮膚）。
- 身體的 FBX（給使用者上傳 Mixamo）：`body_head_mixamo.fbx`，含貼圖。
- 檢視算圖：用遮罩刪掉身體被蓋住的面、頭皮塗成髮色，和全部低模一起算圖。
"""

import json
import math
import pathlib
import sys
import time

sys.dont_write_bytecode = True  # 不在 tools/ 留下 __pycache__（檔名閘門會擋）

import bmesh  # noqa: E402
import bpy  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Vector  # noqa: E402
from mathutils.bvhtree import BVHTree  # noqa: E402
from mathutils.kdtree import KDTree  # noqa: E402

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import review_render as rr  # noqa: E402

HIDE_OUT_M = 0.025
HIDE_IN_M = 0.045
HIDE_EXPOSED_M = 0.10
HIDE_OPENING_M = 0.015
HIDE_DENOISE_M = 0.01
MASK_BLEED_PX = 2
SCALP_OUT_M = 0.04
SCALP_CLOSE_RINGS = 3
# 額頭不染髮色：朝前（法線 -Y 分量大於 0.6）而且低於頭頂這麼多的頂點不算頭皮。瀏海之間的縫露出來的應該是皮膚，
# 染成髮色會在眉毛上方看到灰色斑塊（2026-11-29 臉部特寫）。
SCALP_FACE_TRIM_M = 0.035
SCALP_FACE_NORMAL = 0.6
MASK_RES = 512
AO_DISTANCE_M = 0.2  # AO 光線的長度：腋下、指縫、衣服的摺痕
AO_SAMPLES = 64
# ORM 裡的 AO 下限：衣服內面（朝著腿、封閉的褲管）烘出來接近 0，動作時翻到外面又照不到太陽，
# 在 Godot 裡（AO 只壓環境光）會變成全黑的鋸齒三角形（2026-11-29 揮砍時的圍裙）。一般摺痕在 0.4 以上，不受影響。
AO_FLOOR = 0.4


def log(msg: str) -> None:
    print(f"[pilot_lod {time.strftime('%H:%M:%S')}] {msg}", flush=True)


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


def tri_count(obj) -> int:
    return sum(len(p.vertices) - 2 for p in obj.data.polygons)


def merged_copy(srcs: list, name: str, weld: float = 0.0) -> bpy.types.Object:
    """合併來源網格的複本。weld > 0 時合併距離內的重複頂點：glTF 匯入時頂點在 UV 接縫處是分開的，
    不合併的話減面會把接縫兩側各自減、裂出縫來（2026-11-28 試過）。"""
    bm = bmesh.new()
    for o in srcs:
        bm.from_mesh(o.data)  # 物件的變換都是單位矩陣（pilot_assemble 直接改頂點）
    if weld > 0:
        bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=weld)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.clear()
    obj = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def boundary_loops(bm) -> list:
    """開放的邊分組成一圈一圈（依頂點相連）。回傳 [(邊的清單, 平均 z, 周長)]。"""
    edges = [e for e in bm.edges if e.is_boundary]
    parent = {}

    def find(a):
        while parent.setdefault(a, a) != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a

    for e in edges:
        a, b = find(e.verts[0].index), find(e.verts[1].index)
        parent[a] = b
    groups = {}
    for e in edges:
        groups.setdefault(find(e.verts[0].index), []).append(e)
    out = []
    for g in groups.values():
        z = sum((e.verts[0].co.z + e.verts[1].co.z) / 2 for e in g) / len(g)
        out.append((g, z, sum(e.calc_length() for e in g)))
    return out


def weld_neck(obj, z_cut: float) -> dict:
    """身體的脖子開口與頭的開口（都在 z_cut 附近、周長最長的兩圈）用 bridge 接起來。"""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bm.verts.ensure_lookup_table()
    loops = [lp for lp in boundary_loops(bm) if abs(lp[1] - z_cut) < 0.03]
    loops.sort(key=lambda lp: -lp[2])
    info = {"candidates": [(round(lp[1], 4), round(lp[2], 3), len(lp[0])) for lp in loops[:4]]}
    if len(loops) >= 2:
        res = bmesh.ops.bridge_loops(bm, edges=loops[0][0] + loops[1][0])
        info["bridged_faces"] = len(res["faces"])
        # 兩圈開口的半徑差幾公釐，接起來是一圈小台階：接縫上下 1.5 cm 內平滑幾次
        band = [v for v in bm.verts if abs(v.co.z - z_cut) < 0.015]
        for _ in range(6):
            bmesh.ops.smooth_vert(bm, verts=band, factor=0.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)
        info["smoothed_verts"] = len(band)
    bm.to_mesh(obj.data)
    bm.free()
    return info


def apply_modifier(obj, mod) -> None:
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(obj.evaluated_get(dg))
    old = obj.data
    obj.modifiers.remove(mod)
    obj.data = me
    bpy.data.meshes.remove(old)


def decimate(obj, target: int, symmetry: bool) -> list:
    steps = []
    while True:
        n = tri_count(obj)
        steps.append(n)
        if n <= target * 1.03 or len(steps) > 8:
            return steps
        mod = obj.modifiers.new("dec", "DECIMATE")
        mod.decimate_type = "COLLAPSE"
        mod.ratio = max(target / n, 0.1)
        mod.use_collapse_triangulate = True
        if symmetry:
            mod.use_symmetry = True
            mod.symmetry_axis = "X"
        apply_modifier(obj, mod)


def select_only(objs: list, active) -> None:
    for o in bpy.context.view_layer.objects:
        o.select_set(False)
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = active


def unwrap(obj) -> None:
    select_only([obj], obj)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66.0), island_margin=0.002)
    bpy.ops.uv.pack_islands(margin=0.004)
    bpy.ops.object.mode_set(mode="OBJECT")


def new_image(name: str, size: int, color: bool) -> bpy.types.Image:
    img = bpy.data.images.new(name, size, size, alpha=False)
    img.colorspace_settings.name = "sRGB" if color else "Non-Color"
    return img


def low_material(name: str, imgs: dict) -> bpy.types.Material:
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
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(nodes["normal"].outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    add_occlusion(mat)
    return mat


def add_occlusion(mat) -> None:
    """ORM 的 R 接到 glTF 匯出器認得的「glTF Material Output」群組的 Occlusion，匯出時才會有 AO。"""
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


def source_images(mat) -> dict:
    """glTF 匯入的材質：BaseColor 的圖、ORM 的圖（接到 Separate Color 的那張）。"""
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    out = {}

    def upstream_image(sock):
        stack = [sock]
        while stack:
            s = stack.pop()
            for link in s.links:
                n = link.from_node
                if n.type == "TEX_IMAGE":
                    return n
                stack.extend(i for i in n.inputs if i.is_linked)
        return None

    out["color"] = upstream_image(bsdf.inputs["Base Color"])
    out["orm"] = upstream_image(bsdf.inputs["Roughness"]) or upstream_image(bsdf.inputs["Metallic"])
    return out


def set_emission_source(mats: list, key) -> list:
    """把來源材質的輸出暫時改成 Emission(<key> 的圖)；key=None 還原。回傳還原用的資料。"""
    saved = []
    for mat in mats:
        nt = mat.node_tree
        out = next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL" and n.is_active_output)
        if key is None:
            continue
        prev = out.inputs["Surface"].links[0].from_socket if out.inputs["Surface"].is_linked else None
        em = nt.nodes.new("ShaderNodeEmission")
        img = source_images(mat).get(key)
        if img is not None:
            nt.links.new(img.outputs["Color"], em.inputs["Color"])
        else:
            em.inputs["Color"].default_value = (1.0, 0.5, 0.0, 1.0) if key == "orm" else (0.5, 0.5, 0.5, 1.0)
        nt.links.new(em.outputs["Emission"], out.inputs["Surface"])
        saved.append((mat, out, prev, em))
    return saved


def restore_sources(saved: list) -> None:
    for mat, out, prev, em in saved:
        nt = mat.node_tree
        if prev is not None:
            nt.links.new(prev, out.inputs["Surface"])
        nt.nodes.remove(em)


def bake(low, srcs: list, mat, key: str, kind: str, extrusion: float) -> None:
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
    b.margin = 8
    b.target = "IMAGE_TEXTURES"
    if kind == "NORMAL":
        b.normal_space = "TANGENT"
        b.normal_r, b.normal_g, b.normal_b = "POS_X", "POS_Y", "POS_Z"
    select_only(srcs, low)
    bpy.ops.object.bake(type=kind)


def bake_ao(name: str, low, srcs: list, mat, ext: float, out: pathlib.Path) -> dict:
    """AO 烘進 ORM 的 R。只留這個部件的高模與低模可算圖，低模不擋光線（和高模幾乎重疊，會把自己遮黑）。"""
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
        bake(low, srcs, mat, "ao", "AO", ext)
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
    baked = a[0::4] > 0.0  # 沒烘到的空白處保持 1
    o[0::4] = np.where(baked, np.maximum(a[0::4], AO_FLOOR), 1.0)
    orm.pixels.foreach_set(o)
    orm.update()
    save_image(orm, out / f"{name}_orm.png")
    if orm.packed_file is not None:
        orm.pack()
    save_image(ao_img, out / f"{name}_ao.png")
    vals = a[0::4][baked]
    bpy.data.images.remove(ao_img)
    return {"ao_mean": round(float(vals.mean()), 3), "ao_p05": round(float(np.percentile(vals, 5)), 3),
            "floored_pct": round(float((vals < AO_FLOOR).mean() * 100), 1)}


def save_image(img, path: pathlib.Path) -> None:
    img.filepath_raw = str(path)
    img.file_format = "PNG"
    img.save()


def build_part(name: str, spec: dict, src_objs: dict, out: pathlib.Path) -> dict:
    t0 = time.time()
    srcs = [src_objs[s] for s in spec["src"]]
    targets = spec["tris"] if isinstance(spec["tris"], list) else [spec["tris"]]
    info = {"src_tris": [tri_count(o) for o in srcs], "decimate_steps": []}
    pieces = []
    for i, o in enumerate(srcs):
        piece = merged_copy([o], f"{name}_{o.name}_tmp", weld=1e-5)
        if spec.get("weld_neck") and i > 0:
            # 頭：在身體的切口高度再切一次，兩邊的開口在同一個高度
            z_cut = float(max(v.co.z for v in srcs[0].data.vertices))
            bm = bmesh.new()
            bm.from_mesh(piece.data)
            bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z < z_cut], context="VERTS")
            bm.to_mesh(piece.data)
            bm.free()
        target = int(targets[i] if len(targets) > 1 else targets[0])
        info["decimate_steps"].append(decimate(piece, target, bool(spec.get("symmetry"))))
        pieces.append(piece)
    low = merged_copy(pieces, f"{name}_lod0")
    for piece in pieces:
        bpy.data.objects.remove(piece, do_unlink=True)
    if spec.get("weld_neck"):
        info["weld"] = weld_neck(low, float(max(v.co.z for v in srcs[0].data.vertices)))
    info["tris"] = tri_count(low)
    log(f"{name}: 減面 {info['decimate_steps']}，合計 {info['tris']}")
    unwrap(low)
    size = int(spec.get("tex", 2048))
    imgs = {"color": new_image(f"{name}_color", size, True), "orm": new_image(f"{name}_orm", size, False),
            "normal": new_image(f"{name}_normal", size, False)}
    mat = low_material(f"{name}_mat", imgs)
    low.data.materials.append(mat)
    for poly in low.data.polygons:
        poly.use_smooth = True
    ext = float(spec.get("extrusion", 0.012))
    src_mats = list({m for o in srcs for m in o.data.materials if m})
    bake(low, srcs, mat, "normal", "NORMAL", ext)
    for key in ("color", "orm"):
        saved = set_emission_source(src_mats, key)
        bake(low, srcs, mat, key, "EMIT", ext)
        restore_sources(saved)
    for key, img in imgs.items():
        save_image(img, out / f"{name}_{key}.png")
    info["ao"] = bake_ao(name, low, srcs, mat, ext, out)
    select_only([low], low)
    bpy.ops.export_scene.gltf(filepath=str(out / f"{name}.glb"), use_selection=True, export_format="GLB")
    info["tex"] = size
    info["seconds"] = round(time.time() - t0, 1)
    log(f"{name}: 完成 {info}")
    return info


def hidden_verts(body, garment, out_m: float, in_m: float) -> np.ndarray:
    dg = bpy.context.evaluated_depsgraph_get()
    tree = BVHTree.FromObject(garment, dg)
    me = body.data
    hit = np.zeros(len(me.vertices), bool)
    for v in me.vertices:
        p, d = v.co, v.normal
        if tree.ray_cast(p, d, out_m)[0] is not None or (in_m > 0 and tree.ray_cast(p, -d, in_m)[0] is not None):
            hit[v.index] = True
    return hit


def face_front(me) -> np.ndarray:
    """額頭與臉的正面（SCALP_FACE_TRIM_M、SCALP_FACE_NORMAL）。"""
    co = np.array([tuple(v.co) for v in me.vertices])
    nrm = np.array([tuple(v.normal) for v in me.vertices])
    return (co[:, 2] < co[:, 2].max() - SCALP_FACE_TRIM_M) & (nrm[:, 1] < -SCALP_FACE_NORMAL)


def neighbors(me) -> list:
    nbr = [[] for _ in range(len(me.vertices))]
    for e in me.edges:
        a, b = e.vertices
        nbr[a].append(b)
        nbr[b].append(a)
    return nbr


def grow_on_mesh(nbr: list, m: np.ndarray) -> np.ndarray:
    out = m.copy()
    for i in np.flatnonzero(m):
        out[nbr[i]] = True
    return out


def close_on_mesh(me, hit: np.ndarray, rings: int) -> np.ndarray:
    """網格上的閉運算：沿邊往外長 rings 圈再縮回來，補掉比 2×rings 圈窄的縫（頭髮的分線、髮旋）。"""
    nbr = neighbors(me)

    def grow(m: np.ndarray) -> np.ndarray:
        return grow_on_mesh(nbr, m)

    m = hit.copy()
    for _ in range(rings):
        m = grow(m)
    for _ in range(rings):
        m = ~grow(~m)
    return m | hit


def raster_tri(grid: np.ndarray, pts: np.ndarray) -> None:
    """在 grid（列 = v 由上往下）上填一個三角形；pts 是像素座標 (x, y)。"""
    x0, y0 = np.floor(pts.min(0)).astype(int)
    x1, y1 = np.ceil(pts.max(0)).astype(int)
    x0, y0 = max(x0, 0), max(y0, 0)
    x1, y1 = min(x1, grid.shape[1] - 1), min(y1, grid.shape[0] - 1)
    if x1 < x0 or y1 < y0:
        return
    xs, ys = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
    (ax, ay), (bx, by), (cx, cy) = pts
    det = (by - cy) * (ax - cx) + (cx - bx) * (ay - cy)
    if abs(det) < 1e-12:
        return
    l1 = ((by - cy) * (xs - cx) + (cx - bx) * (ys - cy)) / det
    l2 = ((cy - ay) * (xs - cx) + (ax - cx) * (ys - cy)) / det
    inside = (l1 >= -0.02) & (l2 >= -0.02) & (1 - l1 - l2 >= -0.02)
    grid[y0 : y1 + 1, x0 : x1 + 1] |= inside


def texel_samples(body) -> tuple:
    """身體 UV 上每個被三角形蓋到的像素：回傳 (列, 行, 3D 位置, 法線)。位置與法線用重心座標內插。"""
    me = body.data
    me.calc_loop_triangles()
    uv = me.uv_layers.active.data
    co = np.array([v.co for v in me.vertices])
    nrm = np.array([v.normal for v in me.vertices])
    rows, cols, pos, nor = [], [], [], []
    for tri in me.loop_triangles:
        pts = np.array([(uv[li].uv[0] * MASK_RES, (1.0 - uv[li].uv[1]) * MASK_RES) for li in tri.loops])
        x0, y0 = np.maximum(np.floor(pts.min(0)).astype(int), 0)
        x1, y1 = np.minimum(np.ceil(pts.max(0)).astype(int), MASK_RES - 1)
        if x1 < x0 or y1 < y0:
            continue
        xs, ys = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
        (ax, ay), (bx, by), (cx, cy) = pts
        det = (by - cy) * (ax - cx) + (cx - bx) * (ay - cy)
        if abs(det) < 1e-12:
            continue
        l1 = ((by - cy) * (xs - cx) + (cx - bx) * (ys - cy)) / det
        l2 = ((cy - ay) * (xs - cx) + (ax - cx) * (ys - cy)) / det
        l3 = 1 - l1 - l2
        inside = (l1 >= -0.02) & (l2 >= -0.02) & (l3 >= -0.02)
        if not inside.any():
            continue
        lam = np.stack([l1[inside], l2[inside], l3[inside]], 1)
        vi = list(tri.vertices)
        rows.append((ys[inside] - 0.5).astype(int))
        cols.append((xs[inside] - 0.5).astype(int))
        pos.append(lam @ co[vi])
        n = lam @ nrm[vi]
        nor.append(n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9))
    return np.concatenate(rows), np.concatenate(cols), np.concatenate(pos), np.concatenate(nor)


def texel_hide_mask(samples: tuple, garment, path: pathlib.Path) -> tuple:
    """逐像素判斷：沿法線往外 HIDE_OUT_M、往內 HIDE_IN_M 內碰到衣服就藏；但離「露在開口」的位置
    （往外 HIDE_EXPOSED_M 內都碰不到衣服）HIDE_OPENING_M 以內的不藏，從開口斜看進去不會看到洞。
    用像素而不是頂點：減面後的身體三角形很長（小腿一個三角形十幾公分），以面為單位會整片藏或整片露。
    回傳（遮罩, 被藏的像素比例）。"""
    rows, cols, pos, nor = samples
    dg = bpy.context.evaluated_depsgraph_get()
    tree = BVHTree.FromObject(garment, dg)
    n = len(pos)
    hid = np.zeros(n, bool)
    exposed = np.zeros(n, bool)
    for i in range(n):
        p, d = Vector(pos[i]), Vector(nor[i])
        if tree.ray_cast(p, d, HIDE_OUT_M)[0] is not None or tree.ray_cast(p, -d, HIDE_IN_M)[0] is not None:
            hid[i] = True
        elif tree.ray_cast(p, d, HIDE_EXPOSED_M)[0] is None:
            exposed[i] = True
    spared = np.zeros(n, bool)
    idx = np.flatnonzero(exposed)
    if len(idx):
        kd = KDTree(len(idx))
        for k, i in enumerate(idx):
            kd.insert(Vector(pos[i]), k)
        kd.balance()
        for i in np.flatnonzero(hid):
            if kd.find(Vector(pos[i]))[2] < HIDE_OPENING_M:
                hid[i] = False
                spared[i] = True
    # 雜點：射線偶爾從衣服的三角形縫隙穿過去，留下零星沒藏的像素。周圍 1 cm 內過半被藏的就一起藏
    # （開口旁邊刻意留的與露在外面的不動）。
    kd_all = samples_kdtree(samples)
    fill = np.flatnonzero(~hid & ~spared & ~exposed)
    for i in fill:
        near = [k for _, k, _ in kd_all.find_range(Vector(pos[i]), HIDE_DENOISE_M)]
        if len(near) >= 4 and hid[near].mean() >= 0.5:
            hid[i] = True
    grid = np.zeros((MASK_RES, MASK_RES), bool)
    grid[rows[hid], cols[hid]] = True
    covered = np.zeros((MASK_RES, MASK_RES), bool)
    covered[rows, cols] = True
    grid = bleed(grid, covered, MASK_BLEED_PX)
    write_mask(grid, path)
    return grid, float(hid.sum()) / max(n, 1)


_KD_CACHE = {}


def samples_kdtree(samples: tuple) -> KDTree:
    key = id(samples)
    if key not in _KD_CACHE:
        pos = samples[2]
        kd = KDTree(len(pos))
        for i, p in enumerate(pos):
            kd.insert(Vector(p), i)
        kd.balance()
        _KD_CACHE[key] = kd
    return _KD_CACHE[key]


def bleed(grid: np.ndarray, covered: np.ndarray, px: int) -> np.ndarray:
    """UV 島邊緣外面沒被三角形蓋到的像素，用旁邊的值往外延伸 px 格（取樣時雙線性、mip 不會把邊緣吃掉）。"""
    g = grid.copy()
    filled = covered.copy()
    for _ in range(px):
        grown = np.zeros_like(g)
        reach = np.zeros_like(filled)
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            grown |= np.roll(g, (dy, dx), axis=(0, 1))
            reach |= np.roll(filled, (dy, dx), axis=(0, 1))
        new = reach & ~filled
        g[new] = grown[new]
        filled |= new
    return g


def write_mask(grid: np.ndarray, path: pathlib.Path) -> None:
    img = bpy.data.images.new(path.stem, grid.shape[1], grid.shape[0], alpha=False)
    img.colorspace_settings.name = "Non-Color"
    px = np.zeros((grid.shape[0], grid.shape[1], 4), np.float32)
    px[..., 3] = 1.0
    px[grid[::-1], :3] = 1.0  # Blender 的影像第 0 列在下面
    img.pixels.foreach_set(px.ravel())
    save_image(img, path)


def uv_mask(body, hit: np.ndarray, path: pathlib.Path) -> tuple:
    """面的頂點有兩個以上被蓋住，就把這個面在 UV 上塗白。回傳（遮罩, 被塗的面比例）。"""
    me = body.data
    uv = me.uv_layers.active.data
    grid = np.zeros((MASK_RES, MASK_RES), bool)
    n = 0
    for poly in me.polygons:
        if sum(hit[i] for i in poly.vertices) >= 2:
            pts = np.array([(uv[li].uv[0] * MASK_RES, (1.0 - uv[li].uv[1]) * MASK_RES) for li in poly.loop_indices])
            for k in range(1, len(pts) - 1):
                raster_tri(grid, pts[[0, k, k + 1]])
            n += 1
    write_mask(grid, path)
    return grid, n / max(len(me.polygons), 1)


def mask_lookup(grid: np.ndarray):
    def f(u: float, v: float) -> bool:
        x = min(max(int(u * MASK_RES), 0), MASK_RES - 1)
        y = min(max(int((1.0 - v) * MASK_RES), 0), MASK_RES - 1)
        return bool(grid[y, x])

    return f


def preview_body(body, masks: list, scalp: tuple) -> tuple:
    """檢視用的兩個身體複本：
    - 貼圖：身體材質的 alpha = 1 - 隱藏遮罩（像素級，和遊戲的 shader 相同），頭皮遮罩的區域塗成髮色；
    - 素模（Workbench 不吃 alpha）：刪掉中心落在遮罩裡的面，只用來看形狀。"""
    union = np.zeros((MASK_RES, MASK_RES), bool)
    for g in masks:
        union |= g
    tex = body.copy()
    tex.data = body.data.copy()
    tex.name = "body_preview"
    bpy.context.scene.collection.objects.link(tex)
    mat = body.data.materials[0].copy()
    tex.data.materials[0] = mat
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    mimg = bpy.data.images.new("preview_hide_union", MASK_RES, MASK_RES, alpha=False)
    mimg.colorspace_settings.name = "Non-Color"
    px = np.zeros((MASK_RES, MASK_RES, 4), np.float32)
    px[..., 3] = 1.0
    px[~union[::-1], :3] = 1.0  # 白 = 顯示；Blender 的影像第 0 列在下面
    mimg.pixels.foreach_set(px.ravel())
    mnode = nt.nodes.new("ShaderNodeTexImage")
    mnode.image = mimg
    mnode.interpolation = "Closest"
    nt.links.new(mnode.outputs["Color"], bsdf.inputs["Alpha"])
    mat.surface_render_method = "DITHERED"
    if scalp:
        grid, color = scalp
        img = nt.nodes["color"].image.copy()
        nt.nodes["color"].image = img
        w, h = img.size
        ys = (np.arange(h) * MASK_RES // h)[::-1]
        xs = np.arange(w) * MASK_RES // w
        m = grid[np.ix_(ys, xs)]
        cpx = np.empty(w * h * 4, dtype=np.float32)
        img.pixels.foreach_get(cpx)
        cpx = cpx.reshape(h, w, 4)
        cpx[m, :3] = color
        img.pixels.foreach_set(cpx.ravel())

    clay = body.copy()
    clay.data = body.data.copy()
    clay.name = "body_preview_clay"
    bpy.context.scene.collection.objects.link(clay)
    look = mask_lookup(union)
    me = clay.data
    uv = me.uv_layers.active.data
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.faces.ensure_lookup_table()
    gone = []
    for poly in me.polygons:
        u = sum(uv[li].uv[0] for li in poly.loop_indices) / poly.loop_total
        v = sum(uv[li].uv[1] for li in poly.loop_indices) / poly.loop_total
        if look(u, v):
            gone.append(bm.faces[poly.index])
    bmesh.ops.delete(bm, geom=gone, context="FACES")
    bm.to_mesh(me)
    bm.free()
    body.hide_render = True
    return tex, clay


def pack_generated_images() -> None:
    """記憶體裡產生或改過的影像（檢視用的遮罩、塗了頭皮的貼圖）要打包進 .blend，否則重開時是空的。"""
    for img in bpy.data.images:
        if img.source == "GENERATED" or img.is_dirty:
            img.pack()


def mean_color(img) -> list:
    px = np.empty(img.size[0] * img.size[1] * 4, dtype=np.float32)
    img.pixels.foreach_get(px)
    px = px.reshape(-1, 4)
    keep = px[:, :3].sum(1) > 0.05  # 去掉沒烘到的背景
    return [float(x) for x in np.median(px[keep, :3], axis=0)]


def render_review(out: pathlib.Path, objs: dict, height: float) -> None:
    scene = bpy.context.scene
    scene.render.resolution_x = 1024
    scene.render.resolution_y = 1024
    rr.setup_world(scene)
    fwd, left, back = Vector((0, -1, 0)), Vector((1, 0, 0)), Vector((0, 1, 0))
    q3 = Vector((0.65, -0.75, 0.12))
    mid = Vector((0, 0, height / 2))
    head = Vector((0, 0, height - 0.12))
    hands = Vector((0.42, 0, 0.88))
    shots = [
        ("full_front", mid, fwd, height * 1.08),
        ("full_left", mid, left, height * 1.08),
        ("full_back", mid, back, height * 1.08),
        ("full_3q", mid, q3, height * 1.08),
        ("head_3q", head, q3, 0.36),
        ("head_back", head, back, 0.36),
        ("hand_l", hands, fwd, 0.3),
        ("chest", Vector((0, 0, height * 0.78)), fwd, 0.4),
        ("sleeve_back", Vector((0.25, 0, height * 0.68)), back, 0.45),
        ("feet_3q", Vector((0, 0, 0.1)), q3, 0.5),
    ]
    for mode in ("tex", "clay"):
        for o in scene.objects:
            if o.type == "MESH":
                o.hide_render = o not in objs[mode]
        rr.set_engine(scene, mode)
        for name, c, d, size in shots:
            rr.make_camera(scene, c, d, size)
            rr.render(scene, out / f"lod_{name}_{mode}.png")


def main() -> int:
    cfg = json.loads(pathlib.Path(sys.argv[sys.argv.index("--") + 1]).read_text(encoding="utf-8"))
    out = pathlib.Path(cfg["out"]).resolve()
    out.mkdir(parents=True, exist_ok=True)
    ao_only = bool(cfg.get("ao_only"))
    masks_only = bool(cfg.get("masks_only")) or ao_only
    blend = out / "lod.blend" if masks_only else pathlib.Path(cfg["assembly"]).resolve()
    bpy.ops.wm.open_mainfile(filepath=str(blend))
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "GPU"
    scene.cycles.samples = 4
    report = {"device": enable_gpu(), "parts": {}}
    log(f"裝置 {report['device']}")
    src = {o.name: o for o in scene.objects if o.type == "MESH" and not o.name.endswith("_lod0")}
    only = cfg.get("only")
    if masks_only:
        # 已經烘好的 lod.blend：只重算遮罩、預覽與算圖
        for nm in ("body_preview", "body_preview_clay"):
            old = bpy.data.objects.get(nm)
            if old is not None:
                bpy.data.objects.remove(old, do_unlink=True)
        prev = json.loads((out / "lod_report.json").read_text(encoding="utf-8"))
        report["parts"] = prev.get("parts", {})
        src = {n: o for n, o in src.items() if not n.startswith("body_preview")}
        for n in report["parts"]:
            low = bpy.data.objects[f"{n}_lod0"]
            add_occlusion(low.data.materials[0])  # 舊版的 lod.blend 沒有接 AO：補上並重新匯出
            if ao_only:
                spec = cfg["parts"][n]
                srcs = [src[s] for s in spec["src"]]
                report["parts"][n]["ao"] = bake_ao(n, low, srcs, low.data.materials[0],
                                                   float(spec.get("extrusion", 0.012)), out)
                log(f"{n}: AO {report['parts'][n]['ao']}")
            select_only([low], low)
            bpy.ops.export_scene.gltf(filepath=str(out / f"{n}.glb"), use_selection=True, export_format="GLB")
    else:
        for name, spec in cfg["parts"].items():
            if only and name not in only:
                continue
            report["parts"][name] = build_part(name, spec, src, out)
    lows = {n: bpy.data.objects[f"{n}_lod0"] for n in report["parts"]}
    for o in src.values():
        o.hide_render = True

    review = {"tex": list(lows.values()), "clay": list(lows.values())}
    if "body_head" in lows:
        body = lows["body_head"]
        masks = []
        report["hide_masks"] = {}
        samples = texel_samples(body)
        report["mask_texels"] = int(len(samples[0]))
        for g in ("top", "bottom", "shoes"):
            if g in lows:
                grid, frac = texel_hide_mask(samples, lows[g], out / f"mask_hide_{g}.png")
                masks.append(grid)
                report["hide_masks"][g] = {"texels_pct": round(frac * 100, 1)}
                log(f"遮罩 {g}: {report['hide_masks'][g]}")
        scalp = None
        if "hair" in lows:
            hit = close_on_mesh(body.data, hidden_verts(body, lows["hair"], SCALP_OUT_M, 0.0), SCALP_CLOSE_RINGS)
            hit &= ~face_front(body.data)
            p = out / "mask_scalp_hair.png"
            grid, frac = uv_mask(body, hit, p)
            report["scalp_mask_faces_pct"] = round(frac * 100, 1)
            scalp = (grid, mean_color(bpy.data.images["hair_color"]))
        select_only([body], body)
        bpy.ops.export_scene.fbx(filepath=str(out / "body_head_mixamo.fbx"), use_selection=True,
                                 path_mode="COPY", embed_textures=True, apply_unit_scale=True)
        tex_body, clay_body = preview_body(body, masks, scalp)
        others = [o for n, o in lows.items() if n != "body_head"]
        review = {"tex": [tex_body] + others, "clay": [clay_body] + others}
    pack_generated_images()
    bpy.ops.wm.save_as_mainfile(filepath=str(out / "lod.blend"))
    (out / "lod_report.json").write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")
    log("LOD " + json.dumps(report, ensure_ascii=False))
    render_review(out, review, 1.70)
    return 0


if __name__ == "__main__":
    sys.exit(main())
