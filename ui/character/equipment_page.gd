class_name EquipmentPage
extends HBoxContainer
## 角色面板的「裝備」頁（WP5.3；SV-13）：
## - 左欄：8 個裝備欄（武器、頭部、護甲、盾牌、下衣、鞋子、飾品 1、飾品 2），每欄顯示裝備名（品質色）、
##   階級與單件戰備值；空的欄顯示「（空）」，盾牌欄被雙手武器佔用時說明。點一欄看詳細資料。
## - 中欄：全身戰備值、角色預覽（灰盒）、主要數值（ATK、MATK、最大 HP、DEF 減傷）。
## - 右欄：選取那一欄的裝備詳細資料（GearDetailBox）、「卸下」（武器欄只能換）與「更換」（到背包、只列這個部位）。
## 資料（帳號檔、角色檔、裝備資料）由 CharacterPanel 指定；穿脫由面板處理（這裡只發訊號）。

signal unequip_requested(equip_slot: String)
signal change_requested(equip_slot: String)

const SLOT_COLUMN_WIDTH: float = 560.0
const SLOT_BUTTON_SIZE: Vector2 = Vector2(560.0, 84.0)
const PREVIEW_SIZE: Vector2 = Vector2(420.0, 470.0)
const SLOT_FONT_SIZE: int = 22
const SCORE_FONT_SIZE: int = 34
const STAT_FONT_SIZE: int = 24
const NOTE_FONT_SIZE: int = 20
const BUTTON_SIZE: Vector2 = Vector2(200.0, 54.0)
const EMPTY_COLOR: Color = Color(0.55, 0.56, 0.6)
const NOTE_COLOR: Color = Color(0.65, 0.66, 0.7)
## 中欄的主要數值（CharacterSheet.derived 的 ID）。
const SUMMARY_IDS: Array[String] = ["atk", "matk", "max_hp", "def", "armor"]

var account: Dictionary = {}
var character: Dictionary = {}
var catalog: GearCatalog
var class_data: Dictionary = {}
## 目前選取的裝備欄。
var selected_slot: String = GearSlots.WEAPON

## 裝備欄 → 按鈕。
var slot_buttons: Dictionary[String, Button] = {}
var score_label: Label
var preview: AvatarPreview
## 主要數值 ID → Label。
var summary_labels: Dictionary[String, Label] = {}
var detail: GearDetailBox
var unequip_button: Button
var change_button: Button
var hint_label: Label


func _init() -> void:
	add_theme_constant_override("separation", 36)
	var slots: VBoxContainer = VBoxContainer.new()
	slots.custom_minimum_size = Vector2(SLOT_COLUMN_WIDTH, 0.0)
	slots.add_theme_constant_override("separation", 6)
	add_child(slots)
	for slot: String in GearSlots.EQUIP_SLOTS:
		var button: Button = Button.new()
		button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size = SLOT_BUTTON_SIZE
		button.add_theme_font_size_override("font_size", SLOT_FONT_SIZE)
		button.pressed.connect(select_slot.bind(slot))
		slots.add_child(button)
		slot_buttons[slot] = button
	add_child(_build_center())
	add_child(_build_detail())


## 選取一個裝備欄（右欄顯示它的裝備）。
func select_slot(equip_slot: String) -> void:
	selected_slot = equip_slot
	refresh()


## 依目前的帳號檔與角色檔重畫。
func refresh() -> void:
	if catalog == null:
		return
	var worn: Dictionary[String, Dictionary] = GearLoadout.equipped_items(account, character)
	var weapon: Dictionary = worn.get(GearSlots.WEAPON, {})
	var shield_blocked: bool = (
		not weapon.is_empty() and catalog.blocks_shield(GearItem.base_id(weapon))
	)
	for slot: String in slot_buttons:
		_paint_slot(slot_buttons[slot], slot, worn.get(slot, {}), shield_blocked)
		slot_buttons[slot].set_pressed_no_signal(slot == selected_slot)
	score_label.text = (
		tr("UI_GEAR_TOTAL_SCORE")
		% GearText.number(GearItem.total_gear_score(worn.values(), catalog))
	)
	preview.show_character(str(character.get("gender", "")), character.get("appearance", {}))
	_refresh_summary()
	var item: Dictionary = worn.get(selected_slot, {})
	if item.is_empty():
		detail.show_empty(
			(
				tr("UI_GEAR_SHIELD_BLOCKED_SLOT")
				if selected_slot == GearSlots.SHIELD and shield_blocked
				else tr("UI_GEAR_EMPTY_SLOT") % GearText.equip_slot_name(selected_slot)
			)
		)
	else:
		detail.show_item(item, catalog)
	unequip_button.disabled = not GearLoadout.can_unequip(character, selected_slot)
	change_button.disabled = selected_slot == GearSlots.SHIELD and shield_blocked
	hint_label.text = tr("UI_GEAR_WEAPON_LOCKED") if selected_slot == GearSlots.WEAPON else ""


func _paint_slot(button: Button, slot: String, item: Dictionary, shield_blocked: bool) -> void:
	var title: String = GearText.equip_slot_name(slot)
	if item.is_empty():
		var empty_key: String = (
			"UI_GEAR_SLOT_BLOCKED"
			if slot == GearSlots.SHIELD and shield_blocked
			else "UI_GEAR_SLOT_EMPTY"
		)
		button.text = "%s　%s" % [title, tr(empty_key)]
		_set_font_color(button, EMPTY_COLOR)
		return
	button.text = (
		"%s　%s\n　　%s　%s"
		% [
			title,
			GearText.name_of(item),
			tr("GEAR_TIER") % GearItem.tier(item),
			GearText.gear_score_text(GearItem.gear_score(item, catalog))
		]
	)
	_set_font_color(button, GearText.color_of(item))


func _refresh_summary() -> void:
	var balance: Dictionary = GameData.balance
	var base_level: int = int(character.get(CharacterSheet.KEY_BASE_LEVEL, 1))
	var rows: Array[Dictionary] = CharacterSheet.derived(
		CharacterSheet.stats_of(character, class_data, balance, account, catalog),
		base_level,
		balance
	)
	for row: Dictionary in rows:
		var id: String = str(row[CharacterSheet.KEY_ID])
		if summary_labels.has(id):
			summary_labels[id].text = (
				tr("UI_STAT_%s" % id.to_upper())
				+ "　"
				+ CharacterPanel.format_derived(id, float(row[CharacterSheet.KEY_VALUE]))
			)


func _build_center() -> Control:
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	score_label = _label(column, SCORE_FONT_SIZE)
	score_label.add_theme_color_override("font_color", FrontTheme.GOLD_COLOR)
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score_label.tooltip_text = tr("UI_GEAR_SCORE_TIP")
	score_label.mouse_filter = Control.MOUSE_FILTER_STOP
	preview = AvatarPreview.new()
	preview.custom_minimum_size = PREVIEW_SIZE
	column.add_child(preview)
	for id: String in SUMMARY_IDS:
		summary_labels[id] = _label(column, STAT_FONT_SIZE)
	return column


func _build_detail() -> Control:
	var column: VBoxContainer = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 14)
	detail = GearDetailBox.new()
	column.add_child(detail)
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 16)
	column.add_child(buttons)
	unequip_button = _button(buttons, "UI_GEAR_UNEQUIP", _on_unequip_pressed)
	change_button = _button(buttons, "UI_GEAR_CHANGE", _on_change_pressed)
	hint_label = _label(column, NOTE_FONT_SIZE)
	hint_label.add_theme_color_override("font_color", NOTE_COLOR)
	hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return column


func _on_unequip_pressed() -> void:
	unequip_requested.emit(selected_slot)


func _on_change_pressed() -> void:
	change_requested.emit(selected_slot)


static func _set_font_color(button: Button, color: Color) -> void:
	for state: String in [
		"font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"
	]:
		button.add_theme_color_override(state, color)


static func _label(parent: Control, font_size: int) -> Label:
	var label: Label = Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label


func _button(parent: Control, key: String, handler: Callable) -> Button:
	var button: Button = Button.new()
	button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	button.text = tr(key)
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = BUTTON_SIZE
	button.add_theme_font_size_override("font_size", STAT_FONT_SIZE)
	button.pressed.connect(handler)
	parent.add_child(button)
	return button
