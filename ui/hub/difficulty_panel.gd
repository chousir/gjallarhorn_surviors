class_name DifficultyPanel
extends Control
## 難度調整（WP4.4；S1.8-02～03）：五項滑桿，每一列顯示名稱、目前倍率（×1.20）、滑桿、
## 這一項的戰利品加成（+4% 戰利品），下方是合計的戰利品加成，按鈕「重設」「確定」。
## 參考展示圖 art_source/mockups/15_difficulty.jpg 的版面。蓋在選圖介面上（半透明黑底擋住滑鼠）。
## 拖動滑桿時 settings 立即改變、文字即時更新；「確定」只是關閉並發訊號（Esc 由 Hub 轉交 close()，
## 同樣保留目前的設定）。

signal confirmed

const PANEL_WIDTH: float = 820.0
const TITLE_FONT_SIZE: int = 40
const ROW_FONT_SIZE: int = 26
const TOTAL_FONT_SIZE: int = 30
const VALUE_WIDTH: float = 110.0
const BONUS_WIDTH: float = 190.0
const SLIDER_WIDTH: float = 380.0
const DIM_COLOR: Color = Color(0.0, 0.0, 0.0, 0.55)
const BONUS_ON_COLOR: Color = Color(1.0, 0.82, 0.38)
const BONUS_OFF_COLOR: Color = Color(0.6, 0.6, 0.64)

## 目前編輯的設定（由選圖介面傳入，直接修改）。
var settings: DifficultySettings
## 滑桿 ID → 元件。
var sliders: Dictionary[String, HSlider] = {}
var value_labels: Dictionary[String, Label] = {}
var bonus_labels: Dictionary[String, Label] = {}
var total_label: Label
var reset_button: Button
var confirm_button: Button

## 正在把 settings 寫回滑桿時不要反過來觸發 value_changed。
var _syncing: bool = false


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
	panel.add_theme_stylebox_override("panel", FrontTheme.panel_box(true))
	add_child(panel)
	var margin: MarginContainer = MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 36)
	panel.add_child(margin)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 22)
	margin.add_child(column)
	var title: Label = Label.new()
	title.text = tr("UI_EXPEDITION_DIFFICULTY")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", TITLE_FONT_SIZE)
	title.add_theme_color_override("font_color", FrontTheme.GOLD_COLOR)
	column.add_child(title)
	var step: float = float(GameData.get_balance_section("expedition").get("slider_step", 0.1))
	for key: String in DifficultySettings.KEYS:
		_build_row(column, key, step)
	total_label = Label.new()
	total_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	total_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	total_label.add_theme_font_size_override("font_size", TOTAL_FONT_SIZE)
	total_label.add_theme_color_override("font_color", BONUS_ON_COLOR)
	column.add_child(total_label)
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 32)
	column.add_child(row)
	reset_button = _button(row, "UI_EXPEDITION_RESET", reset)
	confirm_button = _button(row, "UI_EXPEDITION_CONFIRM", _on_confirm)


## 打開並以 target 的目前位置顯示。
func open(target: DifficultySettings) -> void:
	settings = target
	refresh()
	visible = true
	confirm_button.grab_focus()


func close() -> void:
	visible = false


## 全部滑桿回到預設難度。
func reset() -> void:
	settings.reset()
	refresh()


## 把 settings 寫回滑桿與文字。
func refresh() -> void:
	_syncing = true
	for key: String in DifficultySettings.KEYS:
		sliders[key].value = settings.positions[key]
	_syncing = false
	_update_texts()


## 「×1.20」：倍率取到小數點後兩位（去掉多餘的 0，至少一位）。
static func format_multiplier(value: float) -> String:
	var text: String = "%.2f" % value
	if text.ends_with("0"):
		text = text.substr(0, text.length() - 1)
	return "×" + text


## 戰利品加成（0～1）→ 百分比整數。
static func bonus_percent(bonus: float) -> int:
	return roundi(bonus * 100.0)


func _build_row(parent: Control, key: String, step: float) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	parent.add_child(row)
	var name_label: Label = Label.new()
	name_label.text = tr("UI_DIFFICULTY_%s" % key.to_upper())
	name_label.add_theme_font_size_override("font_size", ROW_FONT_SIZE)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)
	var value_label: Label = _fixed_label(row, VALUE_WIDTH)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_labels[key] = value_label
	var slider: HSlider = HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = step
	slider.tick_count = roundi(1.0 / step) + 1 if step > 0.0 else 0
	slider.ticks_on_borders = true
	slider.custom_minimum_size = Vector2(SLIDER_WIDTH, 36.0)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value_changed.connect(_on_slider.bind(key))
	row.add_child(slider)
	sliders[key] = slider
	var bonus_label: Label = _fixed_label(row, BONUS_WIDTH)
	bonus_labels[key] = bonus_label


func _on_slider(value: float, key: String) -> void:
	if _syncing or settings == null:
		return
	settings.set_position(key, value)
	_update_texts()


func _update_texts() -> void:
	for key: String in DifficultySettings.KEYS:
		value_labels[key].text = format_multiplier(settings.multiplier(key))
		var bonus: int = bonus_percent(settings.slider_loot_bonus(key))
		bonus_labels[key].text = tr("UI_EXPEDITION_SLIDER_LOOT") % bonus
		bonus_labels[key].add_theme_color_override(
			"font_color", BONUS_ON_COLOR if bonus > 0 else BONUS_OFF_COLOR
		)
	total_label.text = tr("UI_EXPEDITION_LOOT_TOTAL") % bonus_percent(settings.loot_bonus())


func _on_confirm() -> void:
	close()
	confirmed.emit()


static func _fixed_label(parent: Control, width: float) -> Label:
	var label: Label = Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.custom_minimum_size = Vector2(width, 0.0)
	label.add_theme_font_size_override("font_size", ROW_FONT_SIZE)
	parent.add_child(label)
	return label


func _button(parent: Control, key: String, handler: Callable) -> Button:
	var button: Button = Button.new()
	button.text = tr(key)
	button.custom_minimum_size = Vector2(220.0, 60.0)
	button.add_theme_font_size_override("font_size", 28)
	button.pressed.connect(handler)
	parent.add_child(button)
	return button
