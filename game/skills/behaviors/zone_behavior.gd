class_name ZoneBehavior
extends SkillBehavior
## 區域：在鎖定的位置留下一個持續 duration 秒的圓形區域，每 tick_interval 秒對區域內的怪各打一下
## （由 ZoneManager 處理，同樣經由 strike 與 on_hit）。有詠唱時顯示金色預警圈。


func warning_radius(skill: SkillInstance) -> float:
	return skill.area()


func warning_center(battle: Battle, skill: SkillInstance) -> Vector2:
	return AreaBehavior.center_of(battle, skill, skill.locked_position)


func fire(battle: Battle, skill: SkillInstance, _target: int, at: Vector2) -> void:
	battle.zones.add(skill, AreaBehavior.center_of(battle, skill, at))
