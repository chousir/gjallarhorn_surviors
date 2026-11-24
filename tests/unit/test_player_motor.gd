extends GutTest
## game/player/player_motor.gd：鍵盤移動（斜向正規化）、點地移動、鍵盤取消點地、碰撞、朝向。

const SPEED: float = 5.0
const RADIUS: float = 0.45
const DT: float = 1.0 / 60.0
const EPSILON: float = 0.001
const PLAYER: Dictionary = {"move_speed": SPEED, "radius": RADIUS, "turn_rate": 14.0}
const NAVIGATION: Dictionary = {"grid_margin": 0.05, "stuck_time": 0.5, "stuck_progress_ratio": 0.1}


## 40×40 的地圖，出生在原點；x = 5 有一道牆（z −6～6）。
func _make_motor() -> PlayerMotor:
	var map: ArenaMap = ArenaMap.new()
	map.bounds = Rect2(-20.0, -20.0, 40.0, 40.0)
	map.add_box(Rect2(5.0, -6.0, 1.0, 12.0))
	return PlayerMotor.new(map, PLAYER, NAVIGATION)


func _run(motor: PlayerMotor, input: Vector2, seconds: float) -> void:
	for i: int in roundi(seconds / DT):
		motor.step(input, DT)


func test_spawns_at_map_spawn() -> void:
	var motor: PlayerMotor = _make_motor()
	assert_eq(motor.position, Vector2.ZERO, "出生在地圖出生點")


func test_straight_speed() -> void:
	var motor: PlayerMotor = _make_motor()
	motor.step(Vector2(-1.0, 0.0), DT)
	assert_almost_eq(motor.position.x, -SPEED * DT, EPSILON, "直走一幀的距離")
	assert_almost_eq(motor.velocity.length(), SPEED, EPSILON, "速度等於移速")


func test_diagonal_is_normalized() -> void:
	var motor: PlayerMotor = _make_motor()
	var start: Vector2 = motor.position
	motor.step(Vector2(-1.0, 1.0), DT)
	var moved: Vector2 = motor.position - start
	assert_almost_eq(moved.length(), SPEED * DT, EPSILON, "斜走與直走一樣快")
	assert_almost_eq(moved.x, -moved.y, EPSILON, "方向是正 45 度")


func test_facing_follows_movement_and_stays_when_idle() -> void:
	var motor: PlayerMotor = _make_motor()
	motor.step(Vector2(0.0, -1.0), DT)
	assert_eq(motor.facing, Vector2(0.0, -1.0), "朝向移動方向")
	motor.step(Vector2.ZERO, DT)
	assert_eq(motor.facing, Vector2(0.0, -1.0), "停下後保持朝向")
	assert_eq(motor.velocity, Vector2.ZERO, "停下後速度為零")


func test_slides_along_wall() -> void:
	var motor: PlayerMotor = _make_motor()
	# 斜走 1.29 秒左右撞到牆（x = 4.55），之後以 5 × cos 45° 的速度沿牆往 -Z 滑，還沒到牆角 (z = −6)。
	_run(motor, Vector2(1.0, -1.0), 1.6)
	assert_almost_eq(motor.position.x, 5.0 - RADIUS, EPSILON, "被牆擋住")
	assert_lt(motor.position.y, -5.0, "沿牆往 -Z 滑動")


func test_click_move_reaches_destination_around_wall() -> void:
	var motor: PlayerMotor = _make_motor()
	assert_true(motor.set_destination(Vector2(10.0, 0.0)), "有路徑")
	assert_true(motor.has_destination(), "點地移動中")
	_run(motor, Vector2.ZERO, 8.0)
	assert_false(motor.has_destination(), "抵達後清除目的地")
	assert_almost_eq(motor.position.distance_to(Vector2(10.0, 0.0)), 0.0, EPSILON, "抵達目的地")


func test_click_move_speed() -> void:
	var motor: PlayerMotor = _make_motor()
	motor.set_destination(Vector2(-10.0, 0.0))
	motor.step(Vector2.ZERO, DT)
	assert_almost_eq(motor.position.x, -SPEED * DT, EPSILON, "點地移動與鍵盤同速")


func test_keyboard_cancels_click_move() -> void:
	var motor: PlayerMotor = _make_motor()
	motor.set_destination(Vector2(-10.0, 0.0))
	_run(motor, Vector2.ZERO, 0.5)
	motor.step(Vector2(0.0, 1.0), DT)
	assert_false(motor.has_destination(), "鍵盤輸入取消點地移動")
	var x: float = motor.position.x
	_run(motor, Vector2.ZERO, 0.5)
	assert_almost_eq(motor.position.x, x, EPSILON, "放開按鍵後不再走向原本的目的地")


func test_stuck_click_move_gives_up() -> void:
	# 直接塞一條穿牆的路徑：走不過去時應在 stuck_time 後放棄。
	var motor: PlayerMotor = _make_motor()
	motor.set_destination(Vector2(-1.0, 0.0))
	motor.position = Vector2(4.0, 0.0)
	motor._path = PackedVector2Array([Vector2(8.0, 0.0)])
	_run(motor, Vector2.ZERO, 1.0)
	assert_false(motor.has_destination(), "被擋住太久就放棄")


func test_never_overlaps_obstacles_while_walking_around() -> void:
	var motor: PlayerMotor = _make_motor()
	motor.set_destination(Vector2(10.0, 3.0))
	for i: int in 600:
		motor.step(Vector2.ZERO, DT)
		assert_false(motor.map.overlaps_circle(motor.position, RADIUS), "第 %d 幀不重疊" % i)
