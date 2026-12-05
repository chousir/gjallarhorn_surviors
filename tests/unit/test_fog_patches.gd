extends "res://tests/fixtures/baseline_test.gd"
## 灰燼原野的局部濃霧與水坑（SX-22）：霧區出現的時間與位置可重現、頭目前後順延、災主登場後
## 停下並淡出；霧區內外的可見判定（一般怪與菁英藏住、頭目看得見、離玩家近的看得見、淡入一半才藏）；
## 水坑只讓玩家變慢。頭目時間照快照的灰燼原野（2:30、5:00、7:30、10:00，災主 12:00）。
## 霧區與水坑的設定寫在測試裡（不跟著地圖檔的數值改）。

const MAP_ID: String = "map_ashen_marches"
const DELTA: float = 1.0 / 60.0
const TICK: float = 0.25
const VIEW: Rect2 = Rect2(-24.0, -14.0, 48.0, 28.0)
const EPSILON: float = 0.001
const BOSS_TIMES: Array[float] = [150.0, 300.0, 450.0, 600.0, 720.0]
const QUIET: float = 20.0
const FOG: Dictionary = {
	"first_time": 180.0,
	"interval": [40.0, 60.0],
	"count": [1, 2],
	"radius": [6.0, 9.0],
	"distance": [8.0, 18.0],
	"duration": [15.0, 25.0],
	"fade": 2.0,
	"reveal_radius": 3.0,
	"color": "8c847c",
	"opacity": 0.32,
}
const PUDDLES: Dictionary = {
	"move_multiplier": 0.8,
	"color": "2b3540",
	"circles": [[0.0, 0.0, 30.0], [40.0, 40.0, 3.0]],
}


func _open_battle() -> Battle:
	var map: ArenaMap = (
		ArenaMap
		. from_layout(
			{
				"bounds": {"min": [-60.0, -60.0], "max": [60.0, 60.0]},
				"cell_size": 1.0,
				"spawn": [0.0, 0.0],
				"obstacles": [],
			}
		)
	)
	var battle: Battle = Battle.new(
		map,
		GameData.get_class_data("swordsman"),
		GameData.map_monsters(MAP_ID),
		GameData.balance,
		Rng.new(31),
		GameData.skills
	)
	battle.combat_enabled = false
	battle.director = SpawnDirector.new(battle, GameData.get_map(MAP_ID), GameData.balance)
	battle.director.spawning_enabled = false
	battle.director.events.next_siege_at = INF
	battle.director.events.next_squad_at = INF
	battle.director.events.next_defense_at = INF
	battle.director.next_elite_at = INF
	battle.director._boss_spawned.fill(true)
	battle.director._backlog = -1.0e9
	return battle


## 只有霧區（或只有水坑）的地圖危險，裝到 battle 上。
func _attach(battle: Battle, hazards_config: Dictionary, seed_value: int = 1) -> MapHazards:
	var hazards: MapHazards = MapHazards.from_map(
		battle.map, {"hazards": hazards_config}, seed_value
	)
	battle.map_hazards = hazards
	return hazards


## 從 0 跑到 900 秒（720 秒放災主），回傳霧區。
func _run_schedule(seed_value: int) -> FogPatches:
	var battle: Battle = _open_battle()
	var fog: FogPatches = _attach(battle, {"fog_patches": FOG}, seed_value).fog
	var director: SpawnDirector = battle.director
	var placed: bool = false
	var t: float = 0.0
	while t < 900.0:
		t += TICK
		director.elapsed = t
		if t >= 720.0 and not placed:
			placed = director.place_boss(battle, "boss_frostmane", Vector2(40.0, 0.0)) != null
		fog.step(battle)
	assert_true(placed, "災主登場")
	return fog


func test_schedule_is_reproducible_and_avoids_bosses() -> void:
	var fog: FogPatches = _run_schedule(7)
	var again: FogPatches = _run_schedule(7)
	var other: FogPatches = _run_schedule(8)
	assert_eq(fog.spawn_times, again.spawn_times, "同一個種子：出現時間一樣")
	assert_eq(fog.spawned_centers, again.spawned_centers, "同一個種子：位置一樣")
	assert_ne(fog.spawned_centers, other.spawned_centers, "不同種子：位置不同")
	var times: PackedFloat32Array = fog.spawn_times
	assert_gt(times.size(), 5, "12 分鐘內出現好幾批（%d 批）" % times.size())
	assert_almost_eq(times[0], 180.0, TICK, "3:00 第一批")
	for k: int in times.size():
		assert_lt(times[k], 720.0, "災主登場後不再出現")
		for boss_time: float in BOSS_TIMES:
			assert_false(
				absf(times[k] - boss_time) < QUIET - TICK,
				"%.2f 秒不在頭目 %.0f 秒的前後 20 秒內" % [times[k], boss_time]
			)
		if k > 0:
			assert_gte(times[k] - times[k - 1], 40.0 - TICK, "間隔至少 40 秒")
	assert_true(fog.halted, "災主登場後停用")
	assert_eq(fog.centers.size(), 0, "災主登場後的霧區都淡出了")
	# 位置：中心在玩家（原點）8～18 公尺內；一批 1～2 個。
	assert_between(fog.spawned_centers.size(), times.size(), times.size() * 2, "一批 1～2 個")
	for center: Vector2 in fog.spawned_centers:
		assert_between(center.length(), 8.0 - EPSILON, 18.0 + EPSILON, "中心離玩家 8～18 公尺")
	gut.p("霧區：出現 %s" % fog.spawn_times)


func test_spawn_sizes_and_durations() -> void:
	var fog: FogPatches = FogPatches.new(FOG, Rng.new(3), Rect2(-60.0, -60.0, 120.0, 120.0))
	for k: int in 40:
		fog.spawn(100.0 * k, Vector2(55.0, 0.0))
	for k: int in fog.centers.size():
		assert_between(fog.radii[k], 6.0, 9.0, "半徑 6～9")
		assert_between(fog.ends[k] - fog.starts[k], 15.0, 25.0, "持續 15～25 秒")
		assert_lte(fog.centers[k].x, 60.0, "夾在地圖邊界內")


func test_concealment_inside_and_outside() -> void:
	var fog: FogPatches = FogPatches.new(FOG, Rng.new(1))
	fog.add_patch(Vector2(10.0, 0.0), 6.0, 0.0, 100.0)
	var player: Vector2 = Vector2.ZERO
	fog.refresh(0.5, player)
	assert_false(fog.hiding(), "淡入不到一半：還沒藏")
	fog.refresh(1.0, player)
	assert_true(fog.hiding(), "淡入一半：開始藏")
	fog.refresh(50.0, player)
	assert_true(fog.conceals(Vector2(10.0, 0.0)), "霧區中心的怪看不見")
	assert_true(fog.conceals(Vector2(5.0, 0.0)), "霧區邊緣內的怪看不見")
	assert_false(fog.conceals(Vector2(20.0, 0.0)), "霧區外的怪看得見")
	assert_false(fog.conceals(Vector2(0.0, 5.0)), "玩家旁邊、霧區外看得見")
	# 玩家站在霧區邊緣外：貼著玩家、在霧區裡的怪還是看得見（離玩家 3 以內）。
	fog.refresh(50.0, Vector2(3.0, 0.0))
	assert_false(fog.conceals(Vector2(5.0, 0.0)), "離玩家 2 公尺：看得見")
	assert_true(fog.conceals(Vector2(8.0, 0.0)), "離玩家 5 公尺、在霧裡：看不見")
	# 玩家走進霧區：3 公尺內看得見，再遠就看不見。
	fog.refresh(50.0, Vector2(10.0, 0.0))
	assert_false(fog.conceals(Vector2(12.5, 0.0)), "霧裡離玩家 2.5：看得見")
	assert_true(fog.conceals(Vector2(14.0, 0.0)), "霧裡離玩家 4：看不見")
	# 淡出：結束前 1 秒還藏，0.5 秒就不藏；結束後拿掉。
	fog.refresh(99.0, player)
	assert_true(fog.hiding(), "淡出一半前還藏")
	fog.refresh(99.5, player)
	assert_false(fog.hiding(), "淡出過半就不藏")
	fog.refresh(100.0, player)
	assert_eq(fog.centers.size(), 0, "結束後拿掉")


func test_bosses_are_never_concealed() -> void:
	var battle: Battle = _open_battle()
	var fog: FogPatches = _attach(battle, {"fog_patches": FOG}).fog
	var enemies: EnemyManager = battle.enemies
	var at: Vector2 = Vector2(10.0, 0.0)
	var picked: Dictionary[int, int] = {}
	for type: int in enemies.type_rank.size():
		var rank: int = enemies.type_rank[type]
		if not picked.has(rank):
			picked[rank] = enemies.spawn(type, at)
	fog.add_patch(at, 6.0, 0.0, 100.0)
	fog.refresh(50.0, Vector2.ZERO)
	assert_true(picked.has(EnemyManager.RANK_NORMAL) and picked.has(EnemyManager.RANK_ELITE))
	assert_true(picked.has(EnemyManager.RANK_MINIBOSS) and picked.has(EnemyManager.RANK_BOSS))
	for rank: int in picked:
		assert_eq(
			fog.conceals_enemy(enemies, picked[rank]),
			rank < EnemyManager.RANK_MINIBOSS,
			"等級 %s：一般怪與菁英藏住，頭目與災主看得見" % EnemyManager.RANK_IDS[rank]
		)


func test_calamity_fades_out_active_patches() -> void:
	var battle: Battle = _open_battle()
	var fog: FogPatches = _attach(battle, {"fog_patches": FOG}).fog
	battle.director.elapsed = 700.0
	fog.next_at = INF
	fog.add_patch(Vector2(10.0, 0.0), 6.0, 690.0, 715.0)
	battle.director.place_boss(battle, "boss_frostmane", Vector2(40.0, 0.0))
	fog.step(battle)
	assert_true(fog.halted, "災主登場：停用")
	assert_almost_eq(fog.ends[0], 702.0, EPSILON, "還在的霧區從現在開始淡出")
	battle.director.elapsed = 702.0
	fog.step(battle)
	assert_eq(fog.centers.size(), 0, "淡出完拿掉")


func test_fog_does_not_slow_or_hurt() -> void:
	var battle: Battle = _open_battle()
	var hazards: MapHazards = _attach(battle, {"fog_patches": FOG})
	hazards.fog.add_patch(Vector2.ZERO, 9.0, 0.0, INF)
	var hp_before: float = battle.run.hp
	for k: int in 60:
		battle.move_player(Vector2.LEFT, DELTA)
		battle.step(DELTA, ViewFrame.from_rect(VIEW))
	assert_almost_eq(battle.motor.speed_scale, 1.0, EPSILON, "霧裡不減速")
	assert_eq(battle.run.hp, hp_before, "霧不扣血")


func test_puddles_slow_only_the_player() -> void:
	var plain: Battle = _open_battle()
	var wet: Battle = _open_battle()
	var puddles: Puddles = _attach(wet, {"puddles": PUDDLES}).puddles
	assert_eq(puddles.size(), 2, "照設定建立兩個水坑")
	assert_true(puddles.contains(Vector2(41.0, 41.0)), "在水坑裡")
	assert_false(puddles.contains(Vector2(45.0, 40.0)), "在水坑外")
	assert_almost_eq(puddles.speed_multiplier(Vector2(45.0, 40.0)), 1.0, EPSILON, "水坑外不減速")
	var mobs: Array[int] = []
	for battle: Battle in [plain, wet]:
		var enemies: EnemyManager = battle.enemies
		mobs.append(enemies.spawn(enemies.type_index_of("mob_draugr"), Vector2(15.0, 5.0)))
	var hp_before: float = wet.run.hp
	# 玩家站著不動：怪往玩家走（也走進水坑），兩局的怪位置應該完全一樣。
	for k: int in 60:
		for battle: Battle in [plain, wet]:
			battle.move_player(Vector2.ZERO, DELTA)
			battle.step(DELTA, ViewFrame.from_rect(VIEW))
	assert_eq(wet.enemies.positions[mobs[1]], plain.enemies.positions[mobs[0]], "怪物不受水坑影響")
	assert_ne(plain.enemies.positions[mobs[0]], Vector2(15.0, 5.0), "怪真的有在走")
	# 玩家往左走 1 秒（遠離怪，一直在大水坑裡）：只走 80%。
	var starts: Array[Vector2] = [plain.motor.position, wet.motor.position]
	for k: int in 60:
		for battle: Battle in [plain, wet]:
			battle.move_player(Vector2.LEFT, DELTA)
	var plain_moved: float = plain.motor.position.distance_to(starts[0])
	var wet_moved: float = wet.motor.position.distance_to(starts[1])
	assert_gt(plain_moved, 1.0, "沒有水坑的玩家有在走")
	assert_almost_eq(wet_moved / plain_moved, 0.8, 0.01, "水坑裡移速 × 0.8")
	assert_eq(wet.run.hp, hp_before, "水坑不扣血")
	assert_eq(wet.damage_taken.total(), 0.0, "受傷統計沒有水坑")


func test_leaving_a_puddle_restores_speed() -> void:
	var battle: Battle = _open_battle()
	_attach(battle, {"puddles": PUDDLES})
	battle.move_player(Vector2.LEFT, DELTA)
	var expected: float = battle.player_statuses.speed_multiplier() * 0.8
	assert_almost_eq(battle.motor.speed_scale, expected, EPSILON, "和異常狀態的緩速相乘")
	battle.motor.position = Vector2(-50.0, -50.0)
	battle.move_player(Vector2.LEFT, DELTA)
	assert_almost_eq(
		battle.motor.speed_scale, battle.player_statuses.speed_multiplier(), EPSILON, "走出水坑恢復"
	)


## 格子索引和逐一比對的結果一樣（水坑跨格、在邊上、在外接矩形外）。
func test_puddle_grid_matches_brute_force() -> void:
	var circles: Array = [[0.0, 0.0, 3.0], [7.9, 0.5, 4.0], [-20.0, 15.0, 2.5], [8.0, 8.0, 0.5]]
	var puddles: Puddles = Puddles.new({"move_multiplier": 0.5, "circles": circles})
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	var inside: int = 0
	for n: int in 4000:
		var point: Vector2 = Vector2(rng.randf_range(-30.0, 20.0), rng.randf_range(-10.0, 25.0))
		var expected: bool = false
		for circle: Array in circles:
			var center: Vector2 = Vector2(float(circle[0]), float(circle[1]))
			if point.distance_squared_to(center) <= float(circle[2]) * float(circle[2]):
				expected = true
		inside += 1 if expected else 0
		if puddles.contains(point) != expected:
			assert_eq(puddles.contains(point), expected, "點 %s" % point)
			return
	assert_gt(inside, 50, "有抽到水坑裡的點")
	assert_true(puddles.contains(Vector2(10.9, 0.5)), "右緣上")
	assert_false(Puddles.new({"circles": []}).contains(Vector2.ZERO), "沒有水坑")
