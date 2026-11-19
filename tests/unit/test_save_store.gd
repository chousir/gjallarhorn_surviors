extends GutTest
## SaveStore（WP4.1；04-architecture.md 第 10 節）：原子寫入、備份輪替、主檔損毀時從備份還原、
## 寫到一半當掉留下的 .tmp、存檔清單與刪除。每個測試用 user://test_saves/ 底下的獨立目錄。

const ROOT: String = "user://test_saves/store"
const FILE: String = "account.json"

var store: SaveStore


func before_each() -> void:
	SaveStore.remove_tree(ROOT)
	store = SaveStore.new(ROOT)


func after_all() -> void:
	SaveStore.remove_tree(ROOT)


func _path(suffix: String = "") -> String:
	return store.path_of(FILE) + suffix


func _write_raw(path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _read_raw(path: String) -> Dictionary:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return data if data is Dictionary else {}


func test_round_trip() -> void:
	assert_eq(store.write_json(FILE, {"version": 1, "silver": 12}), OK, "寫入成功")
	var result: SaveStore.ReadResult = store.read_json(FILE)
	assert_eq(result.status, SaveStore.Status.OK, "讀取狀態 OK")
	assert_eq(int(result.data["silver"]), 12, "讀回寫入的值")
	assert_false(FileAccess.file_exists(_path(SaveStore.TMP_SUFFIX)), "寫完不留 .tmp")
	assert_false(FileAccess.file_exists(_path(SaveStore.BAK_SUFFIX)), "第一次寫入沒有舊檔可備份")


func test_second_write_keeps_previous_as_backup() -> void:
	store.write_json(FILE, {"version": 1, "silver": 1})
	store.write_json(FILE, {"version": 1, "silver": 2})
	store.write_json(FILE, {"version": 1, "silver": 3})
	assert_eq(int(_read_raw(_path())["silver"]), 3, "正式檔是最新的")
	assert_eq(int(_read_raw(_path(SaveStore.BAK_SUFFIX))["silver"]), 2, ".bak 是上一次的")


func test_missing_file() -> void:
	var result: SaveStore.ReadResult = store.read_json(FILE)
	assert_eq(result.status, SaveStore.Status.MISSING, "沒有任何檔案時是 MISSING")
	assert_true(result.data.is_empty(), "沒有資料")


func test_corrupt_main_restores_from_backup() -> void:
	store.write_json(FILE, {"version": 1, "silver": 1})
	store.write_json(FILE, {"version": 1, "silver": 2})
	_write_raw(_path(), '{"version": 1, "silver": ')
	var result: SaveStore.ReadResult = store.read_json(FILE)
	assert_eq(result.status, SaveStore.Status.RESTORED, "主檔損毀時改用備份")
	assert_eq(int(result.data["silver"]), 1, "讀到備份的內容")
	assert_eq(int(_read_raw(_path())["silver"]), 1, "備份已複製回正式檔")
	assert_true(FileAccess.file_exists(_path(SaveStore.CORRUPT_SUFFIX)), "壞掉的主檔改名保留")
	assert_eq(int(_read_raw(_path(SaveStore.BAK_SUFFIX))["silver"]), 1, "備份本身留著")
	assert_eq(store.read_json(FILE).status, SaveStore.Status.OK, "還原後再讀是 OK")


func test_missing_main_restores_from_backup() -> void:
	store.write_json(FILE, {"version": 1, "silver": 1})
	store.write_json(FILE, {"version": 1, "silver": 2})
	DirAccess.remove_absolute(_path())
	var result: SaveStore.ReadResult = store.read_json(FILE)
	assert_eq(result.status, SaveStore.Status.RESTORED, "主檔不見時改用備份")
	assert_eq(int(result.data["silver"]), 1, "讀到備份的內容")
	assert_true(FileAccess.file_exists(_path()), "正式檔已補回")


func test_validator_rejection_falls_back_to_backup() -> void:
	store.write_json(FILE, {"version": 1, "silver": 1})
	store.write_json(FILE, {"silver": 2})
	var has_version: Callable = func(data: Dictionary) -> bool: return data.has("version")
	var result: SaveStore.ReadResult = store.read_json(FILE, has_version)
	assert_eq(result.status, SaveStore.Status.RESTORED, "檢查不過的主檔也改用備份")
	assert_eq(int(result.data["silver"]), 1, "讀到備份的內容")


func test_both_corrupt() -> void:
	_write_raw(_path(), "not json")
	_write_raw(_path(SaveStore.BAK_SUFFIX), "[1, 2, 3]")
	var result: SaveStore.ReadResult = store.read_json(FILE)
	assert_eq(result.status, SaveStore.Status.CORRUPT, "主檔與備份都壞是 CORRUPT")
	assert_true(result.data.is_empty(), "沒有資料")
	assert_false(FileAccess.file_exists(_path()), "壞掉的主檔移開，不會被下一次寫入當成備份")
	assert_true(FileAccess.file_exists(_path(SaveStore.CORRUPT_SUFFIX)), "壞掉的主檔改名保留")


func test_valid_tmp_completes_interrupted_write() -> void:
	store.write_json(FILE, {"version": 1, "silver": 1})
	# 模擬：.tmp 已寫好並確認，還沒輪替就當掉。
	_write_raw(_path(SaveStore.TMP_SUFFIX), JSON.stringify({"version": 1, "silver": 2}))
	var result: SaveStore.ReadResult = store.read_json(FILE)
	assert_eq(result.status, SaveStore.Status.OK, "把上次沒做完的寫入做完")
	assert_eq(int(result.data["silver"]), 2, "讀到較新的 .tmp")
	assert_eq(int(_read_raw(_path(SaveStore.BAK_SUFFIX))["silver"]), 1, "原本的正式檔成為備份")
	assert_false(FileAccess.file_exists(_path(SaveStore.TMP_SUFFIX)), ".tmp 已改名為正式檔")


func test_valid_tmp_after_main_rotated() -> void:
	store.write_json(FILE, {"version": 1, "silver": 1})
	store.write_json(FILE, {"version": 1, "silver": 2})
	# 模擬：舊檔已改名為 .bak，.tmp 還沒改名為正式檔就當掉。
	DirAccess.remove_absolute(_path(SaveStore.BAK_SUFFIX))
	DirAccess.rename_absolute(_path(), _path(SaveStore.BAK_SUFFIX))
	_write_raw(_path(SaveStore.TMP_SUFFIX), JSON.stringify({"version": 1, "silver": 3}))
	var result: SaveStore.ReadResult = store.read_json(FILE)
	assert_eq(result.status, SaveStore.Status.OK, "沒有遺失")
	assert_eq(int(result.data["silver"]), 3, "讀到最新的 .tmp")
	assert_eq(int(_read_raw(_path(SaveStore.BAK_SUFFIX))["silver"]), 2, "備份不變")


func test_half_written_tmp_is_discarded() -> void:
	store.write_json(FILE, {"version": 1, "silver": 1})
	_write_raw(_path(SaveStore.TMP_SUFFIX), '{"version": 1, "sil')
	var result: SaveStore.ReadResult = store.read_json(FILE)
	assert_eq(result.status, SaveStore.Status.OK, "正式檔照常可用")
	assert_eq(int(result.data["silver"]), 1, "讀到正式檔")
	assert_false(FileAccess.file_exists(_path(SaveStore.TMP_SUFFIX)), "寫到一半的 .tmp 丟掉")


func test_list_and_delete() -> void:
	store.write_json("characters/b.json", {"version": 1})
	store.write_json("characters/a.json", {"version": 1})
	store.write_json("characters/c.json", {"version": 1})
	store.write_json("characters/c.json", {"version": 1})
	DirAccess.remove_absolute(store.path_of("characters/c.json"))
	assert_eq(store.list_names("characters"), PackedStringArray(["a", "b", "c"]), "只剩備份的也列出")
	store.delete("characters/c.json")
	assert_eq(store.list_names("characters"), PackedStringArray(["a", "b"]), "刪除時連備份一起刪")
	assert_eq(store.list_names("nothing"), PackedStringArray(), "目錄不存在時是空的")
