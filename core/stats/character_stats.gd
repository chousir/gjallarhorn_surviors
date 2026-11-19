class_name CharacterStats
extends RefCounted
## 一個角色的戰鬥數值：StatBlock（各來源的修正）+ 依 Formulas 換算的衍生數值（ATK、MATK、爆擊……）。
## 不依賴場景樹；局內與局外（角色面板）都用同一份計算。
##
## 建立時放入的基礎修正（來源種類 BASE）：
## - 六項素質：attributes。遠征時由 Arena.apply_character 換成角色檔的值（WP4.5，CharacterSheet）；
##   沒有登入角色（直接開遠征場景、headless 測試）時是 classes.json 的 default_attributes。
## - 職業基礎護甲：classes.json 的 base_armor。
## - 暫用武器：classes.json 的 starter_weapon（equipment_atk／equipment_matk），來源 ID 為
##   STARTER_WEAPON_SOURCE；階段 5 有裝備後移除。

const STARTER_WEAPON_SOURCE: String = "starter_weapon"
const CLASS_SOURCE: String = "class"
const ATTRIBUTE_SOURCE: String = "attributes"
const ATTACK_TYPE_MELEE: String = "melee"
## 技能的攻擊力來源（S1.7-07）：ATK、MATK，或兩者相加。
const SCALING_ATK: String = "atk"
const SCALING_MATK: String = "matk"
const SCALING_HYBRID: String = "hybrid"

var block: StatBlock = StatBlock.new()
## 近戰（melee）或遠程（ranged），決定 ATK 公式（03-formulas.md 第 2 節）。
var attack_type: String = ""
## 目前的武器類別（balance.json 的 weapon_classes 的 ID）與是否持盾；決定普攻間隔與技能的武器限制。
## 階段 5 有裝備後由裝備決定；之前用 classes.json 的 default_weapon／default_shield（除錯面板可切換）。
var weapon_class: String = ""
var has_shield: bool = false
## 冷卻縮減點數的上限與半值點數（balance.json 的 cooldown_points；第 4 節，D-14）。
## 技能與普攻算冷卻時讀這裡（Formulas 不讀檔）。
var cooldown_points_cap: float = 0.0
var cooldown_points_half: float = 0.0

var _base_hp: float = 0.0
var _hp_per_level: float = 0.0
var _crit_damage_base: float = 0.0
var _evasion_cap: float = 0.0
var _def_constant: float = 0.0


## class_data：classes.json 的一個職業；attributes：素質 ID → 值；balance：balance.json 的全部內容。
func _init(class_data: Dictionary, attributes: Dictionary, balance: Dictionary) -> void:
	attack_type = str(class_data.get("attack_type", ATTACK_TYPE_MELEE))
	weapon_class = str(class_data.get("default_weapon", ""))
	has_shield = bool(class_data.get("default_shield", false))
	_base_hp = float(class_data.get("base_hp", 0.0))
	_hp_per_level = float(class_data.get("hp_per_base_level", 0.0))
	var combat: Dictionary = _section(balance, "combat_stats")
	_crit_damage_base = float(combat.get("crit_damage_base", 1.0))
	_evasion_cap = float(combat.get("evasion_cap", 0.0))
	_def_constant = float(combat.get("def_constant", 1.0))
	var cooldown_points: Dictionary = _section(balance, "cooldown_points")
	cooldown_points_cap = float(cooldown_points.get("cap", 0.0))
	cooldown_points_half = float(cooldown_points.get("half_points", 0.0))
	for stat_id: StringName in StatIds.ATTRIBUTES:
		block.add_modifier(
			Modifier.flat(
				stat_id,
				float(attributes.get(String(stat_id), 0.0)),
				ATTRIBUTE_SOURCE,
				Modifier.SourceKind.ATTRIBUTE
			)
		)
	block.add_modifier(
		Modifier.flat(StatIds.ARMOR, float(class_data.get("base_armor", 0.0)), CLASS_SOURCE)
	)
	var weapon: Variant = class_data.get("starter_weapon", {})
	if weapon is Dictionary:
		for key: String in weapon as Dictionary:
			block.add_modifier(
				Modifier.flat(
					StringName(key),
					float((weapon as Dictionary)[key]),
					STARTER_WEAPON_SOURCE,
					Modifier.SourceKind.EQUIPMENT
				)
			)


## 職業資料的預設素質：創角的推薦配點，也是沒有登入角色時（直接開遠征場景、測試）的素質。
static func default_attributes(class_data: Dictionary) -> Dictionary:
	var attributes: Variant = class_data.get("default_attributes", {})
	return attributes if attributes is Dictionary else {}


func attribute(stat_id: StringName) -> float:
	return block.value_of(stat_id)


## ATK（第 2 節）：近戰 = 裝備 ATK + 3 × STR；遠程 = 裝備 ATK + STR + 3 × DEX。
func atk() -> float:
	var equipment: float = block.value_of(StatIds.EQUIPMENT_ATK)
	if attack_type == ATTACK_TYPE_MELEE:
		return Formulas.melee_atk(equipment, attribute(StatIds.STR))
	return Formulas.ranged_atk(equipment, attribute(StatIds.STR), attribute(StatIds.DEX))


## MATK = 裝備 MATK + 3 × INT。
func matk() -> float:
	return Formulas.matk(block.value_of(StatIds.EQUIPMENT_MATK), attribute(StatIds.INT))


## 技能的基礎攻擊力（S1.7-07）：scaling 為 atk、matk 或 hybrid（兩者相加）。
func base_power(scaling: String) -> float:
	match scaling:
		SCALING_ATK:
			return atk()
		SCALING_MATK:
			return matk()
		SCALING_HYBRID:
			return atk() + matk()
	push_error("[CharacterStats] 不認得的攻擊力來源：%s" % scaling)
	return 0.0


## 傷害加成（第 3 節的「加總的傷害加成」，0.1 = +10%）。
## 給了 scaling 時再加上那一類傷害的加成（一般神祇摩迪、密米爾，WP3B.3）：以 MATK 計算的是魔法傷害，
## 以 ATK 或兩者相加計算的是物理傷害（和 DamageCalculator 的傷害類型同一種分法）。
func damage_bonus(scaling: String = "") -> float:
	var total: float = block.value_of(StatIds.DAMAGE_BONUS)
	if scaling == SCALING_MATK:
		total += block.value_of(StatIds.MAGICAL_DAMAGE_BONUS)
	elif not scaling.is_empty():
		total += block.value_of(StatIds.PHYSICAL_DAMAGE_BONUS)
	return total


## 急速 = AGI 換算 + 其他來源。
func haste() -> float:
	return Formulas.haste_from_agi(attribute(StatIds.AGI)) + block.value_of(StatIds.HASTE)


func cast_speed() -> float:
	return block.value_of(StatIds.CAST_SPEED)


func crit_rate() -> float:
	return Formulas.crit_rate(attribute(StatIds.LUK), block.value_of(StatIds.CRIT_BONUS))


## 爆擊傷害倍率 = 基礎（balance.json）+ 各來源加成。
func crit_damage() -> float:
	return _crit_damage_base + block.value_of(StatIds.CRIT_DAMAGE_BONUS)


func double_cast_rate() -> float:
	return Formulas.double_cast_rate(
		attribute(StatIds.DEX), attribute(StatIds.LUK), block.value_of(StatIds.DOUBLE_CAST_BONUS)
	)


func evasion_rate() -> float:
	return Formulas.evasion_rate(
		attribute(StatIds.AGI),
		attribute(StatIds.LUK),
		block.value_of(StatIds.EVASION_BONUS),
		_evasion_cap
	)


## 最大 HP（第 8 節）。
func max_hp(base_level: int, run_level: int) -> float:
	return Formulas.max_hp(
		_base_hp,
		_hp_per_level,
		base_level,
		block.value_of(StatIds.HP_FLAT),
		attribute(StatIds.VIT),
		block.value_of(StatIds.HP_PCT),
		run_level
	)


func armor() -> float:
	return block.value_of(StatIds.ARMOR)


func damage_reduction() -> float:
	return block.value_of(StatIds.DAMAGE_REDUCTION)


func def_percent() -> float:
	return Formulas.def_percent(block.value_of(StatIds.DEF), _def_constant)


## 自然回復（HP／秒）。
func regen() -> float:
	return Formulas.natural_regen(attribute(StatIds.VIT), block.value_of(StatIds.REGEN_BONUS))


## 治療量倍率（烤肉等）。
func heal_multiplier() -> float:
	return Formulas.heal_multiplier(attribute(StatIds.VIT))


## 吸血比例（造成傷害的這個比例回復成 HP）。
func lifesteal() -> float:
	return block.value_of(StatIds.LIFESTEAL)


## 只是「各來源相加」的數值（局內道具的發現率、持續傷害、範圍、經驗、碎銀、近戰射程、定時回復；
## WP3.2）：比例，0.1 = +10%。
func bonus(stat_id: StringName) -> float:
	return block.value_of(stat_id)


static func _section(balance: Dictionary, key: String) -> Dictionary:
	var section: Variant = balance.get(key, {})
	return section if section is Dictionary else {}
