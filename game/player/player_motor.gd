class_name PlayerMotor
extends RefCounted
## 玩家移動的邏輯（XZ 平面，Vector2(x, z)）：鍵盤方向移動、點地移動、碰撞、朝向。
##
## 規則（S1.4-01）：
## - 鍵盤八方向，斜向正規化（斜走與直走一樣快）。
## - 點地移動以 GridPathFinder 繞過障礙；有鍵盤輸入時立刻取消點地移動。
## - 碰撞交給 ArenaMap.resolve_circle：沿牆滑動、不卡角、不出界。
## - 朝向跟隨移動方向，站著不動時保持原本的朝向。
## 不依賴場景樹；顯示由 Arena 讀取 position 與 facing。

## 移動量小於這個值視為沒有移動（不更新朝向、不累計卡住）。
const MOVE_EPSILON: float = 0.000001

var map: ArenaMap
var path_finder: GridPathFinder
## 目前位置。
var position: Vector2 = Vector2.ZERO
## 朝向（單位向量）。預設朝向鏡頭（+Z，畫面下方）。
var facing: Vector2 = Vector2(0.0, 1.0)
## 上一步實際的速度（單位／秒）。
var velocity: Vector2 = Vector2.ZERO
## 每秒移動距離（= base_move_speed × (1 + 移動速度加成)，Battle.refresh_stats 同步）。
var move_speed: float = 0.0
## 異常狀態的移速倍數（定身 0、緩速 1 − 強度；Battle.move_player 每步設定）。
var speed_scale: float = 1.0
## 平衡區段 player.move_speed。
var base_move_speed: float = 0.0
## 碰撞半徑。
var radius: float = 0.0

## 點地移動剩下的轉折點（第一個是下一個要去的點）。
var _path: PackedVector2Array = []
var _stuck_time_limit: float = 0.0
var _stuck_progress_ratio: float = 0.0
var _stuck_timer: float = 0.0


## player：平衡區段 的 "player" 區段；navigation：平衡區段 的 "navigation" 區段。
func _init(arena_map: ArenaMap, player: Dictionary, navigation: Dictionary) -> void:
	map = arena_map
	base_move_speed = float(player.get("move_speed", 0.0))
	move_speed = base_move_speed
	radius = float(player.get("radius", 0.0))
	_stuck_time_limit = float(navigation.get("stuck_time", 0.0))
	_stuck_progress_ratio = float(navigation.get("stuck_progress_ratio", 0.0))
	path_finder = GridPathFinder.new(map, radius, float(navigation.get("grid_margin", 0.0)))
	position = map.resolve_circle(map.spawn, radius)


## 點地移動：規劃前往 target 的路徑。找不到任何可走的路時回傳 false 並停下。
func set_destination(target: Vector2) -> bool:
	_path = path_finder.find_path(position, target)
	_stuck_timer = 0.0
	return not _path.is_empty()


func clear_destination() -> void:
	_path.clear()
	_stuck_timer = 0.0


func has_destination() -> bool:
	return not _path.is_empty()


## 點地移動的最終目的地；沒有時回傳目前位置。
func get_destination() -> Vector2:
	return _path[-1] if not _path.is_empty() else position


## 剩下的轉折點（複本）。
func get_path_points() -> PackedVector2Array:
	return _path.duplicate()


## 前進一步。input_direction 是鍵盤方向（x = 右，y = 下／+Z）；非零時取消點地移動。
func step(input_direction: Vector2, delta: float) -> void:
	if delta <= 0.0:
		return
	var desired: Vector2 = Vector2.ZERO
	if input_direction.length_squared() > MOVE_EPSILON:
		clear_destination()
		desired = input_direction.normalized() * move_speed * speed_scale * delta
	elif not _path.is_empty():
		desired = _advance_along_path(move_speed * speed_scale * delta)
	if desired.length_squared() <= MOVE_EPSILON:
		velocity = Vector2.ZERO
		return
	var before: Vector2 = position
	position = map.resolve_circle(position + desired, radius)
	var moved: Vector2 = position - before
	velocity = moved / delta
	facing = desired.normalized()
	_update_stuck(moved.length(), desired.length(), delta)


## 沿路徑前進 budget 的距離，經過的轉折點會被移除；回傳預期的位移。
func _advance_along_path(budget: float) -> Vector2:
	var point: Vector2 = position
	var remaining: float = budget
	while not _path.is_empty() and remaining > 0.0:
		var to_next: Vector2 = _path[0] - point
		var distance: float = to_next.length()
		if distance <= remaining:
			point = _path[0]
			remaining -= distance
			_path.remove_at(0)
		else:
			point += to_next / distance * remaining
			remaining = 0.0
	return point - position


## 點地移動被擋住（實際移動量長時間遠小於預期）就放棄，避免原地空跑。
func _update_stuck(moved: float, desired: float, delta: float) -> void:
	if _path.is_empty():
		_stuck_timer = 0.0
		return
	if moved < desired * _stuck_progress_ratio:
		_stuck_timer += delta
		if _stuck_timer >= _stuck_time_limit:
			clear_destination()
	else:
		_stuck_timer = 0.0
