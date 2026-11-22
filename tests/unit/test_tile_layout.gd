extends GutTest
## 格子版面（WP6.3，core/tile_layout.gd）：字元格子 → 合併的方塊與裝飾點；ArenaMap 讀 layout.tiles；
## 正式地圖的 tiles 範圍與邊界一致。

const DEEPS: String = "map_nidavellir_deeps"


func _data(rows: Array) -> Dictionary:
	return {
		"origin": [-4.0, -2.0],
		"size": 2.0,
		"solid": {"#": {"kind": "rock", "height": 3.0}, "C": {"kind": "cart", "height": 1.0}},
		"decor": {"*": "lamp", "=": "rail"},
		"rows": rows,
	}


func test_merges_runs_into_rectangles() -> void:
	# ####
	# #..C
	# #*=C
	var layout: TileLayout = TileLayout.from_data(_data(["####", "#..C", "#*=C"]))
	assert_eq(layout.area, Rect2(-4.0, -2.0, 8.0, 6.0), "格子範圍")
	assert_almost_eq(layout.tile_size, 2.0, 0.001, "格寬")
	# 岩壁：第一列整列一塊，左欄往下兩格一塊；礦車兩格一塊。
	assert_eq(layout.rects.size(), 3, "合併成 3 塊")
	assert_eq(layout.rects[0], Rect2(-4.0, -2.0, 8.0, 2.0), "第一列的岩壁")
	assert_eq(layout.rects[1], Rect2(-4.0, 0.0, 2.0, 4.0), "左欄的岩壁")
	assert_eq(layout.kinds[0], "rock", "種類")
	assert_almost_eq(layout.heights[0], 3.0, 0.001, "高度")
	var cart: int = layout.kinds.find("cart")
	assert_eq(layout.rects[cart], Rect2(2.0, 0.0, 2.0, 4.0), "礦車兩格合成一塊")
	assert_almost_eq(layout.heights[cart], 1.0, 0.001, "礦車較矮")
	assert_eq(layout.decor_points("lamp"), PackedVector2Array([Vector2(-1.0, 3.0)]), "礦燈在格子中心")
	assert_eq(layout.decor_points("rail"), PackedVector2Array([Vector2(1.0, 3.0)]), "軌道")
	assert_eq(layout.decor_points("nothing").size(), 0, "沒有的裝飾是空的")


func test_block_merges_down_when_whole_row_matches() -> void:
	var layout: TileLayout = TileLayout.from_data(_data(["##.", "##.", "#.."]))
	assert_eq(layout.rects.size(), 2, "2 × 2 一塊 + 左下一格")
	assert_eq(layout.rects[0], Rect2(-4.0, -2.0, 4.0, 4.0), "2 × 2")
	assert_eq(layout.rects[1], Rect2(-4.0, 2.0, 2.0, 2.0), "左下")


func test_uneven_rows_are_rejected() -> void:
	var layout: TileLayout = TileLayout.from_data(_data(["###", "##"]))
	assert_push_error("一樣長")
	assert_eq(layout.rects.size(), 0, "格式錯誤時沒有方塊")


func test_arena_map_reads_tiles() -> void:
	var map: ArenaMap = (
		ArenaMap
		. from_layout(
			{
				"bounds": {"min": [-4.0, -2.0], "max": [4.0, 4.0]},
				"cell_size": 1.0,
				"spawn": [0.0, 2.0],
				"obstacles":
				[{"shape": "box", "center": [0.0, 0.0], "size": [1.0, 1.0], "height": 1.0}],
				"tiles": _data(["####", "#..C", "#*=C"]),
			}
		)
	)
	assert_eq(map.boxes.size(), 4, "obstacles 1 塊 + tiles 3 塊")
	assert_eq(map.box_kinds[0], "", "obstacles 沒寫 kind")
	assert_has(map.box_kinds, "cart", "tiles 的種類")
	assert_true(map.overlaps_circle(Vector2(3.0, 1.0), 0.3), "礦車擋路")
	assert_false(map.overlaps_circle(Vector2(-1.0, 3.0), 0.3), "礦燈不擋路")
	assert_false(map.overlaps_circle(Vector2(1.0, 3.0), 0.3), "軌道不擋路")
	assert_not_null(map.tiles, "保留解析結果給顯示用")


func test_deeps_tiles_cover_bounds() -> void:
	var layout: Dictionary = GameData.get_map(DEEPS).get("layout", {})
	var map: ArenaMap = ArenaMap.from_layout(layout)
	assert_not_null(map.tiles, "礦坑用格子描述")
	assert_eq(map.tiles.area, map.bounds, "格子範圍 = 地圖邊界")
	assert_gt(map.tiles.decor_points("lamp").size(), 10, "有礦燈")
	assert_gt(map.tiles.decor_points("rail").size(), 50, "有礦車軌道")
	assert_has(map.box_kinds, "cart", "有廢棄礦車")
	assert_eq(map.spawn_attempts, 16, "室內地圖的生成點多抽幾次")
	assert_eq(
		(
			ArenaMap
			. from_layout(GameData.get_map("map_ashen_marches").get("layout", {}))
			. spawn_attempts
		),
		0,
		"灰燼原野照 balance.json"
	)
	# 方塊數量和灰燼原野同一個量級（碰撞與視線逐一掃方塊）。
	assert_lt(map.boxes.size(), 100, "合併後 %d 塊" % map.boxes.size())
	gut.p("礦坑：%d 個方塊" % map.boxes.size())


## 索引版的圓重疊與線段檢查（WP6.3）與逐一檢查的結果完全相同：兩張正式地圖各抽一萬組。
## 半徑或線段超過索引 reach 的那些會退回逐一檢查，也一起抽到。
func test_indexed_queries_match_linear() -> void:
	var reach: float = 1.75
	var rng: Rng = Rng.new(6303)
	for map_id: String in ["map_ashen_marches", DEEPS]:
		var map: ArenaMap = ArenaMap.from_layout(GameData.get_map(map_id).get("layout", {}))
		map.build_obstacle_index(reach)
		var circle_mismatch: int = 0
		var segment_mismatch: int = 0
		var blocked: int = 0
		for k: int in 10000:
			var point: Vector2 = Vector2(
				rng.randf_range(map.bounds.position.x - 1.0, map.bounds.end.x + 1.0),
				rng.randf_range(map.bounds.position.y - 1.0, map.bounds.end.y + 1.0)
			)
			var radius: float = rng.randf_range(0.0, 2.0)
			var linear: bool = map.overlaps_circle(point, radius)
			blocked += 1 if linear else 0
			if map.overlaps_circle_indexed(point, radius) != linear:
				circle_mismatch += 1
			var step: Vector2 = Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, 1.5)
			var thin: float = rng.randf_range(0.0, 0.5)
			if (
				map.segment_clear_indexed(point, point + step, thin)
				!= map.segment_clear(point, point + step, thin)
			):
				segment_mismatch += 1
		assert_eq(circle_mismatch, 0, "%s：圓重疊一致" % map_id)
		assert_eq(segment_mismatch, 0, "%s：線段檢查一致" % map_id)
		assert_gt(blocked, 500, "%s：有足夠多的樣本碰到障礙物（%d）" % [map_id, blocked])
