extends AutoTestScenario
## selfcheck：驗證情境機制本身（參數、等待、模擬輸入、座標換算、截圖尺寸、失敗與逾時的離開碼）。
##
## 參數 --mode：
##   pass（預設）  全部檢查都應通過，離開碼 0。
##   fail          故意讓一個斷言失敗，離開碼應為 1。
##   hang          故意不結束，搭配 --autotest-timeout=<秒> 驗證逾時，離開碼應為 1。
##   error         故意讓引擎回報一筆錯誤（沒有任何斷言失敗），離開碼應為 1。

const MODE_PASS: String = "pass"
const MODE_FAIL: String = "fail"
const MODE_HANG: String = "hang"
const MODE_ERROR: String = "error"
const ACTION_KEY: StringName = &"interact"
const ACTION_MOUSE: StringName = &"move_click"
const SETTING_BASE_WIDTH: String = "display/window/size/viewport_width"
const SETTING_BASE_HEIGHT: String = "display/window/size/viewport_height"
## 測試按鈕在畫布上的位置（刻意放在偏右下，座標換算錯了就點不到）。
const BUTTON_RECT: Rect2 = Rect2(1500.0, 900.0, 300.0, 100.0)
const HANG_SECONDS: float = 3600.0
const WAIT_SECONDS: float = 0.2
## 計時器以幀為單位觸發，容許前後各差幾幀。
const WAIT_TOLERANCE: float = 0.05

var _button_presses: int = 0
var _game_time: float = 0.0


func _process(delta: float) -> void:
	_game_time += delta


func run() -> void:
	var mode: String = get_arg("mode", MODE_PASS)
	match mode:
		MODE_PASS:
			await _run_pass()
		MODE_FAIL:
			check(false, "這是 --mode=fail 故意造成的失敗")
		MODE_HANG:
			await wait_seconds(HANG_SECONDS)
		MODE_ERROR:
			push_error("這是 --mode=error 故意回報的錯誤")
		_:
			fail("未知的 --mode：%s" % mode)


func _run_pass() -> void:
	check_equal(scenario_name, "selfcheck", "scenario_name")
	check(has_arg("autotest"), "has_arg 看得到 autotest 參數")
	check_equal(get_arg("no_such_arg", "fallback"), "fallback", "get_arg 的預設值")

	var frame_before: int = Engine.get_process_frames()
	await wait_frames(3)
	check_equal(Engine.get_process_frames() - frame_before, 3, "wait_frames(3) 經過的幀數")

	# wait_seconds 算的是遊戲時間（每幀 delta 的累加），所以用同一把尺量，不用實際時鐘。
	var game_time_before: float = _game_time
	await wait_seconds(WAIT_SECONDS)
	var waited: float = _game_time - game_time_before
	check(
		absf(waited - WAIT_SECONDS) <= WAIT_TOLERANCE,
		"wait_seconds(%.2f) 實際經過 %.3f 秒遊戲時間" % [WAIT_SECONDS, waited]
	)

	# 鍵盤動作：按下、放開。
	check(not Input.is_action_pressed(ACTION_KEY), "按下前 %s 未按住" % ACTION_KEY)
	await press_action(ACTION_KEY)
	check(Input.is_action_pressed(ACTION_KEY), "press_action 後 %s 為按住" % ACTION_KEY)
	await release_action(ACTION_KEY)
	check(not Input.is_action_pressed(ACTION_KEY), "release_action 後 %s 已放開" % ACTION_KEY)

	# 滑鼠動作（登記的是滑鼠左鍵）。
	await press_action(ACTION_MOUSE)
	check(Input.is_action_pressed(ACTION_MOUSE), "press_action 後 %s 為按住" % ACTION_MOUSE)
	await release_action(ACTION_MOUSE)
	check(not Input.is_action_pressed(ACTION_MOUSE), "release_action 後 %s 已放開" % ACTION_MOUSE)

	check(not InputMap.has_action(&"no_such_action"), "不存在的動作不在輸入對應表中")

	# 點擊：以畫布座標點一個按鈕，確認座標換算正確。
	var layer: CanvasLayer = CanvasLayer.new()
	add_child(layer)
	var button: Button = Button.new()
	button.text = "selfcheck"
	button.position = BUTTON_RECT.position
	button.size = BUTTON_RECT.size
	button.pressed.connect(_on_button_pressed)
	layer.add_child(button)
	await wait_frames(2)
	await click(BUTTON_RECT.position - Vector2(20.0, 20.0))
	check_equal(_button_presses, 0, "點在按鈕外不觸發")
	await click(BUTTON_RECT.get_center())
	check_equal(_button_presses, 1, "點在按鈕中心觸發一次")

	await screenshot("01_selfcheck")
	var shots: Array[Dictionary] = get_screenshots()
	if check_equal(shots.size(), 1, "截圖數量"):
		var expected: Vector2i = Vector2i(
			ProjectSettings.get_setting(SETTING_BASE_WIDTH),
			ProjectSettings.get_setting(SETTING_BASE_HEIGHT)
		)
		var what: String = "基準解析度"
		# --scale=canvas_items（正常遊玩的縮放）：截圖是視窗大小。
		if get_arg(AutoTest.KEY_SCALE) == AutoTest.SCALE_CANVAS_ITEMS:
			expected = get_window().size
			what = "視窗大小"
		check_equal(shots[0]["width"], expected.x, "截圖寬度等於" + what)
		check_equal(shots[0]["height"], expected.y, "截圖高度等於" + what)
		check(FileAccess.file_exists(output_dir.path_join(str(shots[0]["file"]))), "截圖檔案存在")

	layer.queue_free()


func _on_button_pressed() -> void:
	_button_presses += 1
