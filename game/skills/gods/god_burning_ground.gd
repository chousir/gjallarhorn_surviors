class_name GodBurningGround
extends GodModifier
## 蘇爾特（烈焰爆斬）：每次發動在爆斬的中心留下一片燃燒的地面【提案】。
## 半徑 = 技能範圍 × radius_ratio；持續 duration 秒；每 tick_interval 秒對範圍內的怪造成
## 「技能倍率 × damage_ratio」的傷害（記在烈焰爆斬名下）。

const COLOR: Color = Color(1.0, 0.45, 0.1)

var centers: PackedVector2Array = []
var radii: PackedFloat32Array = []
var remaining: PackedFloat32Array = []
var timers: PackedFloat32Array = []
## 燃燒地面跳過的次數（情境用）。
var ticks: int = 0


func on_cast(battle: Battle, skill: SkillInstance) -> void:
	centers.append(AreaBehavior.center_of(battle, skill, skill.locked_position))
	radii.append(skill.area() * value("radius_ratio"))
	remaining.append(value("duration"))
	timers.append(value("tick_interval"))


func step(battle: Battle, delta: float) -> void:
	var skill: SkillInstance = skill_of(battle)
	var k: int = 0
	while k < centers.size():
		remaining[k] -= delta
		timers[k] -= delta
		if timers[k] <= TIME_EPSILON and skill != null:
			timers[k] += maxf(value("tick_interval"), 0.05)
			ticks += 1
			battle.effects.add_ring(centers[k], radii[k], COLOR)
			strike_circle(
				battle,
				centers[k],
				radii[k],
				skill.scaling(),
				skill.multiplier() * value("damage_ratio"),
				skill.id,
				skill.element
			)
		if remaining[k] <= TIME_EPSILON:
			centers.remove_at(k)
			radii.remove_at(k)
			remaining.remove_at(k)
			timers.remove_at(k)
			continue
		k += 1
