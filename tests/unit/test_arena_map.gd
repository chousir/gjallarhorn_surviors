extends GutTest
## core/arena_map.gd：地圖資料解析、可行走格、圓形碰撞（沿牆滑動、不卡角）、線段檢查。

const EPSILON: float = 0.001
const RADIUS: float = 0.5


## 20×20 的小地圖：中間一個方塊 (−2, −2)～(2, 2)，右上一根圓柱。
func _make_map() -> ArenaMap:
	return (
		ArenaMap
		. from_layout(
			{
				"bounds": {"min": [-10.0, -10.0], "max": [10.0, 10.0]},
				"cell_size": 1.0,
				"spawn": [-6.0, 0.0],
				"obstacles":
				[
					{"shape": "box", "center": [0.0, 0.0], "size": [4.0, 4.0], "height": 2.0},
					{"shape": "cylinder", "center": [6.0, -6.0], "radius": 1.5, "height": 3.0},
				],
			}
		)
	)


func test_from_layout_parses_fields() -> void:
	var map: ArenaMap = _make_map()
	assert_eq(map.bounds, Rect2(-10.0, -10.0, 20.0, 20.0), "邊界")
	assert_eq(map.spawn, Vector2(-6.0, 0.0), "出生點")
	assert_eq(map.boxes.size(), 1, "方塊數")
	assert_eq(map.boxes[0], Rect2(-2.0, -2.0, 4.0, 4.0), "方塊範圍由中心與尺寸換算")
	assert_eq(map.circle_centers.size(), 1, "圓柱數")
	assert_almost_eq(map.circle_radii[0], 1.5, EPSILON, "圓柱半徑")
	assert_eq(map.grid_size(), Vector2i(20, 20), "格數")


func test_cell_conversion() -> void:
	var map: ArenaMap = _make_map()
	assert_eq(map.cell_of(Vector2(-10.0, -10.0)), Vector2i(0, 0), "左上角")
	assert_eq(map.cell_of(Vector2(0.5, 0.5)), Vector2i(10, 10), "中央")
	assert_eq(map.cell_of(Vector2(999.0, -999.0)), Vector2i(19, 0), "超出地圖夾到邊緣格")
	assert_eq(map.cell_center(Vector2i(10, 10)), Vector2(0.5, 0.5), "格中心")


func test_blocked_cells_are_inflated_by_radius() -> void:
	var map: ArenaMap = _make_map()
	var blocked: PackedByteArray = map.build_blocked_cells(RADIUS)
	var width: int = map.grid_size().x
	# 格 (12, 10) 中心 (2.5, 0.5)：離方塊右緣 0.5，剛好放不下半徑 0.5 → 不擋（< 才算重疊）。
	assert_eq(blocked[10 * width + 12], 0, "離方塊恰好一個半徑的格子可走")
	# 格 (11, 10) 中心 (1.5, 0.5) 在方塊內。
	assert_eq(blocked[10 * width + 11], 1, "方塊內的格子擋住")
	var wider: PackedByteArray = map.build_blocked_cells(RADIUS + 0.05)
	assert_eq(wider[10 * width + 12], 1, "加上邊距後，貼著方塊的格子擋住")
	assert_eq(blocked[0], 0, "邊緣格中心離邊界恰好一個半徑：可走")
	assert_eq(blocked[19 * width + 19], 0, "四邊一致（右下角同樣可走）")
	assert_eq(wider[0], 1, "加上邊距後，邊緣格擋住")
	assert_eq(blocked[1 * width + 1], 0, "離邊界夠遠的格子可走")
	# 圓柱 (6, −6) 半徑 1.5 + 0.5：格 (16, 4) 中心 (6.5, −5.5) 在範圍內。
	assert_eq(blocked[4 * width + 16], 1, "圓柱外擴範圍內的格子擋住")


func test_overlap_and_contact() -> void:
	var map: ArenaMap = _make_map()
	assert_true(map.overlaps_circle(Vector2(2.3, 0.0), RADIUS), "與方塊重疊")
	assert_false(map.overlaps_circle(Vector2(2.5, 0.0), RADIUS), "剛好貼著方塊不算重疊")
	assert_true(map.overlaps_circle(Vector2(9.7, 5.0), RADIUS), "超出地圖算重疊")
	assert_false(map.overlaps_circle(Vector2(-6.0, 0.0), RADIUS), "空地")


func test_resolve_pushes_out_along_normal() -> void:
	var map: ArenaMap = _make_map()
	var pushed: Vector2 = map.resolve_circle(Vector2(2.2, 1.0), RADIUS)
	assert_almost_eq(pushed.x, 2.5, EPSILON, "從方塊右面推出")
	assert_almost_eq(pushed.y, 1.0, EPSILON, "沿面方向不變（滑動）")
	var from_center: Vector2 = map.resolve_circle(Vector2(1.9, 0.3), RADIUS)
	assert_almost_eq(from_center.x, 2.5, EPSILON, "圓心在方塊內時從最近的一面推出")
	var corner: Vector2 = map.resolve_circle(Vector2(2.2, 2.2), RADIUS)
	assert_almost_eq(corner.distance_to(Vector2(2.0, 2.0)), RADIUS, EPSILON, "角落沿對角線推出")
	assert_false(map.overlaps_circle(corner, RADIUS), "推出後不再重疊")


func test_resolve_clamps_to_bounds() -> void:
	var map: ArenaMap = _make_map()
	assert_eq(map.resolve_circle(Vector2(12.0, -15.0), RADIUS), Vector2(9.5, -9.5), "夾在地圖內")


func test_slide_along_wall() -> void:
	# 貼著方塊右面，往左上斜走：x 不得穿牆，z 照樣前進。
	var map: ArenaMap = _make_map()
	var position: Vector2 = Vector2(2.5, 1.5)
	var step: Vector2 = Vector2(-1.0, -1.0).normalized() * 0.05
	for i: int in 20:
		position = map.resolve_circle(position + step, RADIUS)
	assert_almost_eq(position.x, 2.5, EPSILON, "沒有穿進方塊")
	assert_almost_eq(position.y, 1.5 + 20.0 * step.y, EPSILON, "沿牆面方向持續前進")


func test_slide_past_corner_without_snagging() -> void:
	# 沿方塊下緣往右滑，同時往牆裡壓：越過角之後應該繼續往右，不會卡在角上。
	var map: ArenaMap = _make_map()
	var position: Vector2 = Vector2(0.0, 2.5)
	var step: Vector2 = Vector2(1.0, -0.4).normalized() * 0.05
	for i: int in 200:
		position = map.resolve_circle(position + step, RADIUS)
		assert_false(map.overlaps_circle(position, RADIUS), "第 %d 步不重疊" % i)
	assert_gt(position.x, 4.0, "越過方塊右下角後繼續前進")


func test_segment_clear() -> void:
	var map: ArenaMap = _make_map()
	assert_false(map.segment_clear(Vector2(-6.0, 0.0), Vector2(6.0, 0.0), RADIUS), "穿過方塊")
	assert_false(map.segment_clear(Vector2(-6.0, 2.3), Vector2(6.0, 2.3), RADIUS), "擦過方塊邊緣")
	assert_true(map.segment_clear(Vector2(-6.0, 2.5), Vector2(6.0, 2.5), RADIUS), "剛好貼著方塊通過")
	assert_false(map.segment_clear(Vector2(3.0, -8.0), Vector2(8.0, -3.0), RADIUS), "穿過圓柱")
	assert_true(map.segment_clear(Vector2(-8.0, -8.0), Vector2(-8.0, 8.0), RADIUS), "空地直線")
	assert_false(map.segment_clear(Vector2(-8.0, 0.0), Vector2(-9.8, 0.0), RADIUS), "終點出界")
	# 對角線經過方塊角外側：最近距離為角到線段的距離。
	assert_false(map.segment_clear(Vector2(4.0, 0.0), Vector2(0.0, 4.0), RADIUS), "經過方塊角太近")
	assert_true(map.segment_clear(Vector2(5.0, 0.0), Vector2(0.0, 5.0), RADIUS), "離方塊角夠遠")


func test_unknown_shape_reports_error() -> void:
	var map: ArenaMap = (
		ArenaMap
		. from_layout(
			{
				"bounds": {"min": [0.0, 0.0], "max": [4.0, 4.0]},
				"cell_size": 1.0,
				"spawn": [1.0, 1.0],
				"obstacles": [{"shape": "cone", "center": [1.0, 1.0]}],
			}
		)
	)
	assert_push_error("不認得的障礙物形狀")
	assert_eq(map.boxes.size() + map.circle_centers.size(), 0, "不認得的形狀不加入")


# ---- 障礙物索引 ----


func test_indexed_resolve_matches_full_resolve() -> void:
	var map: ArenaMap = _make_map()
	map.build_obstacle_index(1.0)
	var rng: Rng = Rng.new(7)
	var pushed: int = 0
	for index: int in 3000:
		var point: Vector2 = Vector2(rng.randf_range(-12.0, 12.0), rng.randf_range(-12.0, 12.0))
		var radius: float = rng.randf_range(0.2, 1.0)
		var expected: Vector2 = map.resolve_circle(point, radius)
		var actual: Vector2 = map.resolve_circle_indexed(point, radius)
		if expected != point:
			pushed += 1
		if not actual.is_equal_approx(expected):
			fail_test("點 %s 半徑 %.2f：索引版 %s，完整版 %s" % [point, radius, actual, expected])
			return
	assert_gt(pushed, 500, "有足夠多的點需要被推開（%d）" % pushed)


func test_near_cells_cover_every_cell_that_can_touch_an_obstacle() -> void:
	var map: ArenaMap = _make_map()
	var reach: float = 0.8
	map.build_obstacle_index(reach)
	var near: PackedByteArray = map.obstacle_near_cells()
	var size: Vector2i = map.grid_size()
	assert_eq(near.size(), size.x * size.y, "每格一個旗標")
	var rng: Rng = Rng.new(8)
	var skipped: int = 0
	for index: int in 3000:
		var point: Vector2 = Vector2(rng.randf_range(-9.9, 9.9), rng.randf_range(-9.9, 9.9))
		var cell: Vector2i = map.cell_of(point)
		if near[cell.y * size.x + cell.x] != 0:
			continue
		skipped += 1
		# 標成「不必檢查」的格子裡，任何位置放半徑 reach 的圓都不會碰到障礙物或邊界。
		if map.resolve_circle(point, reach) != point:
			fail_test("格 %s 標成不必檢查，但 %s 會碰到障礙物" % [cell, point])
			return
	assert_gt(skipped, 500, "空曠處的格子不必檢查（%d）" % skipped)
	var beside_box: Vector2i = map.cell_of(Vector2(2.5, 0.5))
	var at_edge: Vector2i = map.cell_of(Vector2(9.5, 3.5))
	assert_eq(near[beside_box.y * size.x + beside_box.x], 1, "方塊旁邊要檢查")
	assert_eq(near[at_edge.y * size.x + at_edge.x], 1, "地圖邊緣要檢查")
