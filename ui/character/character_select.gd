class_name CharacterSelect
extends Control
## 選角畫面（WP4.2；SX-01）：最多 10 格，每格顯示名稱、職業、Base／Job 等級；右側是選中角色的預覽與資料。
## 點空格或「建立角色」→ create_requested；「進入」→ enter_requested；
## 「刪除」先跳出確認視窗（顯示角色名），按「確定刪除」才發出 delete_confirmed（二次確認）。
## 資料的讀寫由 FrontEnd 處理，這裡只顯示與發訊號。

signal create_requested
signal enter_requested(data: Dictionary)
signal delete_confirmed(character_id: String)
signal back_requested

const BACKGROUND_COLOR: Color = Color(0.09, 0.09, 0.11)
const TITLE_COLOR: Color = Color(0.86, 0.69, 0.32)
const EMPTY_COLOR: Color = Color(0.55, 0.56, 0.6)
const DANGER_COLOR: Color = Color(1.0, 0.5, 0.45)
const DIM_COLOR: Color = Color(0.0, 0.0, 0.0, 0.6)
const TITLE_FONT_SIZE: int = 48
const SLOT_FONT_SIZE: int = 26
const INFO_FONT_SIZE: int = 30
const BUTTON_FONT_SIZE: int = 30
const SLOT_SIZE: Vector2 = Vector2(760.0, 76.0)
const PREVIEW_SIZE: Vector2 = Vector2(560.0, 560.0)
const BUTTON_SIZE: Vector2 = Vector2(260.0, 64.0)

## 每一格的按鈕（固定 max_slots 個）。
var slot_buttons: Array[Button] = []
var preview: AvatarPreview
var name_label: Label
var detail_label: Label
var enter_button: Button
var delete_button: Button
var create_button: Button
var back_button: Button
## 刪除確認視窗與它的按鈕。
var confirm_panel: Control
var confirm_label: Label
var confirm_delete_button: Button
var confirm_cancel_button: Button
## 目前顯示的角色（依格子順序）。
var characters: Array[Dictionary] = []
## 選中的格子；-1 = 沒有。
var selected: int = -1

var _slot_list: VBoxContainer
var _slot_group: ButtonGroup = ButtonGroup.new()


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _ready() -> void:
	var background: ColorRect = ColorRect.new()
	background.color = BACKGROUND_COLOR
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 56)
	add_child(margin)
	var outer: VBoxContainer = VBoxContainer.new()
	outer.add_theme_constant_override("separation", 24)
	margin.add_child(outer)
	var title: Label = Label.new()
	title.text = "UI_SELECT_TITLE"
	title.add_theme_font_size_override("font_size", TITLE_FONT_SIZE)
	title.add_theme_color_override("font_color", TITLE_COLOR)
	outer.add_child(title)
	var columns: HBoxContainer = HBoxContainer.new()
	columns.add_theme_constant_override("separation", 64)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(columns)
	_slot_list = VBoxContainer.new()
	_slot_list.add_theme_constant_override("separation", 8)
	columns.add_child(_slot_list)
	columns.add_child(_build_detail_column())
	_build_confirm_panel()


## 重新顯示角色清單。select_id 是要預設選中的角色（上次的角色）；找不到時選第一個。
func refresh(list: Array[Dictionary], max_slots: int, select_id: String) -> void:
	characters = list
	_ensure_slots(max_slots)
	var select_index: int = 0 if not list.is_empty() else -1
	for i: int in slot_buttons.size():
		var button: Button = slot_buttons[i]
		if i < list.size():
			button.text = slot_text(list[i])
			button.remove_theme_color_override("font_color")
			if str(list[i].get("id", "")) == select_id:
				select_index = i
		else:
			button.text = tr("UI_SELECT_EMPTY_SLOT")
			button.add_theme_color_override("font_color", EMPTY_COLOR)
	create_button.disabled = list.size() >= max_slots
	confirm_panel.visible = false
	select_slot(select_index)


## 一格的文字：名稱、職業、Base／Job 等級。
static func slot_text(data: Dictionary) -> String:
	return (
		TranslationServer.translate("UI_SELECT_SLOT")
		% [
			str(data.get("name", "")),
			TranslationServer.translate(class_name_key(str(data.get("class_id", "")))),
			int(data.get("base_level", 1)),
			int(data.get("job_level", 0)),
		]
	)


## 職業名稱的翻譯 ID（CLASS_<ID 大寫>_NAME）。
static func class_name_key(class_id: String) -> String:
	return "CLASS_%s_NAME" % class_id.to_upper()


## 選中一格：有角色時顯示預覽與資料；空格或 -1 時清空右側。
func select_slot(index: int) -> void:
	selected = index if index >= 0 and index < characters.size() else -1
	for i: int in slot_buttons.size():
		slot_buttons[i].set_pressed_no_signal(i == selected)
	var has_character: bool = selected >= 0
	enter_button.disabled = not has_character
	delete_button.disabled = not has_character
	preview.visible = has_character
	if not has_character:
		name_label.text = tr("UI_SELECT_NONE")
		detail_label.text = ""
		return
	var data: Dictionary = characters[selected]
	name_label.text = str(data.get("name", ""))
	detail_label.text = (
		tr("UI_SELECT_DETAIL")
		% [
			tr(class_name_key(str(data.get("class_id", "")))),
			tr("UI_GENDER_" + str(data.get("gender", "")).to_upper()),
			int(data.get("base_level", 1)),
			int(data.get("job_level", 0)),
		]
	)
	preview.show_character(str(data.get("gender", "")), data.get("appearance", {}))


## 目前選中的角色；沒有時回傳空字典。
func selected_character() -> Dictionary:
	return characters[selected] if selected >= 0 else {}


## 刪除的第一步：顯示確認視窗。
func request_delete() -> void:
	if selected < 0:
		return
	confirm_label.text = tr("UI_SELECT_DELETE_CONFIRM") % str(characters[selected].get("name", ""))
	confirm_panel.visible = true
	confirm_cancel_button.grab_focus()


func confirm_delete() -> void:
	confirm_panel.visible = false
	if selected >= 0:
		delete_confirmed.emit(str(characters[selected].get("id", "")))


func cancel_delete() -> void:
	confirm_panel.visible = false


func _press_enter() -> void:
	if selected >= 0:
		enter_requested.emit(characters[selected])


func _on_slot_pressed(index: int) -> void:
	if index >= characters.size():
		select_slot(selected)
		create_requested.emit()
		return
	select_slot(index)


func _ensure_slots(count: int) -> void:
	while slot_buttons.size() < count:
		var button: Button = Button.new()
		button.toggle_mode = true
		button.button_group = _slot_group
		button.custom_minimum_size = SLOT_SIZE
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		button.add_theme_font_size_override("font_size", SLOT_FONT_SIZE)
		button.pressed.connect(_on_slot_pressed.bind(slot_buttons.size()))
		_slot_list.add_child(button)
		slot_buttons.append(button)


func _build_detail_column() -> VBoxContainer:
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 16)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview = AvatarPreview.new()
	preview.custom_minimum_size = PREVIEW_SIZE
	preview.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(preview)
	name_label = _label(column, INFO_FONT_SIZE + 8)
	name_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	detail_label = _label(column, INFO_FONT_SIZE)
	var spacer: Control = Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(spacer)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(row)
	enter_button = _button(row, "UI_SELECT_ENTER", _press_enter)
	delete_button = _button(row, "UI_SELECT_DELETE", request_delete)
	delete_button.add_theme_color_override("font_color", DANGER_COLOR)
	var row2: HBoxContainer = HBoxContainer.new()
	row2.add_theme_constant_override("separation", 20)
	row2.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(row2)
	create_button = _button(row2, "UI_SELECT_CREATE", create_requested.emit)
	back_button = _button(row2, "UI_SELECT_BACK", back_requested.emit)
	return column


func _build_confirm_panel() -> void:
	confirm_panel = Control.new()
	confirm_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	confirm_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	confirm_panel.visible = false
	add_child(confirm_panel)
	var dim: ColorRect = ColorRect.new()
	dim.color = DIM_COLOR
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	confirm_panel.add_child(dim)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	confirm_panel.add_child(center)
	var panel: PanelContainer = PanelContainer.new()
	center.add_child(panel)
	var margin: MarginContainer = MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 40)
	panel.add_child(margin)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 28)
	margin.add_child(column)
	confirm_label = _label(column, INFO_FONT_SIZE)
	confirm_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	confirm_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(row)
	confirm_delete_button = _button(row, "UI_SELECT_DELETE_YES", confirm_delete)
	confirm_delete_button.add_theme_color_override("font_color", DANGER_COLOR)
	confirm_cancel_button = _button(row, "UI_SELECT_DELETE_NO", cancel_delete)


static func _label(parent: Control, font_size: int) -> Label:
	var label: Label = Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(label)
	return label


static func _button(parent: Control, key: String, handler: Callable) -> Button:
	var button: Button = Button.new()
	button.text = key
	button.custom_minimum_size = BUTTON_SIZE
	button.add_theme_font_size_override("font_size", BUTTON_FONT_SIZE)
	button.pressed.connect(handler)
	parent.add_child(button)
	return button
