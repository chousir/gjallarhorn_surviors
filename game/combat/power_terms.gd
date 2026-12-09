class_name PowerTerms
extends RefCounted
## 換算項（03-formulas.md 第 3.2 節，M-51.2）：把護甲、盾 DEF、ATK 依係數換成傷害，加在「攻擊力 × 倍率」上
## （DamageCalculator.roll 的 flat_power），和攻擊力那一項吃同一份技能加成（SkillInstance.skill_scale）。
## 資料：技能的 power_terms（盾擊）、霸體的 params.thorns.power_terms（{數值 ID: 係數}）。
## 不依賴場景樹。

## 固定護甲（含霸體的暫時護甲）。
const ARMOR: String = "armor"
## 盾牌本身的 DEF（CharacterStats.shield_def）。
const SHIELD_DEF: String = "shield_def"
## 攻擊力（霸體反震的 1.2 × ATK 寫成換算項，增益技能本身沒有倍率）。
const ATK: String = "atk"
const KEY: String = "power_terms"


## 數值 ID 目前的值。
static func value(stats: CharacterStats, term: String) -> float:
	match term:
		ARMOR:
			return stats.armor()
		SHIELD_DEF:
			return stats.shield_def
		ATK:
			return stats.atk()
	push_error("[PowerTerms] 不認得的換算項：%s" % term)
	return 0.0


## terms（{數值 ID: 係數}）的換算傷害 × scale；不是字典或空的時候 0。
static func flat(stats: CharacterStats, terms: Variant, scale: float) -> float:
	if not terms is Dictionary or (terms as Dictionary).is_empty():
		return 0.0
	var table: Dictionary = terms
	var coefficients: PackedFloat32Array = []
	var values: PackedFloat32Array = []
	for term: String in table:
		coefficients.append(float(table[term]))
		values.append(value(stats, term))
	return Formulas.power_with_terms(0.0, 0.0, coefficients, values, scale)


## 技能資料的 power_terms × 技能的加成倍率（沒有換算項時 0）。
static func of_skill(skill: SkillInstance, stats: CharacterStats) -> float:
	return flat(stats, skill.data.get(KEY), skill.skill_scale)
