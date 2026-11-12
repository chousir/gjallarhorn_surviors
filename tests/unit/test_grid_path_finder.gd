extends GutTest
## core/grid_path_finder.gd：點地移動的格狀尋路與拉直。

const RADIUS: float = 0.45
const MARGIN: float = 0.05
const EPSILON: float = 0.001


## 30×20 的地圖（x −15～15、z −10～10）：x = 0 有一道牆，從上緣一路擋到 z = 6，只能從下方繞過。
func _make_wall_map() -> ArenaMap:
	var map: ArenaMap = ArenaMap.new()
	map.bounds = Rect2(-15.0, -10.0, 30.0, 20.0)
	map.cell_size = 1.0
	map.add_box(Rect2(-1.0, -10.0, 2.0, 16.0))
	return map


## 把路徑（含起點）逐段檢查：每一段都必須直線走得過。
func _assert_path_walkable(map: ArenaMap, from: Vector2, path: PackedVector2Array) -> void:
	var previous: Vector2 = from
	for point: Vector2 in path:
		assert_true(
			map.segment_clear(previous, point, RADIUS), "路段 %s → %s 走得過" % [previous, point]
		)
		previous = point


func _path_length(from: Vector2, path: PackedVector2Array) -> float:
	var total: float = 0.0
	var previous: Vector2 = from
	for point: Vector2 in path:
		total += previous.distance_to(point)
		previous = point
	return total


func test_straight_line_when_clear() -> void:
	var finder: GridPathFinder = GridPathFinder.new(_make_wall_map(), RADIUS, MARGIN)
	var path: PackedVector2Array = finder.find_path(Vector2(-12.0, -8.0), Vector2(-3.0, 4.3))
	assert_eq(path.size(), 1, "空地上直接走直線")
	assert_eq(path[0], Vector2(-3.0, 4.3), "終點就是點擊位置（不對齊格子）")


func test_detours_around_wall() -> void:
	var map: ArenaMap = _make_wall_map()
	var finder: GridPathFinder = GridPathFinder.new(map, RADIUS, MARGIN)
	var from: Vector2 = Vector2(-5.0, -5.0)
	var goal: Vector2 = Vector2(5.0, -5.0)
	var path: PackedVector2Array = finder.find_path(from, goal)
	assert_gt(path.size(), 1, "需要轉折")
	assert_eq(path[-1], goal, "終點是點擊位置")
	_assert_path_walkable(map, from, path)
	var lowest: float = -INF
	for point: Vector2 in path:
		lowest = maxf(lowest, point.y)
	assert_gt(lowest, 6.0, "從牆的下方繞過")
	# 最短路徑繞過外擴後的牆角 (±1.45, 6.45)：2 × √(3.55² + 11.45²) + 2.9 ≈ 26.9。
	assert_lt(_path_length(from, path), 28.0, "路徑經過拉直，沒有明顯繞遠")
	assert_lt(path.size(), 6, "拉直後只剩少數轉折點")


func test_goal_inside_obstacle_moves_to_nearest_open_cell() -> void:
	var map: ArenaMap = _make_wall_map()
	var finder: GridPathFinder = GridPathFinder.new(map, RADIUS, MARGIN)
	var path: PackedVector2Array = finder.find_path(Vector2(-5.0, 0.0), Vector2(0.2, 0.0))
	assert_false(path.is_empty(), "點在牆裡仍有路徑")
	var end: Vector2 = path[-1]
	assert_false(map.overlaps_circle(end, RADIUS), "終點不在障礙物裡")
	assert_lt(end.distance_to(Vector2(0.2, 0.0)), 2.5, "終點在點擊位置附近")


func test_goal_outside_map_is_clamped() -> void:
	var map: ArenaMap = _make_wall_map()
	var finder: GridPathFinder = GridPathFinder.new(map, RADIUS, MARGIN)
	var path: PackedVector2Array = finder.find_path(Vector2(-5.0, 0.0), Vector2(-40.0, 0.0))
	assert_eq(path.size(), 1, "朝地圖外點擊：直線走到邊界")
	assert_almost_eq(path[0].x, -15.0 + RADIUS, EPSILON, "終點夾在邊界內")


func test_unreachable_goal_walks_to_closest_reachable_point() -> void:
	# 把牆的缺口堵起來：右半邊到不了。
	var map: ArenaMap = _make_wall_map()
	map.add_box(Rect2(-1.0, 6.0, 2.0, 4.0))
	var finder: GridPathFinder = GridPathFinder.new(map, RADIUS, MARGIN)
	var from: Vector2 = Vector2(-5.0, 0.0)
	var path: PackedVector2Array = finder.find_path(from, Vector2(5.0, 0.0))
	assert_false(path.is_empty(), "到不了時仍走到最接近的地方")
	assert_lt(path[-1].x, 0.0, "停在牆的左側")
	assert_gt(path[-1].x, -3.0, "盡量靠近目標")
	_assert_path_walkable(map, from, path)


func test_corner_cutting_is_not_allowed() -> void:
	# 兩個方塊只在角上相接，中間沒有縫：不能斜著穿過。
	var map: ArenaMap = ArenaMap.new()
	map.bounds = Rect2(-10.0, -10.0, 20.0, 20.0)
	map.add_box(Rect2(-4.0, -4.0, 4.0, 4.0))
	map.add_box(Rect2(0.0, 0.0, 4.0, 4.0))
	var finder: GridPathFinder = GridPathFinder.new(map, RADIUS, MARGIN)
	var from: Vector2 = Vector2(2.0, -2.0)
	var path: PackedVector2Array = finder.find_path(from, Vector2(-2.0, 2.0))
	assert_false(path.is_empty(), "有路徑")
	_assert_path_walkable(map, from, path)
	assert_gt(_path_length(from, path), 8.0, "繞過方塊而不是從相接的角穿過")


func test_nearest_open_cell() -> void:
	var map: ArenaMap = _make_wall_map()
	var finder: GridPathFinder = GridPathFinder.new(map, RADIUS, MARGIN)
	var clicked: Vector2 = Vector2(0.4, 0.5)
	var inside: Vector2i = map.cell_of(clicked)
	assert_false(finder.is_cell_open(inside), "牆內的格子不可走")
	var open: Vector2i = finder.nearest_open_cell(inside, clicked)
	assert_true(finder.is_cell_open(open), "找到可走的格子")
	assert_eq(open.y, inside.y, "往最近的一側找（水平方向）")
	assert_gt(map.cell_center(open).x, 0.0, "點擊位置偏右，所以找右側")
