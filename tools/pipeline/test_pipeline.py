"""tools/pipeline 單元自測（不依賴 Blender、不觸發外部網路）。"""

import json
import pathlib
import sys
import tempfile

sys.dont_write_bytecode = True

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import cache as pc  # noqa: E402
import recipe as pr  # noqa: E402
import run as prun  # noqa: E402


def _make_sample_part(tmp: pathlib.Path, raw_exists: bool = True) -> pathlib.Path:
    raw = tmp / "raw_model.glb"
    if raw_exists:
        raw.write_bytes(b"glTF-dummy")
    doc = {
        "schema_version": "2.0",
        "kind": "part",
        "id": "hair_f_long_black",
        "slot": "hair",
        "gender": "f",
        "source": {
            "type": "tripo_multiview",
            "raw_glb": raw.as_posix(),
            "front_axis": "+x",
            "tripo_params": {
                "model_version": "v3.1-20260211",
                "texture_quality": "detailed",
                "geometry_quality": "standard",
                "pbr": True,
                "delight": True,
            },
        },
        "lod0": {"tris_budget": [4000, 8000], "tris_target": 7000, "tex_px": 1024},
    }
    p = tmp / "hair_f_long_black.json"
    p.write_text(json.dumps(doc, ensure_ascii=False, indent=2), encoding="utf-8")
    return p


def test_recipe_validation() -> None:
    # 合法 part 配方
    assert pr.validate_recipe(
        {
            "schema_version": "2.0",
            "kind": "part",
            "id": "top_robe_f",
            "slot": "top",
            "gender": "f",
            "source": {"type": "tripo_multiview"},
        }
    ) == []
    # 拒絕本輪未啟用的 prop / scene_chunk
    bad_prop = pr.validate_recipe({"schema_version": "2.0", "kind": "prop", "id": "weapon_a"})
    assert bad_prop and "prop" in bad_prop[0]
    # 拒絕 uv_backend 插槽
    bad_uv = pr.validate_recipe(
        {
            "schema_version": "2.0",
            "kind": "part",
            "id": "top_robe_f",
            "slot": "top",
            "gender": "f",
            "source": {},
            "lod0": {"uv_backend": "xatlas"},
        }
    )
    assert any("uv_backend" in e for e in bad_uv)
    # 拒絕 max_influences > 4
    bad_char = pr.validate_recipe(
        {
            "schema_version": "2.0",
            "kind": "character",
            "id": "player_f_mage",
            "pipeline": "p1_player",
            "gender": "f",
            "height_m": 1.7,
            "skeleton": {"max_influences": 6},
            "parts": {"body": "a", "head": "b"},
            "animations": {"clips": {"idle": {}}},
            "export": {},
            "qa": {},
        }
    )
    assert any("max_influences" in e for e in bad_char)


def test_worktree_isolation_and_vars() -> None:
    proj = pr.detect_project_root()
    with tempfile.TemporaryDirectory() as td:
        tmp = pathlib.Path(td)
        p = _make_sample_part(tmp)
        loaded = pr.load_recipe(p, project_root=proj, art_source_override=str(tmp / "art"))
        work_dir = loaded["meta"]["work_dir"]
        wt = pr.detect_worktree_name(proj)
        assert f"/_pipeline_work/{wt}/part/hair_f_long_black" in work_dir, work_dir


def test_recursive_import_hash_invalidation() -> None:
    """驗證改動被 import 的模組（如 pilot_pose.py）會自動使入口腳本快取失效。"""
    with tempfile.TemporaryDirectory() as td:
        fake_proj = pathlib.Path(td)
        (fake_proj / "project.godot").write_text("", encoding="utf-8")
        bl_dir = fake_proj / "tools" / "blender"
        bl_dir.mkdir(parents=True)
        helper = bl_dir / "pilot_pose.py"
        entry = bl_dir / "pilot_export.py"
        helper.write_text("VAL = 1\n", encoding="utf-8")
        entry.write_text("import pilot_pose\n", encoding="utf-8")

        deps = pc.collect_script_dependencies([entry], fake_proj)
        assert helper.resolve() in deps and entry.resolve() in deps

        s1 = pc.compute_step_stamp("export_split", {}, [], [entry], fake_proj, "Blender 5.2.2")
        helper.write_text("VAL = 2\n", encoding="utf-8")
        s2 = pc.compute_step_stamp("export_split", {}, [], [entry], fake_proj, "Blender 5.2.2")
        assert s1["cache_key"] != s2["cache_key"], "被 import 的子模組修改後快取必須失效"

        s3 = pc.compute_step_stamp("export_split", {}, [], [entry], fake_proj, "Blender 5.3.0")
        assert s2["cache_key"] != s3["cache_key"], "Blender 版本變更後快取必須失效"


def test_dry_run_and_manual_acquire_guard() -> None:
    proj = pr.detect_project_root()
    with tempfile.TemporaryDirectory() as td:
        tmp = pathlib.Path(td)
        p_ok = _make_sample_part(tmp, raw_exists=True)
        code = prun.run_pipeline(p_ok, dry_run=True, art_source_override=str(tmp / "art"))
        assert code == 0

        # 缺原始檔時，acquire 必須回傳 3（禁止自動扣點）
        (tmp / "sub").mkdir(exist_ok=True)
        p_missing = _make_sample_part(tmp / "sub", raw_exists=False)
        code_miss = prun.run_pipeline(
            p_missing, dry_run=False, only="acquire", art_source_override=str(tmp / "art")
        )
        assert code_miss == 3, f"預期離開碼 3，實際 {code_miss}"
        assert prun._estimate_tripo_credits(
            pr.load_recipe(p_missing, project_root=proj, art_source_override=str(tmp / "art"))["recipe"]
        ) == 40


def main() -> int:
    tests = [
        test_recipe_validation,
        test_worktree_isolation_and_vars,
        test_recursive_import_hash_invalidation,
        test_dry_run_and_manual_acquire_guard,
    ]
    for fn in tests:
        fn()
        print(f"[PASS] {fn.__name__}")
    print(f"[test_pipeline] 全部 {len(tests)} 項通過")
    return 0


if __name__ == "__main__":
    sys.exit(main())
