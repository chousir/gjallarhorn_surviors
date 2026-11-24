class_name StartSkill
extends RefCounted
## 出發前選的起手技能（07-talents.md 第 9 節，6.1 定案 B 案）：開局就在技能欄第 1 格、等級 1。
## 可選的是職業的基礎技能（SX-03，不含普攻）加上已確定學會的綠框技能，去掉目前的裝備放不出來的
## （R6：長矛貫刺要穿長矛、盾牌猛擊要持盾）。角色檔的 start_skill 記住上次選的；空的或已經不能選時
## 用職業的 default_start_skill。不依賴場景樹（技能表、職業資料由呼叫端給）。

## 角色檔的欄位（SaveSchema.CHARACTER_FIELDS；讀檔時補空字串，不需要遷移）。
const KEY: String = "start_skill"
## 職業資料的欄位：沒有選過時的預設。
const DEFAULT_KEY: String = "default_start_skill"
## 命令列 --start-skill=none：不帶。
const NONE: String = "none"
const BASIC_ATTACK_BEHAVIOR: String = "basic_attack"


## 目前的裝備能不能施放這個技能（升級卡池也用這條，DraftPool._castable）。
static func castable(skill: Dictionary, weapon_class: String, has_shield: bool) -> bool:
	var weapons: Array = skill.get("requires_weapon", [])
	if not weapons.is_empty() and not weapons.has(weapon_class):
		return false
	return not (bool(skill.get("requires_shield", false)) and not has_shield)


## 可選的起手技能：class_id 的基礎技能（依 ID 排序）在前，接著 unlocked 的順序；都要放得出來。
static func options(
	class_id: String,
	skill_table: Dictionary,
	unlocked: PackedStringArray,
	weapon_class: String,
	has_shield: bool
) -> PackedStringArray:
	var basics: PackedStringArray = []
	for skill_id: Variant in skill_table:
		var data: Dictionary = skill_table[skill_id]
		if str(data.get("class", "")) != class_id:
			continue
		if str(data.get("behavior", "")) == BASIC_ATTACK_BEHAVIOR:
			continue
		if bool(data.get("is_basic_skill", false)) and castable(data, weapon_class, has_shield):
			basics.append(str(skill_id))
	basics.sort()
	var result: PackedStringArray = basics
	for skill_id: String in unlocked:
		var data: Dictionary = skill_table.get(skill_id, {})
		if data.is_empty() or result.has(skill_id):
			continue
		if str(data.get("class", "")) == class_id and castable(data, weapon_class, has_shield):
			result.append(skill_id)
	return result


## 角色可選的起手技能：綠框來自角色檔已確定的天賦（不合法的配點當作全部重置，同遠征的 sanitize）；
## 沒有天賦資料的職業用 data/classes/ 的 pre_talent_unlocked_skills。不改 character。
static func options_for_character(
	character: Dictionary,
	class_data: Dictionary,
	skill_table: Dictionary,
	weapon_class: String,
	has_shield: bool
) -> PackedStringArray:
	var class_id: String = str(class_data.get("id", ""))
	var unlocked: PackedStringArray = []
	var tree: TalentTree = TalentTree.from_game_data(class_id)
	if tree.nodes.is_empty():
		for skill_id: Variant in class_data.get("pre_talent_unlocked_skills", []):
			unlocked.append(str(skill_id))
	else:
		var copy: Dictionary = character.duplicate(true)
		tree.sanitize(copy)
		unlocked = (
			TalentLoadout
			. build(tree, TalentTree.talents_of(copy), weapon_class, has_shield)
			. unlocked_skills
		)
	return options(class_id, skill_table, unlocked, weapon_class, has_shield)


## 這一場用哪一個：chosen 在 choices 裡就用它，否則職業預設（在 choices 裡時），否則第一個；
## choices 是空的時回傳空字串。
static func resolve(chosen: String, choices: PackedStringArray, default_id: String) -> String:
	if choices.has(chosen):
		return chosen
	if choices.has(default_id):
		return default_id
	return choices[0] if not choices.is_empty() else ""


## 角色檔記住的起手技能（沒有時空字串）。
static func saved_of(character: Dictionary) -> String:
	return str(character.get(KEY, ""))
