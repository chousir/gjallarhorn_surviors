extends AutoTestScenario
## dodge_input（SX-37）：閃避鍵在真的場景裡怎麼傳遞。按鍵事件照實體鍵盤送（keycode 與 physical_keycode
## 都有值），所以也會對到 Godot 預設的 ui_accept（空白鍵）。
## 1. 劍士按空白鍵：衝刺 4 公尺（截圖）；冷卻中再按沒有反應、記一次拒絕。
## 2. 左 Shift 也能衝刺；右 Shift 不行；按住 Shift 時 W 照樣往上走。
## 3. 升級三選一開著時按空白鍵：不衝刺、介面不變（截圖）；按 1 選卡後也不會補發。
## 4. 寶箱三選一同上。
## 5. 暫停選單（「繼續」有焦點）按空白鍵：只觸發介面確認（選單關閉、回到戰鬥），不衝刺（截圖）。
## 6. 魔法師按空白鍵：立刻瞬移 4 公尺（沒有衝刺狀態）；朝牆瞬移時停在牆前（截圖）。

const ARENA_SCENE: String = "res://game/arena/arena.tscn"
const TEST_MAP: String = "map_test_arena"
const SEED: int = 20261203
const SETTLE_FRAMES: int = 4
## 衝刺 0.15 秒，等這麼久一定結束。
const DASH_WAIT: float = 0.4
const DISTANCE_TOLERANCE: float = 0.05
## 測試地圖 (7, 0) 的方塊（寬 1.5）的左面。
const WALL_FACE_X: float = 6.25
const WALK_SECONDS: float = 0.5

var _arena: Arena
var _battle: Battle


func run() -> void:
	if not await _load("swordsman"):
		return
	await _dash_with_space()
	await _shift_keys()
	await _level_up_draft()
	await _chest_draft()
	await _pause_menu()
	if not await _load("mage"):
		return
	await _blink()


func _load(class_id: String) -> bool:
	Arena.requested_class_id = class_id
	Arena.requested_map_id = TEST_MAP
	Arena.level_up_draft = true
	Arena.run_loot = true
	Arena.run_meat = false
	get_tree().change_scene_to_file(ARENA_SCENE)
	await wait_frames(3)
	_arena = get_tree().current_scene as Arena
	if not check(_arena != null, "已載入測試地圖（%s）" % class_id):
		return false
	_battle = _arena.battle
	_arena.rng.seed = SEED
	_battle.reseed_combat()
	_battle.spawner.enabled = false
	_arena.debug_panel.set_invincible(true)
	await wait_frames(SETTLE_FRAMES)
	return true


## 照實體鍵盤送一個按鍵事件（keycode 與 physical_keycode 都設，ui_accept 才對得到空白鍵）。
func _key(keycode: Key, pressed: bool, location: KeyLocation = KEY_LOCATION_UNSPECIFIED) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = keycode
	event.physical_keycode = keycode
	event.key_label = keycode
	event.location = location
	event.shift_pressed = keycode == KEY_SHIFT or Input.is_physical_key_pressed(KEY_SHIFT)
	event.pressed = pressed
	Input.parse_input_event(event)
	await wait_frames(1)


func _tap(keycode: Key, location: KeyLocation = KEY_LOCATION_UNSPECIFIED) -> void:
	await _key(keycode, true, location)
	await wait_frames(1)
	await _key(keycode, false, location)
	await wait_frames(2)


func _ready_to_dodge() -> void:
	_battle.motor.dodge_cooldown_left = 0.0
	await wait_frames(1)


func _dash_with_space() -> void:
	var motor: PlayerMotor = _battle.motor
	var start: Vector2 = motor.position
	var facing: Vector2 = motor.facing
	await _tap(KEY_SPACE)
	check_equal(motor.dodge_count, 1, "空白鍵衝刺")
	await wait_seconds(DASH_WAIT)
	check(not motor.is_dashing(), "衝刺結束")
	var moved: Vector2 = motor.position - start
	check(absf(moved.length() - 4.0) < DISTANCE_TOLERANCE, "衝刺 4 公尺（%.3f）" % moved.length())
	check(moved.normalized().dot(facing) > 0.999, "沒有輸入時照面向")
	await screenshot("01_dash")
	await _tap(KEY_SPACE)
	check_equal(motor.dodge_count, 1, "冷卻中再按沒有反應")
	check_equal(_battle.dodge_denials, 1, "冷卻中記一次拒絕")


func _shift_keys() -> void:
	var motor: PlayerMotor = _battle.motor
	await _ready_to_dodge()
	await _tap(KEY_SHIFT, KEY_LOCATION_LEFT)
	check_equal(motor.dodge_count, 2, "左 Shift 衝刺")
	await wait_seconds(DASH_WAIT)
	await _ready_to_dodge()
	await _tap(KEY_SHIFT, KEY_LOCATION_RIGHT)
	check_equal(motor.dodge_count, 2, "右 Shift 不衝刺")
	# 按住左 Shift（衝刺一次）再按住 W：W 的事件帶著 shift_pressed，仍然要往上走（yaw 0：−Z）。
	await _ready_to_dodge()
	await _key(KEY_SHIFT, true, KEY_LOCATION_LEFT)
	await wait_seconds(DASH_WAIT)
	var before: Vector2 = motor.position
	await _key(KEY_W, true)
	await wait_seconds(WALK_SECONDS)
	await _key(KEY_W, false)
	await _key(KEY_SHIFT, false, KEY_LOCATION_LEFT)
	check(
		before.y - motor.position.y > 1.0,
		"按住 Shift 時 W 照樣往上走（%.2f 公尺）" % (before.y - motor.position.y)
	)
	check_equal(motor.dodge_count, 3, "按住 Shift 只衝刺一次")


func _give_level() -> void:
	var run: RunState = _battle.run
	_battle.pickups.drop(_battle.motor.position, run.xp_to_next - run.xp + 0.01)
	await wait_frames(6)


## 介面開著時按空白鍵：不衝刺、位置不變、介面還在；用 1 選卡後也不會補發。
func _space_on_draft(label: String, shot: String) -> void:
	var panel: LevelUpPanel = _arena.hud.level_up
	var motor: PlayerMotor = _battle.motor
	check(panel.visible and _battle.awaiting_draft(), "%s：出現三選一" % label)
	var count: int = motor.dodge_count
	var denials: int = _battle.dodge_denials
	var position: Vector2 = motor.position
	await _tap(KEY_SPACE)
	check(panel.visible and _battle.awaiting_draft(), "%s：空白鍵不關閉介面" % label)
	check_equal(motor.dodge_count, count, "%s：空白鍵不衝刺" % label)
	check_equal(_battle.dodge_denials, denials, "%s：不算拒絕" % label)
	check_equal(motor.position, position, "%s：位置不變" % label)
	await screenshot(shot)
	await _tap(KEY_1)
	await wait_frames(SETTLE_FRAMES)
	check(not _battle.awaiting_draft(), "%s：按 1 選卡" % label)
	check_equal(motor.dodge_count, count, "%s：選完卡不補發衝刺" % label)
	check(not motor.is_dashing(), "%s：沒有在衝刺" % label)


func _level_up_draft() -> void:
	await wait_seconds(DASH_WAIT)
	await _ready_to_dodge()
	await _give_level()
	await _space_on_draft("升級", "02_level_up_space")


func _chest_draft() -> void:
	await _ready_to_dodge()
	_battle.silver = 500.0
	_battle.chests.place(_battle.motor.position + Vector2(0.6, 0.0))
	await wait_frames(SETTLE_FRAMES)
	check_equal(_battle.draft_mode(), Battle.DRAFT_CHEST, "寶箱：打開的是寶箱")
	await _space_on_draft("寶箱", "03_chest_space")


func _pause_menu() -> void:
	var motor: PlayerMotor = _battle.motor
	await _ready_to_dodge()
	await tap_action(&"pause")
	await wait_frames(SETTLE_FRAMES)
	var menu: PauseMenu = _arena.hud.pause_menu
	check(_arena.hud.is_paused(), "暫停選單打開")
	check(menu.resume_button.has_focus(), "「繼續」有焦點")
	await screenshot("04_pause_focus")
	var count: int = motor.dodge_count
	var position: Vector2 = motor.position
	await _tap(KEY_SPACE)
	await wait_frames(SETTLE_FRAMES)
	check(not _arena.hud.is_paused(), "空白鍵按下「繼續」")
	check_equal(motor.dodge_count, count, "暫停選單的空白鍵不衝刺")
	check_equal(motor.position, position, "位置不變")
	await _tap(KEY_SPACE)
	check_equal(motor.dodge_count, count + 1, "回到戰鬥後空白鍵照常衝刺")


func _blink() -> void:
	var motor: PlayerMotor = _battle.motor
	var start: Vector2 = motor.position
	# 事件在下一幀開頭才送出，按下後等一幀再看。
	await _key(KEY_SPACE, true)
	await wait_frames(1)
	check_equal(motor.dodge_count, 1, "魔法師空白鍵瞬移")
	check(not motor.is_dashing(), "瞬移沒有衝刺狀態")
	check(
		absf(motor.position.distance_to(start) - 4.0) < DISTANCE_TOLERANCE,
		"按下後立刻在 4 公尺外（%.3f）" % motor.position.distance_to(start)
	)
	await _key(KEY_SPACE, false)
	await _ready_to_dodge()
	motor.position = Vector2(3.0, 0.0)
	motor.facing = Vector2(1.0, 0.0)
	await wait_frames(SETTLE_FRAMES)
	await _tap(KEY_SPACE)
	check_equal(motor.dodge_count, 2, "朝牆瞬移")
	check(
		absf(motor.position.x - (WALL_FACE_X - motor.radius)) < DISTANCE_TOLERANCE,
		"停在牆前（x = %.3f）" % motor.position.x
	)
	check(not _battle.map.overlaps_circle(motor.position, motor.radius), "不在牆裡")
	await wait_frames(SETTLE_FRAMES)
	await screenshot("05_blink_wall")
