"""送 Tripo 前的姿勢檢查：服裝參考圖的袖子、褲管角度要和身體參考圖一樣。

用法：
    python -I tools/tripo/check_pose.py <身體 front.png> <服裝 front.png> <top|bottom> [--overlay <輸出.png>]

- 輸入是 split_sheet.py 裁好的正面圖（`input/front.png`）。
- top：比較手臂與袖子在「和軀幹分開的那幾列」的主軸角度（和垂直線的夾角）。
- bottom：比較兩腿與兩條褲管在「下半身分成兩段的那幾列」的主軸角度。
- 主軸：逐列取最外側那一段的中心，擬合一條直線（和 tools/blender/pilot_assemble.py 的 3D 量法相同）。
- 差超過 --warn 度（預設 5）就印 WARN 並以 1 結束；只是提醒，生不生成由使用者決定。
- 2026-11-28 法袍試作的校正：上衣 2D 差 12°，3D 對齊後要轉的角度見 docs/reports/pilot-character-f.md。
"""

import json
import pathlib
import sys

import numpy as np
from PIL import Image, ImageDraw

DIFF_THRESHOLD = 24
MIN_RUN_PX = 4


def load_mask(path: pathlib.Path) -> np.ndarray:
    im = np.asarray(Image.open(path).convert("RGB")).astype(int)
    corners = np.concatenate([im[:8, :8].reshape(-1, 3), im[-8:, -8:].reshape(-1, 3)])
    bg = np.median(corners, axis=0)
    return np.abs(im - bg).max(axis=2) > DIFF_THRESHOLD


def runs(row: np.ndarray) -> list:
    padded = np.concatenate([[False], row, [False]])
    edges = np.flatnonzero(np.diff(padded.astype(int)))
    return [(a, b - 1) for a, b in zip(edges[::2], edges[1::2]) if b - a > MIN_RUN_PX]


def limb_lines(mask: np.ndarray, kind: str, region: tuple) -> dict:
    """回傳左右兩側的 (角度, 擬合點)。region = 主體高度的 (起, 迄) 比例。"""
    ys = np.flatnonzero(mask.any(axis=1))
    top, bot = ys[0], ys[-1]
    h = bot - top
    need = 3 if kind == "top" else 2
    pts = {"right": [], "left": []}  # 影像左邊 = 角色的右側（正面圖）
    for y in range(int(top + region[0] * h), int(top + region[1] * h)):
        rr = runs(mask[y])
        if len(rr) < need:
            continue
        for side, run in (("right", rr[0]), ("left", rr[-1])):
            pts[side].append(((run[0] + run[1]) / 2, y))
    out = {}
    for side, p in pts.items():
        if len(p) < 10:
            out[side] = None
            continue
        a = np.array(p, dtype=float)
        # 去掉離群的列（領口的開口、臉上的暗部也會被切成三段）：殘差超過中位數 3 倍的丟掉，重擬合兩次
        for _ in range(3):
            k, b = np.polyfit(a[:, 1], a[:, 0], 1)
            res = np.abs(a[:, 0] - (k * a[:, 1] + b))
            keep = res <= max(3 * np.median(res), 2.0)
            if keep.all() or keep.sum() < 10:
                break
            a = a[keep]
        out[side] = {"deg": round(float(np.degrees(np.arctan(abs(k)))), 1), "k": float(k), "b": float(b),
                     "y0": float(a[:, 1].min()), "y1": float(a[:, 1].max()), "rows": len(a), "rows_all": len(p)}
    return out


def draw(img_path: pathlib.Path, lines: dict, color: tuple) -> Image.Image:
    im = Image.open(img_path).convert("RGB")
    d = ImageDraw.Draw(im)
    for ln in lines.values():
        if ln:
            y0, y1 = ln["y0"], ln["y1"]
            d.line([(ln["k"] * y0 + ln["b"], y0), (ln["k"] * y1 + ln["b"], y1)], fill=color, width=6)
    return im


def main() -> int:
    argv = sys.argv[1:]
    if len(argv) < 3 or argv[2] not in ("top", "bottom"):
        print(__doc__)
        return 2
    body, garment, kind = pathlib.Path(argv[0]), pathlib.Path(argv[1]), argv[2]
    warn = float(argv[argv.index("--warn") + 1]) if "--warn" in argv else 5.0
    # 身體：手臂只看上半身（避免手掌以下）、腿只看下 40%；服裝：整件都看
    body_region = (0.0, 0.5) if kind == "top" else (0.6, 0.97)
    garment_region = (0.0, 1.0) if kind == "top" else (0.6, 1.0)
    lb = limb_lines(load_mask(body), kind, body_region)
    lg = limb_lines(load_mask(garment), kind, garment_region)
    report = {"kind": kind, "warn_deg": warn, "sides": {}}
    bad = False
    for side in ("right", "left"):
        if not lb[side] or not lg[side]:
            report["sides"][side] = {"error": "量不到（分開的列太少）"}
            bad = True
            continue
        diff = round(lg[side]["deg"] - lb[side]["deg"], 1)
        report["sides"][side] = {"body_deg": lb[side]["deg"], "garment_deg": lg[side]["deg"], "diff_deg": diff}
        bad |= abs(diff) > warn
    if "--overlay" in argv:
        out = pathlib.Path(argv[argv.index("--overlay") + 1])
        a, b = draw(body, lb, (220, 40, 40)), draw(garment, lg, (40, 90, 220))
        h = 900
        a = a.resize((int(a.width * h / a.height), h))
        b = b.resize((int(b.width * h / b.height), h))
        sheet = Image.new("RGB", (a.width + b.width, h), (255, 255, 255))
        sheet.paste(a, (0, 0))
        sheet.paste(b, (a.width, 0))
        sheet.save(out)
        report["overlay"] = str(out)
    print(json.dumps(report, ensure_ascii=False))
    if bad:
        print("WARN 服裝和身體的姿勢不同：建議重生參考圖（上傳身體三視圖當姿勢參考），或接受組裝時轉袖子／褲管")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
