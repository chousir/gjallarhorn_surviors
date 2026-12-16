extends RefCounted
## 規範閘門的檢查邏輯（tests/gates/test_gate_*.gd 共用）。
## 每個函式的輸入是文字、位元組或路徑清單，回傳違規清單（空 = 通過），所以能用壞樣本自我測試。

const NAMES_PATH: String = "res://tools/gates/forbidden_names.txt"
## 這些呼叫的括號內（不論幾層）的字串是 log 與錯誤訊息，不算玩家看得到的文字。
const LOG_CALLS: PackedStringArray = [
	"push_error",
	"push_warning",
	"print",
	"printerr",
	"prints",
	"printt",
	"print_rich",
	"print_debug"
]
const BOM: PackedByteArray = [0xEF, 0xBB, 0xBF]
## 必須含 BOM 的副檔名（Windows PowerShell 5.1 沒有 BOM 時用系統字碼頁讀檔）。
const BOM_REQUIRED_EXTS: PackedStringArray = ["ps1"]
const FORBIDDEN_RES_PATHS: PackedStringArray = ["res://_reference", "res://art_source"]
## 翻譯鍵的樣子：大寫段落以底線相接；結尾的底線表示程式會再接上後綴。
const KEY_PATTERN: String = "^[A-Z][A-Z0-9]*(_[A-Z0-9]+)+_?$"
const SNAKE_SEGMENT_PATTERN: String = "^[a-z0-9_]+(\\.[a-z0-9_]+)*$"
## 英文名稱的字界：前後不是英數字或底線（不用 \b：它可能把中文字當成字元，夾在中文之間的英文名稱就會漏掉）。
const WORD_BEFORE: String = "(?<![A-Za-z0-9_])"
const WORD_AFTER: String = "(?![A-Za-z0-9_])"
const REGEX_SPECIAL: String = "\\^$.|?*+()[]{}"
## 列檔案時略過的目錄名稱：執行工具腳本產生的快取（不進版控）。
const CACHE_DIR_NAMES: PackedStringArray = ["__pycache__"]

# --- 共用 ---


## 遞迴列出 root 底下的檔案（exts 空 = 不限副檔名）。點開頭的檔案與目錄、快取、skip 裡的目錄都略過。
static func list_files(
	root: String, exts: PackedStringArray = [], skip: PackedStringArray = []
) -> PackedStringArray:
	var result: PackedStringArray = []
	var dir: DirAccess = DirAccess.open(root)
	if dir == null:
		return result
	for file_name: String in dir.get_files():
		if file_name.begins_with("."):
			continue
		if exts.is_empty() or exts.has(file_name.get_extension()):
			result.append(root.path_join(file_name))
	for sub: String in dir.get_directories():
		var path: String = root.path_join(sub)
		if sub.begins_with(".") or CACHE_DIR_NAMES.has(sub) or skip.has(path):
			continue
		result.append_array(list_files(path, exts, skip))
	return result


## res:// 路徑去掉前綴，用在訊息與授權表的比對。
static func relative(path: String) -> String:
	return path.trim_prefix("res://")


## offset 所在的行號（從 1 起算）。
static func line_of(text: String, offset: int) -> int:
	return text.substr(0, offset).count("\n") + 1


## csv 第一欄（略過標題列）。用 Godot 的 csv 解析，引號裡的逗號與換行不會切錯。
static func csv_first_column(path: String) -> PackedStringArray:
	var result: PackedStringArray = []
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return result
	file.get_csv_line()
	while not file.eof_reached():
		var row: PackedStringArray = file.get_csv_line()
		if row.is_empty() or row[0].strip_edges().is_empty():
			continue
		result.append(row[0])
	return result


# --- 禁用名稱 ---


## 清單檔：一行一個，# 開頭是註解。
static func load_names(path: String = NAMES_PATH) -> PackedStringArray:
	var result: PackedStringArray = []
	for raw: String in FileAccess.get_file_as_string(path).split("\n"):
		var line: String = raw.strip_edges()
		if not line.is_empty() and not line.begins_with("#"):
			result.append(line)
	return result


static func has_latin(text: String) -> bool:
	for index: int in text.length():
		var code: int = text.unicode_at(index)
		if (code >= 0x41 and code <= 0x5A) or (code >= 0x61 and code <= 0x7A):
			return true
	return false


## 文字裡的禁用名稱，每筆是「第 n 行：命中的字」。
## 含英文字母的名稱用字界比對、不分大小寫；中文用子字串比對。
static func find_names(text: String, names: PackedStringArray) -> PackedStringArray:
	var result: PackedStringArray = []
	var latin: Array[String] = []
	for name: String in names:
		if has_latin(name):
			latin.append(name)
			continue
		var at: int = text.find(name)
		while at >= 0:
			result.append("第 %d 行：%s" % [line_of(text, at), name])
			at = text.find(name, at + name.length())
	if latin.is_empty():
		return result
	# 長的先比：較長的名稱以較短的名稱開頭時，才會整段命中。
	latin.sort_custom(func(a: String, b: String) -> bool: return a.length() > b.length())
	var escaped: PackedStringArray = []
	for name: String in latin:
		escaped.append(_escape(name))
	var pattern: String = "(?i)%s(?:%s)%s" % [WORD_BEFORE, "|".join(escaped), WORD_AFTER]
	var regex: RegEx = RegEx.create_from_string(pattern)
	for found: RegExMatch in regex.search_all(text):
		result.append("第 %d 行：%s" % [line_of(text, found.get_start()), found.get_string()])
	return result


static func _escape(text: String) -> String:
	var result: String = ""
	for index: int in text.length():
		var character: String = text[index]
		result += ("\\" + character) if REGEX_SPECIAL.contains(character) else character
	return result


# --- 翻譯表 ---


static func duplicates(keys: PackedStringArray) -> PackedStringArray:
	var seen: Dictionary[String, bool] = {}
	var result: PackedStringArray = []
	for key: String in keys:
		if seen.has(key) and not result.has(key):
			result.append(key)
		seen[key] = true
	return result


## 應該存在卻不在翻譯表的鍵。
static func missing_keys(required: PackedStringArray, keys: PackedStringArray) -> PackedStringArray:
	var known: Dictionary[String, bool] = {}
	for key: String in keys:
		known[key] = true
	var result: PackedStringArray = []
	for key: String in required:
		if not known.has(key) and not result.has(key):
			result.append(key)
	return result


## GDScript 原始碼裡的字串字面值，每筆 {text, line, logged}。
## 註解會跳過（字串裡的 # 不算註解）；支援 " 與 '、三引號、r 前綴的原始字串、跳脫字元。
## logged：字串在 LOG_CALLS 的呼叫括號內（不論幾層、跨幾行）。
static func string_literals(source: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var calls: Array[String] = []
	var line: int = 1
	var index: int = 0
	var size: int = source.length()
	while index < size:
		var character: String = source[index]
		if character == "#":
			var end: int = source.find("\n", index)
			index = size if end < 0 else end
			continue
		if character == '"' or character == "'":
			var quote: String = character.repeat(3)
			if source.substr(index, 3) != quote:
				quote = character
			var raw: bool = (
				index > 0 and source[index - 1] == "r" and not _is_word_at(source, index - 2)
			)
			var start: int = index + quote.length()
			var cursor: int = start
			var start_line: int = line
			while cursor < size and source.substr(cursor, quote.length()) != quote:
				if source[cursor] == "\n":
					line += 1
				if source[cursor] == "\\" and not raw:
					cursor += 1
					if cursor < size and source[cursor] == "\n":
						line += 1
				cursor += 1
			(
				result
				. append(
					{
						"text": source.substr(start, cursor - start),
						"line": start_line,
						"logged": _inside_log_call(calls),
					}
				)
			)
			index = cursor + quote.length()
			continue
		if character == "\n":
			line += 1
		elif character == "(":
			calls.append(_callee_before(source, index))
		elif character == "[" or character == "{":
			calls.append("")
		elif (character == ")" or character == "]" or character == "}") and not calls.is_empty():
			calls.pop_back()
		index += 1
	return result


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


## 左括號前面的識別字（中間可以有空白）；不是呼叫時是空字串。
static func _callee_before(source: String, paren: int) -> String:
	var end: int = paren
	while end > 0 and source[end - 1] == " ":
		end -= 1
	var start: int = end
	while _is_word_at(source, start - 1):
		start -= 1
	return source.substr(start, end - start)


static func _inside_log_call(calls: Array[String]) -> bool:
	for callee: String in calls:
		if LOG_CALLS.has(callee):
			return true
	return false


## 看起來像翻譯鍵、開頭段落是翻譯表用過的前綴，卻不在翻譯表的字面值，每筆「第 n 行：鍵」。
## 結尾是底線的（程式接上後綴才是鍵）只要求翻譯表有以它開頭的鍵。
static func unknown_key_literals(
	literals: Array[Dictionary], keys: PackedStringArray
) -> PackedStringArray:
	var known: Dictionary[String, bool] = {}
	var prefixes: Dictionary[String, bool] = {}
	for key: String in keys:
		known[key] = true
		prefixes[key.get_slice("_", 0)] = true
	var pattern: RegEx = RegEx.create_from_string(KEY_PATTERN)
	var result: PackedStringArray = []
	for literal: Dictionary in literals:
		var text: String = literal["text"]
		if pattern.search(text) == null or not prefixes.has(text.get_slice("_", 0)):
			continue
		var found: bool = known.has(text)
		if text.ends_with("_"):
			found = _any_begins_with(keys, text)
		if not found:
			result.append("第 %d 行：%s" % [literal["line"], text])
	return result


static func _any_begins_with(keys: PackedStringArray, prefix: String) -> bool:
	for key: String in keys:
		if key.begins_with(prefix):
			return true
	return false


## 翻譯表裡沒人用的鍵（孤兒鍵）。用到的判定：
## - tokens：程式、場景、資料檔裡出現過的大寫識別字（整個字相同）；
## - patterns：程式裡組鍵用的字串字面值，結尾是 _ 的是前綴（"UI_SAVE_NOTICE_" + kind），
##   含 %s／%d 的是格式（"SKILL_%s_NAME"），兩種都當萬用字元比對；
## - data_keys：資料 ID 組出來的鍵。
static func orphan_keys(
	keys: PackedStringArray,
	tokens: Dictionary[String, bool],
	patterns: PackedStringArray,
	data_keys: PackedStringArray
) -> PackedStringArray:
	var regexes: Array[RegEx] = []
	for pattern: String in patterns:
		# key_patterns 只收大寫英數與底線，不需要跳脫。
		var body: String = "[A-Z0-9_]+".join(pattern.replace("%d", "%s").split("%s"))
		if pattern.ends_with("_"):
			body += "[A-Z0-9_]+"
		regexes.append(RegEx.create_from_string("^" + body + "$"))
	var listed: Dictionary[String, bool] = {}
	for key: String in data_keys:
		listed[key] = true
	var result: PackedStringArray = []
	for key: String in keys:
		if tokens.has(key) or listed.has(key):
			continue
		var matched: bool = false
		for regex: RegEx in regexes:
			if regex.search(key) != null:
				matched = true
				break
		if not matched:
			result.append(key)
	return result


## 組鍵用的字面值（orphan_keys 的 patterns）：大寫開頭、只有大寫英數與底線，且結尾是 _ 或含 %s／%d。
static func key_patterns(literals: Array[Dictionary]) -> PackedStringArray:
	var regex: RegEx = RegEx.create_from_string("^[A-Z][A-Z0-9_]*(%[sd][A-Z0-9_]*)*$")
	var result: PackedStringArray = []
	for literal: Dictionary in literals:
		var text: String = literal["text"]
		if regex.search(text) == null:
			continue
		if (text.ends_with("_") or text.contains("%")) and not result.has(text):
			result.append(text)
	return result


## 文字裡的大寫識別字（至少兩段，例如 UI_OK）。
static func upper_tokens(text: String, into: Dictionary[String, bool]) -> void:
	var regex: RegEx = RegEx.create_from_string("[A-Z][A-Z0-9]*(?:_[A-Z0-9]+)+")
	for found: RegExMatch in regex.search_all(text):
		into[found.get_string()] = true


## 中文 = 漢字（CJK 統一漢字、擴充 A、相容漢字）。全形標點與空白不算。
static func has_han(text: String) -> bool:
	for index: int in text.length():
		var code: int = text.unicode_at(index)
		if (
			(code >= 0x4E00 and code <= 0x9FFF)
			or (code >= 0x3400 and code <= 0x4DBF)
			or (code >= 0xF900 and code <= 0xFAFF)
		):
			return true
	return false


## 寫死在程式裡的中文（不在 log 呼叫裡、也不在 allowed 例外清單），每筆「第 n 行：文字」。
static func hardcoded_text(
	literals: Array[Dictionary], allowed: PackedStringArray = []
) -> PackedStringArray:
	var result: PackedStringArray = []
	for literal: Dictionary in literals:
		var text: String = literal["text"]
		if literal["logged"] or allowed.has(text) or not has_han(text):
			continue
		result.append("第 %d 行：%s" % [literal["line"], text])
	return result


# --- 檔案 ---


## 開頭三個位元組的 BOM 規則：.ps1 要有，其他文字檔不能有。違規時回傳說明，否則空字串。
static func bom_problem(path: String, head: PackedByteArray) -> String:
	var has_bom: bool = head.size() >= 3 and head.slice(0, 3) == BOM
	var required: bool = BOM_REQUIRED_EXTS.has(path.get_extension())
	if required and not has_bom:
		return "缺 UTF-8 BOM"
	if has_bom and not required:
		return "不該有 UTF-8 BOM"
	return ""


static func file_head(path: String) -> PackedByteArray:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return PackedByteArray()
	return file.get_buffer(3)


## 文字裡引用了不該被遊戲用到的目錄，每筆「第 n 行：路徑」。
static func forbidden_res_refs(text: String) -> PackedStringArray:
	var result: PackedStringArray = []
	for path: String in FORBIDDEN_RES_PATHS:
		var at: int = text.find(path)
		while at >= 0:
			result.append("第 %d 行：%s" % [line_of(text, at), path])
			at = text.find(path, at + path.length())
	return result


## 少了 .gdignore 的目錄。不存在的目錄不算：.artifacts 要跑過情境才會有，全新的 checkout 沒有。
static func missing_gdignore(dirs: PackedStringArray) -> PackedStringArray:
	var result: PackedStringArray = []
	for dir: String in dirs:
		var ignored: bool = FileAccess.file_exists(dir.path_join(".gdignore"))
		if DirAccess.dir_exists_absolute(dir) and not ignored:
			result.append(dir)
	return result


## 沒登記在授權表的檔案。授權表的一列可以是檔案，也可以是目錄（底下全部算登記）。
static func unregistered(
	files: PackedStringArray, registered: PackedStringArray
) -> PackedStringArray:
	var result: PackedStringArray = []
	for file: String in files:
		var listed: bool = false
		for entry: String in registered:
			var row: String = entry.strip_edges().trim_suffix("/")
			if file == row or file.begins_with(row + "/"):
				listed = true
				break
		if not listed:
			result.append(file)
	return result


## 路徑裡不是 snake_case 的段落（目錄與檔名都看；副檔名可以有多段，例如 .gd.uid）。
static func non_snake_paths(paths: PackedStringArray) -> PackedStringArray:
	var pattern: RegEx = RegEx.create_from_string(SNAKE_SEGMENT_PATTERN)
	var result: PackedStringArray = []
	for path: String in paths:
		for segment: String in path.split("/", false):
			if pattern.search(segment) == null:
				result.append(path)
				break
	return result


## .gitignore 放行 dir（例如 "art_source/"）底下檔案的規則（! 開頭），轉成正規表示式。
static func unignored_patterns(gitignore: String, dir: String) -> PackedStringArray:
	var result: PackedStringArray = []
	for raw: String in gitignore.split("\n"):
		var line: String = raw.strip_edges()
		if not line.begins_with("!" + dir) or line.ends_with("/"):
			continue
		var pattern: String = _escape(line.substr(1))
		pattern = pattern.replace("\\*\\*/", "(?:.*/)?").replace("\\*", "[^/]*")
		result.append("^%s$" % pattern)
	return result


## 不符合任何一條規則的路徑。
static func not_matching(
	paths: PackedStringArray, patterns: PackedStringArray
) -> PackedStringArray:
	var result: PackedStringArray = []
	var allowed: RegEx = null
	if not patterns.is_empty():
		allowed = RegEx.create_from_string("|".join(patterns))
	for path: String in paths:
		if allowed == null or allowed.search(path) == null:
			result.append(path)
	return result
