extends SceneTree
## 把資料檔的 name、desc 同步到翻譯表 data/strings/zh_TW.csv（對應規則在 tools/data_strings.gd）。
## 只改內容不同的那幾行；翻譯表沒有的鍵加在最後。遊戲執行時讀翻譯表，所以改了資料的 name 要跑這個。
## 用法：Godot --headless --path . --script res://tools/sync_strings.gd [-- --check]
## --check：只列出不一致的鍵，不改檔；有不一致時回傳 1。

## 執行時才載入：以 --script 執行時，編譯期還看不到 autoload，用到 GameData 的類別會編譯失敗。
const DATA_STRINGS_PATH: String = "res://tools/data_strings.gd"
const CSV_PATH: String = "res://data/strings/zh_TW.csv"

var _done: bool = false


func _process(_delta: float) -> bool:
	if _done:
		return true
	_done = true
	var check_only: bool = OS.get_cmdline_user_args().has("--check")
	var lines: PackedStringArray = FileAccess.get_file_as_string(CSV_PATH).split("\n")
	var index_of: Dictionary[String, int] = {}
	for index: int in range(1, lines.size()):
		var line: String = lines[index]
		if not line.is_empty():
			index_of[line.get_slice(",", 0)] = index
	var changed: PackedStringArray = []
	var appended: PackedStringArray = []
	var data_strings: GDScript = load(DATA_STRINGS_PATH)
	var entries: Array[Dictionary] = data_strings.entries(root.get_node("GameData"))
	for entry: Dictionary in entries:
		var key: String = entry["key"]
		var row: String = key + "," + csv_field(entry["text"])
		if not index_of.has(key):
			appended.append(row)
			changed.append("%s（新增，%s）" % [key, entry["where"]])
		elif lines[index_of[key]] != row:
			lines[index_of[key]] = row
			changed.append("%s（%s）" % [key, entry["where"]])
	for line: String in changed:
		print("[sync_strings] ", line)
	if not check_only and not changed.is_empty():
		_write(lines, appended)
	print("[sync_strings] FINISHED %d 筆%s" % [changed.size(), "不一致" if check_only else "已更新"])
	quit(1 if check_only and not changed.is_empty() else 0)
	return true


func _write(lines: PackedStringArray, appended: PackedStringArray) -> void:
	var text: String = "\n".join(lines)
	if not appended.is_empty():
		text = text.trim_suffix("\n") + "\n" + "\n".join(appended) + "\n"
	var file: FileAccess = FileAccess.open(CSV_PATH, FileAccess.WRITE)
	file.store_string(text)
	file.close()


## csv 的一個欄位：含逗號、引號或換行時加引號（引號寫兩次）。
static func csv_field(text: String) -> String:
	if text.contains(",") or text.contains('"') or text.contains("\n"):
		return '"%s"' % text.replace('"', '""')
	return text
