class_name GhostCarts
extends RefCounted
## 靈異礦車（SX-22；地圖檔 hazards.ghost_carts）：幾台發光的礦車沿著軌道網（RailNetwork）一直跑。
## - 一格一格走：到了下一格的中心就選下一個方向——岔路隨機選一條、不回頭；前面沒路（死路）才回頭。
## - 是會移動的危險物，不是障礙物（不擋路，流場也不管它）。
## - 撞到玩家（車身與玩家的身體重疊）：記一下，由 MapHazards 扣玩家最大 HP 的比例；同一台撞到之後
##   hit_cooldown 秒內不再判定。
## - 撞到怪：一般怪與菁英記一下（由 MapHazards 扣牠最大 HP 的 mob_hit_ratio），同一台對同一隻怪也有
##   hit_cooldown；頭目與災主不受影響（否則玩家會把頭目引到軌道上）。
## - 前方的預警光長 warn_length（顯示用：沿目前的方向往前）。
## - 追擊的礦車（怪物的招式 carts 加開的，add_chaser）：自己的速度、車身半徑、撞人的比例與冷卻、
##   受傷統計的來源；岔路選下一格離玩家最近的方向（同樣近取 RailNetwork.DIRECTIONS 的順序，不用亂數，
##   所以加開礦車不改變地圖礦車的亂數序列）；lifetime 秒後消失。
## - 暫停（paused）：地圖自己的礦車停在原地、不撞人也不倒數冷卻；追擊的礦車照常。
## 數量少，用平行陣列；追擊的礦車排在地圖的礦車後面。不依賴場景樹；亂數由 MapHazards 給（不動戰鬥的亂數）。

const KEY_COUNT: String = "count"
const KEY_SPEED: String = "speed"
const KEY_RADIUS: String = "radius"
const KEY_HIT_COOLDOWN: String = "hit_cooldown"
const KEY_WARN_LENGTH: String = "warn_length"
## 出發的格子離玩家至少這麼遠（世界單位），免得一開局就撞上。
const SPAWN_CLEARANCE: float = 16.0
## 地圖礦車的受傷統計來源（MapHazards 依它換成地圖危險的來源）。
const MAP_SOURCE: int = -1

var network: RailNetwork
## 地圖礦車的速度、車身半徑、撞到之後的冷卻（地圖檔）。
var speed: float = 0.0
var radius: float = 0.0
var hit_cooldown: float = 0.0
var warn_length: float = 0.0
## 每台：剛離開的格子、前進的方向、這一格走了多少（0～1）、位置。
var cells: Array[Vector2i] = []
var headings: Array[Vector2i] = []
var progress: PackedFloat32Array = []
var positions: PackedVector2Array = []
## 每台：速度、車身半徑、撞到之後的冷卻秒數、撞到玩家扣最大 HP 的比例、剩下幾秒消失、受傷統計的來源
## （這六項只有追擊的礦車用；地圖礦車照上面的共用值、比例由 MapHazards 決定）、是否追擊（1）。
var speeds: PackedFloat32Array = []
var radii: PackedFloat32Array = []
var cooldown_times: PackedFloat32Array = []
var hit_ratios: PackedFloat32Array = []
var lifetimes: PackedFloat32Array = []
var sources: PackedInt32Array = []
var chasers: PackedByteArray = []
## 每台：撞到玩家之後的冷卻（秒）；撞到怪的冷卻（怪物 uid → 剩餘秒數）。
var player_cooldowns: PackedFloat32Array = []
var mob_cooldowns: Array[Dictionary] = []
## 這一步撞到玩家的礦車（索引，這一步內有效）與台數、撞到的怪物索引。
var step_player_carts: PackedInt32Array = []
var step_player_hits: int = 0
var step_mob_hits: PackedInt32Array = []

var _rng: Rng


func _init(rail: RailNetwork, config: Dictionary, rng: Rng) -> void:
	network = rail
	_rng = rng
	speed = maxf(0.0, float(config.get(KEY_SPEED, 0.0)))
	radius = maxf(0.0, float(config.get(KEY_RADIUS, 0.0)))
	hit_cooldown = maxf(0.0, float(config.get(KEY_HIT_COOLDOWN, 0.0)))
	warn_length = maxf(0.0, float(config.get(KEY_WARN_LENGTH, 0.0)))


func count() -> int:
	return cells.size()


## 追擊的礦車有幾台。
func chaser_count() -> int:
	return chasers.count(1)


## 第 cart 台現在會不會動、撞人（暫停時只有追擊的礦車會）。
func live(cart: int, paused: bool) -> bool:
	return not paused or chasers[cart] != 0


## 第 cart 台的速度、車身半徑、撞到之後的冷卻（地圖礦車用共用值）。
func cart_speed(cart: int) -> float:
	return speeds[cart] if chasers[cart] != 0 else speed


func cart_radius(cart: int) -> float:
	return radii[cart] if chasers[cart] != 0 else radius


func cart_cooldown(cart: int) -> float:
	return cooldown_times[cart] if chasers[cart] != 0 else hit_cooldown


## 放 total 台在隨機的軌道格上（離 avoid 至少 SPAWN_CLEARANCE；找不到時放寬），方向隨機選一個出口。
func spawn(total: int, avoid: Vector2) -> void:
	var candidates: Array[Vector2i] = []
	for cell: Vector2i in network.cells():
		if (
			network.exits(cell).size() > 0
			and network.point_of(cell).distance_to(avoid) >= SPAWN_CLEARANCE
		):
			candidates.append(cell)
	if candidates.is_empty():
		candidates = network.cells()
	for k: int in total:
		if candidates.is_empty():
			return
		var cell: Vector2i = candidates[_rng.randi_range(0, candidates.size() - 1)]
		var choices: Array[Vector2i] = network.exits(cell)
		if choices.is_empty():
			continue
		place(cells.size(), cell, choices[_rng.randi_range(0, choices.size() - 1)])


## 把第 cart 台放在 cell 的中心、朝 heading（cart = count() 時新增一台地圖礦車）。情境與測試也用它。
func place(cart: int, cell: Vector2i, heading: Vector2i) -> void:
	if cart >= cells.size():
		_append(cell, heading)
		return
	cells[cart] = cell
	headings[cart] = heading
	progress[cart] = 0.0
	positions[cart] = network.point_of(cell)
	player_cooldowns[cart] = 0.0
	mob_cooldowns[cart].clear()


## 有沒有離 player 至少 min_distance、有出口的軌道格（加開礦車放不放得了）。
func has_cell_beyond(player: Vector2, min_distance: float) -> bool:
	for cell: Vector2i in network.cells():
		if (
			network.exits(cell).size() > 0
			and network.point_of(cell).distance_to(player) >= min_distance
		):
			return true
	return false


## 加開 total 台追擊的礦車要放的格子：有出口、離 player 至少 min_distance 的軌道格裡最近的；第二台起
## 先找「到玩家的方向和已選的每一台都相差 90° 以上」的（2 台就是玩家的兩側，從兩頭開過來），找不到才
## 找最近的；同樣近時照格子座標排。不夠的就少放。
func plan_cells(total: int, player: Vector2, min_distance: float) -> Array[Vector2i]:
	var candidates: Array[Vector2i] = []
	for cell: Vector2i in network.cells():
		if (
			network.exits(cell).size() > 0
			and network.point_of(cell).distance_to(player) >= min_distance
		):
			candidates.append(cell)
	candidates.sort_custom(
		func(a: Vector2i, b: Vector2i) -> bool:
			var da: float = network.point_of(a).distance_squared_to(player)
			var db: float = network.point_of(b).distance_squared_to(player)
			if da != db:
				return da < db
			return a.x < b.x if a.x != b.x else a.y < b.y
	)
	var picked: Array[Vector2i] = []
	var sides: Array[Vector2] = []
	for k: int in total:
		var choice: int = -1
		for i: int in candidates.size():
			var side: Vector2 = (network.point_of(candidates[i]) - player).normalized()
			var apart: bool = true
			for taken: Vector2 in sides:
				if side.dot(taken) > 0.0:
					apart = false
					break
			if apart:
				choice = i
				break
		if choice < 0 and not candidates.is_empty():
			choice = 0
		if choice < 0:
			break
		picked.append(candidates[choice])
		sides.append((network.point_of(candidates[choice]) - player).normalized())
		candidates.remove_at(choice)
	return picked


## 加開一台追擊的礦車：在 cell 的中心、朝下一格離 player 最近的出口。回傳它的索引（cell 沒有出口時 -1）。
func add_chaser(
	cell: Vector2i,
	player: Vector2,
	cart_speed: float,
	cart_radius: float,
	lifetime: float,
	ratio: float,
	cooldown: float,
	source: int
) -> int:
	var choices: Array[Vector2i] = network.exits(cell)
	if choices.is_empty():
		return -1
	var cart: int = _append(cell, _toward(cell, choices, player))
	speeds[cart] = maxf(0.0, cart_speed)
	radii[cart] = maxf(0.0, cart_radius)
	cooldown_times[cart] = maxf(0.0, cooldown)
	hit_ratios[cart] = clampf(ratio, 0.0, 1.0)
	lifetimes[cart] = maxf(0.0, lifetime)
	sources[cart] = source
	chasers[cart] = 1
	return cart


## 拿掉全部追擊的礦車（頭目對戰結束時）。
func clear_chasers() -> void:
	for cart: int in range(cells.size() - 1, -1, -1):
		if chasers[cart] != 0:
			_remove(cart)


## 前進一步：到期的追擊礦車先消失，再移動、撞到玩家與怪的判定。enemies 是 null 時不判定怪；
## paused：地圖自己的礦車不動（live）。
func step(
	delta: float,
	player_position: Vector2,
	player_radius: float,
	enemies: EnemyManager,
	paused: bool = false
) -> void:
	step_player_carts.clear()
	step_player_hits = 0
	step_mob_hits.clear()
	if delta <= 0.0:
		return
	for cart: int in range(cells.size() - 1, -1, -1):
		if chasers[cart] == 0:
			continue
		lifetimes[cart] -= delta
		if lifetimes[cart] <= 0.0:
			_remove(cart)
	for cart: int in cells.size():
		if not live(cart, paused):
			continue
		_move(cart, cart_speed(cart) * delta, player_position)
		player_cooldowns[cart] = maxf(0.0, player_cooldowns[cart] - delta)
		var reach: float = cart_radius(cart) + player_radius
		if (
			player_cooldowns[cart] <= 0.0
			and positions[cart].distance_squared_to(player_position) < reach * reach
		):
			player_cooldowns[cart] = cart_cooldown(cart)
			step_player_carts.append(cart)
		if enemies != null:
			_hit_mobs(cart, delta, enemies)
	step_player_hits = step_player_carts.size()


## 礦車前進的方向（世界座標，單位向量）。
func heading_vector(cart: int) -> Vector2:
	return Vector2(headings[cart])


## 預警光的終點（沿目前方向往前 warn_length）。
func warn_end(cart: int) -> Vector2:
	return positions[cart] + heading_vector(cart) * warn_length


func _append(cell: Vector2i, heading: Vector2i) -> int:
	cells.append(cell)
	headings.append(heading)
	progress.append(0.0)
	positions.append(network.point_of(cell))
	speeds.append(speed)
	radii.append(radius)
	cooldown_times.append(hit_cooldown)
	hit_ratios.append(0.0)
	lifetimes.append(INF)
	sources.append(MAP_SOURCE)
	chasers.append(0)
	player_cooldowns.append(0.0)
	mob_cooldowns.append({})
	return cells.size() - 1


func _remove(cart: int) -> void:
	cells.remove_at(cart)
	headings.remove_at(cart)
	progress.remove_at(cart)
	positions.remove_at(cart)
	speeds.remove_at(cart)
	radii.remove_at(cart)
	cooldown_times.remove_at(cart)
	hit_ratios.remove_at(cart)
	lifetimes.remove_at(cart)
	sources.remove_at(cart)
	chasers.remove_at(cart)
	player_cooldowns.remove_at(cart)
	mob_cooldowns.remove_at(cart)


## choices 裡下一格離 target 最近的方向（同樣近取前面的）。
func _toward(cell: Vector2i, choices: Array[Vector2i], target: Vector2) -> Vector2i:
	var best: Vector2i = choices[0]
	var best_sq: float = INF
	for direction: Vector2i in choices:
		var distance_sq: float = network.point_of(cell + direction).distance_squared_to(target)
		if distance_sq < best_sq:
			best_sq = distance_sq
			best = direction
	return best


func _move(cart: int, distance: float, player: Vector2) -> void:
	var tile: float = network.tile_size
	while distance > 0.0:
		var remaining: float = (1.0 - progress[cart]) * tile
		if distance < remaining:
			progress[cart] += distance / tile
			break
		distance -= remaining
		cells[cart] += headings[cart]
		progress[cart] = 0.0
		var choices: Array[Vector2i] = network.onward(cells[cart], headings[cart])
		if choices.is_empty():
			break
		if chasers[cart] != 0:
			headings[cart] = _toward(cells[cart], choices, player)
		else:
			headings[cart] = (
				choices[0]
				if choices.size() == 1
				else choices[_rng.randi_range(0, choices.size() - 1)]
			)
	positions[cart] = (
		network.point_of(cells[cart]) + Vector2(headings[cart]) * progress[cart] * tile
	)


func _hit_mobs(cart: int, delta: float, enemies: EnemyManager) -> void:
	var cooldowns: Dictionary = mob_cooldowns[cart]
	for uid: Variant in cooldowns.keys():
		var left: float = float(cooldowns[uid]) - delta
		if left <= 0.0:
			cooldowns.erase(uid)
		else:
			cooldowns[uid] = left
	for index: int in enemies.query_circle(positions[cart], cart_radius(cart)):
		if not MapHazards.affects(enemies, index):
			continue
		var uid: int = enemies.uids[index]
		if cooldowns.has(uid):
			continue
		cooldowns[uid] = cart_cooldown(cart)
		step_mob_hits.append(index)
