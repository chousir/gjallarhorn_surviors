"""把場景設計 JSON 畫成俯視標註圖，給使用者審配置用。

畫面上方 = −Z（和小地圖、鏡頭 yaw 0 的畫面上方一致）。圖層：高度色階與等高線、分區、
霧常出現區、路、水坑、障礙物（依種類上色）、地標、火盆候選點、出生點、10 公尺格線、
55° 戰鬥畫面大小的框、比例尺；右側圖例附檢查結果摘要。

用法：
    python tools/scene/render_topdown.py <design.json> [--out <png>] [--scale 6] [--no-validate]
"""

from __future__ import annotations

import argparse
import json
import math
import pathlib
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont

sys.dont_write_bytecode = True
HERE = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import scene_geom as sg  # noqa: E402
import terrain_preview as tp  # noqa: E402

FONT_PATHS = ["C:/Windows/Fonts/msjh.ttc", "C:/Windows/Fonts/msyh.ttc"]
FONT_BOLD_PATHS = ["C:/Windows/Fonts/msjhbd.ttc", "C:/Windows/Fonts/msjh.ttc"]
VIEW_FRAME = (48.0, 28.0)
CONTOUR_STEP = 0.25
GRID_STEP = 10.0
LEGEND_W = 440
TITLE_H = 64
MIN_CANVAS_H = 760
ZONE_COLORS = [
    (230, 160, 70), (120, 180, 230), (200, 110, 200), (110, 200, 140),
    (230, 220, 90), (240, 120, 110), (150, 150, 240), (90, 210, 210),
]
BRAZIER_COLOR = (70, 215, 100)
LANDMARK_COLOR = (255, 214, 110)
PUDDLE_COLOR = (40, 52, 66, 225)
PATH_COLOR = (158, 134, 96, 170)


def load_font(size: int, bold: bool = False) -> ImageFont.ImageFont:
    for p in FONT_BOLD_PATHS if bold else FONT_PATHS:
        if pathlib.Path(p).exists():
            return ImageFont.truetype(p, size)
    return ImageFont.load_default()


def hex_rgb(s: str, fallback=(160, 160, 160)) -> tuple[int, int, int]:
    try:
        return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16))
    except (ValueError, TypeError, IndexError):
        return fallback


class Canvas:
    def __init__(self, design: dict, scale: float):
        self.design = design
        self.s = scale
        border = max([b.get("depth", 0.0) for b in design.get("border_dressing", [])] + [10.0])
        self.margin = float(border)
        mn, mx = design["bounds"]["min"], design["bounds"]["max"]
        self.ex0, self.ez0 = mn[0] - self.margin, mn[1] - self.margin
        self.ex1, self.ez1 = mx[0] + self.margin, mx[1] + self.margin
        self.w = int(round((self.ex1 - self.ex0) * scale))
        self.h = int(round((self.ez1 - self.ez0) * scale))

    def px(self, x: float, z: float) -> tuple[float, float]:
        return ((x - self.ex0) * self.s, (z - self.ez0) * self.s + TITLE_H)

    def pts(self, pts) -> list[tuple[float, float]]:
        return [self.px(p[0], p[1]) for p in pts]


def terrain_layer(cv: Canvas) -> Image.Image:
    grid, h = tp.bake(cv.design, margin=cv.margin)
    lo_c = np.array([62, 66, 70], dtype=float)
    mid_c = np.array([104, 97, 88], dtype=float)
    hi_c = np.array([156, 138, 112], dtype=float)
    t_lo = np.clip(-h / 1.2, 0.0, 1.0)[..., None]
    t_hi = np.clip(h / 1.6, 0.0, 1.0)[..., None]
    rgb = mid_c * (1 - t_lo - t_hi) + lo_c * t_lo + hi_c * t_hi
    dz, dx = np.gradient(h, grid.cell)
    shade = np.clip(1.0 - 1.8 * (dx * -0.7 + dz * -0.7), 0.65, 1.3)[..., None]
    rgb = np.clip(rgb * shade, 0, 255)
    level = np.floor(h / CONTOUR_STEP)
    edge = np.zeros(h.shape, dtype=bool)
    edge[:, 1:] |= level[:, 1:] != level[:, :-1]
    edge[1:, :] |= level[1:, :] != level[:-1, :]
    rgb[edge] = rgb[edge] * 0.72
    inside = grid.inside_bounds_mask(cv.design["bounds"])
    rgb[~inside] = rgb[~inside] * 0.45
    img = Image.fromarray(rgb.astype(np.uint8), mode="RGB")
    return img.resize((cv.w, cv.h), Image.BILINEAR)


def text(draw: ImageDraw.ImageDraw, xy, s: str, font, fill=(255, 255, 255), anchor="mm") -> None:
    draw.text(xy, s, font=font, fill=fill, anchor=anchor, stroke_width=3, stroke_fill=(15, 15, 15))


def dashed_circle(draw, center, radius, color, width=2, segments=48) -> None:
    cx, cy = center
    for i in range(0, segments, 2):
        a0 = 360.0 * i / segments
        a1 = 360.0 * (i + 1) / segments
        draw.arc([cx - radius, cy - radius, cx + radius, cy + radius], a0, a1, fill=color, width=width)


def hatch_mask(size, spacing: int = 14) -> Image.Image:
    w, h = size
    img = Image.new("L", size, 0)
    d = ImageDraw.Draw(img)
    for k in range(-h, w, spacing):
        d.line([(k, 0), (k + h, h)], fill=255, width=2)
    return img


def render(design: dict, scale: float = 6.0, report=None) -> Image.Image:
    cv = Canvas(design, scale)
    img = Image.new("RGB", (cv.w + LEGEND_W, max(cv.h + TITLE_H, MIN_CANVAS_H)), (24, 24, 26))
    img.paste(terrain_layer(cv), (0, TITLE_H))
    over = Image.new("RGBA", img.size, (0, 0, 0, 0))
    od = ImageDraw.Draw(over)
    f_small, f_mid, f_big = load_font(15), load_font(19), load_font(26, bold=True)

    zones = design.get("zones", [])
    zone_color = {z["id"]: ZONE_COLORS[i % len(ZONE_COLORS)] for i, z in enumerate(zones)}
    for z in zones:
        c = zone_color[z["id"]]
        od.polygon(cv.pts(z["polygon"]), fill=c + (34,), outline=c + (210,), width=3)
    fog_ids = set(design.get("fog_hint_zones", []))
    if fog_ids:
        zmask = Image.new("L", img.size, 0)
        zd = ImageDraw.Draw(zmask)
        for z in zones:
            if z["id"] in fog_ids:
                zd.polygon(cv.pts(z["polygon"]), fill=255)
        hatch = hatch_mask(img.size)
        fog = Image.new("RGBA", img.size, (210, 205, 195, 70))
        over.paste(fog, (0, 0), Image.fromarray(np.minimum(np.array(zmask), np.array(hatch))))

    mn, mx = design["bounds"]["min"], design["bounds"]["max"]
    x = math.ceil(cv.ex0 / GRID_STEP) * GRID_STEP
    while x <= cv.ex1:
        od.line([cv.px(x, cv.ez0), cv.px(x, cv.ez1)], fill=(255, 255, 255, 30 if x % 30 else 60), width=1)
        x += GRID_STEP
    z = math.ceil(cv.ez0 / GRID_STEP) * GRID_STEP
    while z <= cv.ez1:
        od.line([cv.px(cv.ex0, z), cv.px(cv.ex1, z)], fill=(255, 255, 255, 30 if z % 30 else 60), width=1)
        z += GRID_STEP
    od.rectangle([cv.px(mn[0], mn[1]), cv.px(mx[0], mx[1])], outline=(255, 255, 255, 200), width=3)

    for p in design.get("paths", []):
        od.line(cv.pts(p["points"]), fill=PATH_COLOR, width=max(2, int(p.get("width", 3.0) * scale)), joint="curve")

    for p in sg.puddle_shapes(design.get("puddles", {})):
        if p["kind"] == "blob":
            for cx, cz, r in p["circles"]:
                x0, y0 = cv.px(cx - r, cz - r)
                x1, y1 = cv.px(cx + r, cz + r)
                od.ellipse([x0, y0, x1, y1], fill=PUDDLE_COLOR)
        else:
            od.polygon(cv.pts(p["points"]), fill=PUDDLE_COLOR)

    img = Image.alpha_composite(img.convert("RGBA"), over)
    d = ImageDraw.Draw(img)

    kinds = design.get("obstacle_kinds", {})
    for ob in design.get("obstacles", []):
        col = hex_rgb(kinds.get(ob["kind"], {}).get("color", ""))
        s = sg.obstacle_shape(ob)
        if s.kind == "circle":
            x0, y0 = cv.px(s.center[0] - s.radius, s.center[1] - s.radius)
            x1, y1 = cv.px(s.center[0] + s.radius, s.center[1] + s.radius)
            d.ellipse([x0, y0, x1, y1], fill=col, outline=(12, 12, 12), width=1)
        else:
            d.polygon(cv.pts(s.points), fill=col, outline=(12, 12, 12), width=1)

    for b in design.get("border_dressing", []):
        side = b.get("side", "")
        depth = float(b.get("depth", cv.margin))
        label = b.get("label", b.get("kind", ""))
        cxm, czm = (mn[0] + mx[0]) / 2, (mn[1] + mx[1]) / 2
        pos = {
            "north": (cxm, mn[1] - depth / 2), "south": (cxm, mx[1] + depth / 2),
            "west": (mn[0] - depth / 2, czm), "east": (mx[0] + depth / 2, czm),
        }.get(side)
        if pos:
            text(d, cv.px(*pos), f"外圍帶：{label}", f_small, fill=(220, 210, 190))

    for z in zones:
        cx, cz = sg.polygon_centroid(z["polygon"])
        if "label_at" in z:
            cx, cz = z["label_at"]
        text(d, cv.px(cx, cz), z.get("name", z["id"]), f_mid, fill=zone_color[z["id"]])
        text(d, (cv.px(cx, cz)[0], cv.px(cx, cz)[1] + 20), z["id"], f_small, fill=(230, 230, 230))

    anchors = design.get("event_anchors", {})
    cl = float(anchors.get("clearance", 10.0))
    for c in anchors.get("brazier_candidates", []):
        cx, cz = c["center"]
        p = cv.px(cx, cz)
        dashed_circle(d, p, cl * scale, BRAZIER_COLOR, width=2)
        r = 1.8 * scale
        d.ellipse([p[0] - r, p[1] - r, p[0] + r, p[1] + r], fill=BRAZIER_COLOR, outline=(10, 40, 15), width=2)
        text(d, (p[0], p[1] - r - 12), c["id"], f_small, fill=BRAZIER_COLOR)

    for lm in design.get("landmarks", []):
        cx, cz = lm["center"]
        p = cv.px(cx, cz)
        r = 1.6 * scale
        d.polygon([(p[0], p[1] - r), (p[0] + r, p[1]), (p[0], p[1] + r), (p[0] - r, p[1])],
                  fill=LANDMARK_COLOR, outline=(40, 30, 10), width=2)
        text(d, (p[0], p[1] + r + 12), lm.get("name", lm["id"]), f_small, fill=LANDMARK_COLOR)

    spawn = design.get("spawn", [0.0, 0.0])
    sp = cv.px(*spawn)
    clear = float(design.get("rules", {}).get("spawn_clearance", 20.0))
    dashed_circle(d, sp, clear * scale, (255, 255, 255), width=2, segments=64)
    d.line([(sp[0] - 12, sp[1]), (sp[0] + 12, sp[1])], fill=(255, 255, 255), width=4)
    d.line([(sp[0], sp[1] - 12), (sp[0], sp[1] + 12)], fill=(255, 255, 255), width=4)
    hw, hh = VIEW_FRAME[0] / 2, VIEW_FRAME[1] / 2
    d.rectangle([cv.px(spawn[0] - hw, spawn[1] - hh), cv.px(spawn[0] + hw, spawn[1] + hh)],
                outline=(90, 230, 255), width=2)
    text(d, cv.px(spawn[0], spawn[1] - hh - 2.5), "55° 戰鬥畫面約 48×28 m", f_small, fill=(90, 230, 255))

    for cam in design.get("cameras", []):
        p = cv.px(*cam["target"])
        d.ellipse([p[0] - 4, p[1] - 4, p[0] + 4, p[1] + 4], outline=(90, 230, 255), width=2)

    bx, by = 24, cv.h + TITLE_H - 30
    d.rectangle([bx, by, bx + 20 * scale, by + 8], fill=(255, 255, 255))
    text(d, (bx + 10 * scale, by - 14), "20 m", f_small)
    text(d, (cv.w - 60, TITLE_H + 34), "北 ↑ (-Z)", f_mid)
    for v in range(int(math.ceil(mn[0] / 30)) * 30, int(mx[0]) + 1, 30):
        text(d, (cv.px(v, mn[1])[0], TITLE_H + 12), str(v), f_small, fill=(200, 200, 200))
    for v in range(int(math.ceil(mn[1] / 30)) * 30, int(mx[1]) + 1, 30):
        text(d, (16, cv.px(mn[0], v)[1]), str(v), f_small, fill=(200, 200, 200))

    title = f"{design.get('map_id', '?')}　設計 v{design.get('version', '?')}　狀態：{design.get('status', '?')}"
    d.text((20, 16), title, font=f_big, fill=(240, 240, 240))
    draw_legend(d, cv, design, kinds, report, f_small, f_mid, f_big)
    return img.convert("RGB")


def draw_legend(d, cv: Canvas, design, kinds, report, f_small, f_mid, f_big) -> None:
    x0 = cv.w + 20
    y = TITLE_H + 10
    d.text((x0, y), "圖例", font=f_big, fill=(240, 240, 240))
    y += 40
    counts: dict[str, int] = {}
    for ob in design.get("obstacles", []):
        counts[ob["kind"]] = counts.get(ob["kind"], 0) + 1
    d.text((x0, y), f"障礙物（SOLID）共 {sum(counts.values())}", font=f_mid, fill=(230, 230, 230))
    y += 28
    for name, spec in kinds.items():
        col = hex_rgb(spec.get("color", ""))
        d.rectangle([x0, y + 3, x0 + 18, y + 19], fill=col, outline=(10, 10, 10))
        label = spec.get("label", name)
        d.text((x0 + 28, y), f"{label}　{counts.get(name, 0)}", font=f_small, fill=(220, 220, 220))
        y += 24
    y += 10
    symbols = [
        ("puddle", "灰泥水坑（減速）"), ("path", "舊車轍路（外觀）"), ("brazier", "火盆候選點（虛線 = 淨空）"),
        ("landmark", "地標"), ("spawn", "出生點（虛線 = 淨空）"), ("frame", "55° 戰鬥畫面大小"),
        ("fog", "霧常出現區（斜線）"),
    ]
    for key, label in symbols:
        if key == "puddle":
            d.rectangle([x0, y + 3, x0 + 18, y + 19], fill=PUDDLE_COLOR[:3])
        elif key == "path":
            d.rectangle([x0, y + 7, x0 + 18, y + 15], fill=PATH_COLOR[:3])
        elif key == "brazier":
            d.ellipse([x0 + 2, y + 3, x0 + 18, y + 19], fill=BRAZIER_COLOR)
        elif key == "landmark":
            d.polygon([(x0 + 9, y + 2), (x0 + 18, y + 11), (x0 + 9, y + 20), (x0, y + 11)], fill=LANDMARK_COLOR)
        elif key == "spawn":
            d.line([(x0, y + 11), (x0 + 18, y + 11)], fill=(255, 255, 255), width=3)
            d.line([(x0 + 9, y + 2), (x0 + 9, y + 20)], fill=(255, 255, 255), width=3)
        elif key == "frame":
            d.rectangle([x0, y + 4, x0 + 18, y + 18], outline=(90, 230, 255), width=2)
        else:
            for k in range(0, 18, 5):
                d.line([(x0 + k, y + 19), (x0 + k + 6, y + 3)], fill=(210, 205, 195), width=2)
        d.text((x0 + 28, y), label, font=f_small, fill=(220, 220, 220))
        y += 24
    decor = design.get("decor", [])
    if decor:
        y += 10
        d.text((x0, y), "裝飾（不擋路，組裝時散佈）", font=f_mid, fill=(230, 230, 230))
        y += 28
        for g in decor:
            d.text((x0, y), f"・{g.get('label', g['kind'])} @ {g.get('zone', '全圖')}", font=f_small, fill=(200, 200, 200))
            y += 22
    if report is not None:
        y += 14
        c = report.counts()
        d.text((x0, y), "自動檢查", font=f_mid, fill=(230, 230, 230))
        y += 28
        d.text((x0, y), f"通過 {c['pass']}　失敗 {c['fail']}　注意 {c['warn']}", font=f_small,
               fill=(255, 120, 110) if c["fail"] else (150, 230, 150))
        y += 24
        for item in report.items:
            if item["status"] in ("fail", "warn"):
                mark = "[X]" if item["status"] == "fail" else "[!]"
                raw = (
                    f"{mark} {item['name']}：{item['value']}"
                    .replace("−", "-")
                    .replace("≥", ">=")
                    .replace("≤", "<=")
                )
                max_w = LEGEND_W - 36
                col = (255, 120, 110) if item["status"] == "fail" else (255, 210, 120)
                line = ""
                for ch in raw:
                    if d.textlength(line + ch, font=f_small) > max_w and line:
                        d.text((x0, y), line, font=f_small, fill=col)
                        y += 20
                        line = "  " + ch
                    else:
                        line += ch
                if line:
                    d.text((x0, y), line, font=f_small, fill=col)
                    y += 24


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("design")
    ap.add_argument("--out", default="")
    ap.add_argument("--scale", type=float, default=6.0)
    ap.add_argument("--no-validate", action="store_true")
    args = ap.parse_args()
    design = json.loads(pathlib.Path(args.design).read_text(encoding="utf-8"))
    report = None
    if not args.no_validate:
        import validate_design as vd

        report, _ = vd.validate(design)
    img = render(design, args.scale, report)
    out = pathlib.Path(args.out) if args.out else pathlib.Path(".artifacts") / "scene" / design.get("map_id", "unknown") / "topdown.png"
    out.parent.mkdir(parents=True, exist_ok=True)
    img.save(out)
    print(f"[topdown] {img.size[0]}x{img.size[1]}，寫入 {out}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
