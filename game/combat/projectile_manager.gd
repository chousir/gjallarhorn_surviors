class_name ProjectileManager
extends RefCounted
## 玩家投射物的管理器（04-architecture.md 第 5 節）：結構陣列 + 固定容量，不建立節點。
## 座標是 XZ 平面的 Vector2(x, z)。
##
## 每一步，每個投射物從目前位置直線走到下一個位置，以線段判定沿途第一個碰到的怪物
## （EnemyManager.query_segment），所以截圖造成的長幀也不會穿過小隻的怪。
## 命中一隻怪就消失；有貫穿機率的投射物每穿過一隻怪重新擲骰（03-formulas.md 第 12 節），成功就繼續飛。
## 碰到障礙物、離開地圖或飛完射程也消失。
## 容量滿了再發射的投射物直接放棄（fire 回傳 false）。
## 移除時把最後一個搬到空位，所以索引不穩定，外部不要保存索引。不依賴場景樹。

## 每顆投射物記住最近穿過的幾隻怪。
const PIERCE_MEMORY: int = 4

var count: int = 0
var capacity: int = 0
var positions: PackedVector2Array = []
## 速度（單位／秒）。
var velocities: PackedVector2Array = []
var radii: PackedFloat32Array = []
var damages: PackedFloat32Array = []
## 剩餘的飛行時間（秒）。
var lifetimes: PackedFloat32Array = []
var sources: PackedStringArray = []
## 發射時是否判定為爆擊（1 = 爆擊；傷害在發射當下就決定）。
var crits: PackedByteArray = []
## 傷害類型（HitLog.TYPE_*）。
var damage_types: PackedByteArray = []
## 追蹤：目標怪物的唯一識別碼（0 = 不追蹤）、上次找到牠的索引（快取）、每秒最多轉多少弧度。
var homing_uids: PackedInt32Array = []
var homing_indices: PackedInt32Array = []
var turn_rates: PackedFloat32Array = []
## 貫穿（S1.5-07、第 12 節）：每顆的貫穿機率，以及最近穿過的 PIERCE_MEMORY 隻怪的唯一識別碼
## （環狀記錄；投射物在一隻怪的身體裡會停留好幾幀，不記下來會在重疊的兩隻之間來回打）。
var pierce_chances: PackedFloat32Array = []
var pierced: PackedInt32Array = []
var pierced_counts: PackedInt32Array = []
## 貫穿擲骰用的亂數（Battle 給戰鬥亂數）；只有貫穿機率 > 0 的投射物會擲。
var rng: Rng
## 累計發射數、命中數、因容量不足而放棄的發射數。
var total_fired: int = 0
var total_hits: int = 0
var total_dropped: int = 0

var _map: ArenaMap
## 射程換算飛行時間時多給的比例（飛到射程邊緣的怪還在移動）。
var _lifetime_slack: float = 1.0


## config：balance.json 的 "projectiles" 區段。
func _init(map: ArenaMap, config: Dictionary) -> void:
	_map = map
	capacity = int(config.get("capacity", 0))
	_lifetime_slack = float(config.get("lifetime_slack", 1.0))
	positions.resize(capacity)
	velocities.resize(capacity)
	radii.resize(capacity)
	damages.resize(capacity)
	lifetimes.resize(capacity)
	sources.resize(capacity)
	crits.resize(capacity)
	damage_types.resize(capacity)
	homing_uids.resize(capacity)
	homing_indices.resize(capacity)
	turn_rates.resize(capacity)
	pierce_chances.resize(capacity)
	pierced.resize(capacity * PIERCE_MEMORY)
	pierced_counts.resize(capacity)


## 從 origin 往 direction（單位向量）發射；飛行距離約為 range（乘上 lifetime_slack）。
## 容量已滿時放棄並回傳 false。
func fire(
	origin: Vector2,
	direction: Vector2,
	speed: float,
	radius: float,
	damage: float,
	reach: float,
	source_id: String,
	is_crit: bool = false,
	damage_type: int = HitLog.TYPE_PHYSICAL
) -> bool:
	if count >= capacity or speed <= 0.0:
		total_dropped += 1
		return false
	positions[count] = origin
	velocities[count] = direction * speed
	radii[count] = radius
	damages[count] = damage
	lifetimes[count] = reach / speed * _lifetime_slack
	sources[count] = source_id
	crits[count] = 1 if is_crit else 0
	damage_types[count] = damage_type
	homing_uids[count] = 0
	homing_indices[count] = EnemyManager.NONE
	turn_rates[count] = 0.0
	pierce_chances[count] = 0.0
	pierced_counts[count] = 0
	count += 1
	total_fired += 1
	return true


## 讓最後發射的那一顆變成追蹤彈：追蹤唯一識別碼 uid 的怪，每秒最多轉 turn_rate 弧度。
func set_last_homing(uid: int, turn_rate: float) -> void:
	if count == 0 or uid <= 0:
		return
	homing_uids[count - 1] = uid
	turn_rates[count - 1] = turn_rate


## 讓最後發射的那一顆有貫穿機率 chance（每穿過一隻怪重新擲骰）。
func set_last_pierce(chance: float) -> void:
	if count == 0:
		return
	pierce_chances[count - 1] = chance


func clear() -> void:
	count = 0


## 前進一步：移動、命中（記到 log）、移除消失的投射物。
func step(delta: float, enemies: EnemyManager, hit_log: HitLog) -> void:
	if delta <= 0.0:
		return
	var near: PackedByteArray = _map.obstacle_near_cells()
	var size: Vector2i = _map.grid_size()
	var i: int = 0
	while i < count:
		if homing_uids[i] > 0:
			_steer(i, delta, enemies)
		var from: Vector2 = positions[i]
		var to: Vector2 = from + velocities[i] * delta
		var radius: float = radii[i]
		var chance: float = pierce_chances[i]
		var target: int = EnemyManager.NONE
		if chance > 0.0:
			target = enemies.query_segment(
				from, to, radius, pierced, i * PIERCE_MEMORY, mini(pierced_counts[i], PIERCE_MEMORY)
			)
		else:
			target = enemies.query_segment(from, to, radius)
		var gone: bool = false
		if target != EnemyManager.NONE:
			var uid: int = enemies.uids[target]
			hit_log.strike(enemies, target, damages[i], sources[i], crits[i] != 0, damage_types[i])
			total_hits += 1
			gone = not (chance > 0.0 and rng != null and rng.chance(chance))
			if not gone:
				pierced[i * PIERCE_MEMORY + pierced_counts[i] % PIERCE_MEMORY] = uid
				pierced_counts[i] += 1
		if not gone:
			if _maybe_blocked(near, size, to) and not _map.segment_clear(from, to, radius):
				gone = true
			else:
				lifetimes[i] -= delta
				gone = lifetimes[i] <= 0.0
		if gone:
			_remove(i)
			continue
		positions[i] = to
		i += 1


## 追蹤彈：朝目標轉向（每秒最多 turn_rate 弧度）。目標死亡後就直線飛（不換目標）。
## 目標的索引先用快取，對不上識別碼時才重新搜尋（只在有怪被移除之後發生）。
func _steer(i: int, delta: float, enemies: EnemyManager) -> void:
	var index: int = homing_indices[i]
	if index < 0 or index >= enemies.count or enemies.uids[index] != homing_uids[i]:
		index = enemies.index_of_uid(homing_uids[i])
		homing_indices[i] = index
		if index == EnemyManager.NONE:
			homing_uids[i] = 0
			return
	var velocity: Vector2 = velocities[i]
	var wanted: float = velocity.angle_to(enemies.positions[index] - positions[i])
	var limit: float = turn_rates[i] * delta
	velocities[i] = velocity.rotated(clampf(wanted, -limit, limit))


## 終點所在的格附近有沒有障礙物或地圖邊界（沒有建立障礙物索引時一律當作有）。
## 索引的範圍（最大怪物半徑 + 一格，由 EnemyManager 建立）遠大於投射物一幀的移動距離加半徑，
## 只看終點就夠。地圖外的點會落在邊緣格，邊緣格一律標記為「附近有邊界」。
func _maybe_blocked(near: PackedByteArray, size: Vector2i, point: Vector2) -> bool:
	if near.is_empty():
		return true
	var cell: Vector2i = _map.cell_of(point)
	return near[cell.y * size.x + cell.x] != 0


func _remove(index: int) -> void:
	var last: int = count - 1
	if index != last:
		positions[index] = positions[last]
		velocities[index] = velocities[last]
		radii[index] = radii[last]
		damages[index] = damages[last]
		lifetimes[index] = lifetimes[last]
		sources[index] = sources[last]
		crits[index] = crits[last]
		damage_types[index] = damage_types[last]
		homing_uids[index] = homing_uids[last]
		homing_indices[index] = homing_indices[last]
		turn_rates[index] = turn_rates[last]
		pierce_chances[index] = pierce_chances[last]
		pierced_counts[index] = pierced_counts[last]
		for k: int in PIERCE_MEMORY:
			pierced[index * PIERCE_MEMORY + k] = pierced[last * PIERCE_MEMORY + k]
	count = last
