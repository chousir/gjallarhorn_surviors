extends "res://tests/fixtures/baseline_test.gd"
## 地圖危險（SX-22）：軌道網（出口、岔路、死路）、靈異礦車（不離開軌道、岔路不回頭、死路才回頭、
## 撞到玩家後 1 秒冷卻）、落石（間隔、預警、對準玩家）、最大 HP 百分比的傷害（不擲迴避、不扣護甲、
## 護盾照常吸收）、打怪（一般怪與菁英扣自己最大 HP 的比例、算玩家擊殺、不記技能傷害；頭目與災主免疫；
## 比例 0 時完全不判定怪；現行兩張地圖都是 0）。
## 礦車與落石的設定寫在測試裡（不跟著地圖檔的數值改）；礦坑的軌道與規則讀現行資料。

const MAP_ID: String = "map_ashen_marches"
const DEEPS: String = "map_nidavellir_deeps"
const DELTA: float = 1.0 / 60.0
const EPSILON: float = 0.001
const CART_CONFIG: Dictionary = {
	"count": 1,
	"speed": 6.0,
	"radius": 0.9,
	"hit_ratio": 0.2,
	"mob_hit_ratio": 0.3,
	"hit_cooldown": 1.0,
	"warn_length": 4.0,
}
const ROCK_CONFIG: Dictionary = {
	"interval": [12.0, 18.0],
	"count": [1, 3],
	"radius": 2.0,
	"windup": 1.5,
	"scatter": 6.0,
	"hit_ratio": 0.2,
	"mob_hit_ratio": 0.3,
}

var _battle: Battle


func before_each() -> void:
	super()
	_battle = _open_battle()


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
		Rng.new(21),
		GameData.skills
	)
	battle.combat_enabled = false
	battle.director = SpawnDirector.new(battle, GameData.get_map(MAP_ID), GameData.balance)
	battle.director.events.next_siege_at = INF
	battle.director.next_elite_at = INF
	battle.director._boss_spawned.fill(true)
	battle.director._backlog = -1.0e9
	return battle


## 東西向 0～4 格、第 2 格往南接 2 格（T 字）；格寬 2、原點 (0, 0)。
static func _tee() -> RailNetwork:
	var points: PackedVector2Array = []
	for x: int in 5:
		points.append(Vector2(x * 2 + 1, 1))
	points.append(Vector2(5, 3))
	points.append(Vector2(5, 5))
	return RailNetwork.from_points(points, Vector2.ZERO, 2.0)


## 東西向一直線 length 格；格寬 2、原點 (0, 0)。
static func _line(length: int) -> RailNetwork:
	var points: PackedVector2Array = []
	for x: int in length:
		points.append(Vector2(x * 2 + 1, 1))
	return RailNetwork.from_points(points, Vector2.ZERO, 2.0)


func _hazards_with_carts(network: RailNetwork, config: Dictionary = CART_CONFIG) -> MapHazards:
	var hazards: MapHazards = MapHazards.new()
	hazards.rng = Rng.new(5)
	hazards.carts = GhostCarts.new(network, config, hazards.rng)
	hazards.cart_ratio = float(config["hit_ratio"])
	hazards.cart_mob_ratio = float(config["mob_hit_ratio"])
	_battle.map_hazards = hazards
	return hazards


func test_rail_network_exits() -> void:
	var network: RailNetwork = _tee()
	assert_eq(network.size(), 7)
	assert_eq(
		network.exits(Vector2i(2, 0)),
		[Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT] as Array[Vector2i],
		"T 字的岔路有三個出口"
	)
	assert_eq(
		network.onward(Vector2i(2, 0), Vector2i.RIGHT),
		[Vector2i.RIGHT, Vector2i.DOWN] as Array[Vector2i],
		"往東進岔路：可以往東或往南，不回頭"
	)
	assert_eq(
		network.onward(Vector2i(4, 0), Vector2i.RIGHT), [Vector2i.LEFT] as Array[Vector2i], "死路才回頭"
	)
	assert_eq(network.junction_count(), 1)
	assert_eq(network.dead_end_count(), 3)
	assert_true(network.is_single_network())
	assert_eq(network.cell_of(Vector2(5.0, 3.0)), Vector2i(2, 1))
	assert_eq(network.point_of(Vector2i(2, 1)), Vector2(5.0, 3.0))


func test_carts_stay_on_rails_and_choose_forks() -> void:
	var network: RailNetwork = _tee()
	var carts: GhostCarts = GhostCarts.new(network, CART_CONFIG, Rng.new(3))
	carts.place(0, Vector2i(0, 0), Vector2i.RIGHT)
	var fork_choices: Dictionary[Vector2i, int] = {}
	var reversals: int = 0
	var bad_reversals: int = 0
	var off_rail: int = 0
	var previous_cell: Vector2i = carts.cells[0]
	var previous_heading: Vector2i = carts.headings[0]
	for k: int in 3600:
		carts.step(DELTA, Vector2(1000.0, 1000.0), 0.45, null)
		if not network.has(network.cell_of(carts.positions[0])):
			off_rail += 1
		var cell: Vector2i = carts.cells[0]
		if cell == previous_cell:
			continue
		assert_eq(cell, previous_cell + previous_heading, "一次走一格，照原本的方向")
		var heading: Vector2i = carts.headings[0]
		if heading == -previous_heading:
			reversals += 1
			if network.exits(cell).size() != 1:
				bad_reversals += 1
		if cell == Vector2i(2, 0) and previous_heading == Vector2i.RIGHT:
			fork_choices[heading] = fork_choices.get(heading, 0) + 1
		previous_cell = cell
		previous_heading = heading
	assert_eq(off_rail, 0, "礦車一直在軌道格上")
	assert_gt(reversals, 0, "到死路會回頭")
	assert_eq(bad_reversals, 0, "不是死路就不回頭")
	assert_true(fork_choices.has(Vector2i.RIGHT), "岔路會往東")
	assert_true(fork_choices.has(Vector2i.DOWN), "岔路也會往南")
	assert_false(fork_choices.has(Vector2i.LEFT), "岔路不回頭")
	gut.p("岔路（由西進）的選擇：%s；回頭 %d 次" % [fork_choices, reversals])


func test_cart_hit_and_cooldown() -> void:
	var config: Dictionary = CART_CONFIG.duplicate()
	config["speed"] = 0.0
	var hazards: MapHazards = _hazards_with_carts(_line(6), config)
	hazards.carts.place(0, Vector2i(2, 0), Vector2i.RIGHT)
	_battle.motor.position = hazards.carts.positions[0]
	var max_hp: float = _battle.run.max_hp
	var hits: Array[float] = []
	for k: int in 150:
		var before: float = _battle.run.hp
		_battle.step(DELTA, ViewFrame.from_rect(Rect2()))
		if _battle.run.hp < before - EPSILON:
			hits.append(_battle.run.elapsed)
		_battle.run.hp = _battle.run.max_hp
	assert_eq(hits.size(), 3, "2.5 秒內撞到 3 下（0、1、2 秒）")
	assert_almost_eq(hits[1] - hits[0], 1.0, DELTA * 1.5, "撞到後 1 秒才再判定")
	assert_eq(hazards.total_player_hits, 3)
	var log: DamageTakenLog = _battle.damage_taken
	var source: int = log.source_id(MapHazards.SOURCE_MONSTER, MapHazards.ABILITY_CART)
	assert_almost_eq(log.maxima[source], max_hp * 0.2, EPSILON, "受傷統計記在「地形・靈異礦車」名下")


func test_percent_damage_ignores_evasion_and_armor() -> void:
	var hazards: MapHazards = _hazards_with_carts(_line(6))
	_battle.stats.block.add_modifier(Modifier.flat(StatIds.EVASION_BONUS, 10.0, "test"))
	_battle.stats.block.add_modifier(Modifier.flat(StatIds.ARMOR, 1000.0, "test"))
	_battle.stats.block.add_modifier(Modifier.flat(StatIds.DAMAGE_REDUCTION, 0.9, "test"))
	assert_gte(_battle.stats.evasion_rate(), 0.5, "迴避到上限")
	var max_hp: float = _battle.run.max_hp
	hazards.step_player_ratios = PackedFloat32Array([0.2, 0.2])
	hazards.step_player_sources = PackedInt32Array([-1, -1])
	hazards.apply_player_hits(_battle)
	assert_almost_eq(_battle.run.hp, max_hp * 0.6, EPSILON, "兩下各扣 20%，不迴避、不扣護甲與減傷")
	assert_eq(_battle.step_hits_taken, 2, "算被打中")
	assert_eq(_battle.step_misses, 0, "不擲迴避")


func test_percent_damage_shield_and_invincible() -> void:
	var hazards: MapHazards = _hazards_with_carts(_line(6))
	var max_hp: float = _battle.run.max_hp
	_battle.run.shield = max_hp
	hazards.step_player_ratios = PackedFloat32Array([0.2])
	hazards.step_player_sources = PackedInt32Array([-1])
	hazards.apply_player_hits(_battle)
	assert_almost_eq(_battle.run.hp, max_hp, EPSILON, "護盾照常吸收")
	assert_almost_eq(_battle.run.shield, max_hp * 0.8, EPSILON)
	_battle.run.shield = 0.0
	_battle.test_invincible = true
	hazards.apply_player_hits(_battle)
	assert_almost_eq(_battle.run.hp, max_hp, EPSILON, "試煉場的無敵照常補滿")


func test_carts_hit_mobs_but_not_bosses() -> void:
	var hazards: MapHazards = _hazards_with_carts(_line(10))
	hazards.carts.speed = 0.0
	hazards.carts.place(0, Vector2i(5, 0), Vector2i.RIGHT)
	var at: Vector2 = hazards.carts.positions[0]
	_battle.motor.position = Vector2(-30.0, -30.0)
	var enemies: EnemyManager = _battle.enemies
	var normal: int = enemies.spawn(enemies.type_index_of("mob_cinder_hound"), at)
	var elite: int = enemies.spawn(
		enemies.type_index_of("mob_cinder_hound" + EliteRoster.ELITE_SUFFIX), at
	)
	var mini: int = enemies.spawn(enemies.type_index_of("mini_pyre_ravager"), at)
	var calamity: int = _spawn_rank(EnemyManager.RANK_BOSS, at)
	assert_gt(calamity, -1, "有災主可以放")
	var hp_before: PackedFloat32Array = enemies.hp.duplicate()
	for index: int in [normal, elite, mini, calamity]:
		enemies.type_speed[enemies.types[index]] = 0.0
	# 走完整的一步（怪物的空間索引在 enemies.step 建好，之後才輪到地圖危險）。
	_battle.step(DELTA, ViewFrame.from_rect(Rect2()))
	var expected: float = (
		enemies.type_max_hp[enemies.types[normal]] * enemies.hp_scales[normal] * 0.3
	)
	assert_almost_eq(hp_before[normal] - enemies.hp[normal], expected, EPSILON, "一般怪扣自己最大 HP 的 30%")
	var elite_expected: float = (
		enemies.type_max_hp[enemies.types[elite]] * enemies.hp_scales[elite] * 0.3
	)
	assert_almost_eq(hp_before[elite] - enemies.hp[elite], elite_expected, EPSILON, "菁英也一樣")
	assert_eq(enemies.hp[mini], hp_before[mini], "頭目不受影響")
	assert_eq(enemies.hp[calamity], hp_before[calamity], "災主不受影響")
	assert_eq(hazards.total_mob_hits, 2)
	assert_eq(_battle.hits.damage_types[0], HitLog.TYPE_HAZARD)
	_battle.step(DELTA, ViewFrame.from_rect(Rect2()))
	assert_eq(hazards.total_mob_hits, 2, "同一台對同一隻怪也有 1 秒冷卻")


func test_hazard_kill_counts_as_player_kill_without_skill_damage() -> void:
	var config: Dictionary = CART_CONFIG.duplicate()
	config["mob_hit_ratio"] = 1.0
	var hazards: MapHazards = _hazards_with_carts(_line(10), config)
	hazards.carts.speed = 0.0
	hazards.carts.place(0, Vector2i(5, 0), Vector2i.RIGHT)
	_battle.motor.position = Vector2(-30.0, -30.0)
	var enemies: EnemyManager = _battle.enemies
	var type: int = enemies.type_index_of("mob_cinder_hound")
	enemies.type_speed[type] = 0.0
	enemies.spawn(type, hazards.carts.positions[0])
	_battle.step(DELTA, ViewFrame.from_rect(Rect2()))
	assert_eq(_battle.run.kills, 1, "算玩家的擊殺")
	assert_gt(_battle.pickups.count, 0, "掉魂晶")
	assert_false(_battle.run.damage_by_source.has(MapHazards.HIT_SOURCE), "不記在技能的累計傷害")


## mob_hit_ratio 0（落石與礦車不扣怪）：礦車壓過、落石砸中，怪都不扣血、不算擊中，
## 也不查怪（step_mob_hits 是空的）；玩家照樣被打。
func test_zero_mob_ratio_skips_mobs() -> void:
	var config: Dictionary = CART_CONFIG.duplicate()
	config["mob_hit_ratio"] = 0.0
	var hazards: MapHazards = _hazards_with_carts(_line(10), config)
	var rock_config: Dictionary = ROCK_CONFIG.duplicate()
	rock_config["mob_hit_ratio"] = 0.0
	hazards.rockfall = Rockfall.new(rock_config, hazards.rng)
	hazards.rockfall.next_in = INF
	hazards.rock_ratio = 0.2
	hazards.rock_mob_ratio = 0.0
	hazards.carts.speed = 0.0
	hazards.carts.place(0, Vector2i(5, 0), Vector2i.RIGHT)
	var at: Vector2 = hazards.carts.positions[0]
	_battle.motor.position = at
	_battle.test_invincible = true
	var enemies: EnemyManager = _battle.enemies
	var boar: int = enemies.spawn(enemies.type_index_of("mob_cinder_hound"), at)
	var elite: int = enemies.spawn(
		enemies.type_index_of("mob_cinder_hound" + EliteRoster.ELITE_SUFFIX), at
	)
	for index: int in [boar, elite]:
		enemies.type_speed[enemies.types[index]] = 0.0
	var hp_before: PackedFloat32Array = enemies.hp.duplicate()
	hazards.rockfall.drop(_battle.hazards, _battle.map, at)
	var player_hits: int = 0
	var cart_mob_hits: int = 0
	var rock_mob_hits: int = 0
	for k: int in int(3.0 / DELTA):
		_battle.step(DELTA, ViewFrame.from_rect(Rect2()))
		player_hits += hazards.step_player_ratios.size()
		cart_mob_hits += hazards.carts.step_mob_hits.size()
		rock_mob_hits += hazards.rockfall.step_mob_hits.size()
	assert_gt(player_hits, 1, "玩家照樣被礦車與落石打中")
	assert_eq(cart_mob_hits, 0, "礦車不查怪")
	assert_eq(rock_mob_hits, 0, "落石不查怪")
	assert_eq(hazards.total_mob_hits, 0, "沒有打中怪")
	assert_eq(enemies.hp[boar], hp_before[boar], "一般怪不扣血")
	assert_eq(enemies.hp[elite], hp_before[elite], "菁英不扣血")
	assert_eq(_battle.run.kills, 0, "沒有擊殺")


func test_rockfall_timing_and_target() -> void:
	var hazards: MapHazards = MapHazards.new()
	hazards.rng = Rng.new(9)
	hazards.rockfall = Rockfall.new(ROCK_CONFIG, hazards.rng)
	hazards.rock_ratio = 0.2
	_battle.map_hazards = hazards
	var rockfall: Rockfall = hazards.rockfall
	assert_between(rockfall.next_in, 12.0, 18.0, "第一次落石在 12～18 秒之間")
	var drop_times: Array[float] = []
	var player_hits: int = 0
	var dropped: int = 0
	var elapsed: float = 0.0
	_battle.test_invincible = true
	while elapsed < 120.0:
		_battle.step(DELTA, ViewFrame.from_rect(Rect2()))
		elapsed += DELTA
		if rockfall.total_drops > drop_times.size():
			drop_times.append(elapsed)
			var circles: Array[HazardField.Hazard] = rockfall.pending
			assert_between(circles.size(), 1, 3, "每次 1～3 顆")
			assert_almost_eq(
				circles[0].origin, _battle.motor.position, Vector2.ONE * EPSILON, "一顆對準玩家"
			)
			assert_almost_eq(circles[0].percent, 0.2, EPSILON, "預警圈標著百分比傷害（畫成紅色）")
			dropped = rockfall.total_drops
		player_hits += rockfall.step_player_hits
	assert_between(drop_times.size(), 6, 10, "120 秒落 6～10 次")
	for k: int in range(1, drop_times.size()):
		assert_between(drop_times[k] - drop_times[k - 1], 12.0 - DELTA, 18.0 + DELTA, "間隔 12～18 秒")
	assert_eq(player_hits, dropped, "站著不動，每次對準玩家那顆都打中")
	gut.p("落石：%d 次、%d 顆、打中玩家 %d 下" % [rockfall.total_drops, rockfall.total_rocks, player_hits])


func test_rockfall_windup_and_dodge() -> void:
	var hazards: MapHazards = MapHazards.new()
	hazards.rng = Rng.new(9)
	hazards.rockfall = Rockfall.new(ROCK_CONFIG, hazards.rng)
	hazards.rock_ratio = 0.2
	_battle.map_hazards = hazards
	var max_hp: float = _battle.run.max_hp
	hazards.rockfall.drop(_battle.hazards, _battle.map, _battle.motor.position)
	hazards.rockfall.next_in = INF
	var hit_at: float = -1.0
	var elapsed: float = 0.0
	while elapsed < 2.0 and hit_at < 0.0:
		_battle.step(DELTA, ViewFrame.from_rect(Rect2()))
		elapsed += DELTA
		if _battle.run.hp < max_hp - EPSILON:
			hit_at = elapsed
	assert_almost_eq(hit_at, 1.5, DELTA * 1.5, "預警 1.5 秒後砸下")
	assert_almost_eq(max_hp - _battle.run.hp, max_hp * 0.2, 0.5, "扣最大 HP 的 20%（加上這一步的自然回復）")
	# 走出圈外就躲得掉。
	_battle.run.hp = max_hp
	hazards.rockfall.drop(_battle.hazards, _battle.map, _battle.motor.position)
	_battle.motor.position += Vector2(10.0, 0.0)
	var counted: int = 0
	for k: int in 120:
		_battle.step(DELTA, ViewFrame.from_rect(Rect2()))
		counted += hazards.rockfall.step_player_hits
	assert_eq(counted, 0, "離開預警圈就不會被砸到")


func test_live_deeps_rails_and_hazards() -> void:
	use_live_data()
	var map_data: Dictionary = GameData.get_map(DEEPS)
	var map: ArenaMap = ArenaMap.from_layout(map_data.get("layout", {}))
	var network: RailNetwork = RailNetwork.from_tiles(map.tiles)
	# 開闊版面：兩條東西向、兩條南北向的軌道貫穿大廳，交成四個十字路口，兩端到地圖邊緣的坑口。
	assert_gt(network.size(), 200, "礦坑有軌道")
	assert_true(network.is_single_network(), "軌道是一張相連的網")
	assert_gte(network.junction_count(), 4, "有岔路")
	for cell: Vector2i in network.cells():
		if map.overlaps_circle(network.point_of(cell), 0.1):
			assert_true(false, "軌道格 %s 不在岩壁裡" % cell)
			break
	var hazards: MapHazards = MapHazards.from_map(map, map_data, 1, map.spawn)
	assert_not_null(hazards, "礦坑有地圖危險")
	assert_eq(hazards.carts.count(), int(map_data["hazards"]["ghost_carts"]["count"]), "礦車數量照地圖檔")
	for k: int in hazards.carts.count():
		assert_true(
			hazards.carts.positions[k].distance_to(map.spawn) >= GhostCarts.SPAWN_CLEARANCE,
			"礦車不在玩家旁邊出發"
		)
	assert_not_null(hazards.rockfall)
	var ashen: MapHazards = MapHazards.from_map(map, GameData.get_map("map_ashen_marches"), 1)
	assert_not_null(ashen, "灰燼原野有地圖危險")
	assert_not_null(ashen.fog, "灰燼原野有局部濃霧")
	assert_not_null(ashen.puddles, "灰燼原野有水坑")
	assert_null(ashen.carts, "灰燼原野沒有礦車")
	assert_null(ashen.rockfall, "灰燼原野沒有落石")
	assert_null(hazards.fog, "礦坑沒有局部濃霧")
	assert_null(hazards.puddles, "礦坑沒有水坑")


func test_formula_vectors() -> void:
	assert_almost_eq(Formulas.max_hp_percent_damage(500.0, 0.2), 100.0, EPSILON)
	assert_almost_eq(Formulas.max_hp_percent_damage(1234.0, 0.3), 370.2, EPSILON)
	assert_almost_eq(Formulas.max_hp_percent_damage(500.0, 1.5), 500.0, EPSILON, "比例上限 1")
	assert_almost_eq(Formulas.max_hp_percent_damage(500.0, -0.1), 0.0, EPSILON, "比例下限 0")


func _spawn_rank(rank: int, at: Vector2) -> int:
	var enemies: EnemyManager = _battle.enemies
	for type: int in enemies.type_rank.size():
		if enemies.type_rank[type] == rank:
			return enemies.spawn(type, at)
	return -1
