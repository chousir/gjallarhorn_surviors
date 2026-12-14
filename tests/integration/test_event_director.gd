extends "res://tests/fixtures/baseline_test.gd"
## 號角低鳴與火山黑日（SX-42、M-47；03-formulas.md 第 19 節「事件」）：讀現行資料，灰燼邊疆（號角的
## 時間與落點另外跑尼達維勒深淵）、固定種子；不攻擊、不受傷，圍攻潮、菁英小隊、計時菁英、時間表上的
## 頭目都關掉，玩家直接搬位置。

const MAP_ID: String = "map_ashen_marches"
const DEEPS_ID: String = "map_nidavellir_deeps"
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


## braziers：開局要不要放火盆（號角的測試不放，免得公告與菁英搶在一起）。
func _make(map_id: String = MAP_ID, seed_value: int = SEED, braziers: bool = false) -> Battle:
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
	battle.director = SpawnDirector.new(battle, map_data, GameData.balance, null)
	var events: EventDirector = battle.director.events
	events.next_siege_at = INF
	events.next_squad_at = INF
	battle.director.next_elite_at = INF
	# 直接跳時間時頭目會一起登場，所以時間表上的頭目都當成已登場。
	battle.director._boss_spawned.fill(true)
	if not braziers:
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


## 讓號角出現。
func _horn(battle: Battle) -> EventDirector:
	var events: EventDirector = battle.director.events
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


## 號角圈外的一點（不壓障礙物）。
func _outside(battle: Battle, events: EventDirector) -> Vector2:
	for direction: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		var point: Vector2 = events.defense_center + direction * (events.defense_radius + 3.0)
		if not battle.map.overlaps_circle(point, battle.motor.radius):
			return point
	return events.defense_center + Vector2.RIGHT * (events.defense_radius + 3.0)


func test_data_has_both_events() -> void:
	assert_gt(float(_defense.get("start_time", 0.0)), 0.0, "號角要走進圈才開始")
	assert_false(EventSchedule.read_windows(_defense.get("windows", [])).is_empty(), "號角有時間窗")
	assert_gt(int(_brazier.get("count", 0)), 0, "有火盆")


## 開局排好的號角：一個窗一支，都離頭目登場夠遠、在災主之前，彼此隔 global_gap 秒；兩張圖、幾個種子。
func test_horn_schedule_follows_rules() -> void:
	var clearance: float = float(_defense["boss_clearance"])
	var gap: float = float(GameData.get_balance_section("events")["global_gap"])
	var windows: int = EventSchedule.read_windows(_defense["windows"]).size()
	for map_id: String in [MAP_ID, DEEPS_ID]:
		for seed_value: int in [1, 2, 3]:
			var battle: Battle = _make(map_id, seed_value)
			var events: EventDirector = battle.director.events
			var times: PackedFloat32Array = events.horn_times
			var label: String = "%s 種子 %d" % [map_id, seed_value]
			assert_eq(times.size(), windows, "%s：一個窗一支" % label)
			assert_eq(events.next_defense_at, times[0], "%s：第一支" % label)
			for k: int in times.size():
				for boss_time: float in battle.director.boss_times():
					assert_gte(absf(times[k] - boss_time), clearance, "%s：離頭目夠遠" % label)
				assert_lt(times[k], battle.director.calamity_time(), "%s：在災主之前" % label)
				if k > 0:
					assert_gte(times[k] - times[k - 1], gap, "%s：彼此隔 global_gap" % label)


## 號角插在玩家周圍 360°、distance_min～max 的空地（不只前方）；兩張圖。
func test_horn_spot_all_around_player() -> void:
	var low: float = float(_defense["distance_min"])
	var high: float = float(_defense["distance_max"])
	for map_id: String in [MAP_ID, DEEPS_ID]:
		var battle: Battle = _make(map_id)
		var events: EventDirector = battle.director.events
		battle.motor.facing = Vector2.RIGHT
		var behind: int = 0
		var placed: int = 0
		for k: int in 12:
			events.defense_active = false
			events.next_defense_at = battle.director.elapsed
			_run(battle, DELTA)
			if not events.defense_active:
				continue
			placed += 1
			var offset: Vector2 = events.defense_center - battle.motor.position
			assert_between(offset.length(), low - 1e-3, high + 1e-3, "%s：距離" % map_id)
			assert_false(
				battle.map.overlaps_circle(events.defense_center, float(_defense["clearance"])),
				"%s：不壓障礙物" % map_id
			)
			assert_true(battle.spawner.is_reachable(events.defense_center), "%s：走得到" % map_id)
			if offset.dot(battle.motor.facing) < 0.0:
				behind += 1
		assert_gte(placed, 10, "%s：大多放得下" % map_id)
		assert_gt(behind, 0, "%s：也會在身後（360°）" % map_id)
		assert_eq(events.defense_radius, float(_defense["radius"]), "圈半徑")


func test_horn_waits_then_sinks_without_penalty() -> void:
	var battle: Battle = _make()
	var events: EventDirector = _horn(battle)
	assert_false(events.defense_started, "還沒開始")
	assert_has(_kinds(battle), EventDirector.KIND_DEFENSE_APPEAR, "公告：號角出現")
	assert_does_not_have(_kinds(battle), EventDirector.KIND_DEFENSE_START, "沒有開始的公告")
	assert_gt(
		battle.motor.position.distance_to(events.defense_center), events.defense_radius, "玩家在圈外"
	)
	_run(battle, float(_defense["sink_time"]) - 1.0)
	assert_true(events.defense_active, "沉沒前還在")
	_run(battle, 1.5)
	assert_false(events.defense_active, "sink_time 秒沒人理就沉沒")
	assert_eq(events.defenses_ignored, 1, "算一次沒人理")
	assert_eq(events.defenses_lost, 0, "不算失敗")
	assert_eq(events.defenses_won, 0, "沒有獎勵")
	assert_eq(events.horn_stage, 1, "這一次用掉了（不留到下一次）")
	assert_eq(events.next_defense_at, events.horn_times[1], "下一支照排好的時間")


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


## 向量：hold_time 10、leave_grace 1.5、decay 0.15：站 4 秒 → 離圈 1.5 秒仍是 4 → 再 1 秒是 4 − 0.15 × 10 = 2.5。
func test_horn_grace_then_decay() -> void:
	var battle: Battle = _make()
	var events: EventDirector = _start_horn(battle)
	events.defense_held = 4.0
	battle.motor.position = _outside(battle, events)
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


## 開始後離開，進度退回 0 就沉寂（算失敗；沒有開始後的時限）。
func test_horn_fails_when_progress_drains() -> void:
	var battle: Battle = _make()
	var events: EventDirector = _start_horn(battle)
	events.defense_held = 1.0
	battle.motor.position = _outside(battle, events)
	var per_second: float = float(_defense["decay_per_second"]) * float(_defense["hold_time"])
	_run(battle, float(_defense["leave_grace"]) + 1.0 / per_second - 0.2)
	assert_true(events.defense_active, "還有進度就還在")
	_run(battle, 0.4)
	assert_false(events.defense_active, "退光就沉寂")
	assert_eq(events.defenses_lost, 1, "算失敗")
	assert_has(_kinds(battle), EventDirector.KIND_DEFENSE_FAIL, "公告：沉寂")
	assert_true(battle.bonus_drafts.is_empty(), "沒有獎勵")


func test_horn_success_shockwave_and_free_draft() -> void:
	var battle: Battle = _make()
	battle.draft_enabled = true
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
	var levels_before: int = battle.pending_levels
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
	assert_eq(battle.chests.count(), chests_before, "不再掉寶箱")
	assert_eq(
		battle.bonus_drafts,
		PackedInt32Array([int(_defense["reward_min_quality"])]),
		"給一次免費三選一（保底品質）"
	)
	assert_eq(battle.pending_levels, levels_before, "不佔升級的次數")
	assert_has(_kinds(battle), EventDirector.KIND_DEFENSE_SUCCESS, "公告：成功")
	var statuses: EnemyStatuses = enemies.statuses
	var mob_now: int = enemies.uids.find(mob_uid)
	var far_now: int = enemies.uids.find(far_uid)
	var boss_now: int = enemies.uids.find(boss_uid)
	assert_almost_eq(
		statuses.stun_remaining[mob_now], float(_defense["shockwave_stun"]), 0.3, "一般怪暈眩"
	)
	assert_gt(statuses.knock_remaining[mob_now], 0.0, "一般怪被擊退")
	assert_gt(
		statuses.knock_direction[mob_now].dot(enemies.positions[mob_now] - center), 0.0, "往外推"
	)
	assert_eq(statuses.stun_remaining[far_now], 0.0, "範圍外的不受影響")
	assert_eq(statuses.stun_remaining[boss_now], 0.0, "頭目不暈眩")
	assert_eq(statuses.knock_remaining[boss_now], 0.0, "頭目不被擊退")


func test_free_draft_without_level_up_draft_is_skipped() -> void:
	var battle: Battle = _make()
	var events: EventDirector = _start_horn(battle)
	events.defense_held = events.defense_hold_time
	battle.step(DELTA, _view(battle))
	assert_eq(events.defenses_won, 1, "守成")
	assert_true(battle.bonus_drafts.is_empty(), "沒開升級三選一就不排")


## 火盆的菁英還活著時號角等著（每秒再試）；菁英死了就出來。
func test_horn_waits_for_brazier_elite() -> void:
	var battle: Battle = _make()
	var events: EventDirector = battle.director.events
	var view: ViewFrame = _view(battle)
	var index: int = battle.director.spawn_elite(battle, view, Vector2.INF)
	assert_ne(index, EnemyManager.NONE, "生一隻菁英")
	events.brazier_elite_uid = battle.enemies.uids[index]
	var due: float = events.next_defense_at
	battle.director.elapsed = due - DELTA
	_run(battle, 2.5)
	assert_false(events.defense_active, "火盆菁英活著時不插號角")
	assert_gt(events.next_defense_at, due, "延後再試")
	var now_index: int = battle.enemies.index_of_uid(events.brazier_elite_uid)
	battle.enemies.hp[now_index] = 0.0
	_run(battle, 1.5)
	assert_true(events.defense_active, "菁英死了就出現")
	assert_eq(events.horn_stage, 1, "算第一支")


## 一直被擋住、再試會碰到下一支號角時，這一次放棄（不累積）。
func test_blocked_horn_is_skipped_before_next_one() -> void:
	var battle: Battle = _make()
	var events: EventDirector = battle.director.events
	var index: int = battle.director.spawn_elite(battle, _view(battle), Vector2.INF)
	assert_ne(index, EnemyManager.NONE, "生一隻菁英（一直活著）")
	events.brazier_elite_uid = battle.enemies.uids[index]
	var second: float = events.horn_times[1]
	var gap: float = float(GameData.get_balance_section("events")["global_gap"])
	battle.director.elapsed = events.next_defense_at - DELTA
	_run(battle, DELTA * 2.0)
	for k: int in 600:
		if events.horn_stage > 0:
			break
		battle.director.elapsed = events.next_defense_at - DELTA
		_run(battle, DELTA * 2.0)
	assert_eq(events.horn_stage, 1, "第一支放棄")
	assert_eq(events.horns_skipped, 1, "算一次放棄")
	assert_false(events.defense_active, "沒有插號角")
	assert_lt(battle.director.elapsed, second - gap + 2.0, "再試到離下一支不到 global_gap 就放棄")
	assert_eq(events.next_defense_at, second, "下一支照原本的時間")


## 開局第一步就在全圖放 count 座：兩兩 ≥ spacing_floor、離出生點 ≥ spawn_distance、落點可用；同種子同結果。
func test_braziers_placed_at_start_on_both_maps() -> void:
	var count: int = int(_brazier["count"])
	var spacing_floor: float = float(_brazier["spacing_floor"])
	var spawn_distance: float = float(_brazier["spawn_distance"])
	var clearance: float = float(_brazier["clearance"])
	for map_id: String in [MAP_ID, DEEPS_ID]:
		for seed_value: int in [1, 2, 3]:
			var label: String = "%s 種子 %d" % [map_id, seed_value]
			var battle: Battle = _make(map_id, seed_value, true)
			var events: EventDirector = battle.director.events
			assert_eq(events.brazier_points.size(), 0, "%s：第一步之前還沒放" % label)
			_run(battle, DELTA)
			var points: PackedVector2Array = events.brazier_points
			assert_eq(points.size(), count, "%s：放滿 count 座" % label)
			assert_gte(BrazierLayout.min_gap(points), spacing_floor - 1e-3, "%s：間距" % label)
			var map: ArenaMap = battle.map
			var reached: PackedByteArray = BrazierLayout.reachable_cells(map, clearance, map.spawn)
			var rails: RailNetwork = RailNetwork.from_tiles(map.tiles)
			for point: Vector2 in points:
				assert_gte(point.distance_to(map.spawn), spawn_distance, "%s：離出生點" % label)
				assert_true(
					BrazierLayout.spot_ok(map, reached, rails, point, clearance),
					"%s：落點可用（界內、不壓障礙物、走得到、不在軌道上）" % label
				)
			assert_has(_kinds(battle), EventDirector.KIND_BRAZIER_APPEAR, "%s：公告" % label)
			var again: Battle = _make(map_id, seed_value, true)
			_run(again, DELTA)
			assert_eq(again.director.events.brazier_points, points, "%s：同種子同結果" % label)
			_run(battle, 30.0)
			assert_eq(events.brazier_points.size(), count, "%s：不會熄滅" % label)


## 開局沒有戰利品（測試場、教學）時不放；clear_braziers 之後也不放。
func test_braziers_need_loot_and_can_be_cleared() -> void:
	var battle: Battle = _make(MAP_ID, SEED, true)
	battle.loot_enabled = false
	_run(battle, DELTA * 3.0)
	assert_eq(battle.director.events.brazier_points.size(), 0, "沒有戰利品不放")
	var cleared: Battle = _make()
	_run(cleared, DELTA * 3.0)
	assert_eq(cleared.director.events.brazier_points.size(), 0, "clear_braziers 之後不放")
	assert_does_not_have(_kinds(cleared), EventDirector.KIND_BRAZIER_APPEAR, "沒有公告")


## 點燃前要站滿 light_time（進出不歸零）；點燃生一隻 HP × elite_hp_multiplier 的菁英，牠活著時其他火盆鎖住。
func test_brazier_lights_cumulatively_and_spawns_tough_elite() -> void:
	var battle: Battle = _make(MAP_ID, SEED, true)
	var events: EventDirector = battle.director.events
	events.next_defense_at = INF
	_run(battle, DELTA)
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
		battle.step(DELTA, _view(battle))
		if events.braziers_lit > 0:
			lit_index = enemies.index_of_uid(events.brazier_elite_uid)
			break
	assert_eq(events.braziers_lit, 1, "累計 light_time 秒點燃")
	assert_ne(lit_index, EnemyManager.NONE, "火盆菁英在場上")
	assert_has(_kinds(battle), EventDirector.KIND_BRAZIER_LIT, "公告：點燃")
	assert_eq(battle.director.elites_spawned, elites_before + 1, "多一隻菁英")
	assert_eq(events.brazier_elites, 1, "火盆的菁英")
	assert_eq(enemies.type_rank[enemies.types[lit_index]], EnemyManager.RANK_ELITE, "是菁英")
	assert_almost_eq(
		enemies.hp_scales[lit_index],
		enemies.hp_scale * float(_brazier["elite_hp_multiplier"]),
		1e-4,
		"HP 再 × elite_hp_multiplier"
	)
	var distance: float = enemies.positions[lit_index].distance_to(point)
	assert_between(
		distance,
		float(_brazier["elite_distance_min"]) - 1.0,
		float(_brazier["elite_distance_max"]) + 1.0,
		"生在火盆外 8～10 公尺"
	)
	assert_eq(events.darkness_target(point), 0.0, "點燃後恢復光照")
	assert_true(events.braziers_locked(), "菁英活著時鎖住")
	assert_true(events.brazier_marked(0), "菁英還沒打完，圖示還在")
	battle.motor.position = events.brazier_points[1]
	_run(battle, needed + 0.5)
	assert_eq(events.brazier_progress[1], 0.0, "鎖住時站著也不累計")
	assert_eq(events.braziers_lit, 1, "鎖住時點不了")


## 點燃到打倒菁英：必掉一樣（稀有以上的裝備或 reward_ore），直升 instant_levels 級、排同樣次數的三選一，
## 圖示移除、解鎖；幾個種子都看，裝備與礦石都要出現過。
func test_brazier_elite_kill_drops_and_grants_levels() -> void:
	var levels: int = int(_brazier["instant_levels"])
	var kinds: Dictionary[String, int] = {}
	for seed_value: int in range(1, 9):
		var battle: Battle = _make(MAP_ID, seed_value, true)
		battle.draft_enabled = true
		battle.gear_drops = Arena.make_gear_drops(MAP_ID, "swordsman", 0.0, battle.gear_rng)
		var events: EventDirector = battle.director.events
		events.next_defense_at = INF
		_run(battle, DELTA)
		battle.motor.position = events.brazier_points[0]
		_run(battle, float(_brazier["light_time"]) + DELTA * 3.0)
		var index: int = battle.enemies.index_of_uid(events.brazier_elite_uid)
		assert_ne(index, EnemyManager.NONE, "種子 %d：火盆菁英" % seed_value)
		var level_before: int = battle.run.level
		var drops_before: int = battle.drop_field.count()
		battle.pending_levels = 0
		battle.enemies.hp[index] = 0.0
		battle.step(DELTA, _view(battle))
		assert_eq(battle.run.level, level_before + levels, "種子 %d：直升" % seed_value)
		assert_eq(battle.pending_levels, levels, "種子 %d：每級一次三選一" % seed_value)
		assert_eq(battle.drop_field.count(), drops_before + 1, "種子 %d：必掉一樣" % seed_value)
		var drop: Dictionary = battle.drop_field.drop_list[battle.drop_field.count() - 1]
		var kind: String = str(drop[GearDrops.KEY_KIND])
		kinds[kind] = kinds.get(kind, 0) + 1
		if kind == GearDrops.KIND_GEAR:
			assert_gte(
				GearItem.quality(drop[GearDrops.KEY_ITEM]),
				int(_brazier["reward_min_quality"]),
				"種子 %d：稀有以上" % seed_value
			)
		else:
			assert_eq(kind, GearDrops.KIND_ORE, "種子 %d：不是裝備就是礦" % seed_value)
			assert_eq(str(drop[GearDrops.KEY_ORE]), str(_brazier["reward_ore"]), "T2 礦")
		assert_eq(events.braziers_cleared, 1, "種子 %d：打完一座" % seed_value)
		assert_false(events.brazier_marked(0), "種子 %d：圖示移除" % seed_value)
		assert_true(events.brazier_marked(1), "種子 %d：其他的還在" % seed_value)
		assert_false(events.braziers_locked(), "種子 %d：解鎖" % seed_value)
		assert_has(_kinds(battle), EventDirector.KIND_BRAZIER_CLEARED, "公告：直升")
	assert_true(kinds.has(GearDrops.KIND_GEAR), "出現過裝備")
	assert_true(kinds.has(GearDrops.KIND_ORE), "出現過礦石")


## 火盆菁英不是被打死（整批清場）時不給獎勵，只放掉牠。
func test_brazier_elite_cleared_without_kill_gives_nothing() -> void:
	var battle: Battle = _make(MAP_ID, SEED, true)
	var events: EventDirector = battle.director.events
	events.next_defense_at = INF
	_run(battle, DELTA)
	battle.motor.position = events.brazier_points[0]
	_run(battle, float(_brazier["light_time"]) + DELTA * 3.0)
	assert_ne(events.brazier_elite_uid, 0, "有火盆菁英")
	var level_before: int = battle.run.level
	battle.enemies.clear()
	_run(battle, DELTA)
	assert_eq(events.brazier_elite_uid, 0, "放掉")
	assert_eq(events.braziers_cleared, 0, "不算打完")
	assert_eq(battle.run.level, level_before, "不直升")
	assert_eq(battle.drop_field.count(), 0, "不掉落")


## 離未點燃的火盆 dim_radius 內變暗。
func test_brazier_dims_nearby() -> void:
	var battle: Battle = _make(MAP_ID, SEED, true)
	var events: EventDirector = battle.director.events
	_run(battle, DELTA)
	var point: Vector2 = events.brazier_points[0]
	var radius: float = float(_brazier["dim_radius"])
	var direction: Vector2 = (battle.motor.position - point).normalized()
	assert_eq(events.darkness_target(point + direction * (radius - 1.0)), 1.0, "22 公尺內變暗")
	assert_eq(events.darkness_target(point + direction * (radius + 1.0)), 0.0, "外面不變暗")


## 災主戰：號角收起，沒點的火盆留著但鎖住（站著不累計）。
func test_halt_locks_unlit_braziers_and_stops_horn() -> void:
	var battle: Battle = _make(MAP_ID, SEED, true)
	var events: EventDirector = _horn(battle)
	var placed: int = events.brazier_points.size()
	assert_gt(placed, 0, "有火盆")
	events.halt()
	assert_false(events.defense_active, "號角收起")
	assert_eq(events.next_defense_at, INF, "之後不再插號角")
	assert_true(events.braziers_locked(), "火盆鎖住")
	assert_eq(events.brazier_points.size(), placed, "沒點的留著")
	battle.motor.position = events.brazier_points[0]
	_run(battle, float(_brazier["light_time"]) + 0.5)
	assert_eq(events.braziers_lit, 0, "鎖住時點不了")
	assert_eq(events.darkness_target(events.brazier_points[0]), 0.0, "災主戰中不變暗")


## 災主戰中（SpawnDirector 改走 step_halted）火盆菁英倒下照樣給獎勵。
func test_brazier_elite_reward_during_calamity() -> void:
	var battle: Battle = _make(MAP_ID, SEED, true)
	battle.gear_drops = Arena.make_gear_drops(MAP_ID, "swordsman", 0.0, battle.gear_rng)
	var events: EventDirector = battle.director.events
	events.next_defense_at = INF
	_run(battle, DELTA)
	battle.motor.position = events.brazier_points[0]
	_run(battle, float(_brazier["light_time"]) + DELTA * 3.0)
	var index: int = battle.enemies.index_of_uid(events.brazier_elite_uid)
	assert_ne(index, EnemyManager.NONE, "火盆菁英")
	battle.director.calamity.active = true
	events.halt()
	var level_before: int = battle.run.level
	var drops_before: int = battle.drop_field.count()
	battle.enemies.hp[index] = 0.0
	battle.step(DELTA, _view(battle))
	assert_eq(events.braziers_cleared, 1, "打完一座")
	assert_eq(battle.run.level, level_before + int(_brazier["instant_levels"]), "直升")
	assert_eq(battle.drop_field.count(), drops_before + 1, "必掉一樣")
