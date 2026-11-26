extends Node
## AutoTest：以 `-- --autotest=<名稱>` 啟動時，載入並執行 autotest/<名稱>.gd 情境。
##
## 啟動方式（通常透過 tools/run_scenario.ps1）：
##   godot --path . -- --autotest=<名稱> [--autotest-timeout=<秒>] [--key=value ...]
## 參數必須放在 `--` 之後；其餘 `--key=value` 會原樣交給情境（AutoTestScenario.get_arg）。
## 沒有 --autotest 參數時這個節點什麼都不做。
##
## 輸出：.artifacts/<名稱>/ 下的截圖與 result.json。
## 離開碼：0 = 通過；1 = 有斷言失敗、逾時，或執行期間引擎回報錯誤／警告（含腳本錯誤）；
## 2 = 環境問題（找不到情境、headless、畫面尺寸不對）。
##
## 情境 API 見 autotest/_scenario.gd；機制說明見 docs/design/04-architecture.md 第 11 節。

const EXIT_PASSED: int = 0
const EXIT_FAILED: int = 1
const EXIT_ENVIRONMENT: int = 2

const ARG_PREFIX: String = "--"
const KEY_SCENARIO: String = "autotest"
const KEY_TIMEOUT: String = "autotest-timeout"
## --scale=canvas_items：照正常遊玩的縮放（canvas_items、視窗 NORMAL_WINDOW_SIZE），不強制 viewport。
const KEY_SCALE: String = "scale"
const SCALE_CANVAS_ITEMS: String = "canvas_items"
const NORMAL_WINDOW_SIZE: Vector2i = Vector2i(1600, 900)
## 情境逾時（實際秒數，不受 Engine.time_scale 影響）。
const DEFAULT_TIMEOUT_SEC: float = 120.0

const SCENARIO_DIR: String = "res://autotest/"
const SCENARIO_EXTENSION: String = ".gd"
const OUTPUT_ROOT: String = "res://.artifacts/"
const RESULT_FILE: String = "result.json"
const HEADLESS_DISPLAY_NAME: String = "headless"
const SETTING_BASE_WIDTH: String = "display/window/size/viewport_width"
const SETTING_BASE_HEIGHT: String = "display/window/size/viewport_height"
## 調整視窗後等待幾幀再開始情境，讓視窗尺寸與主場景就緒。
const SETTLE_FRAMES: int = 5
## 寫進結果的引擎錯誤／警告筆數上限（超過的只計數）。
const MAX_REPORTED_PROBLEMS: int = 20

const VIDEO_ADAPTER_TYPE_NAMES: Dictionary[int, String] = {
	RenderingDevice.DEVICE_TYPE_OTHER: "other",
	RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU: "integrated",
	RenderingDevice.DEVICE_TYPE_DISCRETE_GPU: "discrete",
	RenderingDevice.DEVICE_TYPE_VIRTUAL_GPU: "virtual",
	RenderingDevice.DEVICE_TYPE_CPU: "cpu",
}

## 有 --autotest 參數（情境執行中）。存檔與視窗設定用它決定要不要避開正式的存檔與視窗。
var active: bool = false
## 情境名稱（active 時才有）。
var scenario_name: String = ""

var _scenario: AutoTestScenario = null
var _problem_logger: ProblemLogger = null
var _finished: bool = false
var _started_msec: int = 0


## 把 `--key=value` 與 `--flag` 形式的參數轉成字典（key 不含 `--`；flag 的值為空字串）。
## 其他形式的參數略過。
static func parse_args(raw_args: PackedStringArray) -> Dictionary[String, String]:
	var parsed: Dictionary[String, String] = {}
	for raw: String in raw_args:
		if not raw.begins_with(ARG_PREFIX):
			continue
		var body: String = raw.substr(ARG_PREFIX.length())
		var separator: int = body.find("=")
		if separator < 0:
			if not body.is_empty():
				parsed[body] = ""
		elif separator > 0:
			parsed[body.substr(0, separator)] = body.substr(separator + 1)
	return parsed


## 逾時秒數：參數不是正數時用預設值。
static func parse_timeout(args: Dictionary[String, String]) -> float:
	var text: String = args.get(KEY_TIMEOUT, "")
	if text.is_valid_float() and text.to_float() > 0.0:
		return text.to_float()
	return DEFAULT_TIMEOUT_SEC


func _ready() -> void:
	var args: Dictionary[String, String] = parse_args(OS.get_cmdline_user_args())
	if not args.has(KEY_SCENARIO):
		return
	active = true
	scenario_name = args[KEY_SCENARIO]
	# 情境在遊戲暫停（例如升級選卡）時也要繼續跑。
	process_mode = Node.PROCESS_MODE_ALWAYS
	_start(args)


func _start(args: Dictionary[String, String]) -> void:
	_started_msec = Time.get_ticks_msec()
	var scenario_name: String = args[KEY_SCENARIO]
	print("[AutoTest] 情境：%s" % scenario_name)
	print("[AutoTest] 顯示卡：%s" % _describe_video_adapter())

	var problem: String = _create_scenario(scenario_name, args)
	if not problem.is_empty():
		_abort(problem)
		return

	# 從這裡開始，引擎回報的錯誤與警告都算進情境結果。
	_problem_logger = ProblemLogger.new()
	OS.add_logger(_problem_logger)

	var base_size: Vector2i = _get_base_size()
	_prepare_window(base_size, args.get(KEY_SCALE, "") == SCALE_CANVAS_ITEMS)
	for i: int in SETTLE_FRAMES:
		await get_tree().process_frame
	var viewport_size: Vector2i = Vector2i(get_viewport().get_visible_rect().size)
	if viewport_size != base_size:
		_abort("畫面尺寸是 %s，不是基準解析度 %s" % [viewport_size, base_size])
		return

	var timeout_sec: float = parse_timeout(args)
	get_tree().create_timer(timeout_sec, true, false, true).timeout.connect(
		_on_timeout.bind(timeout_sec)
	)
	add_child(_scenario)
	await _scenario.run()
	_finish()


## 載入情境腳本並建立 _scenario。成功回傳空字串，否則回傳無法執行的原因。
func _create_scenario(scenario_name: String, args: Dictionary[String, String]) -> String:
	if DisplayServer.get_name() == HEADLESS_DISPLAY_NAME:
		return "情境需要實際視窗才能截圖，不能用 --headless 執行"
	if not AutoTestScenario.is_valid_name(scenario_name):
		return "情境名稱不合法：「%s」（只能用小寫英數與底線，且不以底線開頭）" % scenario_name
	var script_path: String = SCENARIO_DIR + scenario_name + SCENARIO_EXTENSION
	if not ResourceLoader.exists(script_path):
		return "找不到情境腳本：%s" % script_path
	var instance: AutoTestScenario = _instantiate_scenario(script_path)
	if instance == null:
		return "情境腳本無法載入，或沒有繼承 AutoTestScenario：%s" % script_path

	var output_dir: String = ProjectSettings.globalize_path(OUTPUT_ROOT + scenario_name)
	var dir_error: Error = DirAccess.make_dir_recursive_absolute(output_dir)
	if dir_error != OK:
		instance.free()
		return "無法建立輸出目錄 %s（%s）" % [output_dir, error_string(dir_error)]

	_scenario = instance
	_scenario.name = "Scenario"
	_scenario.scenario_name = scenario_name
	_scenario.output_dir = output_dir
	_scenario.args = args
	return ""


func _instantiate_scenario(script_path: String) -> AutoTestScenario:
	var script: GDScript = load(script_path) as GDScript
	if script == null or not script.can_instantiate():
		return null
	var instance: Object = script.new()
	if instance is AutoTestScenario:
		return instance as AutoTestScenario
	if instance is Node:
		(instance as Node).free()
	return null


## 讓截圖固定為基準解析度，不受螢幕大小影響：
## 視窗改成無邊框並縮到螢幕放得下的最大等比例尺寸，畫面則以 viewport 縮放模式固定用基準解析度算繪，
## 再縮放顯示到視窗上。截圖取的是算繪結果，所以一定是基準解析度。
## （本機螢幕 1600×900，直接開 1920×1080 視窗會被系統縮成 1604×881。）
## normal_play：照正常遊玩的 canvas_items 縮放（專案設定），視窗 NORMAL_WINDOW_SIZE；
## 畫布座標仍是基準解析度，截圖則是視窗的實際像素。
func _prepare_window(base_size: Vector2i, normal_play: bool) -> void:
	var window: Window = get_window()
	var screen: int = window.current_screen
	var screen_size: Vector2i = DisplayServer.screen_get_size(screen)
	var target: Vector2i = NORMAL_WINDOW_SIZE if normal_play else base_size
	var fit: float = minf(
		1.0, minf(float(screen_size.x) / target.x, float(screen_size.y) / target.y)
	)
	window.mode = Window.MODE_WINDOWED
	window.borderless = true
	window.size = Vector2i((Vector2(target) * fit).round())
	window.position = DisplayServer.screen_get_position(screen)
	if normal_play:
		return
	window.content_scale_size = base_size
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP


func _get_base_size() -> Vector2i:
	var width: int = ProjectSettings.get_setting(SETTING_BASE_WIDTH)
	var height: int = ProjectSettings.get_setting(SETTING_BASE_HEIGHT)
	return Vector2i(width, height)


func _describe_video_adapter() -> String:
	var adapter_name: String = RenderingServer.get_video_adapter_name()
	if adapter_name.is_empty():
		return "（無）"
	return (
		"%s（%s，%s）"
		% [adapter_name, RenderingServer.get_video_adapter_vendor(), _get_video_adapter_type_name()]
	)


func _get_video_adapter_type_name() -> String:
	var type: int = RenderingServer.get_video_adapter_type()
	return VIDEO_ADAPTER_TYPE_NAMES.get(type, "unknown")


func _on_timeout(timeout_sec: float) -> void:
	if _finished:
		return
	_scenario.fail("情境逾時：run() 沒有在 %.1f 秒內結束" % timeout_sec)
	_finish()


func _abort(message: String) -> void:
	_finished = true
	if _scenario != null and not _scenario.is_inside_tree():
		_scenario.free()
		_scenario = null
	print("[AutoTest] 無法執行：%s" % message)
	get_tree().quit(EXIT_ENVIRONMENT)


func _finish() -> void:
	if _finished:
		return
	_finished = true
	_collect_engine_problems()
	var failures: PackedStringArray = _scenario.get_failures()
	var passed: bool = failures.is_empty()
	_write_result(passed)
	var counts: String = (
		"檢查 %d 項、失敗 %d 項、截圖 %d 張"
		% [_scenario.get_check_count(), failures.size(), _scenario.get_screenshots().size()]
	)
	print("[AutoTest] 結果：%s（%s）" % ["通過" if passed else "失敗", counts])
	get_tree().quit(EXIT_PASSED if passed else EXIT_FAILED)


## 把執行期間引擎回報的錯誤與警告記成失敗。
## 腳本錯誤會讓 run() 在出錯處直接結束，不這樣檢查的話會被當成正常跑完。
func _collect_engine_problems() -> void:
	if _problem_logger == null:
		return
	OS.remove_logger(_problem_logger)
	var problems: PackedStringArray = _problem_logger.get_problems()
	for i: int in mini(problems.size(), MAX_REPORTED_PROBLEMS):
		_scenario.fail("引擎回報 %s" % problems[i])
	if problems.size() > MAX_REPORTED_PROBLEMS:
		_scenario.fail("引擎回報的錯誤與警告共 %d 筆，其餘省略（見 run.log）" % problems.size())


func _write_result(passed: bool) -> void:
	var window_size: Vector2i = get_window().size
	var viewport_size: Vector2i = Vector2i(get_viewport().get_visible_rect().size)
	var result: Dictionary = {
		"scenario": _scenario.scenario_name,
		"passed": passed,
		"check_count": _scenario.get_check_count(),
		"failures": _scenario.get_failures(),
		"screenshots": _scenario.get_screenshots(),
		"elapsed_sec": (Time.get_ticks_msec() - _started_msec) / 1000.0,
		"viewport_size": [viewport_size.x, viewport_size.y],
		"window_size": [window_size.x, window_size.y],
		"video_adapter":
		{
			"name": RenderingServer.get_video_adapter_name(),
			"vendor": RenderingServer.get_video_adapter_vendor(),
			"type": _get_video_adapter_type_name(),
		},
		"args": _scenario.args,
	}
	var path: String = _scenario.output_dir.path_join(RESULT_FILE)
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		print("[AutoTest] 無法寫入 %s（%s）" % [path, error_string(FileAccess.get_open_error())])
		return
	file.store_string(JSON.stringify(result, "\t"))
	file.close()


## 攔截引擎的錯誤與警告（push_error、push_warning、腳本錯誤、引擎內部錯誤）。
## _log_error 可能從任何執行緒呼叫，所以用 Mutex 保護；裡面不可再印訊息或回報錯誤。
class ProblemLogger:
	extends Logger

	const TYPE_NAMES: Dictionary[int, String] = {
		ERROR_TYPE_ERROR: "ERROR",
		ERROR_TYPE_WARNING: "WARNING",
		ERROR_TYPE_SCRIPT: "SCRIPT ERROR",
		ERROR_TYPE_SHADER: "SHADER ERROR",
	}

	var _mutex: Mutex = Mutex.new()
	var _problems: PackedStringArray = []

	func _log_error(
		_function: String,
		file: String,
		line: int,
		code: String,
		rationale: String,
		_editor_notify: bool,
		error_type: int,
		_script_backtraces: Array[ScriptBacktrace]
	) -> void:
		var type_name: String = TYPE_NAMES.get(error_type, "ERROR")
		var text: String = code if rationale.is_empty() else rationale
		_mutex.lock()
		_problems.append("%s：%s（%s:%d）" % [type_name, text, file, line])
		_mutex.unlock()

	func get_problems() -> PackedStringArray:
		_mutex.lock()
		var copy: PackedStringArray = _problems.duplicate()
		_mutex.unlock()
		return copy
