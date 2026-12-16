extends GutTest
## 閘門：已廢止的 ID（tools/gates/retired_ids.txt）不得再出現在資料、程式、測試、工具裡。
## 刪掉的東西只能留在存檔遷移的對照表與舊存檔夾具（遷移要認得舊 ID）。
## 自我測試的樣本用假 ID，不從清單取，否則改清單會讓自我測試失效。

const Checks = preload("res://tests/gates/gate_checks.gd")
const LIST_PATH: String = "res://tools/gates/retired_ids.txt"
const SCAN_DIRS: PackedStringArray = [
	"res://data",
	"res://core",
	"res://game",
	"res://ui",
	"res://meta",
	"res://autoload",
	"res://autotest",
	"res://tests",
	"res://tools",
	"res://recipes",
	"res://pipelines",
]
const TEXT_EXTS: PackedStringArray = [
	"gd", "json", "csv", "md", "txt", "tscn", "tres", "cfg", "ps1", "py", "html", "js"
]
## 豁免的檔案：存檔遷移的對照表。
const EXEMPT_FILES: PackedStringArray = ["res://core/save/save_migrator.gd", LIST_PATH]
## 豁免的目錄前綴：舊存檔夾具。
const EXEMPT_PREFIXES: PackedStringArray = ["res://tests/fixtures/legacy_"]


## 文字裡的已廢止 ID，每筆是「第 n 行：命中的字」。
static func find_retired(text: String, ids: PackedStringArray) -> PackedStringArray:
	var result: PackedStringArray = []
	if ids.is_empty():
		return result
	var sorted: Array[String] = []
	sorted.assign(ids)
	# 長的先比：較長的 ID 以較短的 ID 結尾時，才會整段命中。
	sorted.sort_custom(func(a: String, b: String) -> bool: return a.length() > b.length())
	var lower: PackedStringArray = []
	var upper: PackedStringArray = []
	for id: String in sorted:
		lower.append(Checks._escape(id))
		upper.append(Checks._escape(id.to_upper()))
	var patterns: PackedStringArray = [
		"%s(?:%s)%s" % [Checks.WORD_BEFORE, "|".join(lower), Checks.WORD_AFTER],
		"(?<![A-Z0-9])(?:%s)(?![A-Z0-9])" % "|".join(upper),
	]
	for pattern: String in patterns:
		for found: RegExMatch in RegEx.create_from_string(pattern).search_all(text):
			result.append(
				"第 %d 行：%s" % [Checks.line_of(text, found.get_start()), found.get_string()]
			)
	return result


static func is_exempt(path: String) -> bool:
	if EXEMPT_FILES.has(path):
		return true
	for prefix: String in EXEMPT_PREFIXES:
		if path.begins_with(prefix):
			return true
	return false


func test_list_is_not_empty() -> void:
	assert_gt(Checks.load_names(LIST_PATH).size(), 0, "清單不是空的")


func test_self_check() -> void:
	var ids: PackedStringArray = ["eq_old_axe", "axe"]
	assert_eq(find_retired('"eq_old_axe"', ids).size(), 1, "整段命中，不重複算 axe")
	assert_eq(find_retired('"weapon_class": "axe"', ids).size(), 1, "引號裡的類別")
	assert_eq(find_retired("GEAR_EQ_OLD_AXE_NAME", ids).size(), 1, "翻譯鍵形式")
	assert_eq(find_retired("UI_WEAPON_AXE\n", ids).size(), 1, "翻譯鍵的最後一段")
	assert_eq(
		find_retired("battleaxe axes Axe AXEL axe_head", ids), PackedStringArray(), "字的一部分、大小寫不同"
	)
	assert_true(is_exempt("res://tests/fixtures/legacy_rework/account_v3.json"), "舊存檔夾具")
	assert_false(is_exempt("res://tests/fixtures/data_baseline/equipment/weapons.json"), "凍結快照不豁免")


func test_project_has_no_retired_ids() -> void:
	var ids: PackedStringArray = Checks.load_names(LIST_PATH)
	var problems: PackedStringArray = []
	for dir: String in SCAN_DIRS:
		for path: String in Checks.list_files(dir, TEXT_EXTS):
			if is_exempt(path):
				continue
			for hit: String in find_retired(FileAccess.get_file_as_string(path), ids):
				problems.append("%s %s" % [Checks.relative(path), hit])
	assert_true(problems.is_empty(), "已廢止的 ID（改掉或刪掉）：\n" + "\n".join(problems))
