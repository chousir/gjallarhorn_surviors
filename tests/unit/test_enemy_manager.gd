extends GutTest
## game/enemies/enemy_manager.gd：生成、移動、推擠、障礙物、接觸傷害、受擊與移除。
## 除了最後的怪群測試，都用這裡自訂的怪物與參數，不受 data/ 調整影響。

const BRUTE: int = 0
const GRUNT: int = 1
const RUNNER: int = 2
const MONSTERS: Array[Dictionary] = [
	{
		"id": "mob_test_brute",
		"max_hp": 60.0,
		"move_speed": 2.0,
		"radius": 0.75,
		"contact_damage": 12.0
	},
	{
		"id": "mob_test_grunt",
		"max_hp": 20.0,
		"move_speed": 3.0,
		"radius": 0.5,
		"contact_damage": 6.0
	},
	{
		"id": "mob_test_runner",
		"max_hp": 8.0,
		"move_speed": 4.0,
		"radius": 0.35,
		"contact_damage": 3.0
	},
]
const CONFIG: Dictionary = {
	"capacity": 300,
	"hash_cell_size": 2.0,
	"separation_stiffness": 0.5,
	"yield_margin": 0.1,
	"contact_range": 0.1,
	"contact_interval": 1.0,
	"hit_flash_time": 0.2,
	"flow_radius": 60.0,
	"flow_interval": 0.2,
	"flow_cells_per_frame": 300,
	"flow_margin": 0.05,
}
const PLAYER_RADIUS: float = 0.45
const EPSILON: float = 0.001
## 判定「壓進障礙物」時的容許誤差。
const OVERLAP_SLACK: float = 0.02
const FAR_PLAYER: Vector2 = Vector2(-15.0, 0.0)


func _make_open_map() -> ArenaMap:
	return (
		ArenaMap
		. from_layout(
			{
				"bounds": {"min": [-20.0, -20.0], "max": [20.0, 20.0]},
				"cell_size": 1.0,
				"spawn": [0.0, 0.0],
				"obstacles": [],
			}
		)
	)


## 中間一道直牆（x 0～2、z −10～10）。
func _make_wall_map() -> ArenaMap:
	return (
		ArenaMap
		. from_layout(
			{
				"bounds": {"min": [-20.0, -20.0], "max": [20.0, 20.0]},
				"cell_size": 1.0,
				"spawn": [-10.0, 0.0],
				"obstacles":
				[{"shape": "box", "center": [1.0, 0.0], "size": [2.0, 20.0], "height": 3.0}],
			}
		)
	)


func _make_manager(map: ArenaMap, overrides: Dictionary = {}) -> EnemyManager:
	var config: Dictionary = CONFIG.duplicate()
	config.merge(overrides, true)
	return EnemyManager.new(map, MONSTERS, config)


func test_type_table_is_read_from_data() -> void:
	var manager: EnemyManager = _make_manager(_make_open_map())
	assert_eq(manager.type_index_of("mob_test_grunt"), GRUNT, "依 ID 找到種類索引")
	assert_eq(manager.type_index_of("mob_missing"), EnemyManager.NONE, "不存在的 ID")
	assert_almost_eq(manager.max_radius, 0.75, EPSILON, "最大半徑")
	assert_eq(manager.capacity, 300, "容量")
	assert_eq(manager.count, 0, "一開始沒有怪")


func test_spawn_fills_one_slot() -> void:
	var manager: EnemyManager = _make_manager(_make_open_map())
	var index: int = manager.spawn(GRUNT, Vector2(3.0, 4.0))
	assert_eq(index, 0, "第一隻的索引")
	assert_eq(manager.count, 1, "數量")
	assert_eq(manager.positions[0], Vector2(3.0, 4.0), "位置")
	assert_eq(manager.types[0], GRUNT, "種類")
	assert_almost_eq(manager.hp[0], 20.0, EPSILON, "HP 為該種類的最大值")
	assert_almost_eq(manager.radii[0], 0.5, EPSILON, "半徑")
	assert_true(manager.is_alive(0), "活著")
	assert_false(manager.is_alive(1), "超出數量的索引不算活著")


func test_spawn_rejects_unknown_type_and_full_capacity() -> void:
	var manager: EnemyManager = _make_manager(_make_open_map(), {"capacity": 2})
	assert_eq(manager.spawn(7, Vector2.ZERO), EnemyManager.NONE, "不存在的種類")
	assert_eq(manager.spawn(-1, Vector2.ZERO), EnemyManager.NONE, "負的種類索引")
	assert_eq(manager.spawn(GRUNT, Vector2(1.0, 0.0)), 0, "第一隻")
	assert_eq(manager.spawn(GRUNT, Vector2(5.0, 0.0)), 1, "第二隻")
	assert_eq(manager.spawn(GRUNT, Vector2(9.0, 0.0)), EnemyManager.NONE, "滿了")
	assert_eq(manager.count, 2, "數量不超過容量")


func test_spawn_clamps_position_into_map() -> void:
	var manager: EnemyManager = _make_manager(_make_open_map())
	manager.spawn(BRUTE, Vector2(50.0, -50.0))
	assert_eq(manager.positions[0], Vector2(19.25, -19.25), "夾在地圖內（扣掉半徑）")


func test_moves_straight_toward_visible_player_at_type_speed() -> void:
	var manager: EnemyManager = _make_manager(_make_open_map())
	manager.spawn(GRUNT, Vector2(10.0, 0.0))
	manager.spawn(RUNNER, Vector2(0.0, -8.0))
	# 生成後的第一步只決定方向，第二步才開始移動。
	manager.step(0.1, Vector2.ZERO, PLAYER_RADIUS)
	assert_eq(manager.positions[0], Vector2(10.0, 0.0), "第一步還沒移動")
	manager.step(0.1, Vector2.ZERO, PLAYER_RADIUS)
	assert_almost_eq(manager.positions[0], Vector2(9.7, 0.0), Vector2(EPSILON, EPSILON), "每秒 3")
	assert_almost_eq(manager.positions[1], Vector2(0.0, -7.6), Vector2(EPSILON, EPSILON), "每秒 4")
	assert_almost_eq(manager.velocities[0], Vector2(-3.0, 0.0), Vector2(EPSILON, EPSILON), "速度")


func test_zero_delta_does_nothing() -> void:
	var manager: EnemyManager = _make_manager(_make_open_map())
	manager.spawn(GRUNT, Vector2(10.0, 0.0))
	manager.step(0.0, Vector2.ZERO, PLAYER_RADIUS)
	assert_eq(manager.positions[0], Vector2(10.0, 0.0), "沒有移動")
	assert_eq(manager.flow.build_count, 0, "也沒有計算流場")


func test_stops_at_contact_and_hits_once_per_interval() -> void:
	var manager: EnemyManager = _make_manager(_make_open_map())
	var start: Vector2 = Vector2(0.5 + PLAYER_RADIUS + 0.05, 0.0)
	manager.spawn(GRUNT, start)
	var hits_per_step: Array[int] = []
	for index: int in 9:
		manager.step(0.25, Vector2.ZERO, PLAYER_RADIUS)
		hits_per_step.append(manager.step_hits.size())
		if index == 0:
			assert_eq(manager.step_hits, PackedFloat32Array([6.0]), "第一下的傷害是該種類的接觸傷害")
	assert_eq(hits_per_step, [1, 0, 0, 0, 1, 0, 0, 0, 1] as Array[int], "每 1 秒一下")
	assert_eq(manager.positions[0], start, "貼著玩家時不再前進")
	assert_eq(manager.velocities[0], Vector2.ZERO, "速度為零")
	assert_eq(manager.total_hits, 3, "累計次數")
	assert_almost_eq(manager.total_contact_damage, 18.0, EPSILON, "累計傷害")


func test_each_monster_has_its_own_interval() -> void:
	var manager: EnemyManager = _make_manager(_make_open_map())
	manager.spawn(GRUNT, Vector2(0.5 + PLAYER_RADIUS + 0.05, 0.0))
	manager.spawn(BRUTE, Vector2(0.0, -(0.75 + PLAYER_RADIUS + 0.05)))
	manager.step(0.25, Vector2.ZERO, PLAYER_RADIUS)
	var hits: Array[float] = []
	hits.assign(manager.step_hits)
	hits.sort()
	assert_eq(hits, [6.0, 12.0] as Array[float], "兩隻同時接觸，各打一下")


func test_monster_inside_player_is_pushed_out() -> void:
	var manager: EnemyManager = _make_manager(_make_open_map())
	manager.spawn(GRUNT, Vector2(0.2, 0.0))
	manager.spawn(RUNNER, Vector2.ZERO)
	manager.step(0.1, Vector2.ZERO, PLAYER_RADIUS)
	assert_almost_eq(manager.positions[0].length(), 0.5 + PLAYER_RADIUS, EPSILON, "推到剛好貼著玩家")
	assert_almost_eq(manager.positions[1].length(), 0.35 + PLAYER_RADIUS, EPSILON, "完全重合也推得出來")


func test_overlapping_monsters_are_pushed_apart() -> void:
	var manager: EnemyManager = _make_manager(_make_open_map())
	manager.spawn(GRUNT, Vector2(10.0, 0.0))
	manager.spawn(GRUNT, Vector2(10.2, 0.0))
	manager.spawn(GRUNT, Vector2(10.0, 8.0))
	manager.spawn(GRUNT, Vector2(10.0, 8.0))
	for index: int in 30:
		manager.step(0.02, FAR_PLAYER, PLAYER_RADIUS)
	var first_gap: float = manager.positions[0].distance_to(manager.positions[1])
	var second_gap: float = manager.positions[2].distance_to(manager.positions[3])
	assert_gt(first_gap, 0.99, "重疊的兩隻被推開到不重疊（%.3f）" % first_gap)
	assert_gt(second_gap, 0.99, "完全重合的兩隻也推得開（%.3f）" % second_gap)


func test_heavier_monster_is_pushed_less() -> void:
	var manager: EnemyManager = _make_manager(_make_open_map())
	manager.spawn(BRUTE, Vector2(10.0, 0.0))
	manager.spawn(RUNNER, Vector2(10.0, 0.5))
	# 第一步結束時才進入空間雜湊格，第二步開始推擠。
	manager.step(0.01, FAR_PLAYER, PLAYER_RADIUS)
	var brute_before: float = manager.positions[0].y
	var runner_before: float = manager.positions[1].y
	manager.step(0.01, FAR_PLAYER, PLAYER_RADIUS)
	var brute_moved: float = absf(manager.positions[0].y - brute_before)
	var runner_moved: float = absf(manager.positions[1].y - runner_before)
	assert_gt(brute_moved, 0.0, "大隻的也會被推動")
	assert_gt(runner_moved, brute_moved * 3.0, "小隻的被推得遠得多")


func test_walks_around_wall_without_entering_obstacles() -> void:
	var map: ArenaMap = _make_wall_map()
	var manager: EnemyManager = _make_manager(map)
	var player: Vector2 = Vector2(-10.5, 0.5)
	manager.spawn(GRUNT, Vector2(8.5, 0.5))
	manager.spawn(BRUTE, Vector2(12.0, -3.0))
	# 小型怪一開始就貼在牆的背面（在流場的外擴範圍內）。
	manager.spawn(RUNNER, Vector2(2.36, 0.3))
	var overlaps: int = 0
	var arrived: Array[bool] = [false, false, false]
	for step: int in 1800:
		manager.step(1.0 / 30.0, player, PLAYER_RADIUS)
		for index: int in manager.count:
			var radius: float = manager.radii[index]
			if map.overlaps_circle(manager.positions[index], radius - OVERLAP_SLACK):
				overlaps += 1
			if manager.positions[index].distance_to(player) < radius + PLAYER_RADIUS + 0.2:
				arrived[index] = true
	assert_eq(overlaps, 0, "途中沒有任何一步壓進障礙物")
	assert_eq(arrived, [true, true, true] as Array[bool], "三隻都繞過牆走到玩家身邊")
	assert_gt(manager.total_hits, 3, "並且造成接觸傷害")


func test_damage_triggers_flash_and_kills_at_zero_hp() -> void:
	var manager: EnemyManager = _make_manager(_make_open_map())
	manager.spawn(GRUNT, Vector2(10.0, 0.0))
	assert_false(manager.damage(0, 5.0), "還沒死")
	assert_almost_eq(manager.hp[0], 15.0, EPSILON, "扣血")
	assert_almost_eq(manager.flash_timers[0], 0.2, EPSILON, "開始閃白")
	manager.step(0.05, FAR_PLAYER, PLAYER_RADIUS)
	assert_almost_eq(manager.flash_timers[0], 0.15, EPSILON, "閃白隨時間消退")
	assert_true(manager.damage(0, 100.0), "打死")
	assert_false(manager.is_alive(0), "已死")
	assert_eq(manager.count, 1, "下一步之前還留在陣列裡")
	assert_false(manager.damage(0, 1.0), "已死的不能再打")
	assert_eq(manager.total_kills, 1, "擊殺只算一次")
	manager.step(0.05, FAR_PLAYER, PLAYER_RADIUS)
	assert_eq(manager.count, 0, "下一步移除")
	assert_false(manager.damage(0, 1.0), "不存在的索引")
	assert_false(manager.damage(-1, 1.0), "負的索引")


func test_dead_monster_deals_no_contact_damage() -> void:
	var manager: EnemyManager = _make_manager(_make_open_map())
	manager.spawn(GRUNT, Vector2(0.5 + PLAYER_RADIUS + 0.05, 0.0))
	manager.damage(0, 100.0)
	manager.step(0.1, Vector2.ZERO, PLAYER_RADIUS)
	assert_eq(manager.step_hits.size(), 0, "死掉的怪不造成傷害")
	assert_eq(manager.count, 0, "已移除")


func test_removal_keeps_survivors_intact() -> void:
	var manager: EnemyManager = _make_manager(_make_open_map())
	var kinds: Array[int] = [GRUNT, BRUTE, RUNNER, BRUTE, GRUNT, RUNNER]
	for index: int in kinds.size():
		manager.spawn(kinds[index], Vector2(-18.0 + index * 7.0, 15.0))
		# 用不同的剩餘 HP 當作每一隻的記號。
		manager.damage(index, 0.5 + index * 0.25)
	var expected: Dictionary[float, int] = {}
	for index: int in [1, 3, 4]:
		expected[manager.hp[index]] = manager.types[index]
	for index: int in [5, 0, 2]:
		assert_true(manager.damage(index, 1000.0), "打死 #%d" % index)
	manager.step(0.01, Vector2(0.0, -15.0), PLAYER_RADIUS)
	assert_eq(manager.count, 3, "剩三隻")
	var actual: Dictionary[float, int] = {}
	for index: int in manager.count:
		actual[manager.hp[index]] = manager.types[index]
		assert_almost_eq(
			manager.radii[index], manager.type_radius[manager.types[index]], EPSILON, "半徑跟著種類搬移"
		)
	assert_eq(actual, expected, "活下來的三隻資料完整（HP 與種類成對）")
	assert_eq(manager.grid.item_count, 3, "空間雜湊格已重建")


func test_query_circle_counts_body_radius_and_skips_dead() -> void:
	var manager: EnemyManager = _make_manager(_make_open_map())
	manager.spawn(BRUTE, Vector2(5.0, 0.0))
	manager.spawn(RUNNER, Vector2(5.0, 3.0))
	manager.spawn(GRUNT, Vector2(-5.0, 0.0))
	manager.step(0.001, Vector2(0.0, -15.0), PLAYER_RADIUS)
	var near_brute: PackedInt32Array = manager.query_circle(Vector2(3.0, 0.0), 1.3)
	assert_eq(near_brute, PackedInt32Array([0]), "圓碰到大隻的身體邊緣就算（中心距離 2.0 ≤ 1.3 + 0.75）")
	assert_eq(manager.query_circle(Vector2(3.0, 0.0), 1.2).size(), 0, "差一點沒碰到")
	assert_eq(manager.query_circle(Vector2(5.0, 1.5), 2.0).size(), 2, "同時碰到兩隻")
	manager.damage(1, 100.0)
	assert_eq(manager.query_circle(Vector2(5.0, 1.5), 2.0), PackedInt32Array([0]), "死掉的不回傳")


func test_clear_removes_everything() -> void:
	var manager: EnemyManager = _make_manager(_make_open_map())
	for index: int in 20:
		manager.spawn(GRUNT, Vector2(index - 10.0, 5.0))
	manager.step(0.01, Vector2.ZERO, PLAYER_RADIUS)
	manager.damage(3, 100.0)
	manager.clear()
	assert_eq(manager.count, 0, "清空")
	assert_eq(manager.query_circle(Vector2.ZERO, 50.0).size(), 0, "查不到任何怪")
	manager.spawn(RUNNER, Vector2(8.0, 0.0))
	manager.step(0.01, Vector2.ZERO, PLAYER_RADIUS)
	assert_eq(manager.count, 1, "清空後可以繼續使用")


## 以正式資料（data/monsters/、平衡區段、map_test_arena）跑 200 隻怪包圍站著不動的玩家。
func test_horde_surrounds_player_without_stacking() -> void:
	var map: ArenaMap = ArenaMap.from_layout(GameData.get_map("map_test_arena").get("layout", {}))
	var manager: EnemyManager = EnemyManager.new(
		map, GameData.map_monsters("map_test_arena"), GameData.get_balance_section("enemies")
	)
	var player: Vector2 = map.spawn
	var player_radius: float = float(GameData.get_balance_section("player").get("radius", 0.0))
	var rng: Rng = Rng.new(20261112)
	# 事件怪（金袋侏儒）不會混在怪群裡。
	var horde: PackedInt32Array = []
	for type_index: int in manager.type_ids.size():
		if not manager.type_ids[type_index].begins_with(GameData.EVENT_MONSTER_PREFIX):
			horde.append(type_index)
	var kinds: int = horde.size()
	while manager.count < 200:
		var kind: int = horde[rng.randi_range(0, kinds - 1)]
		var point: Vector2 = (
			player + Vector2.RIGHT.rotated(rng.randf() * TAU) * rng.randf_range(24.0, 34.0)
		)
		if not map.overlaps_circle(point, manager.type_radius[kind]):
			manager.spawn(kind, point)
	var obstacle_overlaps: int = 0
	for step: int in 1800:
		manager.step(1.0 / 60.0, player, player_radius)
		if step % 10 != 0:
			continue
		for index: int in manager.count:
			if map.overlaps_circle(manager.positions[index], manager.radii[index] - OVERLAP_SLACK):
				obstacle_overlaps += 1
	assert_eq(obstacle_overlaps, 0, "沒有怪壓進障礙物")
	assert_gt(manager.total_hits, 20, "包圍後持續造成接觸傷害（%d 次）" % manager.total_hits)
	# 包圍：玩家四周八個方位、6 單位內都有怪。
	var octants: PackedInt32Array = []
	octants.resize(8)
	var near: int = 0
	for index: int in manager.count:
		var offset: Vector2 = manager.positions[index] - player
		if offset.length() < 6.0:
			near += 1
			octants[int(fposmod(offset.angle(), TAU) / (TAU / 8.0)) % 8] += 1
	for octant: int in 8:
		assert_gt(octants[octant], 0, "第 %d 個方位有怪" % octant)
	assert_gt(near, 60, "大部分的怪已經圍到玩家身邊（6 單位內 %d 隻）" % near)
	# 軟碰撞（D-12）：身體可以重疊，但核心不會被擠進去——任兩隻的中心距離至少是核心距離的 0.9 倍。
	var core_ratio: float = float(GameData.get_balance_section("enemies").get("core_ratio", 1.0))
	var tightest: float = INF
	var worst: float = 0.0
	var histogram: PackedInt32Array = []
	histogram.resize(11)
	for a: int in manager.count:
		for b: int in range(a + 1, manager.count):
			var reach: float = manager.radii[a] + manager.radii[b]
			var gap: float = manager.positions[a].distance_to(manager.positions[b])
			var depth: float = (reach - gap) / reach
			worst = maxf(worst, depth)
			tightest = minf(tightest, gap / (reach * core_ratio))
			if depth > 0.0:
				histogram[int(depth * 10.0)] += 1
	gut.p("重疊深度分布（每 10%% 一格）：%s" % histogram)
	gut.p("最深的重疊 %.0f%%" % (worst * 100.0))
	assert_gte(tightest, 0.9, "任兩隻的中心距離 ≥ 核心距離的 0.9 倍（%.2f）" % tightest)
