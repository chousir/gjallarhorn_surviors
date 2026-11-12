class_name ControlBehavior
extends AreaBehavior
## 控制：範圍行為，主要效果是 on_hit 的控制狀態（凍結、暈眩、緩速、易傷、擊退）。
## 和範圍唯一的差別是：以玩家為中心時，要有怪進入「效果範圍」才出手（不然放了也打不到人）。


func find_target(battle: Battle, skill: SkillInstance) -> int:
	var reach: float = skill.reach()
	if str(skill.param_value("center")) == CENTER_SELF:
		reach = minf(reach, skill.area())
	return Targeting.best_target(battle.enemies, battle.motor.position, reach)
