extends AutoTestScenario
## move_basic：在灰盒地圖上
## 1. 以滑鼠點地依序走到四個定點，每段直線都被障礙物擋住，必須繞路；
## 2. 鍵盤直走與斜走；
## 3. 鍵盤輸入取消點地移動；
## 4. 走到地圖角落：鏡頭焦點仍是玩家（只夾在地圖範圍內），地圖外是壓暗、淡出的地面；
##    轉幾個鏡頭姿勢截圖，照到的地面都在延伸地面內、邏輯視野跟著 yaw 轉。
## 情境會在地圖上加入定點標記（黃色柱子與編號）與足跡（白點），方便從截圖看出繞行路線。

const ARENA_SCENE: String = "res://game/arena/arena.tscn"
## 四個定點；每段直線上都有一個障礙物（data/world/maps/map_test_arena.json 的前四個障礙物）。
const WAYPOINTS: Array[Vector2] = [
	Vector2(14.0, 0.0), Vector2(14.0, -12.0), Vector2(-2.0, -12.0), Vector2(-12.0, -2.0)
]
## 抵達判定：終點是點擊換算回地面的位置，所以容許誤差 = 點擊誤差 + 一點餘裕。
const ARRIVE_TOLERANCE: float = 0.15
const LEG_TIMEOUT: float = 15.0
## 點擊換算回地面後與定點的容許誤差（畫面像素換算到地面的誤差）。
const CLICK_TOLERANCE: float = 0.1
## 繞路的判定：實際走的距離至少比直線長這個比例。
const DETOUR_RATIO: float = 1.05
const KEY_HOLD_SECONDS: float = 0.6
const SPEED_TOLERANCE: float = 0.15
## 截圖後先等這幾幀，避開存檔造成的長幀。
const SETTLE_FRAMES: int = 3
const CORNER_START: Vector2 = Vector2(88.0, 88.0)
const CORNER_HOLD_SECONDS: float = 3.5
## 焦點離玩家的容許誤差（平滑跟隨停下來之後）。
const FOCUS_TOLERANCE: float = 0.05
## 玩家腳下離畫面中央的容許像素。
const CENTER_TOLERANCE: float = 4.0
## 角落要截圖的鏡頭姿勢：[yaw 度, 俯角, 使用者距離, 截圖名稱]。
const CORNER_POSES: Array[Array] = [
	[0.0, 55.0, 40.0, "08_corner_default"],
	[45.0, 40.0, 45.0, "09_corner_yaw45_pitch40"],
	[90.0, 70.0, 45.0, "10_corner_yaw90_pitch70"],
	[225.0, 55.0, 45.0, "11_corner_yaw225_far"],
]
const TRAIL_SPACING: float = 0.6
const SCREEN_SIZE: Vector2 = Vector2(1920.0, 1080.0)

var _arena: Arena
var _trail_mesh: SphereMesh
var _trail_material: StandardMaterial3D
var _last_trail_point: Vector2 = Vector2.INF


func run() -> void:
	# 這個情境不測升級三選一：升級不停下來選卡。
	Arena.level_up_draft = false
	Arena.run_loot = false
	Arena.run_meat = false
	get_tree().change_scene_to_file(ARENA_SCENE)
	await wait_frames(3)
	_arena = get_tree().current_scene as Arena
	if not check(_arena != null, "已載入灰盒地圖"):
		return
	# 本情境只看移動與鏡頭，不要怪物，也不要戰鬥。
	_arena.spawner.enabled = false
	_arena.battle.combat_enabled = false
	_arena.battle.player_damage_enabled = false
	_arena.enemies.clear()
	_report_path_finder_build_time()
	_add_waypoint_markers()
	await screenshot("01_start")
	for index: int in WAYPOINTS.size():
		await _walk_leg(index)
	await _check_keyboard_straight_and_diagonal()
	await _check_keyboard_cancels_click()
	await _check_camera_clamp()


# ---- 1. 點地移動 ----


func _walk_leg(index: int) -> void:
	var motor: PlayerMotor = _arena.motor
	var from: Vector2 = motor.position
	var target: Vector2 = WAYPOINTS[index]
	var label: String = "第 %d 段" % (index + 1)
	check(not _arena.map.segment_clear(from, target, motor.radius), "%s：直線被障礙物擋住" % label)
	var screen: Vector2 = _arena.ground_to_screen(target)
	if not check(Rect2(Vector2.ZERO, SCREEN_SIZE).has_point(screen), "%s：定點在畫面內" % label):
		return
	await click(screen)
	check(motor.has_destination(), "%s：點地後開始移動" % label)
	check(
		motor.get_destination().distance_to(target) < CLICK_TOLERANCE,
		"%s：點擊位置換算回地面 %s，應接近 %s" % [label, motor.get_destination(), target]
	)
	var travelled: float = 0.0
	var elapsed: float = 0.0
	var overlaps: int = 0
	var previous: Vector2 = motor.position
	var mid_shot_taken: bool = index != 0
	while motor.has_destination() and elapsed < LEG_TIMEOUT:
		await wait_frames(1)
		elapsed += get_process_delta_time()
		travelled += previous.distance_to(motor.position)
		previous = motor.position
		_drop_trail(motor.position)
		if _arena.map.overlaps_circle(motor.position, motor.radius):
			overlaps += 1
		if not mid_shot_taken and travelled > from.distance_to(target) * 0.5:
			mid_shot_taken = true
			await screenshot("02_leg1_midway")
	check(elapsed < LEG_TIMEOUT, "%s：%.0f 秒內抵達" % [label, LEG_TIMEOUT])
	check(
		motor.position.distance_to(target) < ARRIVE_TOLERANCE,
		"%s：抵達定點（%s，應為 %s）" % [label, motor.position, target]
	)
	check_equal(overlaps, 0, "%s：途中與障礙物重疊的幀數" % label)
	check(
		travelled > from.distance_to(target) * DETOUR_RATIO,
		"%s：有繞路（走了 %.1f，直線 %.1f）" % [label, travelled, from.distance_to(target)]
	)
	print(
		(
			"[move_basic] %s：%.2f 秒、走了 %.1f（直線 %.1f）"
			% [label, elapsed, travelled, from.distance_to(target)]
		)
	)
	await wait_seconds(0.3)
	await screenshot("%02d_leg%d_arrived" % [index + 3, index + 1])


# ---- 2. 鍵盤移動 ----


func _check_keyboard_straight_and_diagonal() -> void:
	var motor: PlayerMotor = _arena.motor
	# 上一張截圖存檔會讓接下來幾幀特別長；按鍵與放開各用掉一幀但不計入時間，
	# 長幀落在那裡會讓量到的速度偏高。先等長幀過去再量。
	await wait_frames(SETTLE_FRAMES)
	var start: Vector2 = motor.position
	var elapsed: float = await _hold_actions([&"move_right"], KEY_HOLD_SECONDS)
	var moved: Vector2 = motor.position - start
	check(moved.x > 0.0 and absf(moved.y) < 0.01, "D 鍵往右（+X）走：位移 %s" % moved)
	check(motor.facing.is_equal_approx(Vector2.RIGHT), "朝向右方：%s" % motor.facing)
	_check_speed(moved.length(), elapsed, "直走")

	start = motor.position
	elapsed = await _hold_actions([&"move_up", &"move_left"], KEY_HOLD_SECONDS)
	moved = motor.position - start
	check(moved.x < 0.0 and moved.y < 0.0, "W + A 往左上走：位移 %s" % moved)
	check(absf(absf(moved.x) - absf(moved.y)) < 0.01, "斜走為正 45 度：位移 %s" % moved)
	_check_speed(moved.length(), elapsed, "斜走（正規化後與直走同速）")
	await screenshot("07_keyboard")


func _check_speed(distance: float, elapsed: float, label: String) -> void:
	var expected: float = _arena.motor.move_speed
	var speed: float = distance / maxf(elapsed, 0.001)
	check(
		absf(speed - expected) < expected * SPEED_TOLERANCE,
		"%s速度 %.2f，應約為 %.2f" % [label, speed, expected]
	)


## 同時按住多個動作 seconds 秒（遊戲時間）再放開，回傳實際按住期間的遊戲時間。
## 全部的鍵在同一幀按下、同一幀放開。逐一 press_action 會各隔一幀：斜走時頭尾各有一幀只走單一方向，
## 那兩幀的長短差超過 2 ms，位移就不是正 45 度。
func _hold_actions(actions: Array[StringName], seconds: float) -> float:
	await _send_together(actions, true)
	var elapsed: float = 0.0
	while elapsed < seconds:
		await wait_frames(1)
		elapsed += get_process_delta_time()
	await _send_together(actions, false)
	return elapsed


## 同一幀送出多個動作的按下（或放開）：前面幾個不等待（事件已經送出），只等最後一個的那一幀。
func _send_together(actions: Array[StringName], pressed: bool) -> void:
	for index: int in actions.size() - 1:
		_send_action(actions[index], pressed)
	if not actions.is_empty():
		await _send_action(actions[actions.size() - 1], pressed)


# ---- 3. 鍵盤取消點地 ----


func _check_keyboard_cancels_click() -> void:
	var motor: PlayerMotor = _arena.motor
	var target: Vector2 = motor.position + Vector2(-8.0, 0.0)
	await click(_arena.ground_to_screen(target))
	await wait_seconds(0.3)
	check(motor.has_destination(), "點地移動中")
	await tap_action(&"move_down")
	check(not motor.has_destination(), "按下 S 鍵後取消點地移動")
	var stopped_at: Vector2 = motor.position
	await wait_seconds(0.5)
	check(
		motor.position.distance_to(stopped_at) < 0.001,
		"放開按鍵後停在原地（%s → %s）" % [stopped_at, motor.position]
	)


# ---- 4. 地圖角落的鏡頭 ----


func _check_camera_clamp() -> void:
	var motor: PlayerMotor = _arena.motor
	motor.clear_destination()
	motor.position = CORNER_START
	_last_trail_point = Vector2.INF
	await _hold_actions([&"move_right", &"move_down"], CORNER_HOLD_SECONDS)
	await wait_seconds(1.0)
	var corner: Vector2 = _arena.map.bounds.end - Vector2(motor.radius, motor.radius)
	check(
		motor.position.distance_to(corner) < 0.01,
		"走到地圖右下角並停在邊界內：%s（應為 %s）" % [motor.position, corner]
	)
	var camera: FollowCamera = _arena.camera
	check(
		camera.focus.distance_to(motor.position) < FOCUS_TOLERANCE,
		"角落的焦點仍是玩家：%s（玩家 %s）" % [camera.focus, motor.position]
	)
	var ground: Rect2 = _arena.map.bounds.grow(Arena.GROUND_PADDING)
	for pose: Array in CORNER_POSES:
		camera.set_pose(deg_to_rad(float(pose[0])), float(pose[1]), float(pose[2]))
		await wait_frames(2)
		var label: String = "yaw %.0f°、%.0f°、%.1f 公尺" % [pose[0], camera.pitch_deg, camera.distance]
		var player_on_screen: Vector2 = _arena.ground_to_screen(motor.position)
		check(
			player_on_screen.distance_to(SCREEN_SIZE * 0.5) < CENTER_TOLERANCE,
			"%s：玩家在畫面中央（%s）" % [label, player_on_screen]
		)
		var view: Rect2 = camera.view_bounds()
		check(ground.encloses(view), "%s：照到的地面 %s 都在延伸地面 %s 內（不露出背景）" % [label, view, ground])
		check_equal(_arena.view_frame().yaw, camera.yaw, "%s：邏輯視野跟著鏡頭的 yaw" % label)
		await screenshot(str(pose[3]))
	camera.reset_view()


# ---- 標記與足跡 ----


func _add_waypoint_markers() -> void:
	var pole: CylinderMesh = CylinderMesh.new()
	pole.top_radius = 0.15
	pole.bottom_radius = 0.15
	pole.height = 3.0
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(1.0, 0.85, 0.2)
	for index: int in WAYPOINTS.size():
		var marker: MeshInstance3D = MeshInstance3D.new()
		marker.mesh = pole
		marker.material_override = material
		marker.position = Vector3(WAYPOINTS[index].x, 1.5, WAYPOINTS[index].y)
		_arena.add_child(marker)
		var number: Label3D = Label3D.new()
		number.text = str(index + 1)
		number.font_size = 160
		number.outline_size = 24
		number.modulate = Color(1.0, 0.9, 0.3)
		number.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		number.position = Vector3(WAYPOINTS[index].x, 3.8, WAYPOINTS[index].y)
		_arena.add_child(number)
	_trail_mesh = SphereMesh.new()
	_trail_mesh.radius = 0.12
	_trail_mesh.height = 0.24
	_trail_material = StandardMaterial3D.new()
	_trail_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_trail_material.albedo_color = Color(0.95, 0.95, 0.95)


func _drop_trail(point: Vector2) -> void:
	if _last_trail_point.distance_to(point) < TRAIL_SPACING:
		return
	_last_trail_point = point
	var dot: MeshInstance3D = MeshInstance3D.new()
	dot.mesh = _trail_mesh
	dot.material_override = _trail_material
	dot.position = Vector3(point.x, 0.1, point.y)
	_arena.add_child(dot)


func _report_path_finder_build_time() -> void:
	var started: int = Time.get_ticks_usec()
	var margin: float = float(GameData.get_balance_section("navigation").get("grid_margin", 0.0))
	var finder: GridPathFinder = GridPathFinder.new(_arena.map, _arena.motor.radius, margin)
	var cost_ms: float = (Time.get_ticks_usec() - started) / 1000.0
	var size: Vector2i = _arena.map.grid_size()
	print("[move_basic] 建立 %d×%d 可行走格與尋路器：%.1f ms" % [size.x, size.y, cost_ms])
	finder = null
