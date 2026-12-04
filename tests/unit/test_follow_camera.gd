extends GutTest
## game/camera/follow_camera.gd：拖曳改 yaw 與俯角、夾在範圍內、縮放夾在依俯角的上限、重設、焦點夾限、
## yaw 與 ViewFrame 的換算一致。用現行資料的 camera.json（範圍、靈敏度）。

const VIEWPORT_SIZE: Vector2i = Vector2i(1600, 900)
const BOUNDS: Rect2 = Rect2(-100.0, -100.0, 200.0, 200.0)
const EPSILON: float = 1e-4

var _camera: FollowCamera


func before_each() -> void:
	var viewport: SubViewport = SubViewport.new()
	viewport.size = VIEWPORT_SIZE
	add_child_autofree(viewport)
	_camera = FollowCamera.new()
	viewport.add_child(_camera)
	_camera.current = true
	_camera.configure(_config(), BOUNDS, _margin())
	_camera.snap_to(Vector2.ZERO)


func test_configure_uses_the_default_pose() -> void:
	assert_eq(_camera.yaw, 0.0, "yaw 0")
	assert_eq(_camera.pitch_deg, float(_config()["pitch_deg"]), "預設俯角")
	assert_eq(_camera.distance, float(_config()["distance"]), "預設距離在上限內")
	assert_eq(_camera.pitch_range(), Vector2(40.0, 70.0), "俯角 40～70")
	assert_eq(_camera.distance_range(), Vector2(24.0, 45.0), "距離 24～45")


func test_drag_changes_yaw_and_pitch() -> void:
	var sensitivity: float = float(_config()["orbit_sensitivity"])
	_camera.orbit(Vector2(-40.0, 0.0))
	assert_almost_eq(_camera.yaw, deg_to_rad(40.0 * sensitivity), EPSILON, "往左拖 → yaw 變大（畫面往左轉）")
	_camera.orbit(Vector2(80.0, 0.0))
	assert_almost_eq(
		_camera.yaw, TAU - deg_to_rad(40.0 * sensitivity), EPSILON, "往右拖過 0 → 包回 [0, 2π)"
	)
	var pitch: float = _camera.pitch_deg
	_camera.orbit(Vector2(0.0, 20.0))
	assert_almost_eq(_camera.pitch_deg, pitch + 20.0 * sensitivity, EPSILON, "往下拖 → 俯角變大")


func test_pitch_is_clamped() -> void:
	_camera.orbit(Vector2(0.0, 10000.0))
	assert_eq(_camera.pitch_deg, 70.0, "最高 70°")
	_camera.orbit(Vector2(0.0, -10000.0))
	assert_eq(_camera.pitch_deg, 40.0, "最低 40°")


## 評估報告第 3.4 節：55° 上限 42.2、40° 上限 27.8、60°～70° 受 45 的使用者上限限制。
func test_distance_is_capped_by_pitch() -> void:
	_camera.set_pose(0.0, 40.0, 40.0)
	assert_almost_eq(_camera.distance, 27.8, 0.051, "40° 時距離被上限壓到 27.8")
	assert_eq(_camera.user_distance, 40.0, "使用者距離不變")
	_camera.orbit(Vector2(0.0, 15.0 / float(_config()["orbit_sensitivity"])))
	assert_almost_eq(_camera.pitch_deg, 55.0, EPSILON, "俯角抬回 55°")
	assert_eq(_camera.distance, 40.0, "抬回去時距離回到使用者設的 40")
	_camera.zoom(100.0)
	assert_eq(_camera.user_distance, 45.0, "滾輪拉遠夾在 45")
	assert_almost_eq(_camera.distance, 42.2, 0.051, "55° 時實際距離是上限 42.2")
	_camera.set_pose(0.0, 70.0, 45.0)
	assert_eq(_camera.distance, 45.0, "70° 時 45 在上限內")
	_camera.set_pose(0.0, 60.0, 45.0)
	assert_eq(_camera.distance, 45.0, "60° 時 45 在上限內")
	_camera.zoom(-100.0)
	assert_eq(_camera.distance, 24.0, "滾輪拉近夾在 24")


func test_zoom_moves_by_the_step() -> void:
	var step: float = float(_config()["zoom_step"])
	_camera.zoom(-1.0)
	assert_eq(_camera.user_distance, float(_config()["distance"]) - step, "拉近一格")


func test_reset_restores_the_default_pose() -> void:
	_camera.set_pose(1.3, 42.0, 30.0)
	_camera.reset_view()
	assert_eq(_camera.yaw, 0.0, "yaw 剛好是 0（邏輯視野走 yaw 0 的快速路徑）")
	assert_eq(_camera.pitch_deg, float(_config()["pitch_deg"]), "預設俯角")
	assert_eq(_camera.distance, float(_config()["distance"]), "預設距離")


func test_focus_follows_the_player_and_only_clamps_to_the_map() -> void:
	var near_corner: Vector2 = Vector2(99.0, 99.0)
	_camera.snap_to(near_corner)
	assert_eq(_camera.focus, near_corner, "地圖角落也以玩家為焦點（沒有依畫面的不對稱夾限）")
	_camera.snap_to(Vector2(150.0, -130.0))
	assert_eq(_camera.focus, Vector2(100.0, -100.0), "地圖外的目標夾在地圖範圍內")


## 鏡頭偏移 (cos p·sin ψ, sin p, cos p·cos ψ)·d；yaw 90° 時鏡頭在焦點的 +X 側，畫面上方是 −X。
func test_yaw_90_looks_toward_negative_x() -> void:
	var focus: Vector2 = Vector2(10.0, -5.0)
	_camera.snap_to(focus)
	_camera.set_pose(PI * 0.5, 55.0, 40.0)
	var eye: Vector3 = _camera.global_position
	assert_gt(eye.x - focus.x, 20.0, "鏡頭在 +X 側")
	assert_almost_eq(eye.z, focus.y, EPSILON, "鏡頭的 Z 和焦點相同")
	var top: Vector2 = _ground_hit(Vector2(VIEWPORT_SIZE.x * 0.5, 0.0))
	assert_almost_eq(top.x, focus.x - 16.1, 0.06, "畫面上緣中央在焦點 −X 方向 16.1 公尺")
	assert_almost_eq(top.y, focus.y, 0.01, "畫面上緣中央的 Z 和焦點相同")
	var frame: ViewFrame = ViewFrame.around(focus, ViewFrame.half_from(_config()), _camera.yaw)
	assert_almost_eq(frame.to_local(top).y, focus.y - 16.1, 0.06, "換回邏輯視野的局部座標是前方")


## 放開時 warp_mouse 要在真的視窗上（SubViewport 會警告），這個測試把鏡頭放在根視窗。
func test_controls_from_input_events() -> void:
	_camera = FollowCamera.new()
	add_child_autofree(_camera)
	_camera.configure(_config(), BOUNDS, _margin())
	_camera.controls_enabled = true
	var press: InputEventMouseButton = InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_RIGHT
	press.pressed = true
	_camera._unhandled_input(press)
	assert_true(_camera.is_dragging(), "右鍵按下開始拖曳")
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.screen_relative = Vector2(0.0, 20.0)
	motion.relative = Vector2(0.0, 999.0)
	var pitch: float = _camera.pitch_deg
	_camera._input(motion)
	assert_almost_eq(
		_camera.pitch_deg,
		pitch + 20.0 * float(_config()["orbit_sensitivity"]),
		EPSILON,
		"拖曳用 screen_relative（不受介面縮放影響）"
	)
	var release: InputEventMouseButton = press.duplicate()
	release.pressed = false
	_camera._input(release)
	assert_false(_camera.is_dragging(), "放開結束拖曳")
	assert_eq(Input.mouse_mode, Input.MOUSE_MODE_VISIBLE, "放開後游標還原")
	var wheel: InputEventMouseButton = InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	wheel.factor = 1.0
	var before: float = _camera.user_distance
	_camera._unhandled_input(wheel)
	assert_eq(_camera.user_distance, minf(before + float(_config()["zoom_step"]), 45.0), "滾輪往下拉遠一格")
	var home: InputEventKey = InputEventKey.new()
	home.physical_keycode = KEY_HOME
	home.pressed = true
	_camera.set_pose(2.0, 45.0, 30.0)
	_camera._unhandled_input(home)
	assert_eq(_camera.yaw, 0.0, "Home 重設")


func test_controls_disabled_ignore_input() -> void:
	_camera.controls_enabled = false
	var press: InputEventMouseButton = InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_RIGHT
	press.pressed = true
	_camera._unhandled_input(press)
	assert_false(_camera.is_dragging(), "關閉操作時右鍵沒反應")
	var wheel: InputEventMouseButton = InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	var before: float = _camera.user_distance
	_camera._unhandled_input(wheel)
	assert_eq(_camera.user_distance, before, "關閉操作時滾輪沒反應")


func test_facing_to_yaw_points_forward() -> void:
	# 節點的前方是 -Z；旋轉後前方應指向朝向。
	var directions: Array[Vector2] = [
		Vector2(0.0, -1.0), Vector2(1.0, 0.0), Vector2(0.0, 1.0), Vector2(-0.6, 0.8)
	]
	for facing: Vector2 in directions:
		var basis: Basis = Basis(Vector3.UP, Arena.facing_to_yaw(facing))
		var forward: Vector3 = basis * Vector3.FORWARD
		assert_almost_eq(
			Vector2(forward.x, forward.z), facing, Vector2(0.001, 0.001), "朝向 %s" % facing
		)


func _ground_hit(screen_point: Vector2) -> Vector2:
	var origin: Vector3 = _camera.project_ray_origin(screen_point)
	var direction: Vector3 = _camera.project_ray_normal(screen_point)
	var hit: Vector3 = origin + direction * (-origin.y / direction.y)
	return Vector2(hit.x, hit.z)


func _config() -> Dictionary:
	return GameData.get_balance_section("camera")


func _margin() -> float:
	return float(GameData.get_balance_section("spawner")["view_margin"])


## 頭目換階段的震動：只移動鏡頭本身，焦點不動；shake_time 秒後回到原位。
func test_shake_moves_the_camera_but_not_the_focus() -> void:
	var config: Dictionary = _config()
	assert_gt(float(config.get("shake_strength", 0.0)), 0.0, "資料有震動幅度")
	var rest: Vector3 = _camera.transform.origin
	_camera.shake()
	_camera.follow(Vector2.ZERO, 0.05)
	assert_eq(_camera.focus, Vector2.ZERO, "焦點不動（邏輯視野跟著焦點）")
	var moved: float = _camera.transform.origin.distance_to(rest)
	assert_gt(moved, 0.0, "鏡頭在震")
	assert_lte(moved, float(config["shake_strength"]) * 1.5 + EPSILON, "不超過幅度")
	for k: int in 20:
		_camera.follow(Vector2.ZERO, 0.05)
	assert_almost_eq(_camera.transform.origin.distance_to(rest), 0.0, EPSILON, "震完回到原位")
	assert_eq(_camera.shake_offset(), Vector3.ZERO, "沒在震")
