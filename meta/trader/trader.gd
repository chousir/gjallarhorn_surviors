class_name Trader
extends RefCounted
## 侏儒行商（S1.10-02～04、SX-11）：販賣頁的清單、鎖定、售價、成交，購買頁的礦石。
## 不依賴場景樹；帳號檔與角色檔由呼叫端傳入，存檔也由呼叫端負責。
##
## - 販賣頁 8 類（S1.10-02）：7 種部位（GearSlots.SLOT_TYPES，飾品兩欄合成一類）+ 卡片；另有「全部」。
## - 列出的裝備 = 這個角色看得到的（GearLoadout.visible_to：別的角色的初始裝備看不到）。鎖定（不可出售）：
##   這個角色穿著中、別的角色穿著中（S1.10-03）、初始裝備（不可販賣）。鎖定的照樣列出，標示原因。
## - 卡片只能賣收藏中的（CardSockets.count；鑲在裝備上的不算）。
## - 賣掉鑲了卡片的裝備：先把卡片卸下放回收藏（不跟著賣掉）【提案】。
## - 售價（03-formulas.md 第 16.2 節【提案】）：裝備的碎銀依單件戰備值（不含插卡）、盟約印記依品質與階級；卡片依怪物的
##   階級（一般、頭目、災主）。參數在平衡區段 trader。
## - 購買頁：data/economy/refine.json 的 ores 裡行商有賣的礦石（for_sale 不是 false），用碎銀買，一次 1 個或
##   bulk_count 個。賣不賣、每天限購的規則在 OreSale（M-29）。

const CATEGORY_ALL: String = ""
const CATEGORY_CARD: String = "card"

## 鎖定的原因；不是 LOCK_NONE 時，翻譯表的說明是 UI_TRADER_LOCK_<大寫>。
const LOCK_NONE: String = ""
const LOCK_WORN: String = "worn"
const LOCK_WORN_BY_OTHER: String = "worn_by_other"
const LOCK_STARTER: String = "starter"

## 購買的檢查結果；不是 OK 時，翻譯表的說明是 UI_TRADER_DENY_<大寫>。
const OK: String = ""
const DENY_UNKNOWN: String = "unknown"
const DENY_NOT_SOLD: String = "not_sold"
const DENY_COUNT: String = "count"
const DENY_DAILY: String = "daily"
const DENY_SILVER: String = "silver"

const KEY_SILVER: String = "silver"
const KEY_MARKS: String = "marks"
const KEY_ORES: String = "ores"
## 成交摘要（totals、sell 的回傳值）的鍵。
const KEY_GEAR_COUNT: String = "gear"
const KEY_CARD_COUNT: String = "cards"
## 賣掉的裝備上卸下、放回收藏的卡片：卡片 ID → 張數。
const KEY_RETURNED: String = "returned"

## 卡片的售價表沒有的階級時用這個。
const DEFAULT_RANK: String = "normal"

var catalog: GearCatalog
## 平衡區段 trader 區段。
var config: Dictionary = {}
## data/economy/refine.json 的 ores 的礦石，依檔案順序（= 購買頁的順序）。
var ores: Array[Dictionary] = []
## 怪物 ID → 階級（data/monsters/ 的 rank），卡片的售價用。
var monster_ranks: Dictionary[String, String] = {}


func _init(
	gear_catalog: GearCatalog, trader_config: Dictionary, ores_data: Dictionary, monsters: Array
) -> void:
	catalog = gear_catalog
	config = trader_config
	for entry: Variant in ores_data.get("ores", []):
		if entry is Dictionary:
			ores.append(entry)
	for monster: Variant in monsters:
		if monster is Dictionary:
			var data: Dictionary = monster
			monster_ranks[str(data.get("id", ""))] = str(data.get("rank", DEFAULT_RANK))


static func from_game_data(gear_catalog: GearCatalog = null) -> Trader:
	return Trader.new(
		gear_catalog if gear_catalog != null else GearCatalog.from_game_data(),
		GameData.get_balance_section("trader"),
		GameData.ores,
		GameData.monsters
	)


## 販賣頁的分類（S1.10-02 的 8 類，依顯示順序）。
static func categories() -> PackedStringArray:
	var result: PackedStringArray = GearSlots.SLOT_TYPES.duplicate()
	result.append(CATEGORY_CARD)
	return result


# ---- 售價 ----


func gear_silver(item: Dictionary) -> int:
	return Formulas.gear_sell_silver(
		GearItem.gear_score(item, catalog, false), float(config.get("silver_per_gear_score", 0.0))
	)


func gear_marks(item: Dictionary) -> int:
	var table: Array = config.get("marks_per_tier_by_quality", [])
	var quality: int = GearItem.quality(item)
	var per_tier: int = int(table[quality]) if quality >= 0 and quality < table.size() else 0
	return Formulas.gear_sell_marks(GearItem.tier(item), per_tier)


## 卡片對應的怪物的階級（normal／miniboss／boss；不認得的怪是 normal）。
func card_rank(card_id: String) -> String:
	return monster_ranks.get(GearDrops.card_monster(card_id), DEFAULT_RANK)


func card_silver(card_id: String) -> int:
	return int(_card_price(card_id).get(KEY_SILVER, 0))


func card_marks(card_id: String) -> int:
	return int(_card_price(card_id).get(KEY_MARKS, 0))


func _card_price(card_id: String) -> Dictionary:
	var prices: Dictionary = config.get("card_prices", {})
	var price: Variant = prices.get(card_rank(card_id), prices.get(DEFAULT_RANK, {}))
	return price if price is Dictionary else {}


# ---- 販賣頁的清單 ----


## 裝備屬於哪一類（部位；飾品兩欄同一類）。
func category_of(item: Dictionary) -> String:
	return catalog.slot_of(GearItem.base_id(item))


## 販賣頁列出的裝備：這個角色看得到的（含鎖定的），依部位的順序，同部位依戰備值由高到低。
## category：CATEGORY_ALL 或部位；CATEGORY_CARD 回傳空清單。
func sale_gear(
	account: Dictionary, character: Dictionary, category: String = CATEGORY_ALL
) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if category == CATEGORY_CARD:
		return result
	var character_id: String = str(character.get(GearLoadout.KEY_CHARACTER_ID, ""))
	var visible: Array[Dictionary] = []
	for entry: Variant in GearLoadout.storage(account):
		if entry is Dictionary and GearLoadout.visible_to(entry, character_id):
			visible.append(entry)
	for slot_type: String in GearSlots.SLOT_TYPES:
		if category != CATEGORY_ALL and category != slot_type:
			continue
		result.append_array(
			GearBag.sorted(
				GearBag.filter(visible, slot_type, catalog), GearBag.SORT_GEAR_SCORE, catalog
			)
		)
	return result


## 這件裝備為什麼不能賣（LOCK_NONE = 可以賣）。worn_by_others：別的角色穿著中的 uid（鍵）。
static func lock_reason(
	item: Dictionary, character: Dictionary, worn_by_others: Dictionary = {}
) -> String:
	var uid: int = int(item.get(GearItem.KEY_UID, 0))
	for worn: Variant in GearLoadout.equipped(character).values():
		if int(worn) == uid:
			return LOCK_WORN
	if worn_by_others.has(uid):
		return LOCK_WORN_BY_OTHER
	if GearItem.is_starter(item):
		return LOCK_STARTER
	return LOCK_NONE


## 販賣頁列出的卡片：收藏中（沒有鑲嵌）至少一張的，依 data/cards/ 的順序；資料裡沒有的卡不列。
func sale_cards(account: Dictionary) -> PackedStringArray:
	var result: PackedStringArray = []
	if catalog.cards == null:
		return result
	for card_id: String in catalog.cards.ids():
		if CardSockets.count(account, card_id) > 0:
			result.append(card_id)
	return result


## 分類標籤上的數字：這一類可以賣的件數（卡片是收藏中的張數）。CATEGORY_ALL = 全部相加。
func sellable_count(
	account: Dictionary, character: Dictionary, worn_by_others: Dictionary, category: String
) -> int:
	var total: int = 0
	if category == CATEGORY_ALL or category == CATEGORY_CARD:
		for card_id: String in sale_cards(account):
			total += CardSockets.count(account, card_id)
	if category != CATEGORY_CARD:
		for item: Dictionary in sale_gear(account, character, category):
			if lock_reason(item, character, worn_by_others) == LOCK_NONE:
				total += 1
	return total


## 一鍵標記：可以賣、品質低於 below_quality 的裝備全部標記（卡片不動）。回傳新標記的件數。
func mark_below_quality(
	selection: TraderSelection,
	account: Dictionary,
	character: Dictionary,
	worn_by_others: Dictionary,
	below_quality: int
) -> int:
	var added: int = 0
	for item: Dictionary in sale_gear(account, character):
		if GearItem.quality(item) >= below_quality:
			continue
		if lock_reason(item, character, worn_by_others) != LOCK_NONE:
			continue
		var uid: int = int(item.get(GearItem.KEY_UID, 0))
		if not selection.is_gear_marked(uid):
			selection.set_gear(uid, true)
			added += 1
	return added


# ---- 成交 ----


## 標記的東西能換到多少（只算現在還能賣的：鎖定或已不在倉庫的裝備不算，卡片不超過收藏的張數）。
func totals(
	selection: TraderSelection,
	account: Dictionary,
	character: Dictionary,
	worn_by_others: Dictionary = {}
) -> Dictionary:
	var summary: Dictionary = _empty_summary()
	for item: Dictionary in _marked_gear(selection, account, character, worn_by_others):
		_add_gear(summary, item)
	for card_id: String in selection.cards:
		var sold: int = mini(selection.card_count(card_id), CardSockets.count(account, card_id))
		_add_cards(summary, card_id, sold)
	return summary


## 成交：賣掉標記的東西，加上碎銀與盟約印記，清空標記。回傳摘要（同 totals）。
## 先賣卡片再賣裝備：賣掉的裝備上卸下的卡片放回收藏，不會在這一次被賣掉。
func sell(
	selection: TraderSelection,
	account: Dictionary,
	character: Dictionary,
	worn_by_others: Dictionary = {}
) -> Dictionary:
	var summary: Dictionary = _empty_summary()
	var counts: Dictionary = CardSockets.collection(account)
	for card_id: String in selection.cards:
		var have: int = CardSockets.count(account, card_id)
		var sold: int = mini(selection.card_count(card_id), have)
		if sold <= 0:
			continue
		if have - sold > 0:
			counts[card_id] = have - sold
		else:
			counts.erase(card_id)
		_add_cards(summary, card_id, sold)
	var returned: Dictionary = summary[KEY_RETURNED]
	var storage: Array = GearLoadout.storage(account)
	for item: Dictionary in _marked_gear(selection, account, character, worn_by_others):
		for k: int in CardSockets.slots(item).size():
			var card_id: String = CardSockets.remove(account, item, k)
			if not card_id.is_empty():
				returned[card_id] = int(returned.get(card_id, 0)) + 1
		_add_gear(summary, item)
		storage.erase(item)
	account[KEY_SILVER] = int(account.get(KEY_SILVER, 0)) + int(summary[KEY_SILVER])
	account[KEY_MARKS] = int(account.get(KEY_MARKS, 0)) + int(summary[KEY_MARKS])
	selection.clear()
	return summary


## 標記的裝備上鑲著的卡片（成交時會放回收藏）：卡片 ID → 張數。
func socketed_in_marked(
	selection: TraderSelection,
	account: Dictionary,
	character: Dictionary,
	worn_by_others: Dictionary = {}
) -> Dictionary:
	var result: Dictionary = {}
	for item: Dictionary in _marked_gear(selection, account, character, worn_by_others):
		for card_id: String in CardSockets.slots(item):
			if not card_id.is_empty():
				result[card_id] = int(result.get(card_id, 0)) + 1
	return result


func _marked_gear(
	selection: TraderSelection,
	account: Dictionary,
	character: Dictionary,
	worn_by_others: Dictionary
) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var character_id: String = str(character.get(GearLoadout.KEY_CHARACTER_ID, ""))
	for uid: int in selection.gear_uids():
		var item: Dictionary = GearLoadout.find(account, uid)
		if item.is_empty() or not GearLoadout.visible_to(item, character_id):
			continue
		if lock_reason(item, character, worn_by_others) != LOCK_NONE:
			continue
		result.append(item)
	return result


static func _empty_summary() -> Dictionary:
	return {KEY_SILVER: 0, KEY_MARKS: 0, KEY_GEAR_COUNT: 0, KEY_CARD_COUNT: 0, KEY_RETURNED: {}}


func _add_gear(summary: Dictionary, item: Dictionary) -> void:
	summary[KEY_SILVER] = int(summary[KEY_SILVER]) + gear_silver(item)
	summary[KEY_MARKS] = int(summary[KEY_MARKS]) + gear_marks(item)
	summary[KEY_GEAR_COUNT] = int(summary[KEY_GEAR_COUNT]) + 1


func _add_cards(summary: Dictionary, card_id: String, sold: int) -> void:
	if sold <= 0:
		return
	summary[KEY_SILVER] = int(summary[KEY_SILVER]) + card_silver(card_id) * sold
	summary[KEY_MARKS] = int(summary[KEY_MARKS]) + card_marks(card_id) * sold
	summary[KEY_CARD_COUNT] = int(summary[KEY_CARD_COUNT]) + sold


# ---- 購買頁：礦石 ----


## 一次買多個的數量（購買頁的第二個按鈕）。
func bulk_count() -> int:
	return maxi(1, int(config.get("bulk_count", 1)))


## 礦石 ID，依檔案順序；sale_only = 只列行商有賣的（購買頁）。
func ore_ids(sale_only: bool = false) -> PackedStringArray:
	var result: PackedStringArray = []
	for entry: Dictionary in ores:
		if not sale_only or OreSale.is_for_sale(entry):
			result.append(str(entry.get("id", "")))
	return result


## 一種礦石的資料 {id, price, refine_min, refine_max}；沒有時是空字典。
func ore(ore_id: String) -> Dictionary:
	for entry: Dictionary in ores:
		if str(entry.get("id", "")) == ore_id:
			return entry
	return {}


func ore_price(ore_id: String) -> int:
	return int(ore(ore_id).get("price", 0))


## 精煉到 target_level 要用哪一種礦石（refine_min ≤ 目標 ≤ refine_max；鐵匠用）。沒有時回傳空字串。
func ore_for_refine(target_level: int) -> String:
	for entry: Dictionary in ores:
		if (
			target_level >= int(entry.get("refine_min", 0))
			and target_level <= int(entry.get("refine_max", -1))
		):
			return str(entry.get("id", ""))
	return ""


## 帳號檔的礦石（礦石 ID → 個數）；沒有時建立空字典放回帳號檔。
static func ore_stock(account: Dictionary) -> Dictionary:
	var stock: Variant = account.get(KEY_ORES)
	if not stock is Dictionary:
		stock = {}
		account[KEY_ORES] = stock
	return stock


## 持有幾個（只讀，不會在帳號檔建立 ores）。
static func ore_count(account: Dictionary, ore_id: String) -> int:
	var stock: Variant = account.get(KEY_ORES)
	return maxi(0, int((stock as Dictionary).get(ore_id, 0))) if stock is Dictionary else 0


## day：空字串 = 今天（OreSale.today()）；測試傳固定的日期。
func check_buy(account: Dictionary, ore_id: String, count: int, day: String = "") -> String:
	var entry: Dictionary = ore(ore_id)
	if entry.is_empty():
		return DENY_UNKNOWN
	if not OreSale.is_for_sale(entry):
		return DENY_NOT_SOLD
	if count <= 0:
		return DENY_COUNT
	var remaining: int = OreSale.remaining_on(
		account, entry, day if not day.is_empty() else OreSale.today()
	)
	if remaining >= 0 and count > remaining:
		return DENY_DAILY
	if int(account.get(KEY_SILVER, 0)) < ore_price(ore_id) * count:
		return DENY_SILVER
	return OK


## 買 count 個：扣碎銀、加進帳號檔的礦石，限購的礦石記進當天的紀錄（OreSale.record）。
## 回傳 OK 或 DENY_*（不成立時什麼都不改）。day 同 check_buy。
func buy(account: Dictionary, ore_id: String, count: int, day: String = "") -> String:
	var on_day: String = day if not day.is_empty() else OreSale.today()
	var reason: String = check_buy(account, ore_id, count, on_day)
	if reason != OK:
		return reason
	account[KEY_SILVER] = int(account.get(KEY_SILVER, 0)) - ore_price(ore_id) * count
	ore_stock(account)[ore_id] = ore_count(account, ore_id) + count
	OreSale.record(account, ore(ore_id), count, on_day)
	return OK
