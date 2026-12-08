extends "res://tests/fixtures/baseline_test.gd"
## 號角低鳴與火山黑日（SX-42；03-formulas.md 第 19 節「事件」）：讀現行資料（快照裡沒有這兩個事件
## 的新欄位），灰燼邊疆、固定種子；不攻擊、不受傷，圍攻潮、菁英小隊、計時菁英、時間表上的頭目都關掉，
## 玩家直接搬位置。

const MAP_ID: String = "map_ashen_marches"
const SEED: int = 20261208
const DELTA: float = 1.0 / 30.0

var _defense: Dictionary
var _brazier: Dictionary


func before_each() -> void:
	super()
	use_live_data()
	var events: Dictionary = GameData.get_balance_section("events")
	_defense = events.get("defense", {})
	_brazier = events.get("brazier", {})


func _make() -> Battle:
	var map_data: Dictionary = GameData.get_map(MAP_ID)
	var map: ArenaMap = ArenaMap.from_layout(map_data.get("layout", {}))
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
	battle.director = SpawnDirector.new(battle, map_data, GameData.balance, null)
	var events: EventDirector = battle.director.events
	events.next_siege_at = INF
	events.next_squad_at = INF
	battle.director.next_elite_at = INF
	# 直接跳時間時頭目會一起登場（號角在頭目戰中不出現），所以時間表上的頭目都當成已登場。
	battle.director._boss_spawned.fill(true)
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


## 讓號角出現（火盆延後，免得搶在同一刻）。
func _horn(battle: Battle) -> EventDirector:
	var events: EventDirector = battle.director.events
	events.next_brazier_at = INF
	battle.director.elapsed = events.next_defense_at - DELTA
	_run(battle, DELTA * 2.0)
	assert_true(events.defense_active, "號角出現")
	return events


func _start_horn(battle: Battle) -> EventDirector:
	var events: EventDirector = _horn(battle)
	battle.motor.position = events.defense_center
	_run(battle, float(_defense["start_time"]) + DELTA * 2.0)
	assert_true(events.defense_started, "站滿 start_time 就開始")
	return events


func test_data_has_both_events() -> void:
	assert_gt(float(_defense.get("start_time", 0.0)), 0.0, "號角要走進圈才開始")
	assert_gt(int(_brazier.get("max_count", 0)), 0, "有火盆")


func test_horn_waits_then_fades_without_penalty() -> void:
	var battle: Battle = _make()
	var events: EventDirector = _horn(battle)
	assert_false(events.defense_started, "還沒開始")
	assert_has(_kinds(battle), EventDirector.KIND_DEFENSE_APPEAR, "公告：號角出現")
	assert_does_not_have(_kinds(battle), EventDirector.KIND_DEFENSE_START, "沒有開始的公告")
	assert_gt(
		battle.motor.position.distance_to(events.defense_center), events.defense_radius, "玩家在圈外"
	)
	_run(battle, float(_defense["idle_time"]) + 0.5)
	assert_false(events.defense_active, "沒人理就消失")
	assert_eq(events.defenses_ignored, 1, "算一次沒人理")
	assert_eq(events.defenses_lost, 0, "不算失敗")
	assert_eq(events.defenses_won, 0, "沒有獎勵")


func test_horn_needs_one_second_inside() -> void:
	var battle: Battle = _make()
	var events: EventDirector = _horn(battle)
	battle.motor.position = events.defense_center
	var start: float = float(_defense["start_time"])
	_run(battle, start * 0.5)
	assert_false(events.defense_started, "站不到 start_time 還沒開始")
	_run(battle, start * 0.5 + DELTA * 2.0)
	assert_true(events.defense_started, "累計 start_time 秒開始")
	assert_has(_kinds(battle), EventDirector.KIND_DEFENSE_START, "公告：開始")
	assert_almost_eq(
		events.defense_deadline,
		battle.director.elapsed + float(_defense["time_limit"]),
		0.2,
		"開始後才起算 time_limit"
	)


## 向量：hold_time 10、leave_grace 1.5、decay 0.15：站 4 秒 → 離圈 1.5 秒仍是 4 → 再 1 秒是 4 − 0.15 × 10 = 2.5。
func test_horn_grace_then_decay() -> void:
	var battle: Battle = _make()
	var events: EventDirector = _start_horn(battle)
	var outside: Vector2 = events.defense_center + Vector2.RIGHT * (events.defense_radius + 3.0)
	if battle.map.overlaps_circle(outside, battle.motor.radius):
		outside = events.defense_center + Vector2.LEFT * (events.defense_radius + 3.0)
	events.defense_held = 4.0
	battle.motor.position = outside
	_run(battle, float(_defense["leave_grace"]) - DELTA)
	assert_almost_eq(events.defense_held, 4.0, 1e-4, "緩衝內凍結")
	_run(battle, 1.0 + DELTA)
	var expected: float = (
		4.0 - float(_defense["decay_per_second"]) * float(_defense["hold_time"]) * 1.0
	)
	assert_almost_eq(events.defense_held, expected, 0.06, "之後每秒倒退 15% × hold_time")
	battle.motor.position = events.defense_center
	_run(battle, 0.5)
	assert_gt(events.defense_held, expected, "回到圈裡繼續累計")


func test_horn_success_shockwave() -> void:
	var battle: Battle = _make()
	var events: EventDirector = _start_horn(battle)
	var enemies: EnemyManager = battle.enemies
	var normal_type: int = -1
	var mini_type: int = -1
	for type_index: int in enemies.type_ids.size():
		var data: Dictionary = battle.roster[type_index]
		var rank: int = enemies.type_rank[type_index]
		if (
			normal_type < 0
			and rank == EnemyManager.RANK_NORMAL
			and not bool(data.get("knockback_immune", false))
		):
			normal_type = type_index
		if mini_type < 0 and rank == EnemyManager.RANK_MINIBOSS:
			mini_type = type_index
	assert_gte(normal_type, 0, "有一般怪")
	assert_gte(mini_type, 0, "有頭目")
	var center: Vector2 = events.defense_center
	var chests_before: int = battle.chests.count()
	events.defense_held = events.defense_hold_time - DELTA * 0.5
	var mob: int = enemies.spawn(normal_type, center + Vector2(2.0, 0.0))
	var far_mob: int = enemies.spawn(normal_type, center + Vector2(0.0, 9.0))
	var boss: int = enemies.spawn(mini_type, center + Vector2(-3.0, 0.0))
	var mob_uid: int = enemies.uids[mob]
	var far_uid: int = enemies.uids[far_mob]
	var boss_uid: int = enemies.uids[boss]
	battle.step(DELTA, _view(battle))
	assert_eq(events.defenses_won, 1, "守滿就成功")
	assert_false(events.defense_active, "號角收起")
	assert_eq(events.shockwaves, 1, "放一次震波")
	assert_eq(battle.chests.count(), chests_before + 1, "號角處掉一個寶箱")
	assert_has(_kinds(battle), EventDirector.KIND_DEFENSE_SUCCESS, "公告：成功")
	var statuses: EnemyStatuses = enemies.statuses
	var mob_now: int = enemies.uids.find(mob_uid)
	var far_now: int = enemies.uids.find(far_uid)
	var boss_now: int = enemies.uids.find(boss_uid)
	assert_gt(statuses.stun_remaining[mob_now], 0.0, "一般怪暈眩")
	assert_gt(statuses.knock_remaining[mob_now], 0.0, "一般怪被擊退")
	assert_gt(
		statuses.knock_direction[mob_now].dot(enemies.positions[mob_now] - center), 0.0, "往外推"
	)
	assert_eq(statuses.stun_remaining[far_now], 0.0, "範圍外的不受影響")
	assert_eq(statuses.stun_remaining[boss_now], 0.0, "頭目不暈眩")
	assert_eq(statuses.knock_remaining[boss_now], 0.0, "頭目不被擊退")


func test_horn_waits_for_boss_fight() -> void:
	var battle: Battle = _make()
	var events: EventDirector = battle.director.events
	events.next_brazier_at = INF
	var mini_id: String = ""
	for type_index: int in battle.enemies.type_ids.size():
		if battle.enemies.type_rank[type_index] == EnemyManager.RANK_MINIBOSS:
			mini_id = battle.enemies.type_ids[type_index]
			break
	var boss: BossController = battle.director.place_boss(
		battle, mini_id, battle.motor.position + Vector2(15.0, 0.0)
	)
	assert_not_null(boss, "放一隻頭目")
	var due: float = events.next_defense_at
	battle.director.elapsed = due - DELTA
	_run(battle, 3.0)
	assert_false(events.defense_active, "頭目戰中不插號角")
	battle.director.bosses.clear()
	_run(battle, 2.0)
	assert_true(events.defense_active, "頭目戰結束後就出現")


## 火盆在移動方向前方 120°、18～28 公尺；四個方向各放 20 次。
func test_brazier_spot_ahead_of_movement() -> void:
	var battle: Battle = _make()
	var half: float = deg_to_rad(float(_brazier["fan_deg"])) * 0.5
	var low: float = float(_brazier["distance_min"])
	var high: float = float(_brazier["distance_max"])
	var clearance: float = float(_brazier["clearance"])
	var found: int = 0
	for facing: Vector2 in [Vector2.RIGHT, Vector2.UP, Vector2.LEFT, Vector2.DOWN]:
		battle.motor.facing = facing
		for k: int in 20:
			var point: Vector2 = EventDirector.pick_ahead(battle, half, low, high, clearance)
			if not point.is_finite():
				continue
			found += 1
			var offset: Vector2 = point - battle.motor.position
			assert_between(offset.length(), low - 1e-3, high + 1e-3, "距離 18～28")
			assert_lte(absf(facing.angle_to(offset)), half + 1e-3, "在前方扇形內")
			assert_false(battle.map.overlaps_circle(point, clearance), "不壓障礙物")
			assert_true(battle.spawner.is_reachable(point), "走得到")
	assert_gt(found, 60, "大多找得到位置")


func test_brazier_lights_cumulatively_and_spawns_tough_elite() -> void:
	var battle: Battle = _make()
	var events: EventDirector = battle.director.events
	events.next_defense_at = INF
	battle.director.elapsed = events.next_brazier_at - DELTA
	_run(battle, DELTA * 2.0)
	assert_eq(events.brazier_points.size(), 1, "放了一座火盆")
	assert_has(_kinds(battle), EventDirector.KIND_BRAZIER_APPEAR, "公告：火盆出現")
	var point: Vector2 = events.brazier_points[0]
	var away: Vector2 = battle.motor.position
	var needed: float = float(_brazier["light_time"])
	battle.motor.position = point
	_run(battle, needed * 0.5)
	battle.motor.position = away
	_run(battle, 1.0)
	assert_almost_eq(events.brazier_progress[0], needed * 0.5, DELTA * 1.5, "離開不歸零")
	assert_eq(events.brazier_lit[0], 0, "還沒點燃")
	var enemies: EnemyManager = battle.enemies
	var elites_before: int = battle.director.elites_spawned
	battle.motor.position = point
	var lit_index: int = -1
	for k: int in roundi(needed / DELTA) + 4:
		var count_before: int = enemies.count
		battle.step(DELTA, _view(battle))
		if events.braziers_lit > 0:
			lit_index = enemies.count - 1
			assert_gt(enemies.count, count_before, "生了菁英")
			break
	assert_eq(events.braziers_lit, 1, "累計 light_time 秒點燃")
	assert_has(_kinds(battle), EventDirector.KIND_BRAZIER_LIT, "公告：點燃")
	assert_eq(battle.director.elites_spawned, elites_before + 1, "多一隻菁英")
	assert_eq(events.brazier_elites, 1, "火盆的菁英")
	assert_eq(enemies.type_rank[enemies.types[lit_index]], EnemyManager.RANK_ELITE, "是菁英")
	assert_almost_eq(
		enemies.hp_scales[lit_index],
		enemies.hp_scale * float(_brazier["elite_hp_multiplier"]),
		1e-4,
		"HP 再 × 1.5"
	)
	assert_almost_eq(
		enemies.hp[lit_index],
		enemies.type_max_hp[enemies.types[lit_index]] * enemies.hp_scales[lit_index],
		1e-2,
		"滿血"
	)
	var distance: float = enemies.positions[lit_index].distance_to(point)
	assert_between(
		distance,
		float(_brazier["elite_distance_min"]) - 1.0,
		float(_brazier["elite_distance_max"]) + 1.0,
		"生在火盆外 8～10 公尺"
	)
	assert_eq(events.darkness_target(point), 0.0, "點燃後恢復光照")


func test_brazier_goes_out_and_caps() -> void:
	var battle: Battle = _make()
	var events: EventDirector = battle.director.events
	events.next_defense_at = INF
	battle.director.elapsed = events.next_brazier_at - DELTA
	_run(battle, DELTA * 2.0)
	assert_eq(events.brazier_points.size(), 1, "放了一座")
	var point: Vector2 = events.brazier_points[0]
	var radius: float = float(_brazier["dim_radius"])
	var direction: Vector2 = (battle.motor.position - point).normalized()
	assert_eq(events.darkness_target(point + direction * (radius - 1.0)), 1.0, "22 公尺內變暗")
	assert_eq(events.darkness_target(point + direction * (radius + 1.0)), 0.0, "外面不變暗")
	_run(battle, float(_brazier["lifetime"]) + 0.5)
	assert_eq(events.brazier_points.size(), 0, "45 秒沒點就熄滅")
	assert_eq(events.braziers_out, 1, "熄滅一座")
	assert_has(_kinds(battle), EventDirector.KIND_BRAZIER_OUT, "公告：熄滅")
	var max_count: int = int(_brazier["max_count"])
	for k: int in max_count * 3:
		if not is_finite(events.next_brazier_at):
			break
		battle.director.elapsed = maxf(battle.director.elapsed, events.next_brazier_at - DELTA)
		_run(battle, DELTA * 2.0)
	assert_eq(events.braziers_placed, max_count, "每局最多 max_count 座")
	assert_eq(events.next_brazier_at, INF, "放滿就不再排")


## 號角與火盆同時到期時只出一個，另一個至少等 dynamic_gap 秒。
func test_horn_and_brazier_keep_apart() -> void:
	var battle: Battle = _make()
	var events: EventDirector = battle.director.events
	var due: float = 200.0
	events.next_defense_at = due
	events.next_brazier_at = due
	battle.director.elapsed = due - DELTA
	_run(battle, DELTA * 2.0)
	var gap: float = float(GameData.get_balance_section("events")["dynamic_gap"])
	assert_true(events.defense_active, "號角先出")
	assert_eq(events.brazier_points.size(), 0, "火盆同一刻不出")
	assert_gte(events.next_brazier_at, due + gap - DELTA * 2.0, "火盆等 dynamic_gap 秒")


func test_halt_clears_unlit_braziers_and_horn() -> void:
	var battle: Battle = _make()
	var events: EventDirector = _horn(battle)
	events.brazier_points.append_array([Vector2(1.0, 1.0), Vector2(2.0, 2.0)])
	events.brazier_lit.append_array([0, 1])
	events.brazier_progress.append_array([0.0, 2.0])
	events.brazier_deadline.append_array([INF, INF])
	events.halt()
	assert_false(events.defense_active, "號角收起")
	assert_eq(events.brazier_points.size(), 1, "未點燃的熄滅，點燃的留著")
	assert_eq(events.brazier_lit[0], 1, "留下的是點燃的")
	assert_eq(events.darkness_target(Vector2(1.0, 1.0)), 0.0, "不再變暗")
	assert_eq(events.next_brazier_at, INF, "之後不再放")
