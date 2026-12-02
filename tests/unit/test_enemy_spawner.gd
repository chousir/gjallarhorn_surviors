extends GutTest
## game/enemies/enemy_spawner.gd：畫面外環帶的生成位置、生成率、同時上限、指定數量、可重現。

const MONSTERS: Array[Dictionary] = [
	{
		"id": "mob_test_brute",
		"max_hp": 60.0,
		"move_speed": 2.0,
		"radius": 0.75,
		"spawn_weight": 1.0
	},
	{"id": "mob_test_grunt", "max_hp": 20.0, "move_speed": 3.0, "radius": 0.5, "spawn_weight": 3.0},
	{"id": "mob_test_ghost", "max_hp": 1.0, "move_speed": 3.0, "radius": 0.5, "spawn_weight": 0.0},
]
const ENEMY_CONFIG: Dictionary = {
	"capacity": 400,
	"hash_cell_size": 2.0,
	"separation_stiffness": 0.5,
	"yield_margin": 0.1,
	"contact_range": 0.1,
	"contact_interval": 1.0,
	"hit_flash_time": 0.2,
	"flow_radius": 20.0,
	"flow_interval": 0.2,
	"flow_cells_per_frame": 300,
	"flow_margin": 0.05,
}
const SPAWNER_CONFIG: Dictionary = {
	"max_alive": 50,
	"base_rate": 2.0,
	"rate_growth_per_minute": 6.0,
	"view_margin": 3.0,
	"band_width": 6.0,
	"placement_attempts": 8,
}
## 假想的畫面範圍（世界座標）。
const VIEW: Rect2 = Rect2(-20.0, -12.0, 40.0, 24.0)
const EPSILON: float = 0.001

var _map: ArenaMap
var _manager: EnemyManager


## 100×100 的地圖，環帶上放了幾個障礙物。
func before_each() -> void:
	_map = (
		ArenaMap
		. from_layout(
			{
				"bounds": {"min": [-50.0, -50.0], "max": [50.0, 50.0]},
				"cell_size": 1.0,
				"spawn": [0.0, 0.0],
				"obstacles":
				[
					{"shape": "box", "center": [0.0, -18.0], "size": [20.0, 4.0], "height": 3.0},
					{"shape": "cylinder", "center": [26.0, 0.0], "radius": 3.0, "height": 3.0},
				],
			}
		)
	)
	_manager = EnemyManager.new(_map, MONSTERS, ENEMY_CONFIG)


func _make_spawner(seed_value: int, overrides: Dictionary = {}) -> EnemySpawner:
	var config: Dictionary = SPAWNER_CONFIG.duplicate()
	config.merge(overrides, true)
	return EnemySpawner.new(_manager, _map, Rng.new(seed_value), MONSTERS, config)


func test_positions_are_on_the_band_outside_the_view() -> void:
	var spawner: EnemySpawner = _make_spawner(1)
	var inner: Rect2 = VIEW.grow(3.0)
	var outer: Rect2 = VIEW.grow(3.0 + 6.0)
	var sides: Dictionary[String, int] = {"top": 0, "bottom": 0, "left": 0, "right": 0}
	var placed: int = 0
	for index: int in 2000:
		var point: Vector2 = spawner.pick_position(ViewFrame.from_rect(VIEW), 0.5)
		if not point.is_finite():
			continue
		placed += 1
		if inner.grow(-EPSILON).has_point(point):
			fail_test("生成點 %s 在畫面範圍加邊距之內" % point)
			return
		if not outer.grow(EPSILON).has_point(point):
			fail_test("生成點 %s 超出環帶外緣" % point)
			return
		if _map.overlaps_circle(point, 0.5):
			fail_test("生成點 %s 壓到障礙物或在地圖外" % point)
			return
		if point.y <= inner.position.y:
			sides["top"] += 1
		elif point.y >= inner.end.y:
			sides["bottom"] += 1
		elif point.x <= inner.position.x:
			sides["left"] += 1
		else:
			sides["right"] += 1
	assert_gt(placed, 1900, "絕大多數都抽得到位置（%d／2000）" % placed)
	for side: String in sides:
		assert_gt(sides[side], 200, "環帶的 %s 側有生成點（%d）" % [side, sides[side]])


func test_no_position_when_band_is_outside_the_map() -> void:
	var spawner: EnemySpawner = _make_spawner(2)
	var whole_map: ViewFrame = ViewFrame.from_rect(Rect2(-50.0, -50.0, 100.0, 100.0))
	assert_false(spawner.pick_position(whole_map, 0.5).is_finite(), "環帶全在地圖外時抽不到位置")
	assert_eq(spawner.spawn_batch(10, whole_map), 0, "也就不會生成")
	assert_eq(_manager.count, 0, "場上沒有怪")


func test_band_partly_outside_the_map_still_spawns_inside() -> void:
	var spawner: EnemySpawner = _make_spawner(3)
	# 畫面在地圖右下角：環帶的右側與下側都在地圖外。
	var corner_view: ViewFrame = ViewFrame.from_rect(Rect2(20.0, 30.0, 33.0, 23.0))
	var spawned: int = spawner.spawn_batch(60, corner_view)
	assert_gt(spawned, 20, "仍然生成了一部分（%d／60）" % spawned)
	for index: int in _manager.count:
		assert_false(
			_map.overlaps_circle(_manager.positions[index], _manager.radii[index]), "生成點在地圖內且不壓障礙物"
		)


func test_rate_grows_linearly_with_time() -> void:
	var spawner: EnemySpawner = _make_spawner(4, {"max_alive": 1000})
	assert_almost_eq(spawner.current_rate(), 2.0, EPSILON, "起始生成率")
	var total: int = 0
	for index: int in 600:
		total += spawner.step(0.05, ViewFrame.from_rect(VIEW))
	assert_almost_eq(spawner.elapsed, 30.0, 0.01, "經過 30 秒")
	assert_almost_eq(spawner.current_rate(), 5.0, 0.01, "30 秒後：2 + 6 × 0.5")
	# 生成率從 2 線性升到 5，30 秒的期望值是 105 隻；少數幾隻可能因為抽不到位置而放棄。
	assert_between(total, 95, 106, "30 秒內生成的數量（%d）" % total)
	assert_eq(_manager.count, total, "回傳值與實際數量一致")


func test_stops_at_max_alive_and_resumes_after_kills() -> void:
	var spawner: EnemySpawner = _make_spawner(5, {"base_rate": 100.0})
	for index: int in 100:
		spawner.step(0.05, ViewFrame.from_rect(VIEW))
	assert_eq(_manager.count, 50, "到達同時上限就不再生成")
	for index: int in 10:
		_manager.damage(index, 1000.0)
	_manager.step(0.01, Vector2.ZERO, 0.45)
	assert_eq(_manager.count, 40, "打死 10 隻")
	spawner.step(0.05, ViewFrame.from_rect(VIEW))
	assert_eq(_manager.count, 45, "下一步只補上這一步該生成的量（100／秒 × 0.05 秒），不會一次補滿")


func test_disabled_spawner_does_nothing() -> void:
	var spawner: EnemySpawner = _make_spawner(6)
	spawner.enabled = false
	for index: int in 100:
		assert_eq(spawner.step(0.05, ViewFrame.from_rect(VIEW)), 0, "停用時不生成")
	assert_almost_eq(spawner.elapsed, 0.0, EPSILON, "也不計時")
	assert_eq(spawner.spawn_batch(5, ViewFrame.from_rect(VIEW)), 5, "但仍可指定數量生成")


func test_spawn_batch_ignores_max_alive_but_not_capacity() -> void:
	var spawner: EnemySpawner = _make_spawner(7)
	assert_eq(spawner.spawn_batch(200, ViewFrame.from_rect(VIEW)), 200, "指定 200 隻（超過同時上限 50）")
	assert_eq(_manager.count, 200, "場上 200 隻")
	var more: int = spawner.spawn_batch(500, ViewFrame.from_rect(VIEW))
	assert_eq(_manager.count, 400, "不超過 EnemyManager 的容量")
	assert_eq(more, 200, "回傳實際生成的數量")


func test_types_follow_spawn_weights() -> void:
	var spawner: EnemySpawner = _make_spawner(8)
	spawner.spawn_batch(400, ViewFrame.from_rect(VIEW))
	var counts: PackedInt32Array = [0, 0, 0]
	for index: int in _manager.count:
		counts[_manager.types[index]] += 1
	assert_eq(counts[2], 0, "權重 0 的種類不會出現")
	assert_almost_eq(float(counts[0]) / _manager.count, 0.25, 0.07, "權重 1：3 的比例")


func test_same_seed_spawns_the_same_horde() -> void:
	_make_spawner(99).spawn_batch(80, ViewFrame.from_rect(VIEW))
	var first_positions: PackedVector2Array = _manager.positions.slice(0, _manager.count)
	var first_types: PackedInt32Array = _manager.types.slice(0, _manager.count)
	_manager.clear()
	_make_spawner(99).spawn_batch(80, ViewFrame.from_rect(VIEW))
	assert_eq(_manager.positions.slice(0, _manager.count), first_positions, "同種子：位置完全相同")
	assert_eq(_manager.types.slice(0, _manager.count), first_types, "同種子：種類完全相同")
	_manager.clear()
	_make_spawner(100).spawn_batch(80, ViewFrame.from_rect(VIEW))
	assert_ne(_manager.positions.slice(0, _manager.count), first_positions, "不同種子：位置不同")


## 流場範圍、生成環帶上有一個四面封死的房間（x 2～14、z −23～−14，跨在上側環帶上），
## 另有一道從地圖上緣延伸到 z = 10 的長牆，把環帶左側隔開（要繞到牆的下端）。
func _make_walled_map() -> ArenaMap:
	return (
		ArenaMap
		. from_layout(
			{
				"bounds": {"min": [-50.0, -50.0], "max": [50.0, 50.0]},
				"cell_size": 1.0,
				"spawn": [0.0, 0.0],
				"obstacles":
				[
					{"shape": "box", "center": [8.0, -23.0], "size": [12.0, 1.0], "height": 3.0},
					{"shape": "box", "center": [8.0, -14.0], "size": [12.0, 1.0], "height": 3.0},
					{"shape": "box", "center": [2.0, -18.5], "size": [1.0, 10.0], "height": 3.0},
					{"shape": "box", "center": [14.0, -18.5], "size": [1.0, 10.0], "height": 3.0},
					{"shape": "box", "center": [-22.0, -20.0], "size": [1.0, 60.0], "height": 3.0},
				],
			}
		)
	)


func test_reachable_positions_only() -> void:
	_map = _make_walled_map()
	var config: Dictionary = ENEMY_CONFIG.duplicate()
	config["flow_radius"] = 45.0
	_manager = EnemyManager.new(_map, MONSTERS, config)
	_manager.flow.rebuild_now(Vector2.ZERO)
	var spawner: EnemySpawner = _make_spawner(11, {"max_path_ratio": 2.0})
	var room: Rect2 = Rect2(2.0, -23.0, 12.0, 9.0)
	var target: Vector2 = _manager.flow.target_point()
	var placed: int = 0
	var bad: int = 0
	for index: int in 10000:
		var point: Vector2 = spawner.pick_position(ViewFrame.from_rect(VIEW), 0.75)
		if not point.is_finite():
			continue
		placed += 1
		var path: float = _manager.flow.distance_at(point)
		if (
			_map.overlaps_circle(point, 0.75)
			or room.has_point(point)
			or path < 0.0
			or path > point.distance_to(target) * 2.0
		):
			bad += 1
	assert_gt(placed, 9500, "絕大多數都抽得到位置（%d／10000）" % placed)
	assert_eq(bad, 0, "抽到的位置全部不壓障礙物、不在封死的房間裡、路徑 ≤ 直線 × 2")
	# 對照：不檢查「走得到」時，房間裡與長牆後面都抽得到。
	var unchecked: EnemySpawner = _make_spawner(11)
	var in_room: int = 0
	var detour: int = 0
	for index: int in 10000:
		var point: Vector2 = unchecked.pick_position(ViewFrame.from_rect(VIEW), 0.75)
		if not point.is_finite():
			continue
		if room.has_point(point):
			in_room += 1
		elif not spawner.is_reachable(point):
			detour += 1
	assert_gt(in_room, 0, "不檢查時會抽到房間裡（%d）" % in_room)
	assert_gt(detour, 0, "不檢查時會抽到要繞遠路的位置（%d）" % detour)


func test_reachability_skipped_before_first_flow_result() -> void:
	var spawner: EnemySpawner = _make_spawner(12, {"max_path_ratio": 2.0})
	assert_eq(_manager.flow.target_cell, FlowField.NO_CELL, "流場還沒有結果")
	assert_eq(spawner.spawn_batch(20, ViewFrame.from_rect(VIEW)), 20, "流場還沒有結果時不檢查，照常生成")
