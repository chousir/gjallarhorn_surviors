extends GutTest
## 閘門：禁用名稱（CLAUDE.md 原創性界線）。清單在 tools/gates/forbidden_names.txt。
## 自我測試的壞樣本從清單檔取名稱，不寫死在這裡，否則閘門會抓到自己。

const Checks = preload("res://tests/gates/gate_checks.gd")
## 掃檔案內容的目錄（docs/proposals 與 art_source/prompts 是 AI 提示詞，recipes 與 pipelines 是 3D 管線的設定）。
const CONTENT_DIRS: PackedStringArray = [
	"res://data",
	"res://core",
	"res://game",
	"res://ui",
	"res://meta",
	"res://autoload",
	"res://autotest",
	"res://tests",
	"res://tools",
	"res://docs/proposals",
	"res://art_source/prompts",
	"res://recipes",
	"res://pipelines",
]
## 掃檔名時另外加上的目錄。
const NAME_ONLY_DIRS: PackedStringArray = ["res://assets"]
const TEXT_EXTS: PackedStringArray = [
	"gd", "json", "csv", "md", "txt", "tscn", "tres", "cfg", "gdshader", "ps1", "py", "html", "js"
]


func _names() -> PackedStringArray:
	return Checks.load_names()


func _first(latin: bool) -> String:
	for name: String in _names():
		if Checks.has_latin(name) == latin and not name.contains(" "):
			return name
	return ""


func test_list_has_both_kinds() -> void:
	assert_gt(_names().size(), 0, "清單不是空的")
	assert_ne(_first(true), "", "清單有英文名稱")
	assert_ne(_first(false), "", "清單有中文名稱")


func test_self_check_blocks_bad_samples() -> void:
	var names: PackedStringArray = _names()
	var latin: String = _first(true)
	var han: String = _first(false)
	assert_eq(Checks.find_names('var x = "%s"' % latin, names).size(), 1, "英文名稱")
	assert_eq(Checks.find_names("say %s now" % latin.to_lower(), names).size(), 1, "不分大小寫")
	assert_eq(Checks.find_names("中%s文" % latin, names).size(), 1, "夾在中文之間")
	assert_eq(Checks.find_names("前綴%s後綴" % han, names).size(), 1, "中文用子字串比對")
	var hits: PackedStringArray = Checks.find_names("a\nb\n%s" % latin, names)
	assert_eq(hits.size(), 1)
	assert_string_contains(hits[0] if not hits.is_empty() else "", "第 3 行")


func test_self_check_passes_good_samples() -> void:
	var names: PackedStringArray = _names()
	var latin: String = _first(true)
	assert_eq(Checks.find_names("Gear%s" % latin, names), PackedStringArray(), "前面接著字母")
	assert_eq(Checks.find_names("%s_list" % latin.to_lower(), names), PackedStringArray(), "後面接底線")
	assert_eq(Checks.find_names("%sx" % latin, names), PackedStringArray(), "後面接字母")
	assert_eq(Checks.find_names("諸神黃昏", names), PackedStringArray(), "北歐神話事件可以用")


func test_project_contents_have_no_forbidden_names() -> void:
	var names: PackedStringArray = _names()
	var problems: PackedStringArray = []
	for dir: String in CONTENT_DIRS:
		for path: String in Checks.list_files(dir, TEXT_EXTS):
			if path == Checks.NAMES_PATH:
				continue
			for hit: String in Checks.find_names(FileAccess.get_file_as_string(path), names):
				problems.append("%s %s" % [Checks.relative(path), hit])
	assert_true(problems.is_empty(), "禁用名稱：\n" + "\n".join(problems))


func test_project_file_names_have_no_forbidden_names() -> void:
	var names: PackedStringArray = _names()
	var problems: PackedStringArray = []
	for dir: String in CONTENT_DIRS + NAME_ONLY_DIRS:
		for path: String in Checks.list_files(dir):
			var relative: String = Checks.relative(path)
			if not Checks.find_names(relative, names).is_empty():
				problems.append(relative)
	assert_true(problems.is_empty(), "檔名含禁用名稱：\n" + "\n".join(problems))
