class_name FollowCamera
extends Camera3D
## 環繞鏡頭：yaw 360° 自由、俯角與距離有範圍、窄視角透視、平滑跟隨；焦點只夾在地圖範圍內。
##
## 鏡頭對準的地面點稱為「焦點」（XZ 平面的 Vector2）。每幀把焦點往目標平滑靠近，再夾在地圖範圍內
## （玩家本來就在範圍內，所以焦點就是平滑後的玩家位置）。地圖外由 Arena／Hub 鋪較暗的地面補上。
## 鏡頭偏移是 (0, sin 俯角, cos 俯角) × 距離再繞 Y 軸轉 yaw，也就是 (cos p·sin ψ, sin p, cos p·cos ψ)·d；
## 畫面上方 = (0, −1).rotated(−yaw)，和 ViewFrame 的換算一致（邏輯視野跟著同一個 yaw 轉）。
## 距離 = min(使用者距離, 依俯角的上限)：上限讓 16:9 平地上照到的地面不超出邏輯視野外推生怪邊距
## （CameraMath.max_distance）。寬螢幕多照到的左右由 CameraMath.logic_half 加寬邏輯視野處理，
## 而畫面上下緣照到哪裡和長寬比無關，所以上限一律以 16:9 計算。
## 操作只在 controls_enabled 時有效：右鍵拖曳轉 yaw 與俯角（捕捉滑鼠，放開還原游標）、滾輪縮放、
## 中鍵或 Home 重設、Q／E 旋轉。參數來自平衡區段的 "camera" 區段（見 configure）；
## 玩家的偏好（滾輪縮放開關、靈敏度倍率、上下反轉）來自帳號檔的 settings（見 apply_settings）。

## 地面高度（Y）。
const GROUND_HEIGHT: float = 0.0
const ACTION_ORBIT: StringName = &"camera_orbit"
const ACTION_ZOOM_IN: StringName = &"camera_zoom_in"
const ACTION_ZOOM_OUT: StringName = &"camera_zoom_out"
const ACTION_RESET: StringName = &"camera_reset"
const ACTION_ROTATE_LEFT: StringName = &"camera_rotate_left"
const ACTION_ROTATE_RIGHT: StringName = &"camera_rotate_right"
## 距離上限的基準長寬比（平衡與測試一律 16:9）。
const REFERENCE_ASPECT: float = 16.0 / 9.0
## 震動的左右、上下頻率（弧度／秒；兩個不同的值讓軌跡不重複）。
const SHAKE_RATE_X: float = 71.0
const SHAKE_RATE_Y: float = 53.0
## 帳號檔 settings 的鍵（預設值在平衡區段 save.default_settings）。
const SETTING_WHEEL_ZOOM: String = "camera_wheel_zoom"
const SETTING_SENSITIVITY: String = "camera_sensitivity"
const SETTING_INVERT_PITCH: String = "camera_invert_pitch"

## 繞 Y 軸的角度（弧度，0 = 朝 −Z），範圍 [0, 2π)。
var yaw: float = 0.0
## 俯角（度），0 = 水平、90 = 正上方。
var pitch_deg: float = 55.0
## 實際距離（使用者距離與依俯角的上限取小的）。
var distance: float = 40.0
## 使用者設的距離（滾輪），俯角抬回去時實際距離回到這個值。
var user_distance: float = 40.0
## 跟隨速率（每秒）：越大越緊；每幀靠近 1 - e^(-速率 × 幀時間) 的比例，與幀率無關。
var follow_rate: float = 8.0
## 地圖範圍；空矩形表示不夾限。
var bounds: Rect2 = Rect2()
## 目前的焦點。
var focus: Vector2 = Vector2.ZERO
## 是否接受玩家操作（滑鼠、鍵盤）。
var controls_enabled: bool = false

var _default_pitch: float = 55.0
var _default_distance: float = 40.0
var _pitch_min: float = 40.0
var _pitch_max: float = 70.0
var _distance_min: float = 24.0
var _distance_max: float = 45.0
## 拖曳每像素轉幾度（yaw 與俯角共用）。
var _orbit_sensitivity: float = 0.25
## 滾輪一格的距離（公尺）。
var _zoom_step: float = 2.0
## Q／E 每秒轉幾度。
var _rotate_speed: float = 90.0
## 玩家設定：滾輪縮放開關、拖曳靈敏度的倍率、上下反轉。
var _wheel_zoom: bool = true
var _sensitivity_scale: float = 1.0
var _invert_pitch: bool = false
## 距離上限的條件：邏輯視野的半寬與生怪邊距。
var _logic_half: Vector2 = Vector2.ZERO
var _view_margin: float = 0.0
var _dragging: bool = false
## 震動（camera.json 的 shake_strength、shake_time）：剩下的秒數與經過的時間。只移動鏡頭本身。
var _shake_strength: float = 0.0
var _shake_time: float = 0.0
var _shake_left: float = 0.0
var _shake_clock: float = 0.0
## 開始拖曳時的游標位置（放開時還原）。
var _drag_restore: Vector2 = Vector2.ZERO


## camera：平衡區段的 "camera" 區段；view_margin：生怪邊距（spawner.view_margin），距離上限用。
func configure(camera: Dictionary, map_bounds: Rect2, view_margin: float) -> void:
	_default_pitch = float(camera.get("pitch_deg", _default_pitch))
	_default_distance = float(camera.get("distance", _default_distance))
	_pitch_min = float(camera.get("pitch_min_deg", _pitch_min))
	_pitch_max = float(camera.get("pitch_max_deg", _pitch_max))
	_distance_min = float(camera.get("distance_min", _distance_min))
	_distance_max = float(camera.get("distance_max", _distance_max))
	_orbit_sensitivity = float(camera.get("orbit_sensitivity", _orbit_sensitivity))
	_zoom_step = float(camera.get("zoom_step", _zoom_step))
	_rotate_speed = float(camera.get("rotate_speed", _rotate_speed))
	follow_rate = float(camera.get("follow_rate", follow_rate))
	_shake_strength = float(camera.get("shake_strength", 0.0))
	_shake_time = float(camera.get("shake_time", 0.0))
	fov = float(camera.get("fov_deg", fov))
	_logic_half = ViewFrame.half_from(camera)
	_view_margin = view_margin
	bounds = map_bounds
	yaw = 0.0
	pitch_deg = clampf(_default_pitch, _pitch_min, _pitch_max)
	user_distance = clampf(_default_distance, _distance_min, _distance_max)
	_update_distance()


## 套用玩家設定（帳號檔的 settings；缺的鍵維持預設：滾輪開、倍率 1、不反轉）。
func apply_settings(settings: Dictionary) -> void:
	_wheel_zoom = bool(settings.get(SETTING_WHEEL_ZOOM, true))
	_sensitivity_scale = maxf(0.0, float(settings.get(SETTING_SENSITIVITY, 1.0)))
	_invert_pitch = bool(settings.get(SETTING_INVERT_PITCH, false))


## 直接對準目標（不做平滑），例如剛進場時。
func snap_to(target: Vector2) -> void:
	focus = target
	_apply_focus()


## 震一下（頭目換階段）：幅度 shake_strength、shake_time 秒內線性減到 0。焦點不動。
func shake() -> void:
	_shake_left = _shake_time
	_shake_clock = 0.0


## 這一刻震動造成的鏡頭位移（沒在震時是 0）。
func shake_offset() -> Vector3:
	if _shake_left <= 0.0 or _shake_time <= 0.0:
		return Vector3.ZERO
	var amount: float = _shake_strength * _shake_left / _shake_time
	var right: Vector3 = transform.basis.x
	var up: Vector3 = transform.basis.y
	return (
		(right * sin(_shake_clock * SHAKE_RATE_X) + up * cos(_shake_clock * SHAKE_RATE_Y)) * amount
	)


## 每幀呼叫：平滑跟隨目標；接受操作時另外讀 Q／E 旋轉。
func follow(target: Vector2, delta: float) -> void:
	if _shake_left > 0.0:
		_shake_left = maxf(0.0, _shake_left - delta)
		_shake_clock += delta
	if controls_enabled:
		var axis: float = Input.get_axis(ACTION_ROTATE_LEFT, ACTION_ROTATE_RIGHT)
		if axis != 0.0:
			_set_yaw(yaw - deg_to_rad(axis * _rotate_speed * delta))
	focus = focus.lerp(target, 1.0 - exp(-follow_rate * delta))
	_apply_focus()


## 拖曳 screen_delta 像素（螢幕像素，不受介面縮放影響）：往右拖畫面往右轉、往下拖俯角變大
## （設定上下反轉時往上拖俯角變大）。靈敏度 = camera.json 的 orbit_sensitivity × 設定的倍率。
func orbit(screen_delta: Vector2) -> void:
	var degrees_per_pixel: float = _orbit_sensitivity * _sensitivity_scale
	var vertical: float = -screen_delta.y if _invert_pitch else screen_delta.y
	_set_yaw(yaw - deg_to_rad(screen_delta.x * degrees_per_pixel))
	pitch_deg = clampf(pitch_deg + vertical * degrees_per_pixel, _pitch_min, _pitch_max)
	_update_distance()
	_place_at(focus)


## 縮放 steps 格：正 = 拉遠。使用者距離夾在範圍內，實際距離另受俯角的上限限制。
func zoom(steps: float) -> void:
	user_distance = clampf(user_distance + steps * _zoom_step, _distance_min, _distance_max)
	_update_distance()
	_place_at(focus)


## 回到預設：yaw 0、預設俯角與距離。
func reset_view() -> void:
	yaw = 0.0
	pitch_deg = clampf(_default_pitch, _pitch_min, _pitch_max)
	user_distance = clampf(_default_distance, _distance_min, _distance_max)
	_update_distance()
	_place_at(focus)


## 直接設定姿勢（yaw 弧度、俯角度、使用者距離），各自夾在範圍內（情境與測試用）。
func set_pose(yaw_rad: float, pitch: float, wanted_distance: float) -> void:
	_set_yaw(yaw_rad)
	pitch_deg = clampf(pitch, _pitch_min, _pitch_max)
	user_distance = clampf(wanted_distance, _distance_min, _distance_max)
	_update_distance()
	_place_at(focus)


## 目前俯角下的距離上限。
func distance_limit() -> float:
	return CameraMath.max_distance(pitch_deg, fov, REFERENCE_ASPECT, _logic_half, _view_margin)


func pitch_range() -> Vector2:
	return Vector2(_pitch_min, _pitch_max)


func distance_range() -> Vector2:
	return Vector2(_distance_min, _distance_max)


func is_dragging() -> bool:
	return _dragging


## 移動輸入（畫面方向）→ 世界方向：WASD 相對鏡頭（CameraMath.relative_move）。
func relative_move(input: Vector2) -> Vector2:
	return CameraMath.relative_move(input, yaw)


func wheel_zoom_enabled() -> bool:
	return _wheel_zoom


## 鏡頭相對焦點的位置（世界座標）。
static func eye_offset(yaw_rad: float, pitch: float, eye_distance: float) -> Vector3:
	var pitch_rad: float = deg_to_rad(pitch)
	var local: Vector3 = Vector3(0.0, sin(pitch_rad), cos(pitch_rad)) * eye_distance
	return local.rotated(Vector3.UP, yaw_rad)


## 涵蓋畫面照到的所有地面的矩形（梯形的外接矩形），世界座標。
## 在這個矩形外的地面一定不在畫面上（情境的入鏡檢查用；生怪看 Arena.view_frame 的邏輯視野）。
## 鏡頭照不到地面時回傳空矩形。
func view_bounds() -> Rect2:
	var hits: PackedVector2Array = ground_corners()
	if hits.is_empty():
		return Rect2()
	var result: Rect2 = Rect2(hits[0], Vector2.ZERO)
	for index: int in range(1, hits.size()):
		result = result.expand(hits[index])
	return result


## 畫面四個角照到的地面點（世界座標），順序：左上、右上、左下、右下。
## 任何一角照不到地面時回傳空陣列。
func ground_corners() -> PackedVector2Array:
	var size: Vector2 = get_viewport().get_visible_rect().size
	var hits: PackedVector2Array = []
	for corner: Vector2 in [Vector2.ZERO, Vector2(size.x, 0.0), Vector2(0.0, size.y), size]:
		var origin: Vector3 = project_ray_origin(corner)
		var direction: Vector3 = project_ray_normal(corner)
		if direction.y >= 0.0:
			return PackedVector2Array()
		var hit: Vector3 = origin + direction * ((GROUND_HEIGHT - origin.y) / direction.y)
		hits.append(Vector2(hit.x, hit.z))
	return hits


func _unhandled_input(event: InputEvent) -> void:
	if not controls_enabled:
		return
	if event.is_action_pressed(ACTION_ORBIT):
		_begin_drag()
	elif event.is_action_pressed(ACTION_ZOOM_IN) and _wheel_zoom:
		zoom(-_wheel_factor(event))
	elif event.is_action_pressed(ACTION_ZOOM_OUT) and _wheel_zoom:
		zoom(_wheel_factor(event))
	elif event.is_action_pressed(ACTION_RESET):
		reset_view()
	else:
		return
	get_viewport().set_input_as_handled()


## 拖曳中的移動與放開走 _input：介面在拖曳途中跳出來（選卡、寶箱）也收得到放開，不會卡在捕捉狀態。
func _input(event: InputEvent) -> void:
	if not _dragging:
		return
	if event.is_action_released(ACTION_ORBIT) or not controls_enabled:
		_end_drag()
		return
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion != null:
		orbit(motion.screen_relative)
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_EXIT_TREE:
		_end_drag()


func _begin_drag() -> void:
	if _dragging:
		return
	_dragging = true
	_drag_restore = get_viewport().get_mouse_position()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _end_drag() -> void:
	if not _dragging:
		return
	_dragging = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if is_inside_tree():
		get_viewport().warp_mouse(_drag_restore)


## 觸控板的滾動帶 factor（一格以外的小數）；滑鼠滾輪是 1。
static func _wheel_factor(event: InputEvent) -> float:
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button != null and button.factor > 0.0:
		return button.factor
	return 1.0


func _set_yaw(value: float) -> void:
	yaw = fposmod(value, TAU)


func _update_distance() -> void:
	distance = minf(user_distance, distance_limit())


func _apply_focus() -> void:
	if bounds.has_area():
		focus = focus.clamp(bounds.position, bounds.end)
	_place_at(focus)


func _place_at(point: Vector2) -> void:
	var target: Vector3 = Vector3(point.x, GROUND_HEIGHT, point.y)
	var eye: Vector3 = target + eye_offset(yaw, pitch_deg, distance)
	transform = Transform3D(Basis.looking_at(target - eye, Vector3.UP), eye)
	transform.origin += shake_offset()
