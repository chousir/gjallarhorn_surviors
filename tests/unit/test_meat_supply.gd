extends "res://tests/fixtures/baseline_test.gd"
## 烤肉（S1.7-12～13；03-formulas.md 第 10 節）：MeatSupply 的掉落率、菁英與災主的固定掉落、
## 45 秒保底與計時歸零、亂數序列不受保底影響；Battle 接上後的回復量、磁鐵不吸烤肉、預設關閉。

const SEED: int = 4242
const VIEW: Rect2 = Rect2(-10.0, -10.0, 20.0, 20.0)
const STEP: float = 0.05
const EPSILON: float = 0.0001
const GRUNT: String = "mob_test_grunt"


func _config(overrides: Dictionary = {}) -> Dictionary:
	var config: Dictionary = GameData.get_balance_section("meat").duplicate(true)
	config.merge(overrides, true)
	return config


func _battle() -> Battle:
	var map: ArenaMap = ArenaMap.from_layout(GameData.get_map("map_test_arena").get("layout", {}))
	var battle: Battle = Battle.new(
		map,
		GameData.get_class_data("swordsman"),
		GameData.map_monsters("map_test_arena"),
		GameData.balance,
		Rng.new(SEED),
		GameData.skills
	)
	battle.spawner.enabled = false
	battle.player_damage_enabled = false
	battle.meat_enabled = true
	return battle


func test_balance_section() -> void:
	use_live_data()
	var config: Dictionary = GameData.get_balance_section("meat")
	assert_almost_eq(float(config.get("drop_chance", 0.0)), 0.015, EPSILON, "一般怪 1.5%（S1.7-12）")
	assert_almost_eq(float(config.get("pity_time", 0.0)), 45.0, EPSILON, "保底 45 秒（S1.7-13）")
	var drop_list: Dictionary = config.get("rank_drops", {})
	assert_eq(int(drop_list.get("elite", 0)), 1, "菁英必掉 1 塊")
	assert_eq(int(drop_list.get("boss", -1)), 0, "災主不掉（M-32）")
	for key: String in ["capacity", "magnet_radius", "collect_radius", "attract_speed"]:
		assert_gt(float(config.get(key, 0.0)), 0.0, "meat.%s > 0" % key)


func test_fixed_drops_by_rank() -> void:
	var by_rank: Dictionary = {"elite": 1, "miniboss": 1, "boss": 0}
	var meat: MeatSupply = MeatSupply.new(
		_config({"drop_chance": 0.0, "rank_drops": by_rank}), Rng.new(SEED)
	)
	assert_eq(meat.on_kill(Vector2.ZERO, EnemyManager.RANK_NORMAL), 0, "機率 0 的一般怪不掉")
	assert_eq(meat.on_kill(Vector2.ZERO, EnemyManager.RANK_ELITE), 1, "菁英 1 塊")
	assert_eq(meat.on_kill(Vector2.ZERO, EnemyManager.RANK_MINIBOSS), 1, "頭目 1 塊【提案】")
	assert_eq(meat.on_kill(Vector2(5.0, 5.0), EnemyManager.RANK_BOSS), 0, "災主不掉（M-32）")
	assert_eq(meat.pickups.count, 2, "地上 2 塊")
	assert_eq(meat.total_dropped, 2, "累計 2 塊")
	var two: MeatSupply = MeatSupply.new(
		_config({"drop_chance": 0.0, "rank_drops": {"elite": 2}}), Rng.new(SEED)
	)
	assert_eq(two.on_kill(Vector2.ZERO, EnemyManager.RANK_ELITE), 2, "一次掉 2 塊")
	assert_ne(two.pickups.positions[0], two.pickups.positions[1], "兩塊分開放（看得出是兩塊）")


func test_normal_drop_rate() -> void:
	var meat: MeatSupply = MeatSupply.new(_config({"pity_time": 0.0}), Rng.new(SEED))
	var kills: int = 100000
	var dropped: int = 0
	for k: int in kills:
		dropped += meat.on_kill(Vector2.ZERO, EnemyManager.RANK_NORMAL)
		meat.pickups.clear()
	var rate: float = float(dropped) / kills
	assert_almost_eq(rate, 0.015, 0.0012, "掉落率約 1.5%%（%.4f）" % rate)
	assert_eq(meat.pity_drops, 0, "保底關閉時沒有保底掉落")


func test_pity_after_45_seconds() -> void:
	var meat: MeatSupply = MeatSupply.new(_config({"drop_chance": 0.0}), Rng.new(SEED))
	meat.advance(44.9)
	assert_false(meat.pity_ready(), "44.9 秒還沒到")
	assert_eq(meat.on_kill(Vector2.ZERO, EnemyManager.RANK_NORMAL), 0, "還沒到 45 秒不掉")
	meat.advance(0.2)
	assert_true(meat.pity_ready(), "滿 45 秒")
	assert_eq(meat.on_kill(Vector2.ZERO, EnemyManager.RANK_NORMAL), 1, "下一次擊殺必掉一塊")
	assert_eq(meat.pity_drops, 1, "記一次保底")
	assert_almost_eq(meat.since_last_drop, 0.0, EPSILON, "計時歸零")
	assert_eq(meat.on_kill(Vector2.ZERO, EnemyManager.RANK_NORMAL), 0, "保底只給一塊")


func test_any_drop_resets_pity_timer() -> void:
	var meat: MeatSupply = MeatSupply.new(_config({"drop_chance": 0.0}), Rng.new(SEED))
	meat.advance(40.0)
	meat.on_kill(Vector2.ZERO, EnemyManager.RANK_ELITE)
	assert_almost_eq(meat.since_last_drop, 0.0, EPSILON, "菁英的掉落也讓計時歸零")
	meat.advance(44.0)
	assert_eq(meat.on_kill(Vector2.ZERO, EnemyManager.RANK_NORMAL), 0, "從菁英那次重新算 45 秒")


func test_pity_does_not_shift_rng_sequence() -> void:
	var rng_a: Rng = Rng.new(SEED)
	var rng_b: Rng = Rng.new(SEED)
	var with_pity: MeatSupply = MeatSupply.new(_config({"drop_chance": 0.3}), rng_a)
	var without: MeatSupply = MeatSupply.new(_config({"drop_chance": 0.3}), rng_b)
	with_pity.advance(100.0)
	for k: int in 20:
		with_pity.on_kill(Vector2.ZERO, EnemyManager.RANK_NORMAL)
		without.on_kill(Vector2.ZERO, EnemyManager.RANK_NORMAL)
	assert_eq(rng_a.randf(), rng_b.randf(), "保底觸發與否，之後的亂數序列相同")


func test_battle_heals_on_pickup() -> void:
	var battle: Battle = _battle()
	battle.combat_enabled = false
	battle.run.take_hit(battle.run.max_hp * 0.8)
	var before: float = battle.run.hp
	var expected: float = Formulas.meat_heal(
		battle.run.max_hp,
		battle.stats.heal_multiplier(),
		battle.meat.heal_ratio,
		battle.meat.heal_min
	)
	battle.meat.pickups.drop(battle.motor.position + Vector2(0.3, 0.0), 1.0)
	battle.step(STEP, ViewFrame.from_rect(VIEW))
	assert_eq(battle.step_meat_eaten, 1, "吃到一塊")
	var regen: float = battle.stats.regen() * STEP
	assert_almost_eq(
		battle.run.hp - before, expected + regen, 0.01, "回復 max(30, 15%) × (1 + 0.02 VIT)"
	)
	assert_almost_eq(battle.meat_healed, expected, 0.01, "記下本局烤肉回復量")


func test_battle_elite_kill_drops_meat_and_magnet_ignores_it() -> void:
	var battle: Battle = _battle()
	var elite: int = battle.enemies.type_elite[battle.enemies.type_ids.find(GRUNT)]
	var index: int = battle.enemies.spawn(elite, battle.motor.position + Vector2(1.6, 0.0))
	battle.enemies.hp[index] = 1.0
	for k: int in 200:
		battle.step(STEP, ViewFrame.from_rect(VIEW))
		if battle.run.kills > 0:
			break
	assert_eq(battle.run.kills, 1, "打死菁英")
	assert_eq(battle.meat.total_dropped, 1, "菁英必掉一塊")
	# 把烤肉搬到遠處，磁鐵吸不到它。
	battle.meat.pickups.positions[0] = battle.motor.position + Vector2(8.0, 0.0)
	battle.pickups.attract_all()
	battle.silver_pickups.attract_all()
	for k: int in 40:
		battle.step(STEP, ViewFrame.from_rect(VIEW))
	assert_eq(battle.meat.pickups.count, 1, "烤肉不受磁鐵影響，留在原地")


func test_meat_disabled_by_default_and_pity_only_while_stepping() -> void:
	var battle: Battle = _battle()
	battle.meat_enabled = false
	for k: int in 20:
		battle.step(STEP, ViewFrame.from_rect(VIEW))
	assert_almost_eq(battle.meat.since_last_drop, 0.0, EPSILON, "關閉時保底不計時")
	battle.meat_enabled = true
	for k: int in 20:
		battle.step(STEP, ViewFrame.from_rect(VIEW))
	assert_almost_eq(battle.meat.since_last_drop, 1.0, 0.001, "開啟後隨戰鬥推進計時")
	var fresh: Battle = Battle.new(
		battle.map,
		GameData.get_class_data("swordsman"),
		GameData.map_monsters("map_test_arena"),
		GameData.balance,
		Rng.new(SEED),
		GameData.skills
	)
	assert_false(fresh.meat_enabled, "Battle 預設不掉烤肉（Arena.run_meat 才開）")
