extends "res://tests/fixtures/baseline_test.gd"
## 一整局的生成導演：用 map_ashen_marches 的正式資料、固定種子，玩家站在原地、
## 不攻擊、不受傷，每 5 秒把一般怪全部打死（模擬清怪；圍攻潮量測的那 1 秒不清，所以那段時間場上的
## 增加 = 生成），headless 跑 750 秒。驗證：
## - 緩和期：前 30 秒的生成量是波次表的 20%、移速 ×0.6。
## - 頭目在 2:30／5:00／7:30／10:00、災主在 12:00 登場（誤差一步）。
## - 圍攻潮：第一波 2:00；之後每 90 ± 15 秒（÷ 事件倍率），頭目登場前後 20 秒內順延；
##   預告 2 秒；1 秒內場上增加的怪 ≥ 該波數量的 80%；四個象限各 ≥ 15%；沒有一隻生在畫面內。
## - 菁英：照波次表計時的菁英數在表訂的範圍內；菁英小隊讓總數增加。

const MAP_ID: String = "map_ashen_marches"
const SEED: int = 20261117
const DELTA: float = 1.0 / 30.0
const RUN_SECONDS: float = 750.0
## 模擬玩家清怪的間隔（秒）。
const CULL_INTERVAL: float = 5.0
const STEP_TOLERANCE: float = DELTA + 1e-4

var _map_data: Dictionary
var _events: Dictionary
## 跑一局的紀錄（before_all 跑一次，各測試讀）。
var _boss_arrivals: PackedFloat32Array = []
var _warnings: PackedFloat32Array = []
var _sieges: Array[Dictionary] = []
var _grace_spawned: int = 0
var _grace_speed_ok: bool = true
var _battle: Battle


func before_all() -> void:
	super()
	_map_data = GameData.get_map(MAP_ID)
	_events = GameData.get_balance_section("events")
	_battle = _make(null)
	_run_full(_battle)


func _make(settings: DifficultySettings) -> Battle:
	var map: ArenaMap = ArenaMap.from_layout(_map_data.get("layout", {}))
	var battle: Battle = Battle.new(
		map,
		GameData.get_class_data("swordsman"),
		GameData.map_monsters(MAP_ID),
		GameData.balance,
		Rng.new(SEED),
		GameData.skills
	)
	battle.combat_enabled = false
	battle.player_damage_enabled = false
	battle.loot_enabled = true
	battle.director = SpawnDirector.new(battle, _map_data, GameData.balance, settings)
	return battle


func _view(battle: Battle) -> ViewFrame:
	return ViewFrame.around(
		battle.motor.position, ViewFrame.half_from(GameData.get_balance_section("camera"))
	)


func _run_full(battle: Battle) -> void:
	var director: SpawnDirector = battle.director
	var pending: Dictionary = {}
	for step: int in roundi(RUN_SECONDS / DELTA):
		var before: int = battle.enemies.count
		battle.step(DELTA, _view(battle))
		var now: float = director.elapsed
		if director.in_grace() and not is_equal_approx(battle.enemies.speed_scale, 0.6):
			_grace_speed_ok = false
		if now <= 30.0:
			_grace_spawned = director.spawned_total
		for announcement: Dictionary in director.announcements:
			var kind: String = str(announcement["kind"])
			if kind == SpawnDirector.ANNOUNCE_BOSS or kind == SpawnDirector.ANNOUNCE_CALAMITY:
				_boss_arrivals.append(now)
			elif kind == EventDirector.KIND_SIEGE_WARNING:
				_warnings.append(now)
			elif kind == EventDirector.KIND_SIEGE:
				pending = {
					"at": now,
					"wanted": director.events.siege_count(now),
					"from": before,
					"spawned": director.events.last_siege_count,
				}
		# 模擬玩家清怪：每 CULL_INTERVAL 秒把一般怪（不含菁英、頭目）全部打死，量測圍攻潮的那 1 秒除外。
		# 不清的話場上會塞滿容量（600），之後什麼都生不出來。
		# 圍攻潮前 3 秒也不清：被打死的怪在下一步才移除，會讓「增加的數量」少算。
		if (
			pending.is_empty()
			and director.events.next_siege_at - now > 3.0
			and step % roundi(CULL_INTERVAL / DELTA) == 0
		):
			_cull(battle)
		# 圍攻潮發動後 1 秒：看這段時間場上增加了多少、新的怪在哪裡（怪不會死，索引不變）。
		if not pending.is_empty() and now >= float(pending["at"]) + 1.0 - 1e-4:
			pending["to"] = battle.enemies.count
			pending["quadrants"] = _quadrants(battle, int(pending["from"]), int(pending["to"]))
			_sieges.append(pending)
			pending = {}


func _cull(battle: Battle) -> void:
	var enemies: EnemyManager = battle.enemies
	for index: int in enemies.count:
		if enemies.type_rank[enemies.types[index]] == EnemyManager.RANK_NORMAL:
			enemies.damage(index, 1.0e9)


func _quadrants(battle: Battle, from: int, to: int) -> PackedInt32Array:
	var result: PackedInt32Array = [0, 0, 0, 0]
	var center: Vector2 = battle.motor.position
	for index: int in range(from, to):
		var offset: Vector2 = battle.enemies.positions[index] - center
		result[(1 if offset.x >= 0.0 else 0) + (2 if offset.y >= 0.0 else 0)] += 1
	return result


func test_grace_period() -> void:
	var director: SpawnDirector = _battle.director
	# 0～30 秒的波次表 4 隻／秒 × 0.2 = 24 隻左右（成群的灰燼屍鬼一次 5 隻，會有出入）；
	# 緩和期之後是 2.0～2.4 隻／秒 × 1，所以緩和期每秒的生成量仍不到之後的一半。
	gut.p("緩和期 30 秒生成 %d 隻" % _grace_spawned)
	assert_between(_grace_spawned, 15, 32, "緩和期生成量少（S1.4-11）")
	assert_true(_grace_speed_ok, "緩和期移速 ×0.6")
	assert_almost_eq(_battle.enemies.speed_scale, 1.0, 1e-6, "之後恢復")
	assert_gt(director.spawned_total, 300, "一局正常生成很多怪")


func test_bosses_arrive_on_time() -> void:
	gut.p("頭目與災主登場：%s" % _boss_arrivals)
	var expected: PackedFloat32Array = [150.0, 300.0, 450.0, 600.0, 720.0]
	assert_eq(_boss_arrivals.size(), expected.size(), "4 頭目 + 1 災主")
	for k: int in mini(expected.size(), _boss_arrivals.size()):
		assert_almost_eq(_boss_arrivals[k], expected[k], STEP_TOLERANCE, "第 %d 隻準時" % (k + 1))


func test_siege_schedule() -> void:
	var siege: Dictionary = _events["siege"]
	var quiet: float = float(_events["quiet_around_boss"])
	var times: PackedFloat32Array = []
	for wave: Dictionary in _sieges:
		times.append(float(wave["at"]))
	gut.p("圍攻潮：%s；預告：%s" % [times, _warnings])
	assert_gte(times.size(), 5, "12 分鐘內至少 5 波")
	assert_almost_eq(times[0], float(siege["first_time"]), STEP_TOLERANCE, "第一波 2:00")
	for k: int in times.size():
		assert_almost_eq(
			times[k] - _warnings[k], float(siege["warning_time"]), STEP_TOLERANCE, "預告 2 秒"
		)
		for boss_time: float in _battle.director.boss_times():
			assert_true(
				absf(times[k] - boss_time) >= quiet - STEP_TOLERANCE,
				"第 %d 波不在頭目登場（%.0f 秒）前後 20 秒內" % [k + 1, boss_time]
			)
		if k > 0:
			var gap: float = times[k] - times[k - 1]
			var low: float = float(siege["interval"]) - float(siege["interval_jitter"])
			var high: float = (
				float(siege["interval"]) + float(siege["interval_jitter"]) + quiet * 2.0
			)
			assert_between(gap, low - STEP_TOLERANCE, high, "間隔 90 ± 15 秒（順延另計）")


func test_siege_spawns_around_the_screen() -> void:
	for wave: Dictionary in _sieges:
		var added: int = int(wave["to"]) - int(wave["from"])
		var wanted: int = int(wave["wanted"])
		var quadrants: PackedInt32Array = wave["quadrants"]
		gut.p(
			(
				"%.1f 秒：要 %d、1 秒內增加 %d（圍攻潮生成 %d）、象限 %s"
				% [float(wave["at"]), wanted, added, int(wave["spawned"]), quadrants]
			)
		)
		assert_gte(added, ceili(wanted * 0.8), "1 秒內增加 ≥ 80%")
		for quadrant: int in quadrants:
			assert_gte(float(quadrant), added * 0.15, "四個象限各 ≥ 15%")


func test_siege_spawns_offscreen() -> void:
	# 單獨發動一波，檢查每一隻的位置都在畫面外。
	var battle: Battle = _make(null)
	battle.director.elapsed = 200.0
	var view: ViewFrame = _view(battle)
	var spawned: int = battle.director.events.trigger_siege(battle, view)
	assert_eq(spawned, battle.director.events.siege_count(200.0), "數量 = 20 + 6 × 分鐘")
	for index: int in battle.enemies.count:
		var position: Vector2 = battle.enemies.positions[index]
		assert_false(view.contains(position), "生在畫面外：%s" % position)
		assert_false(battle.map.overlaps_circle(position, battle.enemies.radii[index]), "不壓到障礙物")


func test_siege_count_scales_with_sliders() -> void:
	var settings: DifficultySettings = DifficultySettings.new(
		GameData.get_balance_section("difficulty")
	)
	settings.set_position(DifficultySettings.ENEMY_COUNT, 1.0)
	settings.set_position(DifficultySettings.EVENTS, 1.0)
	var crowded: Battle = _make(settings)
	var base: int = _battle.director.events.siege_count(300.0)
	assert_eq(base, 50, "5 分鐘：20 + 6 × 5")
	assert_eq(crowded.director.events.siege_count(300.0), roundi(50 * 3.0 * 1.5), "× 數量 × 事件")
	assert_lt(crowded.director.events.next_siege_at, INF, "事件倍率只改頻率與數量，第一波時間照表")


func test_elites_in_range_and_squads_add_more() -> void:
	var director: SpawnDirector = _battle.director
	var waves: Dictionary = _map_data["waves"]
	var squad_elites: int = director.events.squad_elites
	var scheduled: int = director.elites_spawned - squad_elites
	# 表訂：第一次 first_elite 秒，之後每段的 elite_interval ± elite_jitter；每次出該段的 elite_count 隻。
	var jitter: float = float(waves["elite_jitter"])
	var segments: Array = waves["segments"]
	var t_low: float = float(waves["first_elite"])
	var t_high: float = t_low
	var low: int = 0
	var high: int = 0
	while t_low < RUN_SECONDS:
		var segment: Dictionary = segments[_battle.director.segment_at(t_low)]
		high += int(segment.get("elite_count", 1))
		t_low += float(segment["elite_interval"]) - jitter
	while t_high < RUN_SECONDS:
		var segment: Dictionary = segments[_battle.director.segment_at(t_high)]
		low += int(segment.get("elite_count", 1))
		t_high += float(segment["elite_interval"]) + jitter
	gut.p(
		(
			"750 秒菁英：照表 %d（表訂 %d～%d）、菁英小隊 %d 次 %d 隻、定點防守 %d 次"
			% [
				scheduled,
				low,
				high,
				director.events.squads,
				squad_elites,
				director.events.defenses_lost
			]
		)
	)
	assert_between(scheduled, low, high, "照波次表計時的菁英數在表訂範圍內")
	assert_gte(director.events.squads, 2, "菁英小隊發動")
	assert_gte(squad_elites, director.events.squads * 3, "每次 3～5 隻")
	assert_lte(squad_elites, director.events.squads * 5, "每次 3～5 隻")
	assert_eq(director.elites_spawned, scheduled + squad_elites, "總數 = 照表 + 小隊")


func test_defense_event_rewards_a_free_draft() -> void:
	var battle: Battle = _make(null)
	battle.draft_enabled = true
	var events: EventDirector = battle.director.events
	events.next_siege_at = INF
	events.next_squad_at = INF
	battle.director.next_elite_at = INF
	battle.director.elapsed = events.next_defense_at - DELTA
	var chests_before: int = battle.chests.count()
	for k: int in 3:
		battle.step(DELTA, _view(battle))
	assert_true(events.defense_active, "號角插下")
	var hold: float = events.defense_hold_time
	# 走進號角圈站著。
	for k: int in roundi(10.0 / DELTA):
		var to_center: Vector2 = events.defense_center - battle.motor.position
		battle.move_player(
			to_center.normalized() if to_center.length() > 1.0 else Vector2.ZERO, DELTA
		)
		battle.step(DELTA, _view(battle))
	for k: int in roundi((hold + 1.0) / DELTA):
		battle.step(DELTA, _view(battle))
		if not events.defense_active:
			break
	assert_false(events.defense_active, "守滿就結束")
	assert_eq(events.defenses_won, 1, "成功")
	assert_eq(battle.chests.count(), chests_before, "不掉寶箱")
	assert_eq(battle.bonus_drafts.size(), 1, "一次免費三選一")
	assert_true(battle.awaiting_draft(), "停下來選卡")


func test_defense_sinks_when_ignored() -> void:
	var battle: Battle = _make(null)
	var events: EventDirector = battle.director.events
	events.next_siege_at = INF
	events.next_squad_at = INF
	battle.director.elapsed = events.next_defense_at - DELTA
	var sink: float = float(_events["defense"]["sink_time"])
	for k: int in roundi((sink + 1.0) / DELTA):
		battle.step(DELTA, _view(battle))
	assert_false(events.defense_active, "沒去就沉沒")
	assert_eq(events.defenses_ignored, 1, "算一次沒人理")
	assert_eq(events.defenses_lost, 0, "不算失敗")
	assert_eq(events.defenses_won, 0, "沒有獎勵")
