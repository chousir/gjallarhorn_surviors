extends AutoTestScenario
## dodge_basic（SX-37）：閃避的特效與 HUD 冷卻格。按鍵走 dodge 動作在輸入對應表的第一個鍵（空白鍵）。
## 特效只留 0.4 秒，衝刺與瞬移的那一段放慢成 SLOW_MOTION 倍速再截圖。
## 1. 劍士往空地衝刺：留下殘影、呼叫衝刺音效、冷卻格變暗並寫秒數、無敵中身體泛淡藍光（截圖）。
## 2. 劍士斜著衝向牆：碰到牆貼著邊滑開、殘影沿著牆（截圖）。
## 3. 冷卻中再按：沒有發動、冷卻格閃紅（截圖）；滑鼠停在冷卻格上顯示說明（截圖）。
## 4. 魔法師往空地瞬移：起點與落點各一道光柱、呼叫瞬移音效（截圖）。
## 5. 魔法師臉貼著牆瞬移：留在原地照樣發動，原地一道光柱、進冷卻、有無敵、不算拒絕也不閃紅（截圖）。

const ARENA_SCENE: String = "res://game/arena/arena.tscn"
const TEST_MAP: String = "map_test_arena"
const SEED: int = 20261204
const SETTLE_FRAMES: int = 4
const SLOW_MOTION: float = 0.1
## 放慢時，按下後等這麼久（遊戲時間）再截圖：衝刺（0.15 秒）剛結束，殘影還沒淡完。
const AFTER_DASH: float = 0.18
const AFTER_BLINK: float = 0.06
const DASH_WAIT: float = 0.4
const DISTANCE: float = 4.0
const DISTANCE_TOLERANCE: float = 0.05
## 測試地圖 (7, 0) 的方塊（寬 1.5、z −6～6）的左面。
const WALL_FACE_X: float = 6.25
## 往空地衝刺的起點與方向（左邊 7 公尺內沒有障礙物）。
const OPEN_START: Vector2 = Vector2(0.0, 2.0)
const OPEN_DIRECTION: Vector2 = Vector2(-1.0, 0.0)
## 斜著衝向牆：起點在牆前 2 公尺，方向右下 45°。
const WALL_START: Vector2 = Vector2(3.8, -2.0)
const WALL_DIRECTION: Vector2 = Vector2(0.70710678, 0.70710678)
const ACTION_DODGE: StringName = &"dodge"
const MIN_GHOSTS: int = 3

var _arena: Arena
var _battle: Battle


func run() -> void:
	if not await _load("swordsman"):
		return
	await _dash_open()
	await _dash_wall()
	await _denied_and_tooltip()
	if not await _load("mage"):
		return
	await _blink_open()
	await _blink_in_place()


func _load(class_id: String) -> bool:
	Engine.time_scale = 1.0
	Arena.requested_class_id = class_id
	Arena.requested_map_id = TEST_MAP
	Arena.level_up_draft = false
	Arena.run_loot = false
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
	_arena.set_ambience("noon", "clear")
	check(_arena.hud.dodge_slot.visible, "%s：有閃避冷卻格" % class_id)
	await wait_frames(SETTLE_FRAMES)
	return true


## 站到 at、面向 direction、冷卻歸零，等鏡頭跟上。
func _place(at: Vector2, direction: Vector2) -> void:
	var motor: PlayerMotor = _battle.motor
	motor.position = at
	motor.facing = direction
	motor.dodge_cooldown_left = 0.0
	_arena.camera.snap_to(at)
	await wait_frames(SETTLE_FRAMES)


func _cues(id: StringName) -> int:
	return AudioManager.cues.get(id, 0)


func _dash_open() -> void:
	var motor: PlayerMotor = _battle.motor
	await _place(OPEN_START, OPEN_DIRECTION)
	var cues: int = _cues(DodgeView.SFX_DASH)
	Engine.time_scale = SLOW_MOTION
	await tap_action(ACTION_DODGE)
	await wait_seconds(AFTER_DASH)
	Engine.time_scale = 1.0
	check_equal(motor.dodge_count, 1, "衝刺發動")
	check(not motor.is_dashing(), "衝刺結束")
	var moved: float = motor.position.distance_to(OPEN_START)
	check(absf(moved - DISTANCE) < DISTANCE_TOLERANCE, "空地衝刺 4 公尺（%.3f）" % moved)
	var ghosts: int = _arena.dodge_view.visible_ghosts()
	check(ghosts >= MIN_GHOSTS, "衝刺留下殘影（%d 個）" % ghosts)
	check_equal(_cues(DodgeView.SFX_DASH), cues + 1, "呼叫一次衝刺音效")
	var slot: DodgeSlotHud = _arena.hud.dodge_slot
	check(not slot.cooldown_label.text.is_empty(), "冷卻格寫秒數（%s）" % slot.cooldown_label.text)
	check_equal(slot.name_label.text, tr("UI_DODGE_DASH_NAME"), "冷卻格寫「衝刺」")
	check(motor.is_invulnerable(), "按下 0.18 秒後仍無敵")
	check_equal(_arena.body_glow(), Arena.INVULNERABLE_COLOR, "無敵中身體泛淡藍光")
	await screenshot("01_dash_ghosts")


func _dash_wall() -> void:
	var motor: PlayerMotor = _battle.motor
	await wait_seconds(DASH_WAIT)
	check(not motor.is_invulnerable(), "無敵結束")
	check_equal(_arena.body_glow(), Color.TRANSPARENT, "無敵結束後身體不再發光")
	await _place(WALL_START, WALL_DIRECTION)
	Engine.time_scale = SLOW_MOTION
	await tap_action(ACTION_DODGE)
	await wait_seconds(AFTER_DASH)
	Engine.time_scale = 1.0
	check_equal(motor.dodge_count, 2, "斜著衝向牆")
	var touching: float = WALL_FACE_X - motor.radius
	check(
		absf(motor.position.x - touching) < DISTANCE_TOLERANCE, "貼著牆停下（x = %.3f）" % motor.position.x
	)
	check(
		motor.position.y - WALL_START.y > 2.0,
		"沿著牆滑開（z 前進 %.2f 公尺）" % (motor.position.y - WALL_START.y)
	)
	check(not _battle.map.overlaps_circle(motor.position, motor.radius), "不在牆裡")
	check(_arena.dodge_view.visible_ghosts() >= MIN_GHOSTS, "沿路有殘影")
	await screenshot("02_dash_wall_slide")


func _denied_and_tooltip() -> void:
	var motor: PlayerMotor = _battle.motor
	var slot: DodgeSlotHud = _arena.hud.dodge_slot
	check(motor.dodge_cooldown_left > 0.0, "還在冷卻")
	var denials: int = _battle.dodge_denials
	await tap_action(ACTION_DODGE)
	check_equal(motor.dodge_count, 2, "冷卻中按了不發動")
	check_equal(_battle.dodge_denials, denials + 1, "記一次拒絕")
	check(slot.is_flashing(), "冷卻格閃紅")
	await screenshot("03_cooldown_denied")
	await move_mouse(slot.slot.get_global_rect().get_center())
	await wait_frames(2)
	check(slot.tooltip.visible, "滑鼠停在冷卻格上顯示說明")
	var text: String = slot.tooltip_label.text
	check(
		text.contains("0.15") and text.contains("4") and text.contains("Shift"), "說明寫出時間、距離、冷卻與按鍵"
	)
	var tooltip: Rect2 = slot.tooltip.get_global_rect()
	check(get_viewport().get_visible_rect().encloses(tooltip), "說明在畫面內")
	await screenshot("04_tooltip")
	await move_mouse(Vector2(960.0, 300.0))


func _blink_open() -> void:
	var motor: PlayerMotor = _battle.motor
	await _place(OPEN_START, OPEN_DIRECTION)
	var cues: int = _cues(DodgeView.SFX_BLINK)
	Engine.time_scale = SLOW_MOTION
	await tap_action(ACTION_DODGE)
	await wait_seconds(AFTER_BLINK)
	Engine.time_scale = 1.0
	check_equal(motor.dodge_count, 1, "瞬移發動")
	var moved: float = motor.position.distance_to(OPEN_START)
	check(absf(moved - DISTANCE) < DISTANCE_TOLERANCE, "瞬移 4 公尺（%.3f）" % moved)
	check_equal(_arena.dodge_view.visible_flashes(), 2, "起點與落點各一道光柱")
	check_equal(_cues(DodgeView.SFX_BLINK), cues + 1, "呼叫一次瞬移音效")
	check_equal(_arena.hud.dodge_slot.name_label.text, tr("UI_DODGE_BLINK_NAME"), "冷卻格寫「瞬移」")
	await screenshot("05_blink_flashes")


func _blink_in_place() -> void:
	var motor: PlayerMotor = _battle.motor
	await wait_seconds(DASH_WAIT)
	check_equal(_arena.dodge_view.visible_flashes(), 0, "上一次的光柱已經淡完")
	var against: Vector2 = Vector2(WALL_FACE_X - motor.radius, 0.0)
	await _place(against, Vector2(1.0, 0.0))
	var denials: int = _battle.dodge_denials
	var cues: int = _cues(DodgeView.SFX_BLINK)
	Engine.time_scale = SLOW_MOTION
	await tap_action(ACTION_DODGE)
	await wait_seconds(AFTER_BLINK)
	Engine.time_scale = 1.0
	check_equal(motor.dodge_count, 2, "臉貼著牆：照樣發動")
	check_equal(motor.position, against, "留在原地")
	check(motor.dodge_cooldown_left > 0.0, "進冷卻（%.2f 秒）" % motor.dodge_cooldown_left)
	check_equal(_battle.dodge_denials, denials, "不算拒絕")
	check(not _arena.hud.dodge_slot.is_flashing(), "冷卻格不閃紅")
	check_equal(_arena.dodge_view.visible_flashes(), 1, "原地一道光柱")
	check_equal(_cues(DodgeView.SFX_BLINK), cues + 1, "呼叫一次瞬移音效")
	check(motor.is_invulnerable(), "有無敵時間")
	check_equal(_arena.body_glow(), Arena.INVULNERABLE_COLOR, "身體泛淡藍光")
	await screenshot("06_blink_in_place")
