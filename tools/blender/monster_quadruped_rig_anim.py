"""四足怪物（犬／狼／獵犬等）自動綁骨、解剖防污染蒙皮與生物力學 4 動作產生器。

用法：
    blender --background --factory-startup --python tools/blender/monster_quadruped_rig_anim.py -- <recipes/monsters/mob_xxx.json> [--art-source <dir>]

設計原則：
1. 零額外 AI 綁骨積分：依正規化四足網格（正面 -Y、左 +X、右 -X、上 +Z、腳底 Z=0）自動量測
   四肢關節、脊椎、頭頸與尾巴地標，建立對稱 25 骨犬科骨架（scale=1.0）。
2. 所有關節旋轉皆由世界軸四元數經靜止姿相似變換轉入骨頭局部空間，對 Bone Roll 完全不變。
3. 僅產出一般小怪 4 支動作（idle／move／attack／death，嚴禁 hit），並強制執行循環無縫、
   腳底貼地與死亡末幀貼地（±0.02m），輸出格式與 bake_vat.py、check_monster.py 完全相容。
"""

import json
import math
import pathlib
import sys
import time
from typing import Any

sys.dont_write_bytecode = True

import bpy  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Quaternion, Vector  # noqa: E402
from mathutils.bvhtree import BVHTree  # noqa: E402
from mathutils.interpolate import poly_3d_calc  # noqa: E402
from mathutils.kdtree import KDTree  # noqa: E402

BLENDER_DIR = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(BLENDER_DIR))
sys.path.insert(0, str(BLENDER_DIR.parent / "pipeline"))

import normalize as nm  # noqa: E402
import pilot_skin as psk  # noqa: E402
import recipe as pr  # noqa: E402
import review_render as rr  # noqa: E402

ROOT_BONE = "Pelvis"
FORBIDDEN_CLIPS = {"hit", "hit_react", "hurt"}


def log(msg: str) -> None:
    print(f"[monster_quadruped {time.strftime('%H:%M:%S')}] {msg}", flush=True)


def _select_only(objs: list[bpy.types.Object], active: bpy.types.Object) -> None:
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.hide_viewport = False
        o.hide_render = False
        o.hide_set(False)
        o.select_set(True)
    bpy.context.view_layer.objects.active = active


def _kmeans_1d_two(vals: np.ndarray, fb_lo: float, fb_hi: float) -> tuple[float, float]:
    """一維 2-means 分群，穩定切開前肢與後肢的 Y 座標叢集。"""
    if len(vals) < 6:
        return fb_lo, fb_hi
    c0 = float(np.percentile(vals, 15))
    c1 = float(np.percentile(vals, 85))
    if abs(c1 - c0) < 1e-3:
        return fb_lo, fb_hi
    for _ in range(12):
        mid = 0.5 * (c0 + c1)
        g0 = vals[vals <= mid]
        g1 = vals[vals > mid]
        if len(g0) == 0 or len(g1) == 0:
            break
        c0 = float(g0.mean())
        c1 = float(g1.mean())
    return (min(c0, c1), max(c0, c1))


def _band_median(v: np.ndarray, mask: np.ndarray, fallback: np.ndarray) -> np.ndarray:
    pts = v[mask]
    if len(pts) < 4:
        return fallback.copy()
    return np.median(pts, axis=0)


def _ensure_min_len(head: np.ndarray, tail: np.ndarray, fallback_dir: np.ndarray, min_len: float) -> np.ndarray:
    d = tail - head
    ln = float(np.linalg.norm(d))
    if ln < min_len:
        n = fallback_dir / max(float(np.linalg.norm(fallback_dir)), 1e-6)
        return head + n * min_len
    return tail


def _extract_quadruped_landmarks(obj: bpy.types.Object, height_m: float) -> dict[str, Any]:
    """從正規化四足網格（正面 -Y、左 +X、右 -X、腳底 Z=0）自動量測身體、四肢與尾巴關節地標。"""
    v = nm.verts(obj)
    H = max(height_m, 0.2)
    y_min, y_max = float(v[:, 1].min()), float(v[:, 1].max())
    body_len = max(y_max - y_min, H * 0.8)

    # 1. 偵測四足腳掌前後分群（排除靠近中軸的低垂尾巴）
    paws_raw = v[v[:, 2] <= 0.16 * H]
    paws_lat = paws_raw[np.abs(paws_raw[:, 0]) > 0.025 * H]
    paws = paws_lat if len(paws_lat) >= 12 else paws_raw
    y_fpaw, y_rpaw = _kmeans_1d_two(paws[:, 1], y_min + 0.30 * body_len, y_max - 0.30 * body_len)
    leg_span = max(y_rpaw - y_fpaw, 0.35 * H)
    y_mid_legs = 0.5 * (y_fpaw + y_rpaw)

    # 2. 從前後腳之間的空檔量測腹底（z_belly）與脊背（z_back）
    mid_lo = y_fpaw + 0.22 * leg_span
    mid_hi = y_rpaw - 0.22 * leg_span
    mid_torso = v[(v[:, 1] >= mid_lo) & (v[:, 1] <= mid_hi)]
    if len(mid_torso) >= 12:
        z_belly = float(np.percentile(mid_torso[:, 2], 5))
        z_back = float(np.percentile(mid_torso[:, 2], 95))
    else:
        z_belly = 0.42 * H
        z_back = 0.78 * H
    z_belly = min(max(z_belly, 0.28 * H), 0.58 * H)
    z_back = min(max(z_back, z_belly + 0.18 * H), 0.94 * H)
    torso_depth = max(z_back - z_belly, 0.16 * H)
    z_spine = z_belly + 0.58 * torso_depth

    lm: dict[str, np.ndarray] = {}

    # 3. 四肢關節量測（左 +X、右 -X）
    rear_y_cap = y_rpaw + 0.28 * leg_span
    for side, s in (("L", 1.0), ("R", -1.0)):
        side_m = (s * v[:, 0]) > 0.015 * H
        f_quad = side_m & (v[:, 1] < y_mid_legs)
        r_quad = side_m & (v[:, 1] >= y_mid_legs) & (v[:, 1] <= rear_y_cap)

        # 前肢（肩胛 -> 肩球 -> 肘 -> 腕 -> 掌尖）
        fp_pts = v[f_quad & (v[:, 2] <= 0.09 * H)]
        if len(fp_pts) >= 4:
            fx_paw = float(np.median(fp_pts[:, 0]))
            fy_wrist_p = float(np.percentile(fp_pts[:, 1], 65))
            fy_toe = float(np.percentile(fp_pts[:, 1], 8))
        else:
            fx_paw = s * 0.14 * H
            fy_wrist_p = y_fpaw
            fy_toe = y_fpaw - 0.08 * H

        z_fwrist = 0.26 * z_belly
        z_felbow = 0.90 * z_belly
        z_fsh = z_belly + 0.34 * torso_depth
        z_fscap = z_belly + 0.74 * torso_depth

        fwrist_m = _band_median(
            v,
            f_quad & (np.abs(v[:, 2] - z_fwrist) <= 0.06 * H),
            np.array([fx_paw, fy_wrist_p, z_fwrist]),
        )
        felbow_m = _band_median(
            v,
            f_quad & (np.abs(v[:, 2] - z_felbow) <= 0.07 * H),
            np.array([fx_paw, fy_wrist_p + 0.05 * H, z_felbow]),
        )
        fsh_y = min(float(felbow_m[1]) - 0.04 * H, y_fpaw + 0.02 * H)
        fsh_x = s * max(abs(float(felbow_m[0])) * 0.90, 0.07 * H)

        lm[f"FrontScap_{side}"] = np.array([s * max(abs(fsh_x) * 0.45, 0.03 * H), fsh_y + 0.09 * leg_span, z_fscap])
        lm[f"FrontSh_{side}"] = np.array([fsh_x, fsh_y, z_fsh])
        lm[f"FrontElbow_{side}"] = np.array([float(felbow_m[0]), float(felbow_m[1]), z_felbow])
        lm[f"FrontWrist_{side}"] = np.array([float(fwrist_m[0]), float(fwrist_m[1]), z_fwrist])
        lm[f"FrontPaw_{side}"] = np.array([fx_paw, fy_wrist_p, 0.055 * H])
        lm[f"FrontToe_{side}"] = np.array([fx_paw, min(fy_toe, fy_wrist_p - 0.05 * H), 0.015 * H])

        # 後肢（髖 -> 膝/前屈 -> 跗關節/後凸 -> 腳掌 -> 趾尖）
        rp_pts = v[r_quad & (v[:, 2] <= 0.09 * H)]
        if len(rp_pts) >= 4:
            rx_paw = float(np.median(rp_pts[:, 0]))
            ry_pad = float(np.percentile(rp_pts[:, 1], 65))
            ry_toe = float(np.percentile(rp_pts[:, 1], 8))
        else:
            rx_paw = s * 0.14 * H
            ry_pad = y_rpaw
            ry_toe = y_rpaw - 0.08 * H

        z_rhock = 0.46 * z_belly
        z_rstifle = 0.95 * z_belly
        z_rhip = z_spine - 0.03 * H

        rhock_m = _band_median(
            v,
            r_quad & (np.abs(v[:, 2] - z_rhock) <= 0.07 * H),
            np.array([rx_paw, ry_pad + 0.06 * H, z_rhock]),
        )
        rstifle_m = _band_median(
            v,
            r_quad & (np.abs(v[:, 2] - z_rstifle) <= 0.08 * H),
            np.array([rx_paw, ry_pad - 0.06 * H, z_rstifle]),
        )
        rhock_y = max(float(rhock_m[1]), ry_pad + 0.02 * H)
        rstifle_y = min(float(rstifle_m[1]), rhock_y - 0.04 * H)
        rhip_x = s * max(abs(float(rstifle_m[0])) * 0.85, 0.065 * H)
        rhip_y = max(ry_pad - 0.02 * H, rstifle_y + 0.05 * H)

        lm[f"BackHip_{side}"] = np.array([rhip_x, rhip_y, z_rhip])
        lm[f"BackStifle_{side}"] = np.array([float(rstifle_m[0]), rstifle_y, z_rstifle])
        lm[f"BackHock_{side}"] = np.array([float(rhock_m[0]), rhock_y, z_rhock])
        lm[f"BackPaw_{side}"] = np.array([rx_paw, ry_pad, 0.055 * H])
        lm[f"BackToe_{side}"] = np.array([rx_paw, min(ry_toe, ry_pad - 0.05 * H), 0.015 * H])

    # 左右嚴格對稱化
    sym_prefixes = (
        "FrontScap",
        "FrontSh",
        "FrontElbow",
        "FrontWrist",
        "FrontPaw",
        "FrontToe",
        "BackHip",
        "BackStifle",
        "BackHock",
        "BackPaw",
        "BackToe",
    )
    for pref in sym_prefixes:
        pl = lm[f"{pref}_L"]
        pr_pt = lm[f"{pref}_R"]
        ax = 0.5 * (abs(float(pl[0])) + abs(float(pr_pt[0])))
        ay = 0.5 * (float(pl[1]) + float(pr_pt[1]))
        az = 0.5 * (float(pl[2]) + float(pr_pt[2]))
        lm[f"{pref}_L"] = np.array([ax, ay, az])
        lm[f"{pref}_R"] = np.array([-ax, ay, az])

    # 4. 脊椎、胸口、頸部與頭部中軸線
    y_pelvis = float(lm["BackHip_L"][1])
    y_chest = float(lm["FrontSh_L"][1])
    if y_pelvis - y_chest < 0.25 * H:
        y_mid = 0.5 * (y_pelvis + y_chest)
        y_chest = y_mid - 0.16 * H
        y_pelvis = y_mid + 0.16 * H

    spine_span = y_pelvis - y_chest
    z_chest = z_spine + 0.03 * H
    lm["Pelvis"] = np.array([0.0, y_pelvis, z_spine])
    lm["Spine0"] = np.array([0.0, y_pelvis - 0.30 * spine_span, z_spine + 0.01 * H])
    lm["Spine1"] = np.array([0.0, y_pelvis - 0.65 * spine_span, z_spine + 0.02 * H])
    lm["Chest"] = np.array([0.0, y_chest, z_chest])

    # 頸部與頭顱／吻端（避開尖耳拉高頭骨高度，採吻端中位 Z）
    head_pts = v[v[:, 1] < y_chest - 0.04 * spine_span]
    if len(head_pts) >= 10:
        y_nose = float(np.percentile(head_pts[:, 1], 1))
        y_neck = y_chest - 0.06 * spine_span
        y_skull = y_neck + 0.48 * (y_nose - y_neck)
        neck_band = head_pts[np.abs(head_pts[:, 1] - y_neck) <= 0.09 * H]
        skull_band = head_pts[np.abs(head_pts[:, 1] - y_skull) <= 0.10 * H]
        nose_band = head_pts[head_pts[:, 1] <= y_nose + 0.10 * H]
        z_neck = float(np.median(neck_band[:, 2])) if len(neck_band) >= 4 else (z_chest + 0.08 * H)
        z_skull = float(np.percentile(skull_band[:, 2], 55)) if len(skull_band) >= 4 else (0.82 * H)
        z_nose = float(np.median(nose_band[:, 2])) if len(nose_band) >= 4 else (z_skull - 0.05 * H)
    else:
        y_neck = y_chest - 0.12 * H
        y_skull = y_chest - 0.28 * H
        y_nose = y_chest - 0.45 * H
        z_neck = z_chest + 0.08 * H
        z_skull = 0.82 * H
        z_nose = 0.77 * H

    lm["Neck0"] = np.array([0.0, y_neck, min(max(z_neck, z_chest), 0.90 * H)])
    lm["Head"] = np.array([0.0, y_skull, min(max(z_skull, z_chest + 0.04 * H), 0.92 * H)])
    lm["Nose"] = np.array([0.0, min(y_nose, y_skull - 0.08 * H), min(max(z_nose, z_belly + 0.05 * H), 0.90 * H)])

    # 5. 尾巴 3 段（自臀後實測實際尾椎曲線；短尾生物自動退化為短段）
    y_rump = y_pelvis + 0.12 * spine_span
    tail_pts = v[(v[:, 1] > y_rump) & (v[:, 2] > 0.18 * H) & (np.abs(v[:, 0]) < 0.22 * H)]
    if len(tail_pts) >= 12 and (float(tail_pts[:, 1].max()) - y_rump) > 0.14 * H:
        y_tail_end = float(np.percentile(tail_pts[:, 1], 99))
        tail_ys = [y_rump + f * (y_tail_end - y_rump) for f in (0.0, 0.34, 0.68, 1.0)]
        tail_zs: list[float] = []
        for idx, ty in enumerate(tail_ys):
            band = tail_pts[np.abs(tail_pts[:, 1] - ty) <= 0.08 * H]
            if len(band) >= 3:
                tail_zs.append(float(np.median(band[:, 2])))
            else:
                tail_zs.append(z_spine - 0.03 * idx * H)
        has_tail = True
    else:
        tail_ys = [y_rump + 0.07 * idx * H for idx in range(4)]
        tail_zs = [z_spine - 0.02 * idx * H for idx in range(4)]
        has_tail = False

    lm["Tail0"] = np.array([0.0, tail_ys[0], tail_zs[0]])
    lm["Tail1"] = np.array([0.0, tail_ys[1], tail_zs[1]])
    lm["Tail2"] = np.array([0.0, tail_ys[2], tail_zs[2]])
    lm["TailTip"] = np.array([0.0, tail_ys[3], tail_zs[3]])

    return {
        "points": lm,
        "meta": {
            "height_m": round(H, 4),
            "y_fpaw": round(y_fpaw, 4),
            "y_rpaw": round(y_rpaw, 4),
            "y_mid_legs": round(y_mid_legs, 4),
            "y_rump": round(y_rump, 4),
            "y_chest": round(y_chest, 4),
            "y_neck": round(float(lm["Neck0"][1]), 4),
            "z_belly": round(z_belly, 4),
            "z_back": round(z_back, 4),
            "has_tail": has_tail,
        },
    }


def build_quadruped_armature(lm_bundle: dict[str, Any]) -> bpy.types.Object:
    """依地標建立對稱 25 骨犬科骨架（scale=(1,1,1)，所有骨皆開啟 deform）。"""
    pts: dict[str, np.ndarray] = lm_bundle["points"]
    H = float(lm_bundle["meta"]["height_m"])
    min_b = 0.025 * H

    arm_data = bpy.data.armatures.new("rig")
    arm_obj = bpy.data.objects.new("rig", arm_data)
    bpy.context.scene.collection.objects.link(arm_obj)
    arm_obj.location = (0.0, 0.0, 0.0)
    arm_obj.rotation_euler = (0.0, 0.0, 0.0)
    arm_obj.scale = (1.0, 1.0, 1.0)

    _select_only([arm_obj], arm_obj)
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm_data.edit_bones

    # (bone_name, parent_name, head_key, tail_key, fallback_dir)
    specs: list[tuple[str, str | None, str, str, tuple[float, float, float]]] = [
        ("Pelvis", None, "Pelvis", "Spine0", (0.0, -1.0, 0.0)),
        ("Spine0", "Pelvis", "Spine0", "Spine1", (0.0, -1.0, 0.0)),
        ("Spine1", "Spine0", "Spine1", "Chest", (0.0, -1.0, 0.0)),
        ("Chest", "Spine1", "Chest", "Neck0", (0.0, -1.0, 0.2)),
        ("Neck0", "Chest", "Neck0", "Head", (0.0, -1.0, 0.3)),
        ("Head", "Neck0", "Head", "Nose", (0.0, -1.0, -0.1)),
        ("Tail0", "Pelvis", "Tail0", "Tail1", (0.0, 1.0, -0.1)),
        ("Tail1", "Tail0", "Tail1", "Tail2", (0.0, 1.0, -0.1)),
        ("Tail2", "Tail1", "Tail2", "TailTip", (0.0, 1.0, -0.1)),
    ]
    for side in ("L", "R"):
        specs.extend(
            [
                (f"FrontShoulder_{side}", "Chest", f"FrontScap_{side}", f"FrontSh_{side}", (0.0, -0.3, -1.0)),
                (f"FrontUpper_{side}", f"FrontShoulder_{side}", f"FrontSh_{side}", f"FrontElbow_{side}", (0.0, 0.2, -1.0)),
                (f"FrontLower_{side}", f"FrontUpper_{side}", f"FrontElbow_{side}", f"FrontPaw_{side}", (0.0, 0.0, -1.0)),
                (f"FrontPaw_{side}", f"FrontLower_{side}", f"FrontPaw_{side}", f"FrontToe_{side}", (0.0, -1.0, -0.2)),
                (f"BackThigh_{side}", "Pelvis", f"BackHip_{side}", f"BackStifle_{side}", (0.0, -0.2, -1.0)),
                (f"BackShin_{side}", f"BackThigh_{side}", f"BackStifle_{side}", f"BackHock_{side}", (0.0, 0.3, -1.0)),
                (f"BackHock_{side}", f"BackShin_{side}", f"BackHock_{side}", f"BackPaw_{side}", (0.0, -0.1, -1.0)),
                (f"BackPaw_{side}", f"BackHock_{side}", f"BackPaw_{side}", f"BackToe_{side}", (0.0, -1.0, -0.2)),
            ]
        )

    connected_children = {
        "Spine0",
        "Spine1",
        "Chest",
        "Neck0",
        "Head",
        "Tail1",
        "Tail2",
        "FrontUpper_L",
        "FrontLower_L",
        "FrontPaw_L",
        "FrontUpper_R",
        "FrontLower_R",
        "FrontPaw_R",
        "BackShin_L",
        "BackHock_L",
        "BackPaw_L",
        "BackShin_R",
        "BackHock_R",
        "BackPaw_R",
    }

    created: dict[str, bpy.types.EditBone] = {}
    for bname, pname, hk, tk, fb in specs:
        b = eb.new(bname)
        h_pt = pts[hk]
        t_pt = _ensure_min_len(h_pt, pts[tk], np.array(fb, dtype=np.float64), min_b)
        b.head = Vector(h_pt.tolist())
        b.tail = Vector(t_pt.tolist())
        b.use_deform = True
        if pname is not None:
            b.parent = created[pname]
            b.use_connect = bname in connected_children
        else:
            b.use_connect = False
        created[bname] = b

    bpy.ops.armature.select_all(action="SELECT")
    bpy.ops.armature.calculate_roll(type="GLOBAL_POS_X")
    bpy.ops.object.mode_set(mode="OBJECT")
    # 強制鎖定所有骨骼 ik_stretch=0.0，杜絕任何骨長拉伸
    for pb in arm_obj.pose.bones:
        pb.ik_stretch = 0.0
    return arm_obj


def _clean_and_enforce_quadruped_weights(
    mesh_obj: bpy.types.Object,
    arm: bpy.types.Object,
    lm_meta: dict[str, Any],
    max_inf: int = 4,
    min_w: float = 0.01,
    smooth_iter: int = 2,
) -> dict[str, Any]:
    """對四足蒙皮權重執行四肢象限防跨染、頭尾隔離、平滑、Limit Total 4、Clean 0.01 與 Normalize 1.0。"""
    bones = [b.name for b in arm.data.bones]
    w = psk.weights_matrix(mesh_obj, bones)
    co = psk.world_co(mesh_obj)
    n_verts = len(co)

    H = float(lm_meta["height_m"])
    y_mid = float(lm_meta["y_mid_legs"])
    y_rump = float(lm_meta["y_rump"])
    y_chest = float(lm_meta["y_chest"])
    y_neck = float(lm_meta["y_neck"])
    z_belly = float(lm_meta["z_belly"])

    def _idx(prefixes: tuple[str, ...]) -> list[int]:
        return [i for i, b in enumerate(bones) if any(b.startswith(p) for p in prefixes)]

    fl_idx = _idx(("FrontShoulder_L", "FrontUpper_L", "FrontLower_L", "FrontPaw_L"))
    fr_idx = _idx(("FrontShoulder_R", "FrontUpper_R", "FrontLower_R", "FrontPaw_R"))
    bl_idx = _idx(("BackThigh_L", "BackShin_L", "BackHock_L", "BackPaw_L"))
    br_idx = _idx(("BackThigh_R", "BackShin_R", "BackHock_R", "BackPaw_R"))
    low_leg_idx = _idx(("FrontLower_", "FrontPaw_", "BackShin_", "BackHock_", "BackPaw_"))
    tail_idx = _idx(("Tail",))
    head_idx = _idx(("Neck0", "Head"))
    spine_idx = _idx(("Pelvis", "Spine", "Chest"))

    # 1. 腹底下方四肢嚴格按四象限防跨肢互染
    below_belly = co[:, 2] < z_belly * 0.92
    q_fl = below_belly & (co[:, 1] < y_mid) & (co[:, 0] > 0.012 * H)
    q_fr = below_belly & (co[:, 1] < y_mid) & (co[:, 0] < -0.012 * H)
    q_bl = below_belly & (co[:, 1] >= y_mid) & (co[:, 0] > 0.012 * H)
    q_br = below_belly & (co[:, 1] >= y_mid) & (co[:, 0] < -0.012 * H)

    def _zero(mask: np.ndarray, cols: list[int]) -> None:
        if cols and mask.any():
            w[np.ix_(mask, cols)] = 0.0

    _zero(q_fl, fr_idx + bl_idx + br_idx + tail_idx + head_idx)
    _zero(q_fr, fl_idx + bl_idx + br_idx + tail_idx + head_idx)
    _zero(q_bl, fl_idx + fr_idx + br_idx + head_idx)
    _zero(q_br, fl_idx + fr_idx + bl_idx + head_idx)

    # 左右嚴禁跨中線污染對側肢體
    _zero(co[:, 0] < -0.02 * H, fl_idx + bl_idx)
    _zero(co[:, 0] > 0.02 * H, fr_idx + br_idx)

    # 中段軀幹排除下肢骨與尾尖頭骨
    mid_span = max(y_rump - y_chest, 0.25 * H)
    mid_body = (co[:, 2] >= z_belly * 0.92) & (co[:, 1] > y_chest + 0.16 * mid_span) & (co[:, 1] < y_rump - 0.16 * mid_span)
    _zero(mid_body, low_leg_idx + _idx(("Tail1", "Tail2", "Head")))

    # 尾巴與頭部隔離
    tail_zone = co[:, 1] > y_rump + 0.06 * H
    _zero(tail_zone, fl_idx + fr_idx + head_idx + _idx(("Spine", "Chest", "BackShin_", "BackHock_", "BackPaw_")))
    head_zone = co[:, 1] < y_neck - 0.06 * H
    _zero(head_zone, bl_idx + br_idx + tail_idx + spine_idx + _idx(("FrontLower_", "FrontPaw_")))

    # 2. 回填任何無權重頂點（先找最近已綁頂點，最後備援最近骨段）
    sums = w.sum(axis=1)
    missing = np.flatnonzero(sums <= 1e-6)
    repaired_unweighted = len(missing)
    if repaired_unweighted > 0:
        valid = np.flatnonzero(sums > 1e-6)
        if len(valid) >= 6:
            kd = KDTree(len(valid))
            for vi in valid:
                kd.insert(Vector(co[vi].tolist()), int(vi))
            kd.balance()
            for vi in missing:
                cands = kd.find_n(Vector(co[vi].tolist()), 6)
                ws = np.array([1.0 / (c[2] + 1e-3) ** 2 for c in cands], dtype=np.float32)
                w[vi] = (w[[c[1] for c in cands]] * ws[:, None]).sum(0) / ws.sum()
        else:
            seg_a, seg_b = psk.bone_segments(arm, bones)
            d = psk.seg_dist(co[missing], seg_a, seg_b)
            nearest_b = d.argmin(axis=1)
            for k, vi in enumerate(missing):
                w[vi, nearest_b[k]] = 1.0

    # 3. 正規化與鄰域微平滑
    w /= np.maximum(w.sum(axis=1, keepdims=True), 1e-8)
    nbr = psk.neighbors(mesh_obj.data)
    for _ in range(smooth_iter):
        avg = np.array([w[n].mean(0) if n else w[i] for i, n in enumerate(nbr)], dtype=np.float32)
        w = 0.74 * w + 0.26 * avg

    # 4. 嚴格執行 Limit Total (4) -> Clean (<0.01) -> Normalize All (1.0)
    top = np.argsort(-w, axis=1)[:, :max_inf]
    kept = np.take_along_axis(w, top, axis=1)
    kept = np.where(kept >= min_w, kept, 0.0)
    zero_row = kept.sum(axis=1) <= 1e-8
    if zero_row.any():
        kept[zero_row, 0] = 1.0
    kept /= kept.sum(axis=1, keepdims=True)

    mesh_obj.vertex_groups.clear()
    groups = [mesh_obj.vertex_groups.new(name=b) for b in bones]
    for vi in range(n_verts):
        for k in range(max_inf):
            val = float(kept[vi, k])
            if val >= min_w:
                groups[int(top[vi, k])].add([vi], val, "REPLACE")

    w_chk = psk.weights_matrix(mesh_obj, bones)
    row_sums = w_chk.sum(axis=1)
    nz = w_chk > 1e-6
    inf_counts = nz.sum(axis=1)
    min_nz = float(w_chk[nz].min()) if nz.any() else 0.0
    return {
        "verts": n_verts,
        "repaired_unweighted": repaired_unweighted,
        "unweighted_after": int((row_sums <= 1e-4).sum()),
        "max_influences_after": int(inf_counts.max()),
        "min_nonzero_weight": round(min_nz, 4),
        "max_sum_err": round(float(np.abs(row_sums - 1.0).max()), 6),
    }


def skin_quadruped_lod0_and_horde(
    arm: bpy.types.Object,
    lod0: bpy.types.Object,
    horde: bpy.types.Object,
    lm_meta: dict[str, Any],
    max_inf: int,
    min_w: float,
) -> dict[str, Any]:
    """對 LOD0 執行熱權重與四足解剖防污染清理，並以最近三角面重心內插轉移至 Horde。"""
    _select_only([lod0, arm], arm)
    try:
        bpy.ops.object.parent_set(type="ARMATURE_AUTO")
        heat_ok = True
    except RuntimeError as exc:
        log(f"ARMATURE_AUTO 失敗（改用距離權重備援）：{exc}")
        psk.attach(lod0, arm)
        heat_ok = False

    lod0_stats = _clean_and_enforce_quadruped_weights(lod0, arm, lm_meta, max_inf=max_inf, min_w=min_w, smooth_iter=2)

    bones = [b.name for b in arm.data.bones]
    src_co = psk.world_co(lod0)
    src_w = psk.weights_matrix(lod0, bones)
    src_polys = [list(p.vertices) for p in lod0.data.polygons]
    bvh = BVHTree.FromPolygons([Vector(p.tolist()) for p in src_co], src_polys)
    dst_co = psk.world_co(horde)
    dst_w = np.zeros((len(dst_co), len(bones)), dtype=np.float32)
    for vi, p in enumerate(dst_co):
        loc, _, fi, _ = bvh.find_nearest(Vector(p.tolist()))
        if loc is None:
            continue
        poly = src_polys[fi]
        bary = poly_3d_calc([Vector(src_co[idx].tolist()) for idx in poly], loc)
        dst_w[vi] = (src_w[poly] * np.array(bary, dtype=np.float32)[:, None]).sum(0)

    psk.attach(horde, arm)
    psk.set_weights(horde, bones, dst_w, max_inf)
    horde_stats = _clean_and_enforce_quadruped_weights(horde, arm, lm_meta, max_inf=max_inf, min_w=min_w, smooth_iter=1)
    return {"heat_ok": heat_ok, "lod0": lod0_stats, "horde": horde_stats}


def _rest_quat_map(rig: bpy.types.Object) -> dict[str, Quaternion]:
    mw3 = rig.matrix_world.to_3x3()
    return {
        pb.name: (mw3 @ pb.bone.matrix_local.to_3x3()).normalized().to_quaternion()
        for pb in rig.pose.bones
    }


def _root_local_matrix_inv(rig: bpy.types.Object) -> Any:
    pb = rig.pose.bones[ROOT_BONE]
    return (rig.matrix_world.to_3x3() @ pb.bone.matrix_local.to_3x3()).inverted()


def _world_euler_to_local_quat(
    q_rest: Quaternion, pitch_x_deg: float = 0.0, yaw_z_deg: float = 0.0, roll_y_deg: float = 0.0
) -> Quaternion:
    """以世界軸（+X 矢狀俯仰、+Z 水平偏航、+Y 縱軸翻滾）生成骨頭局部旋轉，完全不依賴 Bone Roll。"""
    q_x = Quaternion((1.0, 0.0, 0.0), math.radians(pitch_x_deg))
    q_z = Quaternion((0.0, 0.0, 1.0), math.radians(yaw_z_deg))
    q_y = Quaternion((0.0, 1.0, 0.0), math.radians(roll_y_deg))
    q_world = q_y @ q_z @ q_x
    return (q_rest.conjugated() @ q_world @ q_rest).normalized()


def _smoothstep(edge0: float, edge1: float, x: float) -> float:
    if edge1 <= edge0:
        return 1.0 if x >= edge1 else 0.0
    t = min(max((x - edge0) / (edge1 - edge0), 0.0), 1.0)
    return t * t * (3.0 - 2.0 * t)


def _bell(t: float, start: float, peak: float, end: float) -> float:
    if t <= start or t >= end:
        return 0.0
    if t <= peak:
        return _smoothstep(start, peak, t)
    return 1.0 - _smoothstep(peak, end, t)


def _apply_frame_pose(
    rig: bpy.types.Object,
    q_rest: dict[str, Quaternion],
    root_inv: Any,
    frame: int,
    root_delta_w: tuple[float, float, float],
    rot_map: dict[str, tuple[float, float, float]],
    prev_q: dict[str, Quaternion],
) -> None:
    """將單幀的世界位移與各骨世界角度寫入關鍵影格並維持四元數同半球連續性。"""
    pb_root = rig.pose.bones[ROOT_BONE]
    pb_root.location = root_inv @ Vector(root_delta_w)
    pb_root.keyframe_insert("location", frame=frame, group=ROOT_BONE)

    for pb in rig.pose.bones:
        b = pb.name
        pb.rotation_mode = "QUATERNION"
        px, yz, ry = rot_map.get(b, (0.0, 0.0, 0.0))
        q = _world_euler_to_local_quat(q_rest[b], px, yz, ry)
        if b in prev_q and q.dot(prev_q[b]) < 0.0:
            q.negate()
        prev_q[b] = q.copy()
        pb.rotation_quaternion = q
        pb.keyframe_insert("rotation_quaternion", frame=frame, group=b)


def _idle_pose_at(t: float, H: float) -> tuple[tuple[float, float, float], dict[str, tuple[float, float, float]]]:
    """低姿警戒呼吸與微擺尾待機姿勢（完全週期函式，t=0 與 t=1 嚴格重合）。"""
    tau = 2.0 * math.pi * t
    breath = math.sin(tau)
    scan = math.sin(tau)
    bob_z = -0.014 * H - 0.010 * H * (0.5 - 0.5 * breath)

    r: dict[str, tuple[float, float, float]] = {
        "Pelvis": (0.0 + 0.8 * breath, 0.0, 0.0),
        "Spine0": (1.5 + 1.2 * breath, 1.5 * scan, 0.0),
        "Spine1": (-1.0 - 1.2 * breath, 2.0 * scan, 0.0),
        "Chest": (-2.5 - 1.8 * breath, 2.0 * scan, 0.0),
        "Neck0": (-3.5 + 1.5 * breath, 4.0 * scan, 0.0),
        "Head": (-4.5 + 2.2 * math.cos(2.0 * tau), 6.0 * scan, -2.5 * scan),
        "Tail0": (-10.0 + 4.0 * math.cos(tau), 10.0 * math.sin(tau), 0.0),
        "Tail1": (-6.0 + 5.0 * math.cos(tau - 0.6), 14.0 * math.sin(tau - 0.6), 0.0),
        "Tail2": (-4.0 + 6.0 * math.cos(tau - 1.2), 18.0 * math.sin(tau - 1.2), 0.0),
    }
    # 前後肢採等幅微屈，使四隻腳掌在待機呼吸時皆實踩 Z=0
    elbow_flex = 6.0 + 1.8 * (0.5 - 0.5 * breath)
    for side, s in (("L", 1.0), ("R", -1.0)):
        r[f"FrontShoulder_{side}"] = (1.5 + 0.8 * breath, 0.0, 0.0)
        r[f"FrontUpper_{side}"] = (-4.0 - 0.8 * breath, 0.0, s * 1.5)
        r[f"FrontLower_{side}"] = (elbow_flex, 0.0, 0.0)
        r[f"FrontPaw_{side}"] = (-elbow_flex * 0.35, 0.0, 0.0)
        r[f"BackThigh_{side}"] = (-3.5 - 0.8 * breath, 0.0, s * 1.5)
        r[f"BackShin_{side}"] = (5.5 + 1.2 * (0.5 - 0.5 * breath), 0.0, 0.0)
        r[f"BackHock_{side}"] = (-3.5 - 0.8 * (0.5 - 0.5 * breath), 0.0, 0.0)
        r[f"BackPaw_{side}"] = (1.5, 0.0, 0.0)
    return (0.0, 0.0, bob_z), r


def _eval_cyclic_curve(keys: list[tuple[float, float]], p: float) -> float:
    """對 [0, 1) 週期關鍵點執行平滑週期 Catmull-Rom 內插，確保首尾無縫且無折角僵硬。"""
    p = p % 1.0
    n = len(keys)
    # 找出 p 所在的區間 [i1, i2]
    i1 = n - 1
    for i in range(n):
        if keys[i][0] <= p:
            i1 = i
        else:
            break
    i0 = (i1 - 1) % n
    i2 = (i1 + 1) % n
    i3 = (i1 + 2) % n

    t0, y0 = keys[i0]
    t1, y1 = keys[i1]
    t2, y2 = keys[i2]
    t3, y3 = keys[i3]
    if t0 > t1:
        t0 -= 1.0
    if t2 < t1:
        t2 += 1.0
    if t3 < t2:
        t3 += 1.0
    if p < t1:
        p += 1.0

    dt = max(t2 - t1, 1e-6)
    u = (p - t1) / dt
    # 非等距節點的標準切線（有限差分斜率 * 區間寬度）
    m1 = (y2 - y0) / max(t2 - t0, 1e-6) * dt
    m2 = (y3 - y1) / max(t3 - t1, 1e-6) * dt
    u2 = u * u
    u3 = u2 * u
    h00 = 2.0 * u3 - 3.0 * u2 + 1.0
    h10 = u3 - 2.0 * u2 + u
    h01 = -2.0 * u3 + 3.0 * u2
    h11 = u3 - u2
    return h00 * y1 + h10 * m1 + h01 * y2 + h11 * m2


def _move_pose_at(t: float, H: float) -> tuple[tuple[float, float, float], dict[str, tuple[float, float, float]]]:
    """犬科低姿四拍狂奔（對齊真實參考影片 18 幀循環）：壓低重心、四肢交錯、前肘 90° 相位差拉地與深折收回。"""
    tau = 2.0 * math.pi * t
    # 對稱貓背弓伸（t=0.00 後肢落地弓背收束、t=0.50 後蹬延伸）：淨俯仰為 0° 避免胸口翹翹板
    sp = math.cos(tau)
    pelvis_p = -10.0 * sp + 2.0
    spine0_p = 10.0 * sp
    spine1_p = 9.0 * sp
    chest_p = -9.0 * sp + 4.0

    # 身體明顯壓低進入掠食衝刺姿勢；支撐期下壓讓前後掌實踩 Z=0，收束騰空期輕抬 4～6cm
    bob_z = -0.11 * H - 0.055 * H * math.sin(tau - 1.10)
    surge_y = -0.032 * H * math.cos(tau - 0.55)

    r: dict[str, tuple[float, float, float]] = {
        "Pelvis": (pelvis_p, 2.5 * math.sin(tau), 2.8 * math.sin(tau)),
        "Spine0": (spine0_p, -2.5 * math.sin(tau), 0.0),
        "Spine1": (spine1_p, -2.0 * math.sin(tau), 0.0),
        "Chest": (chest_p, 2.0 * math.sin(tau), -2.4 * math.sin(tau)),
        # 低姿前壓頭頸（頸前壓 +20°、頭反向微抬維持平視獵物）
        "Neck0": (20.0 - 2.5 * sp, 0.0, 0.0),
        "Head": (-17.0 + 2.0 * sp, 0.0, 0.0),
        # 尾巴向後平伸如舵
        "Tail0": (16.0 + 8.0 * math.cos(tau - 0.95), 6.0 * math.sin(tau), 0.0),
        "Tail1": (8.0 + 10.0 * math.cos(tau - 1.85), 9.0 * math.sin(tau - 0.8), 0.0),
        "Tail2": (4.0 + 12.0 * math.cos(tau - 2.75), 13.0 * math.sin(tau - 1.6), 0.0),
    }

    # 前肢週期樣條（p=0.00 觸地、0.00..0.36 著地後划拉地、0.45..0.78 深折高抬收回、0.88 前伸準備觸地）
    fk_sh = [(0.00, -10.0), (0.16, 0.0), (0.34, 11.0), (0.52, 6.0), (0.72, -8.0), (0.88, -11.0)]
    fk_up = [(0.00, -28.0), (0.16, 2.0), (0.34, 26.0), (0.52, 20.0), (0.72, -22.0), (0.88, -30.0)]
    fk_lo = [(0.00, 8.0), (0.16, -4.0), (0.34, 6.0), (0.52, -45.0), (0.72, -44.0), (0.88, 11.0)]
    fk_pw = [(0.00, -6.0), (0.16, 4.0), (0.34, 18.0), (0.52, 44.0), (0.72, 40.0), (0.88, -4.0)]

    # 左右前腿錯開 0.28 週期（5 幀），絕不同步跳動
    for side, s, off in (("L", 1.0, 0.42), ("R", -1.0, 0.70)):
        p = (t - off) % 1.0
        r[f"FrontShoulder_{side}"] = (_eval_cyclic_curve(fk_sh, p), 0.0, 0.0)
        r[f"FrontUpper_{side}"] = (_eval_cyclic_curve(fk_up, p), 0.0, s * 2.0)
        r[f"FrontLower_{side}"] = (_eval_cyclic_curve(fk_lo, p), 0.0, 0.0)
        r[f"FrontPaw_{side}"] = (_eval_cyclic_curve(fk_pw, p), 0.0, 0.0)

    # 後肢週期樣條（p=0.00 腹下觸地、0.22..0.48 強力後蹬、0.72 折膝飛節快速前收）
    bk_th = [(0.00, -30.0), (0.22, 2.0), (0.48, 32.0), (0.72, 4.0), (0.88, -26.0)]
    bk_sh = [(0.00, 24.0), (0.22, 8.0), (0.48, -14.0), (0.72, 42.0), (0.88, 36.0)]
    bk_hk = [(0.00, -22.0), (0.22, -4.0), (0.48, 16.0), (0.72, -38.0), (0.88, -30.0)]
    bk_pw = [(0.00, 10.0), (0.22, 6.0), (0.48, 18.0), (0.72, -10.0), (0.88, 4.0)]

    # 左右後腿錯開 0.24 週期（4 幀），形成自然四拍奔馳
    for side, s, off in (("L", 1.0, 0.00), ("R", -1.0, 0.24)):
        p = (t - off) % 1.0
        r[f"BackThigh_{side}"] = (_eval_cyclic_curve(bk_th, p), 0.0, s * 1.8)
        r[f"BackShin_{side}"] = (_eval_cyclic_curve(bk_sh, p), 0.0, 0.0)
        r[f"BackHock_{side}"] = (_eval_cyclic_curve(bk_hk, p), 0.0, 0.0)
        r[f"BackPaw_{side}"] = (_eval_cyclic_curve(bk_pw, p), 0.0, 0.0)

    return (0.0, surge_y, bob_z), r


def _attack_pose_at(t: float, H: float) -> tuple[tuple[float, float, float], dict[str, tuple[float, float, float]]]:
    """壓低蓄力前搖（0..0.30）-> 飛撲撕咬（峰值 0.45）-> 落地緩衝回正（0.55..1.00）。"""
    base_loc, base_r = _idle_pose_at(0.0, H)
    w_crouch = _bell(t, 0.00, 0.24, 0.38)
    w_lunge = _bell(t, 0.25, 0.45, 0.70)
    w_land = _bell(t, 0.56, 0.70, 0.94)

    dy = 0.12 * H * w_crouch - 0.34 * H * w_lunge - 0.06 * H * w_land
    dz = base_loc[2] - 0.08 * H * w_crouch + 0.22 * H * w_lunge - 0.05 * H * w_land

    add: dict[str, tuple[float, float, float]] = {
        "Pelvis": (-5.0 * w_crouch - 16.0 * w_lunge + 5.0 * w_land, 0.0, 0.0),
        "Spine0": (4.0 * w_crouch - 12.0 * w_lunge + 4.0 * w_land, 0.0, 0.0),
        "Spine1": (6.0 * w_crouch - 10.0 * w_lunge + 3.0 * w_land, 0.0, 0.0),
        "Chest": (4.0 * w_crouch - 6.0 * w_lunge + 4.0 * w_land, 0.0, 0.0),
        "Neck0": (-4.0 * w_crouch + 14.0 * w_lunge - 3.0 * w_land, 0.0, 0.0),
        "Head": (-10.0 * w_crouch + 20.0 * w_lunge - 6.0 * w_land, 10.0 * w_lunge, -8.0 * w_lunge),
        "Tail0": (-12.0 * w_crouch + 26.0 * w_lunge - 6.0 * w_land, 0.0, 0.0),
        "Tail1": (-8.0 * w_crouch + 18.0 * w_lunge, 0.0, 0.0),
        "Tail2": (-4.0 * w_crouch + 12.0 * w_lunge, 0.0, 0.0),
    }
    for side, s in (("L", 1.0), ("R", -1.0)):
        add[f"FrontShoulder_{side}"] = (8.0 * w_crouch - 18.0 * w_lunge + 4.0 * w_land, 0.0, 0.0)
        add[f"FrontUpper_{side}"] = (-22.0 * w_crouch - 50.0 * w_lunge - 10.0 * w_land, 0.0, s * 10.0 * w_lunge)
        add[f"FrontLower_{side}"] = (38.0 * w_crouch - 4.0 * w_lunge + 22.0 * w_land, 0.0, 0.0)
        add[f"FrontPaw_{side}"] = (-18.0 * w_crouch + 20.0 * w_lunge - 12.0 * w_land, 0.0, 0.0)
        add[f"BackThigh_{side}"] = (-18.0 * w_crouch + 44.0 * w_lunge - 8.0 * w_land, 0.0, 0.0)
        add[f"BackShin_{side}"] = (22.0 * w_crouch - 14.0 * w_lunge + 12.0 * w_land, 0.0, 0.0)
        add[f"BackHock_{side}"] = (-14.0 * w_crouch + 22.0 * w_lunge - 8.0 * w_land, 0.0, 0.0)
        add[f"BackPaw_{side}"] = (8.0 * w_crouch + 10.0 * w_lunge, 0.0, 0.0)

    merged: dict[str, tuple[float, float, float]] = {}
    for k in set(base_r) | set(add):
        b = base_r.get(k, (0.0, 0.0, 0.0))
        a = add.get(k, (0.0, 0.0, 0.0))
        merged[k] = (b[0] + a[0], b[1] + a[1], b[2] + a[2])
    return (0.0, dy, dz), merged


def _death_pose_at(t: float, H: float) -> tuple[tuple[float, float, float], dict[str, tuple[float, float, float]]]:
    """受擊仰頓（0..0.22）-> 腿軟側翻 85° 倒地（0.22..0.72）-> 落地微震靜止（0.72..1.00）。"""
    base_loc, base_r = _idle_pose_at(0.0, H)
    w_hit = _bell(t, 0.00, 0.14, 0.34)
    w_fall = _smoothstep(0.16, 0.72, t)
    # 落地後輕微阻尼餘震，末段完全靜止
    settle = 0.0
    if 0.68 < t < 0.92:
        u = (t - 0.68) / 0.24
        settle = math.sin(math.pi * u) * math.exp(-3.0 * u)

    dy = 0.09 * H * w_hit + 0.18 * H * w_fall
    dz = base_loc[2] + 0.03 * H * w_hit - 0.46 * H * w_fall + 0.025 * H * settle

    # 翻向左側臥倒（+88° 繞 +Y）；貼地側（L）腿採正向 roll 與胸腹共平面，使肋骨、骨盆、頭頰與左腿同時平貼地面
    add: dict[str, tuple[float, float, float]] = {
        "Pelvis": (-10.0 * w_hit + 2.0 * w_fall, 0.0, 88.0 * w_fall - 4.0 * settle),
        "Spine0": (-8.0 * w_hit - 2.0 * w_fall, 0.0, 0.0),
        "Spine1": (-10.0 * w_hit - 2.0 * w_fall, 0.0, 0.0),
        "Chest": (-12.0 * w_hit - 2.0 * w_fall, 1.0 * w_fall, 0.0),
        "Neck0": (-14.0 * w_hit - 3.0 * w_fall, 3.0 * w_fall, 0.0),
        "Head": (-16.0 * w_hit - 4.0 * w_fall + 5.0 * settle, 4.0 * w_fall, 0.0),
        "Tail0": (-12.0 * w_hit - 4.0 * w_fall, 2.0 * w_fall, 0.0),
        "Tail1": (-8.0 * w_hit - 4.0 * w_fall + 5.0 * settle, 2.0 * w_fall, 0.0),
        "Tail2": (-6.0 * w_hit - 4.0 * w_fall + 6.0 * settle, 2.0 * w_fall, 0.0),
    }

    # 貼地側（L）腿向上收平 (+16° roll) 與軀幹共面不撐高身體；上側（R）腿自然微蜷外放
    for side, is_upper in (("L", False), ("R", True)):
        spread = 10.0 if is_upper else 16.0
        extra_curl = 14.0 if is_upper else 6.0
        add[f"FrontShoulder_{side}"] = (-10.0 * w_hit + 3.0 * w_fall, 0.0, 0.0)
        add[f"FrontUpper_{side}"] = (
            -18.0 * w_hit + (10.0 + extra_curl) * w_fall + 4.0 * settle,
            0.0,
            spread * w_fall,
        )
        add[f"FrontLower_{side}"] = (-14.0 * w_hit - (18.0 + extra_curl) * w_fall, 0.0, 0.0)
        add[f"FrontPaw_{side}"] = (10.0 * w_fall, 0.0, 0.0)
        add[f"BackThigh_{side}"] = (
            -16.0 * w_hit + (-10.0 + extra_curl * 0.5) * w_fall + 4.0 * settle,
            0.0,
            spread * w_fall,
        )
        add[f"BackShin_{side}"] = (20.0 * w_hit + (22.0 + extra_curl) * w_fall, 0.0, 0.0)
        add[f"BackHock_{side}"] = (-14.0 * w_hit - 12.0 * w_fall, 0.0, 0.0)
        add[f"BackPaw_{side}"] = (8.0 * w_fall, 0.0, 0.0)

    merged: dict[str, tuple[float, float, float]] = {}
    for k in set(base_r) | set(add):
        b = base_r.get(k, (0.0, 0.0, 0.0))
        a = add.get(k, (0.0, 0.0, 0.0))
        merged[k] = (b[0] + a[0], b[1] + a[1], b[2] + a[2])
    return (0.0, dy, dz), merged


def _build_clip_action(
    rig: bpy.types.Object,
    clip_name: str,
    n_steps: int,
    H: float,
    eval_fn: Any,
) -> tuple[bpy.types.Action, Any]:
    """逐幀產生動作並建立對應 Action 與 Action Slot（第 0 幀至第 n_steps 幀）。"""
    q_rest = _rest_quat_map(rig)
    root_inv = _root_local_matrix_inv(rig)
    act = bpy.data.actions.new(name=clip_name)
    rig.animation_data.action = act

    prev_q: dict[str, Quaternion] = {}
    for k in range(n_steps + 1):
        t = k / float(n_steps)
        loc_w, rot_map = eval_fn(t, H)
        _apply_frame_pose(rig, q_rest, root_inv, k, loc_w, rot_map, prev_q)

    slot = getattr(rig.animation_data, "action_slot", None)
    return act, slot


def _root_local_z_unit(rig: bpy.types.Object) -> Vector:
    pb = rig.pose.bones[ROOT_BONE]
    m_local = rig.matrix_world.to_3x3() @ pb.bone.matrix_local.to_3x3()
    return m_local.inverted() @ Vector((0.0, 0.0, 1.0))


def _ground_standing_feet(
    rig: bpy.types.Object, mesh_obj: bpy.types.Object, act: bpy.types.Action, slot: Any, clip_name: str
) -> dict[str, float]:
    """腳底貼地校正：idle 逐幀貼實 Z=0；attack 鎖首幀 Z=0 且防下蹲穿地；move 採低百分位貼實支撐腳。"""
    rig.animation_data.action = act
    if slot is not None:
        rig.animation_data.action_slot = slot
    f0, f1 = int(act.frame_range[0]), int(act.frame_range[1])
    z_vec = _root_local_z_unit(rig)
    min_zs: list[float] = []
    for f in range(f0, f1 + 1):
        bpy.context.scene.frame_set(f)
        min_zs.append(float(psk.evaluated_co(mesh_obj)[:, 2].min()))

    if clip_name == "idle":
        # 待機呼吸時腳掌嚴格鎖地（每一幀最低點歸零），避免浮離地面
        for idx, mz in enumerate(min_zs):
            f = f0 + idx
            bpy.context.scene.frame_set(f)
            pb = rig.pose.bones[ROOT_BONE]
            pb.location = pb.location + z_vec * (-mz)
            pb.keyframe_insert("location", frame=f, group=ROOT_BONE)
        foot_z = float(np.mean(min_zs))
        dz = -foot_z
    elif clip_name == "attack":
        # 攻擊以第 0 幀對齊 idle 地面，下蹲／落地若低於 Z=0 則平滑抬平不穿地，飛撲騰空段保持自然高度
        base_dz = -min_zs[0]
        for idx, mz in enumerate(min_zs):
            f = f0 + idx
            dz_f = base_dz
            if mz + dz_f < 0.0:
                dz_f = -mz
            bpy.context.scene.frame_set(f)
            pb = rig.pose.bones[ROOT_BONE]
            pb.location = pb.location + z_vec * dz_f
            pb.keyframe_insert("location", frame=f, group=ROOT_BONE)
        foot_z = min_zs[0]
        dz = base_dz
    else:
        # 移動動作以所有影格最低點貼齊 Z=0，避免支撐腳穿破地面同時不額外抬高騰空高度
        foot_z = min(min_zs)
        dz = -foot_z
        for f in range(f0, f1 + 1):
            bpy.context.scene.frame_set(f)
            pb = rig.pose.bones[ROOT_BONE]
            pb.location = pb.location + z_vec * dz
            pb.keyframe_insert("location", frame=f, group=ROOT_BONE)

    bpy.context.scene.frame_set(f0)
    z_after = float(psk.evaluated_co(mesh_obj)[:, 2].min())
    return {"foot_z_before_m": round(foot_z, 4), "offset_m": round(dz, 4), "frame0_min_z_after_m": round(z_after, 4)}


def _apply_death_ground_snap(
    rig: bpy.types.Object,
    lod0: bpy.types.Object,
    horde: bpy.types.Object,
    act: bpy.types.Action,
    slot: Any,
) -> dict[str, Any]:
    """RULE_MOB_DEATH_GROUND_SNAP：逐幀量測並修正 Z 位移，使 LOD0 與 Horde 末幀皆貼地（±0.02m）且無穿地。"""
    rig.animation_data.action = act
    if slot is not None:
        rig.animation_data.action_slot = slot
    f0, f1 = int(act.frame_range[0]), int(act.frame_range[1])
    z_vec = _root_local_z_unit(rig)

    min_zs_before: list[float] = []
    for f in range(f0, f1 + 1):
        bpy.context.scene.frame_set(f)
        min_zs_before.append(float(psk.evaluated_co(lod0)[:, 2].min()))

    bpy.context.scene.frame_set(f1)
    final_lod0 = float(psk.evaluated_co(lod0)[:, 2].min())
    final_horde = float(psk.evaluated_co(horde)[:, 2].min())
    # 取兩層網格末幀最低點的均值當貼地目標，確保兩層同時落入 ±0.02m 容差內
    target_final = 0.5 * (final_lod0 + final_horde)
    start_z = min_zs_before[0]
    span = max(f1 - f0, 1)

    dz_per_frame: list[float] = []
    for idx, mz in enumerate(min_zs_before):
        t = idx / float(span)
        s = _smoothstep(0.20, 0.90, t)
        dz = (-start_z) * (1.0 - s) + (-target_final) * s
        if mz + dz < -0.004:
            dz = -mz
        dz_per_frame.append(dz)

    for idx, dz in enumerate(dz_per_frame):
        f = f0 + idx
        bpy.context.scene.frame_set(f)
        pb = rig.pose.bones[ROOT_BONE]
        pb.location = pb.location + z_vec * dz
        pb.keyframe_insert("location", frame=f, group=ROOT_BONE)

    bpy.context.scene.frame_set(f1)
    after_lod0 = float(psk.evaluated_co(lod0)[:, 2].min())
    after_horde = float(psk.evaluated_co(horde)[:, 2].min())
    worst_clip = 999.0
    for f in range(f0, f1 + 1, 2):
        bpy.context.scene.frame_set(f)
        worst_clip = min(worst_clip, float(psk.evaluated_co(lod0)[:, 2].min()))

    return {
        "final_min_z_before_m": round(final_lod0, 4),
        "final_min_z_after_m": round(after_lod0, 4),
        "horde_final_min_z_after_m": round(after_horde, 4),
        "worst_floor_clip_after_m": round(worst_clip, 4),
    }


def _interior_angle_deg(a: Vector, joint: Vector, c: Vector) -> float:
    """計算三點夾角內角（度），180° 為完全打直死鎖。"""
    v1 = (a - joint).normalized()
    v2 = (c - joint).normalized()
    dot = max(-1.0, min(1.0, float(v1.dot(v2))))
    return math.degrees(math.acos(dot))


def _strip_non_root_loc_scale(act: bpy.types.Action) -> int:
    """刪除任何非根骨骼的 Location／Scale F-Curve，確保四肢僅以純旋轉驅動、骨長不變。"""
    removed = 0
    for layer in getattr(act, "layers", []):
        for strip in getattr(layer, "strips", []):
            for cb in getattr(strip, "channelbags", []):
                to_kill = []
                for fc in cb.fcurves:
                    dp = fc.data_path
                    if dp.startswith('pose.bones["'):
                        bname = dp.split('"')[1]
                        prop = dp.rsplit(".", 1)[-1]
                        if bname != ROOT_BONE and prop in ("location", "scale"):
                            to_kill.append(fc)
                for fc in to_kill:
                    cb.fcurves.remove(fc)
                    removed += 1
    return removed


def _enforce_and_verify_move_kinematics(
    rig: bpy.types.Object,
    act: bpy.types.Action,
    slot: Any,
    max_ext_deg: float = 160.0,
) -> dict[str, Any]:
    """對跑步動作執行防死鎖限位（<= max_ext_deg）、循環曲線平滑、骨長誤差 < 1% 與關節角 < 165° 斷言。"""
    removed_fcurves = _strip_non_root_loc_scale(act)
    for pb in rig.pose.bones:
        pb.ik_stretch = 0.0

    # 先量測 Rest Pose 四肢世界骨長
    rig.animation_data.action = None
    for pb in rig.pose.bones:
        pb.matrix_basis.identity()
    bpy.context.view_layer.update()
    mw = rig.matrix_world
    limb_bones = [b.name for b in rig.data.bones if b.name.startswith(("Front", "Back"))]
    rest_len = {b: (mw @ rig.pose.bones[b].tail - mw @ rig.pose.bones[b].head).length for b in limb_bones}
    q_rest = _rest_quat_map(rig)

    rig.animation_data.action = act
    if slot is not None:
        rig.animation_data.action_slot = slot
    f0, f1 = int(act.frame_range[0]), int(act.frame_range[1])
    n_steps = max(f1 - f0, 1)

    # 1. 逐幀防死鎖鉗制（若肘／膝／飛節超過 max_ext_deg，將遠端骨朝自然屈曲方向回拉）
    # (joint_label, upper_bone, lower_bone, flex_sign_world_x)
    joint_specs = []
    for s in ("L", "R"):
        joint_specs.extend(
            [
                (f"Elbow_{s}", f"FrontUpper_{s}", f"FrontLower_{s}", -1.0),
                (f"Knee_{s}", f"BackThigh_{s}", f"BackShin_{s}", 1.0),
                (f"Hock_{s}", f"BackShin_{s}", f"BackHock_{s}", -1.0),
            ]
        )

    clamped_hits = 0
    for f in range(f0, f1 + 1):
        bpy.context.scene.frame_set(f)
        for _lbl, up_b, lo_b, flex_sign in joint_specs:
            for _it in range(6):
                pb_u = rig.pose.bones[up_b]
                pb_l = rig.pose.bones[lo_b]
                ang = _interior_angle_deg(mw @ pb_u.head, mw @ pb_l.head, mw @ pb_l.tail)
                if ang <= max_ext_deg:
                    break
                excess = ang - max_ext_deg + 0.8
                dq = _world_euler_to_local_quat(q_rest[lo_b], pitch_x_deg=flex_sign * excess)
                pb_l.rotation_quaternion = (pb_l.rotation_quaternion @ dq).normalized()
                pb_l.keyframe_insert("rotation_quaternion", frame=f, group=lo_b)
                bpy.context.view_layer.update()
                clamped_hits += 1

    # 2. 循環四元數平滑（[0.18, 0.64, 0.18] 維持首尾無縫並消除轉折僵硬）
    smooth_bones = [b for b in limb_bones if not b.startswith("FrontShoulder")]
    if n_steps >= 4:
        orig_q: dict[str, list[Quaternion]] = {b: [] for b in smooth_bones}
        for k in range(n_steps):
            bpy.context.scene.frame_set(f0 + k)
            for b in smooth_bones:
                q = rig.pose.bones[b].rotation_quaternion.copy().normalized()
                if orig_q[b] and q.dot(orig_q[b][-1]) < 0.0:
                    q.negate()
                orig_q[b].append(q)
        for k in range(n_steps + 1):
            idx = k % n_steps
            ip = (idx - 1) % n_steps
            inxt = (idx + 1) % n_steps
            for b in smooth_bones:
                qp = orig_q[b][ip]
                qc = orig_q[b][idx]
                qn = orig_q[b][inxt]
                if qp.dot(qc) < 0.0:
                    qp = -qp
                if qn.dot(qc) < 0.0:
                    qn = -qn
                q_nb = qp.slerp(qn, 0.5)
                q_sm = qc.slerp(q_nb, 0.36).normalized()
                pb = rig.pose.bones[b]
                pb.rotation_quaternion = q_sm
                pb.keyframe_insert("rotation_quaternion", frame=f0 + k, group=b)

    # 3. 程式斷言檢查：逐幀驗證骨長誤差 < 1%、關節最大伸展角 < 165°、前掌相對鼻端前伸量
    max_len_err_pct = 0.0
    max_ext_by_joint: dict[str, float] = {j[0]: 0.0 for j in joint_specs}
    min_ext_by_joint: dict[str, float] = {j[0]: 999.0 for j in joint_specs}
    most_fwd_paw_minus_nose = 999.0
    for f in range(f0, f1 + 1):
        bpy.context.scene.frame_set(f)
        for b in limb_bones:
            pb = rig.pose.bones[b]
            cur_l = (mw @ pb.tail - mw @ pb.head).length
            err = abs(cur_l - rest_len[b]) / max(rest_len[b], 1e-6) * 100.0
            max_len_err_pct = max(max_len_err_pct, err)
        for lbl, up_b, lo_b, _sgn in joint_specs:
            pb_u = rig.pose.bones[up_b]
            pb_l = rig.pose.bones[lo_b]
            ang = _interior_angle_deg(mw @ pb_u.head, mw @ pb_l.head, mw @ pb_l.tail)
            max_ext_by_joint[lbl] = max(max_ext_by_joint[lbl], ang)
            min_ext_by_joint[lbl] = min(min_ext_by_joint[lbl], ang)
        nose_y = float((mw @ rig.pose.bones["Head"].tail).y)
        fp_y = min(
            float((mw @ rig.pose.bones["FrontPaw_L"].tail).y),
            float((mw @ rig.pose.bones["FrontPaw_R"].tail).y),
        )
        most_fwd_paw_minus_nose = min(most_fwd_paw_minus_nose, fp_y - nose_y)

    worst_joint_angle = max(max_ext_by_joint.values())
    if max_len_err_pct >= 1.0:
        raise RuntimeError(f"四肢骨長誤差超標：{max_len_err_pct:.4f}% >= 1.0%")
    if worst_joint_angle >= 165.0:
        raise RuntimeError(f"四肢關節過直死鎖：{worst_joint_angle:.2f}° >= 165.0°（{max_ext_by_joint}）")

    return {
        "removed_non_root_loc_scale_fcurves": removed_fcurves,
        "clamped_joint_hits": clamped_hits,
        "max_bone_len_err_pct": round(max_len_err_pct, 5),
        "max_joint_extension_deg": {k: round(v, 2) for k, v in max_ext_by_joint.items()},
        "min_joint_flexion_deg": {k: round(v, 2) for k, v in min_ext_by_joint.items()},
        "most_fwd_paw_minus_nose_m": round(most_fwd_paw_minus_nose, 4),
    }


def _measure_loop_seam_deg(rig: bpy.types.Object, act: bpy.types.Action, slot: Any) -> float:
    rig.animation_data.action = act
    if slot is not None:
        rig.animation_data.action_slot = slot
    f0, f1 = int(act.frame_range[0]), int(act.frame_range[1])
    bones = [pb.name for pb in rig.pose.bones]
    bpy.context.scene.frame_set(f0)
    qa = {b: rig.pose.bones[b].rotation_quaternion.copy().normalized() for b in bones}
    bpy.context.scene.frame_set(f1)
    max_deg = 0.0
    for b in bones:
        qb = rig.pose.bones[b].rotation_quaternion.copy().normalized()
        dot = min(1.0, abs(float(qa[b].dot(qb))))
        max_deg = max(max_deg, math.degrees(2.0 * math.acos(dot)))
    return round(max_deg, 4)


def _detect_quadruped_attack_peak(rig: bpy.types.Object, act: bpy.types.Action, slot: Any) -> int:
    """以吻端最前伸（-Y）結合騰空與速度高峰偵測撲咬命中幀。"""
    rig.animation_data.action = act
    if slot is not None:
        rig.animation_data.action_slot = slot
    f0, f1 = int(act.frame_range[0]), int(act.frame_range[1])
    mw = rig.matrix_world
    pts: list[Vector] = []
    for f in range(f0, f1 + 1):
        bpy.context.scene.frame_set(f)
        pts.append(mw @ rig.pose.bones["Head"].tail)
    lo = f0 + int((f1 - f0) * 0.25)
    hi = f0 + int((f1 - f0) * 0.72)
    best_f = (f0 + f1) // 2
    best_score = -1e9
    for f in range(lo, hi + 1):
        idx = f - f0
        p = pts[idx]
        spd = (pts[min(idx + 1, len(pts) - 1)] - pts[max(idx - 1, 0)]).length
        score = -float(p.y) + 0.30 * float(p.z) + 0.25 * float(spd)
        if score > best_score:
            best_score = score
            best_f = f
    return best_f


def _max_angular_step_deg(rig: bpy.types.Object, act: bpy.types.Action, slot: Any) -> float:
    rig.animation_data.action = act
    if slot is not None:
        rig.animation_data.action_slot = slot
    f0, f1 = int(act.frame_range[0]), int(act.frame_range[1])
    key_bones = [
        b
        for b in ("Pelvis", "Spine1", "Chest", "Head", "FrontUpper_L", "FrontUpper_R", "BackThigh_L", "BackThigh_R")
        if b in rig.pose.bones
    ]
    prev: dict[str, Quaternion] = {}
    worst = 0.0
    for f in range(f0, f1 + 1):
        bpy.context.scene.frame_set(f)
        for b in key_bones:
            q = rig.pose.bones[b].rotation_quaternion.copy().normalized()
            if b in prev:
                dot = min(1.0, abs(float(q.dot(prev[b]))))
                worst = max(worst, math.degrees(2.0 * math.acos(dot)))
            prev[b] = q
    return round(worst, 2)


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


def render_anim_contact_sheet(
    rig: bpy.types.Object,
    lod0: bpy.types.Object,
    horde: bpy.types.Object,
    clips_info: dict[str, dict[str, Any]],
    actions: dict[str, tuple[bpy.types.Action, Any]],
    out_dir: pathlib.Path,
) -> pathlib.Path:
    """輸出 3x3 四足關鍵幀接觸表（含 Z=0 參考地平面檢查步態、撲咬與側倒貼地）。"""
    out_dir.mkdir(parents=True, exist_ok=True)
    horde.hide_render = True
    horde.hide_viewport = True
    lod0.hide_render = False
    lod0.hide_viewport = False

    bpy.ops.mesh.primitive_plane_add(size=6.0, location=(0.0, 0.0, 0.0))
    floor = bpy.context.active_object
    floor.name = "_qa_floor"
    fmat = bpy.data.materials.new("_qa_floor_mat")
    fmat.use_nodes = True
    bsdf = fmat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (0.20, 0.21, 0.23, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.88
    floor.data.materials.append(fmat)

    scene = bpy.context.scene
    old_engine = scene.render.engine
    old_world = scene.world
    rr.set_engine(scene, "tex")
    rr.setup_world(scene)
    scene.render.resolution_x = 480
    scene.render.resolution_y = 480
    scene.render.film_transparent = False
    scene.render.image_settings.file_format = "PNG"

    sun_d = bpy.data.lights.new("_anim_sun", type="SUN")
    sun_d.energy = 2.6
    sun_o = bpy.data.objects.new("_anim_sun", sun_d)
    sun_o.rotation_euler = (math.radians(48.0), 0.0, math.radians(-35.0))
    scene.collection.objects.link(sun_o)

    # 依四足實長自適應取景，避免長身型側面裁切
    v0 = nm.verts(lod0)
    base_span = float(max(v0[:, 0].max() - v0[:, 0].min(), v0[:, 1].max() - v0[:, 1].min(), v0[:, 2].max() - v0[:, 2].min()))
    base_ortho = base_span * 1.38
    base_center_z = float(v0[:, 2].max()) * 0.48

    # 3x3：第 1 列待機＋攻擊前搖＋攻擊峰值；第 2-3 列奔馳四相＋死亡倒地過程與末幀
    shots_spec = [
        ("idle", 0.25, 48.0, 12.0),
        ("attack", 0.24, 72.0, 10.0),
        ("attack", None, 72.0, 10.0),
        ("move", 0.00, 82.0, 8.0),
        ("move", 0.25, 82.0, 8.0),
        ("move", 0.50, 82.0, 8.0),
        ("move", 0.75, 82.0, 8.0),
        ("death", 0.50, 62.0, 14.0),
        ("death", 1.00, 58.0, 20.0),
    ]

    tiles: list[pathlib.Path] = []
    for idx, (cname, ratio, yaw, pitch) in enumerate(shots_spec):
        act, slot = actions[cname]
        rig.animation_data.action = act
        if slot is not None:
            rig.animation_data.action_slot = slot
        f0, f1 = int(act.frame_range[0]), int(act.frame_range[1])
        if ratio is None:
            frame = int(clips_info[cname].get("attack_peak_frame", (f0 + f1) // 2))
        else:
            frame = f0 + int(round((f1 - f0) * ratio))
        bpy.context.scene.frame_set(frame)

        co_f = psk.evaluated_co(lod0)
        c_mid = 0.5 * (co_f.min(0) + co_f.max(0))
        if cname == "death":
            center = Vector((float(c_mid[0]), float(c_mid[1]), max(float(c_mid[2]), 0.22)))
            ortho_sz = base_span * 1.48
        elif cname == "attack":
            center = Vector((0.0, float(c_mid[1]) * 0.6, max(base_center_z, float(c_mid[2]))))
            ortho_sz = base_span * 1.50
        else:
            center = Vector((0.0, 0.0, base_center_z))
            ortho_sz = base_ortho

        yr, pr_rad = math.radians(yaw), math.radians(pitch)
        direction = Vector((math.sin(yr) * math.cos(pr_rad), -math.cos(yr) * math.cos(pr_rad), math.sin(pr_rad)))
        rr.make_camera(scene, center, direction, ortho_sz)
        out_p = out_dir / f"{idx:02d}_{cname}_{frame:03d}.png"
        rr.render(scene, out_p)
        tiles.append(out_p)

    grid_path = out_dir / "_anim_contact_sheet.png"
    _compose_grid(tiles, grid_path, cols=3)

    for o in list(bpy.data.objects):
        if o.type in ("CAMERA", "LIGHT") or o.name == "_qa_floor":
            bpy.data.objects.remove(o, do_unlink=True)
    bpy.data.lights.remove(sun_d, do_unlink=True)
    scene.world = old_world
    scene.render.engine = old_engine
    rig.animation_data.action = None
    for pb in rig.pose.bones:
        pb.matrix_basis.identity()
    horde.hide_render = False
    horde.hide_viewport = False
    return grid_path


def main() -> int:
    argv = sys.argv[sys.argv.index("--") + 1 :]
    recipe_path = pathlib.Path(argv[0]).resolve()
    art_override = argv[argv.index("--art-source") + 1] if "--art-source" in argv else None

    loaded = pr.load_recipe(recipe_path, art_source_override=art_override)
    rec = loaded["recipe"]
    work = pathlib.Path(loaded["meta"]["work_dir"])
    mid = rec["id"]
    lod_blend = work / "lod" / f"{mid}_lod.blend"
    anim_dir = work / "anim"
    anim_dir.mkdir(parents=True, exist_ok=True)

    prof = rec["profile"]
    height_m = float(prof["height_m"])
    is_boss = bool(prof.get("is_boss", False))
    skel_cfg = rec.get("skeleton", {})
    anim_cfg = rec["animations"]
    target_fps = int(anim_cfg.get("fps", 24))
    clips_cfg: dict[str, Any] = anim_cfg["clips"]

    if not is_boss:
        bad = [k for k in clips_cfg if k.lower() in FORBIDDEN_CLIPS]
        if bad:
            raise ValueError(f"一般小怪禁止獨立受擊動畫：{bad}")
        for req in ("idle", "move", "attack", "death"):
            if req not in clips_cfg:
                raise ValueError(f"一般小怪缺少必要動作片段：{req}")

    t0 = time.time()
    bpy.ops.wm.open_mainfile(filepath=str(lod_blend))
    lod0 = bpy.data.objects[f"{mid}_lod0"]
    horde = bpy.data.objects[f"{mid}_horde"]
    for o in list(bpy.data.objects):
        if o not in (lod0, horde):
            bpy.data.objects.remove(o, do_unlink=True)

    lm_bundle = _extract_quadruped_landmarks(lod0, height_m)
    rig = build_quadruped_armature(lm_bundle)
    log(
        f"四足骨架建置完成：{len(rig.data.bones)} 骨，scale={tuple(round(x, 4) for x in rig.scale)}，"
        f"腹底={lm_bundle['meta']['z_belly']}m，尾巴={lm_bundle['meta']['has_tail']}"
    )

    skin_report = skin_quadruped_lod0_and_horde(
        rig,
        lod0,
        horde,
        lm_bundle["meta"],
        max_inf=int(skel_cfg.get("max_influences", 4)),
        min_w=float(skel_cfg.get("clean_min_weight", 0.01)),
    )
    log(f"蒙皮完成：LOD0={skin_report['lod0']}，Horde={skin_report['horde']}")

    if rig.animation_data is None:
        rig.animation_data_create()
    bpy.context.scene.render.fps = target_fps

    eval_table = {
        "idle": _idle_pose_at,
        "move": _move_pose_at,
        "attack": _attack_pose_at,
        "death": _death_pose_at,
    }
    default_frames = {"idle": 36, "move": 16, "attack": 28, "death": 38}

    clips_report: dict[str, dict[str, Any]] = {}
    built_actions: dict[str, tuple[bpy.types.Action, Any]] = {}

    for cname in ("idle", "move", "attack", "death"):
        cspec = clips_cfg[cname]
        n_steps = int(cspec.get("frames", default_frames[cname]))
        is_loop = bool(cspec.get("loop", cname in ("idle", "move")))
        act, slot = _build_clip_action(rig, cname, n_steps, height_m, eval_table[cname])

        entry: dict[str, Any] = {
            "source": "procedural_quadruped_biomech",
            "loop": is_loop,
            "fps": target_fps,
            "frames": [0, n_steps],
            "travel_yaw_deg": 0.0,
        }
        if cname == "move":
            # 步長依配方 move_speed 與步頻同步，並執行防死鎖限位與骨長斷言
            dur_s = n_steps / float(target_fps)
            default_stride = round(float(prof.get("move_speed_m_s", 4.0)) * dur_s, 4)
            entry["stride_m"] = float(cspec.get("stride_m", default_stride))
            entry["kinematics_qa"] = _enforce_and_verify_move_kinematics(rig, act, slot, max_ext_deg=160.0)
        else:
            entry["stride_m"] = 0.0
            _strip_non_root_loc_scale(act)

        if bool(cspec.get("ground_snap", cname == "death")):
            entry["ground_snap"] = _apply_death_ground_snap(rig, lod0, horde, act, slot)
        else:
            entry["ground_feet"] = _ground_standing_feet(rig, lod0, act, slot, cname)

        if is_loop:
            entry["loop_seam_deg"] = _measure_loop_seam_deg(rig, act, slot)

        if cname == "attack":
            peak_f = _detect_quadruped_attack_peak(rig, act, slot)
            entry["attack_peak_frame"] = peak_f
            entry["attack_peak_ratio"] = round(peak_f / max(n_steps, 1), 3)

        entry["max_angular_step_deg"] = _max_angular_step_deg(rig, act, slot)
        clips_report[cname] = entry
        built_actions[cname] = (act, slot)

        rig.animation_data.action = None
        track = rig.animation_data.nla_tracks.new()
        track.name = cname
        strip = track.strips.new(cname, 0, act)
        if slot is not None and hasattr(strip, "action_slot"):
            strip.action_slot = slot
        track.mute = False
        log(
            f"動作 {cname}: {n_steps + 1}f @{target_fps}fps, stride={entry['stride_m']}m, "
            f"seam={entry.get('loop_seam_deg', '-')}°, step_max={entry['max_angular_step_deg']}°"
        )

    contact_sheet = render_anim_contact_sheet(rig, lod0, horde, clips_report, built_actions, anim_dir / "preview")

    for pb in rig.pose.bones:
        pb.matrix_basis.identity()
    bpy.context.scene.frame_set(0)
    nm.pack_all_images()

    out_blend = anim_dir / f"{mid}_rigged.blend"
    bpy.ops.wm.save_as_mainfile(filepath=str(out_blend))

    report = {
        "id": mid,
        "archetype": prof["archetype"],
        "seconds": round(time.time() - t0, 1),
        "skeleton": {
            "bones": len(rig.data.bones),
            "scale": [round(float(x), 4) for x in rig.scale],
            "meta": lm_bundle["meta"],
            "landmarks": {k: [round(float(x), 4) for x in val] for k, val in lm_bundle["points"].items()},
        },
        "skin": skin_report,
        "clips": clips_report,
        "blend": str(out_blend),
        "contact_sheet": str(contact_sheet),
    }
    report_path = anim_dir / f"{mid}_anim_report.json"
    report_path.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    log(f"完成：{out_blend}（{report['seconds']}s）")
    return 0


if __name__ == "__main__":
    sys.exit(main())
