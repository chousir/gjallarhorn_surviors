class_name Smith
extends RefCounted
## 符文鐵匠（S1.9-06、SX-11、S1.10-05）：可精煉的清單、成功率、費用、精煉的結果。
## 不依賴場景樹；帳號檔與角色檔由呼叫端傳入，存檔也由呼叫端負責（精煉後要存帳號檔與角色檔）。
##
## - 分頁（S1.10-05）：武器、防具（武器以外的部位，含飾品）、全部。
## - 列出的裝備 = 這個角色看得到的、不是初始裝備的（初始裝備不可精煉）。別的角色穿著中的照樣列出但鎖定
##   （碎掉時要改那個角色的檔案）；已到上限的也鎖定。
## - 上限（M-25）：一開始是 平衡區段 refine.base_max_refine（+6）；帳號通關 refine.unlock_max_refine_map
##   之後放寬到 gear.max_refine（+10）。超過上限的舊裝備照樣保留，只是不能再精煉。
## - 精煉到 n 級：成功率、礦石（Trader.ore_for_refine(n) 那一種）的個數、碎銀都看 平衡區段 refine
##   （03-formulas.md 第 17 節）。先扣礦石與碎銀，再擲成功率（成功失敗都要付）。
## - 成功：精煉等級 +1。失敗（只有成功率 < 100% 的 +7 起會失敗）：裝備從倉庫永久消失，鑲在上面的卡片
##   先卸下退回收藏（S1.9-06）。這個角色穿著時那一欄空出來；如果是武器（武器欄不能空），改穿這個角色的
##   初始武器。
## - 不能精煉時（DENY_*）什麼都不改，也不擲亂數。

const CATEGORY_WEAPON: String = "weapon"
const CATEGORY_ARMOR: String = "armor"
const CATEGORY_ALL: String = ""
## 分頁的順序（S1.10-05：武器、防具、全部）。
const TABS: PackedStringArray = [CATEGORY_WEAPON, CATEGORY_ARMOR, CATEGORY_ALL]

## 鎖定的原因；不是 LOCK_NONE 時，翻譯表的說明是 UI_SMITH_LOCK_<大寫>。
const LOCK_NONE: String = ""
const LOCK_WORN_BY_OTHER: String = "worn_by_other"
const LOCK_MAX: String = "max"

## 精煉的檢查結果；不是 OK 時，翻譯表的說明是 UI_SMITH_DENY_<大寫>。
const OK: String = ""
const DENY_MISSING: String = "missing"
const DENY_STARTER: String = "starter"
const DENY_LOCKED: String = "locked"
const DENY_MAX: String = "max"
const DENY_NO_ORE_TYPE: String = "no_ore_type"
const DENY_ORE: String = "ore"
const DENY_SILVER: String = "silver"

## refine() 回傳的鍵。
const KEY_REASON: String = "reason"
const KEY_SUCCESS: String = "success"
const KEY_DESTROYED: String = "destroyed"
## 精煉後（成功）或碎掉前（失敗）的等級。
const KEY_LEVEL: String = "level"
## 失敗時從裝備卸下、退回收藏的卡片 ID（依插槽順序）。
const KEY_RETURNED_CARDS: String = "returned_cards"
## 失敗時這個角色空出來的裝備欄（沒穿著時是空字串）。
const KEY_UNEQUIPPED: String = "unequipped"
## 碎掉的是穿著中的武器時，改穿的初始武器 uid（沒有時是 0）。
const KEY_REEQUIPPED: String = "reequipped"
## 碎掉的裝備（失敗時才有；已不在倉庫，給介面顯示名稱用）。
const KEY_ITEM: String = "item"

var catalog: GearCatalog
var trader: Trader
## 平衡區段 refine 區段。
var config: Dictionary = {}


func _init(gear_catalog: GearCatalog, refine_config: Dictionary, ore_trader: Trader) -> void:
	catalog = gear_catalog
	config = refine_config
	trader = ore_trader


static func from_game_data(gear_catalog: GearCatalog = null, ore_trader: Trader = null) -> Smith:
	var gear: GearCatalog = gear_catalog if gear_catalog != null else GearCatalog.from_game_data()
	return Smith.new(
		gear,
		GameData.get_balance_section("refine"),
		ore_trader if ore_trader != null else Trader.from_game_data(gear)
	)


## 精煉等級的最高值（平衡區段 gear.max_refine；上限全部放寬時）。
func top_level() -> int:
	return int(catalog.config.get("max_refine", 0))


## 這個帳號現在能精煉到的上限（見檔頭）。
func max_level(account: Dictionary) -> int:
	return top_level() if is_unlocked(account) else base_level()


## 一開始的上限（不超過 top_level）。
func base_level() -> int:
	return mini(int(config.get("base_max_refine", top_level())), top_level())


## 帳號是否已通關放寬上限的地圖。
func is_unlocked(account: Dictionary) -> bool:
	var cleared: Variant = account.get(Achievements.KEY_CLEARED, [])
	var map_id: String = str(config.get("unlock_max_refine_map", ""))
	return not map_id.is_empty() and cleared is Array and (cleared as Array).has(map_id)


# ---- 清單 ----


## 裝備屬於哪一個分頁：武器或防具。
func category_of(item: Dictionary) -> String:
	return (
		CATEGORY_WEAPON
		if catalog.slot_of(GearItem.base_id(item)) == GearSlots.WEAPON
		else CATEGORY_ARMOR
	)


## 分頁裡列出的裝備：這個角色看得到、不是初始裝備的（含鎖定的），依部位的順序，同部位依戰備值由高到低。
func items(
	account: Dictionary, character: Dictionary, category: String = CATEGORY_ALL
) -> Array[Dictionary]:
	var character_id: String = str(character.get(GearLoadout.KEY_CHARACTER_ID, ""))
	var listed: Array[Dictionary] = []
	for entry: Variant in GearLoadout.storage(account):
		if not entry is Dictionary:
			continue
		var item: Dictionary = entry
		if GearItem.is_starter(item) or not GearLoadout.visible_to(item, character_id):
			continue
		if category != CATEGORY_ALL and category_of(item) != category:
			continue
		listed.append(item)
	var result: Array[Dictionary] = []
	for slot_type: String in GearSlots.SLOT_TYPES:
		result.append_array(
			GearBag.sorted(
				GearBag.filter(listed, slot_type, catalog), GearBag.SORT_GEAR_SCORE, catalog
			)
		)
	return result


## 這件裝備為什麼不能選（LOCK_NONE = 可以精煉，費用另外檢查）。worn_by_others：別的角色穿著中的 uid（鍵）。
func lock_reason(item: Dictionary, account: Dictionary, worn_by_others: Dictionary = {}) -> String:
	if worn_by_others.has(int(item.get(GearItem.KEY_UID, 0))):
		return LOCK_WORN_BY_OTHER
	if GearItem.refine(item) >= max_level(account):
		return LOCK_MAX
	return LOCK_NONE


# ---- 成功率與費用 ----


func target_level(item: Dictionary) -> int:
	return GearItem.refine(item) + 1


## 精煉到下一級的成功率（0～1）。
func success_rate(item: Dictionary) -> float:
	return rate_for(target_level(item))


func rate_for(level: int) -> float:
	if level > top_level():
		return 0.0
	return Formulas.refine_success_rate(level, config.get("success_rates", []))


## 失敗會不會碎掉（= 有可能失敗；M-29：+7 起）。
func can_fail(item: Dictionary) -> bool:
	return success_rate(item) < 1.0


## 一定成功的最高等級：從 +1 起連續成功率 100% 的最後一級（M-29：+6；沒有時 0）。
func safe_level() -> int:
	var level: int = 0
	while level < top_level() and rate_for(level + 1) >= 1.0:
		level += 1
	return level


## 精煉到下一級要用的礦石 ID（沒有對應的礦石時是空字串）。
func ore_id(item: Dictionary) -> String:
	return trader.ore_for_refine(target_level(item))


func ore_cost(item: Dictionary) -> int:
	return Formulas.refine_cost(target_level(item), config.get("ores_by_level", []))


func silver_cost(item: Dictionary) -> int:
	return Formulas.refine_cost(target_level(item), config.get("silver_by_level", []))


## 成功後的樣子（複本；不改原本的裝備）。
func preview(item: Dictionary) -> Dictionary:
	var copy: Dictionary = item.duplicate(true)
	copy[GearItem.KEY_REFINE] = mini(target_level(item), top_level())
	return copy


## 鑲在這件裝備上的卡片（依插槽順序；失敗時這些會退回收藏）。
static func cards_on(item: Dictionary) -> PackedStringArray:
	var result: PackedStringArray = []
	for card_id: String in CardSockets.slots(item):
		if not card_id.is_empty():
			result.append(card_id)
	return result


# ---- 精煉 ----


## 能不能精煉 uid（OK 或 DENY_*）。
func check_refine(account: Dictionary, uid: int, worn_by_others: Dictionary = {}) -> String:
	var item: Dictionary = GearLoadout.find(account, uid)
	if item.is_empty():
		return DENY_MISSING
	if GearItem.is_starter(item):
		return DENY_STARTER
	var lock: String = lock_reason(item, account, worn_by_others)
	if lock != LOCK_NONE:
		return DENY_MAX if lock == LOCK_MAX else DENY_LOCKED
	return _check_cost(account, item)


## 礦石與碎銀夠不夠（OK 或 DENY_*）。
func _check_cost(account: Dictionary, item: Dictionary) -> String:
	var ore: String = ore_id(item)
	if ore.is_empty():
		return DENY_NO_ORE_TYPE
	if Trader.ore_count(account, ore) < ore_cost(item):
		return DENY_ORE
	if int(account.get(Trader.KEY_SILVER, 0)) < silver_cost(item):
		return DENY_SILVER
	return OK


## 精煉 uid 一次：扣礦石與碎銀、擲成功率；成功時等級 +1，失敗時裝備消失、卡片退回收藏（見檔頭）。
## 回傳 {reason, success, destroyed, level, returned_cards, unequipped, reequipped, item}；
## reason 不是 OK 時其他鍵沒有意義，帳號檔與角色檔都沒有改。
func refine(
	account: Dictionary, character: Dictionary, uid: int, rng: Rng, worn_by_others: Dictionary = {}
) -> Dictionary:
	var result: Dictionary = {
		KEY_REASON: check_refine(account, uid, worn_by_others),
		KEY_SUCCESS: false,
		KEY_DESTROYED: false,
		KEY_LEVEL: 0,
		KEY_RETURNED_CARDS: PackedStringArray(),
		KEY_UNEQUIPPED: "",
		KEY_REEQUIPPED: 0,
		KEY_ITEM: {},
	}
	if result[KEY_REASON] != OK:
		return result
	var item: Dictionary = GearLoadout.find(account, uid)
	var ore: String = ore_id(item)
	var stock: Dictionary = Trader.ore_stock(account)
	var left: int = Trader.ore_count(account, ore) - ore_cost(item)
	if left > 0:
		stock[ore] = left
	else:
		stock.erase(ore)
	account[Trader.KEY_SILVER] = int(account.get(Trader.KEY_SILVER, 0)) - silver_cost(item)
	var target: int = target_level(item)
	if rng.chance(rate_for(target)):
		item[GearItem.KEY_REFINE] = target
		result[KEY_SUCCESS] = true
		result[KEY_LEVEL] = target
		return result
	result[KEY_DESTROYED] = true
	result[KEY_LEVEL] = GearItem.refine(item)
	result[KEY_RETURNED_CARDS] = _return_cards(account, item)
	result[KEY_ITEM] = item
	GearLoadout.storage(account).erase(item)
	var slot: String = GearLoadout.slot_of_uid(character, uid)
	if not slot.is_empty():
		GearLoadout.equipped(character).erase(slot)
		result[KEY_UNEQUIPPED] = slot
		if slot == GearSlots.WEAPON:
			result[KEY_REEQUIPPED] = GearLoadout.wear_starter_weapon(account, character, catalog)
	return result


## 把裝備上的卡片全部卸下、退回收藏。回傳退回的卡片 ID（依插槽順序）。
static func _return_cards(account: Dictionary, item: Dictionary) -> PackedStringArray:
	var returned: PackedStringArray = []
	for index: int in CardSockets.slots(item).size():
		var card_id: String = CardSockets.remove(account, item, index)
		if not card_id.is_empty():
			returned.append(card_id)
	return returned
