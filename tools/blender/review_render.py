"""生成模型的檢視算圖：全身三視角（素模、貼圖）與局部近拍（手、腳、頭）。

用法：
    blender --background --factory-startup --python tools/blender/review_render.py -- <模型.glb> <輸出資料夾>
        [--res 1024] [--front +x] [--kind body|part]

- `--front`：模型正面朝哪個軸（Blender 座標）。Tripo 的輸出一律朝 +X（2026-11-28 量過：單圖、多視角、
  身體、頭、髮型都是），所以預設 +x；專案正規化後的模型朝 -y。
- `--kind body`（預設）：全身三視角 + 手、腳、頭的近拍。`part`（頭、髮型、服裝部件）：前、左、後、右、上五個視角。

- 素模（Workbench、單色、無貼圖）看幾何：手指、腳趾、五官有沒有黏在一起。
- 貼圖（Eevee、只用 BaseColor 的平光）看顏色有沒有烘進光影、接縫。
- 近拍的位置由頂點算：手 = 左右方向最外側的頂點附近；腳 = 最低的 6% 高度；頭 = 最高的 15% 高度。
  只適用 A 字站姿的人形。
- 輸出 PNG 檔名：<視角>_<模式>.png。
"""

import pathlib
import sys

import bpy
import numpy as np
from mathutils import Vector


def parse_args() -> tuple:
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    if len(argv) < 2:
        raise SystemExit("用法：-- <模型.glb> <輸出資料夾> [--res 1024]")
    def opt(name: str, default: str) -> str:
        return argv[argv.index(name) + 1] if name in argv else default

    axes = {"+x": (1, 0, 0), "-x": (-1, 0, 0), "+y": (0, 1, 0), "-y": (0, -1, 0)}
    front = Vector(axes[opt("--front", "+x")])
    kind = opt("--kind", "body")
    res = int(opt("--res", "1024"))
    # 輸出要用絕對路徑：沒有 .blend 時，Blender 把相對的算圖路徑當成相對於磁碟根目錄
    return pathlib.Path(argv[0]).resolve(), pathlib.Path(argv[1]).resolve(), res, front, kind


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
    if mode == "clay":
        scene.render.engine = "BLENDER_WORKBENCH"
        sh = scene.display.shading
        sh.light = "STUDIO"
        sh.color_type = "SINGLE"
        sh.single_color = (0.72, 0.72, 0.72)
        sh.show_cavity = True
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
    bg.inputs[0].default_value = (1.0, 1.0, 1.0, 1.0)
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


def main() -> int:
    glb, out_dir, res, front, kind = parse_args()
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
    left = up.cross(front)  # 角色自己的左側（面向 F、頭朝上時，右 = F × 上）
    back = -front
    lat = 0 if abs(left.x) > 0.5 else 1  # 左右方向是哪一軸
    lat_sign = left.x if lat == 0 else left.y
    span = float(max(np.ptp(v[:, 0]), np.ptp(v[:, 1]), height)) * 1.08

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
        # 角色的右手在左右軸的負側（相對於左側方向）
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
    print(f"review_render: {len(shots) * 2} 張 → {out_dir}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
