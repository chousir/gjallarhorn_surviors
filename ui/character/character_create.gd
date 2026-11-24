class_name CharacterCreate
extends Control
## 創角畫面（S1.2-01～05）：名稱、職業（含說明與推薦配點）、性別、髮型（該性別 4 種，灰盒幾何體）、
## 髮色、服裝色，以及 48 點素質分配。
## 加點按鈕即時顯示「本次消耗點數」（S1.2-03），剩餘點數不足或到上限時停用；可以退回 1 點、重置、套用推薦配點。
## 按「建立角色」發出 create_confirmed(profile)，由 FrontEnd 寫存檔；這裡不碰存檔。

signal create_confirmed(profile: Dictionary)
signal cancelled

const BACKGROUND_COLOR: Color = Color(0.09, 0.09, 0.11)
const TITLE_COLOR: Color = Color(0.86, 0.69, 0.32)
const SECTION_COLOR: Color = Color(0.86, 0.69, 0.32)
const NOTE_COLOR: Color = Color(0.7, 0.72, 0.76)
const ERROR_COLOR: Color = Color(1.0, 0.5, 0.45)
const SWATCH_BORDER: Color = Color(1.0, 0.85, 0.4)
const TITLE_FONT_SIZE: int = 40
const SECTION_FONT_SIZE: int = 28
const TEXT_FONT_SIZE: int = 24
const NOTE_FONT_SIZE: int = 20
const ATTRIBUTE_FONT_SIZE: int = 28
const LEFT_WIDTH: float = 600.0
const RIGHT_WIDTH: float = 660.0
const SWATCH_SIZE: Vector2 = Vector2(50.0, 50.0)
const CHOICE_HEIGHT: float = 46.0
const ATTRIBUTE_NAME_WIDTH: float = 80.0
const ATTRIBUTE_VALUE_WIDTH: float = 60.0
const MINUS_SIZE: Vector2 = Vector2(56.0, 52.0)
const PLUS_SIZE: Vector2 = Vector2(190.0, 52.0)
const BOTTOM_BUTTON_SIZE: Vector2 = Vector2(280.0, 64.0)

## 職業、性別、髮型的選項按鈕（索引 = 選項索引）。
var class_buttons: Array[Button] = []
var gender_buttons: Array[Button] = []
var hair_buttons: Array[Button] = []
var hair_color_buttons: Array[Button] = []
var outfit_color_buttons: Array[Button] = []
var name_edit: LineEdit
var name_error_label: Label
var class_description_label: Label
var class_tip_label: Label
var preview: AvatarPreview
var points_label: Label
## 素質 → 數值標籤、加點按鈕（顯示本次消耗）、退回按鈕。
var attribute_value_labels: Dictionary[String, Label] = {}
var plus_buttons: Dictionary[String, Button] = {}
var minus_buttons: Dictionary[String, Button] = {}
var reset_button: Button
var recommend_button: Button
var create_button: Button
var cancel_button: Button
## 目前的選擇。
var allocation: AttributeAllocation
var class_index: int = 0
var gender_index: int = 0
var hair_index: int = 0
var hair_color_index: int = 0
var outfit_color_index: int = 0

var _class_ids: PackedStringArray = []
var _gender_ids: PackedStringArray = []
var _hair_colors: PackedStringArray = []
var _outfit_colors: PackedStringArray = []
var _name_max_length: int = 12
var _hair_row: HBoxContainer


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _ready() -> void:
	allocation = AttributeAllocation.for_creation(GameData.get_balance_section("attributes"))
	for entry: Dictionary in GameData.classes:
		_class_ids.append(str(entry.get("id", "")))
	_gender_ids = CharacterProfile.gender_ids(GameData.appearance)
	_hair_colors = PackedStringArray(GameData.appearance.get("hair_colors", []))
	_outfit_colors = PackedStringArray(GameData.appearance.get("outfit_colors", []))
	_name_max_length = int(GameData.get_balance_section("save").get("name_max_length", 12))
	var background: ColorRect = ColorRect.new()
	background.color = BACKGROUND_COLOR
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 36)
	add_child(margin)
	var outer: VBoxContainer = VBoxContainer.new()
	outer.add_theme_constant_override("separation", 12)
	margin.add_child(outer)
	var title: Label = _label(outer, "UI_CREATE_TITLE", TITLE_FONT_SIZE)
	title.add_theme_color_override("font_color", TITLE_COLOR)
	var columns: HBoxContainer = HBoxContainer.new()
	columns.add_theme_constant_override("separation", 40)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(columns)
	columns.add_child(_build_appearance_column())
	preview = AvatarPreview.new()
	preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_child(preview)
	columns.add_child(_build_attribute_column())
	outer.add_child(_build_bottom_row())
	reset_form()


## 回到預設值（每次從選角畫面進來時呼叫）。
func reset_form() -> void:
	name_edit.text = ""
	allocation.reset()
	gender_index = 0
	hair_index = 0
	hair_color_index = int(GameData.appearance.get("default_hair_color", 0))
	outfit_color_index = int(GameData.appearance.get("default_outfit_color", 0))
	select_class(0)
	select_gender(0)
	_refresh_all()


func select_class(index: int) -> void:
	class_index = clampi(index, 0, _class_ids.size() - 1)
	var class_id: String = _class_ids[class_index]
	class_description_label.text = tr("CLASS_%s_DESC" % class_id.to_upper())
	class_tip_label.text = tr("CLASS_%s_TIP" % class_id.to_upper())
	_refresh_all()


func select_gender(index: int) -> void:
	gender_index = clampi(index, 0, _gender_ids.size() - 1)
	hair_index = 0
	_rebuild_hair_buttons()
	_refresh_all()


func select_hair(index: int) -> void:
	hair_index = index
	_refresh_all()


func select_hair_color(index: int) -> void:
	hair_color_index = index
	_refresh_all()


func select_outfit_color(index: int) -> void:
	outfit_color_index = index
	_refresh_all()


## 加 1 點（加點按鈕）。
func raise_attribute(attribute: String) -> void:
	allocation.raise(attribute)
	_refresh_attributes()


## 退回 1 點。
func lower_attribute(attribute: String) -> void:
	allocation.lower(attribute)
	_refresh_attributes()


func reset_attributes() -> void:
	allocation.reset()
	_refresh_attributes()


## 套用目前職業的推薦配點（data/classes/ 的 default_attributes）。
func apply_recommended() -> void:
	allocation.apply_target(GameData.classes[class_index].get("default_attributes", {}))
	_refresh_attributes()


func current_class_id() -> String:
	return _class_ids[class_index]


## 目前的設定組成的角色資料（交給 SaveRepository.create_character）。
func build_profile() -> Dictionary:
	return CharacterProfile.build(
		name_edit.text,
		current_class_id(),
		_gender_ids[gender_index],
		hair_index,
		_hair_colors[hair_color_index],
		_outfit_colors[outfit_color_index],
		allocation
	)


## 名稱可用時發出 create_confirmed。
func confirm() -> void:
	if CharacterProfile.validate_name(name_edit.text, _name_max_length) != CharacterProfile.NAME_OK:
		_refresh_name()
		return
	create_confirmed.emit(build_profile())


## 顯示建立失敗的原因（例如寫檔失敗）。
func show_error(key: String) -> void:
	name_error_label.text = tr(key)


## 加點按鈕的文字：「+ 消耗 n」；到上限時「已達上限」。
func plus_text(attribute: String) -> String:
	if allocation.is_maxed(attribute):
		return tr("UI_CREATE_ATTR_MAXED")
	return tr("UI_CREATE_ATTR_COST") % allocation.raise_cost(attribute)


func _refresh_all() -> void:
	if preview == null:
		return
	_set_pressed(class_buttons, class_index)
	_set_pressed(gender_buttons, gender_index)
	_set_pressed(hair_buttons, hair_index)
	_set_pressed(hair_color_buttons, hair_color_index)
	_set_pressed(outfit_color_buttons, outfit_color_index)
	(
		preview
		. show_character(
			_gender_ids[gender_index],
			{
				"hair": hair_index,
				"hair_color": _hair_colors[hair_color_index],
				"outfit_color": _outfit_colors[outfit_color_index],
			}
		)
	)
	_refresh_attributes()
	_refresh_name()


func _refresh_attributes() -> void:
	points_label.text = (
		tr("UI_CREATE_POINTS")
		% [
			allocation.remaining,
			AttributeAllocation.creation_points(GameData.get_balance_section("attributes"))
		]
	)
	for attribute: String in plus_buttons:
		attribute_value_labels[attribute].text = str(allocation.values[attribute])
		plus_buttons[attribute].text = plus_text(attribute)
		plus_buttons[attribute].disabled = not allocation.can_raise(attribute)
		minus_buttons[attribute].disabled = not allocation.can_lower(attribute)
	reset_button.disabled = allocation.spent() == 0


func _refresh_name() -> void:
	var problem: String = CharacterProfile.validate_name(name_edit.text, _name_max_length)
	name_error_label.text = tr(problem) if not problem.is_empty() else ""
	if problem == CharacterProfile.NAME_TOO_LONG:
		name_error_label.text = tr(problem) % _name_max_length
	create_button.disabled = not problem.is_empty()


func _on_name_changed(_text: String) -> void:
	_refresh_name()


func _build_appearance_column() -> VBoxContainer:
	var column: VBoxContainer = VBoxContainer.new()
	column.custom_minimum_size = Vector2(LEFT_WIDTH, 0.0)
	column.add_theme_constant_override("separation", 6)
	_section(column, "UI_CREATE_NAME")
	name_edit = LineEdit.new()
	name_edit.max_length = _name_max_length
	name_edit.placeholder_text = tr("UI_CREATE_NAME_PLACEHOLDER")
	name_edit.add_theme_font_size_override("font_size", TEXT_FONT_SIZE)
	name_edit.text_changed.connect(_on_name_changed)
	column.add_child(name_edit)
	name_error_label = _label(column, "", NOTE_FONT_SIZE)
	name_error_label.add_theme_color_override("font_color", ERROR_COLOR)
	_section(column, "UI_CREATE_CLASS")
	var class_row: HBoxContainer = _row(column)
	for i: int in _class_ids.size():
		class_buttons.append(
			_choice(class_row, CharacterSelect.class_name_key(_class_ids[i]), select_class, i)
		)
	class_description_label = _wrapped(column, TEXT_FONT_SIZE)
	class_tip_label = _wrapped(column, NOTE_FONT_SIZE)
	class_tip_label.add_theme_color_override("font_color", NOTE_COLOR)
	_section(column, "UI_CREATE_GENDER")
	var gender_row: HBoxContainer = _row(column)
	for i: int in _gender_ids.size():
		gender_buttons.append(
			_choice(gender_row, "UI_GENDER_" + _gender_ids[i].to_upper(), select_gender, i)
		)
	_section(column, "UI_CREATE_HAIR")
	_hair_row = _row(column)
	_section(column, "UI_CREATE_HAIR_COLOR")
	var hair_color_row: HBoxContainer = _row(column)
	for i: int in _hair_colors.size():
		hair_color_buttons.append(_swatch(hair_color_row, _hair_colors[i], select_hair_color, i))
	_section(column, "UI_CREATE_OUTFIT_COLOR")
	var outfit_row: HBoxContainer = _row(column)
	for i: int in _outfit_colors.size():
		outfit_color_buttons.append(_swatch(outfit_row, _outfit_colors[i], select_outfit_color, i))
	return column


func _rebuild_hair_buttons() -> void:
	for button: Button in hair_buttons:
		button.queue_free()
	hair_buttons.clear()
	var styles: Array[Dictionary] = CharacterProfile.hair_styles(
		GameData.appearance, _gender_ids[gender_index]
	)
	for i: int in styles.size():
		var key: String = "%s_NAME" % str(styles[i].get("id", "")).to_upper()
		hair_buttons.append(_choice(_hair_row, key, select_hair, i))


func _build_attribute_column() -> VBoxContainer:
	var column: VBoxContainer = VBoxContainer.new()
	column.custom_minimum_size = Vector2(RIGHT_WIDTH, 0.0)
	column.add_theme_constant_override("separation", 12)
	_section(column, "UI_CREATE_ATTRIBUTES")
	points_label = _label(column, "", ATTRIBUTE_FONT_SIZE)
	for attribute: StringName in StatIds.ATTRIBUTES:
		_attribute_row(column, str(attribute))
	var row: HBoxContainer = _row(column)
	reset_button = _plain_button(row, "UI_CREATE_RESET", reset_attributes)
	recommend_button = _plain_button(row, "UI_CREATE_RECOMMEND", apply_recommended)
	var note: Label = _wrapped(column, NOTE_FONT_SIZE)
	note.text = "UI_CREATE_ATTR_NOTE"
	note.add_theme_color_override("font_color", NOTE_COLOR)
	return column


func _attribute_row(parent: Control, attribute: String) -> void:
	var block: VBoxContainer = VBoxContainer.new()
	block.add_theme_constant_override("separation", 0)
	parent.add_child(block)
	var row: HBoxContainer = _row(block)
	var name_label: Label = _label(row, "ITEM_STAT_" + attribute.to_upper(), ATTRIBUTE_FONT_SIZE)
	name_label.custom_minimum_size = Vector2(ATTRIBUTE_NAME_WIDTH, 0.0)
	var value: Label = _label(row, "", ATTRIBUTE_FONT_SIZE)
	value.custom_minimum_size = Vector2(ATTRIBUTE_VALUE_WIDTH, 0.0)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var minus: Button = _plain_button(row, "−", lower_attribute.bind(attribute))
	minus.custom_minimum_size = MINUS_SIZE
	var plus: Button = _plain_button(row, "", raise_attribute.bind(attribute))
	plus.custom_minimum_size = PLUS_SIZE
	var effect: Label = _label(row, "UI_ATTR_%s_EFFECT" % attribute.to_upper(), NOTE_FONT_SIZE)
	effect.add_theme_color_override("font_color", NOTE_COLOR)
	effect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	attribute_value_labels[attribute] = value
	plus_buttons[attribute] = plus
	minus_buttons[attribute] = minus


func _build_bottom_row() -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	cancel_button = _plain_button(row, "UI_CREATE_CANCEL", cancelled.emit)
	cancel_button.custom_minimum_size = BOTTOM_BUTTON_SIZE
	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	create_button = _plain_button(row, "UI_CREATE_CONFIRM", confirm)
	create_button.custom_minimum_size = BOTTOM_BUTTON_SIZE
	return row


static func _set_pressed(buttons: Array[Button], index: int) -> void:
	for i: int in buttons.size():
		buttons[i].set_pressed_no_signal(i == index)


func _choice(parent: Control, key: String, handler: Callable, index: int) -> Button:
	var button: Button = _plain_button(parent, key, handler.bind(index))
	button.toggle_mode = true
	button.custom_minimum_size = Vector2(0.0, CHOICE_HEIGHT)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return button


## 顏色色塊：選中時加金色外框。
func _swatch(parent: Control, hex: String, handler: Callable, index: int) -> Button:
	var button: Button = Button.new()
	button.toggle_mode = true
	button.custom_minimum_size = SWATCH_SIZE
	var color: Color = GreyboxAvatar.parse_color(hex, Color.GRAY)
	button.add_theme_stylebox_override("normal", _swatch_style(color, 0))
	button.add_theme_stylebox_override("hover", _swatch_style(color.lightened(0.15), 0))
	button.add_theme_stylebox_override("pressed", _swatch_style(color, 4))
	button.add_theme_stylebox_override("hover_pressed", _swatch_style(color, 4))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	button.pressed.connect(handler.bind(index))
	parent.add_child(button)
	return button


static func _swatch_style(color: Color, border: int) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(6)
	style.set_border_width_all(border)
	style.border_color = SWATCH_BORDER
	return style


func _plain_button(parent: Control, key: String, handler: Callable) -> Button:
	var button: Button = Button.new()
	button.text = key
	button.add_theme_font_size_override("font_size", TEXT_FONT_SIZE)
	button.pressed.connect(handler)
	parent.add_child(button)
	return button


static func _row(parent: Control) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)
	return row


static func _section(parent: Control, key: String) -> void:
	var label: Label = _label(parent, key, SECTION_FONT_SIZE)
	label.add_theme_color_override("font_color", SECTION_COLOR)


static func _wrapped(parent: Control, font_size: int) -> Label:
	var label: Label = _label(parent, "", font_size)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


static func _label(parent: Control, key: String, font_size: int) -> Label:
	var label: Label = Label.new()
	label.text = key
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label
