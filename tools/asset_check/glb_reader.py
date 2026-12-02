"""glTF 2.0 (.glb) 實體解析器：不信外部 manifest，直接量測幾何、骨架權重與嵌入貼圖。"""

import io
import json
import math
import pathlib
import struct
import sys
from typing import Any

sys.dont_write_bytecode = True

try:
    import numpy as np
    from PIL import Image
except ImportError:  # pragma: no cover
    np = None  # type: ignore[assignment]
    Image = None  # type: ignore[assignment]

COMPONENT_FMT = {
    5120: ("b", 1),
    5121: ("B", 1),
    5122: ("h", 2),
    5123: ("H", 2),
    5125: ("I", 4),
    5126: ("f", 4),
}

TYPE_COMP_COUNT = {
    "SCALAR": 1,
    "VEC2": 2,
    "VEC3": 3,
    "VEC4": 4,
    "MAT2": 4,
    "MAT3": 9,
    "MAT4": 16,
}


def read_glb_chunks(path: pathlib.Path) -> tuple[dict[str, Any], bytes]:
    data = path.read_bytes()
    if len(data) < 20 or data[:4] != b"glTF":
        raise ValueError(f"非合法 GLB 檔：{path}")
    version, _length = struct.unpack_from("<II", data, 4)
    if version != 2:
        raise ValueError(f"不支援的 glTF 版本：{version}")
    offset = 12
    doc: dict[str, Any] | None = None
    bin_chunk = b""
    while offset + 8 <= len(data):
        chunk_len, chunk_type = struct.unpack_from("<II", data, offset)
        offset += 8
        chunk_bytes = data[offset : offset + chunk_len]
        offset += chunk_len
        if chunk_type == 0x4E4F534A:  # JSON
            doc = json.loads(chunk_bytes.decode("utf-8"))
        elif chunk_type == 0x004E4942:  # BIN
            bin_chunk = chunk_bytes
    if doc is None:
        raise ValueError(f"GLB 缺少 JSON chunk：{path}")
    return doc, bin_chunk


def _read_accessor_values(
    doc: dict[str, Any],
    bin_chunk: bytes,
    accessor_idx: int,
    max_items: int | None = None,
) -> list[tuple[float, ...]]:
    acc = doc["accessors"][accessor_idx]
    if "bufferView" not in acc:
        return []
    bv = doc["bufferViews"][acc["bufferView"]]
    comp_type = acc["componentType"]
    fmt_char, comp_size = COMPONENT_FMT[comp_type]
    n_comp = TYPE_COMP_COUNT[acc["type"]]
    count = int(acc["count"])
    if max_items is not None:
        count = min(count, max_items)
    base_offset = int(bv.get("byteOffset", 0)) + int(acc.get("byteOffset", 0))
    stride = int(bv.get("byteStride", comp_size * n_comp))
    normalized = bool(acc.get("normalized", False))
    denom = 1.0
    if normalized:
        if comp_type == 5121:
            denom = 255.0
        elif comp_type == 5123:
            denom = 65535.0
        elif comp_type == 5120:
            denom = 127.0
        elif comp_type == 5122:
            denom = 32767.0
    elem_fmt = f"<{n_comp}{fmt_char}"
    out: list[tuple[float, ...]] = []
    for i in range(count):
        pos = base_offset + i * stride
        vals = struct.unpack_from(elem_fmt, bin_chunk, pos)
        if normalized:
            out.append(tuple(v / denom for v in vals))
        else:
            out.append(tuple(float(v) for v in vals))
    return out


def _mat4_identity() -> list[list[float]]:
    return [
        [1.0, 0.0, 0.0, 0.0],
        [0.0, 1.0, 0.0, 0.0],
        [0.0, 0.0, 1.0, 0.0],
        [0.0, 0.0, 0.0, 1.0],
    ]


def _mat4_mul(a: list[list[float]], b: list[list[float]]) -> list[list[float]]:
    return [
        [sum(a[i][k] * b[k][j] for k in range(4)) for j in range(4)]
        for i in range(4)
    ]


def _node_local_matrix(node: dict[str, Any]) -> list[list[float]]:
    if "matrix" in node:
        m = node["matrix"]
        # glTF 為 column-major
        return [[float(m[col * 4 + row]) for col in range(4)] for row in range(4)]
    tx, ty, tz = (float(x) for x in node.get("translation", [0.0, 0.0, 0.0]))
    qx, qy, qz, qw = (float(x) for x in node.get("rotation", [0.0, 0.0, 0.0, 1.0]))
    sx, sy, sz = (float(x) for x in node.get("scale", [1.0, 1.0, 1.0]))
    r00 = 1.0 - 2.0 * (qy * qy + qz * qz)
    r01 = 2.0 * (qx * qy - qz * qw)
    r02 = 2.0 * (qx * qz + qy * qw)
    r10 = 2.0 * (qx * qy + qz * qw)
    r11 = 1.0 - 2.0 * (qx * qx + qz * qz)
    r12 = 2.0 * (qy * qz - qx * qw)
    r20 = 2.0 * (qx * qz - qy * qw)
    r21 = 2.0 * (qy * qz + qx * qw)
    r22 = 1.0 - 2.0 * (qx * qx + qy * qy)
    return [
        [r00 * sx, r01 * sy, r02 * sz, tx],
        [r10 * sx, r11 * sy, r12 * sz, ty],
        [r20 * sx, r21 * sy, r22 * sz, tz],
        [0.0, 0.0, 0.0, 1.0],
    ]


def _mat4_point(m: list[list[float]], p: tuple[float, float, float]) -> tuple[float, float, float]:
    x, y, z = p
    return (
        m[0][0] * x + m[0][1] * y + m[0][2] * z + m[0][3],
        m[1][0] * x + m[1][1] * y + m[1][2] * z + m[1][3],
        m[2][0] * x + m[2][1] * y + m[2][2] * z + m[2][3],
    )


def _mat4_scale(m: list[list[float]]) -> tuple[float, float, float]:
    return (
        math.sqrt(m[0][0] ** 2 + m[1][0] ** 2 + m[2][0] ** 2),
        math.sqrt(m[0][1] ** 2 + m[1][1] ** 2 + m[2][1] ** 2),
        math.sqrt(m[0][2] ** 2 + m[1][2] ** 2 + m[2][2] ** 2),
    )


def _compute_world_matrices(doc: dict[str, Any]) -> dict[int, list[list[float]]]:
    nodes = doc.get("nodes", [])
    children_of: dict[int, list[int]] = {}
    has_parent: set[int] = set()
    for idx, nd in enumerate(nodes):
        kids = nd.get("children", [])
        children_of[idx] = kids
        has_parent.update(kids)
    roots = [i for i in range(len(nodes)) if i not in has_parent]
    world: dict[int, list[list[float]]] = {}

    def walk(idx: int, parent_m: list[list[float]]) -> None:
        wm = _mat4_mul(parent_m, _node_local_matrix(nodes[idx]))
        world[idx] = wm
        for kid in children_of.get(idx, []):
            walk(kid, wm)

    ident = _mat4_identity()
    for r in roots:
        walk(r, ident)
    return world


def _decode_rgb_array(raw: bytes) -> Any:
    if Image is None or np is None:
        return None
    try:
        im = Image.open(io.BytesIO(raw)).convert("RGB")
    except Exception:
        return None
    return np.asarray(im, dtype=np.float32) / 255.0


def _resize_mask(mask: Any, target_h: int, target_w: int) -> Any:
    if mask.shape[0] == target_h and mask.shape[1] == target_w:
        return mask
    im = Image.fromarray((mask.astype(np.uint8) * 255), mode="L").resize(
        (target_w, target_h), resample=Image.NEAREST
    )
    return np.asarray(im) > 127


def _analyze_rgb_array(
    arr: Any,
    role: str,
    uv_mask: Any = None,
    uv_mask_source: str = "self",
) -> dict[str, Any]:
    if arr is None or np is None:
        return {"analyzed": False}
    h, w = int(arr.shape[0]), int(arr.shape[1])
    info: dict[str, Any] = {"analyzed": True, "width": w, "height": h}
    if role == "normal":
        valid = (arr[:, :, 0] + arr[:, :, 1] + arr[:, :, 2]) > 0.02
        b_ch = arr[:, :, 2][valid] if valid.any() else arr[:, :, 2]
        info["normal_b_mean"] = round(float(b_ch.mean()), 4)
    elif role == "orm":
        r = arr[:, :, 0]
        g = arr[:, :, 1]
        b = arr[:, :, 2]
        # 烘焙未覆蓋的 UV 背景可能是 (0,0,0) 或 (1,0,0)，以 G(粗糙度) 或 B(金屬度) > 0.02 定位有效 UV 島
        valid = (g > 0.02) | (b > 0.02)
        if not valid.any():
            valid = (r + g + b) > 0.02
        rv = r[valid] if valid.any() else r
        gv = g[valid] if valid.any() else g
        bv = b[valid] if valid.any() else b
        info["valid_uv_frac"] = round(float(valid.mean()), 4)
        info["ao_min"] = round(float(rv.min()), 4)
        info["ao_p01"] = round(float(np.percentile(rv, 1)), 4)
        # 保留 0.02 容差吸收 WebP 有損壓縮在 0.4 邊界的微幅振鈴
        info["ao_below_0_4_frac"] = round(float((rv < 0.38).mean()), 4)
        info["roughness_median"] = round(float(np.median(gv)), 4)
        info["metallic_mean"] = round(float(bv.mean()), 4)
    elif role == "base_color":
        v = arr.max(axis=2)
        if uv_mask is not None:
            valid = _resize_mask(uv_mask, h, w)
            info["uv_mask_source"] = uv_mask_source
        else:
            # 無同材質 normal／orm 時沿用 0.02 門檻避開 WebP 在純黑 UV 背景的邊緣振鈴
            valid = v > 0.02
            info["uv_mask_source"] = "self_v"
        vv = v[valid] if valid.any() else v
        info["valid_uv_frac"] = round(float(valid.mean()), 4)
        info["dark_v_lt_0_05_frac"] = round(float((vv < 0.05).mean()), 4)
    return info


def _count_isolated_verts(
    doc: dict[str, Any],
    bin_chunk: bytes,
    indices_acc: int,
    vert_count: int,
) -> int:
    if vert_count <= 0:
        return 0
    acc = doc["accessors"][indices_acc]
    if "bufferView" not in acc:
        return 0
    bv = doc["bufferViews"][acc["bufferView"]]
    comp_type = acc["componentType"]
    fmt_char, comp_size = COMPONENT_FMT[comp_type]
    count = int(acc["count"])
    offset = int(bv.get("byteOffset", 0)) + int(acc.get("byteOffset", 0))
    stride = int(bv.get("byteStride", comp_size))
    if np is not None and stride == comp_size:
        dtype_map = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32}
        if comp_type in dtype_map:
            arr = np.frombuffer(bin_chunk, dtype=dtype_map[comp_type], count=count, offset=offset)
            valid = arr[arr < vert_count]
            used = int(np.unique(valid).size)
            return max(0, vert_count - used)
    used_set: set[int] = set()
    elem_fmt = f"<{fmt_char}"
    for i in range(count):
        idx_val = struct.unpack_from(elem_fmt, bin_chunk, offset + i * stride)[0]
        if 0 <= idx_val < vert_count:
            used_set.add(int(idx_val))
    return max(0, vert_count - len(used_set))


def _image_role_map(doc: dict[str, Any]) -> dict[int, tuple[str, str]]:
    textures = doc.get("textures", [])
    roles: dict[int, tuple[str, str]] = {}

    def assign(tex_info: dict[str, Any] | None, role: str, mat_name: str) -> None:
        if not tex_info:
            return
        ti = tex_info.get("index")
        if ti is None or ti >= len(textures):
            return
        tex = textures[ti]
        img_idx = tex.get("source")
        if img_idx is None:
            ext = tex.get("extensions", {})
            webp = ext.get("EXT_texture_webp")
            if isinstance(webp, dict):
                img_idx = webp.get("source")
        if img_idx is not None:
            roles[int(img_idx)] = (role, mat_name)

    for mat in doc.get("materials", []):
        mname = mat.get("name", "")
        pbr = mat.get("pbrMetallicRoughness", {})
        assign(pbr.get("baseColorTexture"), "base_color", mname)
        assign(pbr.get("metallicRoughnessTexture"), "orm", mname)
        assign(mat.get("occlusionTexture"), "orm", mname)
        assign(mat.get("normalTexture"), "normal", mname)
    return roles


def inspect_glb(
    path: pathlib.Path,
    check_weights: bool = True,
    weight_sum_tol: float = 0.005,
) -> dict[str, Any]:
    """解析單一 GLB 並回傳完整幾何、節點、骨架權重與貼圖實測數據。"""
    doc, bin_chunk = read_glb_chunks(path)
    world_mats = _compute_world_matrices(doc)
    nodes = doc.get("nodes", [])
    meshes = doc.get("meshes", [])
    accessors = doc.get("accessors", [])

    skin_nodes: set[int] = set()
    for sk in doc.get("skins", []):
        skin_nodes.update(int(j) for j in sk.get("joints", []))
        if "skeleton" in sk:
            skin_nodes.add(int(sk["skeleton"]))

    node_records: list[dict[str, Any]] = []
    mesh_world_map: dict[int, list[list[float]]] = {}
    mesh_skinned_map: dict[int, bool] = {}
    for idx, nd in enumerate(nodes):
        wm = world_mats.get(idx, _mat4_identity())
        local_scale = tuple(float(x) for x in nd.get("scale", [1.0, 1.0, 1.0]))
        if "matrix" in nd:
            local_scale = _mat4_scale(_node_local_matrix(nd))
        w_scale = _mat4_scale(wm)
        rec = {
            "index": idx,
            "name": nd.get("name", ""),
            "has_mesh": "mesh" in nd,
            "has_skin": "skin" in nd,
            "is_joint": idx in skin_nodes,
            "local_scale": [round(x, 5) for x in local_scale],
            "world_scale": [round(x, 5) for x in w_scale],
            "world_pos": [round(wm[0][3], 5), round(wm[1][3], 5), round(wm[2][3], 5)],
        }
        node_records.append(rec)
        if "mesh" in nd:
            mi_idx = int(nd["mesh"])
            mesh_world_map[mi_idx] = wm
            mesh_skinned_map[mi_idx] = "skin" in nd

    mesh_records: list[dict[str, Any]] = []
    total_tris = 0
    total_verts = 0
    bmin = [1e18, 1e18, 1e18]
    bmax = [-1e18, -1e18, -1e18]
    has_bounds = False
    nan_count = 0

    for mi, m in enumerate(meshes):
        # 依 glTF 2.0 §3.7.3.1：蒙皮網格必須忽略節點自身變換，靜止姿座標即網格區域座標
        wm = _mat4_identity() if mesh_skinned_map.get(mi, False) else mesh_world_map.get(mi, _mat4_identity())
        mtris = 0
        mverts = 0
        isolated = 0
        has_extra_joints = False
        unweighted = 0
        bad_weight_sum = 0
        max_inf_seen = 0
        mat_indices: set[int] = set()
        for pr in m.get("primitives", []):
            if "material" in pr:
                mat_indices.add(int(pr["material"]))
            attrs = pr.get("attributes", {})
            pverts = 0
            if "POSITION" in attrs:
                pa = accessors[attrs["POSITION"]]
                pverts = int(pa["count"])
                mverts += pverts
            if "indices" in pr:
                mtris += int(accessors[pr["indices"]]["count"]) // 3
                isolated += _count_isolated_verts(doc, bin_chunk, int(pr["indices"]), pverts)
            elif "POSITION" in attrs:
                mtris += pverts // 3
            if "POSITION" in attrs:
                pa = accessors[attrs["POSITION"]]
                if "min" in pa and "max" in pa:
                    pmin = pa["min"]
                    pmax = pa["max"]
                    if any(math.isnan(v) or math.isinf(v) for v in (*pmin, *pmax)):
                        nan_count += 1
                    else:
                        for cx in (pmin[0], pmax[0]):
                            for cy in (pmin[1], pmax[1]):
                                for cz in (pmin[2], pmax[2]):
                                    wx, wy, wz = _mat4_point(wm, (float(cx), float(cy), float(cz)))
                                    bmin[0] = min(bmin[0], wx)
                                    bmin[1] = min(bmin[1], wy)
                                    bmin[2] = min(bmin[2], wz)
                                    bmax[0] = max(bmax[0], wx)
                                    bmax[1] = max(bmax[1], wy)
                                    bmax[2] = max(bmax[2], wz)
                                    has_bounds = True
            if "JOINTS_1" in attrs or "WEIGHTS_1" in attrs:
                has_extra_joints = True
            if check_weights and "WEIGHTS_0" in attrs:
                wvals = _read_accessor_values(doc, bin_chunk, attrs["WEIGHTS_0"])
                for w in wvals:
                    nz = sum(1 for x in w if x > 1e-4)
                    if nz > max_inf_seen:
                        max_inf_seen = nz
                    s = sum(w)
                    if s <= 1e-6:
                        unweighted += 1
                    elif abs(s - 1.0) > weight_sum_tol:
                        bad_weight_sum += 1
        total_tris += mtris
        total_verts += mverts
        mesh_records.append(
            {
                "name": m.get("name", ""),
                "tris": mtris,
                "verts": mverts,
                "isolated_verts": isolated,
                "materials": sorted(mat_indices),
                "has_extra_joints": has_extra_joints,
                "max_influences": 5 if has_extra_joints else max_inf_seen,
                "unweighted_verts": unweighted,
                "bad_weight_sum_verts": bad_weight_sum,
            }
        )

    head_top_y = None
    for rec in node_records:
        if rec["name"].endswith("HeadTop_End"):
            head_top_y = rec["world_pos"][1]
            break

    role_map = _image_role_map(doc)
    decoded_images: dict[int, Any] = {}
    mat_uv_masks: dict[str, tuple[Any, str]] = {}
    for idx, im in enumerate(doc.get("images", [])):
        role, mat_name = role_map.get(idx, ("unknown", ""))
        raw_bytes: bytes | None = None
        if "bufferView" in im:
            bv = doc["bufferViews"][im["bufferView"]]
            off = int(bv.get("byteOffset", 0))
            ln = int(bv["byteLength"])
            raw_bytes = bin_chunk[off : off + ln]
        elif "uri" in im and not str(im["uri"]).startswith("data:"):
            ext_path = path.parent / im["uri"]
            if ext_path.is_file():
                raw_bytes = ext_path.read_bytes()
        if raw_bytes is not None:
            arr = _decode_rgb_array(raw_bytes)
            decoded_images[idx] = arr
            if arr is not None and mat_name and role == "orm":
                orm_mask = (arr[:, :, 1] > 0.02) | (arr[:, :, 2] > 0.02)
                if orm_mask.any():
                    mat_uv_masks[mat_name] = (orm_mask, "orm")

    image_records: list[dict[str, Any]] = []
    for idx, im in enumerate(doc.get("images", [])):
        role, mat_name = role_map.get(idx, ("unknown", ""))
        rec_im: dict[str, Any] = {
            "index": idx,
            "name": im.get("name", ""),
            "mime": im.get("mimeType", ""),
            "role": role,
            "material": mat_name,
        }
        arr = decoded_images.get(idx)
        if arr is not None:
            uv_mask, uv_src = mat_uv_masks.get(mat_name, (None, "self"))
            rec_im.update(_analyze_rgb_array(arr, role, uv_mask=uv_mask, uv_mask_source=uv_src))
        image_records.append(rec_im)

    materials = []
    for mat in doc.get("materials", []):
        pbr = mat.get("pbrMetallicRoughness", {})
        materials.append(
            {
                "name": mat.get("name", ""),
                "has_base_color": "baseColorTexture" in pbr,
                "has_metal_rough": "metallicRoughnessTexture" in pbr,
                "has_occlusion": "occlusionTexture" in mat,
                "has_normal": "normalTexture" in mat,
            }
        )

    ext_lights = bool(doc.get("extensions", {}).get("KHR_lights_punctual", {}).get("lights"))
    bounds_out = (
        {
            "min": [round(x, 4) for x in bmin],
            "max": [round(x, 4) for x in bmax],
            "size": [round(bmax[i] - bmin[i], 4) for i in range(3)],
        }
        if has_bounds
        else None
    )

    return {
        "file": path.resolve().as_posix(),
        "bytes": path.stat().st_size,
        "tris_total": total_tris,
        "verts_total": total_verts,
        "nan_bounds": nan_count,
        "bounds_gltf_y_up": bounds_out,
        "head_top_y_m": round(head_top_y, 4) if head_top_y is not None else None,
        "bone_count": sum(len(s.get("joints", [])) for s in doc.get("skins", [])),
        "animations": [a.get("name", "") for a in doc.get("animations", [])],
        "cameras_count": len(doc.get("cameras", [])),
        "has_lights": ext_lights,
        "nodes": node_records,
        "meshes": mesh_records,
        "materials": materials,
        "images": image_records,
    }
