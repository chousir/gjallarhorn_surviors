class_name PauseMenu
extends Control
## 暫停選單（WP3.6）：Esc（輸入對應 pause）開關。顯示時蓋住整個畫面（半透明黑底擋住滑鼠與按鍵），
## Arena 不推進戰鬥。按鈕：繼續、選項、放棄遠征。
## - 選項：設定選單在階段 4 才有（音量、視窗模式），現在只顯示說明與「返回」。
## - 放棄遠征：第一次按下時按鈕變成「確定放棄？」，再按一次才放棄（避免誤按）；重新打開選單時恢復。
## 結算畫面顯示後（enabled = false）不再打開。

signal abandon_confirmed

const ACTION_PAUSE: StringName = &"pause"
const PANEL_WIDTH: float = 440.0
const TITLE_FONT_SIZE: int = 52
const BUTTON_FONT_SIZE: int = 30
const NOTE_FONT_SIZE: int = 22
const DIM_COLOR: Color = Color(0.0, 0.0, 0.0, 0.55)
const ABANDON_COLOR: Color = Color(1.0, 0.5, 0.45)

## false 時 Esc 不打開選單（結算畫面）。
var enabled: bool = true
var title: Label
var resume_button: Button
var options_button: Button
var abandon_button: Button
var options_note: Label
var back_button: Button
## 放棄遠征已按過一次、等待確認。
var confirming: bool = false

var _main_column: VBoxContainer
var _options_column: VBoxContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var dim: ColorRect = ColorRect.new()
	dim.color = DIM_COLOR
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var panel: PanelContainer = PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.custom_minimum_size = Vector2(PANEL_WIDTH, 0.0)
	add_child(panel)
	var margin: MarginContainer = MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 36)
	panel.add_child(margin)
	var outer: VBoxContainer = VBoxContainer.new()
	outer.add_theme_constant_override("separation", 24)
	margin.add_child(outer)
	title = Label.new()
	title.text = tr("UI_PAUSE_TITLE")
	title.add_theme_font_size_override("font_size", TITLE_FONT_SIZE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	outer.add_child(title)
	_main_column = _column(outer)
	resume_button = _button(_main_column, "UI_PAUSE_RESUME", close)
	options_button = _button(_main_column, "UI_PAUSE_OPTIONS", show_options)
	abandon_button = _button(_main_column, "UI_PAUSE_ABANDON", press_abandon)
	abandon_button.add_theme_color_override("font_color", ABANDON_COLOR)
	_options_column = _column(outer)
	options_note = Label.new()
	options_note.text = tr("UI_PAUSE_OPTIONS_NOTE")
	options_note.add_theme_font_size_override("font_size", NOTE_FONT_SIZE)
	options_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	options_note.custom_minimum_size = Vector2(PANEL_WIDTH - 72.0, 0.0)
	_options_column.add_child(options_note)
	back_button = _button(_options_column, "UI_PAUSE_BACK", show_main)
	_options_column.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(ACTION_PAUSE):
		if visible:
			close()
		elif enabled:
			open()
		get_viewport().set_input_as_handled()
		return
	# 選單開著時吞掉其他按鍵（升級畫面的 1／2／3 等不會穿過去）。
	if visible and event is InputEventKey:
		get_viewport().set_input_as_handled()


func open() -> void:
	if not enabled:
		return
	visible = true
	show_main()
	resume_button.grab_focus()


func close() -> void:
	visible = false


func show_options() -> void:
	_main_column.visible = false
	_options_column.visible = true
	back_button.grab_focus()


func show_main() -> void:
	confirming = false
	abandon_button.text = tr("UI_PAUSE_ABANDON")
	_options_column.visible = false
	_main_column.visible = true


## 第一次按：要求確認；第二次按：放棄遠征（關閉選單、發出 abandon_confirmed）。
func press_abandon() -> void:
	if not confirming:
		confirming = true
		abandon_button.text = tr("UI_PAUSE_ABANDON_CONFIRM")
		return
	confirming = false
	close()
	abandon_confirmed.emit()


static func _column(parent: Control) -> VBoxContainer:
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 16)
	parent.add_child(column)
	return column


func _button(parent: Control, key: String, handler: Callable) -> Button:
	var button: Button = Button.new()
	button.text = tr(key)
	button.add_theme_font_size_override("font_size", BUTTON_FONT_SIZE)
	button.custom_minimum_size = Vector2(0.0, 64.0)
	button.pressed.connect(handler)
	parent.add_child(button)
	return button
