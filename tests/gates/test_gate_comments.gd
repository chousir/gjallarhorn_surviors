extends GutTest
## 閘門：程式註解只寫「為什麼」、公式出處與 Godot 的坑，不寫估算、量測數字、工作包與階段的歷史、
## 預測性的寫法。禁用字樣在 comment_checks.gd 的 BANNED_PATTERN。

const Checks = preload("res://tests/gates/gate_checks.gd")
const CommentChecks = preload("res://tests/gates/comment_checks.gd")
const SOURCE_DIRS: PackedStringArray = [
	"res://core",
	"res://game",
	"res://ui",
	"res://meta",
	"res://autoload",
	"res://autotest",
	"res://tests",
	"res://tools",
]
## 其他語言的工具腳本：副檔名 → 整行註解的開頭符號。
const SCRIPT_MARKERS: Dictionary[String, String] = {"ps1": "#", "py": "#", "js": "//"}
## 產生出來的檔（內容是資料，不是手寫的註解）。
const GENERATED_FILES: PackedStringArray = [
	"res://tools/workbench/wb_data.js", "res://tools/workbench/wb_golden.js"
]


func test_self_check_blocks_bad_samples() -> void:
	var bad: PackedStringArray = [
		"var a: int = 1  # 約 1.4 倍",
		"## 約3秒",
		"# 推測影響很小，推算的",
		"## 估計、預估、預計、大概、大約、約為",
		"# 實測 0.18 ms",
		"## WP3A.3 改寫",
		"# 見 WP6.4",
		"## 灰盒的顏色（階段 7 換成正式資產）",
		"# 正式特效在階段８",
		"## potion 之後再接",
		"# 之後再改成查表",
		"## 將來要支援第三個職業",
		"# 日後拿掉",
		"# TODO 改成物件池",
		"## FIXME",
		"# v1.1 再做",
	]
	for sample: String in bad:
		assert_false(CommentChecks.banned_in_comments(sample).is_empty(), sample)
	var hits: PackedStringArray = CommentChecks.banned_in_comments("var a = 1\n\n# WP1.2\n")
	assert_eq(hits, PackedStringArray(["第 3 行：WP1"]))


func test_self_check_passes_good_samples() -> void:
	var good: PackedStringArray = [
		'var color: Color = Color("#ff00ff")  # 色碼不是註解',
		"## 盟約、約束、契約、節約",
		'const A: String = "# WP1.2 約 3"',
		"const B: String = '# 實測'",
		'const C: StringName = &"#WP1"',
		'var d: String = "跳脫的引號 \\" # WP1 還在字串裡"',
		'const E: String = """\n# WP1 三引號裡\n"""',
		"## 03-formulas.md 第 15 節",
		"# 受擊後暫時無敵",
		"## 放完以後條會消失",
		"# 只留魔力彈、先不出手",
		"# 位置在移動之後才更新",
		"# 改生在小隊的中心（之後會被推開）",
		"## reach：之後會查詢的最大圓半徑",
		"## 截圖之後再恢復",
		"## 預告：橫幅「圍攻潮即將來襲！」",
		"# 災主進入第二階段時換招式表",
		"## 照舊用職業資料的暫用值",
	]
	for sample: String in good:
		assert_eq(CommentChecks.banned_in_comments(sample), PackedStringArray(), sample)


func test_self_check_script_comments() -> void:
	var ps1: String = "$a = 1  # 實測\n# 之後再補參數\n  # 正常的說明\nWrite-Host '# TODO'"
	assert_eq(CommentChecks.banned_in_comments(ps1, "#"), PackedStringArray(["第 2 行：之後再補"]))
	var js: String = "// 階段 7 換掉\nconst url = 'http://x'; // TODO\n  // 曲線的參數\n"
	assert_eq(CommentChecks.banned_in_comments(js, "//"), PackedStringArray(["第 1 行：階段 7"]))


func test_self_check_comment_lines() -> void:
	var source: String = 'const A = """\nx\n"""\n# 第四行\nvar b = "#" # 第五行'
	var found: Array[Dictionary] = CommentChecks.comments(source)
	assert_eq(found.size(), 2)
	if found.size() == 2:
		assert_eq(found[0]["line"], 4)
		assert_eq(found[1]["line"], 5)
		assert_eq(found[1]["text"], "# 第五行")


func test_project_comments_have_no_banned_words() -> void:
	var problems: PackedStringArray = []
	for dir: String in SOURCE_DIRS:
		for path: String in Checks.list_files(dir, PackedStringArray(["gd"])):
			var source: String = FileAccess.get_file_as_string(path)
			for hit: String in CommentChecks.banned_in_comments(source):
				problems.append("%s %s" % [Checks.relative(path), hit])
	assert_true(problems.is_empty(), "註解裡的禁用字樣：\n" + "\n".join(problems))


func test_tool_script_comments_have_no_banned_words() -> void:
	var problems: PackedStringArray = []
	var scanned: int = 0
	for path: String in Checks.list_files("res://tools", PackedStringArray(SCRIPT_MARKERS.keys())):
		if GENERATED_FILES.has(path):
			continue
		scanned += 1
		var source: String = FileAccess.get_file_as_string(path)
		for hit: String in CommentChecks.banned_in_comments(
			source, SCRIPT_MARKERS[path.get_extension()]
		):
			problems.append("%s %s" % [Checks.relative(path), hit])
	assert_gt(scanned, 0, "讀到工具腳本")
	assert_true(problems.is_empty(), "工具腳本註解裡的禁用字樣：\n" + "\n".join(problems))
