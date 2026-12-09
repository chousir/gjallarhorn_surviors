class_name SkillBehavior
extends RefCounted
## 技能行為的基底（04-architecture.md 第 7 節）。每個行為基底對應一種標籤（單體、多目標、投射物、範圍、控制、
## 區域、環繞、增益）；個別技能只靠資料（data/skills/<職業>/<id>.json）調整，需要特殊規則時再繼承覆寫。
##
## 施放流程由 SkillCaster 負責（冷卻 → 索敵 → 詠唱與鎖定 → 發動 → 二重詠唱 → 冷卻），行為只回答：
## - find_target：要不要出手、打誰（預設：以玩家為中心、射程內最優先的目標，S1.4-06、S1.4-09）。
## - warning_radius／warning_center：詠唱時的範圍預警（S1.4-08；0 = 不顯示）。
## - fire：發動。所有傷害都經由 strike（DamageCalculator + HitLog，帶技能 ID）；命中時的異常狀態由
##   SkillCaster 依資料的 on_hit 統一套用，行為不必處理。
## - step：持續性的效果（增益倒數等）。
## 不依賴場景樹。


func find_target(battle: Battle, skill: SkillInstance) -> int:
	return Targeting.best_target(battle.enemies, battle.motor.position, skill.reach())


## 詠唱時顯示的預警半徑（0 = 不顯示）。
func warning_radius(_skill: SkillInstance) -> float:
	return 0.0


func warning_center(_battle: Battle, skill: SkillInstance) -> Vector2:
	return skill.locked_position


## 發動。target：鎖定目標目前的索引（詠唱期間死亡時為 EnemyManager.NONE）；at：鎖定的位置。
func fire(_battle: Battle, _skill: SkillInstance, _target: int, _at: Vector2) -> void:
	pass


## 二重詠唱時是否再發動一次【提案：增益與環繞不重複發動】。
func allows_double_cast() -> bool:
	return true


## 每一步（在 SkillCaster.step 中，對每個技能呼叫一次）。
func step(_battle: Battle, _skill: SkillInstance, _delta: float) -> void:
	pass


## 用這個技能的倍率打一下（含爆擊判定），記在技能 ID 底下。回傳是否打中（怪物還活著）。
static func strike(battle: Battle, skill: SkillInstance, index: int) -> bool:
	var amount: float = battle.calculator.roll(
		skill.scaling(),
		skill.multiplier(),
		skill.crit_bonus(),
		skill.crit_damage_bonus(),
		PowerTerms.of_skill(skill, battle.stats)
	)
	return battle.hits.strike(
		battle.enemies,
		index,
		amount,
		skill.id,
		battle.calculator.last_crit,
		battle.calculator.last_type,
		skill.element,
		battle.calculator.last_crit_multiplier
	)


## 同 strike，但回傳實際打掉的 HP（不含溢出；沒打中為 0），吸血類技能用。
static func strike_amount(battle: Battle, skill: SkillInstance, index: int) -> float:
	if not strike(battle, skill, index):
		return 0.0
	return battle.hits.dealt[battle.hits.size() - 1]


## 技能的灰盒特效顏色（資料的 greybox_color）。
static func effect_color(skill: SkillInstance) -> Color:
	return Color(str(skill.data.get("greybox_color", "ffffff")))
