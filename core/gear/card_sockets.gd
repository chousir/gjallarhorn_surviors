class_name CardSockets
extends RefCounted
## 卡片的收藏、鑲嵌與卸除（S1.9-05；鑲嵌在裝備頁）。不依賴場景樹；帳號檔由呼叫端傳入、
## 存檔也由呼叫端負責。
##
## - 收藏 = 帳號檔的 cards（卡片 ID → 張數），**只算沒有鑲在裝備上的**（04-architecture.md 第 10 節）。
##   鑲嵌時從收藏扣一張、寫進裝備實例 cards 的那一格；卸除時放回收藏。
## - 卸除免費，卡片回到收藏（規劃書：以免鼓勵囤積；【提案】）。
## - 每張卡只能鑲進資料 slots 列出的部位（CardCatalog.slots_of）；插槽數看品質（普通 0，初始裝備是
##   普通 = 沒有插槽）。
## - 只有穿著中的裝備上的卡片生效（S1.9-05）：GearLoadout.apply 只拿穿著的裝備，對每一件呼叫 modifiers。

const KEY_COLLECTION: String = "cards"
## 數值修正的來源 ID 前綴：card:<uid>:<插槽>（GearLoadout.apply 先移除這個前綴的全部，再加穿著的）。
const SOURCE_PREFIX: String = "card:"

## 鑲嵌的檢查結果；不是 OK 時，翻譯表的說明是 UI_CARD_DENY_<大寫>。
const OK: String = ""
const DENY_UNKNOWN: String = "unknown"
const DENY_NONE_LEFT: String = "none_left"
const DENY_NO_SLOT: String = "no_slot"
const DENY_FILLED: String = "filled"
const DENY_WRONG_SLOT: String = "wrong_slot"


## 收藏（帳號檔的 cards）；沒有時建立空字典放回帳號檔。
static func collection(account: Dictionary) -> Dictionary:
	var counts: Variant = account.get(KEY_COLLECTION)
	if not counts is Dictionary:
		counts = {}
		account[KEY_COLLECTION] = counts
	return counts


## 收藏中（沒有鑲嵌）的張數。
static func count(account: Dictionary, card_id: String) -> int:
	return maxi(0, int(collection(account).get(card_id, 0)))


## 鑲在倉庫裡各件裝備上的張數（不論誰穿著）。
static func socketed_count(account: Dictionary, card_id: String) -> int:
	var total: int = 0
	for entry: Variant in GearLoadout.storage(account):
		if entry is Dictionary:
			for socketed: String in slots(entry):
				if socketed == card_id:
					total += 1
	return total


## 卡片頁列出的卡：資料裡有、收藏或鑲嵌中至少一張（依 data/cards/ 的順序；不在資料裡的略過）。
static func owned_ids(account: Dictionary, catalog: CardCatalog) -> PackedStringArray:
	var result: PackedStringArray = []
	for card_id: String in catalog.ids():
		if count(account, card_id) > 0 or socketed_count(account, card_id) > 0:
			result.append(card_id)
	return result


## 裝備的插槽（每一格是卡片 ID，空的是空字串）。
static func slots(item: Dictionary) -> PackedStringArray:
	var result: PackedStringArray = []
	for entry: Variant in item.get(GearItem.KEY_CARDS, []):
		result.append(str(entry))
	return result


## 第一個空插槽；沒有時回傳 -1。
static func first_empty(item: Dictionary) -> int:
	return slots(item).find("")


## 能不能把 card_id 鑲進 item 的第 slot_index 格（OK 或 DENY_*）。部位看 catalog（裝備基底），
## 卡片資料看 catalog.cards。
static func check_insert(
	account: Dictionary, item: Dictionary, slot_index: int, card_id: String, catalog: GearCatalog
) -> String:
	if not catalog.cards.has_card(card_id):
		return DENY_UNKNOWN
	if not catalog.cards.fits(card_id, catalog.slot_of(GearItem.base_id(item))):
		return DENY_WRONG_SLOT
	if count(account, card_id) <= 0:
		return DENY_NONE_LEFT
	var current: PackedStringArray = slots(item)
	if slot_index < 0 or slot_index >= current.size():
		return DENY_NO_SLOT
	if not current[slot_index].is_empty():
		return DENY_FILLED
	return OK


## 鑲嵌：從收藏扣一張、寫進那一格。回傳 OK 或 DENY_*。
static func insert(
	account: Dictionary, item: Dictionary, slot_index: int, card_id: String, catalog: GearCatalog
) -> String:
	var reason: String = check_insert(account, item, slot_index, card_id, catalog)
	if reason != OK:
		return reason
	var counts: Dictionary = collection(account)
	var left: int = count(account, card_id) - 1
	if left > 0:
		counts[card_id] = left
	else:
		counts.erase(card_id)
	(item[GearItem.KEY_CARDS] as Array)[slot_index] = card_id
	return OK


## 卸除第 slot_index 格（免費，放回收藏）。回傳卸下的卡片 ID；那一格是空的或不存在時回傳空字串。
static func remove(account: Dictionary, item: Dictionary, slot_index: int) -> String:
	var current: PackedStringArray = slots(item)
	if slot_index < 0 or slot_index >= current.size() or current[slot_index].is_empty():
		return ""
	var card_id: String = current[slot_index]
	(item[GearItem.KEY_CARDS] as Array)[slot_index] = ""
	var counts: Dictionary = collection(account)
	counts[card_id] = count(account, card_id) + 1
	return card_id


## 這件裝備上的卡片給的數值 ID → 值（不在資料裡的卡略過）。
static func stat_values(item: Dictionary, catalog: CardCatalog) -> Dictionary[StringName, float]:
	var result: Dictionary[StringName, float] = {}
	for card_id: String in slots(item):
		var values: Dictionary[StringName, float] = catalog.stat_values(card_id)
		for stat: StringName in values:
			result[stat] = result.get(stat, 0.0) + values[stat]
	return result


## 這件裝備上的卡片的 StatBlock 修正值（全部 FLAT，來源 card:<uid>:<插槽>、種類 CARD）。
## 只對穿著中的裝備呼叫（GearLoadout.apply）。
static func modifiers(item: Dictionary, catalog: CardCatalog) -> Array[Modifier]:
	var result: Array[Modifier] = []
	var current: PackedStringArray = slots(item)
	for k: int in current.size():
		if current[k].is_empty():
			continue
		var source: String = "%s%d:%d" % [SOURCE_PREFIX, int(item.get(GearItem.KEY_UID, 0)), k]
		var values: Dictionary[StringName, float] = catalog.stat_values(current[k])
		for stat: StringName in values:
			result.append(Modifier.flat(stat, values[stat], source, Modifier.SourceKind.CARD))
	return result


## 倉庫裡鑲著 card_id 的裝備（不論誰穿著；同一件鑲兩張時列一次）。
static func holders(account: Dictionary, card_id: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for entry: Variant in GearLoadout.storage(account):
		if entry is Dictionary and slots(entry).has(card_id):
			result.append(entry)
	return result


## 鑲在不允許部位的卡退回收藏（存檔遷移、帳號檔第 2 版）。倉庫裡的每一件都檢查，不論誰穿著；
## 資料裡沒有的卡、認不得的基底不動。回傳退回的張數。
static func return_misplaced(account: Dictionary, catalog: GearCatalog) -> int:
	var returned: int = 0
	for entry: Variant in GearLoadout.storage(account):
		if not entry is Dictionary:
			continue
		var item: Dictionary = entry
		var slot_type: String = catalog.slot_of(GearItem.base_id(item))
		if slot_type.is_empty():
			continue
		var current: PackedStringArray = slots(item)
		for k: int in current.size():
			var card_id: String = current[k]
			if card_id.is_empty() or not catalog.cards.has_card(card_id):
				continue
			if not catalog.cards.fits(card_id, slot_type):
				remove(account, item, k)
				returned += 1
	return returned
