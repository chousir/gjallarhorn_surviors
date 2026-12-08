class_name SaveMigrator
extends RefCounted
## 存檔的版本遷移（04-architecture.md 第 10 節）：讀檔時從檔案的版本一步一步套用到目前版本。
## 每一步是「版本 n 的資料 → 版本 n + 1 的資料」的函式；版本欄位由遷移器自己改，步驟不必管。
## 新增步驟的方式：在 for_kind 對應的分支 add_step(n, 函式)，同時把 SaveSchema 的版本常數改成 n + 1。

enum Result { OK, MISSING_VERSION, TOO_NEW, MISSING_STEP }

## 地圖 1～2 怪物換血（D-25）的舊怪物 ID → 新 ID（`phase-06j-roster-lore.md` 第 3 節的前身；多對一）。
## 帳號檔 2 → 3 用它改卡片、紀錄與首殺成就的 ID。這是歷史對照，不跟著資料改。
const ROSTER_6J: Dictionary[String, String] = {
	"mob_boar": "mob_draugr",
	"mob_twig": "mob_draugr",
	"mob_toad": "mob_mud_crawler",
	"mob_draugr_archer": "mob_ember_thrower",
	"mob_ash_wolf": "mob_cinder_hound",
	"mob_troll_whelp": "mob_charwood_walker",
	"mini_boar_king": "mini_pyre_ravager",
	"mini_draugr_captain": "mini_fog_stalker",
	"mini_twin_troll": "mini_ash_colossus",
	"mini_raven_witch": "mini_ember_priest",
	"boss_frostmane": "boss_esk",
	"mob_bat": "mob_dvergr_miner",
	"mob_shade_draugr": "mob_dvergr_miner",
	"mob_rock_beetle": "mob_slag_beetle",
	"mob_slag": "mob_keg_puppet",
	"mob_dvergr_bolter": "mob_chain_catcher",
	"mob_vein_worm": "mob_magma_spitter",
	"mob_rust_golem": "mob_scrap_guard",
	"mini_great_worm": "mini_mad_sapper",
	"mini_rune_golem": "mini_magma_drill",
	"mini_fallen_smith": "mini_cartmaster",
	"boss_fafnir_shade": "boss_dvalinn_shade",
}
## 卡片 ID 與首殺成就 ID 都是「前綴 + 怪物 ID」（data/cards/、achievements.json）。
const CARD_ID_PREFIX: String = "card_"
const SLAY_ACHIEVEMENT_PREFIX: String = "ach_slay_"

## 遷移後的版本。
var current_version: int = 1
## 最近一次 migrate 的結果。
var last_result: Result = Result.OK
var _steps: Dictionary[int, Callable] = {}


func _init(version: int) -> void:
	current_version = version


## 帳號檔或角色檔的遷移器。帳號檔：1 → 2 卡片依部位限制；2 → 3 怪物換血（D-25）的 ID。
## 角色檔還是第 1 版。
## 用到資料的步驟在執行時才讀 GameData（autoload 順序 GameData 在 SaveManager 之前）。
static func for_kind(kind: String) -> SaveMigrator:
	var migrator: SaveMigrator = SaveMigrator.new(SaveSchema.current_version(kind))
	if kind == SaveSchema.KIND_ACCOUNT:
		migrator.add_step(
			1,
			func(data: Dictionary) -> Dictionary:
				return account_v1_to_v2(data, GearCatalog.from_game_data())
		)
		migrator.add_step(
			2,
			func(data: Dictionary) -> Dictionary:
				return account_v2_to_v3(data, GearCatalog.from_game_data())
		)
	return migrator


## 帳號檔 1 → 2：鑲在不允許部位的卡退回收藏（CardSockets.return_misplaced）。
static func account_v1_to_v2(data: Dictionary, catalog: GearCatalog) -> Dictionary:
	CardSockets.return_misplaced(data, catalog)
	return data


## 帳號檔 2 → 3：怪物換血（D-25，ROSTER_6J）。
## - 卡片收藏改 ID、張數相加；鑲在裝備上的卡改 ID，再把鑲錯部位的退回收藏（新卡的部位可能和舊卡不同）。
## - records 的 card:、slain: 改 ID：卡片種類是「收集過」取較大值，首殺次數相加。
## - 已領的 ach_slay_* 改 ID（新舊都領過時只留一筆，點數不退）。
static func account_v2_to_v3(data: Dictionary, catalog: GearCatalog) -> Dictionary:
	var cards: Variant = data.get(CardSockets.KEY_COLLECTION)
	if cards is Dictionary:
		data[CardSockets.KEY_COLLECTION] = _rename_keys(cards, _renamed_card, true)
	for entry: Variant in GearLoadout.storage(data):
		if entry is Dictionary and (entry as Dictionary).get(GearItem.KEY_CARDS) is Array:
			var sockets: Array = (entry as Dictionary)[GearItem.KEY_CARDS]
			for k: int in sockets.size():
				sockets[k] = _renamed_card(str(sockets[k]))
	var records: Variant = data.get(Achievements.KEY_RECORDS)
	if records is Dictionary:
		var result: Dictionary = {}
		for key: Variant in records:
			var renamed: String = _renamed_record(str(key))
			var value: int = int(records[key])
			if not result.has(renamed):
				result[renamed] = value
			elif renamed.begins_with(Achievements.CARD_PREFIX):
				result[renamed] = maxi(int(result[renamed]), value)
			else:
				result[renamed] = int(result[renamed]) + value
		data[Achievements.KEY_RECORDS] = result
	var claimed: Variant = data.get(Achievements.KEY_CLAIMED)
	if claimed is Dictionary:
		data[Achievements.KEY_CLAIMED] = _rename_keys(claimed, _renamed_achievement, false)
	CardSockets.return_misplaced(data, catalog)
	return data


## 字典的鍵改名；撞名時 add 為 true 就相加，否則取較大值。
static func _rename_keys(source: Dictionary, rename: Callable, add: bool) -> Dictionary:
	var result: Dictionary = {}
	for key: Variant in source:
		var renamed: String = rename.call(str(key))
		var value: int = int(source[key])
		if not result.has(renamed):
			result[renamed] = value
		elif add:
			result[renamed] = int(result[renamed]) + value
		else:
			result[renamed] = maxi(int(result[renamed]), value)
	return result


static func _renamed_card(card_id: String) -> String:
	return _renamed_with_prefix(card_id, CARD_ID_PREFIX)


static func _renamed_achievement(achievement_id: String) -> String:
	return _renamed_with_prefix(achievement_id, SLAY_ACHIEVEMENT_PREFIX)


static func _renamed_record(key: String) -> String:
	for prefix: String in [Achievements.CARD_PREFIX, Achievements.SLAIN_PREFIX]:
		if key.begins_with(prefix):
			var rest: String = key.substr(prefix.length())
			if prefix == Achievements.CARD_PREFIX:
				return prefix + _renamed_card(rest)
			return prefix + str(ROSTER_6J.get(rest, rest))
	return key


static func _renamed_with_prefix(id: String, prefix: String) -> String:
	if not id.begins_with(prefix):
		return id
	var monster_id: String = id.substr(prefix.length())
	return prefix + str(ROSTER_6J.get(monster_id, monster_id))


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
