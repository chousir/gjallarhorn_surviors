extends "res://tests/fixtures/baseline_test.gd"
## 生成導演：難度倍率、緩和期、波次表的時段與生成率、成群、HP 成長、菁英計時、頭目登場。
## 用 map_ashen_marches 的正式資料，玩家不攻擊、不受傷、站在原地。

const MAP_ID: String = "map_ashen_marches"
const SEED: int = 4242
const DELTA: float = 1.0 / 30.0

var _map_data: Dictionary


func before_all() -> void:
	super()
	_map_data = GameData.get_map(MAP_ID)


func _make(settings: DifficultySettings = null, loot: bool = false) -> Battle:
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
	battle.loot_enabled = loot
	battle.director = SpawnDirector.new(battle, _map_data, GameData.balance, settings)
	return battle


func _view(battle: Battle) -> ViewFrame:
	return ViewFrame.around(
		battle.motor.position, ViewFrame.half_from(GameData.get_balance_section("camera"))
	)


func _run(battle: Battle, seconds: float) -> void:
	for k: int in roundi(seconds / DELTA):
		battle.step(DELTA, _view(battle))


## 每一步都重擊頭目到它倒下（有階段門檻，一下打不死，要經過換階段演出）；玩家這段期間不會死。
func _slay(battle: Battle, boss: BossController, index: int) -> void:
	battle.test_invincible = true
	for k: int in roundi(10.0 / DELTA):
		if index == EnemyManager.NONE:
			return
		battle.enemies.damage(index, 1.0e6)
		_run(battle, DELTA)
		index = boss.index_in(battle.enemies)
	assert_eq(index, EnemyManager.NONE, "頭目倒下")


func _difficulty() -> DifficultySettings:
	return DifficultySettings.new(GameData.get_balance_section("difficulty"))


func test_difficulty_ranges_and_loot_bonus() -> void:
	var settings: DifficultySettings = _difficulty()
	for key: String in DifficultySettings.KEYS:
		assert_almost_eq(settings.multiplier(key), 1.0, 1e-6, "%s 預設 ×1" % key)
	settings.set_position(DifficultySettings.ENEMY_COUNT, 1.0)
	settings.set_position(DifficultySettings.ENEMY_HP, 0.5)
	settings.set_position(DifficultySettings.EVENTS, 2.0)
	assert_almost_eq(settings.multiplier(DifficultySettings.ENEMY_COUNT), 3.0, 1e-6, "數量全滿 ×3")
	assert_almost_eq(settings.multiplier(DifficultySettings.ENEMY_HP), 1.5, 1e-6, "血量一半 ×1.5")
	assert_almost_eq(settings.multiplier(DifficultySettings.EVENTS), 1.5, 1e-6, "超過 1 夾在 1")
	assert_almost_eq(settings.loot_bonus(), 0.5, 1e-6, "20% × (1 + 0.5 + 1)")


func test_difficulty_scales_monster_types() -> void:
	var plain: Battle = _make()
	var settings: DifficultySettings = _difficulty()
	settings.set_position(DifficultySettings.ENEMY_HP, 1.0)
	settings.set_position(DifficultySettings.ENEMY_DAMAGE, 1.0)
	settings.set_position(DifficultySettings.ENEMY_SPEED, 1.0)
	var hard: Battle = _make(settings)
	var speed_curve: Dictionary = GameData.get_balance_section("curves")["enemy_speed"]
	for type_index: int in plain.enemies.type_ids.size():
		var label: String = plain.enemies.type_ids[type_index]
		assert_almost_eq(
			hard.enemies.type_max_hp[type_index],
			plain.enemies.type_max_hp[type_index] * 2.0,
			1e-3,
			"%s HP ×2" % label
		)
		assert_almost_eq(
			hard.enemies.type_damage[type_index],
			plain.enemies.type_damage[type_index] * 1.5,
			1e-4,
			"%s 傷害 ×1.5" % label
		)
		assert_almost_eq(
			hard.enemies.type_speed[type_index],
			Curves.apply(speed_curve, plain.enemies.type_speed[type_index] * 1.5),
			1e-4,
			"%s 移速 ×1.5，再過移速上限曲線" % label
		)
	assert_almost_eq(hard.director.damage_scale, 1.5, 1e-6, "頭目範圍與投射物的傷害 ×1.5")


func test_grace_period_rate_and_speed() -> void:
	var battle: Battle = _make()
	var director: SpawnDirector = battle.director
	var config: Dictionary = GameData.get_balance_section("director")
	_run(battle, 10.0)
	assert_true(director.in_grace(), "10 秒在緩和期內")
	var table_rate: float = SpawnDirector._polyline(director._rate_points, director.elapsed)
	assert_almost_eq(
		director.current_rate(),
		table_rate * float(config["grace_rate_multiplier"]),
		1e-5,
		"緩和期生成率 ×0.2"
	)
	assert_almost_eq(
		battle.enemies.speed_scale, float(config["grace_speed_multiplier"]), 1e-6, "緩和期移速 ×0.6"
	)
	var during: int = director.spawned_total
	_run(battle, 25.0)
	assert_false(director.in_grace(), "35 秒緩和期結束")
	assert_almost_eq(battle.enemies.speed_scale, 1.0, 1e-6, "移速恢復")
	assert_almost_eq(
		director.current_rate(),
		SpawnDirector._polyline(director._rate_points, director.elapsed),
		1e-5,
		"緩和期後照波次表"
	)
	# 波次表前 30 秒 2.5 隻／秒：緩和期 10 秒 5 隻左右（成群的灰燼屍鬼一次 5 隻，會有出入）。
	gut.p("緩和期前 10 秒生成 %d 隻，到 35 秒共 %d 隻" % [during, director.spawned_total])
	var expected: float = table_rate * float(config["grace_rate_multiplier"]) * 10.0
	assert_between(
		float(during), expected * 0.4, expected * 2.0, "前 10 秒只生約 %.0f 隻（×0.2）" % expected
	)
	assert_gt(director.spawned_total - during, during, "緩和期結束後明顯變多")


func test_segments_choose_types_and_groups() -> void:
	var battle: Battle = _make()
	var director: SpawnDirector = battle.director
	var weights: PackedFloat32Array = director._segment_weights[0]
	var counts: Dictionary[String, int] = {}
	for k: int in 200:
		battle.enemies.clear()
		director.spawn_from(battle, weights, _view(battle), 50)
		for index: int in battle.enemies.count:
			var monster_id: String = battle.enemies.type_ids[battle.enemies.types[index]]
			counts[monster_id] = counts.get(monster_id, 0) + 1
	gut.p("第一時段抽 200 次：%s" % counts)
	var allowed: Dictionary = _map_data["waves"]["segments"][0]["weights"]
	for monster_id: String in counts:
		assert_true(allowed.has(monster_id), "%s 在第一時段的權重表裡" % monster_id)
	assert_eq(director.segment_at(0.0), 0, "0 秒是第一時段")
	assert_eq(director.segment_at(130.0), 1, "130 秒是第二時段")
	assert_eq(director.segment_at(700.0), 4, "700 秒是第五時段")
	# 灰燼屍鬼成群出現（group_size 5）。
	var twig: int = battle.enemies.type_index_of("mob_draugr")
	battle.enemies.clear()
	var made: int = director.spawn_group(battle, twig, Vector2(0.0, 8.0), 50)
	assert_between(made, 3, 5, "一群 3～5 隻（壓到障礙物的略過）")
	for index: int in battle.enemies.count:
		assert_lt(
			battle.enemies.positions[index].distance_to(Vector2(0.0, 8.0)), 1.7, "散在 group_spread 內"
		)


func test_normal_cap_leaves_room_for_events() -> void:
	var battle: Battle = _make()
	assert_eq(battle.director.normal_cap(), 180, "200 × 90%")
	var settings: DifficultySettings = _difficulty()
	settings.set_position(DifficultySettings.ENEMY_COUNT, 1.0)
	var crowded: Battle = _make(settings)
	assert_eq(crowded.director.normal_cap(), 540, "敵人數量 ×3：600 × 90%")
	battle.director.elapsed = 380.0
	# 只看平時的生成：圍攻潮（事件）、頭目與它的召喚都會超過 90%，這裡關掉。
	battle.director.events.next_siege_at = INF
	battle.director._boss_spawned.fill(true)
	_run(battle, 60.0)
	assert_lte(battle.enemies.count, 180, "平時的生成不超過 180")
	assert_gte(battle.enemies.count, 168, "高生成率時很快接近上限")


func test_hp_grows_with_time_but_not_for_bosses() -> void:
	var battle: Battle = _make()
	var director: SpawnDirector = battle.director
	director.elapsed = 479.999
	_run(battle, DELTA)
	assert_almost_eq(battle.enemies.hp_scale, 2.6, 1e-3, "480 秒 HP ×2.6")
	var draugr: int = battle.enemies.type_index_of("mob_draugr")
	var index: int = battle.enemies.spawn(draugr, Vector2(20.0, 0.0))
	assert_almost_eq(battle.enemies.hp[index], 30.0 * battle.enemies.hp_scale, 0.01, "新生成的怪套用")
	var boss: int = director.spawn_boss(battle, 0, _view(battle))
	assert_ne(boss, EnemyManager.NONE, "頭目登場")
	assert_almost_eq(battle.enemies.hp[boss], 25700.0, 0.01, "頭目的 HP 不隨時間成長")


func test_bosses_arrive_on_schedule_offscreen() -> void:
	var battle: Battle = _make()
	var director: SpawnDirector = battle.director
	var times: PackedFloat32Array = director.boss_times()
	assert_eq(times, PackedFloat32Array([150.0, 300.0, 450.0, 600.0, 720.0]), "SV-12 的登場時間")
	director.elapsed = 149.0
	_run(battle, 0.9)
	assert_eq(director.bosses_spawned, 0, "149.9 秒還沒登場")
	var arrived: Array[Dictionary] = []
	for k: int in 6:
		_run(battle, DELTA)
		arrived.append_array(director.announcements)
	assert_eq(director.bosses_spawned, 1, "150 秒登場")
	assert_eq(arrived.size(), 1, "一則公告")
	assert_eq(arrived[0], {"kind": SpawnDirector.ANNOUNCE_BOSS, "id": "mini_pyre_ravager"}, "公告內容")
	var index: int = director.bosses[0].index_in(battle.enemies)
	var position: Vector2 = battle.enemies.positions[index]
	var margin: float = (
		float(GameData.get_balance_section("spawner")["view_margin"])
		+ float(GameData.get_balance_section("director")["boss_extra_margin"])
	)
	assert_false(_view(battle).grown(margin - 0.5).contains(position), "頭目生在畫面外更遠處")
	# 頭目從畫面下緣露出的頭也要在畫面外（身高 ÷ tan(俯角) + 半徑 ≤ 邊距）。
	var pitch: float = deg_to_rad(float(GameData.get_balance_section("camera")["pitch_deg"]))
	for monster: Dictionary in GameData.map_monsters(MAP_ID):
		if str(monster.get("rank", "normal")) == "normal":
			continue
		assert_lte(
			float(monster["height"]) / tan(pitch) + float(monster["radius"]),
			margin,
			"%s 登場時整隻在畫面外" % monster["id"]
		)
	assert_true(director.bosses[0].calamity == false, "頭目不是災主")


func test_calamity_kill_clears_the_run() -> void:
	var battle: Battle = _make()
	var director: SpawnDirector = battle.director
	var index: int = director.spawn_boss(battle, 4, _view(battle))
	assert_true(director.bosses[0].calamity, "第 5 個是災主")
	assert_eq(director.announcements[0]["kind"], SpawnDirector.ANNOUNCE_CALAMITY, "災主降臨的公告")
	_slay(battle, director.bosses[0], index)
	assert_true(battle.run.cleared, "擊殺災主 = 通關")
	assert_true(battle.is_over(), "戰鬥結束")
	var elapsed: float = battle.run.elapsed
	_run(battle, 1.0)
	assert_eq(battle.run.elapsed, elapsed, "通關後不再推進")


func test_killing_a_miniboss_does_not_clear() -> void:
	var battle: Battle = _make()
	var index: int = battle.director.spawn_boss(battle, 0, _view(battle))
	_slay(battle, battle.director.bosses[0], index)
	assert_false(battle.run.cleared, "頭目死亡不算通關")
	assert_eq(battle.director.bosses.size(), 0, "控制器移除")


func test_elite_schedule_follows_the_table() -> void:
	var battle: Battle = _make(null, true)
	var director: SpawnDirector = battle.director
	assert_almost_eq(director.next_elite_at, 35.0, 1e-6, "第一隻 35 秒")
	_run(battle, 36.0)
	assert_eq(director.elites_spawned, 1, "35 秒一隻菁英")
	var gap: float = director.next_elite_at - 35.0
	assert_between(gap, 32.0, 48.0, "下一隻在 40 ± 8 秒後")
	var quiet: Battle = _make(null, false)
	_run(quiet, 40.0)
	assert_eq(quiet.director.elites_spawned, 0, "戰利品關閉時不出菁英")
	var settings: DifficultySettings = _difficulty()
	settings.set_position(DifficultySettings.EVENTS, 1.0)
	var busy: Battle = _make(settings, true)
	_run(busy, 36.0)
	assert_between(busy.director.next_elite_at - 35.0, 32.0 / 1.5, 48.0 / 1.5, "事件 ×1.5：間隔 ÷ 1.5")


func test_same_seed_same_run() -> void:
	var a: Battle = _make(null, true)
	var b: Battle = _make(null, true)
	_run(a, 60.0)
	_run(b, 60.0)
	assert_eq(a.enemies.count, b.enemies.count, "同種子同數量")
	assert_eq(
		a.enemies.positions.slice(0, a.enemies.count),
		b.enemies.positions.slice(0, b.enemies.count),
		"位置相同"
	)
