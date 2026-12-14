extends "res://tests/fixtures/baseline_test.gd"
## 逃竄金袋侏儒（SX-47、M-47.3；03-formulas.md 第 19 節「事件」）：讀現行資料，灰燼邊疆、固定種子；
## 不攻擊、不受傷，圍攻潮、菁英小隊、計時菁英、號角、火盆都關掉，時間表上的頭目當成已登場，
## 玩家直接搬位置。

const MAP_ID: String = "map_ashen_marches"
const DEEPS_ID: String = "map_nidavellir_deeps"
const SEED: int = 20261215
const DELTA: float = 1.0 / 30.0

var _gnome: Dictionary


func before_each() -> void:
	super()
	use_live_data()
	_gnome = GameData.get_balance_section("events").get("gnome", {})


func _make(map_id: String = MAP_ID, seed_value: int = SEED) -> Battle:
	var map_data: Dictionary = GameData.get_map(map_id)
	var map: ArenaMap = ArenaMap.from_layout(map_data.get("layout", {}))
	var battle: Battle = Battle.new(
		map,
		GameData.get_class_data("swordsman"),
		GameData.map_monsters(map_id),
		GameData.balance,
		Rng.new(seed_value),
		GameData.skills
	)
	battle.combat_enabled = false
	battle.player_damage_enabled = false
	battle.loot_enabled = true
	battle.gear_rng = Rng.new(seed_value + 1)
	battle.gear_drops = Arena.make_gear_drops(map_id, "swordsman", 0.0, battle.gear_rng)
	battle.director = SpawnDirector.new(battle, map_data, GameData.balance, null)
	var events: EventDirector = battle.director.events
	events.next_siege_at = INF
	events.next_squad_at = INF
	events.next_defense_at = INF
	battle.director.next_elite_at = INF
	battle.director._boss_spawned.fill(true)
	events.clear_braziers()
	return battle


func _view(battle: Battle) -> ViewFrame:
	return ViewFrame.around(
		battle.motor.position, ViewFrame.half_from(GameData.get_balance_section("camera"))
	)


func _run(battle: Battle, seconds: float) -> void:
	for k: int in roundi(seconds / DELTA):
		battle.step(DELTA, _view(battle))


func _kinds(battle: Battle) -> PackedStringArray:
	var kinds: PackedStringArray = []
	for entry: Dictionary in battle.director.history:
		kinds.append(str(entry["kind"]))
	return kinds


## 讓第一隻侏儒出現，回傳牠的索引。
func _spawn(battle: Battle) -> int:
	var gnomes: GreedGnomes = battle.director.events.gnomes
	battle.director.elapsed = gnomes.next_at - DELTA
	_run(battle, DELTA * 2.0)
	assert_true(gnomes.active(), "侏儒出現")
	return battle.enemies.index_of_uid(gnomes.uid)


func _index(battle: Battle) -> int:
	return battle.enemies.index_of_uid(battle.director.events.gnomes.uid)


## 打一下直擊，之後等過受擊間隔。
func _hit(battle: Battle) -> void:
	battle.enemies.damage(_index(battle), 9999.0)
	_run(battle, 0.3)


func test_schedule_on_both_maps() -> void:
	var windows: Array[Vector2] = EventSchedule.read_windows(_gnome["windows"])
	var life: float = float(_gnome["life"])
	var gap: float = float(GameData.get_balance_section("events")["global_gap"])
	for map_id: String in [MAP_ID, DEEPS_ID]:
		for seed_value: int in [1, 2, 3]:
			var battle: Battle = _make(map_id, seed_value)
			var events: EventDirector = battle.director.events
			var times: PackedFloat32Array = events.gnomes.times
			assert_eq(times.size(), windows.size(), "%s 種子 %d：三隻都排得進" % [map_id, seed_value])
			var cutoff: float = battle.director.calamity_time() - float(_gnome["calamity_cutoff"])
			for k: int in times.size():
				var at: float = times[k]
				assert_gte(at, windows[k].x, "不早於時間窗")
				assert_lt(at, cutoff, "災主前 %.0f 秒起不排" % float(_gnome["calamity_cutoff"]))
				for boss_at: float in battle.director.boss_times():
					assert_false(
						boss_at >= at and boss_at <= at + life,
						"%s：%.0f 秒的侏儒在場時沒有頭目登場（%.0f）" % [map_id, at, boss_at]
					)
				for horn: float in events.horn_times:
					assert_gte(absf(horn - at), gap - 1e-3, "和號角隔 %.0f 秒" % gap)
			gut.p("%s 種子 %d：%s" % [map_id, seed_value, times])


func test_pushed_rule() -> void:
	# 在場 30 秒碰到 150 秒的頭目：往後延 20 秒，延到不碰為止。
	var bosses: PackedFloat32Array = [150.0, 300.0]
	assert_eq(EventSchedule.pushed(130.0, bosses, 30.0, 20.0, [], 35.0), 170.0)
	assert_eq(EventSchedule.pushed(100.0, bosses, 30.0, 20.0, [], 35.0), 100.0)
	# 和號角不到 35 秒：推到號角之後 35 秒（再碰到頭目就再延）。
	assert_eq(EventSchedule.pushed(100.0, bosses, 30.0, 20.0, [90.0], 35.0), 125.0 + 20.0 * 2.0)
	var rng: Rng = Rng.new(1)
	var late: PackedFloat32Array = EventSchedule.plan_pushed(
		[Vector2(500.0, 520.0)], bosses, 30.0, 20.0, 480.0, [], 35.0, rng
	)
	assert_eq(late.size(), 0, "推到災主前的截止時間以後就不排")


func test_spawns_around_player_and_announces() -> void:
	var battle: Battle = _make()
	var index: int = _spawn(battle)
	var distance: float = battle.enemies.positions[index].distance_to(battle.motor.position)
	assert_between(
		distance,
		float(_gnome["spawn_distance_min"]) - 0.5,
		float(_gnome["spawn_distance_max"]) + 0.5,
		"在玩家 16～20 公尺外出現"
	)
	assert_has(_kinds(battle), GreedGnomes.KIND_APPEAR, "公告現身")
	assert_eq(battle.enemies.type_ids[battle.enemies.types[index]], str(_gnome["monster"]))


func test_hit_count_and_interval() -> void:
	var battle: Battle = _make()
	var enemies: EnemyManager = battle.enemies
	var index: int = _spawn(battle)
	var uid: int = enemies.uids[index]
	var full: float = enemies.hp[index]
	assert_false(enemies.damage(index, 99999.0), "一下打不死")
	assert_eq(enemies.hits_left[uid], 4, "扣一格")
	assert_almost_eq(enemies.hp[index], full * 0.8, 1e-3, "HP 跟著格數等比例")
	enemies.damage(index, 99999.0)
	assert_eq(enemies.hits_left[uid], 4, "受擊間隔內的直擊不算")
	assert_gt(enemies.last_voided, 0.0, "作廢的記在 last_voided")
	_run(battle, 0.3)
	index = _index(battle)
	enemies.damage(index, 1.0, false)
	assert_eq(enemies.hits_left[uid], 4, "持續傷害不算")
	enemies.damage(index, 1.0)
	assert_eq(enemies.hits_left[uid], 3, "間隔過了，再小的直擊也算一格")


func test_hazard_hits_do_not_count() -> void:
	var battle: Battle = _make()
	var index: int = _spawn(battle)
	var uid: int = battle.enemies.uids[index]
	var hits: HitLog = HitLog.new()
	hits.strike_flat(battle.enemies, index, 50.0, "hazard_test")
	assert_eq(battle.enemies.hits_left[uid], 5, "地圖危險不算")


func test_immune_to_hard_cc_but_slow_has_floor() -> void:
	var battle: Battle = _make()
	var enemies: EnemyManager = battle.enemies
	var index: int = _spawn(battle)
	var type: int = enemies.types[index]
	enemies.statuses.apply_freeze(index, type, 3.0)
	enemies.statuses.apply_stun(index, type, 3.0)
	enemies.statuses.apply_knockback(index, type, Vector2.RIGHT, 3.0)
	assert_eq(enemies.statuses.freeze_remaining[index], 0.0, "不會被凍結")
	assert_eq(enemies.statuses.stun_remaining[index], 0.0, "不會被暈眩")
	assert_eq(enemies.statuses.knock_remaining[index], 0.0, "不會被擊退")
	battle.motor.position = enemies.positions[index] + Vector2(2.0, 0.0)
	enemies.statuses.apply_slow(index, type, 0.1, 10.0)
	var before: Vector2 = enemies.positions[index]
	_run(battle, 0.5)
	index = _index(battle)
	var speed: float = enemies.positions[index].distance_to(before) / 0.5
	assert_gte(speed, float(_gnome["min_slowed_speed"]) * 0.85, "緩速最多壓到 4 m/s（%.2f）" % speed)


func test_flees_from_player() -> void:
	var battle: Battle = _make()
	var index: int = _spawn(battle)
	var start: Vector2 = battle.enemies.positions[index]
	battle.motor.position = start + (battle.motor.position - start).normalized() * 3.0
	var before: float = start.distance_to(battle.motor.position)
	_run(battle, 1.0)
	var after: float = battle.enemies.positions[_index(battle)].distance_to(battle.motor.position)
	assert_gt(after, before + 3.0, "一秒拉開距離（%.1f → %.1f）" % [before, after])


func test_taunts_when_far() -> void:
	var battle: Battle = _make()
	var gnomes: GreedGnomes = battle.director.events.gnomes
	_spawn(battle)
	_run(battle, float(_gnome["taunt_cooldown"]) + 0.2)
	assert_gt(gnomes.taunts, 0, "離玩家 ≥ 8 公尺、冷卻好了就嘲諷")
	var index: int = _index(battle)
	var before: Vector2 = battle.enemies.positions[index]
	gnomes.next_taunt_at = 0.0
	_run(battle, 0.3)
	assert_eq(gnomes.phase, GreedGnomes.PHASE_TAUNT, "嘲諷中")
	assert_lt(battle.enemies.positions[_index(battle)].distance_to(before), 0.3, "嘲諷時停下來")


func test_portal_then_escape_without_reward() -> void:
	var battle: Battle = _make()
	var gnomes: GreedGnomes = battle.director.events.gnomes
	_spawn(battle)
	_run(battle, float(_gnome["portal_at"]) + 0.2)
	assert_eq(gnomes.phase, GreedGnomes.PHASE_PORTAL, "第 25 秒開傳送門")
	assert_true(gnomes.gate_point.is_finite(), "有門")
	_run(battle, float(_gnome["life"]) - float(_gnome["portal_at"]))
	assert_false(gnomes.active(), "第 30 秒消失")
	assert_eq(gnomes.escaped, 1, "算逃掉")
	assert_eq(gnomes.killed, 0)
	assert_eq(battle.run.home_silver, 0, "沒有帶回的碎銀")
	assert_eq(battle.drop_field.count(), 0, "沒有裝備")
	assert_has(_kinds(battle), GreedGnomes.KIND_ESCAPED, "公告逃走")


func test_kill_rewards() -> void:
	var gear_counts: Dictionary[int, int] = {}
	for seed_value: int in [1, 2, 3, 4, 5, 6]:
		var battle: Battle = _make(MAP_ID, seed_value)
		var gnomes: GreedGnomes = battle.director.events.gnomes
		_spawn(battle)
		var silver_before: int = battle.silver_pickups.total_dropped
		for k: int in 5:
			_hit(battle)
		assert_false(gnomes.active(), "五下打倒")
		assert_eq(gnomes.killed, 1)
		var tier: int = battle.gear_drops.top_tier()
		var home: int = int(_gnome["reward_home_silver_per_tier"]) * tier
		assert_eq(battle.run.home_silver, home, "局外碎銀 120 × Tier（%d）" % tier)
		assert_gte(
			battle.silver_pickups.total_dropped - silver_before,
			int(_gnome["reward_silver_pieces"]),
			"噴出局內碎銀"
		)
		var gear: int = 0
		for drop: Dictionary in battle.drop_field.drop_list:
			if str(drop[GearDrops.KEY_KIND]) != GearDrops.KIND_GEAR:
				continue
			gear += 1
			var item: Dictionary = drop[GearDrops.KEY_ITEM]
			assert_gte(int(item["quality"]), GreedGnomes.MIN_REWARD_QUALITY, "只出藍、紫、橘")
			assert_eq(int(item["tier"]), tier, "地圖的最高階")
		assert_between(
			gear, int(_gnome["reward_gear_min"]), int(_gnome["reward_gear_max"]), "2～3 件裝備"
		)
		gear_counts[gear] = int(gear_counts.get(gear, 0)) + 1
		assert_has(_kinds(battle), GreedGnomes.KIND_KILLED, "公告打倒")
		assert_eq(battle.enemies.hit_count_kills.size(), 0, "擊殺紀錄取走了")
	gut.p("裝備件數分布：%s" % gear_counts)


func test_despawn_or_clear_gives_nothing() -> void:
	var battle: Battle = _make()
	var gnomes: GreedGnomes = battle.director.events.gnomes
	var index: int = _spawn(battle)
	battle.enemies.despawn(index)
	_run(battle, DELTA * 2.0)
	assert_false(gnomes.active(), "被移除就不管了")
	assert_eq(gnomes.killed, 0, "despawn 不算打倒")
	assert_eq(battle.run.home_silver, 0)
	var other: Battle = _make(MAP_ID, SEED + 1)
	_spawn(other)
	other.enemies.clear()
	_run(other, DELTA * 2.0)
	assert_eq(other.director.events.gnomes.killed, 0, "清場不算打倒")


func test_calamity_removes_gnome() -> void:
	var battle: Battle = _make()
	var gnomes: GreedGnomes = battle.director.events.gnomes
	_spawn(battle)
	battle.director.events.step_halted(battle, DELTA)
	assert_false(gnomes.active(), "災主戰時消失")
	assert_eq(gnomes.next_at, INF, "之後不再出現")
	_run(battle, DELTA * 2.0)
	assert_eq(gnomes.killed + gnomes.escaped, 0, "不算打倒也不算逃掉")


func test_no_attack_and_no_regular_loot() -> void:
	var battle: Battle = _make()
	battle.player_damage_enabled = true
	var index: int = _spawn(battle)
	battle.enemies.positions[index] = battle.motor.position + Vector2(0.6, 0.0)
	var hits_before: int = battle.enemies.total_hits
	battle.director.events.gnomes.next_taunt_at = 0.0
	_run(battle, 1.0)
	assert_eq(battle.enemies.total_hits, hits_before, "不攻擊")
