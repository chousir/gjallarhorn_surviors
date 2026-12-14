class_name BrazierLayout
extends RefCounted
## 古代火盆的開局擺放（M-47.2、SX-42；03-formulas.md 第 19 節「事件」）：純函式，不依賴場景樹。
## - 走得到：從出生點沿可行走格（四方向）連得到的格子（reachable_cells；流場只算玩家附近，所以另外算整張圖）。
## - 取樣：在地圖範圍裡均勻取點，要離出生點 ≥ spawn_distance、離已放的每一座 ≥ 目前的間距，
##   而且落點可用（spot_ok：界內留 clearance、不壓障礙物、走得到、不在礦車軌道上）。
##   一座試 attempts 次都放不下，就把間距放寬 spacing_step（不低於 spacing_floor）再試；到了下限還放不下就停。


## 從 from 出發沿可行走格（半徑 agent_radius 的單位站得下的格子，四方向相連）走得到的格子：
## 長度 = 格寬 × 格高，索引 = y × 格寬 + x，1 = 走得到。
static func reachable_cells(map: ArenaMap, agent_radius: float, from: Vector2) -> PackedByteArray:
	var steps: PackedInt32Array = step_field(map, agent_radius, from)
	var reached: PackedByteArray = []
	reached.resize(steps.size())
	for index: int in steps.size():
		if steps[index] >= 0:
			reached[index] = 1
	return reached


## 從 from 出發沿可行走格（四方向）到每一格要走幾格；走不到是 −1（索引同 reachable_cells）。
## RunBot 用它沿最短路走去火盆。
static func step_field(map: ArenaMap, agent_radius: float, from: Vector2) -> PackedInt32Array:
	var size: Vector2i = map.grid_size()
	var blocked: PackedByteArray = map.build_blocked_cells(agent_radius)
	var steps: PackedInt32Array = []
	steps.resize(size.x * size.y)
	steps.fill(-1)
	var start: Vector2i = map.cell_of(from)
	var start_index: int = start.y * size.x + start.x
	if blocked[start_index] != 0:
		return steps
	var queue: PackedInt32Array = [start_index]
	steps[start_index] = 0
	var head: int = 0
	while head < queue.size():
		var index: int = queue[head]
		head += 1
		var x: int = index % size.x
		var y: int = index / size.x
		for step: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
			var nx: int = x + step.x
			var ny: int = y + step.y
			if nx < 0 or ny < 0 or nx >= size.x or ny >= size.y:
				continue
			var next: int = ny * size.x + nx
			if blocked[next] == 0 and steps[next] < 0:
				steps[next] = steps[index] + 1
				queue.append(next)
	return steps


## 照地圖放 config.count 座（遊戲與閘門共用）：走得到的格子從出生點算，軌道是地圖圖塊的 rail。
static func layout(map: ArenaMap, config: Dictionary, rng: Rng) -> PackedVector2Array:
	var clearance: float = float(config.get("clearance", 1.0))
	var reached: PackedByteArray = reachable_cells(map, clearance, map.spawn)
	var rails: RailNetwork = RailNetwork.from_tiles(map.tiles)
	var allowed: Callable = func(point: Vector2) -> bool:
		return spot_ok(map, reached, rails, point, clearance)
	return place(map.bounds, map.spawn, int(config.get("count", 0)), config, allowed, rng)


## 落點可用：界內留 clearance、不壓障礙物、走得到、離礦車軌道（rails 的格子外擴 clearance）夠遠。
static func spot_ok(
	map: ArenaMap, reached: PackedByteArray, rails: RailNetwork, point: Vector2, clearance: float
) -> bool:
	if not map.bounds.grow(-clearance).has_point(point) or map.overlaps_circle(point, clearance):
		return false
	if not is_reached(map, reached, point):
		return false
	return not on_rails(rails, point, clearance)


## point 半徑 clearance 內有沒有礦車軌道。
static func on_rails(rails: RailNetwork, point: Vector2, clearance: float) -> bool:
	if rails == null or rails.size() == 0:
		return false
	var reach: float = clearance + rails.tile_size * 0.5
	for offset: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		if rails.has(rails.cell_of(point + offset * reach)):
			return true
	return false


## point 在 reachable_cells 的結果裡是否走得到。
static func is_reached(map: ArenaMap, reached: PackedByteArray, point: Vector2) -> bool:
	if not map.bounds.has_point(point):
		return false
	var cell: Vector2i = map.cell_of(point)
	var index: int = cell.y * map.grid_size().x + cell.x
	return index < reached.size() and reached[index] != 0


## 放 count 座（見檔頭）；回傳位置（可能少於 count）。config：events.brazier 的 min_spacing、spacing_floor、
## spacing_step、spawn_distance、placement_attempts。
static func place(
	bounds: Rect2, spawn: Vector2, count: int, config: Dictionary, allowed: Callable, rng: Rng
) -> PackedVector2Array:
	var points: PackedVector2Array = []
	var spacing: float = float(config.get("min_spacing", 0.0))
	var spacing_floor: float = minf(spacing, float(config.get("spacing_floor", spacing)))
	var spacing_step: float = float(config.get("spacing_step", 0.0))
	var spawn_distance: float = float(config.get("spawn_distance", 0.0))
	var attempts: int = maxi(1, int(config.get("placement_attempts", 1)))
	while points.size() < count:
		var found: Vector2 = Vector2.INF
		for attempt: int in attempts:
			var point: Vector2 = Vector2(
				rng.randf_range(bounds.position.x, bounds.end.x),
				rng.randf_range(bounds.position.y, bounds.end.y)
			)
			if point.distance_to(spawn) < spawn_distance or _too_close(points, point, spacing):
				continue
			if allowed.call(point):
				found = point
				break
		if found.is_finite():
			points.append(found)
			continue
		if spacing <= spacing_floor or spacing_step <= 0.0:
			break
		spacing = maxf(spacing_floor, spacing - spacing_step)
	return points


## 兩兩之間最近的距離（只有一座以下時 INF；測試與閘門用）。
static func min_gap(points: PackedVector2Array) -> float:
	var result: float = INF
	for a: int in points.size():
		for b: int in range(a + 1, points.size()):
			result = minf(result, points[a].distance_to(points[b]))
	return result


static func _too_close(points: PackedVector2Array, point: Vector2, spacing: float) -> bool:
	for other: Vector2 in points:
		if other.distance_to(point) < spacing:
			return true
	return false
