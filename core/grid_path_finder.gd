class_name GridPathFinder
extends RefCounted
## 以地圖的可行走格做格狀尋路（點地移動用），再把格子路徑拉直成少數轉折點。
##
## 可行走格依單位半徑外擴（再加一點安全邊距），斜走時不能切過障礙物的角，
## 所以沿著格子中心走一定不會撞牆；拉直時用 ArenaMap.segment_clear 確認整段都走得過。
## 一條直線就到得了的目的地直接走直線，不會在空地上走出八方向的鋸齒。

const NO_CELL: Vector2i = Vector2i(-1, -1)
## 目標或起點落在障礙物裡時，往外找可行走格的最大圈數。
const SEARCH_RING_LIMIT: int = 32

var map: ArenaMap
var agent_radius: float = 0.0

var _size: Vector2i = Vector2i.ZERO
var _blocked: PackedByteArray = []
var _astar: AStarGrid2D = AStarGrid2D.new()


## agent_radius：單位半徑；grid_margin：建可行走格時額外外擴的距離。
func _init(arena_map: ArenaMap, radius: float, grid_margin: float) -> void:
	map = arena_map
	agent_radius = radius
	_size = map.grid_size()
	_blocked = map.build_blocked_cells(radius + grid_margin)
	_astar.region = Rect2i(Vector2i.ZERO, _size)
	_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_astar.update()
	for y: int in _size.y:
		for x: int in _size.x:
			if _blocked[y * _size.x + x] != 0:
				_astar.set_point_solid(Vector2i(x, y))


func is_cell_open(cell: Vector2i) -> bool:
	if cell.x < 0 or cell.y < 0 or cell.x >= _size.x or cell.y >= _size.y:
		return false
	return _blocked[cell.y * _size.x + cell.x] == 0


## 從 from 走到 to 的轉折點（不含起點；最後一點是實際目的地）。
## 目的地在地圖外會夾回地圖內；在障礙物裡則改成最近的可行走格。到不了時走到最接近的地方。
## 完全找不到可行走格時回傳空陣列。
func find_path(from: Vector2, to: Vector2) -> PackedVector2Array:
	var goal: Vector2 = map.clamp_to_bounds(to, agent_radius)
	if map.overlaps_circle(goal, agent_radius):
		var goal_open: Vector2i = nearest_open_cell(map.cell_of(goal), goal)
		if goal_open == NO_CELL:
			return PackedVector2Array()
		goal = map.cell_center(goal_open)
	if map.segment_clear(from, goal, agent_radius):
		return PackedVector2Array([goal])
	var start_cell: Vector2i = nearest_open_cell(map.cell_of(from), from)
	var goal_cell: Vector2i = nearest_open_cell(map.cell_of(goal), goal)
	if start_cell == NO_CELL or goal_cell == NO_CELL:
		return PackedVector2Array()
	var cells: Array[Vector2i] = _astar.get_id_path(start_cell, goal_cell, true)
	if cells.is_empty():
		return PackedVector2Array()
	var points: PackedVector2Array = []
	for cell: Vector2i in cells:
		points.append(map.cell_center(cell))
	if cells[-1] == goal_cell:
		points.append(goal)
	return _string_pull(from, points)


## 離 near_point 最近的可行走格：cell 本身可走就回傳它，否則一圈一圈往外找。找不到回傳 NO_CELL。
func nearest_open_cell(cell: Vector2i, near_point: Vector2) -> Vector2i:
	if is_cell_open(cell):
		return cell
	for ring: int in range(1, SEARCH_RING_LIMIT + 1):
		var best: Vector2i = NO_CELL
		var best_distance: float = INF
		for dy: int in range(-ring, ring + 1):
			for dx: int in range(-ring, ring + 1):
				if maxi(absi(dx), absi(dy)) != ring:
					continue
				var candidate: Vector2i = cell + Vector2i(dx, dy)
				if not is_cell_open(candidate):
					continue
				var distance: float = map.cell_center(candidate).distance_squared_to(near_point)
				if distance < best_distance:
					best_distance = distance
					best = candidate
		if best != NO_CELL:
			return best
	return NO_CELL


## 拉直：從目前的錨點往前看，盡量跳到最遠一個直線走得到的點。
func _string_pull(from: Vector2, points: PackedVector2Array) -> PackedVector2Array:
	var result: PackedVector2Array = []
	var anchor: Vector2 = from
	var index: int = 0
	while index < points.size():
		var reach: int = index
		while (
			reach + 1 < points.size() and map.segment_clear(anchor, points[reach + 1], agent_radius)
		):
			reach += 1
		result.append(points[reach])
		anchor = points[reach]
		index = reach + 1
	return result
