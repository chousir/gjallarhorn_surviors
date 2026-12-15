"""管線步驟快取：雜湊配方段、輸入檔、遞迴 import 之專案內腳本與 Blender 版本。"""

import ast
import hashlib
import json
import os
import pathlib
import subprocess
import sys
from typing import Any

sys.dont_write_bytecode = True

DEFAULT_BLENDER = r"D:\blender\blender.exe"


def sha256_file(path: pathlib.Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as fh:
        while True:
            chunk = fh.read(1 << 20)
            if not chunk:
                break
            h.update(chunk)
    return h.hexdigest()


def sha256_json(obj: Any) -> str:
    payload = json.dumps(obj, ensure_ascii=False, sort_keys=True, separators=(",", ":")).encode("utf-8")
    return hashlib.sha256(payload).hexdigest()


def resolve_blender_bin(override: str | None = None) -> pathlib.Path | None:
    cand = override or os.environ.get("BLENDER_BIN") or DEFAULT_BLENDER
    p = pathlib.Path(cand)
    return p if p.exists() else None


def detect_blender_version(blender_bin: pathlib.Path | None) -> str:
    """讀取 Blender 版本字串納入快取簽章；無執行檔時回傳 missing。"""
    if blender_bin is None or not blender_bin.exists():
        return "missing"
    try:
        out = subprocess.check_output(
            [str(blender_bin), "--version"],
            stderr=subprocess.STDOUT,
            text=True,
            timeout=15,
        )
        first = out.strip().splitlines()[0] if out.strip() else "unknown"
        return first.strip()
    except (OSError, subprocess.SubprocessError):
        return "error"


def _candidate_module_paths(
    module_name: str,
    current_file: pathlib.Path,
    project_root: pathlib.Path,
) -> list[pathlib.Path]:
    rel = pathlib.Path(*module_name.split("."))
    roots = [
        current_file.parent,
        project_root / "tools" / "blender",
        project_root / "tools" / "pipeline",
        project_root / "tools" / "asset_check",
        project_root / "tools" / "tripo",
        project_root,
    ]
    found: list[pathlib.Path] = []
    for base in roots:
        py_file = base / (str(rel) + ".py")
        pkg_init = base / rel / "__init__.py"
        if py_file.is_file():
            found.append(py_file.resolve())
        elif pkg_init.is_file():
            found.append(pkg_init.resolve())
    return found


def collect_script_dependencies(
    entry_scripts: list[pathlib.Path],
    project_root: pathlib.Path,
) -> list[pathlib.Path]:
    """以 AST 遞迴追蹤入口腳本在專案內（tools/ 下）直接與間接 import 的全部 .py 檔。"""
    tools_root = (project_root / "tools").resolve()
    visited: set[pathlib.Path] = set()
    queue: list[pathlib.Path] = [p.resolve() for p in entry_scripts if p.exists()]

    while queue:
        cur = queue.pop(0)
        if cur in visited or not cur.is_file():
            continue
        visited.add(cur)
        try:
            tree = ast.parse(cur.read_text(encoding="utf-8"), filename=str(cur))
        except (OSError, SyntaxError):
            continue
        imported_names: list[str] = []
        for node in ast.walk(tree):
            if isinstance(node, ast.Import):
                for alias in node.names:
                    imported_names.append(alias.name)
            elif isinstance(node, ast.ImportFrom):
                if node.module:
                    imported_names.append(node.module)
                for alias in node.names:
                    if node.module:
                        imported_names.append(f"{node.module}.{alias.name}")
                    else:
                        imported_names.append(alias.name)
        for mod in imported_names:
            for cand in _candidate_module_paths(mod, cur, project_root):
                try:
                    cand.relative_to(tools_root)
                except ValueError:
                    continue
                if cand not in visited:
                    queue.append(cand)

    return sorted(visited)


def compute_step_stamp(
    step_id: str,
    step_params: Any,
    input_files: list[pathlib.Path],
    entry_scripts: list[pathlib.Path],
    project_root: pathlib.Path,
    blender_version: str,
) -> dict[str, Any]:
    """建立單一步驟的完整快取簽章資料。"""
    deps = collect_script_dependencies(entry_scripts, project_root)
    script_hashes: dict[str, str] = {}
    for p in deps:
        try:
            rel = p.relative_to(project_root.resolve()).as_posix()
        except ValueError:
            rel = p.as_posix()
        script_hashes[rel] = sha256_file(p)

    input_hashes: dict[str, str] = {}
    for p in sorted({x.resolve() for x in input_files}):
        key = p.as_posix()
        input_hashes[key] = sha256_file(p) if p.is_file() else "missing"

    payload = {
        "step_id": step_id,
        "params_sha256": sha256_json(step_params),
        "inputs": input_hashes,
        "scripts": script_hashes,
        "blender_version": blender_version,
    }
    cache_key = sha256_json(payload)
    return {"cache_key": cache_key, **payload}


def is_cache_hit(
    stamp_path: pathlib.Path,
    expected_stamp: dict[str, Any],
    expected_outputs: list[pathlib.Path],
) -> bool:
    """簽章吻合且所有預期輸出檔存在才視為命中快取。"""
    if not stamp_path.is_file():
        return False
    if not expected_outputs or any(not p.exists() for p in expected_outputs):
        return False
    try:
        saved = json.loads(stamp_path.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return False
    return saved.get("cache_key") == expected_stamp.get("cache_key")


def write_stamp(stamp_path: pathlib.Path, stamp: dict[str, Any]) -> None:
    stamp_path.parent.mkdir(parents=True, exist_ok=True)
    stamp_path.write_text(json.dumps(stamp, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
