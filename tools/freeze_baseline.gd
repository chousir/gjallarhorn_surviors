extends SceneTree
## 產生凍結的資料快照 tests/fixtures/data_baseline/：data/ 的整份複製（不含翻譯表與說明檔），
## 加上 bot 的角色範本 tools/balance_profiles.json → tests/fixtures/balance_profiles.json（test_bot_run 用）。
## 平衡校正類的整合測試在快照上跑，使用者改 data/ 不會讓它們變紅。
## 什麼時候重新產生：改資料格式的工作包（先產生、確認數字不變再改平衡）與刻意重定基準的工作包。
## 用法：Godot --headless --path . --script res://tools/freeze_baseline.gd

const SOURCE: String = "res://data"
const TARGET: String = "res://tests/fixtures/data_baseline"
## 不複製的：翻譯表會被 Godot 匯入成第二份翻譯；說明檔只給人看。
const SKIP_DIRS: PackedStringArray = ["strings"]
const SKIP_FILES: PackedStringArray = ["README.md"]
const PROFILES_SOURCE: String = "res://tools/balance_profiles.json"
const PROFILES_TARGET: String = "res://tests/fixtures/balance_profiles.json"

var _done: bool = false


func _process(_delta: float) -> bool:
	if _done:
		return true
	_done = true
	_remove_tree(ProjectSettings.globalize_path(TARGET))
	var count: int = _copy_dir(SOURCE, TARGET)
	if DirAccess.copy_absolute(PROFILES_SOURCE, PROFILES_TARGET) == OK:
		count += 1
	else:
		push_error("[freeze_baseline] 複製失敗：%s" % PROFILES_SOURCE)
	print("[freeze_baseline] FINISHED 複製 %d 個檔到 %s" % [count, TARGET])
	quit(0 if count > 0 else 1)
	return true


func _copy_dir(from: String, to: String) -> int:
	DirAccess.make_dir_recursive_absolute(to)
	var count: int = 0
	for file: String in DirAccess.get_files_at(from):
		if file.get_extension() != "json" or SKIP_FILES.has(file):
			continue
		var error: Error = DirAccess.copy_absolute(from.path_join(file), to.path_join(file))
		if error != OK:
			push_error("[freeze_baseline] 複製失敗：%s（%d）" % [from.path_join(file), error])
			continue
		count += 1
	for dir: String in DirAccess.get_directories_at(from):
		if not SKIP_DIRS.has(dir):
			count += _copy_dir(from.path_join(dir), to.path_join(dir))
	return count


func _remove_tree(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	for dir: String in DirAccess.get_directories_at(path):
		_remove_tree(path.path_join(dir))
	for file: String in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(file))
	DirAccess.remove_absolute(path)
