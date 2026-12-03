class_name HostileProjectiles
extends RefCounted
## 敵方投射物：遠程怪（屍鬼弓手）的箭、頭目的彈幕。以陣列 + 固定容量實作，沒有節點。
## 直線飛行；這一步的路徑（線段）碰到玩家就造成一下傷害並消失；被障礙物擋住、飛出地圖或飛完射程也消失。
## 傷害是原始值，由 Battle 和接觸傷害一樣套用迴避、護甲與減傷（03-formulas.md 第 9 節）。
## 每一發帶著來源 ID（DamageTakenLog；受傷統計用）與異常狀態（hit_statuses 的 ID，打中時給玩家；空字串 = 沒有）。
## 不依賴場景樹。

var count: int = 0
var capacity: int = 0
var positions: PackedVector2Array = []
var velocities: PackedVector2Array = []
var radii: PackedFloat32Array = []
var damages: PackedFloat32Array = []
## 剩餘的飛行時間（秒）。
var remaining: PackedFloat32Array = []
var sources: PackedInt32Array = []
var statuses: PackedStringArray = []
## 這一步打中玩家的每一下（原始傷害）、來源 ID 與異常狀態；每次 step 開頭清空。
var step_hits: PackedFloat32Array = []
var step_hit_sources: PackedInt32Array = []
var step_hit_statuses: PackedStringArray = []
## 累計發射數、命中數（測試與報告用）。
var total_fired: int = 0
var total_hits: int = 0

var _map: ArenaMap


func _init(map: ArenaMap, max_count: int) -> void:
	_map = map
	capacity = max_count
	positions.resize(capacity)
	velocities.resize(capacity)
	radii.resize(capacity)
	damages.resize(capacity)
	remaining.resize(capacity)
	sources.resize(capacity)
	statuses.resize(capacity)


## 從 from 以 velocity（單位／秒）發射，飛 lifetime 秒。容量滿了回傳 false（放棄這一發）。
func fire(
	from: Vector2,
	velocity: Vector2,
	radius: float,
	damage: float,
	lifetime: float,
	source: int = DamageTakenLog.NONE,
	status: String = ""
) -> bool:
	if count >= capacity or lifetime <= 0.0:
		return false
	positions[count] = from
	velocities[count] = velocity
	radii[count] = radius
	damages[count] = damage
	remaining[count] = lifetime
	sources[count] = source
	statuses[count] = status
	count += 1
	total_fired += 1
	return true


func clear() -> void:
	count = 0


## 前進一步，記下這一步打中玩家的傷害。
func step(delta: float, player_position: Vector2, player_radius: float) -> void:
	step_hits.clear()
	step_hit_sources.clear()
	step_hit_statuses.clear()
	if delta <= 0.0:
		return
	var index: int = 0
	while index < count:
		var from: Vector2 = positions[index]
		var to: Vector2 = from + velocities[index] * delta
		var reach: float = radii[index] + player_radius
		var closest: Vector2 = Geometry2D.get_closest_point_to_segment(player_position, from, to)
		if closest.distance_squared_to(player_position) <= reach * reach:
			step_hits.append(damages[index])
			step_hit_sources.append(sources[index])
			step_hit_statuses.append(statuses[index])
			total_hits += 1
			_remove(index)
			continue
		remaining[index] -= delta
		if (
			remaining[index] <= 0.0
			or not _map.bounds.has_point(to)
			or not _map.line_of_sight_indexed(from, to)
		):
			_remove(index)
			continue
		positions[index] = to
		index += 1


## 把最後一發搬到空位。
func _remove(index: int) -> void:
	var last: int = count - 1
	if index != last:
		positions[index] = positions[last]
		velocities[index] = velocities[last]
		radii[index] = radii[last]
		damages[index] = damages[last]
		remaining[index] = remaining[last]
		sources[index] = sources[last]
		statuses[index] = statuses[last]
	count = last
