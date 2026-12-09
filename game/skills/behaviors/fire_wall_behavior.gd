class_name FireWallBehavior
extends SkillBehavior
## 火牆：在玩家與目標之間（離玩家 params.distance，目標更近時就放在目標身上）立起一道與連線垂直的牆，
## 由 WallManager 處理燃燒與阻擋。有詠唱時以金色預警圈標出牆的中心與長度。


func warning_radius(skill: SkillInstance) -> float:
	return skill.param("length") * 0.5


func warning_center(battle: Battle, skill: SkillInstance) -> Vector2:
	return wall_center(battle, skill, skill.locked_position)


func fire(battle: Battle, skill: SkillInstance, _target: int, at: Vector2) -> void:
	var direction: Vector2 = at - battle.motor.position
	if direction.length_squared() <= 0.0:
		direction = battle.motor.facing
	battle.walls.add(skill, wall_center(battle, skill, at), direction)


static func wall_center(battle: Battle, skill: SkillInstance, at: Vector2) -> Vector2:
	var origin: Vector2 = battle.motor.position
	var offset: Vector2 = at - origin
	var distance: float = minf(skill.param("distance"), offset.length())
	if offset.length_squared() <= 0.0:
		return origin
	return origin + offset.normalized() * distance
