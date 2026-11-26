class_name EquipmentPage
extends VBoxContainer
## 角色面板的「裝備」頁（SV-13）：
## - 上半：8 個裝備欄分列在角色預覽的左右兩側（左：頭部、護甲、下衣、飾品 1；右：武器、盾牌、鞋子、
##   飾品 2）。每欄顯示裝備名（品質色）、階級與單件戰備值；空的欄顯示「（空）」，盾牌欄被雙手武器佔用時
##   說明。中間是全身戰備值、角色預覽（灰盒）與主要數值。
## - 下半，點一欄之後的三格：
##   1. 「〈部位〉・已裝備」：詳細資料（GearDetailBox）、「卸下」（武器欄只能換）、卡片插槽（SocketStrip：
##      點空的那格挑卡鑲上，點已鑲的那格卸下，卡片回到收藏）。
##   2. 「比較」：選中的候選和已裝備的差異（GearBag.compare，升綠降紅）。換下的照穿上時實際會換下的算
##      （GearLoadout.target_slot 以點選的欄為指定欄 + displaced_slots：飾品有空欄時放空欄、比較對象是空的；
##      雙手武器連帶換下的盾牌一起算）。
##   3. 「此欄位可替換 (n)」（EquipCandidates）：點一件先在「比較」顯示，「裝備」直接穿上。
## 資料（帳號檔、角色檔、裝備資料）由 CharacterPanel 指定；穿脫由面板處理（這裡只發訊號），
## 鑲嵌與卸除卡片直接改帳號檔、發 cards_changed（面板存檔）。

signal unequip_requested(equip_slot: String)
signal equip_requested(uid: int, equip_slot: String)
## 選取候選（面板清掉「新取得」並存檔）。
signal candidate_seen(uid: int)
signal cards_changed

## 預覽左右兩側的裝備欄（由上而下）。
const LEFT_SLOTS: PackedStringArray = ["head", "armor", "bottom", "accessory_1"]
const RIGHT_SLOTS: PackedStringArray = ["weapon", "shield", "boots", "accessory_2"]
const SLOT_BUTTON_SIZE: Vector2 = Vector2(520.0, 74.0)
const PREVIEW_SIZE: Vector2 = Vector2(560.0, 236.0)
## 下方三格的寬度：已裝備與候選窄一點，比較表需要的寬度最多。
const SIDE_BOX_WIDTH: float = 520.0
const COMPARE_BOX_WIDTH: float = 560.0
const SLOT_FONT_SIZE: int = 22
const SCORE_FONT_SIZE: int = 30
const STAT_FONT_SIZE: int = 20
const TITLE_FONT_SIZE: int = 24
const NOTE_FONT_SIZE: int = 20
const BUTTON_SIZE: Vector2 = Vector2(180.0, 50.0)
const EMPTY_COLOR: Color = Color(0.55, 0.56, 0.6)
const NOTE_COLOR: Color = Color(0.65, 0.66, 0.7)
## 中欄的主要數值（CharacterSheet.derived 的 ID）。
const SUMMARY_IDS: Array[String] = ["atk", "matk", "max_hp", "def", "armor"]

var account: Dictionary = {}
var character: Dictionary = {}
var catalog: GearCatalog
var class_data: Dictionary = {}
## 別的角色穿著中的 uid → 角色名（Session.worn_by_others）。
var worn_by_others: Dictionary = {}
## 目前選取的裝備欄與要比較的候選（0 = 還沒選）。
var selected_slot: String = GearSlots.WEAPON
var candidate_uid: int = 0

## 裝備欄 → 按鈕。
var slot_buttons: Dictionary[String, Button] = {}
var score_label: Label
var preview: AvatarPreview
var summary_label: Label
var equipped_title: Label
var detail: GearDetailBox
var unequip_button: Button
var hint_label: Label
var sockets: SocketStrip
var compare_title: Label
var compare: GearDetailBox
var candidates: EquipCandidates


func _init() -> void:
	add_theme_constant_override("separation", 18)
	var top: HBoxContainer = HBoxContainer.new()
	top.add_theme_constant_override("separation", 24)
	add_child(top)
	top.add_child(_slot_column(LEFT_SLOTS))
	top.add_child(_build_center())
	top.add_child(_slot_column(RIGHT_SLOTS))
	var bottom: HBoxContainer = HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 22)
	add_child(bottom)
	bottom.add_child(_build_equipped())
	bottom.add_child(_build_compare())
	candidates = EquipCandidates.new()
	candidates.set_width(SIDE_BOX_WIDTH)
	candidates.candidate_selected.connect(select_candidate)
	candidates.equip_pressed.connect(_on_equip_pressed)
	bottom.add_child(_boxed(candidates))


## 選取一個裝備欄（下方三格換成這一欄）。
func select_slot(equip_slot: String) -> void:
	if equip_slot != selected_slot:
		candidate_uid = 0
		sockets.picking_index = -1
	selected_slot = equip_slot
	refresh()


## 選取一件候選（「比較」格顯示它）。
func select_candidate(uid: int) -> void:
	candidate_uid = uid
	candidate_seen.emit(uid)
	refresh()


## 把卡片鑲進目前那一欄裝備的第 slot_index 格。回傳 CardSockets.OK 或 DENY_*。
func insert_card(slot_index: int, card_id: String) -> String:
	var item: Dictionary = _worn_item(selected_slot)
	var reason: String = CardSockets.insert(account, item, slot_index, card_id, catalog.cards)
	if reason == CardSockets.OK:
		sockets.picking_index = -1
		cards_changed.emit()
	refresh()
	return reason


## 卸下目前那一欄裝備第 slot_index 格的卡（回到收藏）。回傳卸下的卡片 ID（沒有時是空字串）。
func remove_card(slot_index: int) -> String:
	var removed: String = CardSockets.remove(account, _worn_item(selected_slot), slot_index)
	if not removed.is_empty():
		cards_changed.emit()
	refresh()
	return removed


## 目前那一欄的候選（GearBag.candidates）。
func candidate_items() -> Array[Dictionary]:
	return GearBag.candidates(account, character, selected_slot, catalog, worn_by_others)


## 依目前的帳號檔與角色檔重畫。
func refresh() -> void:
	if catalog == null:
		return
	var worn: Dictionary[String, Dictionary] = GearLoadout.equipped_items(account, character)
	var shield_blocked: bool = _shield_blocked(worn)
	for slot: String in slot_buttons:
		_paint_slot(slot_buttons[slot], slot, worn.get(slot, {}), shield_blocked)
		slot_buttons[slot].set_pressed_no_signal(slot == selected_slot)
	score_label.text = (
		tr("UI_GEAR_TOTAL_SCORE")
		% GearText.number(GearItem.total_gear_score(worn.values(), catalog))
	)
	preview.show_character(str(character.get("gender", "")), character.get("appearance", {}))
	_refresh_summary()
	_refresh_equipped(worn.get(selected_slot, {}), shield_blocked)
	var list: Array[Dictionary] = candidate_items()
	if not EquipCandidates.has_uid(list, candidate_uid):
		candidate_uid = 0
	candidates.show_list(list, catalog, candidate_uid)
	_refresh_compare(list.is_empty())


func _refresh_equipped(item: Dictionary, shield_blocked: bool) -> void:
	equipped_title.text = tr("UI_GEAR_EQUIPPED_TITLE") % GearText.equip_slot_name(selected_slot)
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
	hint_label.text = tr("UI_GEAR_WEAPON_LOCKED") if selected_slot == GearSlots.WEAPON else ""
	hint_label.visible = not hint_label.text.is_empty()
	sockets.show_item(item, account, catalog.cards)


func _refresh_compare(no_candidates: bool) -> void:
	var item: Dictionary = GearLoadout.find(account, candidate_uid)
	if item.is_empty():
		compare.show_compare_only(
			tr("UI_GEAR_COMPARE_NONE") if no_candidates else tr("UI_GEAR_COMPARE_PICK"), [], ""
		)
		return
	var replaced: Array[Dictionary] = GearBag.replaced_items(
		account, character, item, catalog, selected_slot
	)
	var target: String = GearLoadout.target_slot(account, character, item, catalog, selected_slot)
	var added: Array[Dictionary] = [item]
	compare.show_compare_only(
		tr("UI_GEAR_COMPARE_IF") % GearText.name_of(item),
		GearBag.compare(added, replaced, catalog),
		BagPage.compare_title(target, replaced)
	)
	compare.name_label.add_theme_color_override("font_color", GearText.color_of(item))


func _shield_blocked(worn: Dictionary[String, Dictionary]) -> bool:
	var weapon: Dictionary = worn.get(GearSlots.WEAPON, {})
	return not weapon.is_empty() and catalog.blocks_shield(GearItem.base_id(weapon))


func _worn_item(equip_slot: String) -> Dictionary:
	return GearLoadout.find(account, GearLoadout.uid_in(character, equip_slot))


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
	var parts: PackedStringArray = []
	for row: Dictionary in rows:
		var id: String = str(row[CharacterSheet.KEY_ID])
		if SUMMARY_IDS.has(id):
			parts.append(
				(
					tr("UI_STAT_%s" % id.to_upper())
					+ " "
					+ CharacterPanel.format_derived(id, float(row[CharacterSheet.KEY_VALUE]))
				)
			)
	summary_label.text = "　".join(parts)


func _slot_column(slots: PackedStringArray) -> Control:
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	for slot: String in slots:
		var button: Button = Button.new()
		button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size = SLOT_BUTTON_SIZE
		button.add_theme_font_size_override("font_size", SLOT_FONT_SIZE)
		button.pressed.connect(select_slot.bind(slot))
		column.add_child(button)
		slot_buttons[slot] = button
	return column


func _build_center() -> Control:
	var column: VBoxContainer = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 4)
	score_label = _label(column, SCORE_FONT_SIZE)
	score_label.add_theme_color_override("font_color", FrontTheme.GOLD_COLOR)
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score_label.tooltip_text = tr("UI_GEAR_SCORE_TIP")
	score_label.mouse_filter = Control.MOUSE_FILTER_STOP
	preview = AvatarPreview.new()
	preview.custom_minimum_size = PREVIEW_SIZE
	column.add_child(preview)
	summary_label = _label(column, STAT_FONT_SIZE)
	summary_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return column


func _build_equipped() -> Control:
	var column: VBoxContainer = VBoxContainer.new()
	column.custom_minimum_size = Vector2(SIDE_BOX_WIDTH, 0.0)
	column.add_theme_constant_override("separation", 8)
	equipped_title = _label(column, TITLE_FONT_SIZE)
	equipped_title.add_theme_color_override("font_color", FrontTheme.GOLD_COLOR)
	detail = GearDetailBox.new()
	detail.custom_minimum_size = Vector2(SIDE_BOX_WIDTH, 0.0)
	detail.show_cards_line = false
	column.add_child(detail)
	var buttons: HBoxContainer = HBoxContainer.new()
	column.add_child(buttons)
	unequip_button = _button(buttons, "UI_GEAR_UNEQUIP", _on_unequip_pressed)
	hint_label = _label(column, NOTE_FONT_SIZE)
	hint_label.add_theme_color_override("font_color", NOTE_COLOR)
	hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sockets = SocketStrip.new()
	sockets.insert_requested.connect(insert_card)
	sockets.remove_requested.connect(remove_card)
	column.add_child(sockets)
	return _boxed(column)


func _build_compare() -> Control:
	var column: VBoxContainer = VBoxContainer.new()
	column.custom_minimum_size = Vector2(COMPARE_BOX_WIDTH, 0.0)
	column.add_theme_constant_override("separation", 8)
	compare_title = _label(column, TITLE_FONT_SIZE)
	compare_title.add_theme_color_override("font_color", FrontTheme.GOLD_COLOR)
	compare_title.text = tr("UI_GEAR_COMPARE_TITLE")
	compare = GearDetailBox.new()
	column.add_child(compare)
	return _boxed(column)


## 下方三格各自的底框。
static func _boxed(content: Control) -> Control:
	var box: PanelContainer = PanelContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.size_flags_vertical = Control.SIZE_FILL
	box.add_theme_stylebox_override("panel", FrontTheme.panel_box(false))
	box.add_child(content)
	return box


func _on_unequip_pressed() -> void:
	unequip_requested.emit(selected_slot)


func _on_equip_pressed(uid: int) -> void:
	equip_requested.emit(uid, selected_slot)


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
