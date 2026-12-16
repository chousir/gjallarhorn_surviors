"""把設計 JSON 的 terrain.features 烘成高度格（預覽用）。

特徵與參數照 docs/reports/3d-terrain-evaluation.md 3.1（main 分支）：valley、mound、basin、plateau。
只用 smoothstep、線性與 sqrt。正式的烘焙器是 main 的 TerrainField，兩者的差異在合併時對照。

用法：
    python tools/scene/terrain_preview.py <design.json> [--out <png>]
"""

from __future__ import annotations

import argparse
import json
import math
import pathlib
import sys

import numpy as np

sys.dont_write_bytecode = True
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import scene_geom as sg  # noqa: E402

DEFAULT_CELL = 0.5
PUDDLE_DEPTH = 0.15


def smoothstep(t: np.ndarray) -> np.ndarray:
    t = np.clip(t, 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def _ellipse_r(gx, gz, center, radii, angle_deg) -> np.ndarray:
    a = math.radians(angle_deg)
    ca, sa = math.cos(a), math.sin(a)
    dx, dz = gx - center[0], gz - center[1]
    lx = dx * ca + dz * sa
    lz = -dx * sa + dz * ca
    return np.sqrt((lx / radii[0]) ** 2 + (lz / radii[1]) ** 2)


def _valley(gx, gz, f) -> np.ndarray:
    d = sg.segment_distance(gx, gz, f["path"])
    half = f["width"] * 0.5
    shoulder = max(f.get("shoulder", 0.0), 1e-6)
    t = (d - half) / shoulder
    return -f["depth"] * (1.0 - smoothstep(t))


def _bump(gx, gz, f, sign: float, key: str) -> np.ndarray:
    r = _ellipse_r(gx, gz, f["center"], f["radii"], f.get("angle", 0.0))
    return sign * f[key] * (1.0 - smoothstep(r))


def _plateau(grid: sg.Grid, gx, gz, f, base: np.ndarray) -> np.ndarray:
    pts = [tuple(p) for p in f["outline"]]
    inside = sg.polygon_mask(grid, pts)
    edge = sg.segment_distance(gx, gz, pts + [pts[0]])
    rim = max(f.get("rim", 0.6), 1e-6)
    h = np.where(inside, f["height"] * np.clip(edge / rim, 0.0, 1.0), 0.0)
    out = np.maximum(base, h)
    for ramp in f.get("ramps", []):
        ax, az = ramp["from"]
        bx, bz = ramp["to"]
        dx, dz = bx - ax, bz - az
        ll = dx * dx + dz * dz
        t = np.clip(((gx - ax) * dx + (gz - az) * dz) / ll, 0.0, 1.0)
        near = sg.segment_distance(gx, gz, [(ax, az), (bx, bz)]) <= ramp["width"] * 0.5
        ramp_h = f["height"] * (1.0 - t) + base * t
        out = np.where(near, np.maximum(ramp_h, base), out)
    return out


def bake(design: dict, margin: float = 0.0) -> tuple[sg.Grid, np.ndarray]:
    """回傳 (grid, H)。H 的形狀是 [rows, cols]，單位公尺，平地為 0。"""
    terrain = design.get("terrain", {})
    cell = float(terrain.get("cell", DEFAULT_CELL))
    grid = sg.Grid.from_bounds(design["bounds"], cell, margin)
    gx, gz = grid.centers()
    dig = np.zeros(gx.shape)
    rise = np.zeros(gx.shape)
    plateaus = []
    for f in terrain.get("features", []):
        t = f["type"]
        if t == "valley":
            dig = np.minimum(dig, _valley(gx, gz, f))
        elif t == "basin":
            dig = np.minimum(dig, _bump(gx, gz, f, -1.0, "depth"))
        elif t == "mound":
            rise = np.maximum(rise, _bump(gx, gz, f, 1.0, "height"))
        elif t == "plateau":
            plateaus.append(f)
        else:
            raise ValueError(f"未知的地形特徵：{t}")
    h = dig + rise
    for f in plateaus:
        h = _plateau(grid, gx, gz, f, h)
    for shape in sg.puddle_shapes(design.get("puddles", {})):
        h = np.where(sg.puddle_mask(grid, shape), h - PUDDLE_DEPTH, h)
    return grid, h


def slope(grid: sg.Grid, h: np.ndarray) -> np.ndarray:
    dz, dx = np.gradient(h, grid.cell)
    return np.hypot(dx, dz)


def height_at(grid: sg.Grid, h: np.ndarray, x: float, z: float) -> float:
    r, c = grid.index_of(x, z)
    return float(h[r, c])


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("design")
    ap.add_argument("--out", default="")
    args = ap.parse_args()
    design = json.loads(pathlib.Path(args.design).read_text(encoding="utf-8"))
    grid, h = bake(design)
    s = slope(grid, h)
    print(f"[terrain] {grid.cols}x{grid.rows} 格（{grid.cell} m）")
    print(f"[terrain] 高度 {h.min():.2f} ～ {h.max():.2f} m，最大坡度 {s.max():.3f}")
    if args.out:
        from PIL import Image

        lo, hi = float(h.min()), float(h.max())
        span = max(hi - lo, 1e-6)
        img = ((h - lo) / span * 255.0).astype(np.uint8)
        out = pathlib.Path(args.out)
        out.parent.mkdir(parents=True, exist_ok=True)
        Image.fromarray(img, mode="L").save(out)
        print(f"[terrain] 寫入 {out}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
