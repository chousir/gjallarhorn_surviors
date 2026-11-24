class_name MapRules
extends RefCounted
## 地圖規範（04-architecture.md 第 9 節）：正式地圖不放會讓怪群長距離繞路或卡住的障礙物。
## 三條規則，tests/unit/test_map_rules.gd 對 data/world/maps/ 中沒有標 "rules_exempt": true 的地圖檢查：
## 1. 沒有與主要區域不連通的可行走格（以怪物的外擴半徑算）。
## 2. 隨機取相距 10～40 單位的可行走點，路徑距離 ÷ 直線距離的第 95 百分位 ≤ 2.0、最大值 ≤ 3.0。
##    路徑是八方向格子路徑（流場），所以開闊地上也會比直線多最多 8.3%（方向在 22.5° 時）。
## 3. 任兩個障礙物之間的縫隙不是 0（相接或重疊）就是至少 3.0 單位（最大怪物直徑的兩倍）。
##    相接的方塊與圓柱算同一個障礙物（見 narrow_gaps）。
## 門檻由呼叫端傳入（規範的數字寫在測試與架構文件）。不依賴場景樹。


## 規則 1：不在最大連通區域裡的可行走格數（八方向、斜走不切角，與流場相同）。
static func disconnected_cells(map: ArenaMap, agent_radius: float) -> int:
	var size: Vector2i = map.grid_size()
	var blocked: PackedByteArray = map.build_blocked_cells(agent_radius)
	var labels: PackedInt32Array = []
	labels.resize(blocked.size())
	labels.fill(-1)
	var open_total: int = 0
	var largest: int = 0
	var label: int = 0
	for start: int in blocked.size():
		if blocked[start] != 0:
			continue
		open_total += 1
		if labels[start] >= 0:
			continue
		largest = maxi(largest, _flood(blocked, labels, size, start, label))
		label += 1
	return open_total - largest


## 從 start 開始標記同一個連通區域，回傳格數。
static func _flood(
	blocked: PackedByteArray, labels: PackedInt32Array, size: Vector2i, start: int, label: int
) -> int:
	var stack: PackedInt32Array = [start]
	labels[start] = label
	var total: int = 0
	while not stack.is_empty():
		var cell: int = stack[stack.size() - 1]
		stack.remove_at(stack.size() - 1)
		total += 1
		var x: int = cell % size.x
		@warning_ignore("integer_division")
		var y: int = cell / size.x
		for dy: int in range(-1, 2):
			for dx: int in range(-1, 2):
				var nx: int = x + dx
				var ny: int = y + dy
				if (dx == 0 and dy == 0) or nx < 0 or ny < 0 or nx >= size.x or ny >= size.y:
					continue
				var next: int = ny * size.x + nx
				if blocked[next] != 0 or labels[next] >= 0:
					continue
				# 斜走不切角。
				if dx != 0 and dy != 0:
					if blocked[y * size.x + nx] != 0 or blocked[ny * size.x + x] != 0:
						continue
				labels[next] = label
				stack.append(next)
	return total


## 規則 2：sources 個起點，每個起點取 per_source 個相距 min_distance～max_distance 的終點，
## 回傳每一組的「路徑距離 ÷ 直線距離」（路徑算不到的那一組記為 INF）。
## 同一個起點的終點共用一次流場計算。
static func detour_ratios(
	map: ArenaMap,
	agent_radius: float,
	rng: Rng,
	sources: int,
	per_source: int,
	distance_range: Vector2
) -> PackedFloat32Array:
	var blocked: PackedByteArray = map.build_blocked_cells(agent_radius)
	var size: Vector2i = map.grid_size()
	# 路徑最長要量到直線的 3 倍以上，流場範圍給足。
	var config: Dictionary = {
		"flow_radius": distance_range.y * 4.0, "flow_interval": 0.0, "flow_cells_per_frame": 1
	}
	var field: FlowField = FlowField.new(map, agent_radius, config)
	var ratios: PackedFloat32Array = []
	for s: int in sources:
		var from: Vector2 = _random_open_point(map, blocked, size, rng)
		field.rebuild_now(from)
		var origin: Vector2 = field.target_point()
		var found: int = 0
		var tries: int = 0
		while found < per_source and tries < per_source * 50:
			tries += 1
			var to: Vector2 = _random_open_point(map, blocked, size, rng)
			var straight: float = to.distance_to(origin)
			if straight < distance_range.x or straight > distance_range.y:
				continue
			found += 1
			var path: float = field.distance_at(to)
			ratios.append(path / straight if path >= 0.0 else INF)
	return ratios


## 可行走格中心的隨機點。
static func _random_open_point(
	map: ArenaMap, blocked: PackedByteArray, size: Vector2i, rng: Rng
) -> Vector2:
	while true:
		var cell: Vector2i = Vector2i(
			rng.randi_range(0, size.x - 1), rng.randi_range(0, size.y - 1)
		)
		if blocked[cell.y * size.x + cell.x] == 0:
			return map.cell_center(cell)
	return Vector2.ZERO


## 規則 3：縫隙大於 0 而且小於 min_gap 的障礙物組合，每一組是 "名稱 A／名稱 B：縫隙"。
## 相接或重疊（縫隙 ≤ 0）的形狀先併成同一個障礙物（一面不規則的岩壁拆成好幾個相接的方塊，
## 同一面牆裡兩個不相鄰的方塊之間「縫隙」其實被第三個方塊填滿，不算窄縫），只比較不同障礙物之間的形狀。
static func narrow_gaps(map: ArenaMap, min_gap: float) -> PackedStringArray:
	var shapes: Array[Dictionary] = []
	for k: int in map.boxes.size():
		shapes.append({"name": "box %d" % k, "rect": map.boxes[k]})
	for k: int in map.circle_centers.size():
		shapes.append(
			{
				"name": "cylinder %d" % k,
				"center": map.circle_centers[k],
				"radius": map.circle_radii[k]
			}
		)
	var count: int = shapes.size()
	var gaps: PackedFloat32Array = []
	gaps.resize(count * count)
	var groups: PackedInt32Array = []
	groups.resize(count)
	for a: int in count:
		groups[a] = a
	for a: int in count:
		for b: int in range(a + 1, count):
			var gap: float = shape_gap(shapes[a], shapes[b])
			gaps[a * count + b] = gap
			if gap <= 0.0:
				groups[_root(groups, a)] = _root(groups, b)
	var result: PackedStringArray = []
	for a: int in count:
		for b: int in range(a + 1, count):
			var gap: float = gaps[a * count + b]
			if gap > 0.0 and gap < min_gap and _root(groups, a) != _root(groups, b):
				result.append("%s／%s：%.2f" % [shapes[a]["name"], shapes[b]["name"], gap])
	return result


## 併查集找代表（順便壓縮路徑）。
static func _root(groups: PackedInt32Array, index: int) -> int:
	var root: int = index
	while groups[root] != root:
		root = groups[root]
	while groups[index] != root:
		var next: int = groups[index]
		groups[index] = root
		index = next
	return root


## 兩個形狀之間的最短距離（相接或重疊時 ≤ 0）。形狀是 {"rect"} 或 {"center", "radius"}。
static func shape_gap(a: Dictionary, b: Dictionary) -> float:
	if a.has("rect") and b.has("rect"):
		return _rect_gap(a["rect"], b["rect"])
	if a.has("rect"):
		return _rect_point_distance(a["rect"], b["center"]) - float(b["radius"])
	if b.has("rect"):
		return _rect_point_distance(b["rect"], a["center"]) - float(a["radius"])
	var centers: float = (a["center"] as Vector2).distance_to(b["center"])
	return centers - float(a["radius"]) - float(b["radius"])


static func _rect_gap(a: Rect2, b: Rect2) -> float:
	var dx: float = maxf(0.0, maxf(a.position.x - b.end.x, b.position.x - a.end.x))
	var dy: float = maxf(0.0, maxf(a.position.y - b.end.y, b.position.y - a.end.y))
	return Vector2(dx, dy).length()


static func _rect_point_distance(rect: Rect2, point: Vector2) -> float:
	var dx: float = maxf(0.0, maxf(rect.position.x - point.x, point.x - rect.end.x))
	var dy: float = maxf(0.0, maxf(rect.position.y - point.y, point.y - rect.end.y))
	return Vector2(dx, dy).length()
