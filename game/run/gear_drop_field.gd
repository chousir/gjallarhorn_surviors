class_name GearDropField
extends RefCounted
## 遠征中地上的永久裝備與卡片（WP5.2）：掉在怪物死亡的位置附近，玩家走近（magnet_radius）就飛過來，
## 進入 collect_radius 即撿起，加進 collected（這一局的收穫，結算時寫進帳號檔）。磁鐵會把全部吸過來。
## 參數在 balance.json 的 loot。數量很少（每局最多約十件），用一般陣列。座標是 XZ 平面的 Vector2。
##
## 規則【提案】：陣亡或放棄時還在地上的不算；通關（擊殺災主）時地上剩下的全部自動撿起
## （災主一死遠征就結束，它的掉落來不及走過去撿）。

## 檢查落點時掉落物的半徑。
const DROP_RADIUS: float = 0.5

## 地上的掉落物：位置、內容（GearDrops 的掉落物字典）、飛行速度（0 = 還沒被吸住）。
var positions: PackedVector2Array = []
var drop_list: Array[Dictionary] = []
var speeds: PackedFloat32Array = []
## 這一局撿到的（依撿起的順序）。
var collected: Array[Dictionary] = []
## 這一步撿到的（顯示端用；每次 step 開頭清空）。
var step_collected: Array[Dictionary] = []
## 地上放不下而直接收進 collected 的件數（容量是保險，正常不會發生）。
var overflowed: int = 0

var _capacity: int = 0
var _scatter: float = 0.0
var _magnet_radius: float = 0.0
var _collect_radius: float = 0.0
var _attract_speed: float = 0.0
var _attract_acceleration: float = 0.0


## config：balance.json 的 loot。
func _init(config: Dictionary) -> void:
	_capacity = int(config.get("field_capacity", 0))
	_scatter = float(config.get("drop_scatter", 0.0))
	_magnet_radius = float(config.get("magnet_radius", 0.0))
	_collect_radius = float(config.get("collect_radius", 0.0))
	_attract_speed = float(config.get("attract_speed", 0.0))
	_attract_acceleration = float(config.get("attract_acceleration", 0.0))


func count() -> int:
	return positions.size()


## 在 point 附近（隨機偏移 drop_scatter 以內，同時掉兩件時不會疊在一起）放一個掉落物。
## 落點在障礙物裡或地圖外時退回 point。地上已滿時直接收進 collected。
func drop(point: Vector2, drop_data: Dictionary, map: ArenaMap, rng: Rng) -> void:
	if positions.size() >= _capacity:
		collected.append(drop_data)
		overflowed += 1
		return
	var at: Vector2 = point
	if _scatter > 0.0:
		var offset: Vector2 = Vector2.from_angle(rng.randf_range(0.0, TAU)) * _scatter
		var candidate: Vector2 = point + offset
		if map == null:
			at = candidate
		else:
			candidate = map.clamp_to_bounds(candidate, DROP_RADIUS)
			if not map.overlaps_circle(candidate, DROP_RADIUS):
				at = candidate
	positions.append(at)
	drop_list.append(drop_data)
	speeds.append(0.0)


## 玩家附近的飛過來、碰到的撿起。
func step(delta: float, player_position: Vector2) -> void:
	step_collected.clear()
	var index: int = positions.size() - 1
	while index >= 0:
		var to_player: Vector2 = player_position - positions[index]
		var distance: float = to_player.length()
		if speeds[index] <= 0.0 and distance <= _magnet_radius:
			speeds[index] = _attract_speed
		if speeds[index] > 0.0:
			speeds[index] += _attract_acceleration * delta
			var move: float = speeds[index] * delta
			positions[index] = (
				player_position
				if move >= distance
				else positions[index] + to_player / distance * move
			)
			distance = maxf(0.0, distance - move)
		if distance <= _collect_radius:
			_take(index)
		index -= 1


## 磁鐵：地上的全部開始飛向玩家。
func attract_all() -> void:
	for index: int in speeds.size():
		if speeds[index] <= 0.0:
			speeds[index] = _attract_speed


## 地上剩下的全部撿起（通關時）。
func collect_all() -> void:
	while not positions.is_empty():
		_take(positions.size() - 1)


func clear() -> void:
	positions.clear()
	drop_list.clear()
	speeds.clear()


func _take(index: int) -> void:
	collected.append(drop_list[index])
	step_collected.append(drop_list[index])
	positions.remove_at(index)
	drop_list.remove_at(index)
	speeds.remove_at(index)
