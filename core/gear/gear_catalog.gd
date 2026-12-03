class_name GearCatalog
extends RefCounted
## 永久裝備的資料（S1.9-01～04、SX-09～10）：基底、詞綴池、品質的詞綴結構、平衡區段 gear。
## 不依賴場景樹；資料由呼叫端傳入（遊戲裡用 from_game_data），所以可以直接測試。
##
## - 基底（data/equipment/ 的 bases）：id、slot（GearSlots 的部位）、class（空字串 = 兩職業都能穿）、
##   weapon_class（武器才有，平衡區段 weapon_classes 的鍵）、stat（基礎數值的 StatIds）、
##   min／max（Tier 1 的範圍，整數）、blocks_shield（會佔用盾牌欄的武器）。
## - 詞綴（data/equipment/affixes.json 的 legacy.affixes；沒有 legacy 時讀最上層）：id、
##   group（main／offense／defense／legendary）、stat、min／max（Tier 1 的範圍）、step（取值的間隔）、
##   可選 classes（限定職業）、slots（限定部位）、weapon_classes（部位是武器時，限定武器類別）、
##   tier_scaled（false = 不隨階級成長）。
## - 品質的詞綴結構（legacy.quality_structure）：每種品質的主要素質數、攻擊類數、防禦類數、有沒有傳說詞綴。

const GROUP_MAIN: String = "main"
const GROUP_OFFENSE: String = "offense"
const GROUP_DEFENSE: String = "defense"
const GROUP_LEGENDARY: String = "legendary"

## 基底 ID → 資料，依檔案順序。
var bases: Dictionary[String, Dictionary] = {}
## 詞綴，依檔案順序。
var affixes: Array[Dictionary] = []
## 品質序號（0～4）→ 詞綴結構。
var quality_structure: Array[Dictionary] = []
## 平衡區段 gear 區段。
var config: Dictionary = {}
## 魔物卡片的資料（from_game_data 會填）。null = 不套卡片的效果（直接建立的測試資料）。
var cards: CardCatalog = null

## 職業 ID → 傳說詞綴可以指定的技能（有傷害倍率、不是普攻），依技能 ID 排序。
var _legendary_skills: Dictionary[String, PackedStringArray] = {}


## bases_data：data/equipment/ 的 bases；affixes_data：data/equipment/affixes.json；gear_config：平衡區段 的
## gear；skills：技能 ID → 技能資料；classes：data/classes/ 的職業清單（用來排除普攻）。
func _init(
	bases_data: Dictionary,
	affixes_data: Dictionary,
	gear_config: Dictionary,
	skills: Dictionary,
	classes: Array
) -> void:
	for entry: Variant in bases_data.get("bases", []):
		if entry is Dictionary:
			bases[str((entry as Dictionary).get("id", ""))] = entry
	var legacy: Dictionary = affixes_data.get("legacy", affixes_data)
	for entry: Variant in legacy.get("affixes", []):
		if entry is Dictionary:
			affixes.append(entry)
	for entry: Variant in legacy.get("quality_structure", []):
		if entry is Dictionary:
			quality_structure.append(entry)
	config = gear_config
	_build_legendary_skills(skills, classes)


static func from_game_data() -> GearCatalog:
	var catalog: GearCatalog = GearCatalog.new(
		GameData.equipment_bases,
		GameData.equipment_affixes,
		GameData.get_balance_section("gear"),
		GameData.skills,
		GameData.classes
	)
	catalog.cards = CardCatalog.from_game_data()
	return catalog


func has_base(base_id: String) -> bool:
	return bases.has(base_id)


func base(base_id: String) -> Dictionary:
	return bases.get(base_id, {})


## 基底的部位（GearSlots.SLOT_TYPES 之一）。
func slot_of(base_id: String) -> String:
	return str(base(base_id).get("slot", ""))


## 基底限定的職業；空字串 = 兩職業都能穿。
func class_of(base_id: String) -> String:
	return str(base(base_id).get("class", ""))


## 這個職業能不能穿這個基底（D-17：裝備只標示哪個職業能穿）。
func is_wearable(base_id: String, class_id: String) -> bool:
	if not has_base(base_id):
		return false
	var owner: String = class_of(base_id)
	return owner.is_empty() or owner == class_id


## 會佔用盾牌欄的武器（雙手武器與魔法師的武器）。
func blocks_shield(base_id: String) -> bool:
	return bool(base(base_id).get("blocks_shield", false))


## 某部位、某職業能穿的基底（依檔案順序）；class_id 為空時列出全部。
func bases_for(slot_type: String, class_id: String = "") -> PackedStringArray:
	var result: PackedStringArray = []
	for base_id: String in bases:
		if slot_of(base_id) != slot_type:
			continue
		if class_id.is_empty() or is_wearable(base_id, class_id):
			result.append(base_id)
	return result


## 階級總數（03-formulas.md 第 16 節）。
func tier_count() -> int:
	return int(config.get("tier_count", 1))


func quality_count() -> int:
	return quality_structure.size()


## 品質的戰備值係數（第 16 節）。
func quality_coefficient(quality: int) -> float:
	return float(_config_list("quality_gs_coefficients", quality, 1.0))


## 品質的卡片插槽數（第 16 節）。
func card_slots(quality: int) -> int:
	return int(_config_list("card_slots", quality, 0))


## 品質的詞綴結構：{main, offense, defense, legendary}。
func structure(quality: int) -> Dictionary:
	if quality < 0 or quality >= quality_structure.size():
		return {}
	return quality_structure[quality]


## 某個基底在某職業下可以抽的詞綴（依檔案順序）。class_id：基底限定的職業優先；
## 兩職業都能穿的基底用呼叫端給的職業；兩者都沒有時不過濾職業。
func affix_candidates(group: String, base_id: String, class_id: String) -> Array[Dictionary]:
	var owner: String = effective_class(base_id, class_id)
	var slot_type: String = slot_of(base_id)
	var weapon_class: String = str(base(base_id).get("weapon_class", ""))
	var result: Array[Dictionary] = []
	for affix: Dictionary in affixes:
		if str(affix.get("group", "")) != group:
			continue
		if not owner.is_empty() and not _list_allows(affix, "classes", owner):
			continue
		if not _list_allows(affix, "slots", slot_type):
			continue
		if (
			slot_type == GearSlots.WEAPON
			and not _list_allows(affix, "weapon_classes", weapon_class)
		):
			continue
		result.append(affix)
	return result


## 決定詞綴的職業：基底限定的職業，否則用呼叫端給的。
func effective_class(base_id: String, class_id: String) -> String:
	var owner: String = class_of(base_id)
	return owner if not owner.is_empty() else class_id


## 傳說詞綴可以指定的技能；class_id 為空時是所有職業的合併。
func legendary_skills(class_id: String) -> PackedStringArray:
	if not class_id.is_empty():
		return _legendary_skills.get(class_id, PackedStringArray())
	var result: PackedStringArray = []
	for owner: String in _legendary_skills:
		result.append_array(_legendary_skills[owner])
	return result


## 傳說詞綴的設定（group = legendary 的第一筆）。
func legendary_affix() -> Dictionary:
	for affix: Dictionary in affixes:
		if str(affix.get("group", "")) == GROUP_LEGENDARY:
			return affix
	return {}


func _build_legendary_skills(skills: Dictionary, classes: Array) -> void:
	var basic_attacks: Dictionary[String, bool] = {}
	for entry: Variant in classes:
		if entry is Dictionary:
			basic_attacks[str((entry as Dictionary).get("basic_attack", ""))] = true
	var ids: Array = skills.keys()
	ids.sort()
	for skill_id: Variant in ids:
		var skill: Dictionary = skills[skill_id]
		if basic_attacks.has(str(skill_id)) or float(skill.get("base_multiplier", 0.0)) <= 0.0:
			continue
		var owner: String = str(skill.get("class", ""))
		if not _legendary_skills.has(owner):
			_legendary_skills[owner] = PackedStringArray()
		_legendary_skills[owner].append(str(skill_id))


func _config_list(key: String, index: int, fallback: Variant) -> Variant:
	var values: Variant = config.get(key, [])
	if values is Array and index >= 0 and index < (values as Array).size():
		return values[index]
	return fallback


## 詞綴的限定清單（classes／slots／weapon_classes）：沒有寫 = 不限定。
static func _list_allows(affix: Dictionary, key: String, value: String) -> bool:
	var allowed: Variant = affix.get(key)
	if not allowed is Array:
		return true
	return value in (allowed as Array)
