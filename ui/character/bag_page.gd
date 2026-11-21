class_name BagPage
extends VBoxContainer
## 角色面板的「背包」頁（WP5.3；SV-13）：
## - 上方：部位篩選（全部 + 7 種部位）與排序（階級、品質、戰備值；大的在前）。
## - 左欄：裝備清單（GearBag.items：這個角色看得到、自己沒穿著的）。每列是名稱（品質色）、階級、部位、
##   單件戰備值；還沒看過的標「新」，別的角色穿著中、職業不能穿的標示原因。
## - 右欄：選取的裝備詳細資料，以及與目前穿著的比較（GearBag.compare：換上的 vs 被換下的；雙手武器
##   換下盾牌時一起算），下方「穿上」（不能穿時停用並說明）。
## 選取時清掉「新取得」（面板存檔）；穿上由面板處理（這裡只發訊號）。

signal item_selected(uid: int)
signal equip_requested(uid: int, equip_slot: String)

const LIST_SIZE: Vector2 = Vector2(980.0, 620.0)
## 右欄（詳細資料 + 比較表）的高度：比較表很長時（史詩換史詩 + 盾牌）在這裡捲動，面板不會超出畫面。
const DETAIL_HEIGHT: float = 640.0
const ROW_SIZE: Vector2 = Vector2(950.0, 58.0)
const FILTER_SIZE: Vector2 = Vector2(104.0, 48.0)
const SORT_SIZE: Vector2 = Vector2(120.0, 48.0)
const ROW_FONT_SIZE: int = 22
const BUTTON_FONT_SIZE: int = 22
const NOTE_FONT_SIZE: int = 20
const EQUIP_BUTTON_SIZE: Vector2 = Vector2(240.0, 58.0)
const NOTE_COLOR: Color = Color(0.65, 0.66, 0.7)
const NEW_COLOR: Color = Color(1.0, 0.85, 0.3)
const DIM_MODULATE: Color = Color(1.0, 1.0, 1.0, 0.55)

var account: Dictionary = {}
var character: Dictionary = {}
var catalog: GearCatalog
## 別的角色穿著中的 uid → 角色名（Session.worn_by_others）。
var worn_by_others: Dictionary = {}
## 目前的篩選（GearBag.FILTER_ALL 或部位）與排序。
var filter_slot: String = GearBag.FILTER_ALL
var sort_key: String = GearBag.SORT_TIER
## 選取的 uid（0 = 沒有）；從裝備頁「更換」過來時指定的裝備欄（飾品選哪一欄）。
var selected_uid: int = 0
var preferred_slot: String = ""

var filter_buttons: Dictionary[String, Button] = {}
var sort_buttons: Dictionary[String, Button] = {}
var list_box: VBoxContainer
## 清單中 uid → 那一列的按鈕（情境點選用）。
var row_buttons: Dictionary[int, Button] = {}
var count_label: Label
var detail: GearDetailBox
var equip_button: Button


func _init() -> void:
	add_theme_constant_override("separation", 14)
	add_child(_build_toolbar())
	var body: HBoxContainer = HBoxContainer.new()
	body.add_theme_constant_override("separation", 30)
	add_child(body)
	var left: VBoxContainer = VBoxContainer.new()
	left.add_theme_constant_override("separation", 6)
	body.add_child(left)
	count_label = _label(left, NOTE_FONT_SIZE)
	count_label.add_theme_color_override("font_color", NOTE_COLOR)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.custom_minimum_size = LIST_SIZE
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)
	list_box = VBoxContainer.new()
	list_box.add_theme_constant_override("separation", 4)
	scroll.add_child(list_box)
	var right: VBoxContainer = VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 14)
	body.add_child(right)
	var detail_scroll: ScrollContainer = ScrollContainer.new()
	detail_scroll.custom_minimum_size = Vector2(0.0, DETAIL_HEIGHT)
	detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(detail_scroll)
	detail = GearDetailBox.new()
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_scroll.add_child(detail)
	equip_button = Button.new()
	equip_button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	equip_button.text = tr("UI_GEAR_EQUIP")
	equip_button.focus_mode = Control.FOCUS_NONE
	equip_button.custom_minimum_size = EQUIP_BUTTON_SIZE
	equip_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	equip_button.add_theme_font_size_override("font_size", BUTTON_FONT_SIZE)
	equip_button.pressed.connect(_on_equip_pressed)
	right.add_child(equip_button)


## 只列某個部位（GearBag.FILTER_ALL = 全部）；換篩選時清掉選取與指定的裝備欄。
func set_filter(slot_type: String) -> void:
	filter_slot = slot_type
	preferred_slot = ""
	_drop_hidden_selection()
	refresh()


func set_sort(key: String) -> void:
	sort_key = key
	refresh()


## 從裝備頁的「更換」過來：只列那一欄的部位，穿上時放進那一欄。
func focus_slot(equip_slot: String) -> void:
	filter_slot = GearSlots.type_of(equip_slot)
	preferred_slot = equip_slot
	_drop_hidden_selection()
	refresh()


## 選取一件（發 item_selected，面板清掉「新取得」並存檔）。
func select_item(uid: int) -> void:
	selected_uid = uid
	item_selected.emit(uid)
	refresh()


## 目前清單（篩選、排序後）。
func visible_items() -> Array[Dictionary]:
	return GearBag.sorted(
		GearBag.filter(GearBag.items(account, character), filter_slot, catalog), sort_key, catalog
	)


func refresh() -> void:
	if catalog == null:
		return
	for slot: String in filter_buttons:
		filter_buttons[slot].set_pressed_no_signal(slot == filter_slot)
	for key: String in sort_buttons:
		sort_buttons[key].set_pressed_no_signal(key == sort_key)
	var list: Array[Dictionary] = visible_items()
	_rebuild_list(list)
	count_label.text = tr("UI_GEAR_BAG_COUNT") % [list.size(), GearBag.new_count(list)]
	var item: Dictionary = GearLoadout.find(account, selected_uid)
	if item.is_empty() or not _contains(list, selected_uid):
		selected_uid = 0
		detail.show_empty(tr("UI_GEAR_BAG_EMPTY") if list.is_empty() else tr("UI_GEAR_BAG_PICK"))
		equip_button.disabled = true
		return
	var reason: String = GearLoadout.check_equip(
		account, character, selected_uid, catalog, worn_by_others
	)
	var replaced: Array[Dictionary] = GearBag.replaced_items(
		account, character, item, catalog, preferred_slot
	)
	var added: Array[Dictionary] = [item]
	var target: String = GearLoadout.target_slot(account, character, item, catalog, preferred_slot)
	# 不能穿時不顯示比較表。
	var rows: Array[Dictionary] = []
	if reason == GearLoadout.OK:
		rows = GearBag.compare(added, replaced, catalog)
	detail.show_item(item, catalog, rows, _compare_title(target, replaced), _deny_text(reason))
	equip_button.disabled = reason != GearLoadout.OK


func _compare_title(target: String, replaced: Array[Dictionary]) -> String:
	if replaced.is_empty():
		return tr("UI_GEAR_COMPARE_EMPTY") % GearText.equip_slot_name(target)
	var names: PackedStringArray = []
	for worn: Dictionary in replaced:
		names.append(GearText.name_of(worn))
	return tr("UI_GEAR_COMPARE_REPLACE") % "、".join(names)


func _deny_text(reason: String) -> String:
	if reason == GearLoadout.OK:
		return ""
	if reason == GearLoadout.DENY_WORN_BY_OTHER:
		return tr("UI_GEAR_DENY_WORN_BY_OTHER") % str(worn_by_others.get(selected_uid, ""))
	return tr("UI_GEAR_DENY_" + reason.to_upper())


func _rebuild_list(list: Array[Dictionary]) -> void:
	for child: Node in list_box.get_children():
		list_box.remove_child(child)
		child.queue_free()
	row_buttons.clear()
	for item: Dictionary in list:
		var uid: int = int(item.get(GearItem.KEY_UID, 0))
		var button: Button = Button.new()
		button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size = ROW_SIZE
		button.add_theme_font_size_override("font_size", ROW_FONT_SIZE)
		button.text = _row_text(item)
		button.set_pressed_no_signal(uid == selected_uid)
		EquipmentPage._set_font_color(button, GearText.color_of(item))
		if bool(item.get(GearItem.KEY_NEW, false)):
			button.add_child(_new_badge())
		if not _wearable(uid):
			button.modulate = DIM_MODULATE
		button.pressed.connect(select_item.bind(uid))
		list_box.add_child(button)
		row_buttons[uid] = button


## 右端的「新」標記（金底黑字）。
func _new_badge() -> Label:
	var badge: Label = Label.new()
	badge.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	badge.text = tr("UI_GEAR_NEW_MARK")
	badge.add_theme_font_size_override("font_size", NOTE_FONT_SIZE)
	badge.add_theme_color_override("font_color", Color.BLACK)
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = NEW_COLOR
	box.set_corner_radius_all(4)
	box.content_margin_left = 8.0
	box.content_margin_right = 8.0
	badge.add_theme_stylebox_override("normal", box)
	badge.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	badge.offset_left = -60.0
	badge.offset_right = -12.0
	badge.offset_top = -16.0
	badge.offset_bottom = 16.0
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return badge


## 「力量之・鍛鋼闊劍　｜　T2　武器　戰備值 25　（別的角色穿著中）」
func _row_text(item: Dictionary) -> String:
	var uid: int = int(item.get(GearItem.KEY_UID, 0))
	var parts: PackedStringArray = []
	parts.append(GearText.name_of(item))
	parts.append(
		(
			"｜　%s　%s　%s"
			% [
				tr("GEAR_TIER") % GearItem.tier(item),
				GearText.slot_name(catalog.slot_of(GearItem.base_id(item))),
				GearText.gear_score_text(GearItem.gear_score(item, catalog))
			]
		)
	)
	var reason: String = GearLoadout.check_equip(account, character, uid, catalog, worn_by_others)
	if reason == GearLoadout.DENY_CLASS or reason == GearLoadout.DENY_WORN_BY_OTHER:
		parts.append(tr("UI_GEAR_ROW_" + reason.to_upper()))
	return "　".join(parts)


func _wearable(uid: int) -> bool:
	var reason: String = GearLoadout.check_equip(account, character, uid, catalog, worn_by_others)
	return reason != GearLoadout.DENY_CLASS and reason != GearLoadout.DENY_WORN_BY_OTHER


func _drop_hidden_selection() -> void:
	if not _contains(visible_items(), selected_uid):
		selected_uid = 0


static func _contains(list: Array[Dictionary], uid: int) -> bool:
	if uid <= 0:
		return false
	for item: Dictionary in list:
		if int(item.get(GearItem.KEY_UID, 0)) == uid:
			return true
	return false


func _build_toolbar() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var filters: Array[String] = [GearBag.FILTER_ALL]
	filters.append_array(Array(GearSlots.SLOT_TYPES))
	for slot: String in filters:
		var key: String = "UI_GEAR_FILTER_ALL" if slot == GearBag.FILTER_ALL else ""
		var button: Button = _toolbar_button(row, FILTER_SIZE, set_filter.bind(slot))
		button.text = tr(key) if not key.is_empty() else GearText.slot_name(slot)
		filter_buttons[slot] = button
	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	var sort_label: Label = _label(row, BUTTON_FONT_SIZE)
	sort_label.text = tr("UI_GEAR_SORT")
	for key: String in GearBag.SORTS:
		var button: Button = _toolbar_button(row, SORT_SIZE, set_sort.bind(key))
		button.text = tr("UI_GEAR_SORT_" + key.to_upper())
		sort_buttons[key] = button
	return row


func _toolbar_button(parent: Control, minimum: Vector2, handler: Callable) -> Button:
	var button: Button = Button.new()
	button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	button.toggle_mode = true
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = minimum
	button.add_theme_font_size_override("font_size", BUTTON_FONT_SIZE)
	button.pressed.connect(handler)
	parent.add_child(button)
	return button


func _on_equip_pressed() -> void:
	if selected_uid > 0:
		equip_requested.emit(selected_uid, preferred_slot)


static func _label(parent: Control, font_size: int) -> Label:
	var label: Label = Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label
