class_name LineBehavior
extends SingleTargetBehavior
## 直線貫穿（長矛貫刺）：從玩家朝目標刺出一條長 = 射程、寬 = params.width 的直線，
## 身體碰到這條線的怪各打一下（每個目標各自判定爆擊）。和單體的差別只有「打誰」。
## 直線在碰到的第一個障礙物處截斷，而且只打從玩家看得到的怪（D-10）。
## 灰盒特效：一道從玩家到線末端的光。


func fire(battle: Battle, skill: SkillInstance, target: int, at: Vector2) -> void:
	var origin: Vector2 = battle.motor.position
	var aim_at: Vector2 = battle.enemies.positions[target] if target != EnemyManager.NONE else at
	var forward: Vector2 = aim_at - origin
	if forward.length_squared() <= 0.0:
		forward = battle.motor.facing
	# 視線（D-10）：直線在碰到的第一個障礙物處截斷。
	var tip: Vector2 = battle.map.sight_end(origin, origin + forward.normalized() * skill.reach())
	var half_width: float = skill.param("width") * 0.5
	battle.effects.add_line(origin, tip, effect_color(skill))
	# 直線有寬度，截斷處的寬度仍可能碰到薄牆後面的怪，所以另外要求從玩家看得到。
	MapInteractables.line(battle, origin, tip, half_width, skill.id)
	var on_line: PackedInt32Array = targets_on_line(battle.enemies, origin, tip, half_width)
	var reach: float = origin.distance_to(tip) + half_width
	for index: int in Targeting.visible_only(battle.enemies, origin, reach, on_line):
		strike(battle, skill, index)


## 身體（半徑）碰到線段 from–to（加上 half_width）的所有活著的怪物。
static func targets_on_line(
	enemies: EnemyManager, from: Vector2, to: Vector2, half_width: float
) -> PackedInt32Array:
	var result: PackedInt32Array = []
	var middle: Vector2 = (from + to) * 0.5
	var reach: float = from.distance_to(to) * 0.5 + half_width
	for index: int in enemies.query_circle(middle, reach):
		var center: Vector2 = enemies.positions[index]
		var closest: Vector2 = Geometry2D.get_closest_point_to_segment(center, from, to)
		var limit: float = enemies.radii[index] + half_width
		if closest.distance_squared_to(center) <= limit * limit:
			result.append(index)
	return result
