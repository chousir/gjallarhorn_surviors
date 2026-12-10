class_name TalentLoadout
extends RefCounted
## 一份配點換成的效果（07-talents.md 第 3、4 節）：遠征時由 Battle.apply_talents 套用，角色面板用來顯示
## 「未生效」。不依賴場景樹。
##
## 節點效果的種類（data/talents/ 的 effects[].type；數值 = per_level × 等級，有 values 表時是 values[等級 − 1]）：
## - stat：數值修正（Modifier，來源 talent:<節點>、種類 TALENT）。有 condition 的另外列在 conditional，
##   由戰鬥中的 TalentRuntime 在條件成立時才加上（M2：low_hp = HP 低於門檻、buff:<技能> = 那個增益生效中）。
## - skill：學會一個主動技能（綠框；進入本局卡池，S1.3-06）。
## - passive：普攻的被動（橫掃），等級 = 節點等級。
## - skill_affix：某個技能的詞條（M3；和升級卡的詞條相加，但不算張數）。
## - on_hit：某個技能命中效果的加成（M4；已有那種狀態就把欄位加上，沒有就新增一筆）。
## - crit_status：某個技能（含普攻）的直接命中爆擊時，以這個機率上 1 層持續傷害（嗜血撕裂；TalentRuntime）。
## - basic_element：普攻改成這個屬性（火矢／冰矢普攻；普攻 ID 不變）。依資料順序後面的蓋掉前面的
##   （火、冰兩個節點都在第 6 列，各要 26 點，50 點內不會同時點到）。
## - keystone：金框（K1～K4），參數原樣交給 TalentRuntime。
## 武器限制（M1，S1.3-08）：節點的 weapon 是武器類別（one_hand_sword、two_hand_sword、staff）或 shield
## （持盾）；不符合時整個節點不產生任何效果，列在 inactive。

const TYPE_STAT: String = "stat"
const TYPE_SKILL: String = "skill"
const TYPE_PASSIVE: String = "passive"
const TYPE_SKILL_AFFIX: String = "skill_affix"
const TYPE_ON_HIT: String = "on_hit"
const TYPE_CRIT_STATUS: String = "crit_status"
const TYPE_KEYSTONE: String = "keystone"
const TYPE_BASIC_ELEMENT: String = "basic_element"
const WEAPON_SHIELD: String = "shield"
const CONDITION_LOW_HP: String = "low_hp"
const CONDITION_BUFF_PREFIX: String = "buff:"
const SOURCE_PREFIX: String = "talent:"
const KIND_IDS: Dictionary[String, Modifier.Kind] = {
	"flat": Modifier.Kind.FLAT, "add_pct": Modifier.Kind.ADD_PCT, "mult": Modifier.Kind.MULT
}

## 綠框學會的技能（依資料順序）。
var unlocked_skills: PackedStringArray = []
## 普攻的被動：被動 ID → 等級。
var passives: Dictionary = {}
## 沒有條件的數值修正。
var modifiers: Array[Modifier] = []
## 有條件的數值修正：{condition, modifier}。
var conditional: Array[Dictionary] = []
## 技能 ID → {詞條 ID → 數值}。
var skill_affixes: Dictionary = {}
## 技能 ID → [{status, field, value}]。
var on_hit: Dictionary = {}
## 技能 ID → [{status, chance}]（crit_status）。
var crit_statuses: Dictionary = {}
## 普攻的屬性 ID（basic_element；空字串 = 不改）。
var basic_element: String = ""
## 金框：keystone ID → 效果資料。
var keystones: Dictionary = {}
## 因為武器不符而沒有生效的節點（有投入點數的）。
var inactive: PackedStringArray = []


## tree：職業的天賦樹；allocation：節點 ID → 等級；weapon_class、has_shield：目前的裝備。
static func build(
	tree: TalentTree, allocation: Dictionary, weapon_class: String, has_shield: bool
) -> TalentLoadout:
	var loadout: TalentLoadout = TalentLoadout.new()
	for node_id: String in tree.nodes:
		var level: int = mini(tree.level_of(allocation, node_id), tree.max_of(node_id))
		if level <= 0:
			continue
		var node: Dictionary = tree.nodes[node_id]
		if not node_active(node, weapon_class, has_shield):
			loadout.inactive.append(node_id)
			continue
		for effect: Variant in node.get("effects", []):
			if effect is Dictionary:
				loadout._add_effect(node_id, effect, level)
	return loadout


## 這個節點在目前的裝備下是否生效（M1）。
static func node_active(node: Dictionary, weapon_class: String, has_shield: bool) -> bool:
	var weapon: String = str(node.get("weapon", ""))
	if weapon.is_empty():
		return true
	if weapon == WEAPON_SHIELD:
		return has_shield
	return weapon == weapon_class


## 效果在 level 級時的數值。
static func effect_value(effect: Dictionary, level: int) -> float:
	var table: Variant = effect.get("values")
	if table is Array and not (table as Array).is_empty():
		return float(table[clampi(level, 1, (table as Array).size()) - 1])
	return float(effect.get("per_level", 0.0)) * float(level)


## 這個條件目前是否成立：hp_ratio = HP ÷ 最大 HP；active_buffs：生效中的增益技能 ID；
## forced_low：不論 HP 都算殘血（狂戰怒吼期間，TalentRuntime）。
static func condition_met(
	condition: String,
	hp_ratio: float,
	low_hp_threshold: float,
	active_buffs: PackedStringArray,
	forced_low: bool = false
) -> bool:
	if condition == CONDITION_LOW_HP:
		return forced_low or hp_ratio < low_hp_threshold
	if condition.begins_with(CONDITION_BUFF_PREFIX):
		return active_buffs.has(condition.substr(CONDITION_BUFF_PREFIX.length()))
	return false


## 技能資料加上天賦的命中效果（M4）：回傳新的資料（不改原本的）；沒有加成時原樣回傳。
func patch_skill_data(data: Dictionary) -> Dictionary:
	var skill_id: String = str(data.get("id", ""))
	if not on_hit.has(skill_id):
		return data
	var result: Dictionary = data.duplicate(true)
	var list: Array = result.get("on_hit", []) if result.get("on_hit") is Array else []
	for tweak: Dictionary in on_hit[skill_id]:
		var status: String = str(tweak["status"])
		var field: String = str(tweak["field"])
		var found: bool = false
		for entry: Variant in list:
			if entry is Dictionary and str((entry as Dictionary).get("status", "")) == status:
				var spec: Dictionary = entry
				spec[field] = float(spec.get(field, 0.0)) + float(tweak["value"])
				found = true
				break
		if not found:
			list.append({"status": status, field: float(tweak["value"])})
	result["on_hit"] = list
	return result


## 某個技能的天賦詞條（沒有時空字典）。
func affixes_for(skill_id: String) -> Dictionary:
	return skill_affixes.get(skill_id, {})


func has_keystone(keystone_id: String) -> bool:
	return keystones.has(keystone_id)


func keystone(keystone_id: String) -> Dictionary:
	return keystones.get(keystone_id, {})


func _add_effect(node_id: String, effect: Dictionary, level: int) -> void:
	var value: float = effect_value(effect, level)
	match str(effect.get("type", "")):
		TYPE_STAT:
			var modifier: Modifier = Modifier.new(
				StringName(str(effect.get("stat", ""))),
				KIND_IDS.get(str(effect.get("kind", "flat")), Modifier.Kind.FLAT),
				value,
				SOURCE_PREFIX + node_id,
				Modifier.SourceKind.TALENT
			)
			var condition: String = str(effect.get("condition", ""))
			if condition.is_empty():
				modifiers.append(modifier)
			else:
				conditional.append({"condition": condition, "modifier": modifier})
		TYPE_SKILL:
			var skill_id: String = str(effect.get("skill", ""))
			if not unlocked_skills.has(skill_id):
				unlocked_skills.append(skill_id)
		TYPE_PASSIVE:
			passives[str(effect.get("passive", ""))] = level
		TYPE_SKILL_AFFIX:
			var skill: String = str(effect.get("skill", ""))
			var affixes: Dictionary = skill_affixes.get(skill, {})
			var affix: String = str(effect.get("affix", ""))
			affixes[affix] = float(affixes.get(affix, 0.0)) + value
			skill_affixes[skill] = affixes
		TYPE_ON_HIT:
			var target: String = str(effect.get("skill", ""))
			var tweaks: Array = on_hit.get(target, [])
			(
				tweaks
				. append(
					{
						"status": str(effect.get("status", "")),
						"field": str(effect.get("field", "")),
						"value": value,
					}
				)
			)
			on_hit[target] = tweaks
		TYPE_CRIT_STATUS:
			var by_skill: String = str(effect.get("skill", ""))
			var procs: Array = crit_statuses.get(by_skill, [])
			procs.append({"status": str(effect.get("status", "")), "chance": value})
			crit_statuses[by_skill] = procs
		TYPE_KEYSTONE:
			keystones[str(effect.get("keystone", ""))] = effect
		TYPE_BASIC_ELEMENT:
			basic_element = str(effect.get("element", ""))
