class_name ZoneManager
extends RefCounted
## 地面上的持續區域（暴風雪等）：每個區域有圓心、半徑、剩餘時間，每 tick_interval 秒對圈內的怪各打一下
## （經由 SkillBehavior.strike，帶技能 ID；命中時的異常狀態由 SkillCaster.apply_on_hit 套用）。
## 第一跳在建立的那一步就發生。數量少，用一般陣列。不依賴場景樹。

var centers: PackedVector2Array = []
var radii: PackedFloat32Array = []
var remaining: PackedFloat32Array = []
## 每個區域的總時間（顯示淡出用）。
var durations: PackedFloat32Array = []
var tick_timers: PackedFloat32Array = []
var owners: Array[SkillInstance] = []
## 是否跟著玩家移動（資料 params.follow_player，旋風斬）。
var follows: PackedByteArray = []


func count() -> int:
	return owners.size()


func add(skill: SkillInstance, center: Vector2) -> void:
	centers.append(center)
	radii.append(skill.area())
	remaining.append(skill.duration())
	durations.append(skill.duration())
	tick_timers.append(0.0)
	owners.append(skill)
	follows.append(1 if skill.param("follow_player") > 0.0 else 0)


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
		if follows[k] != 0:
			centers[k] = battle.motor.position
			# 跟著玩家的區域（旋風斬）每一步重讀半徑：神祇芬里爾之血的範圍依當下的 HP 變化。
			radii[k] = skill.area()
		tick_timers[k] -= delta
		while tick_timers[k] <= 0.0 and remaining[k] > 0.0:
			tick_timers[k] += maxf(skill.param("tick_interval"), 0.05)
			MapInteractables.circle(battle, centers[k], radii[k], skill.id)
			for index: int in battle.enemies.query_circle(centers[k], radii[k]):
				SkillBehavior.strike(battle, skill, index)
		remaining[k] -= delta
		if remaining[k] <= 0.0:
			_remove(k)
			continue
		k += 1


func _remove(k: int) -> void:
	centers.remove_at(k)
	radii.remove_at(k)
	remaining.remove_at(k)
	durations.remove_at(k)
	tick_timers.remove_at(k)
	owners.remove_at(k)
	follows.remove_at(k)
