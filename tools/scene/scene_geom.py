"""場景設計共用的幾何：障礙物外形、形狀間距、點陣化。

座標一律是遊戲的 XZ 平面（公尺）；陣列索引 [row, col] 對應 [z, x]。
"""

from __future__ import annotations

import math
from dataclasses import dataclass, field

import numpy as np

CIRCLE_SEGMENTS = 24
TOUCH_EPS = 0.05


@dataclass
class Shape:
    """一個障礙物或區域的外形。kind 是 circle 或 polygon（方塊轉成四邊形）。"""

    kind: str
    center: tuple[float, float]
    radius: float = 0.0
    points: list[tuple[float, float]] = field(default_factory=list)

    def bbox(self) -> tuple[float, float, float, float]:
        if self.kind == "circle":
            cx, cz = self.center
            r = self.radius
            return (cx - r, cz - r, cx + r, cz + r)
        xs = [p[0] for p in self.points]
        zs = [p[1] for p in self.points]
        return (min(xs), min(zs), max(xs), max(zs))


def box_points(center, size, angle_deg: float) -> list[tuple[float, float]]:
    """方塊的四個角。size = [長(沿 X), 寬(沿 Z)]，angle 為繞 Y 的角度（度）。"""
    cx, cz = center
    hx, hz = size[0] * 0.5, size[1] * 0.5
    a = math.radians(angle_deg)
    ca, sa = math.cos(a), math.sin(a)
    out = []
    for lx, lz in ((-hx, -hz), (hx, -hz), (hx, hz), (-hx, hz)):
        out.append((cx + lx * ca - lz * sa, cz + lx * sa + lz * ca))
    return out


def obstacle_shape(ob: dict, kinds: dict | None = None) -> Shape:
    shape = ob.get("shape")
    if not shape and kinds and ob.get("kind") in kinds:
        shape = kinds[ob["kind"]].get("shape")
    if not shape:
        shape = "box" if "size" in ob else "cylinder"
    if shape == "cylinder":
        return Shape("circle", tuple(ob["center"]), radius=float(ob["radius"]))
    pts = box_points(ob["center"], ob["size"], float(ob.get("angle", 0.0)))
    return Shape("polygon", tuple(ob["center"]), points=pts)


def _seg_point_dist(px, pz, ax, az, bx, bz) -> float:
    dx, dz = bx - ax, bz - az
    ll = dx * dx + dz * dz
    t = 0.0 if ll <= 1e-12 else max(0.0, min(1.0, ((px - ax) * dx + (pz - az) * dz) / ll))
    qx, qz = ax + t * dx, az + t * dz
    return math.hypot(px - qx, pz - qz)


def point_in_polygon(px: float, pz: float, pts) -> bool:
    inside = False
    n = len(pts)
    j = n - 1
    for i in range(n):
        xi, zi = pts[i]
        xj, zj = pts[j]
        if (zi > pz) != (zj > pz):
            x_cross = (xj - xi) * (pz - zi) / (zj - zi) + xi
            if px < x_cross:
                inside = not inside
        j = i
    return inside


def point_polygon_dist(px: float, pz: float, pts) -> float:
    """點到多邊形的距離；點在內部時為 0。"""
    if point_in_polygon(px, pz, pts):
        return 0.0
    n = len(pts)
    return min(_seg_point_dist(px, pz, *pts[i], *pts[(i + 1) % n]) for i in range(n))


def _segments_intersect(a, b, c, d) -> bool:
    def orient(p, q, r):
        return (q[0] - p[0]) * (r[1] - p[1]) - (q[1] - p[1]) * (r[0] - p[0])

    o1, o2 = orient(a, b, c), orient(a, b, d)
    o3, o4 = orient(c, d, a), orient(c, d, b)
    return (o1 * o2 < 0) and (o3 * o4 < 0)


def polygon_polygon_dist(p1, p2) -> float:
    for p in p1:
        if point_in_polygon(p[0], p[1], p2):
            return 0.0
    for p in p2:
        if point_in_polygon(p[0], p[1], p1):
            return 0.0
    n1, n2 = len(p1), len(p2)
    for i in range(n1):
        for j in range(n2):
            if _segments_intersect(p1[i], p1[(i + 1) % n1], p2[j], p2[(j + 1) % n2]):
                return 0.0
    best = math.inf
    for p in p1:
        for j in range(n2):
            best = min(best, _seg_point_dist(p[0], p[1], *p2[j], *p2[(j + 1) % n2]))
    for p in p2:
        for i in range(n1):
            best = min(best, _seg_point_dist(p[0], p[1], *p1[i], *p1[(i + 1) % n1]))
    return best


def shape_gap(a: Shape, b: Shape) -> float:
    """兩個外形之間的淨距（重疊或相接為 0）。"""
    if a.kind == "circle" and b.kind == "circle":
        d = math.hypot(a.center[0] - b.center[0], a.center[1] - b.center[1])
        return max(0.0, d - a.radius - b.radius)
    if a.kind == "circle":
        return max(0.0, point_polygon_dist(a.center[0], a.center[1], b.points) - a.radius)
    if b.kind == "circle":
        return max(0.0, point_polygon_dist(b.center[0], b.center[1], a.points) - b.radius)
    return polygon_polygon_dist(a.points, b.points)


def point_shape_dist(px: float, pz: float, s: Shape) -> float:
    if s.kind == "circle":
        return max(0.0, math.hypot(px - s.center[0], pz - s.center[1]) - s.radius)
    return point_polygon_dist(px, pz, s.points)


def polygon_area(pts) -> float:
    a = 0.0
    n = len(pts)
    for i in range(n):
        x1, z1 = pts[i]
        x2, z2 = pts[(i + 1) % n]
        a += x1 * z2 - x2 * z1
    return abs(a) * 0.5


def polygon_centroid(pts) -> tuple[float, float]:
    xs = [p[0] for p in pts]
    zs = [p[1] for p in pts]
    return (sum(xs) / len(xs), sum(zs) / len(zs))


@dataclass
class Grid:
    """以格中心取樣的分析格。"""

    min_x: float
    min_z: float
    cell: float
    cols: int
    rows: int

    @staticmethod
    def from_bounds(bounds: dict, cell: float, margin: float = 0.0) -> "Grid":
        mn = bounds["min"]
        mx = bounds["max"]
        min_x, min_z = mn[0] - margin, mn[1] - margin
        cols = int(round((mx[0] - mn[0] + 2 * margin) / cell))
        rows = int(round((mx[1] - mn[1] + 2 * margin) / cell))
        return Grid(min_x, min_z, cell, cols, rows)

    def centers(self) -> tuple[np.ndarray, np.ndarray]:
        xs = self.min_x + (np.arange(self.cols) + 0.5) * self.cell
        zs = self.min_z + (np.arange(self.rows) + 0.5) * self.cell
        return np.meshgrid(xs, zs)

    def index_of(self, x: float, z: float) -> tuple[int, int]:
        c = int(math.floor((x - self.min_x) / self.cell))
        r = int(math.floor((z - self.min_z) / self.cell))
        return (min(max(r, 0), self.rows - 1), min(max(c, 0), self.cols - 1))

    def inside_bounds_mask(self, bounds: dict) -> np.ndarray:
        gx, gz = self.centers()
        mn, mx = bounds["min"], bounds["max"]
        return (gx >= mn[0]) & (gx <= mx[0]) & (gz >= mn[1]) & (gz <= mx[1])


def polygon_mask(grid: Grid, pts) -> np.ndarray:
    """多邊形內部的格（奇偶規則，向量化）。"""
    gx, gz = grid.centers()
    inside = np.zeros(gx.shape, dtype=bool)
    n = len(pts)
    j = n - 1
    for i in range(n):
        xi, zi = pts[i]
        xj, zj = pts[j]
        if zi != zj:
            cond = (zi > gz) != (zj > gz)
            x_cross = (xj - xi) * (gz - zi) / (zj - zi) + xi
            inside ^= cond & (gx < x_cross)
        j = i
    return inside


def circle_mask(grid: Grid, cx: float, cz: float, r: float) -> np.ndarray:
    gx, gz = grid.centers()
    return (gx - cx) ** 2 + (gz - cz) ** 2 <= r * r


def shape_mask(grid: Grid, s: Shape, inflate: float = 0.0) -> np.ndarray:
    if s.kind == "circle":
        return circle_mask(grid, s.center[0], s.center[1], s.radius + inflate)
    m = polygon_mask(grid, s.points)
    if inflate > 0.0:
        gx, gz = grid.centers()
        n = len(s.points)
        for i in range(n):
            ax, az = s.points[i]
            bx, bz = s.points[(i + 1) % n]
            m |= segment_distance(gx, gz, [(ax, az), (bx, bz)]) <= inflate
    return m


def segment_distance(gx: np.ndarray, gz: np.ndarray, path) -> np.ndarray:
    """每格到折線的距離（向量化）。"""
    best = np.full(gx.shape, np.inf)
    for (ax, az), (bx, bz) in zip(path[:-1], path[1:]):
        dx, dz = bx - ax, bz - az
        ll = dx * dx + dz * dz
        if ll <= 1e-12:
            d = np.hypot(gx - ax, gz - az)
        else:
            t = np.clip(((gx - ax) * dx + (gz - az) * dz) / ll, 0.0, 1.0)
            d = np.hypot(gx - (ax + t * dx), gz - (az + t * dz))
        best = np.minimum(best, d)
    return best


def puddle_shapes(puddles: dict) -> list[dict]:
    """把水坑資料攤成 [{kind, circles|points}]；接受舊的 circles 與 6I 的 shapes 兩種寫法。"""
    out = []
    for c in puddles.get("circles", []):
        out.append({"kind": "blob", "circles": [list(c)]})
    for s in puddles.get("shapes", []):
        if "blob" in s:
            out.append({"kind": "blob", "circles": [list(c) for c in s["blob"]]})
        elif "polygon" in s:
            out.append({"kind": "polygon", "points": [tuple(p) for p in s["polygon"]]})
    return out


def puddle_mask(grid: Grid, shape: dict) -> np.ndarray:
    if shape["kind"] == "blob":
        m = np.zeros((grid.rows, grid.cols), dtype=bool)
        for cx, cz, r in shape["circles"]:
            m |= circle_mask(grid, cx, cz, r)
        return m
    return polygon_mask(grid, shape["points"])


def puddle_center(shape: dict) -> tuple[float, float]:
    if shape["kind"] == "blob":
        cs = shape["circles"]
        return (sum(c[0] for c in cs) / len(cs), sum(c[1] for c in cs) / len(cs))
    return polygon_centroid(shape["points"])
