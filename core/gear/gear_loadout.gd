class_name GearLoadout
extends RefCounted
## 角色的穿戴（SX-09、SX-10、SV-13）：裝備欄 → 倉庫裡的裝備、穿戴與卸下的規則、初始裝備的發放、
## 把穿著的裝備套進 CharacterStats。不依賴場景樹；帳號檔與角色檔都由呼叫端傳入（存檔也由呼叫端負責）。
##
## - 倉庫（帳號檔 gear_storage）是全帳號共用；穿著的是角色檔 equipped（裝備欄 → uid）。
##   同一件裝備同時只能被一個角色穿著：別的角色穿著中的 uid 由呼叫端給（GearBag.worn_by_others）。
## - 會佔用盾牌欄的武器（基底的 blocks_shield）：穿上時盾牌自動卸下回到背包；穿著時不能裝盾牌。
## - 武器欄不能卸下，只能換（遠征一定有武器類別；03-formulas.md 第 16 節的穿戴規則）。
## - 飾品兩欄：先放空的那一欄；兩欄都有時換掉單件戰備值較低的（同分換第一欄），或呼叫端指定的欄。
## - 初始裝備（S1.9 的不可精煉、不可販賣）：每個角色發一次，記 owner；角色檔的 starter_gear_granted 標記發過了
##   （不用「equipped 是空的」判斷，玩家自己卸光時不會再發）。

const KEY_STORAGE: String = "gear_storage"
const KEY_NEXT_UID: String = "next_gear_uid"
const KEY_EQUIPPED: String = "equipped"
const KEY_STARTER_GRANTED: String = "starter_gear_granted"
const KEY_CHARACTER_ID: String = "id"
const KEY_CLASS_ID: String = "class_id"

## 穿戴的檢查結果；不是 OK 時，翻譯表的說明是 UI_GEAR_DENY_<大寫>。
const OK: String = ""
const DENY_MISSING: String = "missing"
const DENY_OWNER: String = "owner"
const DENY_CLASS: String = "class"
const DENY_WORN_BY_OTHER: String = "worn_by_other"
const DENY_SHIELD_BLOCKED: String = "shield_blocked"
const DENY_ALREADY_WORN: String = "already_worn"


## 倉庫（帳號檔的 gear_storage）；沒有時建立空清單放回帳號檔。
static func storage(account: Dictionary) -> Array:
	var list: Variant = account.get(KEY_STORAGE)
	if not list is Array:
		list = []
		account[KEY_STORAGE] = list
	return list


## 倉庫裡 uid 的裝備；找不到時回傳空字典。
static func find(account: Dictionary, uid: int) -> Dictionary:
	if uid <= 0:
		return {}
	for entry: Variant in storage(account):
		if entry is Dictionary and int((entry as Dictionary).get(GearItem.KEY_UID, 0)) == uid:
			return entry
	return {}


## 角色檔的裝備欄 → uid（沒有時建立空字典放回角色檔）。
static func equipped(character: Dictionary) -> Dictionary:
	var slots: Variant = character.get(KEY_EQUIPPED)
	if not slots is Dictionary:
		slots = {}
		character[KEY_EQUIPPED] = slots
	return slots


## 某一欄穿著的 uid；空的是 0。
static func uid_in(character: Dictionary, equip_slot: String) -> int:
	return int(equipped(character).get(equip_slot, 0))


## 裝備欄 → 穿著的裝備（依 GearSlots.EQUIP_SLOTS 的順序；倉庫裡找不到的 uid 略過）。
static func equipped_items(
	account: Dictionary, character: Dictionary
) -> Dictionary[String, Dictionary]:
	var result: Dictionary[String, Dictionary] = {}
	for slot: String in GearSlots.EQUIP_SLOTS:
		var item: Dictionary = find(account, uid_in(character, slot))
		if not item.is_empty():
			result[slot] = item
	return result


## 穿著的裝備清單（套數值、算 GS 用）。
static func worn_items(account: Dictionary, character: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	result.assign(equipped_items(account, character).values())
	return result


## 這個角色穿著 uid 的那一欄；沒穿時回傳空字串。
static func slot_of_uid(character: Dictionary, uid: int) -> String:
	if uid <= 0:
		return ""
	var slots: Dictionary = equipped(character)
	for slot: Variant in slots:
		if int(slots[slot]) == uid:
			return str(slot)
	return ""


## 這個角色看不看得到這件裝備：別的角色的初始裝備看不到。
static func visible_to(item: Dictionary, character_id: String) -> bool:
	var owner: String = str(item.get(GearItem.KEY_OWNER, ""))
	return owner.is_empty() or owner == character_id


## 能不能穿上（OK 或 DENY_*）。worn_by_others：別的角色穿著中的 uid（鍵）。
static func check_equip(
	account: Dictionary,
	character: Dictionary,
	uid: int,
	catalog: GearCatalog,
	worn_by_others: Dictionary = {}
) -> String:
	var item: Dictionary = find(account, uid)
	if item.is_empty():
		return DENY_MISSING
	if not visible_to(item, str(character.get(KEY_CHARACTER_ID, ""))):
		return DENY_OWNER
	if not catalog.is_wearable(GearItem.base_id(item), str(character.get(KEY_CLASS_ID, ""))):
		return DENY_CLASS
	if worn_by_others.has(uid):
		return DENY_WORN_BY_OTHER
	return _check_slot(account, character, item, catalog)


## 要放進哪一欄。preferred：呼叫端指定的欄（玩家點選的欄；要是這件裝備能放的欄）。
## 順序：已經穿在身上的那件——指定了欄就換到那欄（飾品換欄），沒指定就留在原欄；
## 其次第一個空欄；其次指定的欄；都沒有時換掉單件戰備值最低的。
static func target_slot(
	account: Dictionary,
	character: Dictionary,
	item: Dictionary,
	catalog: GearCatalog,
	preferred: String = ""
) -> String:
	var slots: PackedStringArray = GearSlots.equip_slots_for(
		catalog.slot_of(GearItem.base_id(item))
	)
	if slots.is_empty():
		return ""
	var has_preferred: bool = preferred in slots
	var uid: int = int(item.get(GearItem.KEY_UID, 0))
	for slot: String in slots:
		if uid_in(character, slot) == uid and uid != 0:
			return preferred if has_preferred else slot
	for slot: String in slots:
		if uid_in(character, slot) == 0:
			return slot
	if has_preferred:
		return preferred
	var lowest: String = slots[0]
	var lowest_score: float = INF
	for slot: String in slots:
		var score: float = GearItem.gear_score(find(account, uid_in(character, slot)), catalog)
		if score < lowest_score:
			lowest = slot
			lowest_score = score
	return lowest


## 穿上這件裝備時會被換下的欄（目標欄原本的裝備；會佔用盾牌欄的武器另外換下盾牌）。
static func displaced_slots(
	character: Dictionary, item: Dictionary, catalog: GearCatalog, target: String
) -> PackedStringArray:
	var result: PackedStringArray = []
	var uid: int = int(item.get(GearItem.KEY_UID, 0))
	var worn: int = uid_in(character, target)
	if worn != 0 and worn != uid:
		result.append(target)
	if catalog.blocks_shield(GearItem.base_id(item)) and uid_in(character, GearSlots.SHIELD) != 0:
		result.append(GearSlots.SHIELD)
	return result


## 穿上（直接改 character 的 equipped；成功時清掉「新取得」）。回傳 OK 或 DENY_*。
static func equip(
	account: Dictionary,
	character: Dictionary,
	uid: int,
	catalog: GearCatalog,
	worn_by_others: Dictionary = {},
	preferred: String = ""
) -> String:
	var reason: String = check_equip(account, character, uid, catalog, worn_by_others)
	if reason != OK:
		return reason
	var item: Dictionary = find(account, uid)
	var target: String = target_slot(account, character, item, catalog, preferred)
	var slots: Dictionary = equipped(character)
	for slot: String in displaced_slots(character, item, catalog, target):
		slots.erase(slot)
	# 同一件換到另一欄（飾品）。
	var previous: String = slot_of_uid(character, uid)
	if not previous.is_empty():
		slots.erase(previous)
	slots[target] = uid
	item[GearItem.KEY_NEW] = false
	return OK


## 能不能卸下（武器欄只能換）。
static func can_unequip(character: Dictionary, equip_slot: String) -> bool:
	return equip_slot != GearSlots.WEAPON and uid_in(character, equip_slot) != 0


## 卸下（回到背包）；回傳是否有改變。
static func unequip(character: Dictionary, equip_slot: String) -> bool:
	if not can_unequip(character, equip_slot):
		return false
	equipped(character).erase(equip_slot)
	return true


## 發初始裝備（每個角色一次）：發 uid、記 owner、放進倉庫並穿上。回傳是否有改變（要存帳號檔與角色檔）。
static func grant_starter_gear(
	account: Dictionary, character: Dictionary, class_data: Dictionary, generator: GearGenerator
) -> bool:
	if bool(character.get(KEY_STARTER_GRANTED, false)):
		return false
	var list: Array = storage(account)
	var next_uid: int = maxi(1, int(account.get(KEY_NEXT_UID, 1)))
	var slots: Dictionary = equipped(character)
	for item: Dictionary in generator.starter_gear(class_data):
		item[GearItem.KEY_UID] = next_uid
		item[GearItem.KEY_OWNER] = str(character.get(KEY_CHARACTER_ID, ""))
		next_uid += 1
		list.append(item)
		for slot: String in GearSlots.equip_slots_for(
			generator.catalog.slot_of(GearItem.base_id(item))
		):
			if not slots.has(slot):
				slots[slot] = int(item[GearItem.KEY_UID])
				break
	account[KEY_NEXT_UID] = next_uid
	character[KEY_STARTER_GRANTED] = true
	return true


## 進入角色時整理穿戴（主城、遠征、選角都走這裡）：倉庫裡已經沒有的裝備從裝備欄拿掉（例如帳號檔
## 遷移刪掉的武器）、還沒拿過初始裝備就發放、武器欄空著就改穿初始武器（武器欄不能空）。
## 回傳是否有改變（要存帳號檔與角色檔）。
static func prepare(
	account: Dictionary, character: Dictionary, class_data: Dictionary, generator: GearGenerator
) -> bool:
	var changed: bool = false
	var slots: Dictionary = equipped(character)
	for slot: Variant in slots.keys():
		if find(account, int(slots[slot])).is_empty():
			slots.erase(slot)
			changed = true
	if grant_starter_gear(account, character, class_data, generator):
		changed = true
	if uid_in(character, GearSlots.WEAPON) == 0:
		changed = wear_starter_weapon(account, character, generator.catalog) != 0 or changed
	return changed


## 改穿這個角色的初始武器（初始裝備不可精煉、不可販賣，一定還在）。回傳穿上的 uid（沒有時 0）。
static func wear_starter_weapon(
	account: Dictionary, character: Dictionary, catalog: GearCatalog
) -> int:
	var character_id: String = str(character.get(KEY_CHARACTER_ID, ""))
	for entry: Variant in storage(account):
		if not entry is Dictionary:
			continue
		var item: Dictionary = entry
		if (
			GearItem.is_starter(item)
			and visible_to(item, character_id)
			and catalog.slot_of(GearItem.base_id(item)) == GearSlots.WEAPON
		):
			var uid: int = int(item.get(GearItem.KEY_UID, 0))
			if equip(account, character, uid, catalog) == OK:
				return uid
	return 0


## 刪除角色時：把它的初始裝備從倉庫移除。回傳移除幾件。
static func purge_owned(account: Dictionary, character_id: String) -> int:
	if character_id.is_empty():
		return 0
	var list: Array = storage(account)
	var kept: Array = []
	for entry: Variant in list:
		if (
			entry is Dictionary
			and str((entry as Dictionary).get(GearItem.KEY_OWNER, "")) == character_id
		):
			continue
		kept.append(entry)
	var removed: int = list.size() - kept.size()
	account[KEY_STORAGE] = kept
	return removed


## 把穿著的裝備套進 stats（取代之前的所有裝備與卡片修正）：數值修正、裝備上的卡片（S1.9-05
## 只有穿著中的裝備上的卡片生效 = 只有這裡的 items；catalog.cards 是 null 時不套）、武器類別（沒有武器時
## 用職業的 default_weapon）、是否持盾。class_data：data/classes/ 的職業。
static func apply(
	stats: CharacterStats, items: Array[Dictionary], catalog: GearCatalog, class_data: Dictionary
) -> void:
	stats.block.remove_by_source_prefix(GearItem.SOURCE_PREFIX)
	stats.block.remove_by_source_prefix(CardSockets.SOURCE_PREFIX)
	stats.weapon_class = str(class_data.get("default_weapon", ""))
	stats.has_shield = false
	stats.shield_def = 0.0
	for item: Dictionary in items:
		for modifier: Modifier in GearItem.modifiers(item, catalog):
			stats.block.add_modifier(modifier)
		if catalog.cards != null:
			for modifier: Modifier in CardSockets.modifiers(item, catalog.cards):
				stats.block.add_modifier(modifier)
		var base: String = GearItem.base_id(item)
		match catalog.slot_of(base):
			GearSlots.WEAPON:
				stats.weapon_class = str(catalog.base(base).get("weapon_class", stats.weapon_class))
			GearSlots.SHIELD:
				stats.has_shield = true
				stats.shield_def = GearItem.stat_values(item, catalog).get(StatIds.DEF, 0.0)


## 全身戰備值（S1.8-01）。
static func gear_score(account: Dictionary, character: Dictionary, catalog: GearCatalog) -> float:
	return GearItem.total_gear_score(worn_items(account, character), catalog)


## 盾牌欄被會佔用盾牌欄的武器擋住、或這件已經穿在身上。
static func _check_slot(
	account: Dictionary, character: Dictionary, item: Dictionary, catalog: GearCatalog
) -> String:
	if not slot_of_uid(character, int(item.get(GearItem.KEY_UID, 0))).is_empty():
		var slots: PackedStringArray = GearSlots.equip_slots_for(
			catalog.slot_of(GearItem.base_id(item))
		)
		# 飾品可以換到另一欄；其他部位已經穿著就不用再穿。
		if slots.size() < 2:
			return DENY_ALREADY_WORN
	if catalog.slot_of(GearItem.base_id(item)) == GearSlots.SHIELD:
		var weapon: Dictionary = find(account, uid_in(character, GearSlots.WEAPON))
		if not weapon.is_empty() and catalog.blocks_shield(GearItem.base_id(weapon)):
			return DENY_SHIELD_BLOCKED
	return OK
