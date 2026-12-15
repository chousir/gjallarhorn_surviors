extends "res://tests/fixtures/baseline_test.gd"
## 菁英掉寶箱、多個寶箱（D-13、S1.6-01 修訂）：
## 菁英版種類的倍率、菁英的計時生成、菁英死亡處掉寶箱、落點被推出障礙物、場上滿了改掉碎銀、
## 多個寶箱依序打開而且價格遞增、一般怪不掉寶箱。

const SEED: int = 31
const VIEW: Rect2 = Rect2(-10.0, -10.0, 20.0, 20.0)
const STEP: float = 0.05
const GRUNT: String = "mob_test_grunt"


func _battle(class_id: String = "swordsman") -> Battle:
	var map: ArenaMap = ArenaMap.from_layout(GameData.get_map("map_test_arena").get("layout", {}))
	var battle: Battle = Battle.new(
		map,
		GameData.get_class_data(class_id),
		GameData.map_monsters("map_test_arena"),
		GameData.balance,
		Rng.new(SEED),
		GameData.skills
	)
	battle.affix_table = GameData.affixes
	battle.set_item_table(GameData.run_items)
	battle.spawner.enabled = false
	battle.loot_enabled = true
	battle.player_damage_enabled = false
	return battle


func _elites() -> Dictionary:
	return GameData.get_balance_section("elites")


func _chests() -> Dictionary:
	return GameData.get_balance_section("chests")


## 測試地圖的一般怪在種類表裡的索引（名單裡還有事件怪金袋侏儒，牠沒有菁英版）。
func _normal_types() -> PackedInt32Array:
	var types: PackedInt32Array = []
	var roster: Array[Dictionary] = GameData.map_monsters("map_test_arena")
	for index: int in roster.size():
		if str(roster[index].get("rank", "normal")) == "normal":
			types.append(index)
	return types


## 在玩家旁邊放一隻只剩 1 HP 的怪，走到牠被普攻打死為止。回傳牠死亡時的位置。
func _kill_next_to_player(battle: Battle, type_index: int) -> Vector2:
	var index: int = battle.enemies.spawn(type_index, battle.motor.position + Vector2(1.6, 0.0))
	battle.enemies.hp[index] = 1.0
	var uid: int = battle.enemies.uids[index]
	var last: Vector2 = battle.enemies.positions[index]
	var kills: int = battle.run.kills
	for k: int in 200:
		var current: int = battle.enemies.index_of_uid(uid)
		if current != EnemyManager.NONE:
			last = battle.enemies.positions[current]
		battle.step(STEP, ViewFrame.from_rect(VIEW))
		if battle.run.kills > kills:
			break
	assert_eq(battle.run.kills, kills + 1, "打死了那一隻")
	return last


# ---- 菁英版的種類 ----


func test_elite_variants_scale_base_types() -> void:
	var config: Dictionary = _elites()
	var roster: Array[Dictionary] = EliteRoster.extend(
		GameData.map_monsters("map_test_arena"), config
	)
	var base_count: int = GameData.map_monsters("map_test_arena").size()
	var normals: PackedInt32Array = _normal_types()
	assert_eq(roster.size(), base_count + normals.size(), "每種一般怪各多一個菁英版")
	var map: ArenaMap = ArenaMap.from_layout(GameData.get_map("map_test_arena").get("layout", {}))
	var enemies: EnemyManager = EnemyManager.new(
		map, roster, GameData.get_balance_section("enemies")
	)
	for order: int in normals.size():
		var base: int = normals[order]
		var data: Dictionary = GameData.map_monsters("map_test_arena")[base]
		assert_eq(roster[base], data, "原本的種類排在前面、內容不變")
		var elite: int = enemies.type_elite[base]
		assert_eq(elite, base_count + order, "%s 的菁英版索引" % data["id"])
		assert_eq(enemies.type_ids[elite], str(data["id"]) + "_elite", "ID")
		assert_eq(enemies.type_rank[elite], EnemyManager.RANK_ELITE, "階級是菁英")
		assert_eq(enemies.type_rank[base], EnemyManager.RANK_NORMAL, "原本的仍是一般")
		assert_almost_eq(
			enemies.type_radius[elite], float(data["radius"]) * float(config["scale"]), 1e-5, "體型"
		)
		assert_almost_eq(
			enemies.type_max_hp[elite],
			float(data["max_hp"]) * float(config["hp_multiplier"]),
			1e-3,
			"HP"
		)
		assert_almost_eq(
			enemies.type_damage[elite],
			float(data["contact_damage"]) * float(config["damage_multiplier"]),
			1e-5,
			"傷害"
		)
		assert_almost_eq(enemies.type_speed[elite], float(data["move_speed"]), 1e-5, "移速不變")
		assert_eq(enemies.type_elite[elite], EnemyManager.NONE, "菁英版沒有再上一層")
	# 規劃書的數字：體型 × 1.3、HP × 8、傷害 × 1.5。
	var grunt: int = enemies.type_index_of(GRUNT)
	var elite_grunt: int = enemies.type_elite[grunt]
	assert_almost_eq(enemies.type_radius[elite_grunt], 0.65, 1e-5, "0.5 × 1.3")
	assert_almost_eq(enemies.type_max_hp[elite_grunt], 592.0, 1e-3, "74 × 8")
	assert_almost_eq(enemies.type_damage[elite_grunt], 3.0, 1e-5, "2 × 1.5")


func test_no_elite_config_keeps_roster() -> void:
	var roster: Array[Dictionary] = EliteRoster.extend(GameData.map_monsters("map_test_arena"), {})
	assert_eq(roster.size(), GameData.map_monsters("map_test_arena").size(), "沒有設定時不加種類")
	var map: ArenaMap = ArenaMap.from_layout(GameData.get_map("map_test_arena").get("layout", {}))
	var enemies: EnemyManager = EnemyManager.new(
		map, roster, GameData.get_balance_section("enemies")
	)
	for base: int in roster.size():
		assert_eq(enemies.type_elite[base], EnemyManager.NONE, "沒有菁英版")


## 查詢用的最大半徑：沒有菁英時是一般怪的最大半徑，第一隻比較大的菁英生成時才調高。
func test_query_radius_grows_only_when_elite_spawns() -> void:
	var battle: Battle = _battle()
	var enemies: EnemyManager = battle.enemies
	var brute: int = enemies.type_index_of("mob_test_brute")
	assert_almost_eq(enemies.max_radius, 0.75, 1e-5, "一開始是一般怪的最大半徑")
	enemies.spawn(brute, Vector2(5.0, 5.0))
	assert_almost_eq(enemies.max_radius, 0.75, 1e-5, "生一般怪不變")
	var index: int = enemies.spawn(enemies.type_elite[brute], Vector2(-30.0, -30.0))
	assert_almost_eq(enemies.max_radius, 0.975, 1e-5, "生了菁英版的大隻怪之後調高")
	enemies.grid.rebuild(enemies.positions, enemies.count)
	# 圓剛好碰到菁英身體的外緣（一般怪的半徑碰不到）。
	var probe: Vector2 = enemies.positions[index] + Vector2(0.975 + 0.5 - 0.05, 0.0)
	assert_true(Array(enemies.query_circle(probe, 0.5)).has(index), "範圍查詢碰得到菁英的外緣")
	enemies.clear()
	assert_almost_eq(enemies.max_radius, 0.75, 1e-5, "清空後回到原本的值")


# ---- 菁英的計時（沒有生成導演時） ----


func test_elite_schedule() -> void:
	var config: Dictionary = _elites()
	var battle: Battle = _battle()
	var spawner: EnemySpawner = battle.spawner
	spawner.enabled = true
	var first: float = float(config["first_time"])
	var interval: float = float(config["interval"])
	var jitter: float = float(config["interval_jitter"])
	var times: PackedFloat32Array = []
	var seen: int = 0
	while spawner.elapsed < first + (interval + jitter) * 3.0 + 1.0:
		spawner.step(STEP, ViewFrame.from_rect(VIEW))
		if spawner.elites_spawned > seen:
			seen = spawner.elites_spawned
			times.append(spawner.elapsed)
	assert_gte(times.size(), 4, "至少四隻（%s）" % times)
	assert_almost_eq(times[0], first, STEP * 1.5, "第一隻在 %.0f 秒" % first)
	for k: int in range(1, times.size()):
		var gap: float = times[k] - times[k - 1]
		assert_between(
			gap, interval - jitter - STEP, interval + jitter + STEP * 2.0, "間隔 %.1f" % gap
		)
	var elites: int = 0
	var enemies: EnemyManager = battle.enemies
	for index: int in enemies.count:
		if enemies.type_rank[enemies.types[index]] == EnemyManager.RANK_ELITE:
			elites += 1
			assert_false(VIEW.has_point(enemies.positions[index]), "生在畫面外")
	assert_eq(elites, times.size(), "場上的菁英數 = 生成的次數")


func test_no_elites_when_loot_disabled() -> void:
	var battle: Battle = _battle()
	battle.loot_enabled = false
	battle.spawner.enabled = true
	while battle.spawner.elapsed < float(_elites()["first_time"]) + 10.0:
		battle.spawner.step(STEP, ViewFrame.from_rect(VIEW))
	assert_eq(battle.spawner.elites_spawned, 0, "不開戰利品就沒有菁英")
	for index: int in battle.enemies.count:
		assert_eq(
			battle.enemies.type_rank[battle.enemies.types[index]], EnemyManager.RANK_NORMAL, "都是一般怪"
		)


## 菁英用自己的亂數：開不開菁英，世界亂數（一般怪的生成）走過的序列都一樣。
func test_elites_do_not_disturb_world_rng() -> void:
	var states: Array[int] = []
	var normal_counts: Array[int] = []
	for with_elites: bool in [false, true]:
		var battle: Battle = _battle()
		battle.loot_enabled = with_elites
		battle.spawner.enabled = true
		while battle.spawner.elapsed < float(_elites()["first_time"]) + 5.0:
			battle.spawner.step(STEP, ViewFrame.from_rect(VIEW))
		assert_eq(battle.spawner.elites_spawned, 1 if with_elites else 0, "菁英數")
		states.append(battle.rng.state)
		normal_counts.append(battle.enemies.count - battle.spawner.elites_spawned)
	assert_eq(states[0], states[1], "世界亂數的狀態相同")
	assert_eq(normal_counts[0], normal_counts[1], "一般怪的數量相同")


# ---- 菁英死亡 → 寶箱 ----


func test_elite_death_drops_chest_where_it_died() -> void:
	var battle: Battle = _battle()
	var grunt: int = battle.enemies.type_index_of(GRUNT)
	var died_at: Vector2 = _kill_next_to_player(battle, battle.enemies.type_elite[grunt])
	assert_eq(battle.chests.count(), 1, "掉了一個寶箱")
	assert_eq(battle.chests.dropped_total, 1, "累計 1")
	assert_almost_eq(battle.chests.positions[0], died_at, Vector2(0.01, 0.01), "就在牠死的地方（空地，不必挪）")
	assert_eq(battle.silver_pickups.total_dropped, 1, "照樣掉一顆碎銀")


func test_normal_death_drops_no_chest() -> void:
	var battle: Battle = _battle()
	for type_index: int in _normal_types():
		_kill_next_to_player(battle, type_index)
	assert_eq(battle.run.kills, 3, "三種一般怪各打死一隻")
	assert_eq(battle.chests.count(), 0, "一般怪不掉寶箱")
	assert_eq(battle.chests.dropped_total, 0, "累計 0")


func test_loot_disabled_elite_drops_nothing() -> void:
	var battle: Battle = _battle()
	battle.loot_enabled = false
	var grunt: int = battle.enemies.type_index_of(GRUNT)
	_kill_next_to_player(battle, battle.enemies.type_elite[grunt])
	assert_eq(battle.chests.count(), 0, "關閉戰利品時菁英也不掉寶箱")
	assert_eq(battle.silver_pickups.total_dropped, 0, "也不掉碎銀")


## 落點壓到障礙物或在地圖外時：被挪到放得下的地方，而且玩家走得到。
func test_landing_point_leaves_obstacles_and_is_reachable() -> void:
	var battle: Battle = _battle()
	var map: ArenaMap = battle.map
	var chests: ChestField = battle.chests
	var navigation: Dictionary = GameData.get_balance_section("navigation")
	var finder: GridPathFinder = GridPathFinder.new(
		map, battle.motor.radius, float(navigation.get("grid_margin", 0.0))
	)
	var points: PackedVector2Array = []
	# 每個方塊的中心、四個邊的內側與外側貼邊處；每個圓柱的中心與邊上。
	for rect: Rect2 in map.boxes:
		points.append(rect.get_center())
		points.append(Vector2(rect.position.x + 0.1, rect.get_center().y))
		points.append(Vector2(rect.end.x + 0.2, rect.get_center().y))
		points.append(Vector2(rect.get_center().x, rect.position.y - 0.2))
		points.append(Vector2(rect.get_center().x, rect.end.y - 0.1))
	for k: int in map.circle_centers.size():
		points.append(map.circle_centers[k])
		points.append(map.circle_centers[k] + Vector2(map.circle_radii[k] + 0.1, 0.0))
	# 地圖外與四個角落。
	points.append(map.bounds.position - Vector2(5.0, 5.0))
	points.append(map.bounds.end + Vector2(3.0, 0.0))
	points.append(Vector2(map.bounds.end.x, map.bounds.position.y))
	var moved: int = 0
	var farthest: float = 0.0
	for point: Vector2 in points:
		var landing: Vector2 = chests.landing_point(point, map)
		assert_false(
			map.overlaps_circle(landing, chests.radius), "不碰障礙物、在地圖內（%s → %s）" % [point, landing]
		)
		var path: PackedVector2Array = finder.find_path(battle.motor.position, landing)
		assert_false(path.is_empty(), "玩家走得到（%s → %s）" % [point, landing])
		if not path.is_empty():
			assert_lte(
				path[path.size() - 1].distance_to(landing),
				chests.open_radius,
				"路徑的終點在開啟半徑內（%s）" % landing
			)
		if landing.distance_to(point) > 1e-4:
			moved += 1
		if map.bounds.has_point(point):
			farthest = maxf(farthest, landing.distance_to(point))
	assert_gt(moved, points.size() / 2, "大部分的點原本放不下、被挪過（%d／%d）" % [moved, points.size()])
	gut.p("測了 %d 個點，地圖內的點最遠被挪了 %.2f 單位" % [points.size(), farthest])
	# 空地上的點原封不動。
	var open: Vector2 = battle.motor.position + Vector2(2.0, 1.0)
	assert_false(map.overlaps_circle(open, chests.radius), "測試用的空地真的放得下")
	assert_eq(chests.landing_point(open, map), open, "放得下就不挪")


func test_elite_dying_beside_wall_drops_reachable_chest() -> void:
	var battle: Battle = _battle()
	var map: ArenaMap = battle.map
	var rect: Rect2 = map.boxes[0]
	# 緊貼方塊左側（怪的身體貼著牆，寶箱比怪大，原地放不下）。
	var beside: Vector2 = Vector2(rect.position.x - 0.3, rect.get_center().y)
	assert_true(map.overlaps_circle(beside, battle.chests.radius), "這個位置寶箱原地放不下")
	assert_true(battle.chests.drop_at(beside, map), "掉了")
	var landing: Vector2 = battle.chests.positions[0]
	assert_false(map.overlaps_circle(landing, battle.chests.radius), "被推出來")
	assert_lt(
		landing.distance_to(beside),
		battle.chests.radius + 0.5,
		"只挪了一點（%.2f）" % landing.distance_to(beside)
	)


# ---- 數量上限 ----


func test_full_field_drops_silver_instead() -> void:
	var battle: Battle = _battle()
	var config: Dictionary = _chests()
	var limit: int = int(config["max_on_field"])
	var grunt: int = battle.enemies.type_index_of(GRUNT)
	var elite: int = battle.enemies.type_elite[grunt]
	assert_eq(limit, 6, "規劃書：場上最多 6 個")
	for k: int in limit:
		_kill_next_to_player(battle, elite)
		# 玩家沒有錢，踩著寶箱也不會打開。
		assert_eq(battle.chests.count(), k + 1, "第 %d 個寶箱" % (k + 1))
	_collect_silver(battle)
	var silver_before: float = battle.silver
	var dropped_before: int = battle.silver_pickups.total_dropped
	_kill_next_to_player(battle, elite)
	assert_eq(battle.chests.count(), limit, "滿了之後不再多掉")
	assert_eq(battle.chests.overflow_total, 1, "記一次溢出")
	assert_eq(battle.silver_pickups.total_dropped, dropped_before + 2, "改掉一筆碎銀（加上擊殺本來就掉的一顆）")
	_collect_silver(battle)
	assert_almost_eq(
		battle.silver - silver_before,
		1.0 + float(config["overflow_silver"]),
		1e-4,
		"撿到 1 + %d 碎銀" % int(config["overflow_silver"])
	)
	assert_false(battle.awaiting_draft(), "碎銀 %.0f 不夠開 30 的寶箱" % battle.silver)


## 等地上的碎銀都被撿起來（都掉在玩家旁邊，會被磁吸）。
func _collect_silver(battle: Battle) -> void:
	for k: int in 200:
		if battle.silver_pickups.count == 0:
			break
		battle.step(STEP, ViewFrame.from_rect(VIEW))
	assert_eq(battle.silver_pickups.count, 0, "地上的碎銀都撿起來了")


# ---- 多個寶箱 ----


func test_multiple_chests_open_in_turn_with_rising_price() -> void:
	var battle: Battle = _battle()
	var origin: Vector2 = battle.motor.position
	var spots: Array[Vector2] = [
		origin + Vector2(6.0, 0.0), origin + Vector2(0.0, 6.0), origin + Vector2(-6.0, 0.0)
	]
	for spot: Vector2 in spots:
		assert_true(battle.chests.drop_at(spot, battle.map), "放一個寶箱")
	assert_eq(battle.chests.count(), 3, "同時三個")
	battle.silver = 30.0 + 57.0 + 86.0
	var prices: Array[int] = []
	for k: int in spots.size():
		battle.step(STEP, ViewFrame.from_rect(VIEW))
		assert_false(battle.awaiting_draft(), "沒踩到寶箱時不會打開")
		battle.motor.position = spots[k]
		battle.step(STEP, ViewFrame.from_rect(VIEW))
		assert_true(battle.awaiting_draft(), "走到第 %d 個：打開" % (k + 1))
		prices.append(battle.last_chest_price)
		assert_eq(battle.chests.count(), spots.size() - k - 1, "場上少一個")
		assert_false(Array(battle.chests.positions).has(spots[k]), "拿掉的是踩著的那一個")
		assert_true(battle.choose_card(0), "選卡")
	assert_eq(prices, [30, 57, 86], "價格遞增")
	assert_almost_eq(battle.silver, 0.0, 1e-4, "剛好花完")
	assert_eq(battle.chests.opened, 3, "開了三個")


## 兩個寶箱疊在一起：一次只開一個；選完卡之後錢還夠，下一步接著開第二個。
func test_overlapping_chests_open_one_per_step() -> void:
	var battle: Battle = _battle()
	var spot: Vector2 = battle.motor.position + Vector2(0.5, 0.0)
	battle.chests.place(spot)
	battle.chests.place(spot + Vector2(0.2, 0.0))
	battle.silver = 30.0 + 57.0
	battle.step(STEP, ViewFrame.from_rect(VIEW))
	assert_true(battle.awaiting_draft(), "打開第一個")
	assert_eq(battle.chests.count(), 1, "還剩一個")
	assert_almost_eq(battle.silver, 57.0, 1e-4, "只扣一次")
	battle.choose_card(0)
	battle.step(STEP, ViewFrame.from_rect(VIEW))
	assert_true(battle.awaiting_draft(), "接著打開第二個")
	assert_almost_eq(battle.silver, 0.0, 1e-4, "扣 57")
	battle.choose_card(0)
	battle.step(STEP, ViewFrame.from_rect(VIEW))
	assert_false(battle.awaiting_draft(), "都開完了")


## 碎銀不足的提示：走進任何一個寶箱的那一步各提示一次。
func test_denied_once_per_entry_with_several_chests() -> void:
	var battle: Battle = _battle()
	var origin: Vector2 = battle.motor.position
	battle.chests.place(origin + Vector2(0.5, 0.0))
	battle.chests.place(origin + Vector2(8.0, 0.0))
	battle.silver = 5.0
	battle.step(STEP, ViewFrame.from_rect(VIEW))
	assert_true(battle.step_chest_denied, "走進第一個：提示")
	battle.step(STEP, ViewFrame.from_rect(VIEW))
	assert_false(battle.step_chest_denied, "待著不重複提示")
	battle.motor.position = origin + Vector2(8.0, 0.0)
	battle.step(STEP, ViewFrame.from_rect(VIEW))
	assert_true(battle.step_chest_denied, "走進第二個：再提示一次")
	assert_eq(battle.chests.count(), 2, "兩個都還在")
