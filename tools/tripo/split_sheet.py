"""把三視圖參考圖裁成 Tripo 多視角要的單張圖（front、left、back），各自補邊成正方形。

用法：python tools/tripo/split_sheet.py <三視圖> <輸出資料夾> [--views front,left,back]

做法：
- 背景色取四個角的中位數；和背景差超過門檻的像素算主體。
- 依欄位把主體分成左右分開的幾塊；去掉很窄的雜點後，用最大的幾個空隙把它們分成三組（由左到右對應 --views）。
  一個視角裡有兩個物件也可以（例如鞋子的正面、背面是左右兩隻）。
- 上下範圍先取內容多的列再往外延伸到空白列，避開背景上分開的淡污點。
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
MIN_SEG_RATIO = 0.01
ROW_CORE_RATIO = 0.05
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


def remove_thin_lines(mask: list, img: Image.Image | None = None, bg: tuple | None = None) -> None:
    """清掉很細、很長的水平線（地平線）：同步清除遮罩與原圖 RGB 上的地平線像素，避免 Tripo 生成底板。"""
    h = len(mask)
    w = len(mask[0])
    px = img.load() if (img is not None and bg is not None) else None
    for width_ratio in (0.90, 0.40):
        counts = [sum(row) for row in mask]
        y = 0
        while y < h:
            if counts[y] > w * width_ratio:
                start = y
                while y < h and counts[y] > w * width_ratio:
                    y += 1
                if y - start <= LINE_MAX_THICKNESS:
                    above = mask[start - 1] if start > 0 else [False] * w
                    below = mask[y] if y < h else [False] * w
                    for yy in range(start, y):
                        mask[yy] = [above[x] and below[x] for x in range(w)]
                        if px is not None:
                            for x in range(w):
                                if not mask[yy][x]:
                                    px[x, yy] = bg
                    # 清掉地平線上下 1px 的抗鋸齒淡灰邊，避免殘留細線
                    if px is not None:
                        for yy in (start - 1, y):
                            if 0 <= yy < h:
                                for x in range(w):
                                    if not mask[yy][x]:
                                        px[x, yy] = bg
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


def group_by_gaps(segs: list, n: int) -> list:
    """用最大的 n-1 個空隙當分界，把左到右排好的區段合成 n 組。"""
    gaps = sorted(range(len(segs) - 1), key=lambda i: segs[i + 1][0] - segs[i][1], reverse=True)
    cuts = sorted(gaps[: n - 1])
    groups = []
    start = 0
    for c in cuts + [len(segs) - 1]:
        groups.append([segs[start][0], segs[c][1]])
        start = c + 1
    return groups


def row_range(mask: list, segs: list) -> tuple:
    """主體的上下範圍：先取內容夠多的列（最多那列的 5%），再往外延伸到第一個全空的列。

    背景上很淡、和主體分開的污點（中間隔著空白列）不會被算進來。
    """
    counts = [sum(sum(row[x0 : x1 + 1]) for x0, x1 in segs) for row in mask]
    peak = max(counts)
    core = [y for y, c in enumerate(counts) if c >= peak * ROW_CORE_RATIO]
    y0, y1 = core[0], core[-1]
    while y0 > 0 and counts[y0 - 1] > 0:
        y0 -= 1
    while y1 < len(counts) - 1 and counts[y1 + 1] > 0:
        y1 += 1
    return y0, y1


def connected_components(mask: list, min_pixels: int) -> list:
    """以 4-連通找出各主體連通元件，回傳 [{pixels, box:(x0,y0,x1,y1), cx}]（供橫向投影微重疊時切分）。"""
    h = len(mask)
    w = len(mask[0])
    visited = [[False] * w for _ in range(h)]
    comps = []
    for sy in range(h):
        row = mask[sy]
        vrow = visited[sy]
        for sx in range(w):
            if not row[sx] or vrow[sx]:
                continue
            stack = [(sx, sy)]
            vrow[sx] = True
            pixels = []
            x0 = x1 = sx
            y0 = y1 = sy
            sum_x = 0
            while stack:
                x, y = stack.pop()
                pixels.append((x, y))
                sum_x += x
                if x < x0:
                    x0 = x
                if x > x1:
                    x1 = x
                if y < y0:
                    y0 = y
                if y > y1:
                    y1 = y
                for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                    if 0 <= nx < w and 0 <= ny < h and mask[ny][nx] and not visited[ny][nx]:
                        visited[ny][nx] = True
                        stack.append((nx, ny))
            if len(pixels) >= min_pixels:
                comps.append({"pixels": pixels, "box": (x0, y0, x1, y1), "cx": sum_x / len(pixels)})
    comps.sort(key=lambda c: c["cx"])
    return comps


def _group_components(comps: list, n: int) -> list:
    """依元件中心 X 間距最大的 n-1 個空隙，將連通元件分成 n 組。"""
    gaps = sorted(range(len(comps) - 1), key=lambda i: comps[i + 1]["cx"] - comps[i]["cx"], reverse=True)
    cuts = sorted(gaps[: n - 1])
    groups = []
    start = 0
    for c in cuts + [len(comps) - 1]:
        groups.append(comps[start : c + 1])
        start = c + 1
    return groups


def split(sheet: pathlib.Path, out_dir: pathlib.Path, views: list) -> dict:
    img = Image.open(sheet).convert("RGB")
    w, h = img.size
    bg = background_color(img)
    mask = content_mask(img, bg)
    remove_thin_lines(mask, img, bg)
    col_counts = [sum(mask[y][x] for y in range(h)) for x in range(w)]
    segs = runs([c >= MIN_COLUMN_PIXELS for c in col_counts], int(w * MERGE_GAP_RATIO))
    segs = [s for s in segs if s[1] - s[0] + 1 >= w * MIN_SEG_RATIO]
    out_dir.mkdir(parents=True, exist_ok=True)
    result = {"sheet": str(sheet), "background": bg, "views": {}}

    if len(segs) >= len(views):
        segs = group_by_gaps(segs, len(views))
        # 所有視角用同一個上下範圍與同一個正方形尺寸，保留視角之間的相對比例與地面高度
        y0, y1 = row_range(mask, segs)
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

    # 寬物件（例如寬簷帽）在 X 軸投影微重疊但 2D 未相連時，改以 2D 連通元件切分並清除鄰近視角侵入像素
    min_area = max(64, int(w * h * 0.0005))
    comps = connected_components(mask, min_area)
    if len(comps) < len(views):
        raise SystemExit(f"找到 {len(segs)} 塊欄位主體與 {len(comps)} 塊連通元件，預期至少 {len(views)} 塊：{sheet}")
    groups = _group_components(comps, len(views))
    boxes = [
        (
            min(c["box"][0] for c in grp),
            min(c["box"][1] for c in grp),
            max(c["box"][2] for c in grp),
            max(c["box"][3] for c in grp),
        )
        for grp in groups
    ]
    y0 = min(b[1] for b in boxes)
    y1 = max(b[3] for b in boxes)
    bh = y1 - y0 + 1
    side = int(max([bh] + [b[2] - b[0] + 1 for b in boxes]) * (1 + 2 * MARGIN_RATIO))
    src_px = img.load()
    for name, grp, (x0, _, x1, _) in zip(views, groups, boxes):
        bw = x1 - x0 + 1
        # 建立本組遮罩（向外膨脹 2px 保留抗鋸齒邊緣），清除落在本視角框內卻屬於其他視角的尖端
        keep = [[False] * bw for _ in range(bh)]
        for c in grp:
            for px_x, px_y in c["pixels"]:
                for dy in range(-2, 3):
                    ry = px_y - y0 + dy
                    if 0 <= ry < bh:
                        krow = keep[ry]
                        for dx in range(-2, 3):
                            rx = px_x - x0 + dx
                            if 0 <= rx < bw:
                                krow[rx] = True
        crop = Image.new("RGB", (bw, bh), bg)
        dst_px = crop.load()
        for ry in range(bh):
            krow = keep[ry]
            sy = y0 + ry
            for rx in range(bw):
                if krow[rx]:
                    dst_px[rx, ry] = src_px[x0 + rx, sy]
        canvas = Image.new("RGB", (side, side), bg)
        canvas.paste(crop, ((side - bw) // 2, (side - bh) // 2))
        path = out_dir / f"{name}.png"
        canvas.save(path)
        result["views"][name] = {"box": [x0, y0, x1, y1], "size": side, "file": path.name, "mode": "cc2d"}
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
