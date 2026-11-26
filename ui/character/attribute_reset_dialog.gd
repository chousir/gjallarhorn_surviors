class_name AttributeResetDialog
extends Control
## 狀態頁「重置素質」的確認視窗：列出返還的素質點與花費的碎銀，「取消」或「確定重置」。
## 蓋住整個角色面板（半透明黑底擋住滑鼠）；確定時發 confirmed，由角色面板做重置與存檔。

signal confirmed

const WIDTH: float = 860.0
const TITLE_FONT_SIZE: int = 32
const BODY_FONT_SIZE: int = 26
const BUTTON_FONT_SIZE: int = 26
const BUTTON_SIZE: Vector2 = Vector2(240.0, 60.0)

var body_label: Label
var cancel_button: Button
var confirm_button: Button


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	add_child(TraderPanel._dim())
	var panel: PanelContainer = TraderPanel._center_panel(WIDTH)
	add_child(panel)
	var column: VBoxContainer = TraderPanel._margin_column(panel, 24)
	var title: Label = TraderPanel._label(column, TITLE_FONT_SIZE)
	title.text = tr("UI_ATTR_RESET_TITLE")
	title.add_theme_color_override("font_color", FrontTheme.GOLD_COLOR)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body_label = TraderPanel._label(column, BODY_FONT_SIZE)
	body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body_label.custom_minimum_size = Vector2(WIDTH - 60.0, 0.0)
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 24)
	column.add_child(buttons)
	cancel_button = TraderPanel._button(buttons, "UI_ATTR_RESET_CANCEL", BUTTON_FONT_SIZE)
	cancel_button.custom_minimum_size = BUTTON_SIZE
	cancel_button.pressed.connect(close)
	confirm_button = TraderPanel._button(buttons, "UI_ATTR_RESET_OK", BUTTON_FONT_SIZE)
	confirm_button.custom_minimum_size = BUTTON_SIZE
	confirm_button.pressed.connect(confirmed.emit)


## 打開：initial 是重置後的素質值，refund 是返還的素質點，cost／silver 是花費與持有的碎銀。
func open(initial: int, refund: int, cost: int, silver: int) -> void:
	body_label.text = tr("UI_ATTR_RESET_BODY") % [initial, refund, cost, silver]
	visible = true


func close() -> void:
	visible = false
