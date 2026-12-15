"""角色手持道具（法杖、盾牌等）免降面檢整備置與握點對齊。

不降面、不重烘，只做：
1. 依配方套用握點偏移（origin_offset_m，將握點歸零至 (0,0,0)）與 Apply Transforms。
2. 依管線 pbr_rules.ao_floor（預設 0.4）拉高 ORM 貼圖 R 通道下限，保留 G/B 粗糙度與金屬度原值。
3. 以 WEBP 壓縮匯出至 <out_dir>/props/<prop_id>.glb，並寫入 .glb.import 與 .meta.json。

用法：
    blender --background --factory-startup --python tools/blender/prep_prop.py -- <char_recipe.json> [--art-source <dir>]
"""

import json
import math
import pathlib
import sys
from typing import Any

sys.dont_write_bytecode = True

import bpy  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Euler, Matrix, Vector  # noqa: E402

BLENDER_DIR = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(BLENDER_DIR))
sys.path.insert(0, str(BLENDER_DIR.parent / "pipeline"))

import export_gltf as eg  # noqa: E402
import recipe as pr  # noqa: E402


def log(msg: str) -> None:
    print(f"[prep_prop] {msg}", flush=True)


def _clamp_orm_ao_floor(ao_floor: float) -> list[str]:
    """拉高 ORM 貼圖 R 通道下限至 ao_floor，不動粗糙度（G）與金屬度（B）。"""
    touched: list[str] = []
    orm_imgs: set[bpy.types.Image] = set()
    for mat in bpy.data.materials:
        if not mat.node_tree:
            continue
        for node in mat.node_tree.nodes:
            if node.type == "TEX_IMAGE" and node.image is not None:
                lname = node.image.name.lower()
                if "normal" in lname or "nrm" in lname:
                    continue
                if "_orm" in lname or "occlusion" in lname or "rough" in lname:
                    orm_imgs.add(node.image)
    for img in orm_imgs:
        w, h = img.size
        if w == 0 or h == 0:
            continue
        buf = np.empty(w * h * 4, dtype=np.float32)
        img.pixels.foreach_get(buf)
        arr = buf.reshape(-1, 4)
        below = float((arr[:, 0] < ao_floor).mean())
        # 留 0.06 緩衝抵銷 WEBP YUV 4:2:0 在金屬／非金屬高對比邊界的量化回落，確保匯出後無像素低於 ao_floor
        clamp_val = min(ao_floor + 0.06, 1.0)
        if below > 0.0:
            # 空白 UV 背景（RGB 皆近 0）給 0.8 避免高反差邊緣振鈴
            bg = (arr[:, 0] < 0.01) & (arr[:, 1] < 0.01) & (arr[:, 2] < 0.01)
            arr[bg, 0] = 0.8
            arr[:, 0] = np.maximum(arr[:, 0], clamp_val)
            img.pixels.foreach_set(arr.ravel())
            img.update()
            img.pack()
            touched.append(f"{img.name} ({below * 100:.1f}% -> 0%)")
    return touched


def prepare_one_prop(
    prop_id: str,
    spec: dict[str, Any],
    out_props_dir: pathlib.Path,
    ao_floor: float,
    image_format: str = "WEBP",
    image_quality: int = 90,
) -> dict[str, Any]:
    src_glb = pathlib.Path(spec["glb"]).resolve()
    if not src_glb.is_file():
        raise FileNotFoundError(f"找不到道具來源 GLB：{src_glb}")

    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(src_glb))
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    if not meshes:
        raise RuntimeError(f"道具 GLB 內無網格：{src_glb}")

    # 清除燈光／攝影機，將多網格合併為單一乾淨節點（保留所有材質槽）
    for o in list(bpy.data.objects):
        if o.type != "MESH":
            bpy.data.objects.remove(o, do_unlink=True)

    bpy.ops.object.select_all(action="DESELECT")
    for m in meshes:
        m.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    if len(meshes) > 1:
        bpy.ops.object.join()
    obj = bpy.context.view_layer.objects.active
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    obj.name = prop_id
    obj.data.name = prop_id

    # 套用配方握點偏移、選填旋轉與等比或三軸縮放（直接變換頂點，節點維持單位變換）
    offset = Vector(spec.get("origin_offset_m", [0.0, 0.0, 0.0]))
    scale_raw = spec.get("scale", 1.0)
    if isinstance(scale_raw, (list, tuple)):
        if len(scale_raw) != 3:
            raise ValueError(f"{prop_id} 的 scale 陣列長度須為 3：{scale_raw}")
        sx, sy, sz = (float(x) for x in scale_raw)
        scale_meta: Any = [sx, sy, sz]
    else:
        sx = sy = sz = float(scale_raw)
        scale_meta = sx
    if sx <= 0.0 or sy <= 0.0 or sz <= 0.0:
        raise ValueError(f"{prop_id} 的 scale 必須皆為正數：{scale_raw}")
    rot_deg = spec.get("rot_deg", [0.0, 0.0, 0.0])
    rot_mat = Euler([math.radians(float(a)) for a in rot_deg], "XYZ").to_matrix().to_4x4()
    scale_mat = Matrix.Diagonal((sx, sy, sz, 1.0))
    xform = scale_mat @ rot_mat @ Matrix.Translation(-offset)
    obj.data.transform(xform)
    obj.data.update()

    # 拉高 ORM 的 AO 下限（不改幾何／UV）
    clamped = _clamp_orm_ao_floor(ao_floor)

    out_props_dir.mkdir(parents=True, exist_ok=True)
    out_glb = out_props_dir / f"{prop_id}.glb"
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.export_scene.gltf(
        filepath=str(out_glb.resolve()),
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_animations=False,
        export_skins=False,
        export_image_format=image_format,
        export_image_quality=int(image_quality),
    )
    eg.ensure_glb_import_preset(out_glb)

    co = np.array([tuple(v.co) for v in obj.data.vertices], dtype=np.float32)
    meta = {
        "id": prop_id,
        "socket": spec.get("socket", ""),
        "source_glb": src_glb.as_posix(),
        "origin_offset_m": [float(x) for x in offset],
        "scale": scale_meta,
        "rot_deg": [float(x) for x in rot_deg],
        "length_m": spec.get("length_m"),
        "grip_m": spec.get("grip_m"),
        "tris": sum(max(len(p.vertices) - 2, 1) for p in obj.data.polygons),
        "bounds_blender_m": {
            "min": [round(float(x), 4) for x in co.min(axis=0)],
            "max": [round(float(x), 4) for x in co.max(axis=0)],
            "size": [round(float(x), 4) for x in (co.max(axis=0) - co.min(axis=0))],
        },
        "ao_clamped": clamped,
        "bytes": out_glb.stat().st_size,
    }
    (out_props_dir / f"{prop_id}.meta.json").write_text(
        json.dumps(meta, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    log(f"{prop_id}: {meta['tris']} tris, {meta['bytes']} bytes, ao_clamped={clamped}")
    return meta


def main() -> int:
    argv = sys.argv[sys.argv.index("--") + 1 :]
    recipe_path = pathlib.Path(argv[0]).resolve()
    art_override = argv[2] if len(argv) >= 3 and argv[1] == "--art-source" else None
    loaded = pr.load_recipe(recipe_path, art_source_override=art_override)
    rec = loaded["recipe"]
    meta_info = loaded["meta"]
    proj = pathlib.Path(meta_info["project_root"])
    work = pathlib.Path(meta_info["work_dir"])

    props_cfg = rec.get("equipped_props", {})
    if not props_cfg:
        log("配方無 equipped_props，略過")
        return 0

    pipe_path = pathlib.Path(rec.get("defaults", proj / "pipelines/p1_player.json"))
    ao_floor = 0.4
    if pipe_path.is_file():
        pipe_cfg = json.loads(pipe_path.read_text(encoding="utf-8"))
        ao_floor = float(pipe_cfg.get("pbr_rules", {}).get("ao_floor", 0.4))

    exp_cfg = rec.get("export", {})
    out_props_dir = pathlib.Path(exp_cfg["out_dir"]).resolve() / "props"
    img_fmt = str(exp_cfg.get("image_format", "WEBP"))
    img_q = int(exp_cfg.get("image_quality", 90))

    summary: dict[str, Any] = {}
    for prop_id, spec in props_cfg.items():
        if not isinstance(spec, dict) or not spec.get("glb"):
            continue
        summary[prop_id] = prepare_one_prop(prop_id, spec, out_props_dir, ao_floor, img_fmt, img_q)

    props_work = work / "props"
    props_work.mkdir(parents=True, exist_ok=True)
    (props_work / "props_report.json").write_text(
        json.dumps(summary, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    log(f"道具整備完成（{len(summary)} 件）→ {out_props_dir}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
