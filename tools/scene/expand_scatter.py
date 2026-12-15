"""展開設計 JSON 的 scatter_groups，把結果寫進 obstacles（固定種子，重跑結果相同）。

規則（照 phase-06i WP6I.14）：
- 縫只能是 0（重疊或相接，只在同一團內）或 ≥ min_gap（預設 3 公尺）。
- 避開出生點淨空、火盆候選點淨空、地標保留圈、水坑、路面、邊界。
- 先刪掉同一組上次產生的障礙物（id 前綴 s_<組 id>_），手放的障礙物不動。

用法：
    python tools/scene/expand_scatter.py <design.json> [--out <design.json>]
離開碼：0 = 每組都放滿；1 = 有組放不滿（仍會寫出結果）。
"""

from __future__ import annotations

import argparse
import json
import math
import pathlib
import random
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import scene_geom as sg  # noqa: E402

DEFAULT_MIN_GAP = 3.0
DEFAULT_SPAWN_CLEARANCE = 20.0
DEFAULT_LANDMARK_KEEPOUT = 4.0
PUDDLE_MARGIN = 1.0
PATH_MARGIN = 1.0
BOUNDS_MARGIN = 2.0
ATTEMPTS_PER_ITEM = 600


def rules_of(design: dict) -> dict:
    return design.get("rules", {})


def _rand_range(rng: random.Random, rng_pair) -> float:
    lo, hi = rng_pair
    return lo + (hi - lo) * rng.random()


def make_obstacle(rng: random.Random, kind: str, spec: dict, x: float, z: float) -> dict:
    ob = {"kind": kind, "center": [round(x, 2), round(z, 2)]}
    if spec["shape"] == "cylinder":
        ob["shape"] = "cylinder"
        ob["radius"] = round(_rand_range(rng, spec["radius"]), 2)
    else:
        ob["shape"] = "box"
        lo, hi = spec["size_min"], spec["size_max"]
        ob["size"] = [round(_rand_range(rng, (lo[0], hi[0])), 2), round(_rand_range(rng, (lo[1], hi[1])), 2)]
        ob["angle"] = round(rng.uniform(0.0, 180.0), 1)
    ob["height"] = round(_rand_range(rng, spec["height"]), 2)
    return ob


def bounding_radius(ob: dict) -> float:
    shape = ob.get("shape", "box" if "size" in ob else "cylinder")
    if shape == "cylinder":
        return float(ob["radius"])
    return 0.5 * math.hypot(ob["size"][0], ob["size"][1])


class Keepouts:
    """放置時要避開的東西；一次建好，逐點查詢。"""

    def __init__(self, design: dict):
        r = rules_of(design)
        self.bounds = design["bounds"]
        self.spawn = tuple(design.get("spawn", [0.0, 0.0]))
        self.spawn_clear = float(r.get("spawn_clearance", DEFAULT_SPAWN_CLEARANCE))
        anchors = design.get("event_anchors", {})
        self.brazier_clear = float(anchors.get("clearance", 0.0))
        self.braziers = [tuple(b["center"]) for b in anchors.get("brazier_candidates", [])]
        self.landmarks = [
            (tuple(lm["center"]), float(lm.get("keepout", DEFAULT_LANDMARK_KEEPOUT)))
            for lm in design.get("landmarks", [])
        ]
        self.puddles = sg.puddle_shapes(design.get("puddles", {}))
        self.paths = [(p["points"], float(p.get("width", 0.0))) for p in design.get("paths", [])]

    def blocked(self, ob: dict) -> bool:
        x, z = ob["center"]
        rad = bounding_radius(ob)
        mn, mx = self.bounds["min"], self.bounds["max"]
        m = BOUNDS_MARGIN + rad
        if x < mn[0] + m or x > mx[0] - m or z < mn[1] + m or z > mx[1] - m:
            return True
        if math.hypot(x - self.spawn[0], z - self.spawn[1]) < self.spawn_clear + rad:
            return True
        for bx, bz in self.braziers:
            if math.hypot(x - bx, z - bz) < self.brazier_clear + rad:
                return True
        for (lx, lz), keep in self.landmarks:
            if math.hypot(x - lx, z - lz) < keep + rad:
                return True
        for p in self.puddles:
            if _near_puddle(p, x, z, rad + PUDDLE_MARGIN):
                return True
        for pts, width in self.paths:
            for a, b in zip(pts[:-1], pts[1:]):
                if sg._seg_point_dist(x, z, a[0], a[1], b[0], b[1]) < width * 0.5 + PATH_MARGIN + rad:
                    return True
        return False


def _near_puddle(p: dict, x: float, z: float, dist: float) -> bool:
    if p["kind"] == "blob":
        return any(math.hypot(x - cx, z - cz) < r + dist for cx, cz, r in p["circles"])
    return sg.point_polygon_dist(x, z, p["points"]) < dist


def _gap_ok(shape: sg.Shape, others: list[sg.Shape], min_gap: float, allow_touch: list[sg.Shape]) -> bool:
    for o in others:
        g = sg.shape_gap(shape, o)
        if g < min_gap:
            return False
    for o in allow_touch:
        g = sg.shape_gap(shape, o)
        if sg.TOUCH_EPS < g < min_gap:
            return False
    return True


def _sample_in_zone(rng: random.Random, zone_pts) -> tuple[float, float]:
    xs = [p[0] for p in zone_pts]
    zs = [p[1] for p in zone_pts]
    for _ in range(200):
        x = rng.uniform(min(xs), max(xs))
        z = rng.uniform(min(zs), max(zs))
        if sg.point_in_polygon(x, z, zone_pts):
            return (x, z)
    return (sum(xs) / len(xs), sum(zs) / len(zs))


def expand_group(design: dict, group: dict, placed: list[dict], keep: Keepouts) -> list[dict]:
    kinds = design["obstacle_kinds"]
    spec = kinds[group["kind"]]
    zones = {z["id"]: [tuple(p) for p in z["polygon"]] for z in design.get("zones", [])}
    zone_pts = zones[group["zone"]]
    rng = random.Random(int(group.get("seed", 0)))
    min_gap = float(group.get("min_gap", rules_of(design).get("min_gap", DEFAULT_MIN_GAP)))
    target = int(group["count"])
    cluster = group.get("cluster")
    prefix = f"s_{group['id']}_"
    placed_shapes = [sg.obstacle_shape(o) for o in placed]
    out: list[dict] = []

    def try_single(x: float, z: float) -> dict | None:
        ob = make_obstacle(rng, group["kind"], spec, x, z)
        if not sg.point_in_polygon(x, z, zone_pts) or keep.blocked(ob):
            return None
        if not _gap_ok(sg.obstacle_shape(ob), placed_shapes, min_gap, []):
            return None
        return ob

    attempts = 0
    limit = ATTEMPTS_PER_ITEM * max(target, 1)
    while len(out) < target and attempts < limit:
        attempts += 1
        x, z = _sample_in_zone(rng, zone_pts)
        if not cluster:
            ob = try_single(x, z)
            if ob is not None:
                out.append(ob)
                placed_shapes.append(sg.obstacle_shape(ob))
            continue
        first = try_single(x, z)
        if first is None:
            continue
        lo, hi = cluster.get("size", [3, 5])
        size = min(rng.randint(int(lo), int(hi)), target - len(out))
        members = [first]
        member_shapes = [sg.obstacle_shape(first)]
        tries = 0
        while len(members) < size and tries < 80:
            tries += 1
            base = members[rng.randrange(len(members))]
            ob = make_obstacle(rng, group["kind"], spec, 0.0, 0.0)
            overlap = rng.uniform(0.15, 0.4)
            dist = bounding_radius(base) + bounding_radius(ob) - overlap
            ang = rng.uniform(0.0, 2.0 * math.pi)
            ob["center"] = [
                round(base["center"][0] + dist * math.cos(ang), 2),
                round(base["center"][1] + dist * math.sin(ang), 2),
            ]
            if not sg.point_in_polygon(ob["center"][0], ob["center"][1], zone_pts) or keep.blocked(ob):
                continue
            shape = sg.obstacle_shape(ob)
            if not _gap_ok(shape, placed_shapes, min_gap, member_shapes):
                continue
            members.append(ob)
            member_shapes.append(shape)
        out.extend(members)
        placed_shapes.extend(member_shapes)
    for i, ob in enumerate(out, start=1):
        ob["id"] = f"{prefix}{i:03d}"
        ob["zone"] = group["zone"]
        ob["group"] = group["id"]
    return out


def ordered(ob: dict) -> dict:
    keys = ["id", "kind", "shape", "center", "radius", "size", "angle", "height", "zone", "group", "landmark", "note"]
    return {k: ob[k] for k in keys if k in ob} | {k: v for k, v in ob.items() if k not in keys}


def expand(design: dict) -> tuple[dict, list[str]]:
    groups = design.get("scatter_groups", [])
    gen_prefixes = tuple(f"s_{g['id']}_" for g in groups)
    manual = [o for o in design.get("obstacles", []) if not str(o.get("id", "")).startswith(gen_prefixes)]
    keep = Keepouts(design)
    placed = list(manual)
    shortfalls = []
    for g in groups:
        got = expand_group(design, g, placed, keep)
        if len(got) < int(g["count"]):
            shortfalls.append(f"{g['id']}：要 {g['count']}，只放得下 {len(got)}")
        placed.extend(got)
    result = dict(design)
    result["obstacles"] = [ordered(o) for o in placed]
    return result, shortfalls


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("design")
    ap.add_argument("--out", default="")
    args = ap.parse_args()
    src = pathlib.Path(args.design)
    design = json.loads(src.read_text(encoding="utf-8"))
    result, shortfalls = expand(design)
    out = pathlib.Path(args.out) if args.out else src
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps(result, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"[scatter] 障礙物共 {len(result['obstacles'])} 個，寫入 {out}")
    for s in shortfalls:
        print(f"[scatter] 放不滿：{s}")
    return 1 if shortfalls else 0


if __name__ == "__main__":
    sys.exit(main())
