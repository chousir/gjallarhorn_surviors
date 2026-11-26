@abstract class_name AutoTestScenario
extends Node
## 情境腳本的基底類別。
##
## 每個情境是一個 autotest/<名稱>.gd，繼承本類別並實作 run()；run() 結束就代表情境結束。
## 由 AutoTest autoload 載入（見 autoload/auto_test.gd），通常以 tools/run_scenario.ps1 <名稱> 啟動。
## 檔名以底線開頭的（例如本檔）不是情境，不能被載入。
##
## 範例：
## [codeblock]
## extends AutoTestScenario
##
## func run() -> void:
##     await wait_seconds(0.5)
##     await tap_action(&"interact")
##     check(get_tree().current_scene != null, "場景已載入")
##     await screenshot("01_after_interact")
## [/codeblock]
##
## 會等待的方法（wait_*、輸入、screenshot）都要加 await。
## 執行期間引擎回報的任何錯誤或警告（含腳本錯誤、push_error、push_warning）都會讓情境判為失敗。
## 座標一律是畫布座標（基準解析度 1920×1080 下的像素），與實際視窗大小無關。

## 情境名稱與截圖步驟名稱可用的字元。
const NAME_CHARS: String = "abcdefghijklmnopqrstuvwxyz0123456789_"
const SCREENSHOT_EXTENSION: String = ".png"

## 情境名稱（即檔名去掉 .gd）。
var scenario_name: String = ""
## 截圖與結果的輸出目錄（絕對路徑），即 .artifacts/<情境名稱>/。
var output_dir: String = ""
## 啟動時 `--` 之後的所有 `--key=value` 參數；key 不含開頭的 `--`。
var args: Dictionary[String, String] = {}

var _failures: PackedStringArray = []
var _screenshots: Array[Dictionary] = []
var _check_count: int = 0
var _mouse_position: Vector2 = Vector2.ZERO


## 情境預設在測試地圖（長牆、測試怪）上進行；要用正式地圖的情境在 run() 開頭改 Arena.map_override。
func _init() -> void:
	Arena.map_override = Arena.TEST_MAP_ID
	# 起手技能：情境預設不帶（既有情境都假設開局技能欄是空的）；要帶的情境自己打開，
	# 有登入角色的照角色檔。
	Arena.default_start_skill = false


## 情境內容。回傳即結束；之後由 AutoTest 依有無失敗決定離開碼。
@abstract func run() -> void


## 名稱只能用小寫英數與底線，且不以底線開頭（用於情境名稱與截圖步驟名稱）。
static func is_valid_name(text: String) -> bool:
	if text.is_empty() or text.begins_with("_"):
		return false
	for i: int in text.length():
		if not NAME_CHARS.contains(text[i]):
			return false
	return true


# ---- 參數 ----


func has_arg(key: String) -> bool:
	return args.has(key)


## 取得啟動參數；沒給時回傳 default_value。數字請自行以 to_int()／to_float() 轉換。
func get_arg(key: String, default_value: String = "") -> String:
	return args.get(key, default_value)


# ---- 等待 ----


func wait_frames(count: int = 1) -> void:
	for i: int in maxi(count, 1):
		await get_tree().process_frame


## 等待遊戲時間（受 Engine.time_scale 影響；遊戲暫停時仍會計時）。
func wait_seconds(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


# ---- 模擬輸入 ----
# 送出的是該動作在輸入對應表登記的第一個實體按鍵或滑鼠鍵，所以會連同對應表一起驗證。
# 輸入事件要到下一幀才生效，因此每個方法送出後都會等一幀。


func press_action(action: StringName) -> void:
	await _send_action(action, true)


func release_action(action: StringName) -> void:
	await _send_action(action, false)


## 按下後維持 hold_frames 幀再放開。
func tap_action(action: StringName, hold_frames: int = 2) -> void:
	await _send_action(action, true)
	await wait_frames(hold_frames)
	await _send_action(action, false)


func move_mouse(canvas_position: Vector2) -> void:
	_mouse_position = canvas_position
	var event: InputEventMouseMotion = InputEventMouseMotion.new()
	event.position = _to_window_position(canvas_position)
	event.global_position = event.position
	Input.parse_input_event(event)
	await wait_frames(1)


## 捲動容器的內容比容器高時，滾輪往下捲得動（從頂端開始，檢查完回到頂端）；放得下時不檢查。
## 回傳是否需要捲動。
func wheel_scrolls(scroll: ScrollContainer, what: String) -> bool:
	var bar: VScrollBar = scroll.get_v_scroll_bar()
	if bar.max_value - bar.page <= 1.0:
		return false
	scroll.scroll_vertical = 0
	await wait_frames(2)
	for k: int in 3:
		await click(scroll.get_global_rect().get_center(), MOUSE_BUTTON_WHEEL_DOWN)
	await wait_frames(2)
	check(scroll.scroll_vertical > 0, "%s：滾輪往下捲（%d）" % [what, scroll.scroll_vertical])
	scroll.scroll_vertical = 0
	return true


## 把滑鼠移到指定位置並點一下。
func click(canvas_position: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	await move_mouse(canvas_position)
	await _send_mouse_button(button, true)
	await _send_mouse_button(button, false)


# ---- 截圖 ----


## 把目前畫面存成 <output_dir>/<step>.png。step 建議加序號，例如 "01_title"。
func screenshot(step: String) -> void:
	if not is_valid_name(step):
		fail("截圖步驟名稱不合法：「%s」（只能用小寫英數與底線）" % step)
		return
	# 先等一幀讓版面重排完成，再等這一幀畫完才取圖。
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	var file_name: String = step + SCREENSHOT_EXTENSION
	var error: Error = image.save_png(output_dir.path_join(file_name))
	if error != OK:
		fail("截圖 %s 寫入失敗（%s）" % [file_name, error_string(error)])
		return
	_screenshots.append(
		{"file": file_name, "width": image.get_width(), "height": image.get_height()}
	)
	print("[AutoTest] 截圖：%s（%d×%d）" % [file_name, image.get_width(), image.get_height()])


# ---- 斷言 ----
# 失敗不會中斷情境，會記錄下來並讓離開碼變成 1。回傳值是條件本身，方便決定要不要繼續。


func check(condition: bool, label: String) -> bool:
	_check_count += 1
	if not condition:
		fail(label)
	return condition


func check_equal(actual: Variant, expected: Variant, label: String) -> bool:
	var same: bool = typeof(actual) == typeof(expected) and actual == expected
	_check_count += 1
	if not same:
		fail("%s：預期 %s，實際 %s" % [label, var_to_str(expected), var_to_str(actual)])
	return same


## 直接記錄一筆失敗。
func fail(message: String) -> void:
	_failures.append(message)
	print("[AutoTest] 失敗：%s" % message)


# ---- 供 AutoTest 讀取結果 ----


func get_failures() -> PackedStringArray:
	return _failures


func get_screenshots() -> Array[Dictionary]:
	return _screenshots


func get_check_count() -> int:
	return _check_count


# ---- 內部 ----


func _send_action(action: StringName, pressed: bool) -> void:
	if not InputMap.has_action(action):
		fail("輸入動作不存在：%s" % action)
		return
	var events: Array[InputEvent] = InputMap.action_get_events(action)
	if events.is_empty():
		fail("輸入動作沒有登記任何按鍵：%s" % action)
		return
	var template: InputEvent = events[0]
	if template is InputEventKey:
		# 複製登記的事件以保留 device 等預設值（見 04-architecture.md 第 12 節）。
		var key_event: InputEventKey = template.duplicate() as InputEventKey
		key_event.pressed = pressed
		Input.parse_input_event(key_event)
		await wait_frames(1)
	elif template is InputEventMouseButton:
		await _send_mouse_button((template as InputEventMouseButton).button_index, pressed)
	else:
		fail("輸入動作 %s 的第一個事件不是按鍵或滑鼠鍵，無法模擬" % action)


func _send_mouse_button(button: MouseButton, pressed: bool) -> void:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = button
	event.pressed = pressed
	event.position = _to_window_position(_mouse_position)
	event.global_position = event.position
	Input.parse_input_event(event)
	await wait_frames(1)


## 畫布座標 → 視窗座標（視窗可能比基準解析度小，見 AutoTest 的視窗設定）。
func _to_window_position(canvas_position: Vector2) -> Vector2:
	return get_viewport().get_final_transform() * canvas_position
