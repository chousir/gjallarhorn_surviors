"""怪物／頭目確定性靜態與 VAT QA 檢查器（對齊 pipelines/monster/Godot_Monster_QA.json）。

用法：
    python -B tools/asset_check/check_monster.py <recipes/monsters/mob_xxx.json> [--out <report.json>] [--art-source <dir>]
"""

import json
import pathlib
import re
import struct
import sys
from typing import Any

sys.dont_write_bytecode = True

ROOT = pathlib.Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "pipeline"))
import recipe as pr  # noqa: E402


def _read_glb_json(path: pathlib.Path) -> dict[str, Any]:
    data = path.read_bytes()
    magic, _ver, _length = struct.unpack_from("<4sII", data, 0)
    if magic != b"glTF":
        raise ValueError(f"非合法 GLB：{path}")
    chunk_len, chunk_type = struct.unpack_from("<II", data, 12)
    if chunk_type != 0x4E4F534A:
        raise ValueError(f"GLB 缺少 JSON chunk：{path}")
    return json.loads(data[20 : 20 + chunk_len].decode("utf-8"))


def _check_import_params(imp_path: pathlib.Path, expected: dict[str, str]) -> list[str]:
    if not imp_path.is_file():
        return [f"缺少 .import：{imp_path.name}"]
    text = imp_path.read_text(encoding="utf-8", errors="ignore")
    errs: list[str] = []
    for key, val in expected.items():
        if not re.search(rf"^{re.escape(key)}={re.escape(val)}\s*$", text, re.MULTILINE):
            errs.append(f"{imp_path.name} 缺少或未鎖定 {key}={val}")
    return errs


def main() -> int:
    argv = sys.argv[1:]
    if not argv:
        print("用法：python -B tools/asset_check/check_monster.py <recipe.json> [--out <report.json>]")
        return 2
    recipe_path = pathlib.Path(argv[0]).resolve()
    out_path = pathlib.Path(argv[argv.index("--out") + 1]).resolve() if "--out" in argv else None
    art_override = argv[argv.index("--art-source") + 1] if "--art-source" in argv else None

    loaded = pr.load_recipe(recipe_path, art_source_override=art_override)
    rec = loaded["recipe"]
    work = pathlib.Path(loaded["meta"]["work_dir"])
    proj = pathlib.Path(loaded["meta"]["project_root"])
    mid = rec["id"]
    prof = rec["profile"]
    out_dir = pathlib.Path(rec["export"]["out_dir"]).resolve()

    lod_report = json.loads((work / "lod" / f"{mid}_lod_report.json").read_text(encoding="utf-8"))
    anim_report = json.loads((work / "anim" / f"{mid}_anim_report.json").read_text(encoding="utf-8"))
    render_mode = str(prof.get("render_mode", "multimesh_vat"))
    is_boss = bool(prof.get("is_boss", False)) or render_mode == "skeleton_node"
    meta_file = f"{mid}_boss.meta.json" if is_boss else f"{mid}_vat.meta.json"
    meta_doc = json.loads((out_dir / meta_file).read_text(encoding="utf-8"))

    checks: list[dict[str, Any]] = []

    def add(cid: str, ok: bool, detail: str) -> None:
        checks.append({"id": cid, "pass": bool(ok), "detail": detail})

    # 1. 身高、原點貼地與骨架縮放
    h_exp = float(prof["height_m"])
    h_act = float(lod_report["normalize"]["height_m"])
    h_err_pct = abs(h_act - h_exp) / max(h_exp, 1e-4) * 100.0
    min_z = float(lod_report["normalize"]["bbox_min"][2])
    exp_scale = float(prof.get("expected_rig_scale", 0.01))
    skel_scale = anim_report["skeleton"]["scale"]
    scale_ok = all(abs(float(s) - exp_scale) < 1e-4 for s in skel_scale)
    add(
        "QA_MOB_HEIGHT_SCALE_AND_RADIUS_ALIGN",
        h_err_pct <= 5.0 and abs(min_z) <= 0.005 and scale_ok,
        f"height={h_act}m (err={h_err_pct:.2f}%), min_z={min_z}m, rig_scale={skel_scale}",
    )

    # 2. 面數、材質數與貼圖預算
    pb = prof.get("poly_budget", {})
    lod0_tris = int(lod_report["lod0"]["tris"])
    mats = int(lod_report["lod0"]["materials"])
    tex_px = int(lod_report["bake"]["tex_px"])
    if is_boss:
        lod0_max = int(pb.get("lod0_max", 45000))
        lod0_min = int(pb.get("lod0_min", 25000))
        add(
            "QA_MOB_POLY_AND_MATERIAL_BUDGET",
            (lod0_min <= lod0_tris <= lod0_max) and mats <= 2 and tex_px <= 2048,
            f"boss lod0={lod0_tris}t (budget {lod0_min}..{lod0_max}), mats={mats}, tex={tex_px}px",
        )
    else:
        lod0_max = int(pb.get("lod0_max", 3500))
        lod0_min = int(lod0_max * 0.65)
        horde_target = int(pb.get("horde_lod", 1200))
        horde_max = max(int(horde_target * 1.25), 1500)
        horde_min = int(horde_target * 0.65)
        horde_tris = int(lod_report["horde"]["tris"])
        add(
            "QA_MOB_POLY_AND_MATERIAL_BUDGET",
            (lod0_min <= lod0_tris <= lod0_max)
            and (horde_min <= horde_tris <= horde_max)
            and mats <= 1
            and tex_px <= 1024,
            f"lod0={lod0_tris}t (budget {lod0_min}..{lod0_max}), horde={horde_tris}t (budget {horde_min}..{horde_max}), mats={mats}, tex={tex_px}px",
        )

    # 3. 真非流形邊與孤立頂點為 0
    nm_lod0 = int(lod_report["lod0"]["true_non_manifold_edges"])
    iso_lod0 = int(lod_report["lod0"]["isolated_verts"])
    if is_boss:
        add(
            "QA_MOB_TRUE_NONMANIFOLD_ZERO",
            nm_lod0 == 0 and iso_lod0 == 0,
            f"nm=(lod0:{nm_lod0}), iso=(lod0:{iso_lod0})",
        )
    else:
        nm_horde = int(lod_report["horde"]["true_non_manifold_edges"])
        iso_horde = int(lod_report["horde"]["isolated_verts"])
        add(
            "QA_MOB_TRUE_NONMANIFOLD_ZERO",
            nm_lod0 == 0 and nm_horde == 0 and iso_lod0 == 0 and iso_horde == 0,
            f"nm=(lod0:{nm_lod0}, horde:{nm_horde}), iso=(lod0:{iso_lod0}, horde:{iso_horde})",
        )

    # 4. 權重清理標準（0 漏綁、上限 4、最小 >= 0.01、總和 1.0 ±0.005）
    sl0 = anim_report["skin"]["lod0"]
    skin_targets = (sl0,) if is_boss else (sl0, anim_report["skin"]["horde"])
    w_ok = all(
        s["unweighted_after"] == 0
        and s["max_influences_after"] <= 4
        and s["min_nonzero_weight"] >= 0.01
        and s["max_sum_err"] <= 0.005
        for s in skin_targets
    )
    add(
        "QA_MOB_WEIGHT_HYGIENE_STANDARD",
        w_ok,
        f"lod0={sl0}" if is_boss else f"lod0={sl0}, horde={anim_report['skin']['horde']}",
    )

    # 5. 法線空間、AO 下限、軟體骨數上限（<=3）、無多餘相機燈光與碰撞命名
    nrm_b = float(lod_report["normal_blue_mean"])
    ao_floored_ok = float(lod_report["bake"]["ao"]["ao_mean"]) >= 0.40
    glb_errs: list[str] = []
    if prof.get("archetype") == "floating_slime":
        bone_cnt = int(anim_report.get("skeleton", {}).get("bones", 0))
        if bone_cnt > 3:
            glb_errs.append(f"floating_slime 骨數 {bone_cnt} 超過上限 3")
    if is_boss:
        g = _read_glb_json(out_dir / f"{mid}.glb")
        if g.get("cameras"):
            glb_errs.append("boss glb 含 camera")
        if g.get("extensions", {}).get("KHR_lights_punctual"):
            glb_errs.append("boss glb 含 light")
        if not g.get("skins"):
            glb_errs.append("boss glb 缺少 skin")
        if not g.get("animations"):
            glb_errs.append("boss glb 缺少 animations")
        for node in g.get("nodes", []):
            nm_str = str(node.get("name", ""))
            if re.search(r"(-col(?:only)?$|_col$|^ucx_|\.\d{3}$|^icosphere$)", nm_str, re.IGNORECASE):
                glb_errs.append(f"boss 禁用節點名 {nm_str}")
    else:
        for tag in ("lod0", "horde"):
            g = _read_glb_json(out_dir / f"{mid}_{tag}.glb")
            if g.get("cameras"):
                glb_errs.append(f"{tag} 含 camera")
            for node in g.get("nodes", []):
                nm_str = str(node.get("name", ""))
                if re.search(r"(-col(?:only)?$|_col$|^ucx_|\.\d{3}$|^icosphere$)", nm_str, re.IGNORECASE):
                    glb_errs.append(f"{tag} 禁用節點名 {nm_str}")
            prims = g["meshes"][0]["primitives"]
            if "TEXCOORD_1" not in prims[0]["attributes"]:
                glb_errs.append(f"{tag} 缺少 TEXCOORD_1 (UV2)")
    add(
        "QA_MOB_NO_SPRINGBONE_AND_NO_COLLIDERS",
        nrm_b >= 0.70 and ao_floored_ok and not glb_errs,
        f"normal_b={nrm_b}, ao_mean={lod_report['bake']['ao']['ao_mean']}, glb_errs={glb_errs}",
    )

    # 6. 動作片段與前搖事件檢核（一般小怪僅 4 支；頭目必含 idle/move/death 與 >=1 攻擊事件軌）
    clips = set(anim_report["clips"].keys())
    if is_boss:
        atk_clips = sorted(c for c in clips if c == "attack" or c.startswith("attack_"))
        base_ok = {"idle", "move", "death"}.issubset(clips) and len(atk_clips) >= 1
        evt_errs: list[str] = []
        req_methods = ("on_attack_windup", "on_hitbox_enable", "on_hitbox_disable")
        for ac in atk_clips:
            cinfo = meta_doc.get("clips", {}).get(ac, {})
            evts = cinfo.get("windup_events", {})
            for mname in req_methods:
                if mname not in evts:
                    evt_errs.append(f"{ac} 缺 {mname}")
            if "target_windup_s" in cinfo and "attack_peak_time_s" in cinfo:
                err_s = abs(float(cinfo["attack_peak_time_s"]) - float(cinfo["target_windup_s"]))
                if err_s > 0.05:
                    evt_errs.append(f"{ac} 前搖誤差 {err_s:.3f}s > 0.05s")
        add(
            "QA_BOSS_ATTACK_METHOD_CALL_TRACK_AND_WINDUP",
            base_ok and not evt_errs,
            f"clips={sorted(clips)}, attacks={atk_clips}, evt_errs={evt_errs}",
        )
    else:
        add(
            "QA_MOB_FOUR_CLIPS_ONLY_NO_HIT",
            clips == {"idle", "move", "attack", "death"},
            f"clips={sorted(clips)}",
        )

    # 7. 移動偏角與循環接縫
    mv = anim_report["clips"]["move"]
    idl = anim_report["clips"]["idle"]
    add(
        "QA_MOB_ANIM_TRAVEL_AND_LOOP_SEAM",
        float(mv["travel_yaw_deg"]) <= 15.0
        and float(mv["loop_seam_deg"]) <= 0.1
        and float(idl["loop_seam_deg"]) <= 0.1,
        f"move_yaw={mv['travel_yaw_deg']}deg, move_seam={mv['loop_seam_deg']}deg, idle_seam={idl['loop_seam_deg']}deg",
    )

    # 8. 死亡末幀貼地（±0.02m）
    if is_boss:
        d_boss = float(meta_doc["death_final_min_y_m"])
        add(
            "QA_MOB_DEATH_GROUND_SNAP_CHECK",
            abs(d_boss) <= 0.02,
            f"death_final_min_y={d_boss}m",
        )
    else:
        d_lod0 = float(meta_doc["lod0"]["death_final_min_y_m"])
        d_horde = float(meta_doc["horde"]["death_final_min_y_m"])
        add(
            "QA_MOB_DEATH_GROUND_SNAP_CHECK",
            abs(d_lod0) <= 0.02 and abs(d_horde) <= 0.02,
            f"death_final_min_y=(lod0:{d_lod0}m, horde:{d_horde}m)",
        )

    # 9. VAT UV2、無損 .import 與關閉 create_shadow_meshes（頭目改查獨立 GLB 已完成 Godot 匯入）
    if is_boss:
        boss_imp = out_dir / f"{mid}.glb.import"
        add(
            "QA_BOSS_GLB_IMPORT_READY",
            boss_imp.is_file(),
            f"import_file={boss_imp.name}, exists={boss_imp.is_file()}",
        )
    else:
        imp_errs: list[str] = []
        for tag in ("lod0", "horde"):
            imp_errs.extend(
                _check_import_params(
                    out_dir / f"{mid}_{tag}.glb.import",
                    {"meshes/create_shadow_meshes": "false"},
                )
            )
            for ch in ("pos", "nrm"):
                imp_errs.extend(
                    _check_import_params(
                        out_dir / f"{mid}_{tag}_vat_{ch}.exr.import",
                        {
                            "compress/mode": "0",
                            "mipmaps/generate": "false",
                            "detect_3d/compress_to": "0",
                        },
                    )
                )
        has_peak = "attack_peak_frame" in meta_doc["clips"]["attack"]
        add(
            "QA_MOB_VAT_UV2_AND_IMPORT_LOSSLESS",
            not imp_errs and has_peak,
            f"attack_peak_frame={meta_doc['clips']['attack'].get('attack_peak_frame')}, import_errs={imp_errs}",
        )

    # 10. 授權表登記檢查
    lic_text = (proj / "assets" / "LICENSES.csv").read_text(encoding="utf-8")
    try:
        rel_out = out_dir.relative_to(proj).as_posix()
    except ValueError:
        rel_out = out_dir.as_posix()
    add(
        "QA_MOB_ORIGINALITY_AND_LICENSE",
        rel_out in lic_text,
        f"registered_dir={rel_out}",
    )

    passed = all(c["pass"] for c in checks)
    summary = {"monster_id": mid, "pass": passed, "checks": checks}
    if out_path is not None:
        out_path.parent.mkdir(parents=True, exist_ok=True)
        out_path.write_text(json.dumps(summary, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    for c in checks:
        mark = "PASS" if c["pass"] else "FAIL"
        print(f"[{mark}] {c['id']}: {c['detail']}")
    print(f"[check_monster] {mid}: {'ALL PASS' if passed else 'FAILED'} ({sum(c['pass'] for c in checks)}/{len(checks)})")
    return 0 if passed else 1


if __name__ == "__main__":
    sys.exit(main())
