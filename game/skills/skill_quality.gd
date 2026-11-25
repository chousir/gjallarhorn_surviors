class_name SkillQuality
extends RefCounted
## 新技能卡的品質加成（SX-17）加在哪裡：技能資料的 quality_stat（SkillInstance.QUALITY_*）。
## - damage：技能倍率（SkillInstance.multiplier）。
## - duration：持續時間（SkillInstance.duration）與命中時的異常狀態時間（SkillCaster.apply_statuses）。
## - strength：增益的數值（BuffBehavior）。
## 只有靜態函式。


## 品質加成的對象（資料沒寫時：有傷害的技能是 damage，其餘是 strength）。
static func stat(skill: SkillInstance) -> String:
	var fallback: String = (
		SkillInstance.QUALITY_DAMAGE
		if float(skill.data.get("base_multiplier", 0.0)) > 0.0
		else SkillInstance.QUALITY_STRENGTH
	)
	return str(skill.data.get("quality_stat", fallback))


## target 是這個技能的品質加成對象時回傳加成，否則 0。
static func bonus_for(skill: SkillInstance, target: String) -> float:
	return skill.quality_bonus if stat(skill) == target else 0.0


## 命中時的異常狀態時間倍率。
static func status_duration_scale(skill: SkillInstance) -> float:
	return 1.0 + bonus_for(skill, SkillInstance.QUALITY_DURATION)


## 增益數值的倍率。
static func strength_scale(skill: SkillInstance) -> float:
	return 1.0 + bonus_for(skill, SkillInstance.QUALITY_STRENGTH)
