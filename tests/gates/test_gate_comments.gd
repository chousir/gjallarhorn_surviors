extends GutTest
## 閘門：程式註解只寫「為什麼」、公式出處與 Godot 的坑，不寫估算、量測數字與工作包歷史。
## 禁用字樣在 comment_checks.gd 的 BANNED_PATTERN。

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


func test_self_check_blocks_bad_samples() -> void:
	var bad: PackedStringArray = [
		"var a: int = 1  # 約 1.4 倍",
		"## 約3秒",
		"# 推測影響很小，推算的",
		"## 估計、預估、預計、大概、大約、約為",
		"# 實測 0.18 ms",
		"## WP3A.3 改寫",
		"# 見 WP6.4",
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
	]
	for sample: String in good:
		assert_eq(CommentChecks.banned_in_comments(sample), PackedStringArray(), sample)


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
