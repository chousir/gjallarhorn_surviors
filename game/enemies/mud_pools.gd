class_name MudPools
extends RefCounted
## 死後的泥坑（特性 mud_death_pool，展開成怪物的 slow_pool；M-48、SX-50）：有這個特性的怪被打死時，
## 在死亡位置留下半徑 radius 的泥坑 duration 秒。不扣血、不擋路、不影響尋路。
## - 玩家：中心點在泥坑裡時移速 × player_speed_factor（和異常狀態、地圖水坑相乘，Battle.move_player），
##   離開（或泥坑消失）後 linger 秒才恢復。衝刺與瞬移的距離不受影響（PlayerMotor 只看 speed_scale 是不是 0）。
## - 怪：counts_as_puddle 的泥坑算水坑，puddle_haste 的怪在裡面照樣提速（EnemyManager._terrain_factor）。
## 同場最多 max_pools 灘（各種怪取最大），滿了就蓋掉最舊的。EnemyManager.step 推進倒數。
## 只有真的被打死才留（Battle 的擊殺結算經由 DeathFire.drop），清場與回收不留。不依賴場景樹。

const KEY_RADIUS: String = "radius"
const KEY_DURATION: String = "duration"
const KEY_PLAYER_FACTOR: String = "player_speed_factor"
const KEY_LINGER: String = "linger"
const KEY_MAX_POOLS: String = "max_pools"
const KEY_PUDDLE: String = "counts_as_puddle"
## 算水坑的泥坑的查詢格（公尺）：每格記下和它重疊的格位，puddle_haste 的怪每幀查一次，
## 格子裡沒有就不必逐灘比對。
const CELL_SIZE: float = 4.0

## 種類索引 → slow_pool（沒有的是空物件）。
var type_pools: Array[Dictionary] = []
## 每個格位：圓心、半徑、剩下的秒數（≤ 0 = 空的）、玩家移速倍率、離開後的延遲、算不算水坑、總秒數。
var centers: PackedVector2Array = []
var radii: PackedFloat32Array = []
var remaining: PackedFloat32Array = []
var factors: PackedFloat32Array = []
var lingers: PackedFloat32Array = []
var puddle_like: PackedByteArray = []
var durations: PackedFloat32Array = []
## 留下過幾灘（測試與情境用）。
var total_dropped: int = 0
var _next: int = 0
var _live: int = 0
## 格子座標 → 和那一格重疊、算水坑的格位。
var _cells: Dictionary[Vector2i, PackedInt32Array] = {}
## 玩家最近一次踩到的泥坑的倍率、離開後還剩幾秒恢復。
var _player_factor: float = 1.0
var _player_linger: float = 0.0


## roster：Battle 的種類表（含菁英版，菁英照原本的怪）。沒有任何一種怪有這個特性時回傳 null。
static func from_roster(roster: Array[Dictionary]) -> MudPools:
	var pools: MudPools = MudPools.new()
	var capacity: int = 0
	for monster: Dictionary in roster:
		var pool: Dictionary = monster.get(MonsterAbilities.KEY_SLOW_POOL, {})
		pools.type_pools.append(pool)
		if not pool.is_empty():
			capacity = maxi(capacity, maxi(1, int(pool.get(KEY_MAX_POOLS, 1))))
	if capacity == 0:
		return null
	pools.centers.resize(capacity)
	pools.radii.resize(capacity)
	pools.remaining.resize(capacity)
	pools.factors.resize(capacity)
	pools.lingers.resize(capacity)
	pools.puddle_like.resize(capacity)
	pools.durations.resize(capacity)
	return pools


func capacity() -> int:
	return remaining.size()


## 目前有幾灘（測試與情境用）。
func live_count() -> int:
	return _live


## 種類 type_index 的怪死在 position：有這個特性就留下泥坑（滿了蓋掉最舊的）。
func drop(type_index: int, position: Vector2) -> void:
	var pool: Dictionary = type_pools[type_index]
	if pool.is_empty():
		return
	var duration: float = float(pool.get(KEY_DURATION, 0.0))
	if duration <= 0.0:
		return
	var slot: int = _next
	_next = (_next + 1) % capacity()
	if remaining[slot] <= 0.0:
		_live += 1
	elif puddle_like[slot] != 0:
		_cover(slot, false)
	centers[slot] = position
	radii[slot] = maxf(0.0, float(pool.get(KEY_RADIUS, 0.0)))
	remaining[slot] = duration
	durations[slot] = duration
	factors[slot] = clampf(float(pool.get(KEY_PLAYER_FACTOR, 1.0)), 0.0, 1.0)
	lingers[slot] = maxf(0.0, float(pool.get(KEY_LINGER, 0.0)))
	puddle_like[slot] = 1 if bool(pool.get(KEY_PUDDLE, false)) else 0
	if puddle_like[slot] != 0:
		_cover(slot, true)
	total_dropped += 1


## 倒數（EnemyManager.step 呼叫）。
func step(delta: float) -> void:
	_player_linger = maxf(0.0, _player_linger - delta)
	if _live == 0:
		return
	for slot: int in remaining.size():
		if remaining[slot] > 0.0:
			remaining[slot] -= delta
			if remaining[slot] <= 0.0:
				_live -= 1
				if puddle_like[slot] != 0:
					_cover(slot, false)


## 這個點在不在算水坑的泥坑裡（puddle_haste 的怪用）。
func in_puddle(point: Vector2) -> bool:
	if _cells.is_empty():
		return false
	var key: Vector2i = Vector2i(floori(point.x / CELL_SIZE), floori(point.y / CELL_SIZE))
	if not _cells.has(key):
		return false
	for slot: int in _cells[key]:
		if point.distance_squared_to(centers[slot]) <= radii[slot] * radii[slot]:
			return true
	return false


## 站在這個點的玩家移速倍率：在泥坑裡就是那灘的倍率，剛離開的 linger 秒內維持，否則 1。
func player_multiplier(point: Vector2) -> float:
	var slot: int = _find(point)
	if slot >= 0:
		_player_factor = factors[slot]
		_player_linger = lingers[slot]
		return _player_factor
	return _player_factor if _player_linger > 0.0 else 1.0


## 全部拿掉（清場、頭目對戰、試煉場）。
func clear() -> void:
	remaining.fill(0.0)
	_live = 0
	_cells.clear()
	_player_linger = 0.0


func _find(point: Vector2) -> int:
	if _live == 0:
		return -1
	for slot: int in remaining.size():
		if remaining[slot] <= 0.0:
			continue
		if point.distance_squared_to(centers[slot]) <= radii[slot] * radii[slot]:
			return slot
	return -1


## 把格位 slot 的泥坑加進（add）或移出它蓋到的每一格。
func _cover(slot: int, add: bool) -> void:
	var center: Vector2 = centers[slot]
	var radius: float = radii[slot]
	var low: Vector2i = Vector2i(
		floori((center.x - radius) / CELL_SIZE), floori((center.y - radius) / CELL_SIZE)
	)
	var high: Vector2i = Vector2i(
		floori((center.x + radius) / CELL_SIZE), floori((center.y + radius) / CELL_SIZE)
	)
	for y: int in range(low.y, high.y + 1):
		for x: int in range(low.x, high.x + 1):
			var key: Vector2i = Vector2i(x, y)
			var slots: PackedInt32Array = _cells.get(key, PackedInt32Array())
			if add:
				slots.append(slot)
			else:
				var at: int = slots.find(slot)
				if at >= 0:
					slots.remove_at(at)
			if slots.is_empty():
				_cells.erase(key)
			else:
				_cells[key] = slots
