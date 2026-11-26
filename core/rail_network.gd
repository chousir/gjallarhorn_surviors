class_name RailNetwork
extends RefCounted
## 礦車的軌道網：格子版面（TileLayout）的軌道格（decor 的 rail），上下左右相鄰的軌道格相連
## （斜對角不算）。一格的出口 = 有軌道的相鄰方向：1 個是死路、2 個是直線或轉角、3～4 個是岔路。
## 靈異礦車（GhostCarts）沿著它走；顯示端（MapDressing）照每一格的出口畫軌道。
## 不依賴場景樹。

## 四個方向（東、南、西、北；格子座標 +X 往右、+Y 往南）。
const DIRECTIONS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]

## 第 0 列第 0 欄格子的最小角（世界座標）與格寬。
var origin: Vector2 = Vector2.ZERO
var tile_size: float = 1.0

var _cells: Dictionary[Vector2i, bool] = {}


## 由格子版面的軌道格建立（沒有軌道時是空的網）。
static func from_tiles(tiles: TileLayout, kind: String = "rail") -> RailNetwork:
	if tiles == null:
		return RailNetwork.new()
	return from_points(tiles.decor_points(kind), tiles.area.position, tiles.tile_size)


## 由格子中心點建立。
static func from_points(points: PackedVector2Array, at: Vector2, size: float) -> RailNetwork:
	var network: RailNetwork = RailNetwork.new()
	network.origin = at
	network.tile_size = size
	for point: Vector2 in points:
		network._cells[network.cell_of(point)] = true
	return network


func size() -> int:
	return _cells.size()


func has(cell: Vector2i) -> bool:
	return _cells.has(cell)


func cells() -> Array[Vector2i]:
	return _cells.keys()


## 世界座標所在的格子。
func cell_of(point: Vector2) -> Vector2i:
	return Vector2i(((point - origin) / tile_size).floor())


## 格子中心的世界座標。
func point_of(cell: Vector2i) -> Vector2:
	return origin + (Vector2(cell) + Vector2(0.5, 0.5)) * tile_size


## 這一格有軌道的相鄰方向（依 DIRECTIONS 的順序）。
func exits(cell: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if not has(cell):
		return result
	for direction: Vector2i in DIRECTIONS:
		if has(cell + direction):
			result.append(direction)
	return result


## 礦車從 heading 方向進到 cell 之後可以走的方向：不回頭；前面沒路（死路）才回頭。
func onward(cell: Vector2i, heading: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for direction: Vector2i in exits(cell):
		if direction != -heading:
			result.append(direction)
	if result.is_empty() and has(cell + -heading):
		result.append(-heading)
	return result


## 出口數 ≥ 3 的格子數（岔路）。
func junction_count() -> int:
	var total: int = 0
	for cell: Vector2i in _cells:
		if exits(cell).size() >= 3:
			total += 1
	return total


## 出口數 = 1 的格子數（死路）。
func dead_end_count() -> int:
	var total: int = 0
	for cell: Vector2i in _cells:
		if exits(cell).size() == 1:
			total += 1
	return total


## 全部軌道格是不是同一張網（上下左右相連）。
func is_single_network() -> bool:
	if _cells.is_empty():
		return true
	var start: Vector2i = _cells.keys()[0]
	var seen: Dictionary[Vector2i, bool] = {start: true}
	var stack: Array[Vector2i] = [start]
	while not stack.is_empty():
		var cell: Vector2i = stack.pop_back()
		for direction: Vector2i in exits(cell):
			var next: Vector2i = cell + direction
			if not seen.has(next):
				seen[next] = true
				stack.append(next)
	return seen.size() == _cells.size()
