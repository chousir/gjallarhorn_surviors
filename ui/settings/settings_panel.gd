class_name SettingsPanel
extends Control
## 設定選單基本版（SX-13）：音量（主音量、音樂、音效）、視窗模式與解析度、
## 鏡頭（滾輪縮放開關、旋轉靈敏度倍率、上下反轉；SX-34）、按鍵說明。
## 蓋住整個畫面；改動立即套用並寫進傳入的 settings 字典，按「返回」（或 Esc）時發出 closed，
## 由呼叫端存帳號檔。標題畫面與遠征的暫停選單共用。

signal closed

const ACTION_PAUSE: StringName = &"pause"
const PANEL_WIDTH: float = 760.0
const TITLE_FONT_SIZE: int = 48
const SECTION_FONT_SIZE: int = 30
const ROW_FONT_SIZE: int = 26
const KEYS_FONT_SIZE: int = 22
const LABEL_WIDTH: float = 200.0
const VALUE_WIDTH: float = 90.0
const SLIDER_STEP: float = 0.05
const DIM_COLOR: Color = Color(0.0, 0.0, 0.0, 0.6)
const SECTION_COLOR: Color = Color(0.86, 0.69, 0.32)
const VOLUME_KEYS: PackedStringArray = [
	GameSettings.KEY_MASTER_VOLUME, GameSettings.KEY_MUSIC_VOLUME, GameSettings.KEY_SFX_VOLUME
]

## 音量設定 → 滑桿、顯示百分比的標籤。
var volume_sliders: Dictionary[String, HSlider] = {}
var volume_labels: Dictionary[String, Label] = {}
var window_mode_option: OptionButton
var resolution_option: OptionButton
var wheel_zoom_check: CheckBox
var sensitivity_slider: HSlider
var sensitivity_label: Label
var invert_pitch_check: CheckBox
var back_button: Button

var _settings: Dictionary = {}
var _window_modes: PackedStringArray = []
var _resolutions: PackedStringArray = []
var _can_change_window: bool = false


func _init() -> void:
	theme = FrontTheme.build()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false


func _ready() -> void:
	var config: Dictionary = GameData.get_balance_section("settings")
	_window_modes = PackedStringArray(config.get("window_modes", []))
	_resolutions = PackedStringArray(config.get("resolutions", []))
	var dim: ColorRect = ColorRect.new()
	dim.color = DIM_COLOR
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(PANEL_WIDTH, 0.0)
	center.add_child(panel)
	var margin: MarginContainer = MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 28)
	panel.add_child(margin)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	margin.add_child(column)
	var title: Label = _label(column, "UI_SETTINGS_TITLE", TITLE_FONT_SIZE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_section(column, "UI_SETTINGS_AUDIO")
	for key: String in VOLUME_KEYS:
		_volume_row(column, key)
	_section(column, "UI_SETTINGS_DISPLAY")
	window_mode_option = _option_row(column, "UI_SETTINGS_WINDOW_MODE")
	for mode: String in _window_modes:
		window_mode_option.add_item(tr("UI_SETTINGS_WINDOW_MODE_" + mode.to_upper()))
	window_mode_option.item_selected.connect(_on_window_mode_selected)
	resolution_option = _option_row(column, "UI_SETTINGS_RESOLUTION")
	for resolution: String in _resolutions:
		resolution_option.add_item(resolution.replace("x", " × "))
	resolution_option.item_selected.connect(_on_resolution_selected)
	_section(column, "UI_SETTINGS_CAMERA")
	wheel_zoom_check = _check_row(column, "UI_SETTINGS_CAMERA_WHEEL_ZOOM")
	wheel_zoom_check.toggled.connect(_on_camera_toggled.bind(FollowCamera.SETTING_WHEEL_ZOOM))
	var sensitivity_row: HBoxContainer = _row(column, "UI_SETTINGS_CAMERA_SENSITIVITY")
	sensitivity_slider = HSlider.new()
	sensitivity_slider.min_value = float(config.get("camera_sensitivity_min", 1.0))
	sensitivity_slider.max_value = float(config.get("camera_sensitivity_max", 1.0))
	sensitivity_slider.step = float(config.get("camera_sensitivity_step", SLIDER_STEP))
	sensitivity_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sensitivity_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sensitivity_slider.value_changed.connect(set_camera_sensitivity)
	sensitivity_row.add_child(sensitivity_slider)
	sensitivity_label = Label.new()
	sensitivity_label.custom_minimum_size = Vector2(VALUE_WIDTH, 0.0)
	sensitivity_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	sensitivity_label.add_theme_font_size_override("font_size", ROW_FONT_SIZE)
	sensitivity_row.add_child(sensitivity_label)
	invert_pitch_check = _check_row(column, "UI_SETTINGS_CAMERA_INVERT_PITCH")
	invert_pitch_check.toggled.connect(_on_camera_toggled.bind(FollowCamera.SETTING_INVERT_PITCH))
	_section(column, "UI_SETTINGS_KEYS")
	var keys: Label = _label(column, "UI_SETTINGS_KEYS_TEXT", KEYS_FONT_SIZE)
	keys.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	back_button = Button.new()
	back_button.text = tr("UI_SETTINGS_BACK")
	back_button.add_theme_font_size_override("font_size", SECTION_FONT_SIZE)
	back_button.custom_minimum_size = Vector2(0.0, 60.0)
	back_button.pressed.connect(close)
	column.add_child(back_button)


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(ACTION_PAUSE):
		close()
		get_viewport().set_input_as_handled()


## 顯示並編輯 settings（帳號檔的 settings 字典，直接修改）。
func open(settings: Dictionary) -> void:
	_settings = settings
	_can_change_window = not AutoTest.active and DisplayServer.get_name() != "headless"
	for key: String in VOLUME_KEYS:
		volume_sliders[key].set_value_no_signal(float(settings.get(key, 1.0)))
		_update_volume_label(key)
	window_mode_option.select(
		maxi(0, _window_modes.find(str(settings.get(GameSettings.KEY_WINDOW_MODE, ""))))
	)
	resolution_option.select(
		maxi(0, _resolutions.find(str(settings.get(GameSettings.KEY_RESOLUTION, ""))))
	)
	_update_resolution_enabled()
	wheel_zoom_check.set_pressed_no_signal(
		bool(settings.get(FollowCamera.SETTING_WHEEL_ZOOM, true))
	)
	sensitivity_slider.set_value_no_signal(
		float(settings.get(FollowCamera.SETTING_SENSITIVITY, 1.0))
	)
	_update_sensitivity_label()
	invert_pitch_check.set_pressed_no_signal(
		bool(settings.get(FollowCamera.SETTING_INVERT_PITCH, false))
	)
	visible = true
	back_button.grab_focus()


func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


## 設定一項音量（0～1）並套用；情境也用它。
func set_volume(key: String, value: float) -> void:
	_settings[key] = snappedf(clampf(value, 0.0, 1.0), SLIDER_STEP)
	volume_sliders[key].set_value_no_signal(float(_settings[key]))
	_update_volume_label(key)
	GameSettings.apply_audio(_settings)


## 鏡頭旋轉靈敏度的倍率（夾在滑桿範圍內）；情境也用它。鏡頭在選單關閉時才套用（closed）。
func set_camera_sensitivity(value: float) -> void:
	_settings[FollowCamera.SETTING_SENSITIVITY] = snappedf(
		clampf(value, sensitivity_slider.min_value, sensitivity_slider.max_value),
		sensitivity_slider.step
	)
	sensitivity_slider.set_value_no_signal(float(_settings[FollowCamera.SETTING_SENSITIVITY]))
	_update_sensitivity_label()


## 鏡頭的開關設定（滾輪縮放、上下反轉）；情境也用它。
func set_camera_flag(key: String, on: bool) -> void:
	_settings[key] = on
	if key == FollowCamera.SETTING_WHEEL_ZOOM:
		wheel_zoom_check.set_pressed_no_signal(on)
	elif key == FollowCamera.SETTING_INVERT_PITCH:
		invert_pitch_check.set_pressed_no_signal(on)


func _on_camera_toggled(on: bool, key: String) -> void:
	set_camera_flag(key, on)


func _update_sensitivity_label() -> void:
	sensitivity_label.text = ("×%.1f" % float(_settings.get(FollowCamera.SETTING_SENSITIVITY, 1.0)))


func set_window_mode(index: int) -> void:
	window_mode_option.select(index)
	_on_window_mode_selected(index)


func _on_window_mode_selected(index: int) -> void:
	_settings[GameSettings.KEY_WINDOW_MODE] = _window_modes[index]
	_update_resolution_enabled()
	_apply_display()


func _on_resolution_selected(index: int) -> void:
	_settings[GameSettings.KEY_RESOLUTION] = _resolutions[index]
	_apply_display()


func _apply_display() -> void:
	if _can_change_window:
		GameSettings.apply_display(_settings, get_window())


func _update_resolution_enabled() -> void:
	resolution_option.disabled = (
		str(_settings.get(GameSettings.KEY_WINDOW_MODE, "")) == GameSettings.WINDOW_MODE_FULLSCREEN
	)


func _update_volume_label(key: String) -> void:
	volume_labels[key].text = "%d%%" % roundi(float(_settings.get(key, 1.0)) * 100.0)


func _on_volume_changed(value: float, key: String) -> void:
	set_volume(key, value)


func _volume_row(parent: Control, key: String) -> void:
	var row: HBoxContainer = _row(parent, "UI_SETTINGS_" + key.to_upper())
	var slider: HSlider = HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = SLIDER_STEP
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value_changed.connect(_on_volume_changed.bind(key))
	row.add_child(slider)
	var value: Label = Label.new()
	value.custom_minimum_size = Vector2(VALUE_WIDTH, 0.0)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value.add_theme_font_size_override("font_size", ROW_FONT_SIZE)
	row.add_child(value)
	volume_sliders[key] = slider
	volume_labels[key] = value


func _check_row(parent: Control, key: String) -> CheckBox:
	var row: HBoxContainer = _row(parent, key)
	var check: CheckBox = CheckBox.new()
	check.add_theme_font_size_override("font_size", ROW_FONT_SIZE)
	row.add_child(check)
	return check


func _option_row(parent: Control, key: String) -> OptionButton:
	var row: HBoxContainer = _row(parent, key)
	var option: OptionButton = OptionButton.new()
	option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	option.add_theme_font_size_override("font_size", ROW_FONT_SIZE)
	row.add_child(option)
	return option


func _row(parent: Control, key: String) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	parent.add_child(row)
	var label: Label = _label(row, key, ROW_FONT_SIZE)
	label.custom_minimum_size = Vector2(LABEL_WIDTH, 0.0)
	return row


func _section(parent: Control, key: String) -> void:
	var label: Label = _label(parent, key, SECTION_FONT_SIZE)
	label.add_theme_color_override("font_color", SECTION_COLOR)


static func _label(parent: Control, key: String, font_size: int) -> Label:
	var label: Label = Label.new()
	label.text = key
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label
