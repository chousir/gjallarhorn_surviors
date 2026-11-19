class_name SaveStore
extends RefCounted
## 存檔的檔案讀寫（04-architecture.md 第 10 節）：原子寫入、備份、讀取失敗時從備份還原。
## 只處理「一個 JSON 檔 = 一個字典」，不知道帳號與角色的差別（那是 SaveRepository 的事）。
##
## 寫入：寫到 <檔名>.tmp → 讀回來確認可解析 → 舊檔改名為 <檔名>.bak → .tmp 改名為正式檔。
## 讀取：
## 1. 有 .tmp 而且可用：上次寫到一半當掉（.tmp 已確認過、比正式檔新），先把那次寫入做完。
##    .tmp 不可用就丟掉（寫檔途中當掉，新資料本來就沒寫成）。
## 2. 正式檔可用 → OK。
## 3. 正式檔不能用而 .bak 可用 → 壞掉的正式檔改名為 <檔名>.corrupt 留著、.bak 複製回正式檔。
## 預期中的失敗（檔案壞掉、找不到）不呼叫 push_error，結果放在 ReadResult。

enum Status {
	## 正式檔可用（包括剛把上次沒做完的寫入做完）。
	OK,
	## 檔案都不存在。
	MISSING,
	## 正式檔不能用，已改用 .bak 並複製回正式檔。
	RESTORED,
	## 有檔案但全部不能用。正式檔已改名為 .corrupt。
	CORRUPT,
}

const TMP_SUFFIX: String = ".tmp"
const BAK_SUFFIX: String = ".bak"
const CORRUPT_SUFFIX: String = ".corrupt"
const JSON_SUFFIX: String = ".json"


## 一次讀取的結果。
class ReadResult:
	extends RefCounted
	var status: Status = Status.MISSING
	var data: Dictionary = {}


## 存檔的根目錄，例如 user://save。
var root: String = ""


func _init(root_dir: String) -> void:
	root = root_dir


func path_of(relative: String) -> String:
	return root.path_join(relative)


## 原子寫入。成功回傳 OK；失敗時正式檔與備份都不動。
func write_json(relative: String, data: Dictionary) -> Error:
	var path: String = path_of(relative)
	var dir_error: Error = DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if dir_error != OK:
		return dir_error
	var tmp: String = path + TMP_SUFFIX
	var write_error: Error = _write_text(tmp, JSON.stringify(data, "\t", false))
	if write_error != OK:
		return write_error
	if _parse_file(tmp).is_empty():
		DirAccess.remove_absolute(tmp)
		return ERR_FILE_CORRUPT
	return _commit(path)


## 讀取。validator 收一個字典、回傳 bool（例如 SaveSchema.is_valid）；不傳就只要求是字典。
func read_json(relative: String, validator: Callable = Callable()) -> ReadResult:
	var path: String = path_of(relative)
	var tmp: String = path + TMP_SUFFIX
	if FileAccess.file_exists(tmp):
		if _load_valid(tmp, validator).is_empty():
			DirAccess.remove_absolute(tmp)
		else:
			_commit(path)
	var result: ReadResult = ReadResult.new()
	result.data = _load_valid(path, validator)
	if not result.data.is_empty():
		result.status = Status.OK
		return result
	var main_exists: bool = FileAccess.file_exists(path)
	var backup: String = path + BAK_SUFFIX
	var backup_exists: bool = FileAccess.file_exists(backup)
	if main_exists:
		_replace(path, path + CORRUPT_SUFFIX)
	if backup_exists:
		result.data = _load_valid(backup, validator)
		if not result.data.is_empty():
			DirAccess.copy_absolute(backup, path)
			result.status = Status.RESTORED
			return result
	result.status = Status.CORRUPT if (main_exists or backup_exists) else Status.MISSING
	return result


## 刪除一個存檔（正式檔、.tmp、.bak；.corrupt 也一起）。
func delete(relative: String) -> void:
	var path: String = path_of(relative)
	for suffix: String in ["", TMP_SUFFIX, BAK_SUFFIX, CORRUPT_SUFFIX]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(path + suffix)


## 子目錄裡的存檔名稱（不含 .json）：只剩 .tmp 或 .bak 的也算（正式檔遺失時還能還原）。
## 依名稱排序。
func list_names(subdir: String) -> PackedStringArray:
	var names: PackedStringArray = []
	var dir: String = path_of(subdir)
	if not DirAccess.dir_exists_absolute(dir):
		return names
	for file: String in DirAccess.get_files_at(dir):
		for suffix: String in ["", TMP_SUFFIX, BAK_SUFFIX]:
			var tail: String = JSON_SUFFIX + suffix
			if file.ends_with(tail):
				var name: String = file.left(file.length() - tail.length())
				if not names.has(name):
					names.append(name)
				break
	names.sort()
	return names


## 刪除整個目錄（測試與情境清理用）。
static func remove_tree(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for sub: String in DirAccess.get_directories_at(dir):
		remove_tree(dir.path_join(sub))
	for file: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(file))
	DirAccess.remove_absolute(dir)


## 寫入的後半段：舊的正式檔改名為 .bak，.tmp 改名為正式檔。
func _commit(path: String) -> Error:
	if FileAccess.file_exists(path):
		var rotate_error: Error = _replace(path, path + BAK_SUFFIX)
		if rotate_error != OK:
			return rotate_error
	return _replace(path + TMP_SUFFIX, path)


func _load_valid(path: String, validator: Callable) -> Dictionary:
	var data: Dictionary = _parse_file(path)
	if data.is_empty():
		return {}
	if validator.is_valid() and not bool(validator.call(data)):
		return {}
	return data


## 讀檔並解析成字典；檔案不存在、不是 JSON、不是字典時回傳空字典。
static func _parse_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var text: String = FileAccess.get_file_as_string(path)
	var json: JSON = JSON.new()
	if text.is_empty() or json.parse(text) != OK:
		return {}
	var data: Variant = json.data
	return data if data is Dictionary else {}


static func _write_text(path: String, text: String) -> Error:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	var stored: bool = file.store_string(text)
	file.close()
	return OK if stored else ERR_FILE_CANT_WRITE


## 改名；目標已存在時先刪掉（不依賴各平台 rename 會不會覆蓋）。
static func _replace(from: String, to: String) -> Error:
	if FileAccess.file_exists(to):
		var remove_error: Error = DirAccess.remove_absolute(to)
		if remove_error != OK:
			return remove_error
	return DirAccess.rename_absolute(from, to)
