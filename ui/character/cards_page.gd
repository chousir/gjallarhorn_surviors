class_name CardsPage
extends VBoxContainer
## 角色面板的「卡片」頁（WP5.4；SV-13、S1.9-05）：
## - 上方：收藏的總數與規則說明（只有穿著中的裝備上的卡片生效；卸下免費，卡片回到收藏）。
## - 左欄：收藏一覽（CardSockets.owned_ids：收藏或鑲嵌中至少一張的卡）。每列是名稱、收藏中的張數、
##   鑲嵌中的張數、效果。點一下選取。
## - 右欄：可以鑲嵌的裝備（CardSockets.socketable_items：先列穿著中的，再列背包裡的）。每件一列：名稱
##   （品質色）、穿著中或背包、每個插槽一個按鈕——空的是「＋ 鑲嵌」（要先選一張收藏中還有的卡），
##   有卡的是「卡名　✕」（按下卸除，免費）。
## 鑲嵌與卸除直接改帳號檔（收藏與裝備實例），發 cards_changed（面板轉成 gear_changed，Hub 存檔）。

signal cards_changed

const LIST_SIZE: Vector2 = Vector2(760.0, 600.0)
const GEAR_SIZE: Vector2 = Vector2(900.0, 600.0)
const CARD_ROW_SIZE: Vector2 = Vector2(730.0, 76.0)
const SOCKET_SIZE: Vector2 = Vector2(300.0, 48.0)
const ROW_FONT_SIZE: int = 22
const NAME_FONT_SIZE: int = 24
const NOTE_FONT_SIZE: int = 20
const HEADER_FONT_SIZE: int = 24
const NOTE_COLOR: Color = Color(0.65, 0.66, 0.7)
const WORN_COLOR: Color = Color(0.45, 0.85, 0.45)
const DIM_MODULATE: Color = Color(1.0, 1.0, 1.0, 0.55)

var account: Dictionary = {}
var character: Dictionary = {}
var catalog: GearCatalog
## 別的角色穿著中的 uid → 角色名（Session.worn_by_others）。
var worn_by_others: Dictionary = {}
## 選取的卡片（空字串 = 沒有）。
var selected_card: String = ""

var summary_label: Label
var hint_label: Label
var card_box: VBoxContainer
var gear_box: VBoxContainer
## 卡片 ID → 收藏列的按鈕；「uid:插槽」→ 插槽按鈕（情境點選用）。
var card_buttons: Dictionary[String, Button] = {}
var socket_buttons: Dictionary[String, Button] = {}


func _init() -> void:
	add_theme_constant_override("separation", 12)
	summary_label = _label(self, HEADER_FONT_SIZE)
	summary_label.add_theme_color_override("font_color", FrontTheme.GOLD_COLOR)
	var rule: Label = _label(self, NOTE_FONT_SIZE)
	rule.text = tr("UI_CARD_PAGE_RULE")
	rule.add_theme_color_override("font_color", NOTE_COLOR)
	var body: HBoxContainer = HBoxContainer.new()
	body.add_theme_constant_override("separation", 30)
	add_child(body)
	card_box = _scroll_column(body, LIST_SIZE, "UI_CARD_PAGE_COLLECTION")
	var right: VBoxContainer = VBoxContainer.new()
	right.add_theme_constant_override("separation", 8)
	body.add_child(right)
	gear_box = _scroll_column(right, GEAR_SIZE, "UI_CARD_PAGE_GEAR")
	hint_label = _label(right, NOTE_FONT_SIZE)
	hint_label.add_theme_color_override("font_color", NOTE_COLOR)
	hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_label.custom_minimum_size = Vector2(GEAR_SIZE.x, 0.0)


func cards() -> CardCatalog:
	return catalog.cards if catalog != null else null


## 選取一張卡（再按一次取消）。
func select_card(card_id: String) -> void:
	selected_card = "" if selected_card == card_id else card_id
	refresh()


## 把選取的卡鑲進 uid 的第 slot_index 格。回傳 CardSockets.OK 或 DENY_*。
func insert_selected(uid: int, slot_index: int) -> String:
	var item: Dictionary = GearLoadout.find(account, uid)
	var reason: String = CardSockets.insert(account, item, slot_index, selected_card, cards())
	if reason == CardSockets.OK:
		if CardSockets.count(account, selected_card) <= 0:
			selected_card = ""
		cards_changed.emit()
	refresh()
	return reason


## 卸除 uid 的第 slot_index 格（免費）。回傳卸下的卡片 ID（沒有時是空字串）。
func remove_from(uid: int, slot_index: int) -> String:
	var removed: String = CardSockets.remove(account, GearLoadout.find(account, uid), slot_index)
	if not removed.is_empty():
		cards_changed.emit()
	refresh()
	return removed


func refresh() -> void:
	if catalog == null or cards() == null:
		return
	var owned: PackedStringArray = CardSockets.owned_ids(account, cards())
	if not selected_card.is_empty() and not owned.has(selected_card):
		selected_card = ""
	var total: int = 0
	for card_id: String in owned:
		total += CardSockets.count(account, card_id) + CardSockets.socketed_count(account, card_id)
	summary_label.text = tr("UI_CARD_PAGE_SUMMARY") % [owned.size(), total]
	_rebuild_cards(owned)
	_rebuild_gear()
	hint_label.text = _hint_text()


func _hint_text() -> String:
	if selected_card.is_empty():
		return tr("UI_CARD_PAGE_PICK")
	if CardSockets.count(account, selected_card) <= 0:
		return tr("UI_CARD_DENY_NONE_LEFT") % CardText.name_of(selected_card)
	return tr("UI_CARD_PAGE_SELECTED") % CardText.name_of(selected_card)


func _rebuild_cards(owned: PackedStringArray) -> void:
	_clear(card_box)
	card_buttons.clear()
	if owned.is_empty():
		_label(card_box, ROW_FONT_SIZE).text = tr("UI_CARD_PAGE_EMPTY")
		return
	for card_id: String in owned:
		var button: Button = Button.new()
		button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size = CARD_ROW_SIZE
		button.add_theme_font_size_override("font_size", ROW_FONT_SIZE)
		var left: int = CardSockets.count(account, card_id)
		var socketed: int = CardSockets.socketed_count(account, card_id)
		button.text = (
			tr("UI_CARD_PAGE_ROW") % [CardText.name_of(card_id), left, socketed]
			+ "\n"
			+ CardText.effect_summary(card_id, cards())
		)
		button.set_pressed_no_signal(card_id == selected_card)
		EquipmentPage._set_font_color(button, LootText.CARD_COLOR)
		if left <= 0:
			button.modulate = DIM_MODULATE
		button.pressed.connect(select_card.bind(card_id))
		card_box.add_child(button)
		card_buttons[card_id] = button


func _rebuild_gear() -> void:
	_clear(gear_box)
	socket_buttons.clear()
	var items: Array[Dictionary] = CardSockets.socketable_items(account, character, worn_by_others)
	if items.is_empty():
		_label(gear_box, ROW_FONT_SIZE).text = tr("UI_CARD_PAGE_NO_GEAR")
		return
	for item: Dictionary in items:
		_gear_row(item)


## 一件裝備：名稱（品質色）＋ 穿著中的欄或「背包」，下一列是插槽按鈕。
func _gear_row(item: Dictionary) -> void:
	var uid: int = int(item.get(GearItem.KEY_UID, 0))
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	gear_box.add_child(box)
	var head: HBoxContainer = HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	box.add_child(head)
	var name_label: Label = _label(head, NAME_FONT_SIZE)
	name_label.text = GearText.name_of(item)
	name_label.add_theme_color_override("font_color", GearText.color_of(item))
	var where: Label = _label(head, NOTE_FONT_SIZE)
	var worn_slot: String = GearLoadout.slot_of_uid(character, uid)
	if worn_slot.is_empty():
		where.text = tr("UI_CARD_PAGE_IN_BAG")
		where.add_theme_color_override("font_color", NOTE_COLOR)
	else:
		where.text = tr("UI_CARD_PAGE_WORN") % GearText.equip_slot_name(worn_slot)
		where.add_theme_color_override("font_color", WORN_COLOR)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	var current: PackedStringArray = CardSockets.slots(item)
	for k: int in current.size():
		var button: Button = Button.new()
		button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = SOCKET_SIZE
		button.add_theme_font_size_override("font_size", ROW_FONT_SIZE)
		if current[k].is_empty():
			button.text = tr("UI_CARD_SOCKET_EMPTY")
			button.disabled = (
				CardSockets.check_insert(account, item, k, selected_card, cards()) != CardSockets.OK
			)
			button.pressed.connect(_on_insert_pressed.bind(uid, k))
		else:
			button.text = tr("UI_CARD_SOCKET_FILLED") % CardText.name_of(current[k])
			button.tooltip_text = (
				CardText.effect_summary(current[k], cards())
				+ "\n"
				+ tr("UI_CARD_SOCKET_REMOVE_TIP")
			)
			EquipmentPage._set_font_color(button, LootText.CARD_COLOR)
			button.pressed.connect(_on_remove_pressed.bind(uid, k))
		row.add_child(button)
		socket_buttons["%d:%d" % [uid, k]] = button


func _on_insert_pressed(uid: int, slot_index: int) -> void:
	insert_selected(uid, slot_index)


func _on_remove_pressed(uid: int, slot_index: int) -> void:
	remove_from(uid, slot_index)


## 標題 + 捲動區；回傳捲動區裡放列的 VBox。
func _scroll_column(parent: Control, minimum: Vector2, title_key: String) -> VBoxContainer:
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	parent.add_child(column)
	var title: Label = _label(column, HEADER_FONT_SIZE)
	title.text = tr(title_key)
	title.add_theme_color_override("font_color", FrontTheme.GOLD_COLOR)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.custom_minimum_size = minimum
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	return box


static func _clear(container: Node) -> void:
	for child: Node in container.get_children():
		container.remove_child(child)
		child.queue_free()


static func _label(parent: Control, font_size: int) -> Label:
	var label: Label = Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label
