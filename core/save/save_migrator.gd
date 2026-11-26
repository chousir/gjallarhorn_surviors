class_name SaveMigrator
extends RefCounted
## 存檔的版本遷移（04-architecture.md 第 10 節）：讀檔時從檔案的版本一步一步套用到目前版本。
## 每一步是「版本 n 的資料 → 版本 n + 1 的資料」的函式；版本欄位由遷移器自己改，步驟不必管。
## 新增步驟的方式：在 for_kind 對應的分支 add_step(n, 函式)，同時把 SaveSchema 的版本常數改成 n + 1。

enum Result { OK, MISSING_VERSION, TOO_NEW, MISSING_STEP }

## 遷移後的版本。
var current_version: int = 1
## 最近一次 migrate 的結果。
var last_result: Result = Result.OK
var _steps: Dictionary[int, Callable] = {}


func _init(version: int) -> void:
	current_version = version


## 帳號檔或角色檔的遷移器。帳號檔：1 → 2 卡片依部位限制。角色檔還是第 1 版。
## 用到資料的步驟在執行時才讀 GameData（autoload 順序 GameData 在 SaveManager 之前）。
static func for_kind(kind: String) -> SaveMigrator:
	var migrator: SaveMigrator = SaveMigrator.new(SaveSchema.current_version(kind))
	if kind == SaveSchema.KIND_ACCOUNT:
		migrator.add_step(
			1,
			func(data: Dictionary) -> Dictionary:
				return account_v1_to_v2(data, GearCatalog.from_game_data())
		)
	return migrator


## 帳號檔 1 → 2：鑲在不允許部位的卡退回收藏（CardSockets.return_misplaced）。
static func account_v1_to_v2(data: Dictionary, catalog: GearCatalog) -> Dictionary:
	CardSockets.return_misplaced(data, catalog)
	return data


## 登記從 from_version 升到 from_version + 1 的步驟。step 收一份資料（可以直接改），回傳新資料。
func add_step(from_version: int, step: Callable) -> void:
	_steps[from_version] = step


## 套用遷移，回傳新的資料（不改傳進來的那一份）。失敗時回傳空字典，原因在 last_result。
func migrate(data: Dictionary) -> Dictionary:
	var version: int = SaveSchema.version_of(data)
	if version < 1:
		last_result = Result.MISSING_VERSION
		return {}
	if version > current_version:
		last_result = Result.TOO_NEW
		return {}
	var result: Dictionary = data.duplicate(true)
	while version < current_version:
		if not _steps.has(version):
			last_result = Result.MISSING_STEP
			return {}
		result = _steps[version].call(result)
		version += 1
		result[SaveSchema.VERSION_KEY] = version
	last_result = Result.OK
	return result


## 這份資料需不需要遷移（版本比目前舊）。
func needs_migration(data: Dictionary) -> bool:
	var version: int = SaveSchema.version_of(data)
	return version >= 1 and version < current_version
