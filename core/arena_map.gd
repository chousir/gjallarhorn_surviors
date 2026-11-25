class_name ArenaMap
extends RefCounted
## 戰鬥地圖的邏輯描述：邊界、障礙物、可行走格，以及圓形碰撞與線段檢查。
##
## 座標一律是 XZ 平面的 Vector2(x, z)。障礙物只有兩種：軸對齊方塊與圓柱。
## 由 data/world/maps/<id>.json 的 layout 建立（見 from_layout），邏輯與顯示共用同一份資料。
## layout 可以同時有 obstacles（逐一寫的方塊與圓柱）與 tiles（字元格子，見 TileLayout；室內地圖的牆體）。
## 不依賴場景樹，可在 headless 測試中直接使用。

const SHAPE_BOX: String = "box"
const SHAPE_CYLINDER: String = "cylinder"
## 推出障礙物的反覆次數（同時碰到多個障礙物時需要多次）。
const RESOLVE_ITERATIONS: int = 4
## 「剛好貼著」不算重疊的容許誤差，避免浮點誤差讓貼牆的位置被判為卡在障礙物裡。
const CONTACT_EPSILON: float = 0.001

## 地圖範圍（position = 最小角，end = 最大角）。
var bounds: Rect2 = Rect2()
## 可行走格的格寬（世界單位）。
var cell_size: float = 1.0
## 玩家出生點。
var spawn: Vector2 = Vector2.ZERO
## 生成點最少抽幾次（layout.spawn_attempts；0 = 照平衡區段 spawner.placement_attempts）。
## 室內地圖牆多，畫面外環帶上的點常壓到岩壁或路徑太遠，要多抽幾次。
var spawn_attempts: int = 0
## 方塊障礙物（XZ 平面的矩形）與高度。
var boxes: Array[Rect2] = []
var box_heights: PackedFloat32Array = []
## 方塊的種類（只給顯示選外觀：obstacles 的 kind，或 tiles 的 solid 裡的 kind；沒寫時是空字串）。
var box_kinds: PackedStringArray = []
## tiles 的解析結果（沒有 tiles 時是 null）；裝飾（礦車軌道、礦燈）給顯示用。
var tiles: TileLayout
## 圓柱障礙物的圓心、半徑、高度。
var circle_centers: PackedVector2Array = []
var circle_radii: PackedFloat32Array = []
var circle_heights: PackedFloat32Array = []

# 障礙物索引（見 build_obstacle_index）：每格附近的障礙物清單，以「起點陣列 + 項目陣列」儲存。
# 第 c 格的清單是 _index_items[_index_start[c] ..< _index_start[c + 1]]；
# 項目是障礙物編號，方塊在前（0 ..< boxes.size()），之後是圓柱。
var _index_start: PackedInt32Array = []
var _index_items: PackedInt32Array = []
var _index_near: PackedByteArray = []
var _index_size: Vector2i = Vector2i.ZERO
## 建立索引時的 reach（查詢的半徑加上線段長度不超過它，才能只看一格的清單）。
var _index_reach: float = 0.0


## 由地圖檔的 layout 物件建立。欄位不齊時回報錯誤並盡量沿用預設值。
static func from_layout(layout: Dictionary) -> ArenaMap:
	var map: ArenaMap = ArenaMap.new()
	var bounds_data: Dictionary = layout.get("bounds", {})
	var min_corner: Vector2 = _to_vector2(bounds_data.get("min", []))
	var max_corner: Vector2 = _to_vector2(bounds_data.get("max", []))
	map.bounds = Rect2(min_corner, max_corner - min_corner)
	map.cell_size = float(layout.get("cell_size", 1.0))
	map.spawn = _to_vector2(layout.get("spawn", []))
	map.spawn_attempts = int(layout.get("spawn_attempts", 0))
	var obstacles: Array = layout.get("obstacles", [])
	for entry: Variant in obstacles:
		var obstacle: Dictionary = entry
		var center: Vector2 = _to_vector2(obstacle.get("center", []))
		var height: float = float(obstacle.get("height", 1.0))
		match str(obstacle.get("shape", "")):
			SHAPE_BOX:
				var size: Vector2 = _to_vector2(obstacle.get("size", []))
				map.add_box(Rect2(center - size * 0.5, size), height, str(obstacle.get("kind", "")))
			SHAPE_CYLINDER:
				map.add_circle(center, float(obstacle.get("radius", 0.0)), height)
			_:
				push_error("[ArenaMap] 不認得的障礙物形狀：%s" % obstacle.get("shape"))
	if layout.has("tiles"):
		map.tiles = TileLayout.from_data(layout["tiles"])
		for k: int in map.tiles.rects.size():
			map.add_box(map.tiles.rects[k], map.tiles.heights[k], map.tiles.kinds[k])
	return map


func add_box(rect: Rect2, height: float = 1.0, kind: String = "") -> void:
	boxes.append(rect)
	box_heights.append(height)
	box_kinds.append(kind)


func add_circle(center: Vector2, radius: float, height: float = 1.0) -> void:
	circle_centers.append(center)
	circle_radii.append(radius)
	circle_heights.append(height)


# ---- 格子 ----


## 可行走格的格數（寬 × 高）。
func grid_size() -> Vector2i:
	return Vector2i(ceili(bounds.size.x / cell_size), ceili(bounds.size.y / cell_size))


## 位置所在的格子（超出地圖時夾到最近的邊緣格）。
func cell_of(point: Vector2) -> Vector2i:
	var size: Vector2i = grid_size()
	var local: Vector2 = (point - bounds.position) / cell_size
	return Vector2i(clampi(floori(local.x), 0, size.x - 1), clampi(floori(local.y), 0, size.y - 1))


func cell_center(cell: Vector2i) -> Vector2:
	return bounds.position + (Vector2(cell) + Vector2(0.5, 0.5)) * cell_size


## 依半徑 agent_radius 的圓形單位，算出每一格能不能站（格中心放得下該圓才可行走）。
## 回傳長度為 格寬 × 格高 的陣列，索引 = y × 格寬 + x，1 = 擋住、0 = 可行走。
func build_blocked_cells(agent_radius: float) -> PackedByteArray:
	var size: Vector2i = grid_size()
	var blocked: PackedByteArray = []
	blocked.resize(size.x * size.y)
	var inner: Rect2 = bounds.grow(-agent_radius)
	for y: int in size.y:
		for x: int in size.x:
			if not _within(cell_center(Vector2i(x, y)), inner):
				blocked[y * size.x + x] = 1
	# 每個障礙物只檢查它外擴後涵蓋的格子。
	for rect: Rect2 in boxes:
		_mark_blocked(blocked, rect.grow(agent_radius), _box_tester(rect, agent_radius))
	for i: int in circle_centers.size():
		var reach: float = circle_radii[i] + agent_radius
		var area: Rect2 = Rect2(
			circle_centers[i] - Vector2(reach, reach), Vector2(reach, reach) * 2.0
		)
		_mark_blocked(blocked, area, _circle_tester(circle_centers[i], reach))
	return blocked


# ---- 碰撞 ----


## 半徑 radius 的圓放在 point 是否與任何障礙物重疊（剛好貼著不算），或超出地圖。
func overlaps_circle(point: Vector2, radius: float) -> bool:
	if not _within(point, bounds.grow(-radius + CONTACT_EPSILON)):
		return true
	for rect: Rect2 in boxes:
		if _distance_to_rect(point, rect) < radius - CONTACT_EPSILON:
			return true
	for i: int in circle_centers.size():
		if point.distance_to(circle_centers[i]) < circle_radii[i] + radius - CONTACT_EPSILON:
			return true
	return false


## 把圓推出所有障礙物並夾在地圖內，回傳修正後的位置。
## 只沿接觸面的法線推開，所以斜向撞牆時會沿牆滑動；繞過方塊的角時法線連續變化，不會卡角。
func resolve_circle(point: Vector2, radius: float) -> Vector2:
	var result: Vector2 = clamp_to_bounds(point, radius)
	for iteration: int in RESOLVE_ITERATIONS:
		var moved: bool = false
		for rect: Rect2 in boxes:
			var pushed: Vector2 = _push_out_of_rect(result, rect, radius)
			if pushed != result:
				result = pushed
				moved = true
		for i: int in circle_centers.size():
			var pushed: Vector2 = _push_out_of_circle(
				result, circle_centers[i], circle_radii[i] + radius
			)
			if pushed != result:
				result = pushed
				moved = true
		result = clamp_to_bounds(result, radius)
		if not moved:
			break
	return result


## 把圓心夾在地圖內（圓不超出邊界）。
func clamp_to_bounds(point: Vector2, radius: float) -> Vector2:
	var inner: Rect2 = bounds.grow(-radius)
	return point.clamp(inner.position, inner.end)


## 半徑 radius 的圓沿線段 a → b 移動時，是否完全不碰到障礙物也不出界。
func segment_clear(a: Vector2, b: Vector2, radius: float) -> bool:
	var inner: Rect2 = bounds.grow(-radius + CONTACT_EPSILON)
	if not _within(a, inner) or not _within(b, inner):
		return false
	var limit: float = radius - CONTACT_EPSILON
	var swept: Rect2 = Rect2(a, Vector2.ZERO).expand(b).grow(radius)
	for rect: Rect2 in boxes:
		if swept.intersects(rect) and _segment_rect_distance(a, b, rect) < limit:
			return false
	for i: int in circle_centers.size():
		var closest: Vector2 = Geometry2D.get_closest_point_to_segment(circle_centers[i], a, b)
		if closest.distance_to(circle_centers[i]) < circle_radii[i] + limit:
			return false
	return true


# ---- 視線（D-10） ----
# 所有障礙物都擋視線，不分高矮；剛好擦過障礙物表面不算擋住；不檢查地圖邊界。
# （segment_clear 的半徑為 0 時，「穿過方塊」的距離 0 不小於 −CONTACT_EPSILON，偵測不到方塊，
# 所以視線另外寫。）


## 從 a 是否看得到 b（線段 a → b 不穿過任何障礙物）。
func line_of_sight(a: Vector2, b: Vector2) -> bool:
	var swept: Rect2 = Rect2(a, Vector2.ZERO).expand(b)
	for rect: Rect2 in boxes:
		var inner: Rect2 = rect.grow(-CONTACT_EPSILON)
		if swept.intersects(inner, true) and _segment_rect_enter(a, b, inner) >= 0.0:
			return false
	for i: int in circle_centers.size():
		var reach: float = circle_radii[i] - CONTACT_EPSILON
		if _segment_circle_enter(a, b, circle_centers[i], reach) >= 0.0:
			return false
	return true


## 從 a 往 b 看，視線第一次碰到障礙物的位置；一路看得到時回傳 b。
func sight_end(a: Vector2, b: Vector2) -> Vector2:
	var first: float = 1.0
	var swept: Rect2 = Rect2(a, Vector2.ZERO).expand(b)
	for rect: Rect2 in boxes:
		var inner: Rect2 = rect.grow(-CONTACT_EPSILON)
		if swept.intersects(inner, true):
			var t: float = _segment_rect_enter(a, b, inner)
			if t >= 0.0:
				first = minf(first, t)
	for i: int in circle_centers.size():
		var t: float = _segment_circle_enter(
			a, b, circle_centers[i], circle_radii[i] - CONTACT_EPSILON
		)
		if t >= 0.0:
			first = minf(first, t)
	return a + (b - a) * first


## 以 center 為圓心、半徑 radius 的圓內（含圓周）有沒有任何障礙物（不看地圖邊界）。
## 沒有時，圓內任兩點之間一定看得到，範圍類技能可以略過逐一的視線檢查。
func obstacle_within(center: Vector2, radius: float) -> bool:
	for rect: Rect2 in boxes:
		if _distance_to_rect(center, rect) <= radius:
			return true
	for i: int in circle_centers.size():
		if center.distance_to(circle_centers[i]) <= circle_radii[i] + radius:
			return true
	return false


# ---- 障礙物索引（大量單位用） ----


## 建立障礙物索引：記下每一格附近有哪些障礙物，之後 resolve_circle_indexed 只檢查那幾個，
## 不必每次掃過全部障礙物（怪群每幀要查數百次）。
## reach：之後會查詢的最大圓半徑，加上單位在兩次查詢之間可能移動的距離。
## 新增或移動障礙物後要重建。
func build_obstacle_index(reach: float) -> void:
	var size: Vector2i = grid_size()
	_index_size = size
	_index_reach = reach
	var cell_count: int = size.x * size.y
	var areas: Array[Rect2] = []
	for rect: Rect2 in boxes:
		areas.append(rect.grow(reach))
	for i: int in circle_centers.size():
		var extent: float = circle_radii[i] + reach
		areas.append(
			Rect2(circle_centers[i] - Vector2(extent, extent), Vector2(extent, extent) * 2.0)
		)
	# 第一遍數每格有幾個，第二遍填入。
	var counts: PackedInt32Array = []
	counts.resize(cell_count)
	for area: Rect2 in areas:
		var first: Vector2i = cell_of(area.position)
		var last: Vector2i = cell_of(area.end)
		for y: int in range(first.y, last.y + 1):
			for x: int in range(first.x, last.x + 1):
				counts[y * size.x + x] += 1
	_index_start.resize(cell_count + 1)
	var total: int = 0
	for cell: int in cell_count:
		_index_start[cell] = total
		total += counts[cell]
	_index_start[cell_count] = total
	_index_items.resize(total)
	counts.fill(0)
	for obstacle: int in areas.size():
		var first: Vector2i = cell_of(areas[obstacle].position)
		var last: Vector2i = cell_of(areas[obstacle].end)
		for y: int in range(first.y, last.y + 1):
			for x: int in range(first.x, last.x + 1):
				var cell: int = y * size.x + x
				_index_items[_index_start[cell] + counts[cell]] = obstacle
				counts[cell] += 1
	# 需要檢查的格子：附近有障礙物，或離地圖邊界不到 reach。
	_index_near.resize(cell_count)
	var inner_first: Vector2i = cell_of(bounds.position + Vector2(reach, reach))
	var inner_last: Vector2i = cell_of(bounds.end - Vector2(reach, reach))
	for y: int in size.y:
		var edge_row: bool = y <= inner_first.y or y >= inner_last.y
		for x: int in size.x:
			var cell: int = y * size.x + x
			var near_edge: bool = edge_row or x <= inner_first.x or x >= inner_last.x
			_index_near[cell] = 1 if near_edge or counts[cell] > 0 else 0


## 每一格是否需要呼叫 resolve_circle_indexed（1 = 附近有障礙物或地圖邊界，0 = 不可能碰到）。
## 索引 = y × 格寬 + x。要先呼叫 build_obstacle_index。
func obstacle_near_cells() -> PackedByteArray:
	return _index_near


## 與 resolve_circle 相同，但只檢查 point 所在格附近的障礙物。要先呼叫 build_obstacle_index，
## 且 radius 不得超過建立索引時的 reach。
func resolve_circle_indexed(point: Vector2, radius: float) -> Vector2:
	var result: Vector2 = clamp_to_bounds(point, radius)
	var local: Vector2 = (result - bounds.position) / cell_size
	var index: int = (
		clampi(int(local.y), 0, _index_size.y - 1) * _index_size.x
		+ clampi(int(local.x), 0, _index_size.x - 1)
	)
	var from: int = _index_start[index]
	var to: int = _index_start[index + 1]
	if from == to:
		return result
	var box_count: int = boxes.size()
	for iteration: int in RESOLVE_ITERATIONS:
		var before: Vector2 = result
		for k: int in range(from, to):
			var obstacle: int = _index_items[k]
			if obstacle < box_count:
				result = _push_out_of_rect(result, boxes[obstacle], radius)
			else:
				var circle: int = obstacle - box_count
				result = _push_out_of_circle(
					result, circle_centers[circle], circle_radii[circle] + radius
				)
		result = clamp_to_bounds(result, radius)
		if result == before:
			break
	return result


## 與 overlaps_circle 相同，但只檢查 point 所在格附近的障礙物（室內地圖有上百個方塊，
## 生成點每次要抽好幾個位置）。沒有索引、或 radius 超過建立索引時的 reach，就照舊逐一檢查。
## 正確性：與圓重疊的障礙物，外擴 reach 後一定蓋住 point，所以一定在 point 那一格的清單裡。
func overlaps_circle_indexed(point: Vector2, radius: float) -> bool:
	if _index_start.is_empty() or radius > _index_reach:
		return overlaps_circle(point, radius)
	if not _within(point, bounds.grow(-radius + CONTACT_EPSILON)):
		return true
	var index: int = _index_cell(point)
	var box_count: int = boxes.size()
	for k: int in range(_index_start[index], _index_start[index + 1]):
		var obstacle: int = _index_items[k]
		if obstacle < box_count:
			if _distance_to_rect(point, boxes[obstacle]) < radius - CONTACT_EPSILON:
				return true
		else:
			var circle: int = obstacle - box_count
			if (
				point.distance_to(circle_centers[circle])
				< circle_radii[circle] + radius - CONTACT_EPSILON
			):
				return true
	return false


## 與 segment_clear 相同，但只檢查 b 所在格附近的障礙物（投射物每一步的移動很短）。
## 沒有索引、或線段長度 + radius 超過建立索引時的 reach，就照舊逐一檢查。
## 正確性：離線段不到 radius 的障礙物，離 b 不到「線段長度 + radius」≤ reach，所以在 b 那一格的清單裡。
func segment_clear_indexed(a: Vector2, b: Vector2, radius: float) -> bool:
	if _index_start.is_empty() or a.distance_to(b) + radius > _index_reach:
		return segment_clear(a, b, radius)
	var inner: Rect2 = bounds.grow(-radius + CONTACT_EPSILON)
	if not _within(a, inner) or not _within(b, inner):
		return false
	var limit: float = radius - CONTACT_EPSILON
	var swept: Rect2 = Rect2(a, Vector2.ZERO).expand(b).grow(radius)
	var index: int = _index_cell(b)
	var box_count: int = boxes.size()
	for k: int in range(_index_start[index], _index_start[index + 1]):
		var obstacle: int = _index_items[k]
		if obstacle < box_count:
			var rect: Rect2 = boxes[obstacle]
			if swept.intersects(rect) and _segment_rect_distance(a, b, rect) < limit:
				return false
		else:
			var circle: int = obstacle - box_count
			var center: Vector2 = circle_centers[circle]
			var closest: Vector2 = Geometry2D.get_closest_point_to_segment(center, a, b)
			if closest.distance_to(center) < circle_radii[circle] + limit:
				return false
	return true


# ---- 內部 ----


## 與 line_of_sight 相同，但只檢查 b 所在格附近的障礙物（投射物每一步的移動很短）。
## 沒有索引、或線段長度超過建立索引時的 reach，就照舊逐一檢查。
## 正確性：碰到線段的障礙物離 b 不到線段長度 ≤ reach，所以在 b 那一格的清單裡；結果與 line_of_sight 相同。
func line_of_sight_indexed(a: Vector2, b: Vector2) -> bool:
	if _index_start.is_empty() or a.distance_to(b) > _index_reach:
		return line_of_sight(a, b)
	var swept: Rect2 = Rect2(a, Vector2.ZERO).expand(b)
	var index: int = _index_cell(b)
	var box_count: int = boxes.size()
	for k: int in range(_index_start[index], _index_start[index + 1]):
		var obstacle: int = _index_items[k]
		if obstacle < box_count:
			var inner: Rect2 = boxes[obstacle].grow(-CONTACT_EPSILON)
			if swept.intersects(inner, true) and _segment_rect_enter(a, b, inner) >= 0.0:
				return false
		else:
			var circle: int = obstacle - box_count
			var reach: float = circle_radii[circle] - CONTACT_EPSILON
			if _segment_circle_enter(a, b, circle_centers[circle], reach) >= 0.0:
				return false
	return true


## 索引裡 point 所在格的編號（超出地圖時夾到邊緣格；與 resolve_circle_indexed 相同）。
func _index_cell(point: Vector2) -> int:
	var local: Vector2 = (point - bounds.position) / cell_size
	return (
		clampi(int(local.y), 0, _index_size.y - 1) * _index_size.x
		+ clampi(int(local.x), 0, _index_size.x - 1)
	)


static func _to_vector2(value: Variant) -> Vector2:
	if value is Array and (value as Array).size() == 2:
		var pair: Array = value
		return Vector2(float(pair[0]), float(pair[1]))
	push_error("[ArenaMap] 座標必須是兩個數字的陣列：%s" % var_to_str(value))
	return Vector2.ZERO


## 點是否在矩形內（含四邊；Rect2.has_point 不含右緣與下緣）。
static func _within(point: Vector2, rect: Rect2) -> bool:
	return (
		point.x >= rect.position.x
		and point.x <= rect.end.x
		and point.y >= rect.position.y
		and point.y <= rect.end.y
	)


static func _distance_to_rect(point: Vector2, rect: Rect2) -> float:
	return point.distance_to(point.clamp(rect.position, rect.end))


static func _push_out_of_rect(point: Vector2, rect: Rect2, radius: float) -> Vector2:
	var closest: Vector2 = point.clamp(rect.position, rect.end)
	var offset: Vector2 = point - closest
	var distance_sq: float = offset.length_squared()
	if distance_sq >= radius * radius:
		return point
	if distance_sq > 0.0:
		return closest + offset / sqrt(distance_sq) * radius
	# 圓心在方塊內：從最近的一面推出去。
	var to_left: float = point.x - rect.position.x
	var to_right: float = rect.end.x - point.x
	var to_top: float = point.y - rect.position.y
	var to_bottom: float = rect.end.y - point.y
	var nearest: float = minf(minf(to_left, to_right), minf(to_top, to_bottom))
	if nearest == to_left:
		return Vector2(rect.position.x - radius, point.y)
	if nearest == to_right:
		return Vector2(rect.end.x + radius, point.y)
	if nearest == to_top:
		return Vector2(point.x, rect.position.y - radius)
	return Vector2(point.x, rect.end.y + radius)


static func _push_out_of_circle(point: Vector2, center: Vector2, reach: float) -> Vector2:
	var offset: Vector2 = point - center
	var distance_sq: float = offset.length_squared()
	if distance_sq >= reach * reach:
		return point
	if distance_sq == 0.0:
		return center + Vector2.RIGHT * reach
	return center + offset / sqrt(distance_sq) * reach


## 線段與矩形的最短距離（相交時為 0）。
static func _segment_rect_distance(a: Vector2, b: Vector2, rect: Rect2) -> float:
	if _segment_intersects_rect(a, b, rect):
		return 0.0
	# 不相交時，最短距離出現在線段端點到矩形，或矩形頂點到線段。
	var best: float = minf(_distance_to_rect(a, rect), _distance_to_rect(b, rect))
	var corners: PackedVector2Array = [
		rect.position,
		Vector2(rect.end.x, rect.position.y),
		rect.end,
		Vector2(rect.position.x, rect.end.y),
	]
	for corner: Vector2 in corners:
		var closest: Vector2 = Geometry2D.get_closest_point_to_segment(corner, a, b)
		best = minf(best, corner.distance_to(closest))
	return best


## Liang–Barsky 線段裁切：線段是否穿過矩形（含邊界）。
static func _segment_intersects_rect(a: Vector2, b: Vector2, rect: Rect2) -> bool:
	return _segment_rect_enter(a, b, rect) >= 0.0


## 線段 a → b（參數 t 從 0 到 1）進入矩形（含邊界）時的 t；a 在矩形內時為 0；不相交時回傳 −1。
static func _segment_rect_enter(a: Vector2, b: Vector2, rect: Rect2) -> float:
	var delta: Vector2 = b - a
	var t_enter: float = 0.0
	var t_exit: float = 1.0
	var p: PackedFloat64Array = [-delta.x, delta.x, -delta.y, delta.y]
	var q: PackedFloat64Array = [
		a.x - rect.position.x, rect.end.x - a.x, a.y - rect.position.y, rect.end.y - a.y
	]
	for i: int in 4:
		if p[i] == 0.0:
			if q[i] < 0.0:
				return -1.0
			continue
		var t: float = q[i] / p[i]
		if p[i] < 0.0:
			t_enter = maxf(t_enter, t)
		else:
			t_exit = minf(t_exit, t)
		if t_enter > t_exit:
			return -1.0
	return t_enter


## 線段 a → b（參數 t 從 0 到 1）進入圓（不含圓周）時的 t；a 在圓內時為 0；碰不到時回傳 −1。
static func _segment_circle_enter(a: Vector2, b: Vector2, center: Vector2, radius: float) -> float:
	var from_center: Vector2 = a - center
	var outside: float = from_center.length_squared() - radius * radius
	if outside < 0.0:
		return 0.0
	var direction: Vector2 = b - a
	var length_sq: float = direction.length_squared()
	if length_sq <= 0.0:
		return -1.0
	var half_b: float = from_center.dot(direction)
	var discriminant: float = half_b * half_b - length_sq * outside
	if discriminant <= 0.0:
		return -1.0
	# a 在圓外：較小的根在 [0, 1] 才是進入點（兩根同號，較小的根 < 0 時兩根都在 a 的後方）。
	var t: float = (-half_b - sqrt(discriminant)) / length_sq
	return t if t >= 0.0 and t <= 1.0 else -1.0


func _mark_blocked(blocked: PackedByteArray, area: Rect2, tester: Callable) -> void:
	var size: Vector2i = grid_size()
	var first: Vector2i = cell_of(area.position)
	var last: Vector2i = cell_of(area.end)
	for y: int in range(first.y, last.y + 1):
		for x: int in range(first.x, last.x + 1):
			if tester.call(cell_center(Vector2i(x, y))):
				blocked[y * size.x + x] = 1


static func _box_tester(rect: Rect2, agent_radius: float) -> Callable:
	return func(point: Vector2) -> bool: return _distance_to_rect(point, rect) < agent_radius


static func _circle_tester(center: Vector2, reach: float) -> Callable:
	return func(point: Vector2) -> bool: return point.distance_to(center) < reach
