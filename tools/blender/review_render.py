"""生成模型的檢視算圖：全身三視角、部件五視角、以及四+一視角＋線框拼圖（支援右上角嵌入原始參考圖）。

用法：
    blender --background --factory-startup --python tools/blender/review_render.py -- <模型.glb> <輸出資料夾>
        [--res 1024] [--front +x] [--kind body|part|prop] [--ref-sheet <參考圖>]
"""

import pathlib
import sys

sys.dont_write_bytecode = True

import bpy  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Vector  # noqa: E402


def parse_args() -> tuple:
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    if len(argv) < 2:
        raise SystemExit("用法：-- <模型.glb> <輸出資料夾> [--res 1024] [--front +x] [--kind body|part|prop] [--ref-sheet <圖>]")

    def opt(name: str, default: str | None) -> str | None:
        return argv[argv.index(name) + 1] if name in argv else default

    axes = {"+x": (1, 0, 0), "-x": (-1, 0, 0), "+y": (0, 1, 0), "-y": (0, -1, 0)}
    front = Vector(axes[str(opt("--front", "+x"))])
    kind = str(opt("--kind", "body"))
    res = int(str(opt("--res", "1024")))
    ref_raw = opt("--ref-sheet", None)
    ref_path = pathlib.Path(ref_raw).resolve() if ref_raw else None
    return pathlib.Path(argv[0]).resolve(), pathlib.Path(argv[1]).resolve(), res, front, kind, ref_path


def import_model(path: pathlib.Path) -> list:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(path))
    return [o for o in bpy.context.scene.objects if o.type == "MESH"]


def world_vertices(objs: list) -> np.ndarray:
    arrays = []
    for o in objs:
        me = o.data
        co = np.empty(len(me.vertices) * 3, dtype=np.float32)
        me.vertices.foreach_get("co", co)
        co = co.reshape(-1, 3)
        mw = np.array(o.matrix_world)
        co = co @ mw[:3, :3].T + mw[:3, 3]
        arrays.append(co)
    return np.concatenate(arrays)


def set_engine(scene, mode: str) -> None:
    if mode in ("clay", "wire"):
        scene.render.engine = "BLENDER_WORKBENCH"
        sh = scene.display.shading
        sh.light = "STUDIO"
        sh.color_type = "MATERIAL" if mode == "wire" else "SINGLE"
        sh.single_color = (0.72, 0.72, 0.72)
        sh.show_cavity = mode == "clay"
        sh.cavity_type = "WORLD"
        sh.show_specular_highlight = False
    else:
        for name in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT"):
            try:
                scene.render.engine = name
                break
            except TypeError:
                continue


def setup_world(scene) -> None:
    world = bpy.data.worlds.new("review_world")
    if hasattr(world, "use_nodes") and not world.use_nodes:
        world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs[0].default_value = (0.88, 0.88, 0.88, 1.0)
    bg.inputs[1].default_value = 1.0
    scene.world = world
    scene.view_settings.view_transform = "Standard"


def make_camera(scene, center: Vector, direction: Vector, ortho_size: float) -> None:
    cam_data = bpy.data.cameras.new("review_cam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = ortho_size
    cam_data.clip_start = 0.001
    cam_data.clip_end = 100.0
    cam = bpy.data.objects.new("review_cam", cam_data)
    scene.collection.objects.link(cam)
    cam.location = center + direction.normalized() * 5.0
    cam.rotation_euler = (-direction).to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam


def render(scene, out: pathlib.Path) -> None:
    scene.render.filepath = str(out)
    bpy.ops.render.render(write_still=True)
    cam = scene.camera
    scene.camera = None
    bpy.data.objects.remove(cam, do_unlink=True)


def render_wireframe(scene, objs: list, center: Vector, direction: Vector, ortho_size: float, out: pathlib.Path) -> None:
    """以非破壞性複本疊加細黑線框材質算圖（無頭背景模式穩定可用）。"""
    base_mat = bpy.data.materials.new("_wire_base")
    base_mat.diffuse_color = (0.78, 0.78, 0.78, 1.0)
    wire_mat = bpy.data.materials.new("_wire_edge")
    wire_mat.diffuse_color = (0.08, 0.08, 0.10, 1.0)

    clones = []
    thickness = max(ortho_size * 0.00055, 0.00018)
    for o in objs:
        dup = o.copy()
        dup.data = o.data.copy()
        dup.hide_render = False
        o.hide_render = True
        dup.data.materials.clear()
        dup.data.materials.append(base_mat)
        dup.data.materials.append(wire_mat)
        mod = dup.modifiers.new("_wire", "WIREFRAME")
        mod.thickness = thickness
        mod.use_replace = False
        mod.material_offset = 1
        bpy.context.scene.collection.objects.link(dup)
        clones.append(dup)

    set_engine(scene, "wire")
    make_camera(scene, center, direction, ortho_size)
    render(scene, out)

    for dup in clones:
        me = dup.data
        bpy.data.objects.remove(dup, do_unlink=True)
        bpy.data.meshes.remove(me, do_unlink=True)
    for o in objs:
        o.hide_render = False
    bpy.data.materials.remove(base_mat, do_unlink=True)
    bpy.data.materials.remove(wire_mat, do_unlink=True)


def _load_rgba(path: pathlib.Path) -> np.ndarray:
    img = bpy.data.images.load(str(path), check_existing=False)
    w, h = img.size
    buf = np.empty(w * h * 4, dtype=np.float32)
    img.pixels.foreach_get(buf)
    bpy.data.images.remove(img, do_unlink=True)
    # Blender 像素原點在左下角；轉成上到下 (h, w, 4) 便於拼圖
    return buf.reshape(h, w, 4)[::-1].copy()


def _resize_nn(arr: np.ndarray, out_h: int, out_w: int) -> np.ndarray:
    h, w = arr.shape[:2]
    ys = np.minimum((np.arange(out_h) * h) // out_h, h - 1)
    xs = np.minimum((np.arange(out_w) * w) // out_w, w - 1)
    return arr[np.ix_(ys, xs)]


def _save_rgba(arr: np.ndarray, dest: pathlib.Path) -> None:
    h, w = arr.shape[:2]
    img = bpy.data.images.new("_sheet_tmp", width=w, height=h, alpha=True)
    img.pixels.foreach_set(arr[::-1].astype(np.float32).ravel())
    img.filepath_raw = str(dest)
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img, do_unlink=True)


def stitch_4plus1(out_dir: pathlib.Path, tile_paths: list[pathlib.Path], ref_sheet: pathlib.Path | None) -> pathlib.Path:
    """拼出 3×2 四+一視角驗收總覽圖（有 ref_sheet 時置於右上角專屬格，零遮擋全部 5 視角）。"""
    tiles = [_load_rgba(p) for p in tile_paths if p.is_file()]
    if not tiles:
        return out_dir / "_sheet_4plus1.png"
    th, tw = tiles[0].shape[:2]
    pad = 12
    cols, rows = 3, 2
    canvas_h = rows * th + (rows + 1) * pad
    canvas_w = cols * tw + (cols + 1) * pad
    canvas = np.ones((canvas_h, canvas_w, 4), dtype=np.float32)
    canvas[:, :, :3] = 0.14

    if ref_sheet is not None and ref_sheet.is_file() and len(tiles) >= 5:
        # 上排：正面、左側、右上角參考原稿；下排：背面、3/4 貼圖、3/4 線框（全部零遮擋）
        ref_tile = np.ones((th, tw, 4), dtype=np.float32)
        ref_tile[:, :, :3] = 0.88
        ref = _load_rgba(ref_sheet)
        rh, rw = ref.shape[:2]
        scale = min((tw - 24) / max(rw, 1), (th - 24) / max(rh, 1))
        nw, nh = max(1, int(rw * scale)), max(1, int(rh * scale))
        thumb = _resize_nn(ref, nh, nw)
        ry0 = (th - nh) // 2
        rx0 = (tw - nw) // 2
        ref_tile[ry0 : ry0 + nh, rx0 : rx0 + nw] = thumb
        grid_tiles = [tiles[0], tiles[1], ref_tile, tiles[2], tiles[3], tiles[4]]
    else:
        grid_tiles = tiles[: cols * rows]

    for idx, t in enumerate(grid_tiles):
        r, c = divmod(idx, cols)
        y0 = pad + r * (th + pad)
        x0 = pad + c * (tw + pad)
        if t.shape[0] != th or t.shape[1] != tw:
            t = _resize_nn(t, th, tw)
        canvas[y0 : y0 + th, x0 : x0 + tw] = t

    dest = out_dir / "_sheet_4plus1.png"
    _save_rgba(canvas, dest)
    return dest


def main() -> int:
    glb, out_dir, res, front, kind, ref_path = parse_args()
    out_dir.mkdir(parents=True, exist_ok=True)
    objs = import_model(glb)
    scene = bpy.context.scene
    scene.render.resolution_x = res
    scene.render.resolution_y = res
    scene.render.film_transparent = False
    setup_world(scene)

    v = world_vertices(objs)
    lo, hi = v.min(axis=0), v.max(axis=0)
    height = float(hi[2] - lo[2])
    center = Vector(((lo + hi) / 2).tolist())

    up = Vector((0, 0, 1))
    left = up.cross(front)  # 面向 F、頭朝上時，角色的左側 = Z × F
    back = -front
    lat = 0 if abs(left.x) > 0.5 else 1
    lat_sign = left.x if lat == 0 else left.y
    span = float(max(np.ptp(v[:, 0]), np.ptp(v[:, 1]), height)) * 1.12
    q3 = (front * 0.72 + left * 0.62 + up * 0.25).normalized()

    if kind == "prop":
        shots = [
            ("front", center, front, span),
            ("left", center, left, span),
            ("back", center, back, span),
            ("q3", center, q3, span),
        ]
        set_engine(scene, "tex")
        for name, c, d, size in shots:
            make_camera(scene, c, d, size)
            render(scene, out_dir / f"{name}_tex.png")
        set_engine(scene, "clay")
        make_camera(scene, center, q3, span)
        render(scene, out_dir / "q3_clay.png")
        render_wireframe(scene, objs, center, q3, span, out_dir / "q3_wire.png")
        sheet = stitch_4plus1(
            out_dir,
            [
                out_dir / "front_tex.png",
                out_dir / "left_tex.png",
                out_dir / "back_tex.png",
                out_dir / "q3_tex.png",
                out_dir / "q3_wire.png",
                out_dir / "q3_clay.png",
            ],
            ref_path,
        )
        print(f"review_render: 6 張 + 拼圖 → {sheet}")
        return 0

    if kind == "part":
        shots = [
            ("front", center, front, span),
            ("left", center, left, span),
            ("back", center, back, span),
            ("right", center, -left, span),
            ("top", center, up + front * 0.01, span),
        ]
    else:
        shots = [
            ("full_front", center, front, height * 1.08),
            ("full_left", center, left, height * 1.08),
            ("full_back", center, back, height * 1.08),
        ]
        right_idx = int(np.argmin(v[:, lat] * lat_sign))
        left_idx = int(np.argmax(v[:, lat] * lat_sign))
        for label, idx, outward in (("hand_r", right_idx, -left), ("hand_l", left_idx, left)):
            tip = v[idx]
            near = v[np.linalg.norm(v - tip, axis=1) < height * 0.12]
            c = Vector(near.mean(axis=0).tolist())
            size = float(max(np.ptp(near[:, lat]), np.ptp(near[:, 2]))) * 1.25
            shots.append((label + "_front", c, front, size))
            shots.append((label + "_back", c, back, size))
            shots.append((label + "_side", c, outward, size))

        feet = v[v[:, 2] < lo[2] + height * 0.06]
        fc = Vector(feet.mean(axis=0).tolist())
        fsize = float(max(np.ptp(feet[:, 0]), np.ptp(feet[:, 1]))) * 1.2
        shots.append(("feet_front", fc, front, fsize))
        shots.append(("feet_top", fc, up + front * 0.35, fsize))

        head = v[v[:, 2] > hi[2] - height * 0.15]
        hc = Vector(head.mean(axis=0).tolist())
        hsize = float(max(np.ptp(head[:, lat]), np.ptp(head[:, 2]))) * 1.15
        shots.append(("head_front", hc, front, hsize))
        shots.append(("head_left", hc, left, hsize))

    for mode in ("clay", "tex"):
        set_engine(scene, mode)
        for name, c, d, size in shots:
            make_camera(scene, c, d, size)
            render(scene, out_dir / f"{name}_{mode}.png")
    if kind == "part":
        # 補拍 3/4 貼圖與線框並合成四+一視角總覽圖（右上角自動嵌入原始參考圖）
        set_engine(scene, "tex")
        make_camera(scene, center, q3, span)
        render(scene, out_dir / "q3_tex.png")
        render_wireframe(scene, objs, center, q3, span, out_dir / "q3_wire.png")
        sheet = stitch_4plus1(
            out_dir,
            [
                out_dir / "front_tex.png",
                out_dir / "left_tex.png",
                out_dir / "back_tex.png",
                out_dir / "q3_tex.png",
                out_dir / "q3_wire.png",
                out_dir / "front_clay.png",
            ],
            ref_path,
        )
        print(f"review_render: {len(shots) * 2 + 2} 張 + 拼圖 → {sheet}")
        return 0
    print(f"review_render: {len(shots) * 2} 張 → {out_dir}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
