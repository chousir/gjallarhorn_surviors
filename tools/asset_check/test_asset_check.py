"""tools/asset_check 單元自測（用合成合法／違規 GLB 與基線報告驗證全部硬閘門）。"""

import json
import pathlib
import struct
import sys
import tempfile

sys.dont_write_bytecode = True

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import check_glb as cg  # noqa: E402


def _build_synthetic_glb(
    dest: pathlib.Path,
    node_name: str = "sm_test",
    scale: list[float] | None = None,
    extra_joints: bool = False,
    bad_weights: bool = False,
    add_camera: bool = False,
) -> pathlib.Path:
    # 單一三角形：3 頂點、3 索引、WEIGHTS_0
    pos = struct.pack("<9f", 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0)
    idx = struct.pack("<3H", 0, 1, 2) + b"\x00\x00"
    w_tuple = (0.5, 0.1, 0.0, 0.0) if bad_weights else (0.6, 0.4, 0.0, 0.0)
    weights = struct.pack("<12f", *(w_tuple * 3))
    joints = struct.pack("<12H", *([0, 1, 0, 0] * 3))
    bin_body = pos + idx + weights + joints
    while len(bin_body) % 4 != 0:
        bin_body += b"\x00"

    attrs = {"POSITION": 0, "WEIGHTS_0": 2, "JOINTS_0": 3}
    if extra_joints:
        attrs["JOINTS_1"] = 3

    node: dict = {"name": node_name, "mesh": 0}
    if scale is not None:
        node["scale"] = scale

    doc: dict = {
        "asset": {"version": "2.0"},
        "buffers": [{"byteLength": len(bin_body)}],
        "bufferViews": [
            {"buffer": 0, "byteOffset": 0, "byteLength": len(pos)},
            {"buffer": 0, "byteOffset": len(pos), "byteLength": 6},
            {"buffer": 0, "byteOffset": len(pos) + len(idx), "byteLength": len(weights)},
            {"buffer": 0, "byteOffset": len(pos) + len(idx) + len(weights), "byteLength": len(joints)},
        ],
        "accessors": [
            {
                "bufferView": 0,
                "componentType": 5126,
                "count": 3,
                "type": "VEC3",
                "min": [0.0, 0.0, 0.0],
                "max": [1.0, 1.0, 0.0],
            },
            {"bufferView": 1, "componentType": 5123, "count": 3, "type": "SCALAR"},
            {"bufferView": 2, "componentType": 5126, "count": 3, "type": "VEC4"},
            {"bufferView": 3, "componentType": 5123, "count": 3, "type": "VEC4"},
        ],
        "meshes": [{"name": node_name, "primitives": [{"attributes": attrs, "indices": 1, "material": 0}]}],
        "materials": [{"name": "mat_clean"}],
        "nodes": [node],
        "scenes": [{"nodes": [0]}],
        "scene": 0,
    }
    if add_camera:
        doc["cameras"] = [{"type": "perspective", "perspective": {"yfov": 0.7, "znear": 0.1}}]

    json_bytes = json.dumps(doc, separators=(",", ":")).encode("utf-8")
    while len(json_bytes) % 4 != 0:
        json_bytes += b" "

    total = 12 + 8 + len(json_bytes) + 8 + len(bin_body)
    header = struct.pack("<III", 0x46546C67, 2, total)
    c_json = struct.pack("<II", len(json_bytes), 0x4E4F534A) + json_bytes
    c_bin = struct.pack("<II", len(bin_body), 0x004E4942) + bin_body
    dest.write_bytes(header + c_json + c_bin)
    return dest


def test_clean_glb_passes() -> None:
    with tempfile.TemporaryDirectory() as td:
        p = _build_synthetic_glb(pathlib.Path(td) / "clean.glb")
        rep = cg.evaluate_glb(p, kind="prop", check_dir_masks=False)
        assert rep["fail_count"] == 0, rep


def test_rejects_bad_nodes_transforms_weights_cameras() -> None:
    with tempfile.TemporaryDirectory() as td:
        tmp = pathlib.Path(td)
        p_col = _build_synthetic_glb(tmp / "bad_col.glb", node_name="wall-col")
        assert any(i["check"] == "clean_naming" for i in cg.evaluate_glb(p_col, kind="prop")["issues"])

        p_dot = _build_synthetic_glb(tmp / "bad_dot.glb", node_name="Cube.001")
        assert any(i["check"] == "clean_naming" for i in cg.evaluate_glb(p_dot, kind="prop")["issues"])

        p_scale = _build_synthetic_glb(tmp / "bad_scale.glb", scale=[2.0, 2.0, 2.0])
        assert any(i["check"] == "apply_transforms" for i in cg.evaluate_glb(p_scale, kind="prop")["issues"])

        p_j1 = _build_synthetic_glb(tmp / "bad_j1.glb", extra_joints=True)
        assert any(i["check"] == "max_influences" for i in cg.evaluate_glb(p_j1, kind="part")["issues"])

        p_w = _build_synthetic_glb(tmp / "bad_w.glb", bad_weights=True)
        assert any(i["check"] == "weight_normalize" for i in cg.evaluate_glb(p_w, kind="part")["issues"])

        p_cam = _build_synthetic_glb(tmp / "bad_cam.glb", add_camera=True)
        assert any(i["check"] == "no_cameras" for i in cg.evaluate_glb(p_cam, kind="prop")["issues"])


def test_mask_import_preset_check() -> None:
    with tempfile.TemporaryDirectory() as td:
        tmp = pathlib.Path(td)
        png = tmp / "pilot_f_mask_hide_top.png"
        png.write_bytes(b"PNG")
        imp = tmp / "pilot_f_mask_hide_top.png.import"
        imp.write_text("compress/mode=0\nmipmaps/generate=false\ndetect_3d/compress_to=1\n", encoding="utf-8")
        issues = cg.check_mask_import_files(tmp)
        assert len(issues) == 1 and "detect_3d/compress_to=0" in issues[0]["detail"]

        imp.write_text("compress/mode=0\nmipmaps/generate=false\ndetect_3d/compress_to=0\n", encoding="utf-8")
        assert cg.check_mask_import_files(tmp) == []


def test_baseline_8acba42_regression() -> None:
    proj = cg._find_project_root(pathlib.Path(__file__))
    assert proj is not None
    pipe = json.loads((proj / "pipelines/p1_player.json").read_text(encoding="utf-8"))
    base_cfg = pipe["qa_baseline"]

    good = {
        "clips": {
            "run": {
                "fix": {"travel_yaw_deg": 2.0},
                "check_after": {"arm_in_cloth": {"max_pct": 1.3}, "staff_hits": {"hit_frames": 0}},
                "leg_poke": {"avg_pct": 4.4, "max_pct": 9.4, "stretch_over_1_5_max_pct": 38.0},
            }
        }
    }
    assert cg.check_baseline_regression(good, base_cfg) == []

    bad = {
        "clips": {
            "run": {
                "fix": {"travel_yaw_deg": 175.0},
                "check_after": {"arm_in_cloth": {"max_pct": 3.5}, "staff_hits": {"hit_frames": 4}},
                "leg_poke": {"avg_pct": 7.0, "max_pct": 12.0, "stretch_over_1_5_max_pct": 45.0},
            }
        }
    }
    issues = cg.check_baseline_regression(bad, base_cfg)
    checks = {i["check"] for i in issues}
    assert "travel_yaw:run" in checks
    assert "staff_hits:run" in checks
    assert "baseline_arm_in_cloth:run" in checks
    assert "baseline_avg_pct:run" in checks
    assert "baseline_stretch_over_1_5_max_pct:run" in checks


def main() -> int:
    tests = [
        test_clean_glb_passes,
        test_rejects_bad_nodes_transforms_weights_cameras,
        test_mask_import_preset_check,
        test_baseline_8acba42_regression,
    ]
    for fn in tests:
        fn()
        print(f"[PASS] {fn.__name__}")
    print(f"[test_asset_check] 全部 {len(tests)} 項通過")
    return 0


if __name__ == "__main__":
    sys.exit(main())
