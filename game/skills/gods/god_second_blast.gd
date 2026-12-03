class_name GodSecondBlast
extends GodModifier
## 巴德爾（火球術）：火球直接命中後 delay 秒，在同一點再爆炸一次【提案】：半徑同火球的爆炸
## （資料 on_hit 的 explode 半徑 × 範圍倍率），對範圍內所有怪（含原本的目標）造成
## 「技能倍率 × damage_ratio」的傷害（記在火球術名下）。

const COLOR: Color = Color(1.0, 0.95, 0.6)

var centers: PackedVector2Array = []
var timers: PackedFloat32Array = []
var blasts: int = 0


func on_hit(battle: Battle, k: int) -> void:
	centers.append(battle.hits.positions[k])
	timers.append(value("delay"))


func step(battle: Battle, delta: float) -> void:
	var skill: SkillInstance = skill_of(battle)
	var k: int = 0
	while k < centers.size():
		timers[k] -= delta
		if timers[k] > TIME_EPSILON:
			k += 1
			continue
		if skill != null:
			var radius: float = explode_radius(skill)
			battle.effects.add_ring(centers[k], radius, COLOR)
			strike_circle(
				battle,
				centers[k],
				radius,
				skill.scaling(),
				skill.multiplier() * value("damage_ratio"),
				skill.id,
				skill.element
			)
			blasts += 1
		centers.remove_at(k)
		timers.remove_at(k)


static func explode_radius(skill: SkillInstance) -> float:
	for entry: Variant in skill.on_hit():
		if entry is Dictionary and str((entry as Dictionary).get("status", "")) == "explode":
			return float((entry as Dictionary).get("radius", 0.0)) * skill.area_multiplier()
	return skill.area()
