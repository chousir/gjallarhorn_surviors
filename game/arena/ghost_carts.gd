class_name GhostCarts
extends RefCounted
## 靈異礦車（SX-22；地圖檔 hazards.ghost_carts）：幾台發光的礦車沿著軌道網（RailNetwork）一直跑。
## - 一格一格走：到了下一格的中心就選下一個方向——岔路隨機選一條、不回頭；前面沒路（死路）才回頭。
## - 是會移動的危險物，不是障礙物（不擋路，流場也不管它）。
## - 撞到玩家（車身與玩家的身體重疊）：記一下，由 MapHazards 扣玩家最大 HP 的 hit_ratio；同一台撞到之後
##   hit_cooldown 秒內不再判定。
## - 撞到怪：一般怪與菁英記一下（由 MapHazards 扣牠最大 HP 的 mob_hit_ratio），同一台對同一隻怪也有
##   hit_cooldown；頭目與災主不受影響（否則玩家會把頭目引到軌道上）。
## - 前方的預警光長 warn_length（顯示用：沿目前的方向往前）。
## 數量少（3～4 台），用平行陣列。不依賴場景樹；亂數由 MapHazards 給（不動戰鬥的亂數）。

const KEY_COUNT: String = "count"
const KEY_SPEED: String = "speed"
const KEY_RADIUS: String = "radius"
const KEY_HIT_COOLDOWN: String = "hit_cooldown"
const KEY_WARN_LENGTH: String = "warn_length"
## 出發的格子離玩家至少這麼遠（世界單位），免得一開局就撞上。
const SPAWN_CLEARANCE: float = 16.0

var network: RailNetwork
var speed: float = 0.0
var radius: float = 0.0
var hit_cooldown: float = 0.0
var warn_length: float = 0.0
## 每台：剛離開的格子、前進的方向、這一格走了多少（0～1）、位置。
var cells: Array[Vector2i] = []
var headings: Array[Vector2i] = []
var progress: PackedFloat32Array = []
var positions: PackedVector2Array = []
## 每台：撞到玩家之後的冷卻（秒）；撞到怪的冷卻（怪物 uid → 剩餘秒數）。
var player_cooldowns: PackedFloat32Array = []
var mob_cooldowns: Array[Dictionary] = []
## 這一步撞到玩家的礦車數、撞到的怪物索引。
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


## 把第 cart 台放在 cell 的中心、朝 heading（cart = count() 時新增一台）。情境與測試也用它。
func place(cart: int, cell: Vector2i, heading: Vector2i) -> void:
	if cart >= cells.size():
		cells.append(cell)
		headings.append(heading)
		progress.append(0.0)
		positions.append(network.point_of(cell))
		player_cooldowns.append(0.0)
		mob_cooldowns.append({})
		return
	cells[cart] = cell
	headings[cart] = heading
	progress[cart] = 0.0
	positions[cart] = network.point_of(cell)
	player_cooldowns[cart] = 0.0
	mob_cooldowns[cart].clear()


## 前進一步：移動、撞到玩家與怪的判定。enemies 是 null 時不判定怪。
func step(
	delta: float, player_position: Vector2, player_radius: float, enemies: EnemyManager
) -> void:
	step_player_hits = 0
	step_mob_hits.clear()
	if delta <= 0.0:
		return
	for cart: int in cells.size():
		_move(cart, speed * delta)
		player_cooldowns[cart] = maxf(0.0, player_cooldowns[cart] - delta)
		var reach: float = radius + player_radius
		if (
			player_cooldowns[cart] <= 0.0
			and positions[cart].distance_squared_to(player_position) < reach * reach
		):
			player_cooldowns[cart] = hit_cooldown
			step_player_hits += 1
		if enemies != null:
			_hit_mobs(cart, delta, enemies)


## 礦車前進的方向（世界座標，單位向量）。
func heading_vector(cart: int) -> Vector2:
	return Vector2(headings[cart])


## 預警光的終點（沿目前方向往前 warn_length）。
func warn_end(cart: int) -> Vector2:
	return positions[cart] + heading_vector(cart) * warn_length


func _move(cart: int, distance: float) -> void:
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
		headings[cart] = (
			choices[0] if choices.size() == 1 else choices[_rng.randi_range(0, choices.size() - 1)]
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
	for index: int in enemies.query_circle(positions[cart], radius):
		if not MapHazards.affects(enemies, index):
			continue
		var uid: int = enemies.uids[index]
		if cooldowns.has(uid):
			continue
		cooldowns[uid] = hit_cooldown
		step_mob_hits.append(index)
