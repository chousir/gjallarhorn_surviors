class_name OrbitManager
extends RefCounted
## 環繞物（環繞火焰等）：每個啟動中的環繞技能有 count 顆，以 orbit_radius 繞著玩家、每秒轉
## angular_speed 弧度（速度詞條加快），每 tick_interval 秒對碰到的怪（身體與環繞物重疊）各打一下。
## 同一技能再次啟動只重新計時並更新數量。位置每一步重算（供顯示與命中）。不依賴場景樹。

var owners: Array[SkillInstance] = []
var angles: PackedFloat32Array = []
var remaining: PackedFloat32Array = []
var tick_timers: PackedFloat32Array = []
## 這一步所有環繞物的位置與半徑（依 owners 的順序排列）。
var positions: PackedVector2Array = []
var orb_radii: PackedFloat32Array = []


func activate(skill: SkillInstance) -> void:
	var k: int = owners.find(skill)
	if k < 0:
		owners.append(skill)
		angles.append(0.0)
		remaining.append(0.0)
		tick_timers.append(0.0)
		k = owners.size() - 1
	remaining[k] = skill.duration()
	skill.effect_remaining = skill.duration()


func remove_skill(skill_id: String) -> void:
	for k: int in range(owners.size() - 1, -1, -1):
		if owners[k].id == skill_id:
			_remove(k)


func clear() -> void:
	for k: int in range(owners.size() - 1, -1, -1):
		_remove(k)


func step(battle: Battle, delta: float) -> void:
	positions.clear()
	orb_radii.clear()
	var center: Vector2 = battle.motor.position
	var k: int = 0
	while k < owners.size():
		var skill: SkillInstance = owners[k]
		remaining[k] -= delta
		skill.effect_remaining = maxf(0.0, remaining[k])
		if remaining[k] <= 0.0:
			_remove(k)
			continue
		angles[k] = fposmod(
			(
				angles[k]
				+ (
					skill.param("angular_speed")
					* (1.0 + skill.affix(SkillInstance.AFFIX_SPEED))
					* delta
				)
			),
			TAU
		)
		var amount: int = skill.count()
		var orbit_radius: float = skill.param("orbit_radius") * skill.area_multiplier()
		var radius: float = skill.area()
		var start: int = positions.size()
		for orb: int in amount:
			positions.append(
				center + Vector2.from_angle(angles[k] + TAU * orb / amount) * orbit_radius
			)
			orb_radii.append(radius)
		tick_timers[k] -= delta
		if tick_timers[k] <= 0.0:
			tick_timers[k] += maxf(skill.param("tick_interval"), 0.05)
			for orb: int in amount:
				MapInteractables.circle(battle, positions[start + orb], radius, skill.id)
				for index: int in battle.enemies.query_circle(positions[start + orb], radius):
					SkillBehavior.strike(battle, skill, index)
		k += 1


func _remove(k: int) -> void:
	owners[k].effect_remaining = 0.0
	owners.remove_at(k)
	angles.remove_at(k)
	remaining.remove_at(k)
	tick_timers.remove_at(k)
