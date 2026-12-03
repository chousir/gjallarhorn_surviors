class_name PlayerMotor
extends RefCounted
## 玩家移動的邏輯（XZ 平面，Vector2(x, z)）：鍵盤方向移動、點地移動、碰撞、朝向。
##
## 規則（S1.4-01）：
## - 鍵盤八方向，斜向正規化（斜走與直走一樣快）。
## - 點地移動以 GridPathFinder 繞過障礙；有鍵盤輸入時立刻取消點地移動。
## - 碰撞交給 ArenaMap.resolve_circle：沿牆滑動、不卡角、不出界。
## - 朝向跟隨移動方向，站著不動時保持原本的朝向。
## 閃避（SX-37，03-formulas.md 第 25 節；計算在 DodgeRules）：
## - 衝刺：duration 秒內等速移動 distance 公尺，期間不吃移動輸入；每一小段照常 resolve_circle 貼邊滑。
## - 瞬移：瞬間到落點（路徑被擋就停在擋住之前）；落點太近（臉貼著牆）時留在原地，照樣算發動。
## - 無敵：按下起 dodge_invulnerable 秒（獨立倒數，定身中止衝刺也不縮短）；只擋傷害，由 Battle 判斷。
## - 距離固定，不受移速、緩速、水坑影響；冷卻不吃急速，只在 step 裡倒數（選卡、暫停時不動）。
## - 點地移動中閃避：閃避結束後重新規劃到原本的目的地（不走回已經越過的轉折點）。
## 不依賴場景樹；顯示由 Arena 讀取 position 與 facing。

## try_dodge 的結果。UNAVAILABLE：這個職業沒有閃避，或現在不能操作（Battle 判斷）。
enum DodgeResult { OK, UNAVAILABLE, COOLDOWN, ROOTED }

## 移動量小於這個值視為沒有移動（不更新朝向、不累計卡住）。
const MOVE_EPSILON: float = 0.000001
## 衝刺、無敵剩下的時間小於這個值就算結束（固定步長累減的浮點誤差）。
const DASH_TIME_EPSILON: float = 0.000001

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

## 閃避的種類（DodgeRules.KIND_*；空字串 = 沒有閃避，例如凍結快照的職業資料）。
var dodge_kind: String = ""
var dodge_distance: float = 0.0
var dodge_duration: float = 0.0
var dodge_cooldown: float = 0.0
## 發動後的無敵秒數（0 = 沒有無敵）。
var dodge_invulnerable: float = 0.0
## 無敵剩下的秒數（0 = 不是無敵）。
var invulnerable_left: float = 0.0
## 閃避冷卻剩下的秒數（0 = 可以用）。
var dodge_cooldown_left: float = 0.0
## 衝刺剩下的秒數（0 = 沒有在衝刺）。
var dash_time_left: float = 0.0
## 發動成功的次數。
var dodge_count: int = 0
## 最近一次發動時的位置（特效用）。
var dodge_origin: Vector2 = Vector2.ZERO

## 點地移動剩下的轉折點（第一個是下一個要去的點）。
var _path: PackedVector2Array = []
var _stuck_time_limit: float = 0.0
var _stuck_progress_ratio: float = 0.0
var _stuck_timer: float = 0.0
var _dash_direction: Vector2 = Vector2.ZERO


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


## 閃避的設定（data/classes/ 的 dodge：{kind, distance, duration, cooldown, invulnerable}）。
## 空字典 = 沒有閃避。
func configure_dodge(config: Dictionary) -> void:
	dodge_kind = str(config.get("kind", ""))
	dodge_distance = float(config.get("distance", 0.0))
	dodge_duration = float(config.get("duration", 0.0))
	dodge_cooldown = float(config.get("cooldown", 0.0))
	dodge_invulnerable = float(config.get("invulnerable", 0.0))


func is_dashing() -> bool:
	return dash_time_left > 0.0


func is_invulnerable() -> bool:
	return invulnerable_left > 0.0


## 發動閃避（定身、選卡等由 Battle.move_player 先擋）。input_direction 同 step；回傳 DodgeResult。
func try_dodge(input_direction: Vector2) -> int:
	if dodge_kind != DodgeRules.KIND_DASH and dodge_kind != DodgeRules.KIND_BLINK:
		return DodgeResult.UNAVAILABLE
	if dodge_cooldown_left > 0.0 or is_dashing():
		return DodgeResult.COOLDOWN
	var has_input: bool = input_direction.length_squared() > MOVE_EPSILON
	var path_direction: Vector2 = (
		_path[0] - position if not has_input and not _path.is_empty() else Vector2.ZERO
	)
	var direction: Vector2 = DodgeRules.direction(input_direction, path_direction, facing)
	var origin: Vector2 = position
	if dodge_kind == DodgeRules.KIND_BLINK:
		var landing: Vector2 = DodgeRules.blink_landing(
			map, position, direction, dodge_distance, radius
		)
		# 臉貼著牆時落點離原地不到 1 公分：留在原地（不留下浮點的微小位移），照樣算發動。
		if landing.distance_to(position) >= DodgeRules.LANDING_PRECISION:
			position = landing
	else:
		_dash_direction = direction
		dash_time_left = dodge_duration
	if has_input:
		clear_destination()
	facing = direction
	dodge_cooldown_left = dodge_cooldown
	invulnerable_left = dodge_invulnerable
	dodge_count += 1
	dodge_origin = origin
	if dodge_kind == DodgeRules.KIND_BLINK:
		_replan()
	return DodgeResult.OK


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
	dodge_cooldown_left = maxf(dodge_cooldown_left - delta, 0.0)
	invulnerable_left -= delta
	if invulnerable_left <= DASH_TIME_EPSILON:
		invulnerable_left = 0.0
	if is_dashing():
		_step_dash(delta)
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


## 衝刺的一步：用掉 min(delta, 剩下的時間)，等速前進；每一小段不超過半徑，避免一步穿過薄的障礙物。
## 定身（speed_scale 為 0）時中止衝刺。
func _step_dash(delta: float) -> void:
	if speed_scale <= 0.0:
		dash_time_left = 0.0
		velocity = Vector2.ZERO
		_replan()
		return
	var used: float = minf(delta, dash_time_left)
	var travel: float = dodge_distance * used / dodge_duration
	var pieces: int = maxi(ceili(travel / maxf(radius, MOVE_EPSILON)), 1)
	var piece: Vector2 = _dash_direction * (travel / pieces)
	var before: Vector2 = position
	for k: int in pieces:
		position = map.resolve_circle(position + piece, radius)
	velocity = (position - before) / delta
	dash_time_left -= used
	if dash_time_left <= DASH_TIME_EPSILON:
		dash_time_left = 0.0
		_replan()


## 閃避後重新規劃到原本的目的地（沒有點地移動時不做事）。
func _replan() -> void:
	if not _path.is_empty():
		set_destination(_path[-1])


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
