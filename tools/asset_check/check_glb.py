"""實體 .glb C 層硬閘門與 8acba42 動作基線不退步體檢器。

用法：
    python -B tools/asset_check/check_glb.py <file.glb 或目錄>
        --kind <character|part|prop> [--slot <slot>]
        [--pipeline pipelines/p1_player.json]
        [--export-report <report.json>]
        [--out <qa_report.json>]
"""

import argparse
import json
import pathlib
import re
import sys
from typing import Any

sys.dont_write_bytecode = True

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import glb_reader as gr  # noqa: E402

FORBIDDEN_NODE_PATTERNS = (
    re.compile(r"(?i)(-col|_col|^ucx_)"),
    re.compile(r"\.\d{3}$"),
    re.compile(r"(?i)^icosphere$"),
)


def _find_project_root(start: pathlib.Path) -> pathlib.Path | None:
    cur = start.resolve()
    if cur.is_file():
        cur = cur.parent
    for cand in (cur, *cur.parents):
        if (cand / "project.godot").exists():
            return cand
    return None


def load_forbidden_names(project_root: pathlib.Path | None) -> list[str]:
    if project_root is None:
        return []
    path = project_root / "tools/gates/forbidden_names.txt"
    if not path.is_file():
        return []
    out: list[str] = []
    for raw in path.read_text(encoding="utf-8").splitlines():
        line = raw.strip()
        if line and not line.startswith("#"):
            out.append(line)
    return out


def find_forbidden_name_hits(texts: list[str], names: list[str]) -> list[str]:
    hits: list[str] = []
    for text in texts:
        if not text:
            continue
        for name in names:
            if any("A" <= c <= "Z" or "a" <= c <= "z" for c in name):
                pat = rf"(?i)(?<![A-Za-z0-9_]){re.escape(name)}(?![A-Za-z0-9_])"
                if re.search(pat, text):
                    hits.append(f"{text} 命中禁用名 {name}")
            elif name in text:
                hits.append(f"{text} 命中禁用名 {name}")
    return hits


def check_mask_import_files(directory: pathlib.Path) -> list[dict[str, str]]:
    """檢查同目錄下所有 *_mask_*.png.import（或 mask_*.png.import）是否為無損且禁止 VRAM 壓縮。"""
    issues: list[dict[str, str]] = []
    for png in sorted(directory.glob("*mask*.png")):
        imp = png.with_suffix(".png.import")
        if not imp.is_file():
            continue
        text = imp.read_text(encoding="utf-8", errors="ignore")
        checks = {
            "compress/mode=0": "compress/mode=0" in text,
            "mipmaps/generate=false": "mipmaps/generate=false" in text,
            "detect_3d/compress_to=0": "detect_3d/compress_to=0" in text,
        }
        bad = [k for k, ok in checks.items() if not ok]
        if bad:
            issues.append(
                {
                    "severity": "FAIL",
                    "check": "mask_import_preset",
                    "detail": f"{imp.name} 未鎖定無損設定，缺少：{', '.join(bad)}",
                }
            )
    return issues


def check_baseline_regression(
    export_report: dict[str, Any],
    baseline_cfg: dict[str, Any],
) -> list[dict[str, str]]:
    """對照 8acba42 實測基線，檢查既有動作與安全底線是否退步。"""
    issues: list[dict[str, str]] = []
    tol = float(baseline_cfg.get("noise_tol_pct", 0.5))
    base_clips = baseline_cfg.get("clips", {})
    hard = baseline_cfg.get("hard_limits", {})
    clips = export_report.get("clips", {})

    for clip_name, entry in clips.items():
        if not isinstance(entry, dict):
            continue
        check_after = entry.get("check_after", {})
        leg_poke = entry.get("leg_poke", {})
        fix_info = entry.get("fix", {})

        travel_yaw = fix_info.get("travel_yaw_deg")
        if travel_yaw is not None:
            ay = abs(float(travel_yaw))
            if ay > float(hard.get("max_travel_yaw_deg_fail", 30.0)):
                issues.append(
                    {
                        "severity": "FAIL",
                        "check": f"travel_yaw:{clip_name}",
                        "detail": f"移動方向偏離 {ay:.1f}° > 30°（疑為倒退或側移片段）",
                    }
                )
            elif ay > float(hard.get("max_travel_yaw_deg_pass", 15.0)):
                issues.append(
                    {
                        "severity": "WARN",
                        "check": f"travel_yaw:{clip_name}",
                        "detail": f"移動方向偏離 {ay:.1f}°（15°～30°）",
                    }
                )

        staff_hits = check_after.get("staff_hits")
        if isinstance(staff_hits, dict):
            hits = int(staff_hits.get("hit_frames", 0))
        elif isinstance(staff_hits, (int, float)):
            hits = int(staff_hits)
        else:
            hits = 0
        if hits >= int(hard.get("max_staff_hits_fail", 3)):
            issues.append(
                {
                    "severity": "FAIL",
                    "check": f"staff_hits:{clip_name}",
                    "detail": f"杖穿模 {hits} 格（硬門檻 < 3）",
                }
            )
        elif hits > int(hard.get("max_staff_hits_pass", 0)):
            issues.append(
                {
                    "severity": "WARN",
                    "check": f"staff_hits:{clip_name}",
                    "detail": f"杖邊緣輕擦 {hits} 格",
                }
            )

        base = base_clips.get(clip_name)
        if not isinstance(base, dict):
            continue

        arm_cloth = check_after.get("arm_in_cloth")
        if isinstance(arm_cloth, dict) and "max_pct" in arm_cloth:
            cur_arm = float(arm_cloth["max_pct"])
            if cur_arm > float(base["arm_in_cloth_max_pct"]) + tol:
                issues.append(
                    {
                        "severity": "FAIL",
                        "check": f"baseline_arm_in_cloth:{clip_name}",
                        "detail": (
                            f"arm_in_cloth 最大格 {cur_arm:.2f}% 差於 8acba42 基線 "
                            f"{base['arm_in_cloth_max_pct']}% (+{tol}%)"
                        ),
                    }
                )

        if isinstance(leg_poke, dict):
            for field, base_key in (
                ("avg_pct", "leg_poke_avg_pct"),
                ("max_pct", "leg_poke_max_pct"),
                ("stretch_over_1_5_max_pct", "stretch_over_1_5_max_pct"),
            ):
                if field in leg_poke and base_key in base:
                    val = float(leg_poke[field])
                    if val > float(base[base_key]) + tol:
                        issues.append(
                            {
                                "severity": "FAIL",
                                "check": f"baseline_{field}:{clip_name}",
                                "detail": f"{field}={val:.2f}% 差於 8acba42 基線 {base[base_key]}% (+{tol}%)",
                            }
                        )
    return issues


def evaluate_glb(
    glb_path: pathlib.Path,
    kind: str,
    slot: str | None = None,
    pipeline_cfg: dict[str, Any] | None = None,
    forbidden_names: list[str] | None = None,
    check_dir_masks: bool = True,
) -> dict[str, Any]:
    stats = gr.inspect_glb(glb_path, check_weights=True)
    cfg = pipeline_cfg or {}
    budget = cfg.get("budget", {})
    pbr_rules = cfg.get("pbr_rules", {})
    rig_rules = cfg.get("rig_rules", {})
    issues: list[dict[str, str]] = []

    def add(severity: str, check: str, detail: str) -> None:
        issues.append({"severity": severity, "check": check, "detail": detail})

    # 1. 殘留燈光／攝影機／非法節點名
    if stats["cameras_count"] > 0:
        add("FAIL", "no_cameras", f"殘留 {stats['cameras_count']} 個攝影機")
    if stats["has_lights"]:
        add("FAIL", "no_lights", "殘留 KHR_lights_punctual 燈光")
    if stats["nan_bounds"] > 0:
        add("FAIL", "no_nan", f"發現 {stats['nan_bounds']} 處 NaN／Inf 頂點包圍盒")

    keep_scale = float(rig_rules.get("keep_scale", 0.01))
    for nd in stats["nodes"]:
        name = nd["name"]
        for pat in FORBIDDEN_NODE_PATTERNS:
            if pat.search(name):
                add("FAIL", "clean_naming", f"節點名違反潔淨規範：{name}")
                break
        if nd["has_mesh"] and not nd["has_skin"]:
            sx, sy, sz = nd["local_scale"]
            if max(abs(sx - 1.0), abs(sy - 1.0), abs(sz - 1.0)) > 0.01:
                add("FAIL", "apply_transforms", f"靜態網格 {name} 未套用縮放：{nd['local_scale']}")
        elif nd["has_mesh"] and nd["has_skin"]:
            sx, sy, sz = nd["local_scale"]
            is_unit = max(abs(sx - 1.0), abs(sy - 1.0), abs(sz - 1.0)) <= 0.01
            is_mixamo = max(abs(sx - keep_scale), abs(sy - keep_scale), abs(sz - keep_scale)) <= 0.002
            if not (is_unit or is_mixamo):
                add("FAIL", "apply_transforms", f"蒙皮網格 {name} 縮放異常：{nd['local_scale']}")

    # 2. 面數預算
    tris = int(stats["tris_total"])
    if kind == "character" and tris > 0:
        lo, hi = budget.get("character_lod0_tris", [25000, 42000])
        if tris > hi:
            add("FAIL", "tris_budget", f"角色總面數 {tris} 超過上限 {hi}")
        elif tris < lo:
            add("WARN", "tris_budget", f"角色總面數 {tris} 低於區間下限 {lo}")
    elif kind == "part" and slot:
        bmap = budget.get("parts_lod0_tris", {})
        if slot in bmap:
            lo, hi = bmap[slot]
            if tris > hi:
                add("FAIL", "tris_budget", f"部件 {slot} 面數 {tris} 超過上限 {hi}")
            elif tris < lo:
                add("WARN", "tris_budget", f"部件 {slot} 面數 {tris} 低於區間下限 {lo}")
    elif kind == "prop" and slot:
        pmap = budget.get("props_lod0_tris", {})
        if slot in pmap:
            lo, hi = pmap[slot]
            if tris > hi:
                add("FAIL", "tris_budget", f"物件 {slot} 面數 {tris} 超過上限 {hi}")

    # 3. 身高與原點（角色）
    if kind == "character":
        target_h = float(rig_rules.get("height_m", 1.70))
        tol_h = float(rig_rules.get("height_tol_m", 0.05))
        head_y = stats.get("head_top_y_m")
        if head_y is not None:
            if abs(head_y - target_h) > tol_h:
                add("FAIL", "character_height", f"HeadTop_End 高度 {head_y:.3f} m 偏離 {target_h} ± {tol_h} m")
        elif stats["bounds_gltf_y_up"] is not None:
            h = float(stats["bounds_gltf_y_up"]["size"][1])
            if abs(h - target_h) > tol_h + 0.15:
                add("WARN", "character_height", f"包圍盒高度 {h:.3f} m（無 HeadTop_End 骨）")

    # 4. 蒙皮權重（嚴格 <= 4 骨、和 = 1、0 未綁）
    for m in stats["meshes"]:
        if m["has_extra_joints"] or m["max_influences"] > 4:
            add("FAIL", "max_influences", f"網格 {m['name']} 每頂點骨骼數 > 4（存在 JOINTS_1）")
        if m["unweighted_verts"] > 0:
            add("FAIL", "unweighted_verts", f"網格 {m['name']} 有 {m['unweighted_verts']} 個未綁權重頂點")
        if m["bad_weight_sum_verts"] > 0:
            add("FAIL", "weight_normalize", f"網格 {m['name']} 有 {m['bad_weight_sum_verts']} 個權重總和 != 1")

    # 5. 材質數與 PBR 貼圖
    allowed_special = set(budget.get("allowed_special_materials", ["mat_crystal_emissive", "mat_glass_liquid"]))
    if kind == "part" and len(stats["materials"]) > int(budget.get("max_materials_per_part", 1)):
        add("FAIL", "material_count", f"部件材質數 {len(stats['materials'])} 超過上限 1")
    elif kind == "prop":
        max_pm = int(budget.get("max_materials_prop", 2))
        if len(stats["materials"]) > max_pm:
            add("FAIL", "material_count", f"物件材質數 {len(stats['materials'])} 超過上限 {max_pm}")
        elif len(stats["materials"]) == 2:
            mnames = {m["name"] for m in stats["materials"]}
            if not (mnames & allowed_special):
                add("WARN", "special_material_name", f"2 個材質但未使用標準特材名 {sorted(allowed_special)}：{sorted(mnames)}")

    tex_map = budget.get("tex_px", {})
    max_tex = int(tex_map.get(slot, 2048)) if slot else 2048
    ao_floor = float(pbr_rules.get("ao_floor", 0.4))
    skin_rough_min = float(pbr_rules.get("skin_roughness_min", 0.55))
    norm_b_min = float(pbr_rules.get("normal_blue_mean_min", 0.7))
    dark_warn = float(pbr_rules.get("delight_black_frac_warn", 0.03))

    for im in stats["images"]:
        if not im.get("analyzed"):
            continue
        if max(im["width"], im["height"]) > max_tex:
            add("FAIL", "texture_size", f"貼圖 {im['name']} ({im['width']}x{im['height']}) 超過上限 {max_tex}")
        if im["role"] == "normal" and im.get("normal_b_mean", 1.0) < norm_b_min:
            add("FAIL", "normal_space", f"法線貼圖 {im['name']} B 均值 {im['normal_b_mean']} < {norm_b_min}")
        if im["role"] == "orm":
            below = float(im.get("ao_below_0_4_frac", 0.0))
            if below > 0.01:
                add("FAIL", "ao_floor", f"ORM {im['name']} 有 {below * 100:.1f}% 像素 AO < {ao_floor}")
            mname_low = im.get("material", "").lower()
            if (slot == "body_head" or "body" in mname_low) and im.get("roughness_median", 1.0) < skin_rough_min:
                add(
                    "WARN",
                    "skin_roughness",
                    f"身體 ORM {im['name']} 粗糙度中位數 {im['roughness_median']} < {skin_rough_min}（需靠 shader roughness_min 鎖定）",
                )
        if im["role"] == "base_color":
            dark = float(im.get("dark_v_lt_0_05_frac", 0.0))
            if dark > dark_warn:
                add("WARN", "delight_check", f"BaseColor {im['name']} 極暗像素佔 {dark * 100:.1f}%（確認非烘死陰影）")

    # 6. 同目錄遮罩 .import 無損檢查
    if check_dir_masks and glb_path.parent.is_dir():
        issues.extend(check_mask_import_files(glb_path.parent))

    # 7. 原創性禁用名稱
    if forbidden_names:
        texts = (
            [glb_path.name]
            + [n["name"] for n in stats["nodes"]]
            + [m["name"] for m in stats["meshes"]]
            + [m["name"] for m in stats["materials"]]
        )
        for hit in find_forbidden_name_hits(texts, forbidden_names):
            add("FAIL", "forbidden_names", hit)

    fail_count = sum(1 for i in issues if i["severity"] == "FAIL")
    warn_count = sum(1 for i in issues if i["severity"] == "WARN")
    return {
        "file": glb_path.resolve().as_posix(),
        "kind": kind,
        "slot": slot,
        "status": "FAIL" if fail_count > 0 else ("WARN" if warn_count > 0 else "PASS"),
        "fail_count": fail_count,
        "warn_count": warn_count,
        "summary": {
            "bytes": stats["bytes"],
            "tris_total": stats["tris_total"],
            "verts_total": stats["verts_total"],
            "bone_count": stats["bone_count"],
            "materials_count": len(stats["materials"]),
            "images_count": len(stats["images"]),
            "animations": stats["animations"],
            "head_top_y_m": stats["head_top_y_m"],
            "bounds_gltf_y_up": stats["bounds_gltf_y_up"],
        },
        "issues": issues,
    }


def parse_args(argv: list[str]) -> argparse.Namespace:
    p = argparse.ArgumentParser(description="實體 GLB C 層硬閘門與 8acba42 基線體檢器")
    p.add_argument("target", help=".glb 檔案或包含 .glb 的目錄")
    p.add_argument("--kind", choices=("character", "part", "prop"), required=True)
    p.add_argument("--slot", default=None, help="部件或物件槽位（如 body_head, hair, top, weapon, shield）")
    p.add_argument("--pipeline", default=None, help="pipelines/p1_player.json 路徑")
    p.add_argument("--export-report", default=None, help="選填：動作匯出報告 JSON，對照 8acba42 基線")
    p.add_argument("--out", default=None, help="輸出報告 JSON 路徑")
    return p.parse_args(argv)


def main(argv: list[str] | None = None) -> int:
    args = parse_args(sys.argv[1:] if argv is None else argv)
    target = pathlib.Path(args.target).resolve()
    proj = _find_project_root(pathlib.Path(__file__))
    pipe_cfg: dict[str, Any] = {}
    if args.pipeline:
        pipe_cfg = json.loads(pathlib.Path(args.pipeline).read_text(encoding="utf-8"))
    elif proj and (proj / "pipelines/p1_player.json").is_file():
        pipe_cfg = json.loads((proj / "pipelines/p1_player.json").read_text(encoding="utf-8"))
    forbidden = load_forbidden_names(proj)

    glb_files = sorted(target.glob("*.glb")) if target.is_dir() else [target]
    if not glb_files:
        print(f"[asset_check] 找不到 .glb：{target}", file=sys.stderr)
        return 2

    reports = [
        evaluate_glb(glb, kind=args.kind, slot=args.slot, pipeline_cfg=pipe_cfg, forbidden_names=forbidden)
        for glb in glb_files
    ]
    baseline_issues: list[dict[str, str]] = []
    if args.export_report:
        exp = json.loads(pathlib.Path(args.export_report).read_text(encoding="utf-8"))
        baseline_issues = check_baseline_regression(exp, pipe_cfg.get("qa_baseline", {}))

    total_fail = sum(r["fail_count"] for r in reports) + sum(1 for i in baseline_issues if i["severity"] == "FAIL")
    total_warn = sum(r["warn_count"] for r in reports) + sum(1 for i in baseline_issues if i["severity"] == "WARN")
    final = {
        "status": "FAIL" if total_fail > 0 else ("WARN" if total_warn > 0 else "PASS"),
        "fail_count": total_fail,
        "warn_count": total_warn,
        "files": reports,
        "baseline_issues": baseline_issues,
    }
    out_text = json.dumps(final, ensure_ascii=False, indent=2)
    if args.out:
        out_p = pathlib.Path(args.out)
        out_p.parent.mkdir(parents=True, exist_ok=True)
        out_p.write_text(out_text + "\n", encoding="utf-8")
    print(out_text)
    return 1 if total_fail > 0 else 0


if __name__ == "__main__":
    sys.exit(main())
