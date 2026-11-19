class_name HubDialog
extends Control
## 主城的功能視窗（WP4.3）：NPC 的「即將開放」視窗、角色面板的佔位、統領的暫時出發視窗。
## 蓋住整個畫面（半透明黑底擋住滑鼠），中央一個面板：標題、內文、按鈕列（主要按鈕可有可無 + 關閉）。
## 開啟時焦點在關閉按鈕上；Esc 由 Hub 轉交 close()。

signal primary_pressed

const PANEL_WIDTH: float = 760.0
const TITLE_FONT_SIZE: int = 40
const BODY_FONT_SIZE: int = 26
const BUTTON_FONT_SIZE: int = 28
const DIM_COLOR: Color = Color(0.0, 0.0, 0.0, 0.5)

var title_label: Label
var body_label: Label
## 主要按鈕（例如統領的「出發」）；沒有時隱藏。
var primary_button: Button
var close_button: Button
## 目前開著的是哪一位 NPC（角色面板的佔位是空字串）。
var npc_id: String = ""
## 最近一次打開的 NPC（按下主要按鈕、視窗關閉後仍保留）。
var last_npc_id: String = ""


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
	column.add_theme_constant_override("separation", 28)
	margin.add_child(column)
	title_label = Label.new()
	title_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.add_theme_font_size_override("font_size", TITLE_FONT_SIZE)
	title_label.add_theme_color_override("font_color", FrontTheme.GOLD_COLOR)
	column.add_child(title_label)
	body_label = Label.new()
	body_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body_label.add_theme_font_size_override("font_size", BODY_FONT_SIZE)
	column.add_child(body_label)
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	column.add_child(row)
	primary_button = _button(row, _on_primary)
	close_button = _button(row, close)
	close_button.text = tr("UI_HUB_CLOSE")


## 打開視窗。primary_text 空字串 = 沒有主要按鈕。
func open(for_npc: String, title: String, body: String, primary_text: String = "") -> void:
	npc_id = for_npc
	last_npc_id = for_npc
	title_label.text = title
	body_label.text = body
	primary_button.visible = not primary_text.is_empty()
	primary_button.text = primary_text
	visible = true
	close_button.grab_focus()


func close() -> void:
	visible = false
	npc_id = ""


func _on_primary() -> void:
	close()
	primary_pressed.emit()


static func _button(parent: Control, handler: Callable) -> Button:
	var button: Button = Button.new()
	button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	button.custom_minimum_size = Vector2(220.0, 64.0)
	button.add_theme_font_size_override("font_size", BUTTON_FONT_SIZE)
	button.pressed.connect(handler)
	parent.add_child(button)
	return button
