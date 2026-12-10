class_name DotEffects
extends RefCounted
## 持續傷害的滿層與陣亡效果、普攻上狀態的卡片（03-formulas.md 第 9.1 節，M-37）。參數在 statuses.dots。
##
## - 燃燒：疊滿或陣亡時爆燃，剩餘總傷 × burst_ratio 打到 burst_radius 內的怪（疊滿時含自己）；
##   疊滿爆燃後扣 full_stacks_removed 層，繼續燒。金框燎原（K5）的 burst_radius_bonus 只加在陣亡的爆燃。
## - 流血：陣亡時血爆，剩餘總傷 × burst_ratio 濺到 burst_radius 內，並附加 burst_stacks 層流血
##   （單層跳傷同死掉的那隻、時間是表的時間）。
## - 凋零：每層讓怪造成的傷害降低 enemy_damage_per_stack（頭目、災主 × boss_damage_factor）；陣亡時把
##   單層跳傷、層數與剩餘時間傳給 spread_radius 內最近的 spread_targets 隻。
## - 凍傷：疊滿時凍結 full_freeze 秒（吃控制抗性），並放出 burst_radius 的寒霜碎裂波（burst_matk × MATK，
##   照常擲爆擊、吃溢位爆傷；凍住的目標吃得到碎冰）；之後凍傷整個清掉。
## 剩餘總傷 = 這一跳的傷害（含疊層）× 剩餘時間 ÷ 跳傷間隔。
##
## 爆燃、血爆是持續傷害類（不吸血、不觸發技能與神祇的命中效果）；碎裂波是魔法直擊，但結算在 on_hit 與神祇
## 之後，所以也不會再觸發它們。效果自己打死的怪不再觸發陣亡效果（怪群密集時會在一步之內連鎖清場，
## 600 隻怪的壓力測試最慢的一步到 16 ms）。
## 不依賴場景樹。

var bursts: int = 0
var spreads: int = 0
var shatter_waves: int = 0
var basic_procs: int = 0


## 怪物 index 造成的傷害倍率（凋零的降傷；沒有凋零時 1）。
static func enemy_damage_factor(enemies: EnemyManager, index: int) -> float:
	var statuses: EnemyStatuses = enemies.statuses
	if statuses.poison_damage_per_stack <= 0.0:
		return 1.0
	var slot: int = index * EnemyStatuses.DOT_KINDS + EnemyStatuses.Dot.POISON
	if statuses.dot_remaining[slot] <= 0.0:
		return 1.0
	var per_stack: float = statuses.poison_damage_per_stack
	if enemies.type_rank[enemies.types[index]] >= EnemyManager.RANK_MINIBOSS:
		per_stack *= statuses.poison_boss_factor
	return maxf(0.0, 1.0 - per_stack * float(statuses.dot_stacks[slot]))


## 剩餘總傷（含疊層；沒有這一系時 0）。
static func remaining_total(statuses: EnemyStatuses, index: int, kind: int) -> float:
	var slot: int = index * EnemyStatuses.DOT_KINDS + kind
	if statuses.dot_remaining[slot] <= 0.0 or statuses.tick_interval <= 0.0:
		return 0.0
	return (
		statuses.dot_tick_damage(index, kind)
		* statuses.dot_remaining[slot]
		/ statuses.tick_interval
	)


## 普攻的命中 [first, end)：卡片的「普攻命中 N% 上 1 層狀態」（basic_on_hit:<狀態>）。
## 沒有這類卡片時不擲亂數。
func apply_basic_cards(battle: Battle, first: int, end: int) -> void:
	var chances: PackedFloat32Array = []
	var any: bool = false
	for kind: int in EnemyStatuses.DOT_KINDS:
		var chance: float = battle.stats.bonus(
			StringName(StatIds.BASIC_ON_HIT_PREFIX + EnemyStatuses.DOT_IDS[kind])
		)
		chances.append(chance)
		any = any or chance > 0.0
	if not any:
		return
	var hits: HitLog = battle.hits
	var statuses: EnemyStatuses = battle.enemies.statuses
	var attack: BasicAttack = battle.attack
	var dot_bonus: float = 1.0 + battle.stats.bonus(StatIds.DOT_BONUS)
	for k: int in range(first, mini(end, hits.size())):
		if hits.sources[k] != attack.id or hits.damage_types[k] == HitLog.TYPE_DOT:
			continue
		if hits.killed[k] != 0:
			continue
		for kind: int in EnemyStatuses.DOT_KINDS:
			if chances[kind] <= 0.0 or not battle.calculator.rng.chance(chances[kind]):
				continue
			basic_procs += 1
			statuses.apply_dot(
				hits.indices[k],
				kind,
				hits.plain_amounts[k] * dot_bonus * statuses.dot_ratio(kind),
				statuses.dot_duration(kind),
				attack.id,
				attack.element
			)


## 這一步的命中都記下之後（Battle.step，燎原之後）：陣亡效果與滿層效果。
func after_hits(battle: Battle) -> void:
	var hits: HitLog = battle.hits
	var end: int = hits.size()
	var death_radius_bonus: float = 0.0
	if battle.talents != null:
		death_radius_bonus = float(
			battle.talents.keystone(TalentRuntime.KEYSTONE_WILDFIRE).get("burst_radius_bonus", 0.0)
		)
	for k: int in end:
		if hits.killed[k] != 0:
			_on_death(battle, hits.indices[k], hits.positions[k], death_radius_bonus)
	if battle.enemies.statuses.full_pending > 0:
		_resolve_full(battle)


func _on_death(battle: Battle, dead: int, center: Vector2, burn_radius_bonus: float) -> void:
	var enemies: EnemyManager = battle.enemies
	var statuses: EnemyStatuses = enemies.statuses
	var base: int = dead * EnemyStatuses.DOT_KINDS
	var burn: Dictionary = statuses.dot_specs[EnemyStatuses.Dot.BURN]
	if statuses.dot_remaining[base + EnemyStatuses.Dot.BURN] > 0.0:
		_burst(battle, dead, EnemyStatuses.Dot.BURN, center, burn, -1, burn_radius_bonus)
	var bleed: Dictionary = statuses.dot_specs[EnemyStatuses.Dot.BLEED]
	if statuses.dot_remaining[base + EnemyStatuses.Dot.BLEED] > 0.0:
		var targets: PackedInt32Array = _burst(
			battle, dead, EnemyStatuses.Dot.BLEED, center, bleed, -1
		)
		var stacks: int = int(bleed.get("burst_stacks", 0))
		var slot: int = base + EnemyStatuses.Dot.BLEED
		for index: int in targets:
			if stacks > 0 and enemies.is_alive(index):
				statuses.apply_dot(
					index,
					EnemyStatuses.Dot.BLEED,
					statuses.dot_damage[slot],
					statuses.dot_duration(EnemyStatuses.Dot.BLEED),
					statuses.dot_source[slot],
					statuses.dot_element[slot],
					stacks
				)
	if statuses.dot_remaining[base + EnemyStatuses.Dot.POISON] > 0.0:
		_spread_poison(battle, dead, center)


## 剩餘總傷 × burst_ratio 打到半徑（burst_radius + radius_bonus）內的怪（include 是要一起打的那隻自己，
## -1 = 不含）；回傳半徑內的怪。
func _burst(
	battle: Battle,
	owner: int,
	kind: int,
	center: Vector2,
	spec: Dictionary,
	include: int,
	radius_bonus: float = 0.0
) -> PackedInt32Array:
	var radius: float = float(spec.get("burst_radius", 0.0))
	if radius > 0.0:
		radius += radius_bonus
	var ratio: float = float(spec.get("burst_ratio", 0.0))
	if radius <= 0.0 or ratio <= 0.0:
		return PackedInt32Array()
	var enemies: EnemyManager = battle.enemies
	var statuses: EnemyStatuses = enemies.statuses
	var amount: float = remaining_total(statuses, owner, kind) * ratio
	var slot: int = owner * EnemyStatuses.DOT_KINDS + kind
	var targets: PackedInt32Array = Targeting.visible_only(
		enemies, center, radius, enemies.query_circle(center, radius)
	)
	if include >= 0 and not targets.has(include):
		targets.append(include)
	bursts += 1
	if amount <= 0.0:
		return targets
	for index: int in targets:
		if index == owner and include < 0:
			continue
		battle.hits.strike(
			enemies,
			index,
			amount,
			statuses.dot_source[slot],
			false,
			HitLog.TYPE_DOT,
			statuses.dot_element[slot]
		)
	return targets


func _spread_poison(battle: Battle, dead: int, center: Vector2) -> void:
	var enemies: EnemyManager = battle.enemies
	var statuses: EnemyStatuses = enemies.statuses
	var spec: Dictionary = statuses.dot_specs[EnemyStatuses.Dot.POISON]
	var radius: float = float(spec.get("spread_radius", 0.0))
	var limit: int = int(spec.get("spread_targets", 0))
	if radius <= 0.0 or limit <= 0:
		return
	var slot: int = dead * EnemyStatuses.DOT_KINDS + EnemyStatuses.Dot.POISON
	var near: PackedInt32Array = Targeting.visible_only(
		enemies, center, radius, enemies.query_circle(center, radius)
	)
	for index: int in TalentRuntime.nearest(enemies, center, near, dead, limit):
		statuses.apply_dot(
			index,
			EnemyStatuses.Dot.POISON,
			statuses.dot_damage[slot],
			statuses.dot_remaining[slot],
			statuses.dot_source[slot],
			statuses.dot_element[slot],
			statuses.dot_stacks[slot]
		)
		spreads += 1


## 疊滿的燃燒、凍傷（dot_full）。
func _resolve_full(battle: Battle) -> void:
	var enemies: EnemyManager = battle.enemies
	var statuses: EnemyStatuses = enemies.statuses
	for index: int in enemies.count:
		for kind: int in [EnemyStatuses.Dot.BURN, EnemyStatuses.Dot.FROSTBITE]:
			var slot: int = index * EnemyStatuses.DOT_KINDS + kind
			if statuses.dot_full[slot] == 0:
				continue
			statuses.clear_full(slot)
			if not enemies.is_alive(index) or statuses.dot_remaining[slot] <= 0.0:
				continue
			if kind == EnemyStatuses.Dot.BURN:
				_full_burn(battle, index, slot)
			else:
				_full_frostbite(battle, index, slot)
		if statuses.full_pending <= 0:
			return


func _full_burn(battle: Battle, index: int, slot: int) -> void:
	var statuses: EnemyStatuses = battle.enemies.statuses
	var spec: Dictionary = statuses.dot_specs[EnemyStatuses.Dot.BURN]
	_burst(battle, index, EnemyStatuses.Dot.BURN, battle.enemies.positions[index], spec, index)
	statuses.dot_stacks[slot] = maxi(
		1, statuses.dot_stacks[slot] - int(spec.get("full_stacks_removed", 0))
	)


func _full_frostbite(battle: Battle, index: int, slot: int) -> void:
	var enemies: EnemyManager = battle.enemies
	var statuses: EnemyStatuses = enemies.statuses
	var spec: Dictionary = statuses.dot_specs[EnemyStatuses.Dot.FROSTBITE]
	var center: Vector2 = enemies.positions[index]
	var source: String = statuses.dot_source[slot]
	var element: int = statuses.dot_element[slot]
	statuses.dot_remaining[slot] = 0.0
	statuses.dot_stacks[slot] = 0
	var freeze: float = float(spec.get("full_freeze", 0.0))
	if freeze > 0.0:
		statuses.apply_freeze(index, enemies.types[index], freeze)
	var radius: float = float(spec.get("burst_radius", 0.0))
	var multiplier: float = float(spec.get("burst_matk", 0.0))
	if radius <= 0.0 or multiplier <= 0.0:
		return
	shatter_waves += 1
	var calculator: DamageCalculator = battle.calculator
	var targets: PackedInt32Array = Targeting.visible_only(
		enemies, center, radius, enemies.query_circle(center, radius)
	)
	if not targets.has(index):
		targets.append(index)
	for target: int in targets:
		var amount: float = calculator.roll(CharacterStats.SCALING_MATK, multiplier)
		battle.hits.strike(
			enemies,
			target,
			amount,
			source,
			calculator.last_crit,
			calculator.last_type,
			element,
			calculator.last_crit_multiplier
		)
