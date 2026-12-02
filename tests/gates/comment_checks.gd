extends RefCounted
## 註解與交接檔的檢查邏輯（test_gate_comments、test_gate_status 共用）。
## 輸入是原始碼文字，回傳違規清單（空 = 通過），所以能用壞樣本自我測試。

## 註解不得出現的字樣：估算、量測數字、工作包與專案階段的編號會過時，預測性的寫法不是現況，
## 留在程式裡只會誤導。
## 單獨的「約」不禁（盟約、約束、契約、節約），只禁後面接數字的。「以後」「暫時」「先不」「之後會」
## 多半在講執行期的先後（受擊後暫時無敵、之後會被推開），不禁；「之後再」只禁後面接工作的動詞。
## 「即將來襲」不算預測。
const BANNED_PATTERN: String = (
	"推算|估計|預估|預計|大概|大約|約為|約\\s*[0-9０-９]|實測|WP\\d"
	+ "|階段\\s*[0-9０-９]|之後再(接|做|補|改|換|實作)|(?<!即)將來|日後|TODO|FIXME|v1\\.1"
)


## GDScript 原始碼裡的註解，每筆 {text, line}；text 從 # 開始。
## 字串字面值裡的 # 不算（例如色碼）；支援 " 與 '、三引號、r 前綴的原始字串、跳脫字元。
static func comments(source: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var line: int = 1
	var index: int = 0
	var size: int = source.length()
	while index < size:
		var character: String = source[index]
		if character == "#":
			var end: int = source.find("\n", index)
			if end < 0:
				end = size
			result.append({"text": source.substr(index, end - index), "line": line})
			index = end
			continue
		if character == '"' or character == "'":
			var skipped: Vector2i = _skip_string(source, index)
			index = skipped.x
			line += skipped.y
			continue
		if character == "\n":
			line += 1
		index += 1
	return result


## 從引號開始跳過整個字串字面值，回傳 (字串之後的位置, 跨過的換行數)。
static func _skip_string(source: String, index: int) -> Vector2i:
	var size: int = source.length()
	var character: String = source[index]
	var quote: String = character.repeat(3)
	if source.substr(index, 3) != quote:
		quote = character
	var raw: bool = index > 0 and source[index - 1] == "r" and not _is_word_at(source, index - 2)
	var cursor: int = index + quote.length()
	var lines: int = 0
	while cursor < size and source.substr(cursor, quote.length()) != quote:
		if source[cursor] == "\n":
			lines += 1
		if source[cursor] == "\\" and not raw:
			cursor += 1
			if cursor < size and source[cursor] == "\n":
				lines += 1
		cursor += 1
	return Vector2i(cursor + quote.length(), lines)


static func _is_word_at(source: String, index: int) -> bool:
	if index < 0 or index >= source.length():
		return false
	var code: int = source.unicode_at(index)
	return (
		(code >= 0x30 and code <= 0x39)
		or (code >= 0x41 and code <= 0x5A)
		or (code >= 0x61 and code <= 0x7A)
		or code == 0x5F
	)


## 其他語言（PowerShell、Python 的 #，JavaScript 的 //）的整行註解，每筆 {text, line}。
## 只看整行的註解：行尾註解要逐語言解析字串，這幾個工具腳本不值得。
static func line_comments(source: String, marker: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var lines: PackedStringArray = source.split("\n")
	for k: int in lines.size():
		var text: String = lines[k].strip_edges()
		if text.begins_with(marker):
			result.append({"text": text, "line": k + 1})
	return result


## 註解裡的禁用字樣，每筆「第 n 行：命中的字」。marker 空字串 = GDScript（含行尾註解）；
## 其他是整行註解的開頭符號（見 line_comments）。
static func banned_in_comments(source: String, marker: String = "") -> PackedStringArray:
	var regex: RegEx = RegEx.create_from_string(BANNED_PATTERN)
	var result: PackedStringArray = []
	var found_comments: Array[Dictionary] = (
		comments(source) if marker.is_empty() else line_comments(source, marker)
	)
	for comment: Dictionary in found_comments:
		for found: RegExMatch in regex.search_all(comment["text"]):
			result.append("第 %d 行：%s" % [comment["line"], found.get_string()])
	return result


## 檔案的位元組數超過上限時回傳說明，否則空字串。
static func size_problem(path: String, limit: int) -> String:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return "讀不到 %s" % path
	var length: int = file.get_length()
	if length > limit:
		return "%s 有 %d 位元組，上限 %d" % [path, length, limit]
	return ""
