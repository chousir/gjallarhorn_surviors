class_name ChainBehavior
extends MultiTargetBehavior
## 連鎖（連鎖閃電）：先打最優先的目標，再從上一個目標跳到 params.chain_range 內最近、還沒被打過的怪，
## 共打 count 下；每跳一次傷害乘上 params.falloff。和多目標的差別只有「怎麼選目標」與傷害遞減。
## 視線（D-10）：第一個目標要從玩家看得到，之後每一跳要從上一個目標看得到。
## 灰盒特效：玩家 → 第一個目標 → 下一個……的一串光束。


func fire(battle: Battle, skill: SkillInstance, target: int, _at: Vector2) -> void:
	var enemies: EnemyManager = battle.enemies
	var from: Vector2 = battle.motor.position
	var current: int = target
	if current == EnemyManager.NONE or not Targeting.can_see(enemies, from, current):
		current = Targeting.best_target(enemies, from, skill.reach())
	var hit: PackedInt32Array = []
	var falloff: float = skill.param("falloff", 1.0)
	var scale: float = 1.0
	for jump: int in skill.count():
		if current == EnemyManager.NONE:
			break
		var position: Vector2 = enemies.positions[current]
		var amount: float = battle.calculator.roll(
			skill.scaling(),
			skill.multiplier() * scale,
			skill.crit_bonus(),
			skill.crit_damage_bonus()
		)
		battle.hits.strike(
			enemies,
			current,
			amount,
			skill.id,
			battle.calculator.last_crit,
			battle.calculator.last_type,
			skill.element,
			battle.calculator.last_crit_multiplier
		)
		battle.effects.add_line(from, position, effect_color(skill))
		hit.append(current)
		from = position
		scale *= falloff
		current = _next(enemies, position, skill.param("chain_range"), hit)


## 離 from 最近、在 chain_range 內、還沒被打過、從 from 看得到（D-10）的活怪；沒有時回傳 NONE。
static func _next(
	enemies: EnemyManager, from: Vector2, chain_range: float, hit: PackedInt32Array
) -> int:
	var check_sight: bool = Targeting.needs_sight(enemies, from, chain_range)
	var best: int = EnemyManager.NONE
	var best_sq: float = INF
	for index: int in enemies.query_circle(from, chain_range):
		if hit.has(index):
			continue
		var distance_sq: float = enemies.positions[index].distance_squared_to(from)
		if distance_sq >= best_sq:
			continue
		if check_sight and not Targeting.can_see(enemies, from, index):
			continue
		best_sq = distance_sq
		best = index
	return best
