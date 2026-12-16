"""3D 資產管線總控（單一配方、單一指令、遞迴雜湊快取、支援單步重跑與 --dry-run）。

用法：
    python -B tools/pipeline/run.py <recipe.json> [--dry-run] [--only s1,s2] [--from step] [--force]
"""

import argparse
import json
import os
import pathlib
import subprocess
import sys
from typing import Any

DEFAULT_GODOT = r"D:\godot\Godot_v4.7.2-stable_win64_console.exe"

sys.dont_write_bytecode = True

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import cache as pc  # noqa: E402
import recipe as pr  # noqa: E402

PART_STEP_ORDER = (
    "prep_ref",
    "acquire",
    "review_raw",
    "normalize_fit",
    "conform_bake",
    "masks_eyes",
    "skin",
    "export_split",
    "qa_static_matrix",
)

CHARACTER_STEP_ORDER = (
    "prep_ref",
    "acquire",
    "review_raw",
    "normalize_fit",
    "conform_bake",
    "masks_eyes",
    "skin",
    "anim_build",
    "export_split",
    "qa_static_matrix",
    "qa_godot",
)

TRIPO_REF_CREDITS = {
    "body": 55,
    "head": 55,
    "top": 55,
    "bottom": 55,
    "hair": 40,
    "headgear": 40,
    "shoes": 40,
}


def log(msg: str) -> None:
    print(f"[pipeline] {msg}", flush=True)


def _select_steps(
    order: tuple[str, ...],
    only: str | None,
    start_from: str | None,
) -> list[str]:
    if only and start_from:
        raise ValueError("--only 與 --from 不能同時指定")
    if only:
        chosen = [s.strip() for s in only.split(",") if s.strip()]
        unknown = [s for s in chosen if s not in order]
        if unknown:
            raise ValueError(f"未知的步驟：{unknown}；可用步驟：{order}")
        return chosen
    if start_from:
        if start_from not in order:
            raise ValueError(f"未知的起始步驟：{start_from}；可用步驟：{order}")
        return list(order[order.index(start_from) :])
    return list(order)


def _estimate_tripo_credits(part_recipe: dict[str, Any]) -> int:
    src = part_recipe.get("source", {})
    if src.get("type") != "tripo_multiview":
        return 0
    params = src.get("tripo_params", {})
    base = 15
    tex_map = {"standard": 10, "detailed": 20, "extreme": 30}
    tex = tex_map.get(params.get("texture_quality", "detailed"), 20)
    pbr = 5 if params.get("pbr", True) else 0
    geo = 15 if params.get("geometry_quality") == "detailed" else 0
    if not params:
        return TRIPO_REF_CREDITS.get(part_recipe.get("slot", ""), 40)
    return base + tex + pbr + geo


def _estimate_clip_credits(clip_cfg: dict[str, Any]) -> int:
    if clip_cfg.get("source_type") == "tripo_anim_glb":
        return 20
    return 0


def _resolve_pipeline_json(rec: dict[str, Any], proj: pathlib.Path) -> pathlib.Path:
    defaults_path = rec.get("defaults")
    if isinstance(defaults_path, str) and defaults_path:
        return pathlib.Path(defaults_path)
    return proj / "pipelines/p1_player.json"


def _build_part_plan(
    loaded: dict[str, Any],
    blender_bin: pathlib.Path | None,
    blender_version: str,
    art_source_override: str | None = None,
    rig_source_override: str | None = None,
    extra_bones_override: dict[str, Any] | None = None,
) -> list[dict[str, Any]]:
    rec = loaded["recipe"]
    meta = loaded["meta"]
    proj = pathlib.Path(meta["project_root"])
    work = pathlib.Path(meta["work_dir"])
    src = rec.get("source", {})
    rid = rec["id"]

    ref_sheet = pathlib.Path(src["ref_sheet"]) if src.get("ref_sheet") else None
    raw_glb = pathlib.Path(src["raw_glb"]) if src.get("raw_glb") else None
    split_dir = work / "input"
    review_dir = work / "review_raw"
    fit_blend = work / "fit" / f"{rid}.blend"
    lod_blend = work / "lod" / f"{rid}_lod0.blend"
    skin_blend = work / "skin" / f"{rid}_skinned.blend"
    out_glb = work / "export" / f"{rid}.glb"
    qa_json = work / "qa" / f"{rid}_static.json"

    bl = str(blender_bin) if blender_bin else "blender"
    py = sys.executable
    pipeline_json = _resolve_pipeline_json(rec, proj)
    art_args = ["--art-source", art_source_override] if art_source_override else []
    rig_args = ["--rig", rig_source_override] if rig_source_override else []
    extra_bones_args = (
        ["--extra-bones", json.dumps(extra_bones_override, ensure_ascii=False)]
        if extra_bones_override
        else []
    )
    ref_sheet_args = ["--ref-sheet", str(ref_sheet)] if (ref_sheet and ref_sheet.is_file()) else []

    specs: list[dict[str, Any]] = [
        {
            "step": "prep_ref",
            "scripts": [proj / "tools/tripo/split_sheet.py", proj / "tools/tripo/check_pose.py"],
            "inputs": [ref_sheet] if ref_sheet else [],
            "outputs": [split_dir / "front.png", split_dir / "left.png", split_dir / "back.png"],
            "params": {"ref_sheet": str(ref_sheet or ""), "pose_check": src.get("pose_check")},
            "cmd": (
                [py, "-B", str(proj / "tools/tripo/split_sheet.py"), str(ref_sheet), str(split_dir)]
                if ref_sheet
                else None
            ),
            "needs_blender": False,
        },
        {
            "step": "acquire",
            "scripts": [proj / "tools/tripo/fetch_model.py"],
            "inputs": [raw_glb] if raw_glb else [],
            "outputs": [raw_glb] if raw_glb else [],
            "params": {"source": src, "est_credits": _estimate_tripo_credits(rec)},
            "cmd": None,
            "manual_acquire": True,
            "needs_blender": False,
        },
        {
            "step": "review_raw",
            "scripts": [proj / "tools/blender/review_render.py"],
            "inputs": [p for p in (raw_glb, ref_sheet) if p is not None and p.exists()],
            "outputs": (
                [review_dir / "full_front_clay.png", review_dir / "full_front_tex.png"]
                if rec["slot"] == "body"
                else [review_dir / "front_clay.png", review_dir / "front_tex.png", review_dir / "_sheet_4plus1.png"]
            ),
            "params": {"front_axis": src.get("front_axis", "+x"), "slot": rec["slot"], "ref_sheet": str(ref_sheet or "")},
            "cmd": (
                [
                    bl,
                    "--background",
                    "--factory-startup",
                    "--python-exit-code",
                    "1",
                    "--python",
                    str(proj / "tools/blender/review_render.py"),
                    "--",
                    str(raw_glb),
                    str(review_dir),
                    "--front",
                    src.get("front_axis", "+x"),
                    "--kind",
                    "body" if rec["slot"] == "body" else "part",
                    *ref_sheet_args,
                ]
                if raw_glb
                else None
            ),
            "needs_blender": True,
        },
        {
            "step": "normalize_fit",
            "scripts": [proj / "tools/blender/normalize.py", proj / "tools/blender/fit_part.py"],
            "inputs": [raw_glb] if raw_glb else [],
            "outputs": [fit_blend],
            "params": rec.get("fit", {}),
            "cmd": [
                bl,
                "--background",
                "--factory-startup",
                "--python-exit-code",
                "1",
                "--python",
                str(proj / "tools/blender/fit_part.py"),
                "--",
                str(meta["recipe_path"]),
                *art_args,
            ],
            "needs_blender": True,
        },
        {
            "step": "conform_bake",
            "scripts": [proj / "tools/blender/conform.py"],
            "inputs": [fit_blend],
            "outputs": [lod_blend],
            "params": rec.get("lod0", {}),
            "cmd": [
                bl,
                "--background",
                "--factory-startup",
                "--python-exit-code",
                "1",
                "--python",
                str(proj / "tools/blender/conform.py"),
                "--",
                str(meta["recipe_path"]),
                *art_args,
            ],
            "needs_blender": True,
        },
        {
            "step": "masks_eyes",
            "scripts": [proj / "tools/blender/gen_masks.py", proj / "tools/blender/gen_eyes.py"],
            "inputs": [lod_blend],
            "outputs": [work / "masks" / f"{rid}_masks_done.json"],
            "params": rec.get("masks", {}),
            "cmd": [
                bl,
                "--background",
                "--factory-startup",
                "--python-exit-code",
                "1",
                "--python",
                str(proj / "tools/blender/gen_masks.py"),
                "--",
                str(meta["recipe_path"]),
                *art_args,
            ],
            "needs_blender": True,
        },
        {
            "step": "skin",
            "scripts": [proj / "tools/blender/skin_transfer.py", proj / "tools/blender/secondary_bones.py"],
            "inputs": [lod_blend],
            "outputs": [skin_blend],
            "params": {**rec.get("skin", {}), "_extra_bones": extra_bones_override or {}},
            "cmd": [
                bl,
                "--background",
                "--factory-startup",
                "--python-exit-code",
                "1",
                "--python",
                str(proj / "tools/blender/skin_transfer.py"),
                "--",
                str(meta["recipe_path"]),
                *rig_args,
                *extra_bones_args,
                *art_args,
            ],
            "needs_blender": True,
        },
        {
            "step": "export_split",
            "scripts": [proj / "tools/blender/export_gltf.py"],
            "inputs": [skin_blend],
            "outputs": [out_glb],
            "params": {"id": rid, "slot": rec["slot"]},
            "cmd": [
                bl,
                "--background",
                "--factory-startup",
                "--python-exit-code",
                "1",
                "--python",
                str(proj / "tools/blender/export_gltf.py"),
                "--",
                str(meta["recipe_path"]),
                *art_args,
            ],
            "needs_blender": True,
        },
        {
            "step": "qa_static_matrix",
            "scripts": [proj / "tools/asset_check/check_glb.py"],
            "inputs": [out_glb],
            "outputs": [qa_json],
            "params": {"slot": rec["slot"], "lod0": rec.get("lod0", {})},
            "cmd": [
                py,
                "-B",
                str(proj / "tools/asset_check/check_glb.py"),
                str(out_glb),
                "--kind",
                "part",
                "--slot",
                rec["slot"],
                "--pipeline",
                str(pipeline_json),
                "--out",
                str(qa_json),
            ],
            "needs_blender": False,
        },
    ]

    for spec in specs:
        bv = blender_version if spec["needs_blender"] else "none"
        stamp_path = work / "cache" / f"{spec['step']}.stamp.json"
        stamp = pc.compute_step_stamp(
            step_id=spec["step"],
            step_params=spec["params"],
            input_files=spec["inputs"],
            entry_scripts=spec["scripts"],
            project_root=proj,
            blender_version=bv,
        )
        spec["stamp_path"] = stamp_path
        spec["stamp"] = stamp
        spec["missing_scripts"] = [
            s.relative_to(proj).as_posix() for s in spec["scripts"] if not s.exists()
        ]
        spec["cached"] = pc.is_cache_hit(stamp_path, stamp, spec["outputs"])
    return specs


def _collect_character_part_paths(char_recipe: dict[str, Any]) -> list[pathlib.Path]:
    parts_cfg = char_recipe.get("parts", {})
    out: list[pathlib.Path] = []
    for key in ("body", "head", "hair", "headgear", "top", "bottom", "shoes"):
        val = parts_cfg.get(key)
        if isinstance(val, str) and val:
            out.append(pathlib.Path(val))
        elif isinstance(val, list):
            out.extend(pathlib.Path(x) for x in val if isinstance(x, str) and x)
    return out


def _build_character_plan(
    loaded: dict[str, Any],
    blender_bin: pathlib.Path | None,
    blender_version: str,
    art_source_override: str | None = None,
) -> list[dict[str, Any]]:
    rec = loaded["recipe"]
    meta = loaded["meta"]
    proj = pathlib.Path(meta["project_root"])
    work = pathlib.Path(meta["work_dir"])
    out_dir = pathlib.Path(rec["export"]["out_dir"])
    rig_id = rec["skeleton"]["rig_id"]
    part_paths = _collect_character_part_paths(rec)

    bl = str(blender_bin) if blender_bin else "blender"
    py = sys.executable
    pipeline_json = _resolve_pipeline_json(rec, proj)

    rig_glb = out_dir / f"{rig_id}.glb"
    anim_blend = work / "anim" / f"{rig_id}_anims.blend"
    qa_json = work / "qa" / f"{rec['id']}_qa.json"
    scenario_cfg = rec.get("qa", {}).get("godot_scenario", {})
    scenario_name = scenario_cfg.get("name", "pilot_character")

    clips_cfg = rec.get("animations", {}).get("clips", {})
    clip_paths = [
        pathlib.Path(c["path"])
        for c in clips_cfg.values()
        if isinstance(c, dict) and c.get("path")
    ]
    props_cfg = rec.get("equipped_props", {})
    prop_paths = [
        pathlib.Path(p["glb"])
        for p in props_cfg.values()
        if isinstance(p, dict) and p.get("glb")
    ]
    skel_source = pathlib.Path(rec["skeleton"]["source"])

    # 彙整所有需取得的原始素材與缺檔參考積分（含各部件 raw_glb、道具 GLB 與 Tripo 動作）
    acquire_inputs: list[pathlib.Path] = [skel_source, *prop_paths]
    part_fit_blends: list[pathlib.Path] = []
    part_lod_blends: list[pathlib.Path] = []
    part_masks_dones: list[pathlib.Path] = []
    part_skin_blends: list[pathlib.Path] = []
    est_missing_credits = 0
    for pp in part_paths:
        if not pp.exists():
            acquire_inputs.append(pp)
            continue
        part_loaded = pr.load_recipe(pp, project_root=proj, art_source_override=art_source_override)
        part_rec = part_loaded["recipe"]
        part_work = pathlib.Path(part_loaded["meta"]["work_dir"])
        part_fit_blends.append(part_work / "fit" / f"{part_rec['id']}.blend")
        part_lod_blends.append(part_work / "lod" / f"{part_rec['id']}_lod0.blend")
        part_masks_dones.append(part_work / "masks" / f"{part_rec['id']}_masks_done.json")
        part_skin_blends.append(part_work / "skin" / f"{part_rec['id']}_skinned.blend")
        raw_glb_str = part_rec.get("source", {}).get("raw_glb")
        if raw_glb_str:
            raw_glb_p = pathlib.Path(raw_glb_str)
            acquire_inputs.append(raw_glb_p)
            if not raw_glb_p.exists():
                est_missing_credits += _estimate_tripo_credits(part_rec)
    for clip_cfg in clips_cfg.values():
        if not isinstance(clip_cfg, dict) or not clip_cfg.get("path"):
            continue
        cp = pathlib.Path(clip_cfg["path"])
        acquire_inputs.append(cp)
        if not cp.exists():
            est_missing_credits += _estimate_clip_credits(clip_cfg)

    specs: list[dict[str, Any]] = [
        {
            "step": "prep_ref",
            "scripts": [proj / "tools/tripo/split_sheet.py", proj / "tools/tripo/check_pose.py"],
            "inputs": part_paths,
            "outputs": [work / "parts_prep.done.json"],
            "params": {"parts": [p.as_posix() for p in part_paths]},
            "cmd": None,
            "delegate_parts": True,
            "needs_blender": False,
        },
        {
            "step": "acquire",
            "scripts": [proj / "tools/tripo/fetch_model.py"],
            "inputs": acquire_inputs,
            "outputs": acquire_inputs,
            "params": {
                "skeleton_source": skel_source.as_posix(),
                "parts_count": len(part_paths),
                "est_credits": est_missing_credits,
            },
            "cmd": None,
            "manual_acquire": True,
            "needs_blender": False,
        },
        {
            "step": "review_raw",
            "scripts": [proj / "tools/blender/review_render.py"],
            "inputs": part_paths,
            "outputs": [work / "parts_review.done.json"],
            "params": {"parts": [p.as_posix() for p in part_paths]},
            "cmd": None,
            "delegate_parts": True,
            "needs_blender": True,
        },
        {
            "step": "normalize_fit",
            "scripts": [proj / "tools/blender/normalize.py", proj / "tools/blender/fit_part.py"],
            "inputs": part_paths,
            "outputs": [work / "parts_fit.done.json"],
            "params": {"height_m": rec["height_m"]},
            "cmd": None,
            "delegate_parts": True,
            "needs_blender": True,
        },
        {
            "step": "conform_bake",
            "scripts": [proj / "tools/blender/conform.py"],
            "inputs": [*part_paths, *part_fit_blends],
            "outputs": [work / "parts_lod.done.json"],
            "params": {"parts": [p.as_posix() for p in part_paths]},
            "cmd": None,
            "delegate_parts": True,
            "needs_blender": True,
        },
        {
            "step": "masks_eyes",
            "scripts": [proj / "tools/blender/gen_masks.py", proj / "tools/blender/gen_eyes.py"],
            "inputs": [*part_paths, *part_lod_blends],
            "outputs": [work / "parts_masks.done.json"],
            "params": {"parts": [p.as_posix() for p in part_paths]},
            "cmd": None,
            "delegate_parts": True,
            "needs_blender": True,
        },
        {
            "step": "skin",
            "scripts": [proj / "tools/blender/skin_transfer.py", proj / "tools/blender/secondary_bones.py"],
            "inputs": [skel_source, *part_paths, *part_lod_blends],
            "outputs": [work / "parts_skin.done.json"],
            "params": rec["skeleton"],
            "cmd": None,
            "delegate_parts": True,
            "needs_blender": True,
        },
        {
            "step": "anim_build",
            "scripts": (
                [
                    proj / "tools/blender/retarget_tripo.py",
                    proj / "tools/blender/retarget_anim.py",
                    proj / "tools/blender/pose_fix.py",
                    proj / "tools/blender/secondary_bones.py",
                ]
                if any(
                    isinstance(c, dict) and c.get("source_type") == "tripo_anim_glb"
                    for c in clips_cfg.values()
                )
                else [
                    proj / "tools/blender/retarget_anim.py",
                    proj / "tools/blender/pose_fix.py",
                    proj / "tools/blender/secondary_bones.py",
                ]
            ),
            "inputs": [skel_source, *clip_paths, *part_skin_blends],
            "outputs": [anim_blend],
            "params": {
                "animations": rec.get("animations", {}),
                "sockets": rec.get("skeleton", {}).get("sockets", []),
                "extra_bones": rec.get("skeleton", {}).get("extra_bones", {}),
            },
            "cmd": [
                bl,
                "--background",
                "--factory-startup",
                "--python-exit-code",
                "1",
                "--python",
                str(proj / "tools/blender/pose_fix.py"),
                "--",
                str(meta["recipe_path"]),
                *(["--art-source", art_source_override] if art_source_override else []),
            ],
            "needs_blender": True,
        },
        {
            "step": "export_split",
            "scripts": [proj / "tools/blender/export_gltf.py", proj / "tools/blender/prep_prop.py"],
            "inputs": [anim_blend, *part_skin_blends, *part_masks_dones, *prop_paths],
            "outputs": [rig_glb, out_dir / "character_manifest.json"],
            "params": {
                "export": rec.get("export", {}),
                "equipped_props": props_cfg,
            },
            "cmd": [
                bl,
                "--background",
                "--factory-startup",
                "--python-exit-code",
                "1",
                "--python",
                str(proj / "tools/blender/export_gltf.py"),
                "--",
                str(meta["recipe_path"]),
                *(["--art-source", art_source_override] if art_source_override else []),
            ],
            "needs_blender": True,
        },
        {
            "step": "qa_static_matrix",
            "scripts": [proj / "tools/asset_check/check_glb.py"],
            "inputs": [rig_glb, out_dir / "character_manifest.json", work / "export" / "export_report.json"],
            "outputs": [qa_json],
            "params": rec.get("qa", {}),
            "cmd": [
                py,
                "-B",
                str(proj / "tools/asset_check/check_glb.py"),
                str(out_dir),
                "--kind",
                "character",
                "--pipeline",
                str(pipeline_json),
                "--export-report",
                str(work / "export" / "export_report.json"),
                "--out",
                str(qa_json),
            ],
            "needs_blender": False,
        },
        {
            "step": "qa_godot",
            "scripts": [proj / "autotest" / f"{scenario_name}.gd"],
            "inputs": [rig_glb, out_dir / "character_manifest.json", *part_skin_blends, *part_masks_dones],
            "outputs": [proj / ".artifacts" / scenario_name / "result.json"],
            "params": scenario_cfg,
            "cmd": [
                os.environ.get("GODOT_BIN", DEFAULT_GODOT),
                "--path",
                str(proj),
                "--",
                f"--autotest={scenario_name}",
            ],
            "needs_blender": False,
        },
    ]

    for spec in specs:
        bv = blender_version if spec["needs_blender"] else "none"
        stamp_path = work / "cache" / f"{spec['step']}.stamp.json"
        stamp = pc.compute_step_stamp(
            step_id=spec["step"],
            step_params=spec["params"],
            input_files=spec["inputs"],
            entry_scripts=spec["scripts"],
            project_root=proj,
            blender_version=bv,
        )
        spec["stamp_path"] = stamp_path
        spec["stamp"] = stamp
        spec["missing_scripts"] = [
            s.relative_to(proj).as_posix() for s in spec["scripts"] if not s.exists()
        ]
        spec["cached"] = pc.is_cache_hit(stamp_path, stamp, spec["outputs"])
    return specs


def build_plan(
    loaded: dict[str, Any],
    blender_override: str | None = None,
    art_source_override: str | None = None,
    rig_source_override: str | None = None,
    extra_bones_override: dict[str, Any] | None = None,
) -> tuple[list[dict[str, Any]], str]:
    blender_bin = pc.resolve_blender_bin(blender_override)
    blender_version = pc.detect_blender_version(blender_bin)
    kind = loaded["recipe"]["kind"]
    if kind == "part":
        return (
            _build_part_plan(
                loaded,
                blender_bin,
                blender_version,
                art_source_override=art_source_override,
                rig_source_override=rig_source_override,
                extra_bones_override=extra_bones_override,
            ),
            blender_version,
        )
    return (
        _build_character_plan(loaded, blender_bin, blender_version, art_source_override),
        blender_version,
    )


def run_pipeline(
    recipe_path: pathlib.Path,
    dry_run: bool = False,
    only: str | None = None,
    start_from: str | None = None,
    force: bool = False,
    art_source_override: str | None = None,
    blender_override: str | None = None,
    rig_source_override: str | None = None,
    extra_bones_override: dict[str, Any] | None = None,
) -> int:
    loaded = pr.load_recipe(recipe_path, art_source_override=art_source_override)
    rec = loaded["recipe"]
    meta = loaded["meta"]
    order = PART_STEP_ORDER if rec["kind"] == "part" else CHARACTER_STEP_ORDER
    selected = set(_select_steps(order, only, start_from))
    plan, blender_version = build_plan(
        loaded,
        blender_override,
        art_source_override,
        rig_source_override=rig_source_override,
        extra_bones_override=extra_bones_override,
    )

    log(
        f"id={rec['id']} kind={rec['kind']} worktree={meta['worktree_name']} "
        f"blender='{blender_version}'"
    )
    log(f"art_source={meta['art_source']}")
    log(f"work_dir={meta['work_dir']}")

    proj = pathlib.Path(meta["project_root"])
    for spec in plan:
        step = spec["step"]
        if step not in selected:
            continue
        if not dry_run:
            bv = blender_version if spec["needs_blender"] else "none"
            spec["stamp"] = pc.compute_step_stamp(
                step_id=step,
                step_params=spec["params"],
                input_files=spec["inputs"],
                entry_scripts=spec["scripts"],
                project_root=proj,
                blender_version=bv,
            )
            spec["cached"] = pc.is_cache_hit(spec["stamp_path"], spec["stamp"], spec["outputs"])
        status = "CACHED" if (spec["cached"] and not force) else "RUN"
        missing_acquire: list[pathlib.Path] = []
        if spec["missing_scripts"]:
            status = f"PENDING_SCRIPTS({','.join(spec['missing_scripts'])})"
        elif spec.get("manual_acquire"):
            missing_acquire = [p for p in spec["inputs"] if not p.exists()]
            if missing_acquire:
                est = spec["params"].get("est_credits", 0)
                status = f"NEED_USER_ACQUIRE(missing={len(missing_acquire)},est_credits={est})"
            else:
                status = "READY"

        key_short = spec["stamp"]["cache_key"][:12]
        log(f"  [{step:<16}] {status:<44} key={key_short}")

        if dry_run:
            if missing_acquire:
                for mp in missing_acquire:
                    log(f"      missing: {mp}")
            if spec.get("cmd"):
                log(f"      cmd: {' '.join(spec['cmd'])}")
            continue

        if spec["cached"] and not force:
            continue

        if spec.get("manual_acquire"):
            missing_in = [p for p in spec["inputs"] if not p.exists()]
            if missing_in:
                log("  !! 缺少原始資產，禁止自動扣點，請使用者確認並取得以下檔案後重跑：")
                for p in missing_in:
                    log(f"     - {p}")
                if spec["params"].get("est_credits"):
                    log(f"     參考 Tripo 積分：{spec['params']['est_credits']}")
                return 3
            pc.write_stamp(spec["stamp_path"], spec["stamp"])
            continue

        if spec["missing_scripts"]:
            log(f"  !! 步驟 {step} 缺少尚未實作之腳本：{spec['missing_scripts']}（排於後續工作包）")
            return 2

        if spec.get("delegate_parts"):
            skel_src_str = rec.get("skeleton", {}).get("source") if step == "skin" else None
            eb_override = rec.get("skeleton", {}).get("extra_bones") if step == "skin" else None
            for part_path in _collect_character_part_paths(rec):
                if not part_path.exists():
                    log(f"  !! 找不到部件配方：{part_path}")
                    return 2
                code = run_pipeline(
                    part_path,
                    dry_run=False,
                    only=step,
                    force=force,
                    art_source_override=art_source_override,
                    blender_override=blender_override,
                    rig_source_override=skel_src_str,
                    extra_bones_override=eb_override,
                )
                if code != 0:
                    return code
            marker = spec["outputs"][0]
            marker.parent.mkdir(parents=True, exist_ok=True)
            marker.write_text(
                json.dumps({"step": step, "status": "ok"}, ensure_ascii=False, indent=2) + "\n",
                encoding="utf-8",
            )
            pc.write_stamp(spec["stamp_path"], spec["stamp"])
            continue

        if spec.get("cmd"):
            # qa_godot 前先無頭匯入，確保新匯出的 .glb 與無損遮罩 .import 生效
            if step == "qa_godot":
                godot_bin = os.environ.get("GODOT_BIN", DEFAULT_GODOT)
                imp = subprocess.run([godot_bin, "--headless", "--path", str(meta["project_root"]), "--import"], check=False)
                if imp.returncode != 0:
                    log(f"  !! qa_godot 前置匯入失敗（exit={imp.returncode}）")
                    return imp.returncode
            proc = subprocess.run(spec["cmd"], check=False)
            if proc.returncode != 0:
                log(f"  !! 步驟 {step} 失敗（exit={proc.returncode}）")
                return proc.returncode
            if step == "qa_godot":
                modes = spec.get("params", {}).get("modes", [])
                if isinstance(modes, list) and "outfit_matrix" in modes:
                    mat_cmd = [*spec["cmd"], "--outfit_matrix=1"]
                    mat_proc = subprocess.run(mat_cmd, check=False)
                    if mat_proc.returncode != 0:
                        log(f"  !! qa_godot outfit_matrix 失敗（exit={mat_proc.returncode}）")
                        return mat_proc.returncode
            missing_out = [p for p in spec["outputs"] if not p.exists()]
            if missing_out:
                log(f"  !! 步驟 {step} 結束但缺少預期輸出：{missing_out}")
                return 1
            pc.write_stamp(spec["stamp_path"], spec["stamp"])

    log("完成" + ("（dry-run）" if dry_run else ""))
    return 0


def parse_args(argv: list[str]) -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Echo of Gjallarhorn 3D 資產管線總控")
    parser.add_argument("recipe", help="配方 JSON 路徑（part 或 character）")
    parser.add_argument("--dry-run", action="store_true", help="只印出計畫與快取狀態，不實際執行")
    parser.add_argument("--only", default=None, help="只執行逗號分隔的指定步驟")
    parser.add_argument("--from", dest="start_from", default=None, help="從指定步驟開始往下執行")
    parser.add_argument("--force", action="store_true", help="忽略快取強制重跑")
    parser.add_argument("--art-source", default=None, help="原始檔目錄（預設用環境變數 EG_ART_SOURCE）")
    parser.add_argument("--blender", default=None, help="覆寫 Blender 執行檔路徑")
    return parser.parse_args(argv)


def main(argv: list[str] | None = None) -> int:
    args = parse_args(sys.argv[1:] if argv is None else argv)
    try:
        return run_pipeline(
            recipe_path=pathlib.Path(args.recipe),
            dry_run=args.dry_run,
            only=args.only,
            start_from=args.start_from,
            force=args.force,
            art_source_override=args.art_source,
            blender_override=args.blender,
        )
    except pr.ArtSourceError as error:
        log(str(error))
        return 2


if __name__ == "__main__":
    sys.exit(main())
