class_name CardsPage
extends VBoxContainer
## 角色面板的「卡片」頁（SV-13、S1.9-05），只用來看；鑲嵌與卸下在裝備頁（SocketStrip）。
## - 上方：收藏的種類與總張數、規則說明；部位分頁（全部、武器、頭部……飾品），每頁附張數。
## - 左欄：這個分頁的卡（CardSockets.owned_ids 裡能鑲進這個部位的；能進多個部位的卡每頁都列）。
##   每列是名稱、收藏中與鑲嵌中的張數、效果。點一下選取。
## - 右欄：選取的卡（CardFace：正面圖示、屬性、種族，點一下翻到背面看效果與可插部位），
##   旁邊是收藏與鑲嵌中的張數、鑲在哪些裝備上（這個角色穿著的寫欄位，別的角色穿著的寫角色名，
##   其他寫倉庫）。

## 「全部」分頁。
const FILTER_ALL: String = ""
## 左欄的寬度（高度撐滿面板剩下的空間）。
const LIST_WIDTH: float = 860.0
const DETAIL_WIDTH: float = 800.0
## 右欄卡片旁邊的文字寬度。
const DETAIL_TEXT_WIDTH: float = 440.0
const CARD_ROW_SIZE: Vector2 = Vector2(830.0, 76.0)
const FILTER_SIZE: Vector2 = Vector2(150.0, 50.0)
const ROW_FONT_SIZE: int = 22
const DETAIL_FONT_SIZE: int = 22
const NOTE_FONT_SIZE: int = 20
const HEADER_FONT_SIZE: int = 24
const NOTE_COLOR: Color = Color(0.65, 0.66, 0.7)
const DIM_MODULATE: Color = Color(1.0, 1.0, 1.0, 0.55)

var account: Dictionary = {}
var character: Dictionary = {}
var catalog: GearCatalog
## 別的角色穿著中的 uid → 角色名（Session.worn_by_others）。
var worn_by_others: Dictionary = {}
## 選取的卡片（空字串 = 沒有）與目前的部位分頁。
var selected_card: String = ""
var filter_slot: String = FILTER_ALL

var summary_label: Label
var card_box: VBoxContainer
var card_face: CardFace
var flip_hint: Label
var detail_label: Label
## 部位（FILTER_ALL 是全部）→ 分頁按鈕；卡片 ID → 列的按鈕（情境點選用）。
var filter_buttons: Dictionary[String, Button] = {}
var card_buttons: Dictionary[String, Button] = {}


func _init() -> void:
	add_theme_constant_override("separation", 12)
	summary_label = _label(self, HEADER_FONT_SIZE)
	summary_label.add_theme_color_override("font_color", FrontTheme.GOLD_COLOR)
	var rule: Label = _label(self, NOTE_FONT_SIZE)
	rule.text = tr("UI_CARD_PAGE_RULE")
	rule.add_theme_color_override("font_color", NOTE_COLOR)
	add_child(_build_filters())
	var body: HBoxContainer = HBoxContainer.new()
	body.add_theme_constant_override("separation", 30)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(body)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(LIST_WIDTH, 0.0)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	card_box = VBoxContainer.new()
	card_box.add_theme_constant_override("separation", 10)
	card_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(card_box)
	var detail: HBoxContainer = HBoxContainer.new()
	detail.add_theme_constant_override("separation", 30)
	detail.custom_minimum_size = Vector2(DETAIL_WIDTH, 0.0)
	body.add_child(detail)
	var face_column: VBoxContainer = VBoxContainer.new()
	face_column.add_theme_constant_override("separation", 8)
	detail.add_child(face_column)
	card_face = CardFace.new()
	face_column.add_child(card_face)
	flip_hint = _label(face_column, NOTE_FONT_SIZE)
	flip_hint.text = tr("UI_CARD_FACE_FLIP_HINT")
	flip_hint.add_theme_color_override("font_color", NOTE_COLOR)
	detail_label = _label(detail, DETAIL_FONT_SIZE)
	detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail_label.custom_minimum_size = Vector2(DETAIL_TEXT_WIDTH, 0.0)
	detail_label.size_flags_vertical = Control.SIZE_SHRINK_BEGIN


func cards() -> CardCatalog:
	return catalog.cards if catalog != null else null


## 選取一張卡（再按一次取消）。
func select_card(card_id: String) -> void:
	selected_card = "" if selected_card == card_id else card_id
	refresh()


## 切換部位分頁（FILTER_ALL = 全部）。
func set_filter(slot_type: String) -> void:
	filter_slot = slot_type
	refresh()


## 這個分頁列出的卡（依資料順序）。
func listed_ids(owned: PackedStringArray, slot_type: String) -> PackedStringArray:
	if slot_type == FILTER_ALL:
		return owned
	var result: PackedStringArray = []
	for card_id: String in owned:
		if cards().fits(card_id, slot_type):
			result.append(card_id)
	return result


## 一張卡的總張數（收藏 + 鑲嵌中）。
func total_of(card_id: String) -> int:
	return CardSockets.count(account, card_id) + CardSockets.socketed_count(account, card_id)


func refresh() -> void:
	if catalog == null or cards() == null:
		return
	var owned: PackedStringArray = CardSockets.owned_ids(account, cards())
	var total: int = 0
	for card_id: String in owned:
		total += total_of(card_id)
	summary_label.text = tr("UI_CARD_PAGE_SUMMARY") % [owned.size(), total]
	for slot_type: String in filter_buttons:
		var count: int = 0
		for card_id: String in listed_ids(owned, slot_type):
			count += total_of(card_id)
		var tab_name: String = (
			tr("UI_GEAR_FILTER_ALL") if slot_type == FILTER_ALL else GearText.slot_name(slot_type)
		)
		filter_buttons[slot_type].text = tr("UI_CARD_PAGE_TAB") % [tab_name, count]
		filter_buttons[slot_type].set_pressed_no_signal(slot_type == filter_slot)
	var listed: PackedStringArray = listed_ids(owned, filter_slot)
	if not selected_card.is_empty() and not listed.has(selected_card):
		selected_card = ""
	_rebuild_cards(listed, owned.is_empty())
	_refresh_detail()


## 卡片的來源怪物（找不到時空字典，不報錯：舊存檔可能留著已刪除的怪物的卡）。
static func source_monster(card_id: String) -> Dictionary:
	var monster_id: String = GearDrops.card_monster(card_id)
	for monster: Dictionary in GameData.monsters:
		if str(monster.get("id", "")) == monster_id:
			return monster
	return {}


## 右欄卡片旁的文字（沒選卡時是提示）；效果與可插部位在卡片背面。
func detail_text(card_id: String) -> String:
	if card_id.is_empty():
		return tr("UI_CARD_PAGE_PICK")
	var lines: PackedStringArray = [
		(
			tr("UI_CARD_PAGE_COUNTS")
			% [CardSockets.count(account, card_id), CardSockets.socketed_count(account, card_id)]
		),
	]
	var holders: Array[Dictionary] = CardSockets.holders(account, card_id)
	if holders.is_empty():
		lines.append(tr("UI_CARD_PAGE_NOT_SOCKETED"))
	else:
		lines.append(tr("UI_CARD_PAGE_HOLDERS"))
		for item: Dictionary in holders:
			lines.append(tr("UI_CARD_PAGE_HOLDER_ROW") % [GearText.name_of(item), _where(item)])
	return "\n".join(lines)


## 裝備在哪裡：這個角色穿著的寫欄位、別的角色穿著的寫角色名，其他寫倉庫。
func _where(item: Dictionary) -> String:
	var uid: int = int(item.get(GearItem.KEY_UID, 0))
	var worn_slot: String = GearLoadout.slot_of_uid(character, uid)
	if not worn_slot.is_empty():
		return tr("UI_CARD_PAGE_WORN") % GearText.equip_slot_name(worn_slot)
	if worn_by_others.has(uid):
		return tr("UI_CARD_PAGE_WORN_BY") % str(worn_by_others[uid])
	return tr("UI_CARD_PAGE_IN_STORAGE")


func _refresh_detail() -> void:
	var shown: bool = not selected_card.is_empty()
	card_face.visible = shown
	flip_hint.visible = shown
	if shown and card_face.card_id != selected_card:
		card_face.show_card(
			selected_card,
			cards(),
			source_monster(selected_card),
			GameData.balance.get("elements", {})
		)
	if not shown:
		card_face.card_id = ""
	detail_label.text = detail_text(selected_card)
	detail_label.add_theme_color_override(
		"font_color", NOTE_COLOR if selected_card.is_empty() else FrontTheme.FONT_COLOR
	)


func _rebuild_cards(listed: PackedStringArray, nothing_owned: bool) -> void:
	_clear(card_box)
	card_buttons.clear()
	if listed.is_empty():
		var empty: Label = _label(card_box, ROW_FONT_SIZE)
		empty.text = tr("UI_CARD_PAGE_EMPTY" if nothing_owned else "UI_CARD_PAGE_EMPTY_SLOT")
		empty.add_theme_color_override("font_color", NOTE_COLOR)
		return
	for card_id: String in listed:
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


func _build_filters() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var filters: Array[String] = [FILTER_ALL]
	filters.append_array(Array(GearSlots.SLOT_TYPES))
	for slot_type: String in filters:
		var button: Button = Button.new()
		button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = FILTER_SIZE
		button.add_theme_font_size_override("font_size", ROW_FONT_SIZE)
		button.pressed.connect(set_filter.bind(slot_type))
		row.add_child(button)
		filter_buttons[slot_type] = button
	return row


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
