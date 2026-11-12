class_name SpatialHash
extends RefCounted
## 空間雜湊格（04-architecture.md 第 5 節）：把一批點依固定格寬分到格子裡，供鄰近查詢。
##
## 地圖有邊界，所以直接用涵蓋整張地圖的密集格陣列，不做雜湊。每格是一條鏈結串列：
## cell_head[格] 是該格第一個項目，next_item[項目] 是同格的下一個，-1 表示結束。
## 重建只需要走一遍所有項目（外加一次原生的 fill），不配置記憶體。
## 格陣列外圍多一圈空格，所以任何有效格的 8 個鄰格都能直接用索引加減取得，不必檢查邊界。
## 地圖外的點會被算進最靠近的邊緣格。
## 不依賴場景樹。熱迴圈（EnemyManager 的推擠）會直接讀取下列公開陣列，請勿從外部寫入。

const EMPTY: int = -1

## 格寬（世界單位）與其倒數。
var cell_size: float = 1.0
var inv_cell_size: float = 1.0
## 含外圈的格陣列左上角（世界座標）。
var origin: Vector2 = Vector2.ZERO
## 含外圈的格數；格索引 = y × width + x。
var width: int = 0
var height: int = 0
## 每格的第一個項目（EMPTY = 空格）。
var cell_head: PackedInt32Array = []
## 每個項目在同一格裡的下一個項目（EMPTY = 沒有）。
var next_item: PackedInt32Array = []
## 每個項目所在的格索引。
var item_cells: PackedInt32Array = []
## 上次重建時的項目數。
var item_count: int = 0

var _positions: PackedVector2Array = []


## bounds：要涵蓋的範圍；cell：格寬。
func _init(bounds: Rect2, cell: float) -> void:
	cell_size = cell
	inv_cell_size = 1.0 / cell
	origin = bounds.position - Vector2(cell, cell)
	width = ceili(bounds.size.x / cell) + 2
	height = ceili(bounds.size.y / cell) + 2
	cell_head.resize(width * height)
	cell_head.fill(EMPTY)


## 以 positions 的前 count 個點重建。查詢時會再讀取同一個陣列，所以之後若移動了點，
## 查詢結果的距離判定用的是新位置，但分格仍是重建當下的。
func rebuild(positions: PackedVector2Array, count: int) -> void:
	_positions = positions
	item_count = count
	cell_head.fill(EMPTY)
	if next_item.size() < count:
		next_item.resize(count)
		item_cells.resize(count)
	var max_x: int = width - 2
	var max_y: int = height - 2
	for index: int in count:
		var local: Vector2 = (positions[index] - origin) * inv_cell_size
		var cell: int = clampi(int(local.y), 1, max_y) * width + clampi(int(local.x), 1, max_x)
		item_cells[index] = cell
		next_item[index] = cell_head[cell]
		cell_head[cell] = index


## 點所在的格索引（地圖外的點算進最近的邊緣格）。
func cell_index_of(point: Vector2) -> int:
	var local: Vector2 = (point - origin) * inv_cell_size
	return clampi(int(local.y), 1, height - 2) * width + clampi(int(local.x), 1, width - 2)


## 回傳與 center 距離不超過 radius 的所有項目索引（以點的位置判定，不含項目本身的大小）。
func query_circle(center: Vector2, radius: float) -> PackedInt32Array:
	var result: PackedInt32Array = []
	var reach: Vector2 = Vector2(radius, radius)
	var low: Vector2 = (center - reach - origin) * inv_cell_size
	var high: Vector2 = (center + reach - origin) * inv_cell_size
	# 邊緣格收納了地圖外的點，所以查詢範圍超出地圖時要夾到邊緣格而不是略過。
	var first_x: int = clampi(floori(low.x), 1, width - 2)
	var last_x: int = clampi(floori(high.x), 1, width - 2)
	var first_y: int = clampi(floori(low.y), 1, height - 2)
	var last_y: int = clampi(floori(high.y), 1, height - 2)
	var radius_sq: float = radius * radius
	for y: int in range(first_y, last_y + 1):
		var row: int = y * width
		for x: int in range(first_x, last_x + 1):
			var item: int = cell_head[row + x]
			while item != EMPTY:
				if _positions[item].distance_squared_to(center) <= radius_sq:
					result.append(item)
				item = next_item[item]
	return result
