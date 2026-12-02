extends GutTest
## 閘門：設計文件之間的一致性。
## - 規格書（01-spec.md）的每個規格 ID 都在追溯表（06-acceptance.md 第 5 節）裡（01-spec.md 開頭的規則）。

const DocChecks = preload("res://tests/gates/doc_checks.gd")
const SPEC_PATH: String = "res://docs/design/01-spec.md"
const ACCEPTANCE_PATH: String = "res://docs/design/06-acceptance.md"
const TRACE_HEADING: String = "## 5. 規格追溯表"


func test_self_check_spec_ids() -> void:
	var spec: String = "- **S1.9-01** 甲\n- **S1.9-04** 乙\n- **SX-10** 丙\n- **SV-02** 丁\n| D-01 | 決策 |"
	assert_eq(DocChecks.spec_ids(spec), PackedStringArray(["S1.9-01", "S1.9-04", "SX-10", "SV-02"]))
	var table: String = "| S1.9-01～04、SX-09～10 | 裝備 |\n| SV-02 | HUD |"
	assert_eq(DocChecks.untraced(spec, table), PackedStringArray(), "範圍展開後都涵蓋")
	assert_eq(
		DocChecks.untraced(spec, "| S1.9-01～03 | 裝備 |\n| SV-02 | HUD |"),
		PackedStringArray(["S1.9-04", "SX-10"]),
		"沒涵蓋的列出來"
	)
	var text: String = "前言\n## 4. 甲\nA\n## 5. 規格追溯表\nB\n## 6. 乙\nC"
	assert_eq(DocChecks.section(text, TRACE_HEADING), "\n## 5. 規格追溯表\nB")


func test_spec_ids_are_traced() -> void:
	var spec: String = FileAccess.get_file_as_string(SPEC_PATH)
	var table: String = DocChecks.section(
		FileAccess.get_file_as_string(ACCEPTANCE_PATH), TRACE_HEADING
	)
	assert_gt(DocChecks.spec_ids(spec).size(), 100, "讀到規格 ID")
	assert_false(table.is_empty(), "讀到追溯表")
	var missing: PackedStringArray = DocChecks.untraced(spec, table)
	assert_eq(missing, PackedStringArray(), "追溯表沒有的規格 ID：" + "、".join(missing))
