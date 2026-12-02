extends GutTest
## 閘門：只能有一個來源的數值，程式與測試不得另外寫死。
## 邏輯視野的半寬（camera.json 的 logic_view_half）一律由 ViewFrame.half_from 讀；
## 擋寫死的半寬 Vector2(24, 14) 與全寬 Vector2(48, 28)。

const Checks = preload("res://tests/gates/gate_checks.gd")
const SCAN_DIRS: PackedStringArray = [
	"res://core",
	"res://game",
	"res://ui",
	"res://meta",
	"res://autoload",
	"res://autotest",
	"res://tests",
	"res://tools",
]
## 閘門自己要寫出樣式才能比對。
const SKIP_DIRS: PackedStringArray = ["res://tests/gates"]
const NUMBER: String = "\\s*%d(\\.0*)?\\s*"
## [寬, 高]：半寬與全寬。
const VIEW_SIZES: Array[Vector2i] = [Vector2i(24, 14), Vector2i(48, 28)]

# --- 自我測試 ---


func test_self_check_hardcoded_view() -> void:
	for line: String in [
		"const VIEW_HALF: Vector2 = Vector2(24.0, 14.0)",
		"Rect2(p - Vector2(24, 14), Vector2(48.0, 28.0))",
		"Vector2( 24.00 , 14 )",
	]:
		assert_false(hardcoded_view(line).is_empty(), "擋下：%s" % line)
	for line: String in [
		"ViewFrame.around(p, half).aabb()", "Vector2(24.0, 140.0)", "Vector2(124.0, 14.0)"
	]:
		assert_eq(hardcoded_view(line), PackedStringArray(), "放行：%s" % line)


# --- 實際檢查 ---


func test_logic_view_half_has_one_source() -> void:
	var problems: PackedStringArray = []
	for root: String in SCAN_DIRS:
		for path: String in Checks.list_files(root, ["gd"], SKIP_DIRS):
			for hit: String in hardcoded_view(FileAccess.get_file_as_string(path)):
				problems.append("%s：%s" % [Checks.relative(path), hit])
	assert_eq(
		problems, PackedStringArray(), "邏輯視野改用 ViewFrame.half_from：\n%s" % "\n".join(problems)
	)


## 寫死的邏輯視野（「第 N 行：片段」）。
static func hardcoded_view(text: String) -> PackedStringArray:
	var result: PackedStringArray = []
	for size: Vector2i in VIEW_SIZES:
		var regex: RegEx = RegEx.create_from_string(
			"Vector2\\(%s,%s\\)" % [NUMBER % size.x, NUMBER % size.y]
		)
		for found: RegExMatch in regex.search_all(text):
			result.append(
				"第 %d 行 %s" % [Checks.line_of(text, found.get_start()), found.get_string()]
			)
	return result
