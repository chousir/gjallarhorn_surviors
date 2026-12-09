extends GutTest
## 閘門（M-26）：每一條打怪的傷害路徑都要帶屬性。遊戲程式裡的 HitLog.strike 呼叫要寫到第 7 個參數（element），
## EnemyStatuses.apply_dot 要寫到第 6 個（element；持續傷害每跳、爆燃、血爆照它結算）。
## 沒寫會變成無屬性，相剋與抗性悄悄失效。地圖危險（strike_flat）是固定傷害，不在此限。

const Checks = preload("res://tests/gates/gate_checks.gd")
const SCAN_DIRS: PackedStringArray = ["res://game", "res://core"]
## 呼叫的寫法 → 至少要幾個參數。
const CALLS: Dictionary[String, int] = {
	"hits.strike(": 7,
	"hit_log.strike(": 7,
	"statuses.apply_dot(": 6,
}


## 從 open（左括號的下一個字）開始數到對應的右括號為止的頂層參數個數；括號沒關時回傳 -1。
static func count_args(source: String, open: int) -> int:
	var depth: int = 0
	var count: int = 0
	var has_content: bool = false
	var quote: String = ""
	for i: int in range(open, source.length()):
		var c: String = source[i]
		if not quote.is_empty():
			if c == quote and source[i - 1] != "\\":
				quote = ""
			continue
		if c == '"' or c == "'":
			quote = c
			has_content = true
		elif c == "(" or c == "[" or c == "{":
			depth += 1
			has_content = true
		elif c == ")" or c == "]" or c == "}":
			if depth == 0:
				return count + (1 if has_content else 0)
			depth -= 1
		elif c == "," and depth == 0:
			count += 1
			has_content = false
		elif not c.strip_edges().is_empty():
			has_content = true
	return -1


## 文字裡參數不夠的呼叫，每筆是「第 n 行：呼叫（參數個數）」。
static func short_calls(source: String) -> PackedStringArray:
	var result: PackedStringArray = []
	for call: String in CALLS:
		var from: int = source.find(call)
		while from >= 0:
			var args: int = count_args(source, from + call.length())
			if args < CALLS[call]:
				result.append(
					(
						"第 %d 行：%s（%d 個參數，要 %d）"
						% [Checks.line_of(source, from), call, args, CALLS[call]]
					)
				)
			from = source.find(call, from + call.length())
	return result


func test_self_check() -> void:
	assert_eq(count_args("a, b, f(c, d), [e, g])", 0), 4, "巢狀括號不算")
	assert_eq(count_args('"x, y", z)', 0), 2, "字串裡的逗號不算")
	assert_eq(count_args(")", 0), 0, "沒有參數")
	assert_eq(count_args("a,\n\tb,\n)", 0), 2, "結尾逗號")
	assert_eq(short_calls("hits.strike(e, i, 1.0, id)").size(), 1, "少了屬性")
	assert_eq(short_calls("hits.strike(e, i, 1.0, id, false, t, element)").size(), 0, "有屬性")
	assert_eq(short_calls("statuses.apply_dot(i, k, d, t, id)").size(), 1, "持續傷害少了屬性")
	assert_eq(short_calls("hits.strike_flat(e, i, 1.0, id)").size(), 0, "地圖危險不檢查")


func test_damage_calls_carry_element() -> void:
	var problems: PackedStringArray = []
	for dir: String in SCAN_DIRS:
		for path: String in Checks.list_files(dir, PackedStringArray(["gd"])):
			for hit: String in short_calls(FileAccess.get_file_as_string(path)):
				problems.append("%s %s" % [Checks.relative(path), hit])
	assert_true(problems.is_empty(), "傷害沒有帶屬性（補上 element 參數）：\n" + "\n".join(problems))
