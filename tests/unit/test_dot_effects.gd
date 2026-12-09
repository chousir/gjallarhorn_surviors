extends "res://tests/fixtures/baseline_test.gd"
## 持續傷害引擎 II（03-formulas.md 第 9.1 節，M-37）：燃燒的疊滿與陣亡爆燃、流血的頭目／移動加成與血爆、
## 凋零的降傷與傳染、凍傷疊滿的凍結與碎裂波、普攻上狀態的卡片（DotEffects）。

const MAGE: String = "mage"
const EPSILON: float = 0.01
const OPEN_MAP: Dictionary = {
	"bounds": {"min": [-40.0, -40.0], "max": [40.0, 40.0]},
	"cell_size": 1.0,
	"spawn": [0.0, 0.0],
	"obstacles": [],
}
const BRUTE: String = "mob_test_brute"
const SOURCE: String = "mg_fire_bolt"
const TICK: float = 10.0
var _fire: int = ElementIds.IDS.find("fire")
var _water: int = ElementIds.IDS.find("water")

var _battle: Battle
var _statuses: EnemyStatuses


func before_each() -> void:
	super()
	_battle = Battle.new(
		ArenaMap.from_layout(OPEN_MAP),
		GameData.get_class_data(MAGE),
		GameData.map_monsters("map_test_arena"),
		GameData.balance,
		Rng.new(11),
		GameData.skills
	)
	_battle.spawner.enabled = false
	_statuses = _battle.enemies.statuses


func _dummy(position: Vector2, hp: float = 1.0e9) -> int:
	var enemies: EnemyManager = _battle.enemies
	var index: int = enemies.spawn(enemies.type_index_of(BRUTE), position)
	enemies.hp[index] = hp
	enemies.grid.rebuild(enemies.positions, enemies.count)
	return index


func _slot(index: int, kind: int) -> int:
	return index * EnemyStatuses.DOT_KINDS + kind


func _spec(kind: int, key: String) -> float:
	return float(_statuses.dot_specs[kind].get(key, 0.0))


## 這一步打在 index 上的總傷害（從 hits 的 from 開始）與筆數。
func _damage_on(index: int, from: int = 0) -> Vector2:
	var total: float = 0.0
	var count: int = 0
	for k: int in range(from, _battle.hits.size()):
		if _battle.hits.indices[k] == index:
			total += _battle.hits.base_amounts[k]
			count += 1
	return Vector2(total, count)


## 把 index 打死（一下 strike），回傳那一下在 hits 的位置。
func _kill(index: int) -> int:
	_battle.enemies.hp[index] = 1.0
	_battle.hits.strike(_battle.enemies, index, 5.0, "test")
	assert_eq(_battle.hits.killed[_battle.hits.size() - 1], 1, "打死了")
	return _battle.hits.size() - 1


func test_effect_params_from_data() -> void:
	var burn: int = EnemyStatuses.Dot.BURN
	assert_almost_eq(_spec(burn, "burst_ratio"), 0.6, EPSILON)
	assert_almost_eq(_spec(burn, "burst_radius"), 2.5, EPSILON)
	assert_almost_eq(_spec(EnemyStatuses.Dot.BLEED, "boss_or_moving_bonus"), 0.25, EPSILON)
	assert_almost_eq(_spec(EnemyStatuses.Dot.POISON, "enemy_damage_per_stack"), 0.015, EPSILON)
	assert_almost_eq(_spec(EnemyStatuses.Dot.FROSTBITE, "burst_matk"), 1.5, EPSILON)


## 燃燒疊滿：剩餘總傷 × 0.6 打到 2.5 公尺內（含自己），扣 5 層，繼續燒；遠的不受影響。
func test_burn_full_stacks_bursts_and_keeps_burning() -> void:
	var burn: int = EnemyStatuses.Dot.BURN
	var target: int = _dummy(Vector2(5.0, 0.0))
	var near: int = _dummy(Vector2(6.5, 0.0))
	var far: int = _dummy(Vector2(10.0, 0.0))
	_statuses.apply_dot(target, burn, TICK, 3.0, SOURCE, _fire, 9)
	assert_eq(_statuses.full_pending, 0, "9 層還沒滿")
	_statuses.apply_dot(target, burn, TICK, 3.0, SOURCE, _fire, 1)
	assert_eq(_statuses.full_pending, 1, "10 層記下來")
	var expected: float = TICK * 2.8 * 3.0 / _statuses.tick_interval * 0.6
	assert_almost_eq(DotEffects.remaining_total(_statuses, target, burn) * 0.6, expected, EPSILON)
	_battle.dot_effects.after_hits(_battle)
	assert_almost_eq(_damage_on(target).x, expected, EPSILON, "自己吃爆燃")
	assert_almost_eq(_damage_on(near).x, expected, EPSILON, "旁邊的吃爆燃")
	assert_eq(int(_damage_on(far).y), 0, "遠的不受影響")
	assert_eq(_battle.hits.damage_types[0], HitLog.TYPE_DOT, "爆燃是持續傷害類")
	assert_eq(_battle.hits.sources[0], SOURCE, "記在施加的技能名下")
	assert_eq(_statuses.dot_stacks[_slot(target, burn)], 5, "扣 5 層")
	assert_gt(_statuses.dot_remaining[_slot(target, burn)], 0.0, "繼續燒")
	assert_eq(_statuses.full_pending, 0, "結算完了")
	_battle.hits.clear()
	_battle.dot_effects.after_hits(_battle)
	assert_eq(_battle.hits.size(), 0, "沒有再疊滿就不再爆")


## 燃燒中的怪陣亡：爆燃打旁邊的（死掉的不算）。
func test_burn_death_bursts() -> void:
	var burn: int = EnemyStatuses.Dot.BURN
	var dead: int = _dummy(Vector2(5.0, 0.0))
	var near: int = _dummy(Vector2(6.0, 0.0))
	_statuses.apply_dot(dead, burn, TICK, 3.0, SOURCE, _fire, 3)
	var expected: float = DotEffects.remaining_total(_statuses, dead, burn) * 0.6
	var k: int = _kill(dead)
	_battle.dot_effects.after_hits(_battle)
	assert_almost_eq(_damage_on(near, k + 1).x, expected, EPSILON, "剩餘總傷 × 0.6")
	assert_eq(int(_damage_on(dead, k + 1).y), 0, "死掉的不再被打")
	assert_eq(_battle.dot_effects.bursts, 1)


## 爆燃打死的怪不再爆（不連鎖）。
func test_burst_kills_do_not_chain() -> void:
	var burn: int = EnemyStatuses.Dot.BURN
	var dead: int = _dummy(Vector2(5.0, 0.0))
	var victim: int = _dummy(Vector2(6.0, 0.0), 1.0)
	var beyond: int = _dummy(Vector2(8.6, 0.0))
	_statuses.apply_dot(dead, burn, TICK, 3.0, SOURCE, _fire, 3)
	_statuses.apply_dot(victim, burn, TICK, 3.0, SOURCE, _fire, 3)
	var k: int = _kill(dead)
	_battle.dot_effects.after_hits(_battle)
	assert_false(_battle.enemies.is_alive(victim), "旁邊的被爆燃打死")
	assert_eq(_battle.dot_effects.bursts, 1, "只有第一隻爆")
	assert_eq(int(_damage_on(beyond, k + 1).y), 0, "打死的那隻沒有再爆到更遠的")


## 流血陣亡血爆：剩餘總傷 × 0.5 濺到 2.2 公尺內，並附加 2 層流血（單層跳傷同死掉的那隻）。
func test_bleed_death_splashes_and_stacks() -> void:
	var bleed: int = EnemyStatuses.Dot.BLEED
	var dead: int = _dummy(Vector2(5.0, 0.0))
	var near: int = _dummy(Vector2(6.5, 0.0))
	var far: int = _dummy(Vector2(8.0, 0.0))
	_statuses.apply_dot(dead, bleed, TICK, 3.0, "sw_blood_flurry", ElementIds.NEUTRAL, 4)
	var expected: float = DotEffects.remaining_total(_statuses, dead, bleed) * 0.5
	var k: int = _kill(dead)
	_battle.dot_effects.after_hits(_battle)
	assert_almost_eq(_damage_on(near, k + 1).x, expected, EPSILON, "剩餘總傷 × 0.5")
	assert_eq(_statuses.dot_stacks[_slot(near, bleed)], 2, "附加 2 層")
	assert_almost_eq(_statuses.dot_damage[_slot(near, bleed)], TICK, EPSILON, "單層跳傷同死掉的那隻")
	assert_eq(_statuses.dot_stacks[_slot(far, bleed)], 0, "2.2 公尺外不受影響")


## 流血對正在移動的怪 +25%；停著的一般怪沒有。
func test_bleed_bonus_on_moving() -> void:
	var bleed: int = EnemyStatuses.Dot.BLEED
	var still: int = _dummy(Vector2(5.0, 0.0))
	var moving: int = _dummy(Vector2(9.0, 0.0))
	_battle.enemies.velocities[still] = Vector2.ZERO
	_battle.enemies.velocities[moving] = Vector2(1.0, 0.0)
	_statuses.apply_dot(still, bleed, TICK, 3.0, SOURCE)
	_statuses.apply_dot(moving, bleed, TICK, 3.0, SOURCE)
	_statuses.tick(_statuses.tick_interval, _battle.enemies, _battle.hits)
	assert_almost_eq(_damage_on(still).x, TICK, EPSILON, "停著的：原本的跳傷")
	assert_almost_eq(_damage_on(moving).x, TICK * 1.25, EPSILON, "移動中：× 1.25")


## 凋零：每層降傷 1.5%（頭目減半）；沒有凋零是 1。
func test_poison_lowers_enemy_damage() -> void:
	var poison: int = EnemyStatuses.Dot.POISON
	var enemy: int = _dummy(Vector2(5.0, 0.0))
	assert_almost_eq(DotEffects.enemy_damage_factor(_battle.enemies, enemy), 1.0, EPSILON)
	_statuses.apply_dot(enemy, poison, TICK, 4.0, SOURCE, ElementIds.NEUTRAL, 10)
	assert_almost_eq(
		DotEffects.enemy_damage_factor(_battle.enemies, enemy), 0.85, 1e-4, "10 層 −15%"
	)
	var rank: int = _battle.enemies.type_rank[_battle.enemies.types[enemy]]
	_battle.enemies.type_rank[_battle.enemies.types[enemy]] = EnemyManager.RANK_BOSS
	assert_almost_eq(DotEffects.enemy_damage_factor(_battle.enemies, enemy), 0.925, 1e-4, "頭目減半")
	_battle.enemies.type_rank[_battle.enemies.types[enemy]] = rank


## 凋零的怪的接觸傷害跟著降。
func test_poison_lowers_contact_damage() -> void:
	var enemies: EnemyManager = _battle.enemies
	var poisoned: int = _dummy(Vector2(0.5, 0.0))
	enemies.attack_timers[poisoned] = 0.0
	_statuses.apply_dot(poisoned, EnemyStatuses.Dot.POISON, TICK, 4.0, SOURCE, 0, 10)
	var base: float = enemies.type_damage[enemies.types[poisoned]] * enemies.damage_scales[poisoned]
	enemies.step(0.016, _battle.motor.position, _battle.motor.radius)
	assert_eq(enemies.step_hits.size(), 1, "打到玩家")
	assert_almost_eq(enemies.step_hits[0], base * 0.85, 1e-3, "接觸傷害 × 0.85")


## 凋零陣亡：單層跳傷、層數與剩餘時間傳給 3 公尺內最近的 2 隻。
func test_poison_death_spreads_to_nearest_two() -> void:
	var poison: int = EnemyStatuses.Dot.POISON
	var dead: int = _dummy(Vector2(5.0, 0.0))
	var first: int = _dummy(Vector2(6.0, 0.0))
	var second: int = _dummy(Vector2(5.0, 1.5))
	var third: int = _dummy(Vector2(7.5, 0.0))
	_statuses.apply_dot(dead, poison, TICK, 2.5, SOURCE, ElementIds.NEUTRAL, 6)
	_kill(dead)
	_battle.dot_effects.after_hits(_battle)
	for index: int in [first, second]:
		assert_eq(_statuses.dot_stacks[_slot(index, poison)], 6, "層數傳過去")
		assert_almost_eq(_statuses.dot_remaining[_slot(index, poison)], 2.5, EPSILON, "剩餘時間")
		assert_almost_eq(_statuses.dot_damage[_slot(index, poison)], TICK, EPSILON)
	assert_eq(_statuses.dot_stacks[_slot(third, poison)], 0, "只傳最近的 2 隻")
	assert_eq(_battle.dot_effects.spreads, 2)


## 凍傷疊滿：凍結 0.8 秒、2.5 公尺的碎裂波（1.5 × MATK 的魔法直擊），之後凍傷清掉。
func test_frostbite_full_freezes_and_shatters() -> void:
	var frost: int = EnemyStatuses.Dot.FROSTBITE
	var target: int = _dummy(Vector2(5.0, 0.0))
	var near: int = _dummy(Vector2(6.5, 0.0))
	var far: int = _dummy(Vector2(9.0, 0.0))
	_statuses.apply_dot(target, frost, TICK, 3.0, "mg_frost_bolt", _water, 10)
	_battle.dot_effects.after_hits(_battle)
	assert_almost_eq(_statuses.freeze_remaining[target], 0.8, EPSILON, "凍結 0.8 秒")
	assert_eq(_statuses.dot_stacks[_slot(target, frost)], 0, "凍傷清掉")
	assert_eq(_statuses.dot_remaining[_slot(target, frost)], 0.0)
	assert_eq(int(_damage_on(target).y), 1, "自己吃碎裂波")
	assert_eq(int(_damage_on(near).y), 1, "旁邊的吃碎裂波")
	assert_eq(int(_damage_on(far).y), 0, "遠的不受影響")
	var plain: float = Formulas.skill_damage(
		_battle.stats.matk(),
		1.5,
		_battle.stats.damage_bonus(CharacterStats.SCALING_MATK),
		_battle.run.damage_multiplier(),
		false,
		1.0,
		0.0
	)
	for k: int in _battle.hits.size():
		assert_eq(_battle.hits.damage_types[k], HitLog.TYPE_MAGIC, "魔法直擊")
		assert_almost_eq(_battle.hits.plain_amounts[k], plain, EPSILON, "1.5 × MATK")
	assert_eq(_battle.dot_effects.shatter_waves, 1)


## 碎裂波照常擲爆擊：爆擊率拉滿時每一下都爆、吃溢位爆傷。
func test_shatter_wave_crits() -> void:
	_battle.stats.block.add_modifier(Modifier.flat(StatIds.CRIT_BONUS, 2.0, "test"))
	var target: int = _dummy(Vector2(5.0, 0.0))
	_statuses.apply_dot(target, EnemyStatuses.Dot.FROSTBITE, TICK, 3.0, "mg_frost_bolt", _water, 10)
	_battle.dot_effects.after_hits(_battle)
	assert_eq(_battle.hits.crits[0], 1, "爆擊")
	assert_gt(_battle.hits.base_amounts[0], _battle.hits.plain_amounts[0] * 2.0, "溢位爆傷")


## 卡片的普攻上狀態：普攻命中有機率上 1 層（未爆擊 × 表的倍率 × (1 + 持續傷害加成)）；沒有卡片不擲亂數。
func test_basic_on_hit_card() -> void:
	var enemy: int = _dummy(Vector2(3.0, 0.0))
	var attack_id: String = _battle.attack.id
	_battle.hits.strike(_battle.enemies, enemy, 100.0, attack_id)
	var before: int = _battle.calculator.rng.state
	_battle.dot_effects.apply_basic_cards(_battle, 0, _battle.hits.size())
	assert_eq(_battle.calculator.rng.state, before, "沒有卡片不擲亂數")
	assert_eq(_statuses.dot_stacks[_slot(enemy, EnemyStatuses.Dot.BURN)], 0)
	_battle.stats.block.add_modifier(
		Modifier.flat(StringName(StatIds.BASIC_ON_HIT_PREFIX + "burn"), 1.0, "test")
	)
	_battle.dot_effects.apply_basic_cards(_battle, 0, _battle.hits.size())
	var slot: int = _slot(enemy, EnemyStatuses.Dot.BURN)
	assert_eq(_statuses.dot_stacks[slot], 1, "上 1 層")
	var bonus: float = 1.0 + _battle.stats.bonus(StatIds.DOT_BONUS)
	assert_almost_eq(_statuses.dot_damage[slot], 100.0 * 0.18 * bonus, EPSILON, "× 0.18")
	assert_eq(_statuses.dot_source[slot], attack_id, "記在普攻名下")
	_battle.hits.strike(_battle.enemies, enemy, 100.0, "mg_fire_bolt")
	_battle.dot_effects.apply_basic_cards(_battle, 1, _battle.hits.size())
	assert_eq(_statuses.dot_stacks[slot], 1, "技能的命中不算")


## 熔爐監工卡：飾品、普攻 30% 燃燒＋持續傷害 12%；文字有名稱。
func test_forge_warden_card() -> void:
	var cards: CardCatalog = CardCatalog.from_game_data()
	var card: Dictionary = cards.cards["card_mini_forge_warden"]
	assert_eq(card[CardCatalog.KEY_SLOTS], ["accessory"])
	var values: Dictionary = {}
	for effect: Dictionary in cards.effects("card_mini_forge_warden"):
		values[str(effect["stat"])] = float(effect["value"])
	assert_almost_eq(float(values.get("basic_on_hit:burn", 0.0)), 0.3, EPSILON)
	assert_almost_eq(float(values.get("dot_bonus", 0.0)), 0.12, EPSILON)
	assert_eq(GearText.stat_name("basic_on_hit:burn"), "普攻上燃燒機率")


## 持續傷害詞條（equipment_cards_items.md 第 1.2 節）：武器第 2 行 8～20%；防具只有頭飾、飾品 6～15%。
func test_dot_affix_pools() -> void:
	var catalog: GearCatalog = GearCatalog.from_game_data()
	var expected: Dictionary = {
		GearSlots.WEAPON: Vector2(0.08, 0.2),
		GearSlots.HEAD: Vector2(0.06, 0.15),
		GearSlots.ACCESSORY: Vector2(0.06, 0.15),
	}
	for slot_type: String in GearSlots.SLOT_TYPES:
		for base_id: String in catalog.bases_for(slot_type):
			var found: Dictionary = {}
			for line: int in range(1, 5):
				for affix: Dictionary in catalog.line_candidates(base_id, "", line):
					if str(affix.get("stat", "")) == StatIds.DOT_BONUS:
						found = affix
						assert_eq(line, 2, "%s：在第 2 行" % base_id)
			if expected.has(slot_type):
				var bounds: Vector2 = expected[slot_type]
				assert_false(found.is_empty(), "%s 有持續傷害" % base_id)
				assert_almost_eq(float(found.get("min", 0.0)), bounds.x, 1e-4, base_id)
				assert_almost_eq(float(found.get("max", 0.0)), bounds.y, 1e-4, base_id)
			else:
				assert_true(found.is_empty(), "%s（%s）沒有持續傷害" % [base_id, slot_type])


## 從存檔移除的怪：還沒結算的疊滿記號跟著清掉。
func test_removed_enemy_clears_full_flag() -> void:
	var enemies: EnemyManager = _battle.enemies
	var target: int = _dummy(Vector2(5.0, 0.0))
	_dummy(Vector2(9.0, 0.0))
	_statuses.apply_dot(target, EnemyStatuses.Dot.BURN, TICK, 3.0, SOURCE, 0, 10)
	assert_eq(_statuses.full_pending, 1)
	enemies.despawn(target)
	enemies.step(0.016, Vector2(-30.0, -30.0), 0.5)
	assert_eq(enemies.count, 1, "移除了")
	assert_eq(_statuses.full_pending, 0, "記號清掉")
