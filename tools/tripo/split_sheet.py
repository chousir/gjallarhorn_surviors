"""把三視圖參考圖裁成 Tripo 多視角要的單張圖（front、left、back），各自補邊成正方形。

用法：python tools/tripo/split_sheet.py <三視圖> <輸出資料夾> [--views front,left,back]

做法：
- 背景色取四個角的中位數；和背景差超過門檻的像素算主體。
- 依欄位把主體分成左右分開的幾塊，取最寬的三塊（由左到右對應 --views）。
- 所有視角共用同一個上下範圍與正方形尺寸（保留相對比例與地面高度），四周留邊後貼到背景色的正方形上。
- 只有一兩個像素高、橫跨好幾塊的細線（地平線）不算主體。

需要 Pillow（全域 Python 已裝）。
"""

import argparse
import json
import pathlib
import statistics
import sys

from PIL import Image

DIFF_THRESHOLD = 24
MIN_COLUMN_PIXELS = 3
MERGE_GAP_RATIO = 0.006
MARGIN_RATIO = 0.06
LINE_MAX_THICKNESS = 4


def background_color(img: Image.Image) -> tuple:
    w, h = img.size
    px = img.load()
    samples = []
    for x0, y0 in ((0, 0), (w - 8, 0), (0, h - 8), (w - 8, h - 8)):
        for dx in range(8):
            for dy in range(8):
                samples.append(px[x0 + dx, y0 + dy])
    return tuple(int(statistics.median(c[i] for c in samples)) for i in range(3))


def content_mask(img: Image.Image, bg: tuple) -> list:
    w, h = img.size
    px = img.load()
    mask = [[False] * w for _ in range(h)]
    for y in range(h):
        row = mask[y]
        for x in range(w):
            r, g, b = px[x, y][:3]
            if max(abs(r - bg[0]), abs(g - bg[1]), abs(b - bg[2])) > DIFF_THRESHOLD:
                row[x] = True
    return mask


def remove_thin_lines(mask: list) -> None:
    """清掉很細、很長的水平線（地平線）：連續主體列的厚度不超過門檻且橫跨畫面一半以上。"""
    h = len(mask)
    w = len(mask[0])
    counts = [sum(row) for row in mask]
    y = 0
    while y < h:
        if counts[y] > w * 0.4:
            start = y
            while y < h and counts[y] > w * 0.4:
                y += 1
            if y - start <= LINE_MAX_THICKNESS:
                for yy in range(start, y):
                    above = mask[start - 1] if start > 0 else [False] * w
                    below = mask[y] if y < h else [False] * w
                    mask[yy] = [above[x] and below[x] for x in range(w)]
        else:
            y += 1


def runs(flags: list, merge_gap: int) -> list:
    segs = []
    start = None
    for i, f in enumerate(flags):
        if f and start is None:
            start = i
        elif not f and start is not None:
            segs.append([start, i - 1])
            start = None
    if start is not None:
        segs.append([start, len(flags) - 1])
    merged = []
    for s in segs:
        if merged and s[0] - merged[-1][1] <= merge_gap:
            merged[-1][1] = s[1]
        else:
            merged.append(s)
    return merged


def split(sheet: pathlib.Path, out_dir: pathlib.Path, views: list) -> dict:
    img = Image.open(sheet).convert("RGB")
    w, h = img.size
    bg = background_color(img)
    mask = content_mask(img, bg)
    remove_thin_lines(mask)
    col_counts = [sum(mask[y][x] for y in range(h)) for x in range(w)]
    segs = runs([c >= MIN_COLUMN_PIXELS for c in col_counts], int(w * MERGE_GAP_RATIO))
    segs = sorted(sorted(segs, key=lambda s: s[1] - s[0], reverse=True)[: len(views)])
    if len(segs) != len(views):
        raise SystemExit(f"找到 {len(segs)} 塊主體，預期 {len(views)} 塊：{sheet}")
    out_dir.mkdir(parents=True, exist_ok=True)
    result = {"sheet": str(sheet), "background": bg, "views": {}}
    # 所有視角用同一個上下範圍與同一個正方形尺寸，保留視角之間的相對比例與地面高度
    ys = [y for y in range(h) if any(any(mask[y][x0 : x1 + 1]) for x0, x1 in segs)]
    y0, y1 = ys[0], ys[-1]
    bh = y1 - y0 + 1
    side = int(max([bh] + [x1 - x0 + 1 for x0, x1 in segs]) * (1 + 2 * MARGIN_RATIO))
    for name, (x0, x1) in zip(views, segs):
        bw = x1 - x0 + 1
        crop = img.crop((x0, y0, x1 + 1, y1 + 1))
        canvas = Image.new("RGB", (side, side), bg)
        canvas.paste(crop, ((side - bw) // 2, (side - bh) // 2))
        path = out_dir / f"{name}.png"
        canvas.save(path)
        result["views"][name] = {"box": [x0, y0, x1, y1], "size": side, "file": path.name}
    return result


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("sheet")
    ap.add_argument("out_dir")
    ap.add_argument("--views", default="front,left,back")
    a = ap.parse_args()
    res = split(pathlib.Path(a.sheet), pathlib.Path(a.out_dir), a.views.split(","))
    print(json.dumps(res, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    sys.exit(main())
