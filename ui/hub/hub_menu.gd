class_name HubMenu
extends Control
## 主城的選項選單（WP4.3；SV-01 的 Esc）：繼續、設定、回到標題畫面、離開遊戲。
## 開關由 Hub 處理（Esc）；設定選單（SettingsPanel）開著時它自己吃掉 Esc，關閉時存帳號檔。

signal title_requested
signal quit_requested

const PANEL_WIDTH: float = 440.0
const TITLE_FONT_SIZE: int = 44
const BUTTON_FONT_SIZE: int = 30
const DIM_COLOR: Color = Color(0.0, 0.0, 0.0, 0.55)

var resume_button: Button
var settings_button: Button
var title_button: Button
var quit_button: Button
var settings_panel: SettingsPanel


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
	# 不透明：主題的面板底色有一點透明，3D 名牌（不做深度測試）會透出來。
	panel.add_theme_stylebox_override("panel", FrontTheme.panel_box(true))
	add_child(panel)
	var margin: MarginContainer = MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 36)
	panel.add_child(margin)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 16)
	margin.add_child(column)
	var title: Label = Label.new()
	title.text = "UI_HUB_OPTIONS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", TITLE_FONT_SIZE)
	column.add_child(title)
	resume_button = _button(column, "UI_HUB_MENU_RESUME", close)
	settings_button = _button(column, "UI_HUB_MENU_SETTINGS", open_settings)
	title_button = _button(column, "UI_HUB_MENU_TITLE", title_requested.emit)
	quit_button = _button(column, "UI_HUB_MENU_QUIT", quit_requested.emit)
	settings_panel = SettingsPanel.new()
	settings_panel.closed.connect(_on_settings_closed)
	add_child(settings_panel)


func open() -> void:
	visible = true
	settings_panel.visible = false
	resume_button.grab_focus()


func close() -> void:
	visible = false


func open_settings() -> void:
	settings_panel.open(SaveManager.account()["settings"])


func _on_settings_closed() -> void:
	SaveManager.save_account()
	resume_button.grab_focus()


static func _button(parent: Control, key: String, handler: Callable) -> Button:
	var button: Button = Button.new()
	button.text = key
	button.custom_minimum_size = Vector2(0.0, 64.0)
	button.add_theme_font_size_override("font_size", BUTTON_FONT_SIZE)
	button.pressed.connect(handler)
	parent.add_child(button)
	return button
