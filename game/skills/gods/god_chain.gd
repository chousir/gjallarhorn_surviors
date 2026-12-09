class_name GodChain
extends GodModifier
## 索爾（雷霆風暴）：每一道落雷命中後，再連鎖到附近 radius 內最近的 targets 隻其他怪【提案】，
## 各造成「技能倍率 × damage_ratio」的傷害（記在雷霆風暴名下；連鎖不再連鎖）。

const COLOR: Color = Color(0.75, 0.8, 1.0)

var chains: int = 0


func on_hit(battle: Battle, k: int) -> void:
	var skill: SkillInstance = skill_of(battle)
	if skill == null:
		return
	var hits: HitLog = battle.hits
	var origin: Vector2 = hits.positions[k]
	var struck: int = hits.indices[k]
	var radius: float = value("radius")
	var inside: PackedInt32Array = battle.enemies.query_circle(origin, radius)
	var candidates: Array[Vector2i] = []
	for index: int in Targeting.visible_only(battle.enemies, origin, radius, inside):
		if index != struck and battle.enemies.is_alive(index):
			var distance: float = battle.enemies.positions[index].distance_squared_to(origin)
			candidates.append(Vector2i(roundi(distance * 1000.0), index))
	candidates.sort()
	for n: int in mini(roundi(value("targets")), candidates.size()):
		var index: int = candidates[n].y
		battle.effects.add_line(origin, battle.enemies.positions[index], COLOR)
		var amount: float = battle.calculator.roll(
			skill.scaling(), skill.multiplier() * value("damage_ratio")
		)
		if battle.hits.strike(
			battle.enemies,
			index,
			amount,
			skill.id,
			battle.calculator.last_crit,
			battle.calculator.last_type,
			skill.element,
			battle.calculator.last_crit_multiplier
		):
			chains += 1
