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
    add_isolated_vert: bool = False,
    y_offset: float = 0.0,
    include_pbr_refs: bool = True,
) -> pathlib.Path:
    # 單一三角形（可選加 1 個孤立頂點）
    v_coords = [0.0, y_offset, 0.0, 1.0, y_offset, 0.0, 0.0, 1.0 + y_offset, 0.0]
    n_verts = 3
    if add_isolated_vert:
        v_coords.extend([0.5, 0.5 + y_offset, 0.0])
        n_verts = 4
    pos = struct.pack(f"<{n_verts * 3}f", *v_coords)
    idx = struct.pack("<3H", 0, 1, 2) + b"\x00\x00"
    w_tuple = (0.5, 0.1, 0.0, 0.0) if bad_weights else (0.6, 0.4, 0.0, 0.0)
    weights = struct.pack(f"<{n_verts * 4}f", *(w_tuple * n_verts))
    joints = struct.pack(f"<{n_verts * 4}H", *([0, 1, 0, 0] * n_verts))
    bin_body = pos + idx + weights + joints
    while len(bin_body) % 4 != 0:
        bin_body += b"\x00"

    attrs = {"POSITION": 0, "WEIGHTS_0": 2, "JOINTS_0": 3}
    if extra_joints:
        attrs["JOINTS_1"] = 3

    node: dict = {"name": node_name, "mesh": 0}
    if scale is not None:
        node["scale"] = scale

    mat: dict = {"name": "mat_clean"}
    if include_pbr_refs:
        mat["pbrMetallicRoughness"] = {
            "baseColorTexture": {"index": 0},
            "metallicRoughnessTexture": {"index": 1},
        }
        mat["occlusionTexture"] = {"index": 1}
        mat["normalTexture"] = {"index": 2}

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
                "count": n_verts,
                "type": "VEC3",
                "min": [0.0, y_offset, 0.0],
                "max": [1.0, 1.0 + y_offset, 0.0],
            },
            {"bufferView": 1, "componentType": 5123, "count": 3, "type": "SCALAR"},
            {"bufferView": 2, "componentType": 5126, "count": n_verts, "type": "VEC4"},
            {"bufferView": 3, "componentType": 5123, "count": n_verts, "type": "VEC4"},
        ],
        "meshes": [{"name": node_name, "primitives": [{"attributes": attrs, "indices": 1, "material": 0}]}],
        "materials": [mat],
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

        # 含 collar / column 字樣的合法節點名不應被碰撞後綴規則誤殺
        p_collar = _build_synthetic_glb(pathlib.Path(td) / "collar.glb", node_name="top_collar")
        rep_c = cg.evaluate_glb(p_collar, kind="part", check_dir_masks=False)
        assert rep_c["fail_count"] == 0, rep_c


def test_rejects_bad_nodes_transforms_weights_cameras() -> None:
    with tempfile.TemporaryDirectory() as td:
        tmp = pathlib.Path(td)
        p_col = _build_synthetic_glb(tmp / "bad_col.glb", node_name="wall-col")
        assert any(i["check"] == "clean_naming" for i in cg.evaluate_glb(p_col, kind="prop")["issues"])

        p_ucx = _build_synthetic_glb(tmp / "bad_ucx.glb", node_name="UCX_rock")
        assert any(i["check"] == "clean_naming" for i in cg.evaluate_glb(p_ucx, kind="prop")["issues"])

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

        p_iso = _build_synthetic_glb(tmp / "bad_iso.glb", add_isolated_vert=True)
        assert any(i["check"] == "isolated_verts" for i in cg.evaluate_glb(p_iso, kind="prop")["issues"])

        p_orig = _build_synthetic_glb(tmp / "bad_orig.glb", y_offset=0.12)
        assert any(i["check"] == "character_origin" for i in cg.evaluate_glb(p_orig, kind="character")["issues"])

        p_nopbr = _build_synthetic_glb(tmp / "bad_pbr.glb", include_pbr_refs=False)
        assert any(i["check"] == "pbr_textures_complete" for i in cg.evaluate_glb(p_nopbr, kind="part")["issues"])


def test_license_registration_check() -> None:
    with tempfile.TemporaryDirectory() as td:
        proj = pathlib.Path(td)
        (proj / "assets" / "models" / "allowed").mkdir(parents=True)
        (proj / "assets" / "models" / "unlisted").mkdir(parents=True)
        (proj / "assets" / "LICENSES.csv").write_text(
            "asset_path,source_name\nassets/models/allowed,test\n",
            encoding="utf-8",
        )
        ok_glb = _build_synthetic_glb(proj / "assets/models/allowed/item.glb")
        bad_glb = _build_synthetic_glb(proj / "assets/models/unlisted/item.glb")
        assert cg.evaluate_glb(ok_glb, kind="prop", project_root=proj)["fail_count"] == 0
        bad_issues = cg.evaluate_glb(bad_glb, kind="prop", project_root=proj)["issues"]
        assert any(i["check"] == "license_registered" for i in bad_issues)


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
    # 驗證真實 pilot_f_export_report.json 欄位格式（平層 arm_in_cloth_max_pct、字串 staff_hit_frames、leg_poke_mean/max）
    real_good = {
        "clips": {
            "run": {
                "fix": {"travel_yaw_deg": 0.0},
                "check_after": {
                    "lean_deg": 13.1,
                    "head_pitch_deg": -5.0,
                    "arm_in_cloth_max_pct": 1.3,
                    "staff_hit_frames": "0/11",
                    "shield_hit_frames": "0/11",
                    "hair_cap_poke_pct": 0.0,
                    "hair_in_body_pct": 1.0,
                },
                "leg_poke": {
                    "leg_poke_mean_pct": 4.4,
                    "leg_poke_max_pct": 9.4,
                    "stretch_over_1_5_max_pct": 37.96,
                },
            }
        }
    }
    assert cg.check_baseline_regression(real_good, base_cfg) == [], cg.check_baseline_regression(real_good, base_cfg)

    real_bad = {
        "clips": {
            "run": {
                "fix": {"travel_yaw_deg": 175.0},
                "check_after": {
                    "lean_deg": 28.0,
                    "head_pitch_deg": 12.0,
                    "arm_in_cloth_max_pct": 3.5,
                    "staff_hit_frames": "4/11",
                    "shield_hit_frames": "3/11",
                    "hair_cap_poke_pct": 0.5,
                    "hair_in_body_pct": 4.2,
                },
                "leg_poke": {
                    "leg_poke_mean_pct": 7.0,
                    "leg_poke_max_pct": 12.0,
                    "stretch_over_1_5_max_pct": 45.0,
                },
                "anatomy": {
                    "right_hand_behind_cross_frames": 12,
                    "left_hand_behind_cross_frames": 0,
                },
            }
        }
    }
    real_issues = cg.check_baseline_regression(real_bad, base_cfg)
    real_checks = {i["check"] for i in real_issues}
    for expected in (
        "travel_yaw:run",
        "staff_hits:run",
        "shield_hits:run",
        "posture_lean:run",
        "posture_head_pitch:run",
        "anatomy_right_hand_behind_cross_frames:run",
        "hair_cap_poke:run",
        "hair_in_body:run",
        "baseline_arm_in_cloth:run",
        "baseline_avg_pct:run",
        "baseline_max_pct:run",
        "baseline_stretch_over_1_5_max_pct:run",
    ):
        assert expected in real_checks, f"漏抓 {expected}：{real_checks}"


def main() -> int:
    tests = [
        test_clean_glb_passes,
        test_rejects_bad_nodes_transforms_weights_cameras,
        test_license_registration_check,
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
