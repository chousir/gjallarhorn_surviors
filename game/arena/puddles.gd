class_name Puddles
extends RefCounted
## 水坑（SX-22；地圖檔 hazards.puddles）：固定位置的圓形水坑，玩家站在上面（中心點在圓內）
## 移速 × move_multiplier，和異常狀態的緩速相乘（Battle.move_player）；怪物不受影響、不扣血、不擋路，
## 也不影響尋路。circles 每筆是 [x, z, 半徑]。不依賴場景樹。

const KEY_MOVE_MULTIPLIER: String = "move_multiplier"
const KEY_CIRCLES: String = "circles"
## 查詢用的格子邊長（公尺）：每格記下和它重疊的水坑，contains 只比那一格的（一般怪每幀都查）。
const CELL_SIZE: float = 8.0

var move_multiplier: float = 1.0
var centers: PackedVector2Array = []
var radii: PackedFloat32Array = []
var _grid_origin: Vector2 = Vector2.ZERO
var _grid_width: int = 0
var _grid_height: int = 0
## 每格重疊的水坑編號；格子涵蓋所有水坑的外接矩形，外面一定不在水坑裡。
var _cells: Array[PackedInt32Array] = []


func _init(config: Dictionary) -> void:
	move_multiplier = clampf(float(config.get(KEY_MOVE_MULTIPLIER, 1.0)), 0.0, 1.0)
	for entry: Variant in config.get(KEY_CIRCLES, []):
		if entry is Array and (entry as Array).size() == 3:
			var circle: Array = entry
			centers.append(Vector2(float(circle[0]), float(circle[1])))
			radii.append(maxf(0.0, float(circle[2])))
	_build_grid()


func size() -> int:
	return centers.size()


## 這個點在不在某個水坑裡。
func contains(point: Vector2) -> bool:
	var x: int = floori((point.x - _grid_origin.x) / CELL_SIZE)
	var y: int = floori((point.y - _grid_origin.y) / CELL_SIZE)
	if x < 0 or y < 0 or x >= _grid_width or y >= _grid_height:
		return false
	for k: int in _cells[y * _grid_width + x]:
		if point.distance_squared_to(centers[k]) <= radii[k] * radii[k]:
			return true
	return false


func _build_grid() -> void:
	if centers.is_empty():
		return
	var low: Vector2 = centers[0]
	var high: Vector2 = centers[0]
	for k: int in centers.size():
		var reach: Vector2 = Vector2(radii[k], radii[k])
		low = low.min(centers[k] - reach)
		high = high.max(centers[k] + reach)
	_grid_origin = low
	_grid_width = floori((high.x - low.x) / CELL_SIZE) + 1
	_grid_height = floori((high.y - low.y) / CELL_SIZE) + 1
	_cells.resize(_grid_width * _grid_height)
	for k: int in centers.size():
		var from_x: int = floori((centers[k].x - radii[k] - low.x) / CELL_SIZE)
		var to_x: int = floori((centers[k].x + radii[k] - low.x) / CELL_SIZE)
		var from_y: int = floori((centers[k].y - radii[k] - low.y) / CELL_SIZE)
		var to_y: int = floori((centers[k].y + radii[k] - low.y) / CELL_SIZE)
		for y: int in range(from_y, to_y + 1):
			for x: int in range(from_x, to_x + 1):
				var cell: PackedInt32Array = _cells[y * _grid_width + x]
				cell.append(k)
				_cells[y * _grid_width + x] = cell


## 站在這個點的玩家移速倍率（水坑裡 move_multiplier，否則 1）。
func speed_multiplier(point: Vector2) -> float:
	return move_multiplier if contains(point) else 1.0
