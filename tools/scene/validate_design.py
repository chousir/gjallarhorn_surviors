"""檢查場景設計 JSON 是否符合倖存者類地圖的規則，輸出 JSON 與 Markdown 報告。

門檻預設值取自 phase-06i 第 6 節（main 分支）與 story.md 第五章；設計檔的 rules 可以覆寫。

用法：
    python tools/scene/validate_design.py <design.json> [--out-dir <dir>]
離開碼：0 = 沒有 fail；1 = 至少一項 fail；2 = 讀檔或格式錯誤。
"""

from __future__ import annotations

import argparse
import json
import math
import pathlib
import random
import sys

import numpy as np
from scipy import ndimage
from scipy.sparse import csr_matrix
from scipy.sparse.csgraph import dijkstra

sys.dont_write_bytecode = True
HERE = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import scene_geom as sg  # noqa: E402
import terrain_preview as tp  # noqa: E402

SCHEMA_PATH = HERE.parent.parent / "pipelines" / "scene" / "scene_design.schema.json"

DEFAULT_RULES = {
    "open_ratio": 0.6,
    "open_distance": 4.0,
    "min_gap": 3.0,
    "player_radius": 0.5,
    "min_component_area": 2.0,
    "detour_max": 1.8,
    "detour_min_distance": 10.0,
    "detour_sources": 8,
    "relief_window": 68.0,
    "relief_window_max": 3.0,
    "relief_total_max": 4.0,
    "no_cliffs": True,
    "spawn_clearance": 20.0,
    "spawn_slope_max": 0.2,
    "obstacle_count": [180, 240],
    "puddle_count": [14, 20],
    "large_puddles": [3, 5],
    "large_puddle_area": [60.0, 200.0],
    "depression_depth": 0.2,
    "brazier_count": [10, 12],
    "poi_max_distance": 45.0,
    "event_radius": 7.5,
    "event_space_ratio": 0.3,
}

PASS, FAIL, WARN, INFO = "pass", "fail", "warn", "info"


class Report:
    def __init__(self, design: dict):
        self.design = design
        self.items: list[dict] = []

    def add(self, cid: str, name: str, status: str, value, threshold="", detail: str = "") -> None:
        self.items.append(
            {"id": cid, "name": name, "status": status, "value": value, "threshold": threshold, "detail": detail}
        )

    def failed(self) -> bool:
        return any(i["status"] == FAIL for i in self.items)

    def counts(self) -> dict:
        out = {PASS: 0, FAIL: 0, WARN: 0, INFO: 0}
        for i in self.items:
            out[i["status"]] += 1
        return out

    def to_markdown(self) -> str:
        c = self.counts()
        d = self.design
        lines = [
            f"# 場景設計檢查：`{d.get('map_id', '?')}`",
            "",
            f"- 狀態：`{d.get('status', '?')}`；結果：通過 {c[PASS]}、失敗 {c[FAIL]}、注意 {c[WARN]}、資訊 {c[INFO]}",
            "",
            "| 檢查 | 結果 | 數值 | 門檻 | 說明 |",
            "| --- | --- | --- | --- | --- |",
        ]
        label = {PASS: "通過", FAIL: "**失敗**", WARN: "注意", INFO: "資訊"}
        for i in self.items:
            detail = str(i["detail"]).replace("|", "／").replace("\n", "<br>")
            lines.append(f"| {i['name']} | {label[i['status']]} | {i['value']} | {i['threshold']} | {detail} |")
        return "\n".join(lines) + "\n"


def rules_of(design: dict) -> dict:
    r = dict(DEFAULT_RULES)
    r.update(design.get("rules", {}))
    return r


def check_schema(design: dict, schema: dict) -> list[str]:
    """輕量格式檢查：頂層欄位要在 schema 宣告、必填欄位要有、kind 與 zone 引用存在、id 不重複。"""
    problems = []
    props = schema.get("properties", {})
    for key in design:
        if key not in props:
            problems.append(f"頂層欄位 `{key}` 沒有在 schema 宣告")
    for key in schema.get("required", []):
        if key not in design:
            problems.append(f"缺必填欄位 `{key}`")
    kinds = design.get("obstacle_kinds", {})
    for name, spec in kinds.items():
        if spec.get("shape") not in ("cylinder", "box"):
            problems.append(f"障礙物種類 `{name}` 的 shape 必須是 cylinder 或 box")
    zones = {z["id"] for z in design.get("zones", [])}
    seen: set[str] = set()
    for ob in design.get("obstacles", []):
        oid = ob.get("id", "")
        if not oid:
            problems.append(f"障礙物缺 id：{ob.get('center')}")
        elif oid in seen:
            problems.append(f"障礙物 id 重複：{oid}")
        seen.add(oid)
        if ob.get("kind") not in kinds:
            problems.append(f"{oid}：種類 `{ob.get('kind')}` 沒有定義")
        else:
            expected_shape = kinds[ob["kind"]].get("shape")
            actual_shape = ob.get("shape", expected_shape)
            if actual_shape != expected_shape:
                problems.append(f"{oid}：shape `{actual_shape}` 與種類 `{ob['kind']}`（{expected_shape}）不符")
            if expected_shape == "cylinder":
                if float(ob.get("radius", 0.0)) <= 0.0:
                    problems.append(f"{oid}：圓柱缺正數 radius")
            elif expected_shape == "box":
                sz = ob.get("size")
                if not (isinstance(sz, list) and len(sz) == 2 and sz[0] > 0 and sz[1] > 0):
                    problems.append(f"{oid}：方塊缺正數 size [長, 寬]")
        if ob.get("zone") and ob["zone"] not in zones:
            problems.append(f"{oid}：分區 `{ob['zone']}` 不存在")
    for g in design.get("scatter_groups", []):
        if g.get("kind") not in kinds:
            problems.append(f"散佈組 {g.get('id')}：種類 `{g.get('kind')}` 沒有定義")
        if g.get("zone") not in zones:
            problems.append(f"散佈組 {g.get('id')}：分區 `{g.get('zone')}` 不存在")
    for b in design.get("event_anchors", {}).get("brazier_candidates", []):
        if b.get("zone") not in zones:
            problems.append(f"火盆候選點 {b.get('id')}：分區 `{b.get('zone')}` 不存在")
    return problems


def rasterize_obstacles(grid: sg.Grid, shapes: list[sg.Shape], inflate: float = 0.0) -> np.ndarray:
    gx, gz = grid.centers()
    mask = np.zeros((grid.rows, grid.cols), dtype=bool)
    for s in shapes:
        x0, z0, x1, z1 = s.bbox()
        r0, c0 = grid.index_of(x0 - inflate - grid.cell, z0 - inflate - grid.cell)
        r1, c1 = grid.index_of(x1 + inflate + grid.cell, z1 + inflate + grid.cell)
        sub = sg.Grid(grid.min_x + c0 * grid.cell, grid.min_z + r0 * grid.cell, grid.cell, c1 - c0 + 1, r1 - r0 + 1)
        mask[r0 : r1 + 1, c0 : c1 + 1] |= sg.shape_mask(sub, s, inflate)
    return mask


def narrow_gaps(shapes: list[sg.Shape], ids: list[str], min_gap: float) -> list[tuple[float, str, str]]:
    bad = []
    boxes = [s.bbox() for s in shapes]
    n = len(shapes)
    for i in range(n):
        ax0, az0, ax1, az1 = boxes[i]
        for j in range(i + 1, n):
            bx0, bz0, bx1, bz1 = boxes[j]
            if bx0 - ax1 >= min_gap or ax0 - bx1 >= min_gap or bz0 - az1 >= min_gap or az0 - bz1 >= min_gap:
                continue
            g = sg.shape_gap(shapes[i], shapes[j])
            if sg.TOUCH_EPS < g < min_gap:
                bad.append((g, ids[i], ids[j]))
    bad.sort()
    return bad


def grid_graph(free: np.ndarray, cell: float) -> csr_matrix:
    rows, cols = free.shape
    idx = np.arange(rows * cols).reshape(rows, cols)
    src, dst, w = [], [], []
    for dr, dc, cost in ((0, 1, 1.0), (1, 0, 1.0), (1, 1, math.sqrt(2)), (1, -1, math.sqrt(2))):
        r0, r1 = max(0, -dr), rows - max(0, dr)
        c0, c1 = max(0, -dc), cols - max(0, dc)
        a = free[r0:r1, c0:c1]
        b = free[r0 + dr : r1 + dr, c0 + dc : c1 + dc]
        if dr and dc:
            a = a & free[r0 + dr : r1 + dr, c0:c1] & free[r0:r1, c0 + dc : c1 + dc]
        ok = a & b
        ia = idx[r0:r1, c0:c1][ok]
        ib = idx[r0 + dr : r1 + dr, c0 + dc : c1 + dc][ok]
        src.extend([ia, ib])
        dst.extend([ib, ia])
        w.extend([np.full(ia.shape, cost * cell)] * 2)
    s = np.concatenate(src)
    d = np.concatenate(dst)
    ww = np.concatenate(w)
    return csr_matrix((ww, (s, d)), shape=(rows * cols, rows * cols))


def octile(dr: np.ndarray, dc: np.ndarray, cell: float) -> np.ndarray:
    a = np.abs(dr)
    b = np.abs(dc)
    return (np.maximum(a, b) + (math.sqrt(2) - 1.0) * np.minimum(a, b)) * cell


def validate(design: dict, schema: dict | None = None) -> tuple[Report, dict]:
    """回傳 (報告, 供繪圖用的中間結果)。"""
    rep = Report(design)
    r = rules_of(design)
    if schema is None and SCHEMA_PATH.exists():
        schema = json.loads(SCHEMA_PATH.read_text(encoding="utf-8"))
    problems = check_schema(design, schema or {})
    rep.add(
        "schema", "格式與引用", FAIL if problems else PASS, len(problems), "0", "\n".join(problems[:12])
    )
    if problems:
        return rep, {}

    grid, h = tp.bake(design)
    inside = grid.inside_bounds_mask(design["bounds"])
    obstacles = design.get("obstacles", [])
    shapes = [sg.obstacle_shape(o) for o in obstacles]
    ids = [o["id"] for o in obstacles]
    mn, mx = design["bounds"]["min"], design["bounds"]["max"]

    out_of_bounds = [
        o["id"] for o, s in zip(obstacles, shapes)
        if s.bbox()[0] < mn[0] or s.bbox()[1] < mn[1] or s.bbox()[2] > mx[0] or s.bbox()[3] > mx[1]
    ]
    rep.add("bounds", "障礙物在邊界內", FAIL if out_of_bounds else PASS, len(out_of_bounds), "0",
            "、".join(out_of_bounds[:10]))

    lo, hi = r["obstacle_count"]
    n_ob = len(obstacles)
    rep.add("obstacle_count", "障礙物數", PASS if lo <= n_ob <= hi else FAIL, n_ob, f"{lo}～{hi}")

    obst = rasterize_obstacles(grid, shapes)
    walk = inside & ~obst
    dist = ndimage.distance_transform_edt(~obst) * grid.cell
    walk_cells = int(walk.sum())
    open_ratio = float((dist[walk] >= r["open_distance"]).sum()) / max(walk_cells, 1)
    rep.add("openness", f"開闊度（離障礙物 ≥ {r['open_distance']} m 的可走區比例）",
            PASS if open_ratio >= r["open_ratio"] else FAIL, f"{open_ratio:.1%}", f"≥ {r['open_ratio']:.0%}")

    bad = narrow_gaps(shapes, ids, r["min_gap"])
    rep.add("gaps", f"窄縫（0 或 ≥ {r['min_gap']} m）", FAIL if bad else PASS, len(bad), "0",
            "\n".join(f"{a}–{b}：{g:.2f} m" for g, a, b in bad[:10]))

    free = inside & ~rasterize_obstacles(grid, shapes, r["player_radius"])
    labels, n_lab = ndimage.label(free)
    areas = ndimage.sum(free, labels, index=np.arange(1, n_lab + 1)) * grid.cell * grid.cell
    big = [i + 1 for i, a in enumerate(areas) if a >= r["min_component_area"]]
    spawn = design.get("spawn", [0.0, 0.0])
    sr, sc = grid.index_of(*spawn)
    spawn_label = int(labels[sr, sc])
    conn_ok = len(big) == 1 and spawn_label == big[0]
    pockets = n_lab - len(big)
    rep.add("connectivity", "可走區連通（含玩家半徑）", PASS if conn_ok else FAIL, f"{len(big)} 區",
            "1 區且含出生點", f"小於 {r['min_component_area']} m² 的封閉小格 {pockets} 個（不計）")

    detour = {"max": 0.0, "p95": 0.0}
    if conn_ok:
        main_free = labels == spawn_label
        graph = grid_graph(main_free, grid.cell)
        cells = np.flatnonzero(main_free.ravel())
        rng = random.Random(int(r.get("detour_seed", 7)))
        sources = [sr * grid.cols + sc] + [cells[rng.randrange(len(cells))] for _ in range(int(r["detour_sources"]))]
        dmat = dijkstra(graph, indices=sources, directed=False)
        ratios = []
        rr = cells // grid.cols
        cc = cells % grid.cols
        for k, s in enumerate(sources):
            s_r, s_c = divmod(int(s), grid.cols)
            base = octile(rr - s_r, cc - s_c, grid.cell)
            geo = dmat[k, cells]
            ok = (base >= r["detour_min_distance"]) & np.isfinite(geo)
            ratios.append(geo[ok] / base[ok])
        allr = np.concatenate(ratios) if ratios else np.array([1.0])
        detour = {"max": float(allr.max()), "p95": float(np.percentile(allr, 95))}
        rep.add("detour", "繞路比（最大）", PASS if detour["max"] <= r["detour_max"] else FAIL,
                f"{detour['max']:.2f}（p95 {detour['p95']:.2f}）", f"≤ {r['detour_max']}",
                f"{len(sources)} 個起點，分母為無障礙時的八方向格距離")

    h_in = np.where(inside, h, np.nan)
    total = float(np.nanmax(h_in) - np.nanmin(h_in))
    win = max(1, int(round(r["relief_window"] / grid.cell)))
    hmax = ndimage.maximum_filter(np.where(inside, h, -np.inf), size=win, mode="nearest")
    hmin = ndimage.minimum_filter(np.where(inside, h, np.inf), size=win, mode="nearest")
    window_range = float(np.max((hmax - hmin)[inside]))
    rep.add("relief_total", "全圖起伏", PASS if total <= r["relief_total_max"] else FAIL,
            f"{total:.2f} m", f"≤ {r['relief_total_max']} m")
    rep.add("relief_window", f"任一 {r['relief_window']:.0f}×{r['relief_window']:.0f} m 視窗的起伏",
            PASS if window_range <= r["relief_window_max"] else FAIL, f"{window_range:.2f} m",
            f"≤ {r['relief_window_max']} m")

    sl = tp.slope(grid, h)
    walk_slope_max = float(design.get("terrain", {}).get("walk_slope_max", 0.5))
    if r["no_cliffs"]:
        smax = float(sl[inside].max())
        rep.add("slope", "坡度（這張圖沒有懸崖）", PASS if smax <= walk_slope_max else FAIL,
                f"{smax:.3f}", f"≤ {walk_slope_max}")
    else:
        rep.add("slope", "懸崖規則", INFO, "—", "—", "有懸崖的地圖等 main 的 6I 閘門（帶寬、坡道）")

    clear = r["spawn_clearance"]
    near = [o["id"] for o, s in zip(obstacles, shapes) if sg.point_shape_dist(spawn[0], spawn[1], s) < clear]
    puddles = sg.puddle_shapes(design.get("puddles", {}))
    puddle_masks = [sg.puddle_mask(grid, p) for p in puddles]
    spawn_disk = sg.circle_mask(grid, spawn[0], spawn[1], clear)
    puddle_near = sum(1 for m in puddle_masks if (m & spawn_disk).any())
    spawn_slope = float(sl[sr, sc])
    spawn_ok = not near and puddle_near == 0 and spawn_slope <= r["spawn_slope_max"]
    rep.add("spawn", f"出生點（{clear:.0f} m 內淨空、坡度）", PASS if spawn_ok else FAIL,
            f"障礙物 {len(near)}、水坑 {puddle_near}、坡度 {spawn_slope:.2f}",
            f"0、0、≤ {r['spawn_slope_max']}", "、".join(near[:8]))

    cell_area = grid.cell * grid.cell
    areas_p = [float(m.sum()) * cell_area for m in puddle_masks]
    lo, hi = r["puddle_count"]
    rep.add("puddle_count", "水坑數", PASS if lo <= len(puddles) <= hi else FAIL, len(puddles), f"{lo}～{hi}")
    alo, ahi = r["large_puddle_area"]
    large = [i for i, a in enumerate(areas_p) if alo <= a <= ahi]
    too_big = [i for i, a in enumerate(areas_p) if a > ahi]
    llo, lhi = r["large_puddles"]
    rep.add("large_puddles", f"大水坑（{alo:.0f}～{ahi:.0f} m²）",
            PASS if llo <= len(large) <= lhi and not too_big else FAIL,
            f"{len(large)} 個（超過上限 {len(too_big)} 個）", f"{llo}～{lhi}",
            "面積：" + "、".join(f"{a:.0f}" for a in sorted(areas_p, reverse=True)[:8]))
    grid_d, h_dry = tp.bake({**design, "puddles": {}})
    shallow = [i for i in large if tp.height_at(grid_d, h_dry, *sg.puddle_center(puddles[i])) > -r["depression_depth"]]
    rep.add("puddle_depression", "大水坑在窪地裡", WARN if shallow else PASS, f"{len(large) - len(shallow)}/{len(large)}",
            f"中心高度 < −{r['depression_depth']} m")

    anchors = design.get("event_anchors", {})
    cands = anchors.get("brazier_candidates", [])
    lo, hi = r["brazier_count"]
    rep.add("brazier_count", "火盆候選點數", PASS if lo <= len(cands) <= hi else FAIL, len(cands), f"{lo}～{hi}")
    zones = design.get("zones", [])
    need = [z["id"] for z in zones if z.get("braziers", True)]
    have = {c["zone"] for c in cands}
    missing = [z for z in need if z not in have]
    rep.add("brazier_zones", "每區至少 1 個候選點", FAIL if missing else PASS, f"缺 {len(missing)} 區", "0",
            "、".join(missing))
    spacing = float(anchors.get("min_spacing", 32.0))
    close = []
    for i in range(len(cands)):
        for j in range(i + 1, len(cands)):
            d = math.dist(cands[i]["center"], cands[j]["center"])
            if d < spacing:
                close.append(f"{cands[i]['id']}–{cands[j]['id']} {d:.1f} m")
    rep.add("brazier_spacing", f"候選點兩兩 ≥ {spacing:.0f} m", FAIL if close else PASS, len(close), "0",
            "\n".join(close[:10]))
    min_sd = float(anchors.get("min_spawn_distance", 22.0))
    near_spawn = [c["id"] for c in cands if math.dist(c["center"], spawn) < min_sd]
    rep.add("brazier_spawn", f"候選點離出生點 ≥ {min_sd:.0f} m", FAIL if near_spawn else PASS, len(near_spawn), "0",
            "、".join(near_spawn))
    cl = float(anchors.get("clearance", 10.0))
    blocked = []
    for c in cands:
        x, z = c["center"]
        hit = [o["id"] for o, s in zip(obstacles, shapes) if sg.point_shape_dist(x, z, s) < cl]
        wet = any(m[grid.index_of(x, z)] for m in puddle_masks)
        edge = x - cl < mn[0] or x + cl > mx[0] or z - cl < mn[1] or z + cl > mx[1]
        if hit or wet or edge:
            blocked.append(f"{c['id']}：障礙物 {len(hit)}、水坑 {int(wet)}、貼邊 {int(edge)}")
    rep.add("brazier_clearance", f"候選點 {cl:.0f} m 淨空", FAIL if blocked else PASS, len(blocked), "0",
            "\n".join(blocked[:10]))

    poi = [lm["center"] for lm in design.get("landmarks", [])] + [c["center"] for c in cands]
    if poi:
        poi_mask = np.zeros_like(walk)
        for x, z in poi:
            poi_mask[grid.index_of(x, z)] = True
        poi_dist = ndimage.distance_transform_edt(~poi_mask) * grid.cell
        pd = poi_dist[walk]
        pmax = float(pd.max())
        quad = {"東北": 0, "西北": 0, "東南": 0, "西南": 0}
        for x, z in poi:
            ew = "東" if x >= spawn[0] else "西"
            ns = "北" if z < spawn[1] else "南"
            quad[ew + ns] += 1
        quad_txt = "、".join(f"{k} {v}" for k, v in quad.items())
        rep.add("exploration", "探索點覆蓋（任一可走處到最近地標或候選點）",
                PASS if pmax <= r["poi_max_distance"] else WARN,
                f"最遠 {pmax:.1f} m（p95 {float(np.percentile(pd, 95)):.1f}）", f"≤ {r['poi_max_distance']} m",
                f"各象限（北 = −Z）：{quad_txt}")
    else:
        rep.add("exploration", "探索點覆蓋", WARN, "沒有地標與候選點", "—")

    wet_any = np.zeros_like(walk)
    for m in puddle_masks:
        wet_any |= m
    ev = float(((dist >= r["event_radius"]) & walk & ~wet_any).sum()) / max(walk_cells, 1)
    rep.add("event_space", f"動態事件空地（離障礙物 ≥ {r['event_radius']} m、不在水坑）",
            PASS if ev >= r["event_space_ratio"] else WARN, f"{ev:.1%}", f"≥ {r['event_space_ratio']:.0%}",
            "號角圈半徑 7.5 m 需要的空地")

    zone_union = np.zeros_like(walk)
    for z in zones:
        zone_union |= sg.polygon_mask(grid, [tuple(p) for p in z["polygon"]])
    coverage = float((zone_union & inside).sum()) / max(int(inside.sum()), 1)
    rep.add("zones", "分區涵蓋率", INFO, f"{coverage:.0%}", "—", f"{len(zones)} 區")

    extra = {
        "grid": grid, "h": h, "obstacle_mask": obst, "walk": walk, "dist": dist,
        "open_ratio": open_ratio, "detour": detour,
    }
    return rep, extra


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("design")
    ap.add_argument("--out-dir", default="")
    args = ap.parse_args()
    try:
        design = json.loads(pathlib.Path(args.design).read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as e:
        print(f"[validate] 讀檔失敗：{e}")
        return 2
    rep, _ = validate(design)
    out_dir = pathlib.Path(args.out_dir) if args.out_dir else pathlib.Path(".artifacts") / "scene" / design.get("map_id", "unknown")
    out_dir.mkdir(parents=True, exist_ok=True)
    (out_dir / "validation.json").write_text(
        json.dumps({"map_id": design.get("map_id"), "counts": rep.counts(), "items": rep.items}, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )
    (out_dir / "validation.md").write_text(rep.to_markdown(), encoding="utf-8")
    c = rep.counts()
    for i in rep.items:
        mark = {PASS: "PASS", FAIL: "FAIL", WARN: "WARN", INFO: "INFO"}[i["status"]]
        print(f"[{mark}] {i['name']}：{i['value']}（門檻 {i['threshold']}）")
    print(f"[validate] 通過 {c[PASS]}、失敗 {c[FAIL]}、注意 {c[WARN]}、資訊 {c[INFO]}；報告在 {out_dir}")
    return 1 if rep.failed() else 0


if __name__ == "__main__":
    sys.exit(main())
