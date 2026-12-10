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
## 企劃重編（D-27，M-01、M-02）刪掉的武器基底 → 刪除前的參數。帳號檔 3 → 4 用它退款；這時
## weapons.json 已經沒有這兩個基底，所以不能讀現行資料。這是歷史對照，不跟著資料改。
const RETIRED_GEAR_6L: Dictionary[String, Dictionary] = {
	"eq_war_spear": {"blocks_shield": true},
	"eq_rune_book": {"blocks_shield": true},
}
## 帳號檔 3 → 4 的退款價：刪除當時（2026-12-08）行商的賣價規則，連同戰備值的算法一起凍結
## （之後改戰備值或賣價不影響這次退款）。
## 單件戰備值 = (每階 × 階級 × 品質係數 + 每精煉 × 精煉) × 佔盾倍率；碎銀 = round(每點碎銀 × 戰備值)；
## 印記 = 品質的每階印記 × 階級。
const RETIRED_PRICE_6L: Dictionary = {
	"gs_per_tier": 10.0,
	"gs_per_refine": 2.0,
	"quality_gs_coefficients": [1.0, 1.25, 1.5, 2.0, 2.5],
	"blocks_shield_gs_multiplier": 2.0,
	"silver_per_gear_score": 2.0,
	"marks_per_tier_by_quality": [0, 1, 2, 4, 8],
}
## 礦石改成四階（M-25）時停用的礦石 → 停用當時的行商售價（碎銀）。帳號檔 5 → 6 照這個價退款；
## 這時 refine.json 已經沒有它，所以不能讀現行資料。這是歷史對照，不跟著資料改。
const RETIRED_ORES_6N: Dictionary[String, int] = {"ore_rune_steel": 250}
## 橘裝改成 3 槽（M-30）時的各品質插槽數。帳號檔 6 → 7 照這個補空插槽（只補不減）；歷史對照，不跟著資料改。
const CARD_SLOTS_6N: Array[int] = [0, 1, 1, 2, 3]
## 遷移步驟給玩家看的通知種類（SaveRepository.notices；翻譯表 UI_SAVE_NOTICE_<大寫>）。
## gear_retired 的 args：[件數, 碎銀, 印記, 退回的卡片張數]。
const NOTICE_GEAR_RETIRED: String = "gear_retired"
## ores_converted 的 args：[停用礦石的個數, 退還的碎銀]。帳號檔有任何礦石時才通知。
const NOTICE_ORES_CONVERTED: String = "ores_converted"
## privileges_reset 的 args：[重算後的傳頌點數]。帳號檔升過特權或領過成就時才通知。
const NOTICE_PRIVILEGES_RESET: String = "privileges_reset"
## 卡片 ID 與首殺成就 ID 都是「前綴 + 怪物 ID」（data/cards/、achievements.json）。
const CARD_ID_PREFIX: String = "card_"
const SLAY_ACHIEVEMENT_PREFIX: String = "ach_slay_"

## 遷移後的版本。
var current_version: int = 1
## 最近一次 migrate 的結果。
var last_result: Result = Result.OK
## 最近一次 migrate 的步驟留下的通知：{"kind": NOTICE_*, "args": [...]}（SaveRepository 補上檔名）。
var notices: Array[Dictionary] = []
var _steps: Dictionary[int, Callable] = {}


func _init(version: int) -> void:
	current_version = version


## 帳號檔或角色檔的遷移器。帳號檔：1 → 2 卡片依部位限制；2 → 3 怪物換血（D-25）的 ID；
## 3 → 4 刪除長矛、符文書並退款（D-27）；4 → 5 卡片部位改了（熔爐監工卡從護甲改到飾品，M-37），鑲錯的退回；
## 5 → 6 礦石改成四階，停用的符文鋼錠退款（M-25）；6 → 7 橘裝補成 3 槽（M-30）；
## 7 → 8 特權改兩階段，特權歸零、傳頌點數照新成就表重算（M-42）。
## 角色檔：1 → 2 天賦配置版本（talent_layout）。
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
		# 綁通知陣列，不要在 lambda 裡捕捉 migrator（步驟存在 migrator 裡，會變成循環參照而洩漏）。
		migrator.add_step(3, account_v3_to_v4.bind(migrator.notices))
		migrator.add_step(
			4,
			func(data: Dictionary) -> Dictionary:
				return account_v1_to_v2(data, GearCatalog.from_game_data())
		)
		migrator.add_step(5, account_v5_to_v6.bind(migrator.notices))
		migrator.add_step(6, account_v6_to_v7)
		migrator.add_step(7, account_v7_to_v8.bind(migrator.notices))
	elif kind == SaveSchema.KIND_CHARACTER:
		migrator.add_step(1, character_v1_to_v2)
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


## 帳號檔 3 → 4（D-27，M-01、M-02）：長矛、符文書從倉庫刪除，照刪除當時的賣價（RETIRED_PRICE_6L）
## 補碎銀與盟約印記，鑲在上面的卡片退回收藏。穿著它們的角色在進入時改穿初始武器
## （GearLoadout.repair_worn；角色檔另外遷移，這一步看不到）。有刪到東西時留一則通知。
static func account_v3_to_v4(data: Dictionary, notices: Array[Dictionary]) -> Dictionary:
	var kept: Array = []
	var removed: int = 0
	var silver: int = 0
	var marks: int = 0
	var cards: int = 0
	for entry: Variant in GearLoadout.storage(data):
		if not (entry is Dictionary and RETIRED_GEAR_6L.has(GearItem.base_id(entry))):
			kept.append(entry)
			continue
		var item: Dictionary = entry
		removed += 1
		silver += retired_gear_silver(item)
		marks += retired_gear_marks(item)
		for k: int in CardSockets.slots(item).size():
			if not CardSockets.remove(data, item, k).is_empty():
				cards += 1
	data[GearLoadout.KEY_STORAGE] = kept
	data[Trader.KEY_SILVER] = int(data.get(Trader.KEY_SILVER, 0)) + silver
	data[Trader.KEY_MARKS] = int(data.get(Trader.KEY_MARKS, 0)) + marks
	if removed > 0:
		notices.append({"kind": NOTICE_GEAR_RETIRED, "args": [removed, silver, marks, cards]})
	return data


## 帳號檔 5 → 6（M-25）：沼鐵礦、星隕鐵沿用 ID，改成粗鍛灰燼礦（T1）、深淵赤鐵礦（T2），個數不變；
## 停用的礦石（RETIRED_ORES_6N）照停用時的售價退碎銀並移除。帳號檔有任何礦石時留一則通知。
static func account_v5_to_v6(data: Dictionary, notices: Array[Dictionary]) -> Dictionary:
	var stock: Variant = data.get(Trader.KEY_ORES)
	if not stock is Dictionary or (stock as Dictionary).is_empty():
		return data
	var ores: Dictionary = stock
	var retired: int = 0
	var silver: int = 0
	for ore_id: String in RETIRED_ORES_6N:
		var count: int = maxi(0, int(ores.get(ore_id, 0)))
		retired += count
		silver += count * RETIRED_ORES_6N[ore_id]
		ores.erase(ore_id)
	data[Trader.KEY_SILVER] = int(data.get(Trader.KEY_SILVER, 0)) + silver
	notices.append({"kind": NOTICE_ORES_CONVERTED, "args": [retired, silver]})
	return data


## 帳號檔 6 → 7（M-30）：倉庫裡插槽比 CARD_SLOTS_6N 少的裝備補上空插槽（橘裝 2 → 3）；已鑲的卡不動。
static func account_v6_to_v7(data: Dictionary) -> Dictionary:
	for entry: Variant in GearLoadout.storage(data):
		if not entry is Dictionary:
			continue
		var item: Dictionary = entry
		var quality: int = GearItem.quality(item)
		if quality < 0 or quality >= CARD_SLOTS_6N.size():
			continue
		if not item.get(GearItem.KEY_CARDS) is Array:
			item[GearItem.KEY_CARDS] = []
		var sockets: Array = item[GearItem.KEY_CARDS]
		while sockets.size() < CARD_SLOTS_6N[quality]:
			sockets.append("")
	return data


## 帳號檔 7 → 8（M-42）：特權改成兩階段、成就表換成階段一的表。升過的特權全部歸零（回到初始）；
## 已領清單重建成「新表裡已達成的」，傳頌點數 = 這些成就的點數合計（不是加上去：舊的點數已經花在特權上或還留著，
## 一律以新表為準）。Job 等級的成就只看帳號紀錄；舊存檔沒有紀錄時，進主城的 Achievements.sync 補回後變成可以領取。
## table 是 null 時讀 GameData 的成就表。
static func account_v7_to_v8(
	data: Dictionary, notices: Array[Dictionary], table: Achievements = null
) -> Dictionary:
	if table == null:
		table = Achievements.from_game_data()
	var levels: Variant = data.get(PrivilegeShop.KEY_LEVELS, {})
	var claimed: Variant = data.get(Achievements.KEY_CLAIMED, {})
	var touched: bool = (
		(levels is Dictionary and not (levels as Dictionary).is_empty())
		or (claimed is Dictionary and not (claimed as Dictionary).is_empty())
		or int(data.get(PrivilegeShop.KEY_SAGA, 0)) > 0
	)
	data[PrivilegeShop.KEY_LEVELS] = {}
	var rebuilt: Dictionary = {}
	var saga: int = 0
	for i: int in table.size():
		if table.progress(data, i) >= table.goal_of(i):
			rebuilt[table.id_of(i)] = 1
			saga += table.points_of(i)
	data[Achievements.KEY_CLAIMED] = rebuilt
	data[PrivilegeShop.KEY_SAGA] = saga
	if touched:
		notices.append({"kind": NOTICE_PRIVILEGES_RESET, "args": [saga]})
	return data


## 已刪除的武器（RETIRED_GEAR_6L）的單件戰備值，照刪除當時的算法。
static func retired_gear_score(item: Dictionary) -> float:
	var coefficients: Array = RETIRED_PRICE_6L["quality_gs_coefficients"]
	var quality: int = GearItem.quality(item)
	var coefficient: float = (
		float(coefficients[quality]) if quality >= 0 and quality < coefficients.size() else 1.0
	)
	var retired: Dictionary = RETIRED_GEAR_6L.get(GearItem.base_id(item), {})
	var multiplier: float = (
		float(RETIRED_PRICE_6L["blocks_shield_gs_multiplier"])
		if bool(retired.get("blocks_shield", false))
		else 1.0
	)
	return (
		(
			float(RETIRED_PRICE_6L["gs_per_tier"]) * float(GearItem.tier(item)) * coefficient
			+ float(RETIRED_PRICE_6L["gs_per_refine"]) * float(GearItem.refine(item))
		)
		* multiplier
	)


static func retired_gear_silver(item: Dictionary) -> int:
	return roundi(float(RETIRED_PRICE_6L["silver_per_gear_score"]) * retired_gear_score(item))


static func retired_gear_marks(item: Dictionary) -> int:
	var table: Array = RETIRED_PRICE_6L["marks_per_tier_by_quality"]
	var quality: int = GearItem.quality(item)
	var per_tier: int = int(table[quality]) if quality >= 0 and quality < table.size() else 0
	return per_tier * maxi(0, GearItem.tier(item))


## 角色檔 1 → 2：新增天賦配置版本 talent_layout。舊檔一律記 0（比任何現行版本都舊），
## 讀檔時 SaveRepository 發現版本不符就重置天賦、退回點數並通知。
static func character_v1_to_v2(data: Dictionary) -> Dictionary:
	data[SaveSchema.KEY_TALENT_LAYOUT] = 0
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
	notices.clear()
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
