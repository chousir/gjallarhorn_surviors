class_name SingleTargetBehavior
extends SkillBehavior
## 單體：打一個目標（數量詞條讓它依優先順序多打幾個不同的目標）。鎖定的目標在詠唱期間死亡、
## 或已經看不到（D-10）時，改打當下最優先的目標【提案】；沒有目標就落空（仍進入冷卻）。
## 資料 params 可選：hits（對每個目標連打幾下，預設 1）、lifesteal（實際打掉的 HP 的這個比例回復成 HP，
## 技能自己的吸血，和角色的吸血數值分開）。
## 貫穿（S1.5-04 補充、03-formulas.md 第 12 節；火矢、冰矢的卡池有 pierce）【提案】：
## 打完一個目標後擲貫穿機率，成功就沿「玩家 → 目標」的方向往後找：寬 params.pierce_width、
## 到射程 × params.pierce_reach_factor 為止的直線上，目標後方最近、從玩家看得到的一隻，受到同樣的
## 傷害（各自判定爆擊，命中效果照常）；再擲一次，直到失敗或沒有怪。同一次施放每隻怪只被打一次；
## 數量卡的每一發各自判定。每一發在主目標之後最多再穿 caps.pierce_targets 隻（S1.5-07；0 = 不限）。
## 灰盒特效：從玩家到目標（有貫穿時到最後一隻）的一道光。
## 震擊（盾擊，M-51.2）【提案】：params.shock_radius > 0 時，每個主目標周圍 shock_radius（× 範圍倍率）內、
## 從主目標看得到的其他怪各受一下「這個技能的傷害 × shock_ratio」（各自判定爆擊）。標成波及（HitLog.splash）：
## 不觸發 on_hit（暈眩、擊退只給主目標）與神祇的命中掛點。半徑走 param()，神祇維達可以改它。

## 一次貫穿最多連續幾隻（防呆，不是平衡數值：75% 機率連中 64 次的機率可以忽略）。
const MAX_PIERCE: int = 64

## 測試用：≥ 0 時取代貫穿機率（可以設成 1.0 繞過 75% 上限）。正式遊戲不使用。
var forced_pierce: float = -1.0

var _dealt: float = 0.0


func fire(battle: Battle, skill: SkillInstance, target: int, _at: Vector2) -> void:
	var origin: Vector2 = battle.motor.position
	var amount: int = skill.count()
	var targets: PackedInt32Array = []
	# 詠唱期間玩家移動，鎖定的目標可能已經在牆後（D-10）：看不到就改打當下最優先的目標。
	if target != EnemyManager.NONE and Targeting.can_see(battle.enemies, origin, target):
		targets.append(target)
	for index: int in Targeting.best_targets(battle.enemies, origin, skill.reach(), amount):
		if targets.size() >= amount:
			break
		if not targets.has(index):
			targets.append(index)
	var hits: int = maxi(1, int(skill.param("hits", 1.0)))
	var lifesteal: float = skill.param("lifesteal")
	var chance: float = forced_pierce if forced_pierce >= 0.0 else skill.pierce_chance()
	# 這次施放打過的怪（貫穿不會再打到主目標或已經穿過的怪）。
	var hit_uids: PackedInt32Array = []
	for index: int in targets:
		hit_uids.append(battle.enemies.uids[index])
	_dealt = 0.0
	var shock: float = skill.param("shock_radius") * skill.area_multiplier()
	for index: int in targets:
		var position: Vector2 = battle.enemies.positions[index]
		_strike_times(battle, skill, index, hits)
		if shock > 0.0:
			_shock(battle, skill, position, shock, hit_uids)
		var end: Vector2 = position
		if chance > 0.0:
			end = _pierce(battle, skill, origin, position, hit_uids, hits, chance)
		battle.effects.add_line(origin, end, effect_color(skill))
	if lifesteal > 0.0 and _dealt > 0.0:
		battle.run.heal_lifesteal(_dealt * lifesteal)


func _strike_times(battle: Battle, skill: SkillInstance, index: int, hits: int) -> void:
	for k: int in hits:
		_dealt += strike_amount(battle, skill, index)


## 震擊：center 周圍 radius 內看得到、不是這次施放主目標（skip）的怪，各受一下 × shock_ratio，標成波及。
func _shock(
	battle: Battle, skill: SkillInstance, center: Vector2, radius: float, skip: PackedInt32Array
) -> void:
	var enemies: EnemyManager = battle.enemies
	var ratio: float = skill.param("shock_ratio", 1.0)
	battle.effects.add_ring(center, radius, effect_color(skill))
	MapInteractables.circle(battle, center, radius, skill.id)
	var inside: PackedInt32Array = enemies.query_circle(center, radius)
	for index: int in Targeting.visible_only(enemies, center, radius, inside):
		if skip.has(enemies.uids[index]):
			continue
		var amount: float = battle.calculator.roll(
			skill.scaling(),
			skill.multiplier() * ratio,
			skill.crit_bonus(),
			skill.crit_damage_bonus(),
			PowerTerms.of_skill(skill, battle.stats) * ratio
		)
		var calculator: DamageCalculator = battle.calculator
		if battle.hits.strike(
			enemies,
			index,
			amount,
			skill.id,
			calculator.last_crit,
			calculator.last_type,
			skill.element,
			calculator.last_crit_multiplier
		):
			battle.hits.mark_splash()


## 從 start（剛打到的目標）往後貫穿；回傳最後一隻的位置（光束的終點）。
func _pierce(
	battle: Battle,
	skill: SkillInstance,
	origin: Vector2,
	start: Vector2,
	hit_uids: PackedInt32Array,
	hits: int,
	chance: float
) -> Vector2:
	var offset: Vector2 = start - origin
	if offset.length_squared() <= 0.0:
		return start
	var direction: Vector2 = offset.normalized()
	var limit: Vector2 = (
		origin + direction * skill.reach() * skill.param("pierce_reach_factor", 1.0)
	)
	var radius: float = skill.param("pierce_width") * 0.5
	var at: Vector2 = start
	var steps: int = MAX_PIERCE
	var limit_count: int = int(battle.stats.caps.limit(StatCaps.PIERCE_TARGETS))
	if limit_count > 0:
		steps = mini(steps, limit_count)
	for k: int in steps:
		if (limit - at).dot(direction) <= 0.0:
			break
		if not battle.combat_rng.chance(chance):
			break
		var next: int = _next_behind(battle.enemies, origin, at, limit, radius, hit_uids)
		if next == EnemyManager.NONE:
			break
		hit_uids.append(battle.enemies.uids[next])
		at = battle.enemies.positions[next]
		_strike_times(battle, skill, next, hits)
	return at


## from 到 limit 的直線上（半徑 radius）最近、從 origin 看得到、還沒打過的活怪；沒有時回傳 NONE。
static func _next_behind(
	enemies: EnemyManager,
	origin: Vector2,
	from: Vector2,
	limit: Vector2,
	radius: float,
	hit_uids: PackedInt32Array
) -> int:
	var skip: PackedInt32Array = hit_uids.duplicate()
	var check_sight: bool = Targeting.needs_sight(enemies, origin, origin.distance_to(limit))
	for k: int in MAX_PIERCE:
		var next: int = enemies.query_segment(from, limit, radius, skip, 0, skip.size())
		if next == EnemyManager.NONE:
			return next
		if not check_sight or Targeting.can_see(enemies, origin, next):
			return next
		skip.append(enemies.uids[next])
	return EnemyManager.NONE
