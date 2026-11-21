class_name GearSlots
extends RefCounted
## 永久裝備的部位與角色的裝備欄（SX-09，WP5.1）。
##
## - 部位（slot type）：裝備基底的 slot 欄位（data/equipment_bases.json），共 7 種。
## - 裝備欄（equip slot）：角色檔 equipped 的鍵，共 8 欄；飾品有兩欄。
## - 會佔用盾牌欄的武器（基底的 blocks_shield）穿著時，盾牌欄不能裝備（WP5.3 的穿戴規則）。
## 這些 ID 一旦有存檔就不能改（角色檔的 equipped 用它們當鍵）。

const WEAPON: String = "weapon"
const HEAD: String = "head"
## 護甲欄：外觀是上衣部件（D-17）。
const ARMOR: String = "armor"
const SHIELD: String = "shield"
## 下衣欄：外觀是下衣部件（D-17；原本的「披肩」）。
const BOTTOM: String = "bottom"
const BOOTS: String = "boots"
const ACCESSORY: String = "accessory"

## 部位，依角色面板與行商分類的順序（S1.10-02）。
const SLOT_TYPES: PackedStringArray = [WEAPON, HEAD, ARMOR, SHIELD, BOTTOM, BOOTS, ACCESSORY]

const ACCESSORY_1: String = "accessory_1"
const ACCESSORY_2: String = "accessory_2"

## 角色的裝備欄（角色檔 equipped 的鍵），依顯示順序。
const EQUIP_SLOTS: PackedStringArray = [
	WEAPON, HEAD, ARMOR, SHIELD, BOTTOM, BOOTS, ACCESSORY_1, ACCESSORY_2
]


## 裝備欄可以放哪一種部位；不認得的欄位回傳空字串。
static func type_of(equip_slot: String) -> String:
	if equip_slot == ACCESSORY_1 or equip_slot == ACCESSORY_2:
		return ACCESSORY
	return equip_slot if equip_slot in SLOT_TYPES else ""


## 某種部位可以放進的裝備欄（飾品兩欄，其他一欄）。
static func equip_slots_for(slot_type: String) -> PackedStringArray:
	if slot_type == ACCESSORY:
		return PackedStringArray([ACCESSORY_1, ACCESSORY_2])
	if slot_type in SLOT_TYPES:
		return PackedStringArray([slot_type])
	return PackedStringArray()
