extends RefCounted
## 設計文件之間的一致性檢查（test_gate_docs 使用）。輸入是文件文字，回傳違規清單（空 = 通過）。

## 規格書的條目：粗體的規格 ID（**S1.4-06**、**SX-07**、**SV-04**）。決策 D-xx 不在追溯表的要求內。
const SPEC_ENTRY_PATTERN: String = "\\*\\*((?:S\\d+\\.\\d+-|SX-|SV-)\\d+)\\*\\*"
## 追溯表裡的 ID 與範圍（S1.9-01～04、SX-09～10）。
const TRACE_ID_PATTERN: String = "(S\\d+\\.\\d+-|SX-|SV-)(\\d+)(?:～(\\d+))?"


## 規格書定義的規格 ID（去重、依出現順序）。
static func spec_ids(spec_text: String) -> PackedStringArray:
	var result: PackedStringArray = []
	for found: RegExMatch in RegEx.create_from_string(SPEC_ENTRY_PATTERN).search_all(spec_text):
		var id: String = found.get_string(1)
		if not result.has(id):
			result.append(id)
	return result


## 追溯表涵蓋的規格 ID；「～」的範圍展開，位數照起點補零。
static func traced_ids(table_text: String) -> Dictionary[String, bool]:
	var result: Dictionary[String, bool] = {}
	for found: RegExMatch in RegEx.create_from_string(TRACE_ID_PATTERN).search_all(table_text):
		var prefix: String = found.get_string(1)
		var first: String = found.get_string(2)
		var last: String = found.get_string(3)
		var to: int = int(last) if not last.is_empty() else int(first)
		for number: int in range(int(first), to + 1):
			result[prefix + str(number).pad_zeros(first.length())] = true
	return result


## 規格書有、追溯表沒有的規格 ID。
static func untraced(spec_text: String, table_text: String) -> PackedStringArray:
	var traced: Dictionary[String, bool] = traced_ids(table_text)
	var result: PackedStringArray = []
	for id: String in spec_ids(spec_text):
		if not traced.has(id):
			result.append(id)
	return result


## 文件中某個二級標題（## 開頭）之後到下一個二級標題之前的內容；找不到時回傳空字串。
static func section(text: String, heading_prefix: String) -> String:
	var start: int = text.find("\n" + heading_prefix)
	if start < 0:
		return ""
	var end: int = text.find("\n## ", start + 1)
	return text.substr(start, (end if end >= 0 else text.length()) - start)
