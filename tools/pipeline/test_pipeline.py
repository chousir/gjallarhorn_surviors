"""tools/pipeline 單元自測（不依賴 Blender、不觸發外部網路）。"""

import json
import os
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


def _make_art(tmp: pathlib.Path) -> str:
    """空的原始檔目錄（指定的目錄要存在，detect_art_source 才接受）。"""
    art = tmp / "art"
    art.mkdir(exist_ok=True)
    return str(art)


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
        loaded = pr.load_recipe(p, project_root=proj, art_source_override=_make_art(tmp))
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
        code = prun.run_pipeline(p_ok, dry_run=True, art_source_override=_make_art(tmp))
        assert code == 0

        # 缺原始檔時，acquire 必須回傳 3（禁止自動扣點）
        (tmp / "sub").mkdir(exist_ok=True)
        p_missing = _make_sample_part(tmp / "sub", raw_exists=False)
        code_miss = prun.run_pipeline(
            p_missing, dry_run=False, only="acquire", art_source_override=_make_art(tmp)
        )
        assert code_miss == 3, f"預期離開碼 3，實際 {code_miss}"
        assert prun._estimate_tripo_credits(
            pr.load_recipe(p_missing, project_root=proj, art_source_override=_make_art(tmp))["recipe"]
        ) == 40


def _art_source_error(override: str | None = None) -> str:
    """detect_art_source 的錯誤訊息；沒有報錯時是空字串。"""
    try:
        pr.detect_art_source(override)
    except pr.ArtSourceError as error:
        return str(error)
    return ""


def test_art_source_only_from_argument_or_env() -> None:
    """原始檔目錄只認參數與環境變數：都沒有或目錄不存在時報錯並說明要設什麼，不退回專案裡的 art_source/。"""
    saved = os.environ.pop(pr.ART_SOURCE_ENV, None)
    saved_dir = os.getcwd()
    try:
        with tempfile.TemporaryDirectory() as td:
            root = pathlib.Path(td)
            # 專案與 worktree 裡都有 art_source/ 也不能用。
            worktree = root / "repo" / ".claude" / "worktrees" / "wt"
            for folder in (root / "repo", worktree):
                (folder / "art_source").mkdir(parents=True)
                (folder / "project.godot").write_text("", encoding="utf-8")
            os.chdir(worktree)
            unset = _art_source_error()
            assert pr.ART_SOURCE_ENV in unset and "--art-source" in unset, unset
            os.environ[pr.ART_SOURCE_ENV] = "  "
            assert _art_source_error(), "空白等於沒設"
            os.environ[pr.ART_SOURCE_ENV] = str(root / "missing")
            assert "不存在" in _art_source_error(), "環境變數指到不存在的目錄"

            env_dir = root / "env"
            arg_dir = root / "arg"
            env_dir.mkdir()
            arg_dir.mkdir()
            os.environ[pr.ART_SOURCE_ENV] = str(env_dir)
            assert pr.detect_art_source() == env_dir.resolve()
            assert pr.detect_art_source(str(arg_dir)) == arg_dir.resolve(), "參數優先"
            assert "不存在" in _art_source_error(str(root / "missing")), "參數錯了不能退回環境變數"

            # 總控的進入點：印出說明、離開碼 2，不是丟一長串堆疊。
            del os.environ[pr.ART_SOURCE_ENV]
            assert prun.main([str(_make_sample_part(root)), "--dry-run"]) == 2
            os.chdir(saved_dir)
    finally:
        os.chdir(saved_dir)
        os.environ.pop(pr.ART_SOURCE_ENV, None)
        if saved is not None:
            os.environ[pr.ART_SOURCE_ENV] = saved


def test_character_recipe_dry_run_and_step_selection() -> None:
    proj = pr.detect_project_root()
    char_recipe = proj / "recipes/characters/player_f_mage.json"
    assert char_recipe.is_file(), f"找不到女法師配方：{char_recipe}"

    # 用空白 art_source 測全缺檔估算（body 55 + head 55 + hair_01 40 + hair_long 40 + hat 40 + top 55 + bottom 55 + shoes 40 + anim 20 = 400）
    with tempfile.TemporaryDirectory() as td:
        empty_art = pathlib.Path(td) / "empty_art"
        empty_art.mkdir()
        loaded = pr.load_recipe(char_recipe, project_root=proj, art_source_override=str(empty_art))
        plan, _ = prun.build_plan(loaded, art_source_override=str(empty_art))
        acq = next(s for s in plan if s["step"] == "acquire")
        assert acq["params"]["est_credits"] == 400, acq["params"]

        assert prun.run_pipeline(char_recipe, dry_run=True, art_source_override=str(empty_art)) == 0
        assert (
            prun.run_pipeline(
                char_recipe,
                dry_run=True,
                only="anim_build,export_split,qa_godot",
                art_source_override=str(empty_art),
            )
            == 0
        )
        assert (
            prun.run_pipeline(
                char_recipe,
                dry_run=True,
                start_from="export_split",
                art_source_override=str(empty_art),
            )
            == 0
        )


def test_pilot_character_zero_pending_scripts() -> None:
    """驗證 A-1 的 0 積分女法師配方全 11 步驟腳本皆已就緒，且快取追蹤各部件 skinned.blend。"""
    proj = pr.detect_project_root()
    pilot_recipe = proj / "recipes/characters/player_f_pilot.json"
    assert pilot_recipe.is_file(), f"找不到 A-1 配方：{pilot_recipe}"
    with tempfile.TemporaryDirectory() as td:
        empty_art = pathlib.Path(td) / "empty_art"
        empty_art.mkdir()
        loaded = pr.load_recipe(pilot_recipe, project_root=proj, art_source_override=str(empty_art))
        plan, _ = prun.build_plan(loaded, art_source_override=str(empty_art))
        missing = {s["step"]: s["missing_scripts"] for s in plan if s["missing_scripts"]}
        assert not missing, f"A-1 配方仍有缺腳本步驟：{missing}"
        anim_step = next(s for s in plan if s["step"] == "anim_build")
        export_step = next(s for s in plan if s["step"] == "export_split")
        assert any(p.name == "bottom_robe_f_skinned.blend" for p in anim_step["inputs"])
        assert any(p.name == "bottom_robe_f_skinned.blend" for p in export_step["inputs"])


def test_a3_review_sheet_and_extra_bones_cache() -> None:
    """驗證 A-3：部件 review_raw 輸出 _sheet_4plus1.png 並傳 --ref-sheet；skin 快取追蹤 --extra-bones。"""
    proj = pr.detect_project_root()
    with tempfile.TemporaryDirectory() as td:
        tmp = pathlib.Path(td)
        ref_png = tmp / "hair_ref.png"
        ref_png.write_bytes(b"PNG-dummy")
        raw = tmp / "raw_model.glb"
        raw.write_bytes(b"glTF-dummy")
        doc = {
            "schema_version": "2.0",
            "kind": "part",
            "id": "hair_f_long_black",
            "slot": "hair",
            "gender": "f",
            "source": {
                "type": "tripo_multiview",
                "ref_sheet": ref_png.as_posix(),
                "raw_glb": raw.as_posix(),
                "front_axis": "+x",
            },
            "lod0": {"tris_budget": [4000, 8000], "tris_target": 7000, "tex_px": 1024},
        }
        p = tmp / "hair_f_long_black.json"
        p.write_text(json.dumps(doc, ensure_ascii=False, indent=2), encoding="utf-8")
        loaded = pr.load_recipe(p, project_root=proj, art_source_override=_make_art(tmp))

        plan_a, _ = prun.build_plan(
            loaded,
            art_source_override=_make_art(tmp),
            extra_bones_override={"hair_long": {"enabled": True}},
        )
        rev = next(s for s in plan_a if s["step"] == "review_raw")
        assert any(o.name == "_sheet_4plus1.png" for o in rev["outputs"]), rev["outputs"]
        assert "--ref-sheet" in rev["cmd"], rev["cmd"]
        skin_a = next(s for s in plan_a if s["step"] == "skin")
        assert "--extra-bones" in skin_a["cmd"], skin_a["cmd"]

        plan_b, _ = prun.build_plan(
            loaded,
            art_source_override=_make_art(tmp),
            extra_bones_override={"hair_long": {"enabled": False}},
        )
        skin_b = next(s for s in plan_b if s["step"] == "skin")
        assert skin_a["params"]["_extra_bones"] != skin_b["params"]["_extra_bones"]


def main() -> int:
    tests = [
        test_recipe_validation,
        test_worktree_isolation_and_vars,
        test_art_source_only_from_argument_or_env,
        test_recursive_import_hash_invalidation,
        test_dry_run_and_manual_acquire_guard,
        test_character_recipe_dry_run_and_step_selection,
        test_pilot_character_zero_pending_scripts,
        test_a3_review_sheet_and_extra_bones_cache,
    ]
    for fn in tests:
        fn()
        print(f"[PASS] {fn.__name__}")
    print(f"[test_pipeline] 全部 {len(tests)} 項通過")
    return 0


if __name__ == "__main__":
    sys.exit(main())
