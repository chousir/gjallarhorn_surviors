class_name PauseMenu
extends Control
## 暫停選單：Esc（輸入對應 pause）開關。顯示時蓋住整個畫面（半透明黑底擋住滑鼠與按鍵），
## Arena 不推進戰鬥。按鈕：繼續、選項、放棄遠征。
## - 選項：開啟設定選單（SettingsPanel）；關閉時存帳號檔並回到暫停選單。
## - 放棄遠征：先跳確認視窗（ConfirmDialog），按「確定放棄」才放棄；Esc 只關確認視窗。
## 結算畫面顯示後（enabled = false）不再打開。

signal abandon_confirmed

const ACTION_PAUSE: StringName = &"pause"
const PANEL_WIDTH: float = 440.0
const TITLE_FONT_SIZE: int = 52
const BUTTON_FONT_SIZE: int = 30
const DIM_COLOR: Color = Color(0.0, 0.0, 0.0, 0.55)
const ABANDON_COLOR: Color = Color(1.0, 0.5, 0.45)

## false 時 Esc 不打開選單（結算畫面）。
var enabled: bool = true
var title: Label
var resume_button: Button
var options_button: Button
var abandon_button: Button
## 設定選單（選項按鈕打開）。
var settings_panel: SettingsPanel
## 放棄遠征的確認視窗。
var confirm_dialog: ConfirmDialog

var _main_column: VBoxContainer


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
	settings_panel = SettingsPanel.new()
	settings_panel.closed.connect(_on_settings_closed)
	add_child(settings_panel)
	confirm_dialog = ConfirmDialog.new()
	add_child(confirm_dialog)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(ACTION_PAUSE):
		if confirm_dialog.visible:
			confirm_dialog.close()
		elif visible:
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
	settings_panel.open(SaveManager.account()["settings"])


func show_main() -> void:
	confirm_dialog.close()
	settings_panel.visible = false
	_main_column.visible = true


func _on_settings_closed() -> void:
	SaveManager.save_account()
	resume_button.grab_focus()


## 「放棄遠征」：打開確認視窗。
func press_abandon() -> void:
	confirm_dialog.open(
		tr("UI_PAUSE_ABANDON_TITLE"),
		tr("UI_PAUSE_ABANDON_BODY"),
		tr("UI_PAUSE_ABANDON_OK"),
		confirm_abandon
	)


## 確認視窗按下「確定放棄」：關閉選單、發出 abandon_confirmed。
func confirm_abandon() -> void:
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
