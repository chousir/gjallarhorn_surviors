class_name AreaBehavior
extends SkillBehavior
## 範圍：在一個圓內的所有怪物各打一下。圓心依資料 params.center：self = 發動當下的玩家位置，
## 其他 = 鎖定的位置。有詠唱時顯示金色預警圈（S1.4-08）。倍率為 0 時不造成傷害、只套用 on_hit
## （純控制技能）。灰盒特效：一個圓。

const CENTER_SELF: String = "self"


func warning_radius(skill: SkillInstance) -> float:
	return skill.area()


func warning_center(battle: Battle, skill: SkillInstance) -> Vector2:
	return center_of(battle, skill, skill.locked_position)


func fire(battle: Battle, skill: SkillInstance, _target: int, at: Vector2) -> void:
	var center: Vector2 = center_of(battle, skill, at)
	var radius: float = skill.area()
	battle.effects.add_ring(center, radius, effect_color(skill))
	for index: int in battle.enemies.query_circle(center, radius):
		if skill.multiplier() > 0.0:
			strike(battle, skill, index)
		else:
			battle.skills.apply_statuses(battle, skill, index, 0.0)


static func center_of(battle: Battle, skill: SkillInstance, at: Vector2) -> Vector2:
	var center: Variant = skill.param_value("center")
	return battle.motor.position if str(center) == CENTER_SELF else at
