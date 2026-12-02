extends GutTest
## WASD 相對鏡頭（CameraMath.relative_move、FollowCamera.relative_move）與鏡頭的玩家設定
## （滾輪縮放開關、靈敏度倍率、上下反轉；FollowCamera.apply_settings）。用現行資料的 camera.json。

const VIEWPORT_SIZE: Vector2i = Vector2i(1600, 900)
const BOUNDS: Rect2 = Rect2(-100.0, -100.0, 200.0, 200.0)
const EPSILON: float = 1e-5
const UP: Vector2 = Vector2(0.0, -1.0)
const RIGHT: Vector2 = Vector2(1.0, 0.0)
## 畫面上的移動方向和輸入方向的夾角餘弦至少這麼大（透視讓斜方向略偏，正上與正右幾乎不偏）。
const SCREEN_ALIGNMENT: float = 0.99

var _camera: FollowCamera


func before_each() -> void:
	var viewport: SubViewport = SubViewport.new()
	viewport.size = VIEWPORT_SIZE
	add_child_autofree(viewport)
	_camera = FollowCamera.new()
	viewport.add_child(_camera)
	_camera.current = true
	_camera.configure(_config(), BOUNDS, _margin())
	_camera.snap_to(Vector2(12.0, -7.0))


func test_yaw_0_returns_the_input_unchanged() -> void:
	var inputs: Array[Vector2] = [UP, RIGHT, Vector2(0.70710677, 0.70710677), Vector2(-0.3, 0.1)]
	for input: Vector2 in inputs:
		assert_eq(CameraMath.relative_move(input, 0.0), input, "yaw 0 時原樣回傳 %s" % input)


func test_yaw_90_up_moves_toward_negative_x() -> void:
	var moved: Vector2 = CameraMath.relative_move(UP, PI * 0.5)
	assert_almost_eq(moved, Vector2(-1.0, 0.0), Vector2(EPSILON, EPSILON), "yaw 90° 按上 → −X")
	var right: Vector2 = CameraMath.relative_move(RIGHT, PI * 0.5)
	assert_almost_eq(right, Vector2(0.0, -1.0), Vector2(EPSILON, EPSILON), "yaw 90° 按右 → −Z")


func test_relative_move_keeps_the_length() -> void:
	var input: Vector2 = Vector2(0.6, -0.8)
	for step: int in 24:
		var yaw: float = deg_to_rad(step * 15.0)
		assert_almost_eq(CameraMath.relative_move(input, yaw).length(), 1.0, EPSILON, "長度不變")


## 每 15° 的 yaw：按上／右時，玩家在畫面上分別往上／往右移動（用真的鏡頭投影）。
func test_input_matches_the_screen_at_every_yaw() -> void:
	for pitch: float in [40.0, 55.0, 70.0]:
		for step: int in 24:
			_camera.set_pose(deg_to_rad(step * 15.0), pitch, 40.0)
			var label: String = "yaw %d°、俯角 %.0f°" % [step * 15, pitch]
			assert_gt(_screen_alignment(UP), SCREEN_ALIGNMENT, "%s：按上往畫面上方" % label)
			assert_gt(_screen_alignment(RIGHT), SCREEN_ALIGNMENT, "%s：按右往畫面右方" % label)


func test_camera_relative_move_uses_its_yaw() -> void:
	_camera.set_pose(deg_to_rad(37.0), 55.0, 40.0)
	assert_eq(_camera.relative_move(UP), CameraMath.relative_move(UP, _camera.yaw), "同一個換算")
	_camera.reset_view()
	assert_eq(_camera.relative_move(UP), UP, "重設後 yaw 0，輸入原樣")


func test_settings_defaults_keep_the_data_sensitivity() -> void:
	_camera.apply_settings(_default_settings())
	var pitch: float = _camera.pitch_deg
	_camera.orbit(Vector2(0.0, 20.0))
	assert_almost_eq(
		_camera.pitch_deg,
		pitch + 20.0 * float(_config()["orbit_sensitivity"]),
		EPSILON,
		"預設設定：倍率 1、不反轉"
	)


func test_sensitivity_scale_and_invert() -> void:
	var settings: Dictionary = _default_settings()
	settings[FollowCamera.SETTING_SENSITIVITY] = 2.0
	settings[FollowCamera.SETTING_INVERT_PITCH] = true
	_camera.apply_settings(settings)
	var sensitivity: float = float(_config()["orbit_sensitivity"])
	_camera.orbit(Vector2(-10.0, 0.0))
	assert_almost_eq(_camera.yaw, deg_to_rad(10.0 * sensitivity * 2.0), EPSILON, "倍率 2：轉兩倍")
	var pitch: float = _camera.pitch_deg
	_camera.orbit(Vector2(0.0, -10.0))
	assert_almost_eq(_camera.pitch_deg, pitch + 10.0 * sensitivity * 2.0, EPSILON, "上下反轉：往上拖俯角變大")


func test_wheel_zoom_can_be_turned_off() -> void:
	_camera.controls_enabled = true
	var settings: Dictionary = _default_settings()
	settings[FollowCamera.SETTING_WHEEL_ZOOM] = false
	_camera.apply_settings(settings)
	var wheel: InputEventMouseButton = InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	wheel.factor = 1.0
	var before: float = _camera.user_distance
	_camera._unhandled_input(wheel)
	assert_eq(_camera.user_distance, before, "關掉滾輪縮放時距離不變")
	settings[FollowCamera.SETTING_WHEEL_ZOOM] = true
	_camera.apply_settings(settings)
	_camera._unhandled_input(wheel)
	assert_eq(_camera.user_distance, before - float(_config()["zoom_step"]), "打開後滾輪拉近一格")


func test_default_settings_have_the_camera_keys() -> void:
	var defaults: Dictionary = _default_settings()
	for key: String in [
		FollowCamera.SETTING_WHEEL_ZOOM,
		FollowCamera.SETTING_SENSITIVITY,
		FollowCamera.SETTING_INVERT_PITCH
	]:
		assert_true(defaults.has(key), "save.default_settings 有 %s" % key)
	var config: Dictionary = GameData.get_balance_section("settings")
	var low: float = float(config["camera_sensitivity_min"])
	var high: float = float(config["camera_sensitivity_max"])
	assert_lt(low, high, "靈敏度倍率的範圍")
	var default_scale: float = float(defaults[FollowCamera.SETTING_SENSITIVITY])
	assert_between(default_scale, low, high, "預設倍率在範圍內")


## 從焦點往 relative_move(input) 走一步，在畫面上的方向和 input 的夾角餘弦。
func _screen_alignment(input: Vector2) -> float:
	var from: Vector2 = _camera.focus
	var to: Vector2 = from + _camera.relative_move(input)
	var screen_from: Vector2 = _camera.unproject_position(Vector3(from.x, 0.0, from.y))
	var screen_to: Vector2 = _camera.unproject_position(Vector3(to.x, 0.0, to.y))
	return (screen_to - screen_from).normalized().dot(input)


func _default_settings() -> Dictionary:
	return (GameData.get_balance_section("save")["default_settings"] as Dictionary).duplicate()


func _config() -> Dictionary:
	return GameData.get_balance_section("camera")


func _margin() -> float:
	return float(GameData.get_balance_section("spawner")["view_margin"])
