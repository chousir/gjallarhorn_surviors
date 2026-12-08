extends GutTest
## 閘門：MODIFY.md 的每個差異項（M-xx）都要在 06-acceptance.md 的「企劃差異對照」表裡有一列，
## 而且狀態是規定的幾種之一，才不會有差異漏掉沒人做。

const MODIFY_PATH: String = "res://MODIFY.md"
const ACCEPTANCE_PATH: String = "res://docs/design/06-acceptance.md"
const SECTION_TITLE: String = "## 6. 企劃差異對照"
const STATUSES: PackedStringArray = ["未開始", "已實作", "已驗證", "延後 B"]


static func modify_ids(text: String) -> PackedStringArray:
	var ids: PackedStringArray = []
	var regex: RegEx = RegEx.create_from_string("\\bM-(\\d{2})\\b")
	for found: RegExMatch in regex.search_all(text):
		var id: String = "M-" + found.get_string(1)
		if not ids.has(id):
			ids.append(id)
	ids.sort()
	return ids


## 只讀標題之後、下一個二級標題之前的表格列；回傳 M-xx → 狀態（最後一欄）。
static func trace_rows(text: String) -> Dictionary[String, String]:
	var rows: Dictionary[String, String] = {}
	var inside: bool = false
	for line: String in text.replace("\r\n", "\n").split("\n"):
		if line.begins_with(SECTION_TITLE):
			inside = true
			continue
		if inside and line.begins_with("## "):
			break
		if not inside or not line.begins_with("| M-"):
			continue
		var cells: PackedStringArray = line.split("|", false)
		rows[cells[0].strip_edges()] = cells[cells.size() - 1].strip_edges()
	return rows


static func problems(modify_text: String, acceptance_text: String) -> PackedStringArray:
	var found: PackedStringArray = []
	var rows: Dictionary[String, String] = trace_rows(acceptance_text)
	for id: String in modify_ids(modify_text):
		if not rows.has(id):
			found.append("%s 不在對照表" % id)
	for id: String in rows:
		if not status_ok(rows[id]):
			found.append("%s 的狀態「%s」不合規定" % [id, rows[id]])
	return found


## 已實作、已驗證後面可以接測試或情境名稱。
static func status_ok(status: String) -> bool:
	for allowed: String in STATUSES:
		if status == allowed or status.begins_with(allowed + "（"):
			return true
	return false


func test_self_check_problems() -> void:
	var modify: String = "**M-01** 甲\n**M-02** 乙，見 M-01\n"
	var good: String = (
		"## 6. 企劃差異對照\n| M | 項目 | 狀態 |\n| --- | --- | --- |\n"
		+ "| M-01 | 甲 | 未開始 |\n| M-02 | 乙 | 已實作（`test_x`） |\n"
	)
	assert_eq(problems(modify, good), PackedStringArray())
	var missing: String = "## 6. 企劃差異對照\n| M-01 | 甲 | 未開始 |\n"
	assert_eq(problems(modify, missing).size(), 1, "缺 M-02")
	var bad_status: String = "## 6. 企劃差異對照\n| M-01 | 甲 | 做一半 |\n| M-02 | 乙 | 延後 B |\n"
	assert_eq(problems(modify, bad_status).size(), 1, "狀態不合規定")
	var outside: String = "| M-01 | 甲 | 未開始 |\n## 6. 企劃差異對照\n| M-02 | 乙 | 未開始 |\n"
	assert_eq(problems(modify, outside).size(), 1, "表外的列不算")


func test_every_modify_item_is_traced() -> void:
	var modify: String = FileAccess.get_file_as_string(MODIFY_PATH)
	var acceptance: String = FileAccess.get_file_as_string(ACCEPTANCE_PATH)
	assert_gt(modify_ids(modify).size(), 50, "MODIFY.md 讀不到差異項")
	var found: PackedStringArray = problems(modify, acceptance)
	assert_true(found.is_empty(), "企劃差異對照：\n" + "\n".join(found))
