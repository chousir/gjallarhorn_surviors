class_name TileLayout
extends RefCounted
## 格子版面（WP6.3）：室內地圖的牆體用一張字元格子描述（地圖檔 layout.tiles），比逐一寫方塊好讀好改。
##
## 格式：
## - origin：第 0 列第 0 欄格子的最小角（世界座標 x, z）；size：格寬（世界單位）。
## - rows：字串陣列，第 0 列在最北（−Z），每列同樣長；第 c 個字元是第 c 欄（+X 往右）。
## - solid：會擋路的字元 → {kind, height}；同一種字元相鄰的格子合併成盡量大的矩形（貪婪：由上到下、
##   由左到右找還沒用過的格子，先往右延伸，再整列往下延伸），讓方塊數量少（碰撞與視線都是逐一掃方塊）。
## - decor：不擋路的裝飾字元 → 種類（例如 "=" 礦車軌道、"*" 礦燈），只給顯示用。
## - 其他字元（例如 "."）是地面。
## 不依賴場景樹，可在 headless 測試中直接使用。

## 合併後的方塊：Rect2（XZ 平面）、高度、種類（solid 裡的 kind）。
var rects: Array[Rect2] = []
var heights: PackedFloat32Array = []
var kinds: PackedStringArray = []
## 裝飾：種類 → 各格中心點。
var decor: Dictionary[String, PackedVector2Array] = {}
## 格子範圍（世界座標），解析失敗時是空的。
var area: Rect2 = Rect2()
## 格寬（世界單位）。
var tile_size: float = 0.0


## 由地圖檔的 layout.tiles 建立。格式錯誤時回報錯誤並回傳空的版面。
static func from_data(data: Dictionary) -> TileLayout:
	var layout: TileLayout = TileLayout.new()
	var rows: Array = data.get("rows", [])
	var size: float = float(data.get("size", 0.0))
	var origin_value: Variant = data.get("origin", [])
	if rows.is_empty() or size <= 0.0 or not (origin_value is Array and origin_value.size() == 2):
		push_error("[TileLayout] tiles 需要 rows、size、origin")
		return layout
	var origin: Vector2 = Vector2(float(origin_value[0]), float(origin_value[1]))
	var width: int = str(rows[0]).length()
	for row: Variant in rows:
		if str(row).length() != width:
			push_error("[TileLayout] 每一列要一樣長（第一列 %d 字）" % width)
			return layout
	layout.area = Rect2(origin, Vector2(width, rows.size()) * size)
	layout.tile_size = size
	var solid: Dictionary = data.get("solid", {})
	for symbol: Variant in solid:
		var spec: Dictionary = solid[symbol]
		layout._merge(
			rows,
			str(symbol),
			origin,
			size,
			float(spec.get("height", 1.0)),
			str(spec.get("kind", ""))
		)
	var decor_data: Dictionary = data.get("decor", {})
	for symbol: Variant in decor_data:
		var kind: String = str(decor_data[symbol])
		var points: PackedVector2Array = layout.decor.get(kind, PackedVector2Array())
		for y: int in rows.size():
			var row: String = str(rows[y])
			for x: int in width:
				if row[x] == str(symbol):
					points.append(origin + (Vector2(x, y) + Vector2(0.5, 0.5)) * size)
		layout.decor[kind] = points
	return layout


## 某種裝飾的格子中心點（沒有時是空陣列）。
func decor_points(kind: String) -> PackedVector2Array:
	return decor.get(kind, PackedVector2Array())


func _merge(
	rows: Array, symbol: String, origin: Vector2, size: float, height: float, kind: String
) -> void:
	var count_y: int = rows.size()
	var count_x: int = str(rows[0]).length()
	var used: PackedByteArray = []
	used.resize(count_x * count_y)
	for y: int in count_y:
		for x: int in count_x:
			if not _free(rows, used, count_x, x, y, symbol):
				continue
			var span_x: int = 1
			while x + span_x < count_x and _free(rows, used, count_x, x + span_x, y, symbol):
				span_x += 1
			var span_y: int = 1
			while (
				y + span_y < count_y
				and _row_free(rows, used, count_x, x, span_x, y + span_y, symbol)
			):
				span_y += 1
			for yy: int in range(y, y + span_y):
				for xx: int in range(x, x + span_x):
					used[yy * count_x + xx] = 1
			rects.append(Rect2(origin + Vector2(x, y) * size, Vector2(span_x, span_y) * size))
			heights.append(height)
			kinds.append(kind)


static func _free(
	rows: Array, used: PackedByteArray, count_x: int, x: int, y: int, symbol: String
) -> bool:
	return used[y * count_x + x] == 0 and str(rows[y])[x] == symbol


static func _row_free(
	rows: Array, used: PackedByteArray, count_x: int, x: int, span_x: int, y: int, symbol: String
) -> bool:
	for k: int in span_x:
		if not _free(rows, used, count_x, x + k, y, symbol):
			return false
	return true
