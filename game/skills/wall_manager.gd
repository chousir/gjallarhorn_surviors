class_name WallManager
extends RefCounted
## 火牆：地上的一道線段（長 length、厚 thickness），持續 duration 秒。
## - 每 tick_interval 秒對身體碰到牆的怪各打一下（經由 SkillBehavior.strike；燃燒由 on_hit 套用）；
##   另外，碰到牆而身上還沒有燃燒的怪立刻挨一下（被推回去的怪不一定剛好在跳的那一刻碰到牆）。
## - 阻擋（S1.3-10）：身體碰到牆的怪，每一步都被沿牆的法線推回牠目前所在的那一側（擊退 push_distance），
##   所以從牆外走來的怪過不去；免疫擊退的怪（災主）照樣穿過。
## 數量少，用一般陣列。不依賴場景樹。

var starts: PackedVector2Array = []
var ends: PackedVector2Array = []
var half_thickness: PackedFloat32Array = []
var remaining: PackedFloat32Array = []
var tick_timers: PackedFloat32Array = []
var owners: Array[SkillInstance] = []
## 累計擋下（推回）的次數。
var total_pushes: int = 0


func count() -> int:
	return owners.size()


func add(skill: SkillInstance, center: Vector2, direction: Vector2) -> void:
	var along: Vector2 = direction.normalized().orthogonal()
	var half_length: float = skill.param("length") * skill.area_multiplier() * 0.5
	add_segment(skill, center - along * half_length, center + along * half_length)


## 直接指定兩端的一段火牆。
func add_segment(skill: SkillInstance, start: Vector2, end: Vector2) -> void:
	starts.append(start)
	ends.append(end)
	half_thickness.append(skill.param("thickness") * 0.5)
	remaining.append(skill.duration())
	tick_timers.append(0.0)
	owners.append(skill)


func remove_skill(skill_id: String) -> void:
	for k: int in range(owners.size() - 1, -1, -1):
		if owners[k].id == skill_id:
			_remove(k)


func clear() -> void:
	for k: int in range(owners.size() - 1, -1, -1):
		_remove(k)


func step(battle: Battle, delta: float) -> void:
	var k: int = 0
	while k < owners.size():
		var skill: SkillInstance = owners[k]
		var touching: PackedInt32Array = LineBehavior.targets_on_line(
			battle.enemies, starts[k], ends[k], half_thickness[k]
		)
		_block(battle, k, skill, touching)
		tick_timers[k] -= delta
		if tick_timers[k] <= 0.0:
			tick_timers[k] += maxf(skill.param("tick_interval"), 0.05)
			MapInteractables.line(battle, starts[k], ends[k], half_thickness[k], skill.id)
			for index: int in touching:
				SkillBehavior.strike(battle, skill, index)
		remaining[k] -= delta
		if remaining[k] <= 0.0:
			_remove(k)
			continue
		k += 1


## 把碰到牆的怪推回牠所在的那一側（正好在牆線上時推離玩家）。
func _block(battle: Battle, k: int, skill: SkillInstance, touching: PackedInt32Array) -> void:
	var enemies: EnemyManager = battle.enemies
	var line: Vector2 = ends[k] - starts[k]
	var normal: Vector2 = line.orthogonal().normalized()
	var player_side: float = signf(normal.dot(battle.motor.position - starts[k]))
	for index: int in touching:
		if enemies.statuses.flags[index] & EnemyStatuses.FLAG_BURN == 0:
			SkillBehavior.strike(battle, skill, index)
		var side: float = signf(normal.dot(enemies.positions[index] - starts[k]))
		if side == 0.0:
			side = -player_side if player_side != 0.0 else 1.0
		enemies.statuses.apply_knockback(
			index, enemies.types[index], normal * side, skill.param("push_distance")
		)
		total_pushes += 1


func _remove(k: int) -> void:
	starts.remove_at(k)
	ends.remove_at(k)
	half_thickness.remove_at(k)
	remaining.remove_at(k)
	tick_timers.remove_at(k)
	owners.remove_at(k)
