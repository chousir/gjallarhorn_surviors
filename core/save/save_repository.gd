class_name SaveRepository
extends RefCounted
## 帳號與角色的存檔（04-architecture.md 第 10 節；S1.1-04～05、SX-01）。不依賴場景樹，測試可以直接建立。
##
## 目錄：<root>/account.json（跨角色共用）、<root>/characters/<角色 ID>.json（每個角色一個）。
## 讀檔流程：SaveStore 讀檔（必要時從備份還原）→ SaveMigrator 遷移到目前版本 → SaveSchema 整理欄位。
## 遷移過的檔案立刻寫回（舊版本留在 .bak）。
## 給玩家看的提示（從備份還原、讀不到、版本太新）放在 notices，由介面決定怎麼顯示。

const ACCOUNT_FILE: String = "account.json"
const CHARACTERS_DIR: String = "characters"

## notices 的種類（翻譯表的 ID 是 UI_SAVE_NOTICE_<種類的大寫>，%s 填檔案）。
const NOTICE_RESTORED: String = "restored"
const NOTICE_UNREADABLE: String = "unreadable"
const NOTICE_TOO_NEW: String = "too_new"
const NOTICE_WRITE_FAILED: String = "write_failed"

var store: SaveStore
## 目前的帳號資料（load_account 之後才有內容）。
var account: Dictionary = {}
## 帳號檔版本比遊戲新（或讀不懂）時為 true：此時不寫帳號檔，避免蓋掉玩家的資料。
var account_locked: bool = false
## 給玩家看的提示：{"kind": NOTICE_*, "file": 相對路徑}。介面顯示完自己清掉。
var notices: Array[Dictionary] = []
## 角色數上限（SX-01）。
var max_characters: int = 10

var _settings_defaults: Dictionary = {}
var _migrators: Dictionary[String, SaveMigrator] = {}


## config 是 balance.json 的 save 區段（max_characters、default_settings）。
func _init(root: String, config: Dictionary) -> void:
	store = SaveStore.new(root)
	max_characters = int(config.get("max_characters", max_characters))
	_settings_defaults = config.get("default_settings", {})
	for kind: String in [SaveSchema.KIND_ACCOUNT, SaveSchema.KIND_CHARACTER]:
		_migrators[kind] = SaveMigrator.for_kind(kind)


## 換掉某一種檔案的遷移器（測試用）。
func set_migrator(kind: String, migrator: SaveMigrator) -> void:
	_migrators[kind] = migrator


## 讀帳號檔；沒有就建立新帳號並寫檔。讀不到（檔案與備份都壞）時也用新帳號，壞檔留在 .corrupt。
func load_account() -> Dictionary:
	account_locked = false
	var data: Dictionary = _read(ACCOUNT_FILE, SaveSchema.KIND_ACCOUNT)
	if data.is_empty():
		account = SaveSchema.new_account(_settings_defaults)
		if not account_locked:
			save_account()
		return account
	account = SaveSchema.normalize_account(data, _settings_defaults)
	return account


func save_account() -> bool:
	if account_locked or account.is_empty():
		return false
	return _write(ACCOUNT_FILE, account)


## 選角畫面的角色清單：依帳號的 character_order，不在順序裡的（例如帳號檔重建過）依建立時間接在後面。
## 讀不到的角色不列出（已記在 notices）。
func list_characters() -> Array[Dictionary]:
	var loaded: Dictionary[String, Dictionary] = {}
	for id: String in store.list_names(CHARACTERS_DIR):
		var data: Dictionary = load_character(id)
		if not data.is_empty():
			loaded[id] = data
	var result: Array[Dictionary] = []
	for id: Variant in account.get("character_order", []):
		if loaded.has(str(id)):
			result.append(loaded[str(id)])
			loaded.erase(str(id))
	var rest: Array[Dictionary] = []
	rest.assign(loaded.values())
	rest.sort_custom(_created_before)
	result.append_array(rest)
	return result


## 角色檔的數量（含只剩備份的），建立角色時用來檢查上限。
func character_count() -> int:
	return store.list_names(CHARACTERS_DIR).size()


## 建立角色並寫檔；已達上限或寫檔失敗時回傳空字典。profile 見 SaveSchema.new_character。
func create_character(profile: Dictionary) -> Dictionary:
	if character_count() >= max_characters:
		return {}
	var id: String = SaveSchema.new_uuid()
	var data: Dictionary = SaveSchema.new_character(
		id, profile, int(Time.get_unix_time_from_system())
	)
	if not save_character(data):
		return {}
	var order: Array = account.get("character_order", [])
	order.append(id)
	account["character_order"] = order
	save_account()
	return data


## 讀一個角色；找不到或讀不到時回傳空字典。
func load_character(id: String) -> Dictionary:
	var data: Dictionary = _read(_character_file(id), SaveSchema.KIND_CHARACTER)
	if data.is_empty():
		return {}
	return SaveSchema.normalize_character(data)


func save_character(data: Dictionary) -> bool:
	var id: String = str(data.get("id", ""))
	if not SaveSchema.is_valid(data, SaveSchema.KIND_CHARACTER):
		return false
	return _write(_character_file(id), data)


## 刪除角色的所有檔案，並從選角順序與「上次的角色」移除；它的初始裝備從倉庫移除（WP5.3）。
func delete_character(id: String) -> void:
	store.delete(_character_file(id))
	GearLoadout.purge_owned(account, id)
	var order: Array = account.get("character_order", [])
	order.erase(id)
	account["character_order"] = order
	if str(account.get("last_character_id", "")) == id:
		account["last_character_id"] = ""
	save_account()


func _character_file(id: String) -> String:
	return CHARACTERS_DIR.path_join(id + SaveStore.JSON_SUFFIX)


## 讀檔 + 遷移；失敗時回傳空字典並記下提示。
func _read(relative: String, kind: String) -> Dictionary:
	var validator: Callable = SaveSchema.is_valid.bind(kind)
	var result: SaveStore.ReadResult = store.read_json(relative, validator)
	match result.status:
		SaveStore.Status.MISSING:
			return {}
		SaveStore.Status.CORRUPT:
			_notice(NOTICE_UNREADABLE, relative)
			return {}
		SaveStore.Status.RESTORED:
			_notice(NOTICE_RESTORED, relative)
	var migrator: SaveMigrator = _migrators[kind]
	var needs_write: bool = migrator.needs_migration(result.data)
	var data: Dictionary = migrator.migrate(result.data)
	if data.is_empty():
		_notice(
			(
				NOTICE_TOO_NEW
				if migrator.last_result == SaveMigrator.Result.TOO_NEW
				else NOTICE_UNREADABLE
			),
			relative
		)
		if kind == SaveSchema.KIND_ACCOUNT:
			account_locked = true
		return {}
	if needs_write:
		_write(relative, data)
	return data


func _write(relative: String, data: Dictionary) -> bool:
	if store.write_json(relative, data) == OK:
		return true
	_notice(NOTICE_WRITE_FAILED, relative)
	return false


func _notice(kind: String, relative: String) -> void:
	notices.append({"kind": kind, "file": relative})


static func _created_before(a: Dictionary, b: Dictionary) -> bool:
	var a_time: int = int(a.get("created_at", 0))
	var b_time: int = int(b.get("created_at", 0))
	if a_time != b_time:
		return a_time < b_time
	return str(a.get("id", "")) < str(b.get("id", ""))
