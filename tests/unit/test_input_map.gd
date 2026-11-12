extends GutTest
## 輸入對應表（04-architecture.md 第 12 節、S1.4-01）：移動的三種方式都有登記。
## 情境只能模擬每個動作的第一個按鍵（WASD），方向鍵在這裡確認。

const MOVE_KEYS: Dictionary[StringName, Array] = {
	&"move_left": [KEY_A, KEY_LEFT],
	&"move_right": [KEY_D, KEY_RIGHT],
	&"move_up": [KEY_W, KEY_UP],
	&"move_down": [KEY_S, KEY_DOWN],
}


func _physical_keys(action: StringName) -> Array[Key]:
	var keys: Array[Key] = []
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventKey:
			keys.append((event as InputEventKey).physical_keycode)
	return keys


func test_move_actions_have_wasd_and_arrow_keys() -> void:
	for action: StringName in MOVE_KEYS:
		var keys: Array[Key] = _physical_keys(action)
		for key: Variant in MOVE_KEYS[action]:
			assert_has(keys, key, "%s 有登記 %s" % [action, OS.get_keycode_string(key)])


func test_move_actions_fire_for_arrow_keys() -> void:
	for action: StringName in MOVE_KEYS:
		var event: InputEventKey = InputEventKey.new()
		event.physical_keycode = MOVE_KEYS[action][1]
		event.pressed = true
		assert_true(event.is_action(action), "方向鍵觸發 %s" % action)


## 除錯面板（WP2.3，僅開發版）：F1 開關。
func test_debug_panel_toggle_is_f1() -> void:
	assert_has(_physical_keys(&"toggle_debug_panel"), KEY_F1, "toggle_debug_panel 登記 F1")


func test_click_move_uses_left_mouse_button() -> void:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	assert_true(event.is_action(&"move_click"), "滑鼠左鍵觸發 move_click")
