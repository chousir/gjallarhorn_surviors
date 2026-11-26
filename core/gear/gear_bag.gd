class_name GearBag
extends RefCounted
## 背包與比較（SV-13）：背包列出哪些裝備、篩選、排序、「新取得」標記、穿上前後的數值比較。
## 不依賴場景樹。
##
## - 背包 = 倉庫裡這個角色看得到（GearLoadout.visible_to）、而且自己沒穿著的裝備；別的角色穿著中的也列出
##   （不能穿，顯示誰穿著）。
## - 排序：階級、品質、戰備值三種，都是大的在前；同值再依戰備值、再依取得順序（uid 大的 = 新的在前）。
## - 比較：「換上的裝備」相對「被換下的裝備」（目標欄原本的那件；會佔用盾牌欄的武器另外加上盾牌），
##   每個數值 ID 一列 {stat, before, after}，第一列是單件戰備值的合計（STAT_GEAR_SCORE）。
##   裝備上鑲的卡片也算進那件裝備（catalog.cards 是 null 時不算）。

const SORT_TIER: String = "tier"
const SORT_QUALITY: String = "quality"
const SORT_GEAR_SCORE: String = "gear_score"
const SORTS: Array[String] = [SORT_TIER, SORT_QUALITY, SORT_GEAR_SCORE]
## 篩選「全部部位」。
const FILTER_ALL: String = ""

## compare 每一列的鍵。
const KEY_STAT: String = "stat"
const KEY_BEFORE: String = "before"
const KEY_AFTER: String = "after"
## 比較的第一列：單件戰備值的合計。
const STAT_GEAR_SCORE: String = "gear_score"
## 比較列的順序（沒有列在這裡的接在後面，依 ID 排序；技能傷害一律在最後）。
const STAT_ORDER: Array[String] = [
	"equipment_atk",
	"equipment_matk",
	"def",
	"str",
	"agi",
	"vit",
	"int",
	"dex",
	"luk",
	"crit_bonus",
	"haste",
	"area_bonus",
	"pierce_bonus",
	"hp_flat",
	"armor",
	"move_speed_bonus",
	"evasion_bonus",
	"hp_pct",
	"dot_bonus",
	"discovery",
	"kill_heal",
]


## 背包的裝備（依倉庫順序）：這個角色看得到、自己沒穿著的。
static func items(account: Dictionary, character: Dictionary) -> Array[Dictionary]:
	var character_id: String = str(character.get(GearLoadout.KEY_CHARACTER_ID, ""))
	var worn: Dictionary = {}
	for uid: Variant in GearLoadout.equipped(character).values():
		worn[int(uid)] = true
	var result: Array[Dictionary] = []
	for entry: Variant in GearLoadout.storage(account):
		if not entry is Dictionary:
			continue
		var item: Dictionary = entry
		if not GearLoadout.visible_to(item, character_id):
			continue
		if worn.has(int(item.get(GearItem.KEY_UID, 0))):
			continue
		result.append(item)
	return result


## 只留某個部位（GearSlots.SLOT_TYPES 之一；FILTER_ALL = 全部）。
static func filter(
	list: Array[Dictionary], slot_type: String, catalog: GearCatalog
) -> Array[Dictionary]:
	if slot_type == FILTER_ALL:
		return list.duplicate()
	var result: Array[Dictionary] = []
	for item: Dictionary in list:
		if catalog.slot_of(GearItem.base_id(item)) == slot_type:
			result.append(item)
	return result


## 依 sort_key 排序（回傳新的清單）。
static func sorted(
	list: Array[Dictionary], sort_key: String, catalog: GearCatalog
) -> Array[Dictionary]:
	var keyed: Array = []
	for item: Dictionary in list:
		keyed.append(
			[
				_primary(item, sort_key, catalog),
				GearItem.gear_score(item, catalog),
				int(item.get(GearItem.KEY_UID, 0)),
				item
			]
		)
	keyed.sort_custom(_before)
	var result: Array[Dictionary] = []
	for entry: Array in keyed:
		result.append(entry[3])
	return result


## 別的角色穿著中的 uid → 角色名。characters：所有角色檔（SaveRepository.list_characters）；
## current_id：目前的角色（它的角色檔以記憶體中的為準，不從清單算）。
static func worn_by_others(characters: Array[Dictionary], current_id: String) -> Dictionary:
	var result: Dictionary = {}
	for data: Dictionary in characters:
		if str(data.get(GearLoadout.KEY_CHARACTER_ID, "")) == current_id:
			continue
		var slots: Variant = data.get(GearLoadout.KEY_EQUIPPED, {})
		if not slots is Dictionary:
			continue
		for uid: Variant in (slots as Dictionary).values():
			if int(uid) > 0:
				result[int(uid)] = str(data.get("name", ""))
	return result


## 清掉「新取得」；回傳是否有改變（有改變時呼叫端要存帳號檔）。
static func mark_seen(item: Dictionary) -> bool:
	if not bool(item.get(GearItem.KEY_NEW, false)):
		return false
	item[GearItem.KEY_NEW] = false
	return true


## 背包裡有幾件「新取得」。
static func new_count(list: Array[Dictionary]) -> int:
	var count: int = 0
	for item: Dictionary in list:
		if bool(item.get(GearItem.KEY_NEW, false)):
			count += 1
	return count


## 裝備頁「此欄位可替換」：背包裡能放進 equip_slot、這個角色現在就能穿的（職業合、別的角色沒穿著、
## 盾牌欄沒被雙手武器佔住），戰備值大的在前。
static func candidates(
	account: Dictionary,
	character: Dictionary,
	equip_slot: String,
	catalog: GearCatalog,
	others: Dictionary = {}
) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for item: Dictionary in filter(
		items(account, character), GearSlots.type_of(equip_slot), catalog
	):
		var uid: int = int(item.get(GearItem.KEY_UID, 0))
		if GearLoadout.check_equip(account, character, uid, catalog, others) == GearLoadout.OK:
			result.append(item)
	return sorted(result, SORT_GEAR_SCORE, catalog)


## 穿上 item 會換下哪些裝備（GearLoadout.target_slot 與 displaced_slots 的結果）。
static func replaced_items(
	account: Dictionary,
	character: Dictionary,
	item: Dictionary,
	catalog: GearCatalog,
	preferred: String = ""
) -> Array[Dictionary]:
	var target: String = GearLoadout.target_slot(account, character, item, catalog, preferred)
	var result: Array[Dictionary] = []
	for slot: String in GearLoadout.displaced_slots(character, item, catalog, target):
		var worn: Dictionary = GearLoadout.find(account, GearLoadout.uid_in(character, slot))
		if not worn.is_empty():
			result.append(worn)
	return result


## 比較：removed（換下的）→ added（換上的）。每個出現過的數值一列；第一列是戰備值合計。
static func compare(
	added: Array[Dictionary], removed: Array[Dictionary], catalog: GearCatalog
) -> Array[Dictionary]:
	var before: Dictionary[StringName, float] = _sum_stats(removed, catalog)
	var after: Dictionary[StringName, float] = _sum_stats(added, catalog)
	var rows: Array[Dictionary] = [
		{
			KEY_STAT: STAT_GEAR_SCORE,
			KEY_BEFORE: GearItem.total_gear_score(removed, catalog),
			KEY_AFTER: GearItem.total_gear_score(added, catalog),
		}
	]
	var ids: Array[String] = []
	for stat_id: StringName in before:
		ids.append(String(stat_id))
	for stat_id: StringName in after:
		if not ids.has(String(stat_id)):
			ids.append(String(stat_id))
	ids.sort_custom(_stat_before)
	for id: String in ids:
		(
			rows
			. append(
				{
					KEY_STAT: id,
					KEY_BEFORE: before.get(StringName(id), 0.0),
					KEY_AFTER: after.get(StringName(id), 0.0),
				}
			)
		)
	return rows


static func _sum_stats(
	list: Array[Dictionary], catalog: GearCatalog
) -> Dictionary[StringName, float]:
	var total: Dictionary[StringName, float] = {}
	for item: Dictionary in list:
		var values: Dictionary[StringName, float] = GearItem.stat_values(item, catalog)
		for stat_id: StringName in values:
			total[stat_id] = total.get(stat_id, 0.0) + values[stat_id]
		# 鑲在上面的卡片跟著裝備走：換下有卡的裝備等於卡片也不生效了。
		if catalog.cards != null:
			var from_cards: Dictionary[StringName, float] = CardSockets.stat_values(
				item, catalog.cards
			)
			for stat_id: StringName in from_cards:
				total[stat_id] = total.get(stat_id, 0.0) + from_cards[stat_id]
	return total


static func _primary(item: Dictionary, sort_key: String, catalog: GearCatalog) -> float:
	match sort_key:
		SORT_TIER:
			return float(GearItem.tier(item))
		SORT_QUALITY:
			return float(GearItem.quality(item))
	return GearItem.gear_score(item, catalog)


## 大的在前：主要鍵、戰備值、uid。
static func _before(a: Array, b: Array) -> bool:
	for k: int in 3:
		if a[k] != b[k]:
			return a[k] > b[k]
	return false


static func _stat_before(a: String, b: String) -> bool:
	var rank_a: int = _stat_rank(a)
	var rank_b: int = _stat_rank(b)
	if rank_a != rank_b:
		return rank_a < rank_b
	return a < b


static func _stat_rank(id: String) -> int:
	var index: int = STAT_ORDER.find(id)
	if index >= 0:
		return index
	if id.begins_with(StatIds.SKILL_DAMAGE_PREFIX):
		return STAT_ORDER.size() + 1
	return STAT_ORDER.size()
