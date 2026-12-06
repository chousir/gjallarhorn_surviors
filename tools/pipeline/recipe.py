"""配方檔讀取、驗證與路徑變數展開（支援 part、character、monster 三種 kind）。"""

import json
import os
import pathlib
import re
import sys
from typing import Any

sys.dont_write_bytecode = True

ALLOWED_KINDS = ("part", "character", "monster")
ALLOWED_PART_SLOTS = ("body_head", "body", "head", "hair", "headgear", "top", "bottom", "shoes")
ALLOWED_MONSTER_ARCHETYPES = ("humanoid", "floating_slime", "quadruped_arachnid", "winged", "boss")
ALLOWED_MONSTER_RENDER_MODES = ("multimesh_vat", "skeleton_node")
FORBIDDEN_MOB_CLIPS = ("hit", "hit_react", "hurt")
ID_PATTERN = re.compile(r"^[a-z][a-z0-9_]+$")

PART_REQUIRED = ("schema_version", "kind", "id", "slot", "gender", "source")
MONSTER_REQUIRED = ("schema_version", "kind", "id", "profile", "source", "animations", "export")
CHARACTER_REQUIRED = (
    "schema_version",
    "kind",
    "id",
    "pipeline",
    "gender",
    "height_m",
    "skeleton",
    "parts",
    "animations",
    "export",
    "qa",
)


def detect_project_root(start: pathlib.Path | None = None) -> pathlib.Path:
    """優先從 start 往回找 project.godot；找不到時回退至本模組所在的工作樹根目錄。"""
    candidates: list[pathlib.Path] = []
    if start is not None:
        cur = start.resolve()
        if cur.is_file():
            cur = cur.parent
        candidates.extend((cur, *cur.parents))
    mod = pathlib.Path(__file__).resolve().parent
    candidates.extend((mod, *mod.parents))
    for candidate in candidates:
        if (candidate / "project.godot").exists():
            return candidate
    raise FileNotFoundError("找不到含 project.godot 的專案根目錄")


def detect_worktree_name(project_root: pathlib.Path) -> str:
    """取得目前 worktree 名稱，用於隔離共用 art_source 下的中繼快取。"""
    raw = project_root.name.lower()
    cleaned = re.sub(r"[^a-z0-9_]+", "_", raw).strip("_")
    return cleaned or "main"


def _detect_main_repo_root(project_root: pathlib.Path) -> pathlib.Path | None:
    """若 project_root 為 git linked worktree，回傳主倉庫根目錄；否則回傳 None。"""
    git_marker = project_root / ".git"
    if git_marker.is_file():
        try:
            text = git_marker.read_text(encoding="utf-8", errors="ignore").strip()
        except OSError:
            text = ""
        if text.startswith("gitdir:"):
            raw_dir = text.split(":", 1)[1].strip()
            gd = pathlib.Path(raw_dir)
            if not gd.is_absolute():
                gd = (project_root / gd).resolve()
            else:
                gd = gd.resolve()
            commondir_file = gd / "commondir"
            if commondir_file.is_file():
                try:
                    rel = commondir_file.read_text(encoding="utf-8", errors="ignore").strip()
                    common_git = (gd / rel).resolve()
                    if common_git.name == ".git":
                        return common_git.parent
                except OSError:
                    pass
            if gd.parent.name == "worktrees" and gd.parents[1].name == ".git":
                return gd.parents[2]
    # 備援：無 .git 檔的測試目錄若符合 <main>/.claude/worktrees/<name> 結構
    parts = project_root.parts
    if len(parts) >= 4 and parts[-3] == ".claude" and parts[-2] == "worktrees":
        return project_root.parents[2]
    return None


def detect_art_source(project_root: pathlib.Path, override: str | None = None) -> pathlib.Path:
    """決定共用 art_source 目錄：參數覆寫 > EG_ART_SOURCE > 主倉庫（worktree 時）> 本地目錄。"""
    if override:
        return pathlib.Path(override).resolve()
    env = os.environ.get("EG_ART_SOURCE")
    if env:
        return pathlib.Path(env).resolve()
    # worktree 內因追蹤 .gdignore／tripo_ledger.csv 必然存在本地 art_source/，
    # 但重型原始資產（ref3d、mixamo、downloads、tripo_raw/*.glb）共用主倉庫目錄。
    main_repo = _detect_main_repo_root(project_root)
    if main_repo is not None:
        main_art = main_repo / "art_source"
        if main_art.exists():
            return main_art.resolve()
    return (project_root / "art_source").resolve()


def _expand_str(value: str, variables: dict[str, str]) -> str:
    result = value
    for key, target in variables.items():
        result = result.replace(f"${{{key}}}", target)
    return result


def expand_vars(node: Any, variables: dict[str, str]) -> Any:
    """遞迴展開配方 JSON 字串中的 ${PROJECT}、${ART_SOURCE}、${WORK}。"""
    if isinstance(node, str):
        return _expand_str(node, variables)
    if isinstance(node, list):
        return [expand_vars(item, variables) for item in node]
    if isinstance(node, dict):
        return {k: expand_vars(v, variables) for k, v in node.items()}
    return node


def validate_recipe(doc: Any) -> list[str]:
    """回傳配方結構違規清單（空清單 = 合法）。"""
    errors: list[str] = []
    if not isinstance(doc, dict):
        return ["配方根節點必須是 JSON 物件"]
    if doc.get("schema_version") != "2.0":
        errors.append(f"schema_version 必須為 '2.0'，實際為 {doc.get('schema_version')!r}")
    kind = doc.get("kind")
    if kind not in ALLOWED_KINDS:
        errors.append(f"kind 必須為 {ALLOWED_KINDS}（prop／scene_chunk 本輪未啟用），實際為 {kind!r}")
        return errors
    rid = doc.get("id", "")
    if not isinstance(rid, str) or not ID_PATTERN.match(rid):
        errors.append(f"id 必須為 snake_case 小寫識別字，實際為 {rid!r}")

    if kind == "part":
        for field in PART_REQUIRED:
            if field not in doc:
                errors.append(f"part 配方缺少必要欄位：{field}")
        slot = doc.get("slot")
        if slot not in ALLOWED_PART_SLOTS:
            errors.append(f"part.slot 不合法：{slot!r}，允許 {ALLOWED_PART_SLOTS}")
        if not isinstance(doc.get("source"), dict):
            errors.append("part.source 必須為物件")
        lod0 = doc.get("lod0")
        if isinstance(lod0, dict) and "uv_backend" in lod0:
            errors.append("本輪不啟用 uv_backend 插槽，請移除 lod0.uv_backend")

    elif kind == "character":
        for field in CHARACTER_REQUIRED:
            if field not in doc:
                errors.append(f"character 配方缺少必要欄位：{field}")
        if doc.get("pipeline") != "p1_player":
            errors.append(f"本輪 character.pipeline 僅支援 'p1_player'，實際為 {doc.get('pipeline')!r}")
        height = doc.get("height_m")
        if not isinstance(height, (int, float)) or not (0.5 <= float(height) <= 3.0):
            errors.append(f"height_m 超出合理範圍：{height!r}")
        skel = doc.get("skeleton")
        if isinstance(skel, dict):
            max_inf = skel.get("max_influences", 4)
            if not isinstance(max_inf, int) or max_inf < 1 or max_inf > 4:
                errors.append(f"skeleton.max_influences 必須為 1～4，實際為 {max_inf!r}")
        else:
            errors.append("skeleton 必須為物件")
        parts = doc.get("parts")
        if isinstance(parts, dict):
            for req in ("body", "head"):
                if not parts.get(req):
                    errors.append(f"character.parts 缺少必要部件：{req}")
        else:
            errors.append("parts 必須為物件")
        anims = doc.get("animations")
        if isinstance(anims, dict):
            if not isinstance(anims.get("clips"), dict) or not anims["clips"]:
                errors.append("animations.clips 必須為非空物件")
        else:
            errors.append("animations 必須為物件")

    elif kind == "monster":
        for field in MONSTER_REQUIRED:
            if field not in doc:
                errors.append(f"monster 配方缺少必要欄位：{field}")
        prof = doc.get("profile")
        if isinstance(prof, dict):
            arch = prof.get("archetype")
            if arch not in ALLOWED_MONSTER_ARCHETYPES:
                errors.append(f"monster.profile.archetype 不合法：{arch!r}，允許 {ALLOWED_MONSTER_ARCHETYPES}")
            rm = prof.get("render_mode")
            if rm not in ALLOWED_MONSTER_RENDER_MODES:
                errors.append(f"monster.profile.render_mode 不合法：{rm!r}，允許 {ALLOWED_MONSTER_RENDER_MODES}")
            h = prof.get("height_m")
            if not isinstance(h, (int, float)) or not (0.2 <= float(h) <= 12.0):
                errors.append(f"monster.profile.height_m 超出合理範圍：{h!r}")
        else:
            errors.append("monster.profile 必須為物件")
        anims = doc.get("animations")
        if isinstance(anims, dict) and isinstance(anims.get("clips"), dict):
            is_boss = bool(isinstance(prof, dict) and prof.get("is_boss", False))
            if not is_boss:
                bad_clips = [c for c in anims["clips"] if str(c).lower() in FORBIDDEN_MOB_CLIPS]
                if bad_clips:
                    errors.append(f"一般小怪禁止獨立受擊動畫片段：{bad_clips}")
        else:
            errors.append("monster.animations.clips 必須為物件")
    return errors


def load_recipe(
    recipe_path: pathlib.Path,
    project_root: pathlib.Path | None = None,
    art_source_override: str | None = None,
) -> dict[str, Any]:
    """載入配方 JSON、展開變數、合併管線預設並驗證。"""
    proj = detect_project_root(project_root or recipe_path)
    art_src = detect_art_source(proj, art_source_override)
    wt_name = detect_worktree_name(proj)

    raw = json.loads(recipe_path.resolve().read_text(encoding="utf-8"))
    errors = validate_recipe(raw)
    if errors:
        raise ValueError("配方驗證失敗：\n  - " + "\n  - ".join(errors))

    kind = raw["kind"]
    rid = raw["id"]
    work_dir = (art_src / "_pipeline_work" / wt_name / kind / rid).resolve()
    variables = {
        "PROJECT": proj.as_posix(),
        "ART_SOURCE": art_src.as_posix(),
        "WORK": work_dir.as_posix(),
    }

    expanded = expand_vars(raw, variables)
    defaults_doc: dict[str, Any] = {}
    defaults_path = expanded.get("defaults")
    if defaults_path:
        dp = pathlib.Path(defaults_path)
        if not dp.exists():
            raise FileNotFoundError(f"找不到管線預設檔：{dp}")
        defaults_doc = expand_vars(json.loads(dp.read_text(encoding="utf-8")), variables)

    return {
        "recipe": expanded,
        "defaults": defaults_doc,
        "meta": {
            "recipe_path": recipe_path.resolve().as_posix(),
            "project_root": proj.as_posix(),
            "art_source": art_src.as_posix(),
            "worktree_name": wt_name,
            "work_dir": work_dir.as_posix(),
        },
    }
