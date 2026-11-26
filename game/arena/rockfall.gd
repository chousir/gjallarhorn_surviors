class_name Rockfall
extends RefCounted
## 落石（SX-22；地圖檔 hazards.rockfall）：每 interval 秒（區間內隨機）在玩家附近落 count 顆（區間內隨機）
## 石頭，其中一顆對準玩家腳下，其餘落在 scatter 範圍內的空地上。每顆是一個紅色預警圈（HazardField 的圓，
## 半徑 radius、預警 windup 秒，傷害記在 Hazard.percent），時間到的那一步結算：
## - 玩家的身體碰到圈：記一下，由 MapHazards 扣玩家最大 HP 的 hit_ratio。
## - 圈裡的一般怪與菁英：記一下（由 MapHazards 扣牠最大 HP 的 mob_hit_ratio）；頭目與災主不受影響。
## 預警圈的倒數與移除由 HazardField 做（Battle 先推進 HazardField，再推進這裡）。
## 不依賴場景樹；亂數由 MapHazards 給。

const KEY_INTERVAL: String = "interval"
const KEY_COUNT: String = "count"
const KEY_RADIUS: String = "radius"
const KEY_WINDUP: String = "windup"
const KEY_SCATTER: String = "scatter"
const KEY_HIT_RATIO: String = "hit_ratio"
## 其他石頭的中心離玩家至少這麼多倍半徑：站著不動只會被對準的那一顆砸到（圈半徑 + 玩家半徑 < 1.5 倍）。
const SPREAD_MIN: float = 1.5
## 找空地的嘗試次數（找不到就少落一顆）。
const PLACE_TRIES: int = 12

## 兩次落石的間隔（秒，最短～最長）、每次幾顆（最少～最多）。
var interval: Vector2 = Vector2.ZERO
var counts: Vector2i = Vector2i.ZERO
var radius: float = 0.0
var windup: float = 0.0
var scatter: float = 0.0
var hit_ratio: float = 0.0
## 離下一次落石還有幾秒。
var next_in: float = 0.0
## 還沒結算的預警圈。
var pending: Array[HazardField.Hazard] = []
## 這一步打中玩家的石頭數、打中的怪物索引。
var step_player_hits: int = 0
var step_mob_hits: PackedInt32Array = []
## 累計：落了幾次、幾顆。
var total_drops: int = 0
var total_rocks: int = 0

var _rng: Rng


func _init(config: Dictionary, rng: Rng) -> void:
	_rng = rng
	var span: Array = config.get(KEY_INTERVAL, [0.0, 0.0])
	interval = Vector2(float(span[0]), float(span[1]))
	var amount: Array = config.get(KEY_COUNT, [0, 0])
	counts = Vector2i(int(amount[0]), int(amount[1]))
	radius = maxf(0.0, float(config.get(KEY_RADIUS, 0.0)))
	windup = maxf(0.0, float(config.get(KEY_WINDUP, 0.0)))
	scatter = maxf(0.0, float(config.get(KEY_SCATTER, 0.0)))
	hit_ratio = clampf(float(config.get(KEY_HIT_RATIO, 0.0)), 0.0, 1.0)
	next_in = _next_interval()


## 前進一步：先結算時間到的圈（HazardField 已經推進過），再倒數下一次落石。
func step(
	delta: float,
	hazards: HazardField,
	map: ArenaMap,
	player_position: Vector2,
	player_radius: float,
	enemies: EnemyManager
) -> void:
	step_player_hits = 0
	step_mob_hits.clear()
	if delta <= 0.0:
		return
	var waiting: Array[HazardField.Hazard] = []
	for hazard: HazardField.Hazard in pending:
		if not hazard.resolved:
			# 被別的地方清掉的圈（例如災主登場清場）不會再結算。
			if hazards.hazards.has(hazard):
				waiting.append(hazard)
			continue
		if hazard.touches(player_position, player_radius):
			step_player_hits += 1
		if enemies != null:
			for index: int in enemies.query_circle(hazard.origin, hazard.size.x):
				if MapHazards.affects(enemies, index):
					step_mob_hits.append(index)
	pending = waiting
	next_in -= delta
	if next_in <= 0.0:
		drop(hazards, map, player_position)
		next_in += _next_interval()


## 現在就落一次（情境也用它）。回傳落了幾顆。
func drop(hazards: HazardField, map: ArenaMap, player_position: Vector2) -> int:
	var total: int = _rng.randi_range(counts.x, maxi(counts.x, counts.y))
	var centers: PackedVector2Array = []
	if total > 0:
		centers.append(player_position)
	var tries: int = 0
	while centers.size() < total and tries < PLACE_TRIES * total:
		tries += 1
		var angle: float = _rng.randf_range(0.0, TAU)
		var distance: float = _rng.randf_range(
			radius * SPREAD_MIN, maxf(radius * SPREAD_MIN, scatter)
		)
		var point: Vector2 = player_position + Vector2.from_angle(angle) * distance
		if map != null and map.overlaps_circle(point, radius * 0.5):
			continue
		centers.append(point)
	for center: Vector2 in centers:
		var hazard: HazardField.Hazard = hazards.add_circle(center, radius, windup, 0.0)
		hazard.percent = hit_ratio
		pending.append(hazard)
	total_drops += 1
	total_rocks += centers.size()
	return centers.size()


func _next_interval() -> float:
	return _rng.randf_range(interval.x, maxf(interval.x, interval.y))
