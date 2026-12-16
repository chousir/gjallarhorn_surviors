"""單件角色部件權重轉移（重組自 pilot_skin.py，移除寫死部位清單，支援每件獨立執行）。

用法：
    blender --background --factory-startup --python tools/blender/skin_transfer.py --
        <part_recipe.json> [--rig <body_head_mixamo.fbx>] [--art-source <dir>]
"""

import hashlib
import json
import pathlib
import sys
from typing import Any

sys.dont_write_bytecode = True

import bpy  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Vector  # noqa: E402
from mathutils.bvhtree import BVHTree  # noqa: E402
from mathutils.interpolate import poly_3d_calc  # noqa: E402
from mathutils.kdtree import KDTree  # noqa: E402

BLENDER_DIR = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(BLENDER_DIR))
sys.path.insert(0, str(BLENDER_DIR.parent / "pipeline"))

import normalize as nm  # noqa: E402
import recipe as pr  # noqa: E402
import secondary_bones as sb  # noqa: E402

K_NEAREST = 8
REGION_TIE = 1.6
SMOOTH_ITER = 3
SMOOTH_FACTOR = 0.5
DEFAULT_RIG_REL = "mixamo/rigged/pro_sword_and_shield_pack/body_head_mixamo.fbx"


def log(msg: str) -> None:
    print(f"[skin_transfer] {msg}", flush=True)


def region_of(bone: str) -> str:
    b = bone.split(":")[-1]
    for side in ("Left", "Right"):
        if b.startswith(side):
            rest = b[len(side) :]
            if rest.startswith(("Arm", "ForeArm", "Hand")):
                return f"arm_{side[0].lower()}"
            if rest.startswith(("UpLeg", "Leg", "Foot", "Toe")):
                return f"leg_{side[0].lower()}"
    return "core"


def world_co(obj: bpy.types.Object) -> np.ndarray:
    mw = obj.matrix_world
    return np.array([(mw @ v.co)[:] for v in obj.data.vertices])


def weights_matrix(obj: bpy.types.Object, bones: list[str]) -> np.ndarray:
    idx = {b: i for i, b in enumerate(bones)}
    names = [g.name for g in obj.vertex_groups]
    w = np.zeros((len(obj.data.vertices), len(bones)), np.float32)
    for v in obj.data.vertices:
        for g in v.groups:
            j = idx.get(names[g.group])
            if j is not None:
                w[v.index, j] = g.weight
    return w


def limit_normalize(w: np.ndarray, k: int) -> np.ndarray:
    top = np.argsort(-w, axis=1)[:, :k]
    out = np.zeros_like(w)
    np.put_along_axis(out, top, np.take_along_axis(w, top, axis=1), axis=1)
    return out / np.maximum(out.sum(1, keepdims=True), 1e-8)


def set_weights(obj: bpy.types.Object, bones: list[str], w: np.ndarray, max_inf: int) -> dict[str, Any]:
    obj.vertex_groups.clear()
    groups = [obj.vertex_groups.new(name=b) for b in bones]
    top = np.argsort(-w, axis=1)[:, :max_inf]
    kept = np.take_along_axis(w, top, axis=1)
    s = kept.sum(1, keepdims=True)
    zero = s[:, 0] <= 1e-8
    kept = np.where(s > 1e-8, kept / np.maximum(s, 1e-8), 0.0)
    for vi in range(len(w)):
        for k in range(max_inf):
            if kept[vi, k] > 1e-4:
                groups[top[vi, k]].add([vi], float(kept[vi, k]), "REPLACE")
    return {
        "verts": len(w),
        "unweighted": int(zero.sum()),
        "max_before_limit": int((w > 1e-4).sum(1).max()) if len(w) else 0,
    }


def limit_existing_weights(obj: bpy.types.Object, bones: list[str], max_inf: int) -> dict[str, Any]:
    """對既有頂點群組再執行一次嚴格 <= max_inf 與正規化（例如疊加裙片骨權重之後）。"""
    w = weights_matrix(obj, bones)
    return set_weights(obj, bones, w, max_inf)


def bone_segments(arm: bpy.types.Object, bones: list[str]) -> tuple[np.ndarray, np.ndarray]:
    mw = arm.matrix_world
    a = np.array([(mw @ arm.data.bones[b].head_local)[:] for b in bones])
    b = np.array([(mw @ arm.data.bones[b].tail_local)[:] for b in bones])
    return a, b


def seg_dist(p: np.ndarray, a: np.ndarray, b: np.ndarray) -> np.ndarray:
    ab = b - a
    t = np.einsum("nmk,mk->nm", p[:, None, :] - a[None], ab) / np.maximum((ab * ab).sum(1), 1e-12)
    t = np.clip(t, 0.0, 1.0)
    q = a[None] + t[..., None] * ab[None]
    return np.linalg.norm(p[:, None, :] - q, axis=2)


def neighbors(me: bpy.types.Mesh) -> list[list[int]]:
    nbr: list[list[int]] = [[] for _ in me.vertices]
    for e in me.edges:
        i, j = e.vertices
        nbr[i].append(j)
        nbr[j].append(i)
    return nbr


def transfer_barycentric(
    dst: bpy.types.Object,
    src_co: np.ndarray,
    src_w: np.ndarray,
    src_polys: list[tuple[int, ...]],
) -> tuple[np.ndarray, float]:
    """以最近三角形重心座標內插權重（頂點完全重合或重減面後的 body_head 皆可平滑無誤轉移）。"""
    bvh = BVHTree.FromPolygons([Vector(p) for p in src_co], src_polys)
    dst_co = world_co(dst)
    out = np.zeros((len(dst_co), src_w.shape[1]), np.float32)
    worst = 0.0
    for vi, p in enumerate(dst_co):
        loc, _, fi, dist = bvh.find_nearest(Vector(p))
        if loc is None:
            continue
        worst = max(worst, float(dist))
        poly = src_polys[fi]
        bary = poly_3d_calc([Vector(src_co[i]) for i in poly], loc)
        out[vi] = (src_w[list(poly)] * np.array(bary, dtype=np.float32)[:, None]).sum(0)
    return out, worst


def transfer_hybrid(
    garment: bpy.types.Object,
    body_co: np.ndarray,
    body_w: np.ndarray,
    bones: list[str],
    seg: tuple[np.ndarray, np.ndarray],
    body_polys: list[tuple[int, ...]],
    near_skin_m: float = 0.02,
    far_skin_m: float = 0.04,
) -> tuple[np.ndarray, np.ndarray]:
    regions = sorted(set(region_of(b) for b in bones))
    dom = np.array([region_of(bones[j]) for j in body_w.argmax(1)])
    trees: dict[str, KDTree] = {}
    for r in regions:
        ids = np.flatnonzero(dom == r)
        if len(ids) == 0:
            continue
        kd = KDTree(len(ids))
        for i in ids:
            kd.insert(body_co[i], int(i))
        kd.balance()
        trees[r] = kd
    used = np.flatnonzero(body_w.max(0) > 0.05)
    seg_regions = np.array([region_of(bones[j]) for j in used])
    g_co = world_co(garment)
    d = seg_dist(g_co, seg[0][used], seg[1][used])
    reg_d = {r: d[:, seg_regions == r].min(1) for r in trees if (seg_regions == r).any()}

    out = np.zeros((len(g_co), len(bones)), np.float32)
    for vi, p in enumerate(g_co):
        d0 = min(rd[vi] for rd in reg_d.values())
        mix = {r: 1.0 / max(rd[vi], 1e-3) ** 4 for r, rd in reg_d.items() if rd[vi] <= d0 * REGION_TIE}
        total = sum(mix.values())
        for r, f in mix.items():
            cand = trees[r].find_n(Vector(p), K_NEAREST)
            ws = np.array([1.0 / (c[2] + 1e-3) ** 2 for c in cand])
            out[vi] += (f / total) * (body_w[[c[1] for c in cand]] * ws[:, None]).sum(0) / ws.sum()

    bvh = BVHTree.FromPolygons([Vector(p) for p in body_co], body_polys)
    near = np.zeros_like(out)
    t = np.ones(len(g_co))
    span = max(far_skin_m - near_skin_m, 1e-4)
    for vi, p in enumerate(g_co):
        loc, _, fi, dist = bvh.find_nearest(Vector(p))
        if loc is None:
            continue
        t[vi] = min(max((dist - near_skin_m) / span, 0.0), 1.0)
        poly = body_polys[fi]
        bary = poly_3d_calc([Vector(body_co[i]) for i in poly], loc)
        near[vi] = (body_w[list(poly)] * np.array(bary, dtype=np.float32)[:, None]).sum(0)
    out = (1.0 - t[:, None]) * near + t[:, None] * out

    nbr = neighbors(garment.data)
    far = t > 0.0
    for _ in range(SMOOTH_ITER):
        avg = np.array([out[n].mean(0) if n else out[i] for i, n in enumerate(nbr)])
        out = np.where(far[:, None], (1.0 - SMOOTH_FACTOR) * out + SMOOTH_FACTOR * avg, out)
    return out, t


def _clean_garment_arm_weights(
    w: np.ndarray,
    bones: list[str],
    slot: str,
    max_hand_weight: float = 0.35,
) -> tuple[np.ndarray, dict[str, Any]]:
    """上衣袖口不承接手指骨權重，並限制手掌權重上限（多餘部分歸回同側前臂），避免握持時袖口隨指節塌陷。"""
    if slot != "top":
        return w, {}
    out = w.copy()
    finger_tokens = ("HandThumb", "HandIndex", "HandMiddle", "HandRing", "HandPinky")
    idx_map = {b.split(":")[-1]: i for i, b in enumerate(bones)}
    finger_moved = 0
    hand_capped = 0
    for side in ("Left", "Right"):
        fa_idx = idx_map.get(f"{side}ForeArm")
        h_idx = idx_map.get(f"{side}Hand")
        if fa_idx is None:
            continue
        f_indices = [
            i
            for i, b in enumerate(bones)
            if b.split(":")[-1].startswith(f"{side}Hand")
            and any(tok in b.split(":")[-1] for tok in finger_tokens)
        ]
        if f_indices:
            f_sum = out[:, f_indices].sum(axis=1)
            finger_moved += int((f_sum > 1e-4).sum())
            out[:, fa_idx] += f_sum
            out[:, f_indices] = 0.0
        if h_idx is not None and 0.0 <= max_hand_weight < 1.0:
            excess = np.maximum(out[:, h_idx] - max_hand_weight, 0.0)
            hand_capped += int((excess > 1e-4).sum())
            out[:, fa_idx] += excess
            out[:, h_idx] -= excess
    s = out.sum(axis=1, keepdims=True)
    out = np.where(s > 1e-8, out / np.maximum(s, 1e-8), out)
    return out, {
        "finger_verts_remapped": finger_moved,
        "hand_verts_capped": hand_capped,
        "max_hand_weight": max_hand_weight,
    }


def attach_to_rig(obj: bpy.types.Object, arm: bpy.types.Object) -> None:
    mw = obj.matrix_world.copy()
    obj.parent = arm
    obj.matrix_world = mw
    for m in [m for m in obj.modifiers if m.type == "ARMATURE"]:
        obj.modifiers.remove(m)
    mod = obj.modifiers.new("armature", "ARMATURE")
    mod.object = arm


def ensure_rig_template(
    shared_dir: pathlib.Path,
    rig_source: pathlib.Path,
    skirt_cfg: dict[str, Any] | None = None,
    hair_cfg: dict[str, Any] | None = None,
    force_rebuild: bool = False,
) -> pathlib.Path:
    """建立共用標準靜止骨架模板（Mixamo 65 骨 + 裙片 3～5 骨 + 選配長髮 2 骨）與參考 Mixamo 身體網格。"""
    tpl_path = shared_dir / "rig_template.blend"
    meta_path = shared_dir / "rig_template.json"
    src_str = rig_source.resolve().as_posix()
    extra_sig = {
        "side_guard": bool((skirt_cfg or {}).get("side_guard", False)),
        "hair_long": bool((hair_cfg or {}).get("enabled", False)),
        "hair_bones": list((hair_cfg or {}).get("bones", list(sb.DEFAULT_HAIR_BONES)))
        if (hair_cfg or {}).get("enabled", False)
        else [],
        "sb_hash": hashlib.sha256(pathlib.Path(sb.__file__).read_bytes()).hexdigest()[:12],
    }
    if tpl_path.is_file() and meta_path.is_file() and not force_rebuild:
        try:
            saved = json.loads(meta_path.read_text(encoding="utf-8"))
            if saved.get("rig_source") == src_str and saved.get("extra_sig") == extra_sig:
                return tpl_path
        except (OSError, ValueError):
            pass

    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=str(rig_source.resolve()))
    arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    mbody = next(o for o in bpy.data.objects if o.type == "MESH")
    arm.name = "rig"
    arm.data.name = "rig"
    mbody.name = "mixamo_body_ref"
    mbody.data.name = "mixamo_body_ref"
    if arm.animation_data:
        arm.animation_data.action = None
    for pb in arm.pose.bones:
        pb.matrix_basis.identity()
    bpy.context.view_layer.update()
    skirt_pivot = sb.ensure_skirt_bones(arm, skirt_cfg)
    hair_bones = sb.ensure_hair_bones(arm, hair_cfg)
    for o in list(bpy.data.objects):
        if o not in (arm, mbody):
            bpy.data.objects.remove(o, do_unlink=True)
    shared_dir.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(tpl_path))
    meta_path.write_text(
        json.dumps(
            {
                "rig_source": src_str,
                "bone_count": len(arm.data.bones),
                "skirt_pivot_cm": skirt_pivot,
                "hair_bones": hair_bones,
                "extra_sig": extra_sig,
            },
            ensure_ascii=False,
            indent=2,
        )
        + "\n",
        encoding="utf-8",
    )
    log(f"已建立共用骨架模板（{len(arm.data.bones)} 骨）→ {tpl_path}")
    return tpl_path


def _attach_hair_hat_shrink(
    hair_obj: bpy.types.Object,
    work_parts_root: pathlib.Path,
    shared_dir: pathlib.Path,
    skin_cfg: dict[str, Any],
) -> dict[str, Any] | None:
    """為髮型網格建立戴帽形變壓縮 Shape Key（hat_shrink），以實際貼合的頭飾與基底身體為參考。"""
    hs_cfg = skin_cfg.get("hat_shrink", {})
    if isinstance(hs_cfg, dict) and not hs_cfg.get("enabled", True):
        return None
    ref_id = hs_cfg.get("ref_headgear") if isinstance(hs_cfg, dict) else None
    hat_blend: pathlib.Path | None = None
    hat_obj_name = ""
    if ref_id:
        cand = work_parts_root / str(ref_id) / "lod" / f"{ref_id}_lod0.blend"
        if cand.is_file():
            hat_blend = cand
            hat_obj_name = f"{ref_id}_lod0"
    if hat_blend is None and work_parts_root.is_dir():
        for hdir in sorted(work_parts_root.glob("headgear_*")):
            cand = hdir / "lod" / f"{hdir.name}_lod0.blend"
            if cand.is_file():
                hat_blend = cand
                hat_obj_name = f"{hdir.name}_lod0"
                break
    if hat_blend is None:
        return None

    hat_obj = nm.append_object(hat_blend, hat_obj_name, "_hat_shrink_ref_hat")
    body_obj = None
    body_skin = shared_dir / "body_head_skinned.blend"
    body_lod = shared_dir / "body_head_lod0.blend"
    if body_skin.is_file():
        body_obj = nm.append_object(body_skin, "body_head", "_hat_shrink_ref_body")
    elif body_lod.is_file():
        body_obj = nm.append_object(body_lod, "body_head_lod0", "_hat_shrink_ref_body")

    margin = float(hs_cfg.get("safety_margin_m", 0.0055)) if isinstance(hs_cfg, dict) else 0.0055
    info = sb.build_hat_shrink_shape_key(
        hair_obj,
        hat_obj,
        body_obj=body_obj,
        key_name="hat_shrink",
        safety_margin_m=margin,
    )
    info["ref_headgear"] = hat_blend.parent.parent.name

    for tmp in (hat_obj, body_obj):
        if tmp is not None:
            me = tmp.data
            bpy.data.objects.remove(tmp, do_unlink=True)
            if me.users == 0:
                bpy.data.meshes.remove(me, do_unlink=True)
    return info


def main() -> int:
    argv = sys.argv[sys.argv.index("--") + 1 :]
    recipe_path = pathlib.Path(argv[0]).resolve()
    art_override = None
    rig_override = None
    extra_bones: dict[str, Any] = {}
    if "--art-source" in argv:
        art_override = argv[argv.index("--art-source") + 1]
    if "--rig" in argv:
        rig_override = argv[argv.index("--rig") + 1]
    if "--extra-bones" in argv:
        raw_eb = argv[argv.index("--extra-bones") + 1]
        if raw_eb:
            extra_bones = json.loads(raw_eb)

    loaded = pr.load_recipe(recipe_path, art_source_override=art_override)
    rec = loaded["recipe"]
    work = pathlib.Path(loaded["meta"]["work_dir"])
    art_source = pathlib.Path(loaded["meta"]["art_source"])
    shared_dir = nm.shared_body_dir(loaded)

    rid = rec["id"]
    slot = rec["slot"]
    skin_cfg = rec.get("skin", {})
    mode = skin_cfg.get("mode", "hybrid_skin_region")
    max_inf = int(skin_cfg.get("max_influences", 4))

    skirt_extra = extra_bones.get("skirt") if isinstance(extra_bones.get("skirt"), dict) else {}
    hair_extra = extra_bones.get("hair_long") if isinstance(extra_bones.get("hair_long"), dict) else {}
    # 若單獨執行 hair_long 部件，自動開啟骨架模板的 hair_long 次級骨
    if mode == "hair_long" and not hair_extra.get("enabled"):
        hair_extra = {
            "enabled": True,
            "bones": skin_cfg.get("secondary_bones", list(sb.DEFAULT_HAIR_BONES)),
            "below_neck_offset_cm": float(skin_cfg.get("long_start_below_neck_m", 0.02)) * 100.0,
        }

    rig_source = pathlib.Path(rig_override) if rig_override else (art_source / DEFAULT_RIG_REL)
    if not rig_source.is_file():
        raise FileNotFoundError(f"找不到 Mixamo 骨架來源：{rig_source}")

    skin_dir = work / "skin"
    skin_dir.mkdir(parents=True, exist_ok=True)
    out_blend = skin_dir / f"{rid}_skinned.blend"
    report_path = skin_dir / f"{rid}_skin_report.json"

    if slot == "body":
        # body 已併入 head 的 body_head_lod0，先確保骨架模板存在並寫入中繼完成檔
        tpl = ensure_rig_template(shared_dir, rig_source, skirt_cfg=skirt_extra, hair_cfg=hair_extra)
        bpy.ops.wm.open_mainfile(filepath=str(tpl))
        bpy.ops.wm.save_as_mainfile(filepath=str(out_blend))
        report_path.write_text(
            json.dumps({"id": rid, "slot": slot, "merged_into": "body_head"}, ensure_ascii=False, indent=2) + "\n",
            encoding="utf-8",
        )
        log(f"{rid}（併入 body_head）骨架模板已就緒")
        return 0

    tpl = ensure_rig_template(shared_dir, rig_source, skirt_cfg=skirt_extra, hair_cfg=hair_extra)
    bpy.ops.wm.open_mainfile(filepath=str(tpl))
    arm = bpy.data.objects["rig"]
    mbody = bpy.data.objects["mixamo_body_ref"]
    bones = [b.name for b in arm.data.bones]
    body_co = world_co(mbody)
    body_w = limit_normalize(weights_matrix(mbody, bones), max_inf)
    body_polys = [p.vertices[:] for p in mbody.data.polygons]

    report: dict[str, Any] = {"id": rid, "slot": slot, "mode": mode, "bone_count": len(bones)}

    if slot == "head" or mode == "mixamo_direct":
        mesh_obj = nm.append_object(shared_dir / "body_head_lod0.blend", "body_head_lod0", "body_head")
        mesh_obj.data.name = "body_head"
        w, worst = transfer_barycentric(mesh_obj, body_co, body_w, body_polys)
        st = set_weights(mesh_obj, bones, w, max_inf)
        st["position_match_max_mm"] = round(worst * 1000.0, 3)
        # 權重精準對齊後，再將髮際線以內頭皮沿反法線內縮 3.5 mm（2～4 mm）並平滑衰減邊界，消除無帽露頭皮
        recess_cfg = skin_cfg.get("scalp_recess", {})
        if not isinstance(recess_cfg, dict) or recess_cfg.get("enabled", True):
            report["scalp_recess"] = sb.recess_scalp_under_hairline(
                mesh_obj,
                depth_m=float(recess_cfg.get("depth_m", 0.0040)) if isinstance(recess_cfg, dict) else 0.0040,
                smooth_rings=int(recess_cfg.get("smooth_rings", 4)) if isinstance(recess_cfg, dict) else 4,
            )
        attach_to_rig(mesh_obj, arm)
        report["weights"] = st
        bpy.data.objects.remove(mbody, do_unlink=True)
        nm.pack_all_images()
        bpy.ops.wm.save_as_mainfile(filepath=str(shared_dir / "body_head_skinned.blend"))
        bpy.ops.wm.save_as_mainfile(filepath=str(out_blend))
        log(f"body_head 權重轉移完成：{st} scalp_recess={report.get('scalp_recess')}")

    elif mode == "rigid":
        mesh_obj = nm.append_object(work / "lod" / f"{rid}_lod0.blend", f"{rid}_lod0", rid)
        mesh_obj.data.name = rid
        rigid_bone = str(skin_cfg.get("rigid_bone", "mixamorig:Head"))
        w = np.zeros((len(mesh_obj.data.vertices), len(bones)), np.float32)
        w[:, bones.index(rigid_bone)] = 1.0
        st = set_weights(mesh_obj, bones, w, max_inf)
        st["rigid_bone"] = rigid_bone
        if slot == "hair":
            hat_info = _attach_hair_hat_shrink(mesh_obj, work.parent, shared_dir, skin_cfg)
            if hat_info:
                report["hat_shrink"] = hat_info
        attach_to_rig(mesh_obj, arm)
        report["weights"] = st
        bpy.data.objects.remove(mbody, do_unlink=True)
        nm.pack_all_images()
        bpy.ops.wm.save_as_mainfile(filepath=str(out_blend))
        log(f"{rid} 剛體綁定 {rigid_bone} 完成：{st} hat_shrink={report.get('hat_shrink')}")

    elif mode == "hair_long":
        mesh_obj = nm.append_object(work / "lod" / f"{rid}_lod0.blend", f"{rid}_lod0", rid)
        mesh_obj.data.name = rid
        st = sb.weight_long_hair(arm, mesh_obj, skin_cfg, max_inf=max_inf)
        hat_info = _attach_hair_hat_shrink(mesh_obj, work.parent, shared_dir, skin_cfg)
        if hat_info:
            report["hat_shrink"] = hat_info
        attach_to_rig(mesh_obj, arm)
        report["weights"] = st
        bpy.data.objects.remove(mbody, do_unlink=True)
        nm.pack_all_images()
        bpy.ops.wm.save_as_mainfile(filepath=str(out_blend))
        log(f"{rid} 長髮次級骨綁定完成：{st} hat_shrink={report.get('hat_shrink')}")

    else:
        mesh_obj = nm.append_object(work / "lod" / f"{rid}_lod0.blend", f"{rid}_lod0", rid)
        mesh_obj.data.name = rid
        seg = bone_segments(arm, bones)
        near_m = float(skin_cfg.get("near_skin_m", 0.02))
        far_m = float(skin_cfg.get("far_skin_m", 0.04))
        w, t = transfer_hybrid(mesh_obj, body_co, body_w, bones, seg, body_polys, near_m, far_m)
        if slot == "top" and not skin_cfg.get("allow_fingers", False):
            max_hw = float(skin_cfg.get("max_hand_weight", 0.35))
            w, arm_clean = _clean_garment_arm_weights(w, bones, slot, max_hand_weight=max_hw)
            report["arm_weight_cleanup"] = arm_clean
        st = set_weights(mesh_obj, bones, w, max_inf)
        st["near_skin_pct"] = round(float((t == 0.0).mean() * 100.0), 1)
        st["far_pct"] = round(float((t == 1.0).mean() * 100.0), 1)
        attach_to_rig(mesh_obj, arm)

        # 依配方決定是否參與裙片骨（褲類／鞋子設為 false，嚴格不吃裙片骨權重）
        if skin_cfg.get("skirt_participate"):
            body_ref = nm.append_object(shared_dir / "body_head_lod0.blend", "body_head_lod0", "body_tmp")
            part_skirt_cfg = skin_cfg.get("skirt") if isinstance(skin_cfg.get("skirt"), dict) else {}
            merged_skirt_cfg = {**skirt_extra, **part_skirt_cfg} if (skirt_extra or part_skirt_cfg) else None
            skirt_info, _ = sb.weight_skirt(arm, mesh_obj, body_ref, apply=True, skirt_cfg=merged_skirt_cfg)
            bpy.data.objects.remove(body_ref, do_unlink=True)
            st.update(limit_existing_weights(mesh_obj, bones, max_inf))
            report["skirt"] = skirt_info

        report["weights"] = st
        bpy.data.objects.remove(mbody, do_unlink=True)
        nm.pack_all_images()
        bpy.ops.wm.save_as_mainfile(filepath=str(out_blend))
        log(f"{rid} 混合權重轉移完成：{st}")

    report_path.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main())
