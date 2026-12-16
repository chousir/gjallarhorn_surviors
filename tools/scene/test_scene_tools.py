"""tools/scene 單元測試（不依賴 Godot／Blender、不觸發外部網路）。"""

from __future__ import annotations

import copy
import json
import math
import pathlib
import sys
import tempfile

import numpy as np

sys.dont_write_bytecode = True
HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parent.parent
sys.path.insert(0, str(HERE))

import expand_scatter as es  # noqa: E402
import render_topdown as rt  # noqa: E402
import scene_geom as sg  # noqa: E402
import terrain_preview as tp  # noqa: E402
import validate_design as vd  # noqa: E402

SAMPLE_PATH = ROOT / "recipes" / "scenes" / "_sample_min.json"


def _minimal_base() -> dict:
    return {
        "schema_version": "1.0",
        "map_id": "test_flat",
        "status": "draft",
        "bounds": {"min": [-40.0, -40.0], "max": [40.0, 40.0]},
        "spawn": [0.0, 0.0],
        "rules": {
            "obstacle_count": [0, 50],
            "puddle_count": [0, 5],
            "large_puddles": [0, 2],
            "brazier_count": [0, 5],
            "spawn_clearance": 10.0,
        },
        "terrain": {"cell": 0.5, "features": []},
        "zones": [
            {
                "id": "z_all",
                "name": "全區",
                "polygon": [[-40.0, -40.0], [40.0, -40.0], [40.0, 40.0], [-40.0, 40.0]],
                "braziers": False,
            }
        ],
        "obstacle_kinds": {
            "pillar": {"shape": "cylinder", "radius": [0.8, 1.0], "height": [2.0, 3.0], "color": "888888"},
            "wall": {
                "shape": "box",
                "size_min": [2.0, 0.8],
                "size_max": [4.0, 1.0],
                "height": [2.0, 3.0],
                "color": "666666",
            },
        },
        "obstacles": [],
    }


def test_terrain_flat_mound_valley() -> None:
    d = _minimal_base()
    grid, h = tp.bake(d)
    assert np.allclose(h, 0.0), "平地高度應全為 0"

    d_mound = copy.deepcopy(d)
    d_mound["terrain"]["features"] = [
        {"type": "mound", "center": [0.0, 0.0], "radii": [10.0, 10.0], "angle": 0.0, "height": 1.5}
    ]
    g2, h2 = tp.bake(d_mound)
    center_h = tp.height_at(g2, h2, 0.25, 0.25)
    assert abs(center_h - 1.5) < 0.03, f"土丘中心應接近 1.5 m，實得 {center_h}"
    a = tp.height_at(g2, h2, 4.25, 0.25)
    b = tp.height_at(g2, h2, -4.25, 0.25)
    assert abs(a - b) < 1e-6, f"圓形土丘左右應對稱：{a} vs {b}"
    assert tp.height_at(g2, h2, 20.0, 0.0) == 0.0

    d_valley = copy.deepcopy(d)
    d_valley["terrain"]["features"] = [
        {"type": "valley", "path": [[-30.0, 0.0], [30.0, 0.0]], "width": 6.0, "depth": 1.0, "shoulder": 4.0}
    ]
    g3, h3 = tp.bake(d_valley)
    assert abs(tp.height_at(g3, h3, 0.25, 0.25) + 1.0) < 1e-6, "谷底應深 -1.0 m"
    assert abs(tp.height_at(g3, h3, 0.25, 20.0)) < 1e-6, "谷外應回 0"


def test_scatter_deterministic_and_idempotent() -> None:
    sample = json.loads(SAMPLE_PATH.read_text(encoding="utf-8"))
    out1, short1 = es.expand(sample)
    out2, short2 = es.expand(sample)
    assert not short1 and not short2, f"最小樣本不應放不滿：{short1} {short2}"
    assert out1["obstacles"] == out2["obstacles"], "固定種子展開結果應逐位元相同"
    out3, _ = es.expand(out1)
    assert out3["obstacles"] == out1["obstacles"], "重複展開應替換同組舊物，結果不變"
    manual_ids = {o["id"] for o in sample["obstacles"]}
    result_ids = {o["id"] for o in out1["obstacles"]}
    assert manual_ids.issubset(result_ids), "手放障礙物不可被散佈覆蓋"


def test_narrow_gap_and_openness() -> None:
    d = _minimal_base()
    # 兩圓柱半徑各 1.0，中心距 3.5 -> 淨縫 1.5 m（違規：介於 0.05 與 3.0 之間）
    d["obstacles"] = [
        {"id": "o1", "kind": "pillar", "center": [15.0, 0.0], "radius": 1.0, "height": 2.5},
        {"id": "o2", "kind": "pillar", "center": [18.5, 0.0], "radius": 1.0, "height": 2.5},
    ]
    rep, _ = vd.validate(d)
    gap_item = next(i for i in rep.items if i["id"] == "gaps")
    assert gap_item["status"] == vd.FAIL and gap_item["value"] == 1

    # 拉開到中心距 5.2 -> 淨縫 3.2 m（通過）
    d["obstacles"][1]["center"] = [20.2, 0.0]
    rep2, _ = vd.validate(d)
    gap_item2 = next(i for i in rep2.items if i["id"] == "gaps")
    assert gap_item2["status"] == vd.PASS

    # 靠在一起重疊（中心距 1.8 -> 縫 0，成團允許）
    d["obstacles"][1]["center"] = [16.8, 0.0]
    rep3, _ = vd.validate(d)
    gap_item3 = next(i for i in rep3.items if i["id"] == "gaps")
    assert gap_item3["status"] == vd.PASS

    # 方塊無寫 shape 也能正確算距，且填滿整張圖時開闊度失敗
    d_full = _minimal_base()
    d_full["rules"]["open_ratio"] = 0.99
    d_full["obstacles"] = [
        {"id": "w1", "kind": "wall", "center": [20.0, 20.0], "size": [12.0, 12.0], "angle": 0.0, "height": 2.0}
    ]
    rep4, _ = vd.validate(d_full)
    open_item = next(i for i in rep4.items if i["id"] == "openness")
    assert open_item["status"] == vd.FAIL


def test_brazier_distance_and_clearance() -> None:
    d = _minimal_base()
    d["rules"]["brazier_count"] = [2, 4]
    d["zones"][0]["braziers"] = True
    d["event_anchors"] = {
        "brazier_candidates": [
            {"id": "b1", "center": [25.0, 0.0], "zone": "z_all"},
            {"id": "b2", "center": [10.0, 0.0], "zone": "z_all"},  # 離 b1 15m < 32m，且離 spawn 10m < 22m
        ],
        "select_count": 2,
        "min_spacing": 32.0,
        "min_spawn_distance": 22.0,
        "clearance": 10.0,
    }
    rep, _ = vd.validate(d)
    by_id = {i["id"]: i for i in rep.items}
    assert by_id["brazier_spacing"]["status"] == vd.FAIL
    assert by_id["brazier_spawn"]["status"] == vd.FAIL

    # 移到合法位置，但放一顆石頭在淨空 10 m 內
    d["event_anchors"]["brazier_candidates"][1]["center"] = [-25.0, 0.0]
    d["obstacles"] = [{"id": "o1", "kind": "pillar", "center": [20.0, 0.0], "radius": 1.0, "height": 2.0}]
    rep2, _ = vd.validate(d)
    by_id2 = {i["id"]: i for i in rep2.items}
    assert by_id2["brazier_spacing"]["status"] == vd.PASS
    assert by_id2["brazier_spawn"]["status"] == vd.PASS
    assert by_id2["brazier_clearance"]["status"] == vd.FAIL


def test_schema_rejects_bad_kind_and_shape() -> None:
    d = _minimal_base()
    d["obstacles"] = [{"id": "o_bad", "kind": "unknown_rock", "center": [20.0, 0.0], "radius": 1.0, "height": 2.0}]
    rep, _ = vd.validate(d)
    assert rep.items[0]["id"] == "schema" and rep.items[0]["status"] == vd.FAIL

    d2 = _minimal_base()
    d2["obstacles"] = [{"id": "o_bad2", "kind": "wall", "shape": "cylinder", "center": [20.0, 0.0], "radius": 1.0, "height": 2.0}]
    rep2, _ = vd.validate(d2)
    assert rep2.items[0]["id"] == "schema" and rep2.items[0]["status"] == vd.FAIL


def test_sample_end_to_end_and_render() -> None:
    sample = json.loads(SAMPLE_PATH.read_text(encoding="utf-8"))
    expanded, shortfalls = es.expand(sample)
    assert not shortfalls, f"樣本展開不應放不滿：{shortfalls}"
    rep, _ = vd.validate(expanded)
    fails = [i for i in rep.items if i["status"] == vd.FAIL]
    assert not fails, f"最小樣本應全通過，但失敗：{fails}"
    with tempfile.TemporaryDirectory() as td:
        out = pathlib.Path(td) / "topdown.png"
        img = rt.render(expanded, scale=4.0, report=rep)
        img.save(out)
        assert out.exists() and out.stat().st_size > 10_000
        assert img.size[0] > 600 and img.size[1] >= rt.MIN_CANVAS_H


def main() -> int:
    tests = [
        test_terrain_flat_mound_valley,
        test_scatter_deterministic_and_idempotent,
        test_narrow_gap_and_openness,
        test_brazier_distance_and_clearance,
        test_schema_rejects_bad_kind_and_shape,
        test_sample_end_to_end_and_render,
    ]
    for fn in tests:
        fn()
        print(f"[PASS] {fn.__name__}")
    print(f"[test_scene_tools] 全部 {len(tests)} 項通過")
    return 0


if __name__ == "__main__":
    sys.exit(main())
