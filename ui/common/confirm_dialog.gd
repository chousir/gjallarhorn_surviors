class_name ConfirmDialog
extends Control
## 不可逆操作的確認視窗（SX-04 的重置、寵物進化、放棄遠征）：標題、內文、「取消」與確定按鈕。
## 蓋住父節點整個範圍（半透明黑底擋住滑鼠）；按確定時先關閉再呼叫 open() 給的 on_confirm。
## 同一個視窗可以給不同的操作共用，每次 open() 換掉要做的事。

const WIDTH: float = 860.0
const TITLE_FONT_SIZE: int = 32
const BODY_FONT_SIZE: int = 26
const BUTTON_FONT_SIZE: int = 26
const BUTTON_SIZE: Vector2 = Vector2(240.0, 60.0)

var title_label: Label
var body_label: Label
var cancel_button: Button
var confirm_button: Button

var _on_confirm: Callable = Callable()


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	add_child(TraderPanel._dim())
	var panel: PanelContainer = TraderPanel._center_panel(WIDTH)
	add_child(panel)
	var column: VBoxContainer = TraderPanel._margin_column(panel, 24)
	title_label = TraderPanel._label(column, TITLE_FONT_SIZE)
	title_label.add_theme_color_override("font_color", FrontTheme.GOLD_COLOR)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body_label = TraderPanel._label(column, BODY_FONT_SIZE)
	body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body_label.custom_minimum_size = Vector2(WIDTH - 60.0, 0.0)
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 24)
	column.add_child(buttons)
	cancel_button = TraderPanel._button(buttons, "UI_CONFIRM_CANCEL", BUTTON_FONT_SIZE)
	cancel_button.custom_minimum_size = BUTTON_SIZE
	cancel_button.pressed.connect(close)
	confirm_button = TraderPanel._button(buttons, "", BUTTON_FONT_SIZE)
	confirm_button.custom_minimum_size = BUTTON_SIZE
	confirm_button.pressed.connect(confirm)


## 打開：title、body、ok_text 是已翻譯的文字；can_confirm = false 時確定按鈕停用（例如碎銀不夠）。
func open(
	title: String, body: String, ok_text: String, on_confirm: Callable, can_confirm: bool = true
) -> void:
	title_label.text = title
	body_label.text = body
	confirm_button.text = ok_text
	confirm_button.disabled = not can_confirm
	_on_confirm = on_confirm
	visible = true


## 確定：關閉後執行 open() 給的操作（確定按鈕停用時不做事）。
func confirm() -> void:
	if not visible or confirm_button.disabled:
		return
	var action: Callable = _on_confirm
	close()
	if action.is_valid():
		action.call()


func close() -> void:
	visible = false
	_on_confirm = Callable()
