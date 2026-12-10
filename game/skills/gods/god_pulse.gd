class_name GodPulse
extends GodModifier
## 尤彌爾之息（冰霜新星）：每次發動後，以玩家當下的位置再脈動 pulses 次（上限是資料的 caps）、間隔 interval 秒：
## 半徑同新星，對範圍內的怪造成「技能倍率 × damage_ratio」的傷害並套用新星的狀態（凍結）。

var timers: PackedFloat32Array = []
var pulses_done: int = 0


func on_cast(_battle: Battle, _skill: SkillInstance) -> void:
	for n: int in roundi(value("pulses")):
		timers.append(value("interval") * (n + 1))


func step(battle: Battle, delta: float) -> void:
	var skill: SkillInstance = skill_of(battle)
	var k: int = 0
	while k < timers.size():
		timers[k] -= delta
		if timers[k] > TIME_EPSILON:
			k += 1
			continue
		timers.remove_at(k)
		if skill == null:
			continue
		pulses_done += 1
		var center: Vector2 = battle.motor.position
		battle.effects.add_ring(center, skill.area(), SkillBehavior.effect_color(skill))
		var start: int = battle.hits.size()
		strike_circle(
			battle,
			center,
			skill.area(),
			skill.scaling(),
			skill.multiplier() * value("damage_ratio"),
			skill.id,
			skill.element
		)
		for h: int in range(start, battle.hits.size()):
			if battle.hits.killed[h] == 0:
				battle.skills.apply_statuses(
					battle,
					skill,
					battle.hits.indices[h],
					battle.hits.base_amounts[h],
					battle.hits.plain_amounts[h]
				)
