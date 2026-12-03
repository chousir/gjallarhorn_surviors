class_name GodShatter
extends GodModifier
## 絲卡蒂（暴風雪）：暴風雪打死被減速或凍結的怪時，那隻怪碎裂【提案】，對半徑 radius 內的其他怪
## 造成「技能倍率 × damage_ratio」的傷害（記在暴風雪名下）。

const COLOR: Color = Color(0.7, 0.95, 1.0)

var shatters: int = 0


func on_hit(battle: Battle, k: int) -> void:
	var hits: HitLog = battle.hits
	if hits.killed[k] == 0:
		return
	var index: int = hits.indices[k]
	var statuses: EnemyStatuses = battle.enemies.statuses
	if statuses.speed_factor(index) >= 1.0 and statuses.freeze_remaining[index] <= 0.0:
		return
	var skill: SkillInstance = skill_of(battle)
	if skill == null:
		return
	shatters += 1
	var radius: float = value("radius")
	battle.effects.add_ring(hits.positions[k], radius, COLOR)
	strike_circle(
		battle,
		hits.positions[k],
		radius,
		skill.scaling(),
		skill.multiplier() * value("damage_ratio"),
		skill.id,
		skill.element,
		index
	)
