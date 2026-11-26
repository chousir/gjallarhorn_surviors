class_name SocketStrip
extends VBoxContainer
## 裝備頁「已裝備」格裡的卡片插槽：每一格一個按鈕。點空的那格，下方列出收藏中的卡（每種一列、附張數），
## 點一張就鑲進去（insert_requested）；點已鑲的那格就卸下、卡片回到收藏（remove_requested）。
## 可插哪些卡這裡不分部位（全部列出）。

signal insert_requested(slot_index: int, card_id: String)
signal remove_requested(slot_index: int)

const SOCKET_SIZE: Vector2 = Vector2(250.0, 46.0)
const CARD_ROW_SIZE: Vector2 = Vector2(500.0, 44.0)
const PICKER_HEIGHT: float = 180.0
const FONT_SIZE: int = 20
const NOTE_COLOR: Color = Color(0.65, 0.66, 0.7)

var sockets_box: HFlowContainer
var picker: VBoxContainer
var picker_hint: Label
var picker_list: VBoxContainer
## 每一格的按鈕（依插槽順序）、挑卡清單的卡片 ID → 按鈕（情境點選用）。
var socket_buttons: Array[Button] = []
var card_buttons: Dictionary[String, Button] = {}
## 正在挑卡的那一格（-1 = 沒有）。
var picking_index: int = -1


func _init() -> void:
	add_theme_constant_override("separation", 6)
	sockets_box = HFlowContainer.new()
	sockets_box.add_theme_constant_override("h_separation", 8)
	sockets_box.add_theme_constant_override("v_separation", 6)
	add_child(sockets_box)
	picker = VBoxContainer.new()
	picker.add_theme_constant_override("separation", 4)
	add_child(picker)
	picker_hint = EquipmentPage._label(picker, FONT_SIZE)
	picker_hint.add_theme_color_override("font_color", NOTE_COLOR)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(CARD_ROW_SIZE.x, PICKER_HEIGHT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	picker.add_child(scroll)
	picker_list = VBoxContainer.new()
	picker_list.add_theme_constant_override("separation", 4)
	scroll.add_child(picker_list)


## 顯示 item 的插槽（item 空的或沒有插槽時整條隱藏）；換了裝備時收起挑卡清單。
func show_item(item: Dictionary, account: Dictionary, cards: CardCatalog) -> void:
	var sockets: PackedStringArray = CardSockets.slots(item)
	visible = not sockets.is_empty()
	if picking_index >= sockets.size() or picking_index < 0:
		picking_index = -1
	elif not sockets[picking_index].is_empty():
		picking_index = -1
	GearDetailBox._clear(sockets_box)
	socket_buttons.clear()
	for k: int in sockets.size():
		var card_id: String = sockets[k]
		var button: Button = Button.new()
		button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		button.focus_mode = Control.FOCUS_NONE
		button.toggle_mode = true
		button.custom_minimum_size = SOCKET_SIZE
		button.add_theme_font_size_override("font_size", FONT_SIZE)
		button.clip_text = true
		if card_id.is_empty():
			button.text = tr("UI_GEAR_SOCKET_EMPTY")
			button.set_pressed_no_signal(k == picking_index)
			button.pressed.connect(_on_empty_pressed.bind(k, item, account, cards))
		else:
			button.text = CardText.name_of(card_id)
			button.tooltip_text = tr("UI_GEAR_SOCKET_REMOVE_TIP")
			EquipmentPage._set_font_color(button, LootText.CARD_COLOR)
			button.pressed.connect(remove_requested.emit.bind(k))
		sockets_box.add_child(button)
		socket_buttons.append(button)
	_show_picker(account, cards)


func _on_empty_pressed(
	slot_index: int, item: Dictionary, account: Dictionary, cards: CardCatalog
) -> void:
	picking_index = -1 if picking_index == slot_index else slot_index
	show_item(item, account, cards)


func _show_picker(account: Dictionary, cards: CardCatalog) -> void:
	picker.visible = picking_index >= 0
	GearDetailBox._clear(picker_list)
	card_buttons.clear()
	if picking_index < 0 or cards == null:
		return
	var owned: PackedStringArray = []
	for card_id: String in cards.ids():
		if CardSockets.count(account, card_id) > 0:
			owned.append(card_id)
	picker_hint.text = (
		tr("UI_GEAR_SOCKET_PICK") if not owned.is_empty() else tr("UI_GEAR_SOCKET_NONE")
	)
	for card_id: String in owned:
		var button: Button = Button.new()
		button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		button.focus_mode = Control.FOCUS_NONE
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size = CARD_ROW_SIZE
		button.add_theme_font_size_override("font_size", FONT_SIZE)
		button.text = (
			tr("UI_GEAR_SOCKET_CARD_ROW")
			% [CardText.name_of(card_id), CardSockets.count(account, card_id)]
		)
		button.tooltip_text = CardText.effect_summary(card_id, cards)
		button.pressed.connect(insert_requested.emit.bind(picking_index, card_id))
		picker_list.add_child(button)
		card_buttons[card_id] = button
