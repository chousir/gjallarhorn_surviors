extends GutTest
## core/spatial_hash.gd：空間雜湊格的重建與圓形查詢。

const BOUNDS: Rect2 = Rect2(-20.0, -10.0, 40.0, 20.0)
const CELL: float = 2.0


func _random_points(count: int, seed_value: int, area: Rect2) -> PackedVector2Array:
	var rng: Rng = Rng.new(seed_value)
	var points: PackedVector2Array = []
	for index: int in count:
		points.append(
			Vector2(
				rng.randf_range(area.position.x, area.end.x),
				rng.randf_range(area.position.y, area.end.y)
			)
		)
	return points


func _brute_force(points: PackedVector2Array, center: Vector2, radius: float) -> Array[int]:
	var result: Array[int] = []
	for index: int in points.size():
		if points[index].distance_to(center) <= radius:
			result.append(index)
	return result


func _sorted(items: PackedInt32Array) -> Array[int]:
	var result: Array[int] = []
	result.assign(items)
	result.sort()
	return result


func test_query_matches_brute_force() -> void:
	var points: PackedVector2Array = _random_points(400, 1, BOUNDS)
	var hash: SpatialHash = SpatialHash.new(BOUNDS, CELL)
	hash.rebuild(points, points.size())
	var centers: PackedVector2Array = _random_points(60, 2, BOUNDS.grow(3.0))
	var found_any: int = 0
	for index: int in centers.size():
		var radius: float = 0.3 + float(index % 7) * 1.1
		var expected: Array[int] = _brute_force(points, centers[index], radius)
		found_any += expected.size()
		assert_eq(
			_sorted(hash.query_circle(centers[index], radius)),
			expected,
			"查詢 #%d（半徑 %.1f）與逐一比對的結果相同" % [index, radius]
		)
	assert_gt(found_any, 100, "測試資料有足夠的命中")


func test_every_item_is_linked_once_in_its_cell() -> void:
	var points: PackedVector2Array = _random_points(300, 3, BOUNDS)
	var hash: SpatialHash = SpatialHash.new(BOUNDS, CELL)
	hash.rebuild(points, points.size())
	var seen: PackedInt32Array = []
	seen.resize(points.size())
	for cell: int in hash.cell_head.size():
		var item: int = hash.cell_head[cell]
		while item != SpatialHash.EMPTY:
			seen[item] += 1
			assert_eq(hash.item_cells[item], cell, "項目記錄的格子與所在串列一致")
			assert_eq(hash.cell_index_of(points[item]), cell, "項目在自己位置所屬的格子裡")
			item = hash.next_item[item]
	for index: int in points.size():
		assert_eq(seen[index], 1, "項目 %d 恰好出現一次" % index)


func test_outer_ring_stays_empty() -> void:
	var points: PackedVector2Array = _random_points(300, 4, BOUNDS.grow(5.0))
	var hash: SpatialHash = SpatialHash.new(BOUNDS, CELL)
	hash.rebuild(points, points.size())
	for y: int in hash.height:
		for x: int in hash.width:
			if x == 0 or y == 0 or x == hash.width - 1 or y == hash.height - 1:
				assert_eq(hash.cell_head[y * hash.width + x], SpatialHash.EMPTY, "外圈是空的")


func test_points_outside_bounds_are_still_found() -> void:
	var points: PackedVector2Array = [Vector2(-30.0, 0.0), Vector2(25.0, 14.0), Vector2(0.0, 0.0)]
	var hash: SpatialHash = SpatialHash.new(BOUNDS, CELL)
	hash.rebuild(points, points.size())
	assert_eq(_sorted(hash.query_circle(Vector2(-29.0, 0.0), 2.0)), [0], "地圖左邊外面的點")
	assert_eq(_sorted(hash.query_circle(Vector2(25.0, 13.0), 2.0)), [1], "地圖右下角外面的點")
	assert_eq(_sorted(hash.query_circle(Vector2(0.0, 0.0), 100.0)), [0, 1, 2], "大範圍查詢全部找到")


func test_radius_is_inclusive() -> void:
	var points: PackedVector2Array = [Vector2(3.0, 0.0)]
	var hash: SpatialHash = SpatialHash.new(BOUNDS, CELL)
	hash.rebuild(points, 1)
	assert_eq(hash.query_circle(Vector2.ZERO, 3.0).size(), 1, "剛好在半徑上算在內")
	assert_eq(hash.query_circle(Vector2.ZERO, 2.99).size(), 0, "差一點就不算")


func test_rebuild_replaces_previous_content() -> void:
	var points: PackedVector2Array = _random_points(50, 5, BOUNDS)
	var hash: SpatialHash = SpatialHash.new(BOUNDS, CELL)
	hash.rebuild(points, points.size())
	assert_eq(hash.query_circle(Vector2.ZERO, 100.0).size(), 50, "全部 50 個")
	hash.rebuild(points, 10)
	assert_eq(hash.item_count, 10, "只取前 10 個")
	assert_eq(_sorted(hash.query_circle(Vector2.ZERO, 100.0)), range(10), "只剩前 10 個")
	hash.rebuild(points, 0)
	assert_eq(hash.query_circle(Vector2.ZERO, 100.0).size(), 0, "清空後查不到任何項目")


func test_query_uses_current_positions_for_distance() -> void:
	var points: PackedVector2Array = [Vector2(1.0, 1.0)]
	var hash: SpatialHash = SpatialHash.new(BOUNDS, CELL)
	hash.rebuild(points, 1)
	# 同一格內移動：分格不變，距離判定用新位置。
	points[0] = Vector2(1.9, 1.0)
	assert_eq(hash.query_circle(Vector2(1.0, 1.0), 0.5).size(), 0, "移開後查不到")
	assert_eq(hash.query_circle(Vector2(1.9, 1.0), 0.5).size(), 1, "在新位置查得到")
