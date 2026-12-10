class_name TraderPanel
extends Control
## 侏儒行商的視窗（S1.10-02～04、SX-11）。灰盒版面，結構參考 _reference 的行商畫面（只參考版面）：
## - 上方：標題、右上的碎銀與盟約印記；分頁「販賣」「購買」。
## - 販賣頁：分類標籤（全部 + S1.10-02 的 8 類，數字是可以賣的件數），一鍵標記「低於某品質」，物品格子：
##   點一下裝備 = 標記／取消；卡片每點一下多標記一張（到收藏的張數後再點歸零），右鍵減一張。穿著中（自己或
##   別的角色）與初始裝備鎖定（S1.10-03）。下方是這次會取得的碎銀與盟約印記（S1.10-04），「販賣」先跳確認視窗，
##   列出賣什麼、拿到什麼、鑲在裝備上會先卸下放回收藏的卡片；確定後成交。
## - 購買頁：行商有賣的礦石（OreSale.is_for_sale），持有個數，買 1 個或 bulk_count 個（碎銀不足、超過當天的
##   限購時按鈕停用）；限購的礦石寫出今天還能買幾個。
## 規則與帳號檔的修改在 Trader；這裡只顯示。成交或購買後發 changed（Hub 存檔、更新左上的碎銀）。
## Esc 由 Hub 轉交 close()（確認視窗開著時先關確認視窗）。

signal changed

const PAGE_SELL: String = "sell"
const PAGE_BUY: String = "buy"
const PANEL_WIDTH: float = 1520.0
const GRID_SIZE: Vector2 = Vector2(1440.0, 470.0)
const GRID_COLUMNS: int = 4
const TILE_SIZE: Vector2 = Vector2(348.0, 112.0)
const ORE_ROW_HEIGHT: float = 96.0
const ORE_BUTTON_SIZE: Vector2 = Vector2(200.0, 56.0)
const TITLE_FONT_SIZE: int = 38
const TAB_FONT_SIZE: int = 26
const CATEGORY_FONT_SIZE: int = 22
const TILE_FONT_SIZE: int = 20
const ROW_FONT_SIZE: int = 24
const NOTE_FONT_SIZE: int = 20
const TOTAL_FONT_SIZE: int = 26
const BUTTON_FONT_SIZE: int = 28
const DIM_COLOR: Color = Color(0.0, 0.0, 0.0, 0.55)
const NOTE_COLOR: Color = Color(0.65, 0.66, 0.7)
## NPC 的進度台詞（SX-43）：標題列下面一行。
const LINE_FONT_SIZE: int = 22
const LINE_COLOR: Color = Color(0.85, 0.8, 0.68)
const NPC_ID: String = "npc_trader"
const LOCK_COLOR: Color = Color(0.85, 0.45, 0.4)
const MARK_COLOR: Color = Color(0.45, 0.85, 0.45)
const LOCKED_MODULATE: Color = Color(1.0, 1.0, 1.0, 0.5)
## 一鍵標記的品質選項（低於「稀有」= 標記普通與優良）；預設選第一個。
const BELOW_QUALITIES: Array[int] = [
	GearItem.QUALITY_UNCOMMON, GearItem.QUALITY_RARE, GearItem.QUALITY_EPIC
]

var trader: Trader
var account: Dictionary = {}
var character: Dictionary = {}
## 別的角色穿著中的 uid → 角色名（Session.worn_by_others）。
var worn_by_others: Dictionary = {}
var selection: TraderSelection = TraderSelection.new()
var current_page: String = PAGE_SELL
## 販賣頁的分類（Trader.CATEGORY_ALL 或 Trader.categories() 之一）。
var current_category: String = Trader.CATEGORY_ALL

var title_label: Label
## NPC 的進度台詞（HubLines；沒有台詞時隱藏）。
var line_label: Label
var currency_label: Label
var page_buttons: Dictionary[String, Button] = {}
var sell_page: VBoxContainer
var buy_page: VBoxContainer
## 分類 → 標籤按鈕（"" = 全部）。
var category_buttons: Dictionary[String, Button] = {}
var below_option: OptionButton
var mark_below_button: Button
var clear_marks_button: Button
var grid: GridContainer
## 裝備 uid → 格子；卡片 ID → 格子（情境點選用）。
var gear_tiles: Dictionary[int, Button] = {}
var card_tiles: Dictionary[String, Button] = {}
var empty_label: Label
var total_label: Label
var sell_button: Button
var close_button: Button
var message_label: Label
## 礦石 ID → 持有個數的文字；「礦石 ID:數量」→ 購買按鈕。
var ore_count_labels: Dictionary[String, Label] = {}
var ore_desc_labels: Dictionary[String, Label] = {}
var buy_buttons: Dictionary[String, Button] = {}
## 確認視窗。
var confirm_layer: Control
var confirm_label: Label
var confirm_button: Button
var cancel_button: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	add_child(_dim())
	var panel: PanelContainer = _center_panel(PANEL_WIDTH)
	add_child(panel)
	var column: VBoxContainer = _margin_column(panel, 16)
	var head: HBoxContainer = HBoxContainer.new()
	column.add_child(head)
	title_label = _label(head, TITLE_FONT_SIZE)
	title_label.text = tr("NPC_TRADER_NAME")
	title_label.add_theme_color_override("font_color", FrontTheme.GOLD_COLOR)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	currency_label = _label(head, ROW_FONT_SIZE)
	currency_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line_label = _npc_line(column)
	var tabs: HBoxContainer = HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	column.add_child(tabs)
	for page: String in [PAGE_SELL, PAGE_BUY]:
		var button: Button = _button(tabs, "UI_TRADER_PAGE_" + page.to_upper(), TAB_FONT_SIZE)
		button.toggle_mode = true
		button.custom_minimum_size = Vector2(180.0, 52.0)
		button.pressed.connect(select_page.bind(page))
		page_buttons[page] = button
	sell_page = VBoxContainer.new()
	sell_page.add_theme_constant_override("separation", 12)
	column.add_child(sell_page)
	_build_sell_page()
	buy_page = VBoxContainer.new()
	buy_page.add_theme_constant_override("separation", 12)
	column.add_child(buy_page)
	_build_buy_page()
	message_label = _label(column, NOTE_FONT_SIZE)
	message_label.add_theme_color_override("font_color", FrontTheme.GOLD_COLOR)
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_theme_constant_override("separation", 16)
	column.add_child(buttons)
	close_button = _button(buttons, "UI_HUB_CLOSE", BUTTON_FONT_SIZE)
	close_button.custom_minimum_size = Vector2(200.0, 60.0)
	close_button.pressed.connect(close)
	sell_button = _button(buttons, "UI_TRADER_SELL", BUTTON_FONT_SIZE)
	sell_button.custom_minimum_size = Vector2(200.0, 60.0)
	sell_button.pressed.connect(request_sell)
	_build_confirm()


## 開啟（預設在販賣頁、全部分類、沒有標記）。
func open(
	shop: Trader, owner_account: Dictionary, current: Dictionary, others: Dictionary = {}
) -> void:
	trader = shop
	account = owner_account
	character = current
	worn_by_others = others
	selection.clear()
	current_category = Trader.CATEGORY_ALL
	show_npc_line(line_label, NPC_ID, account)
	message_label.text = ""
	confirm_layer.visible = false
	visible = true
	select_page(PAGE_SELL)


## Esc：確認視窗開著時只關確認視窗。
func close() -> void:
	if confirm_layer.visible:
		confirm_layer.visible = false
		return
	visible = false
	selection.clear()


func select_page(page: String) -> void:
	current_page = page
	for key: String in page_buttons:
		page_buttons[key].set_pressed_no_signal(key == page)
	sell_page.visible = page == PAGE_SELL
	buy_page.visible = page == PAGE_BUY
	sell_button.visible = page == PAGE_SELL
	message_label.text = ""
	refresh()


func select_category(category: String) -> void:
	current_category = category
	refresh()


## 點一下裝備：標記／取消（鎖定的不動）。
func toggle_gear(uid: int) -> void:
	var item: Dictionary = GearLoadout.find(account, uid)
	if item.is_empty() or Trader.lock_reason(item, character, worn_by_others) != Trader.LOCK_NONE:
		refresh()
		return
	selection.toggle_gear(uid)
	refresh()


## 點一下卡片：多標記一張（到收藏的張數後再點歸零）。
func click_card(card_id: String) -> void:
	selection.click_card(card_id, CardSockets.count(account, card_id))
	refresh()


## 右鍵：少標記一張。
func unclick_card(card_id: String) -> void:
	selection.unclick_card(card_id)
	refresh()


## 一鍵標記低於選取品質的裝備。回傳新標記的件數。
func mark_below() -> int:
	var below: int = BELOW_QUALITIES[maxi(0, below_option.selected)]
	var added: int = trader.mark_below_quality(selection, account, character, worn_by_others, below)
	refresh()
	return added


func clear_marks() -> void:
	selection.clear()
	refresh()


## 「販賣」：有東西可賣時跳出確認視窗。
func request_sell() -> void:
	var summary: Dictionary = trader.totals(selection, account, character, worn_by_others)
	if _sold_count(summary) <= 0:
		return
	confirm_label.text = _confirm_text(summary)
	confirm_layer.visible = true


## 確認後成交。回傳摘要（Trader.sell）。
func confirm_sell() -> Dictionary:
	confirm_layer.visible = false
	var summary: Dictionary = trader.sell(selection, account, character, worn_by_others)
	message_label.text = (
		tr("UI_TRADER_SOLD") % [int(summary[Trader.KEY_SILVER]), int(summary[Trader.KEY_MARKS])]
	)
	changed.emit()
	refresh()
	return summary


## 買礦石。回傳 Trader.OK 或 DENY_*。
func buy(ore_id: String, count: int) -> String:
	var reason: String = trader.buy(account, ore_id, count)
	if reason == Trader.OK:
		message_label.text = (
			tr("UI_TRADER_BOUGHT")
			% [tr(ore_name_key(ore_id)), count, trader.ore_price(ore_id) * count]
		)
		changed.emit()
	else:
		message_label.text = tr("UI_TRADER_DENY_" + reason.to_upper())
	refresh()
	return reason


func refresh() -> void:
	if trader == null:
		return
	currency_label.text = (
		tr("UI_HUB_FRAME_CURRENCY")
		% [int(account.get(Trader.KEY_SILVER, 0)), int(account.get(Trader.KEY_MARKS, 0))]
	)
	if current_page == PAGE_SELL:
		_refresh_sell()
	else:
		_refresh_buy()


# ---- 販賣頁 ----


func _build_sell_page() -> void:
	var categories: HBoxContainer = HBoxContainer.new()
	categories.add_theme_constant_override("separation", 6)
	sell_page.add_child(categories)
	var keys: Array[String] = [Trader.CATEGORY_ALL]
	for category: String in Trader.categories():
		keys.append(category)
	for category: String in keys:
		var button: Button = _button(categories, "", CATEGORY_FONT_SIZE)
		button.toggle_mode = true
		button.custom_minimum_size = Vector2(0.0, 46.0)
		button.pressed.connect(select_category.bind(category))
		category_buttons[category] = button
	var quick: HBoxContainer = HBoxContainer.new()
	quick.add_theme_constant_override("separation", 10)
	sell_page.add_child(quick)
	var quick_label: Label = _label(quick, NOTE_FONT_SIZE)
	quick_label.text = tr("UI_TRADER_MARK_BELOW_LABEL")
	quick_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	below_option = OptionButton.new()
	below_option.focus_mode = Control.FOCUS_NONE
	below_option.add_theme_font_size_override("font_size", NOTE_FONT_SIZE)
	below_option.custom_minimum_size = Vector2(150.0, 44.0)
	for quality: int in BELOW_QUALITIES:
		below_option.add_item(tr(GearItem.QUALITY_TEXT_IDS[quality]))
	below_option.select(1)
	quick.add_child(below_option)
	mark_below_button = _button(quick, "UI_TRADER_MARK_BELOW", NOTE_FONT_SIZE)
	mark_below_button.custom_minimum_size = Vector2(0.0, 44.0)
	mark_below_button.pressed.connect(func() -> void: mark_below())
	clear_marks_button = _button(quick, "UI_TRADER_CLEAR_MARKS", NOTE_FONT_SIZE)
	clear_marks_button.custom_minimum_size = Vector2(0.0, 44.0)
	clear_marks_button.pressed.connect(clear_marks)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.custom_minimum_size = GRID_SIZE
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sell_page.add_child(scroll)
	var holder: VBoxContainer = VBoxContainer.new()
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(holder)
	grid = GridContainer.new()
	grid.columns = GRID_COLUMNS
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	holder.add_child(grid)
	empty_label = _label(holder, ROW_FONT_SIZE)
	empty_label.add_theme_color_override("font_color", NOTE_COLOR)
	var rule: Label = _label(sell_page, NOTE_FONT_SIZE)
	rule.text = tr("UI_TRADER_SELL_RULE")
	rule.add_theme_color_override("font_color", NOTE_COLOR)
	rule.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rule.custom_minimum_size = Vector2(GRID_SIZE.x, 0.0)
	total_label = _label(sell_page, TOTAL_FONT_SIZE)


func _refresh_sell() -> void:
	for category: String in category_buttons:
		var button: Button = category_buttons[category]
		var count: int = trader.sellable_count(account, character, worn_by_others, category)
		var name_key: String = (
			"UI_TRADER_CATEGORY_ALL"
			if category == Trader.CATEGORY_ALL
			else (
				"UI_TRADER_CATEGORY_CARD"
				if category == Trader.CATEGORY_CARD
				else "GEAR_SLOT_" + category.to_upper()
			)
		)
		button.text = "%s %d" % [tr(name_key), count]
		button.set_pressed_no_signal(category == current_category)
		button.modulate = (
			Color.WHITE if count > 0 or category == current_category else LOCKED_MODULATE
		)
	_rebuild_grid()
	var summary: Dictionary = trader.totals(selection, account, character, worn_by_others)
	total_label.text = (
		tr("UI_TRADER_TOTAL")
		% [
			int(summary[Trader.KEY_GEAR_COUNT]),
			int(summary[Trader.KEY_CARD_COUNT]),
			int(summary[Trader.KEY_SILVER]),
			int(summary[Trader.KEY_MARKS]),
		]
	)
	total_label.add_theme_color_override(
		"font_color", FrontTheme.GOLD_COLOR if _sold_count(summary) > 0 else NOTE_COLOR
	)
	sell_button.disabled = _sold_count(summary) <= 0
	clear_marks_button.disabled = selection.is_empty()


func _rebuild_grid() -> void:
	CardsPage._clear(grid)
	gear_tiles.clear()
	card_tiles.clear()
	for item: Dictionary in trader.sale_gear(account, character, current_category):
		_gear_tile(item)
	if current_category == Trader.CATEGORY_ALL or current_category == Trader.CATEGORY_CARD:
		for card_id: String in trader.sale_cards(account):
			_card_tile(card_id)
	empty_label.visible = grid.get_child_count() == 0
	empty_label.text = tr("UI_TRADER_EMPTY")


func _gear_tile(item: Dictionary) -> void:
	var uid: int = int(item.get(GearItem.KEY_UID, 0))
	var lock: String = Trader.lock_reason(item, character, worn_by_others)
	var marked: bool = selection.is_gear_marked(uid) and lock == Trader.LOCK_NONE
	var button: Button = _tile()
	var socketed: PackedStringArray = []
	for card_id: String in CardSockets.slots(item):
		if not card_id.is_empty():
			socketed.append(CardText.name_of(card_id))
	var lines: PackedStringArray = [
		GearText.name_of(item),
		(
			GearText.summary(item, trader.catalog)
			+ _refine_text(item)
			+ (tr("UI_TRADER_TILE_SOCKETED") % socketed.size() if not socketed.is_empty() else "")
		),
	]
	if lock != Trader.LOCK_NONE:
		lines.append(_lock_text(lock, uid))
		button.modulate = LOCKED_MODULATE
		EquipmentPage._set_font_color(button, LOCK_COLOR)
	else:
		lines.append(
			(
				(tr("UI_TRADER_MARKED") + "　" if marked else "")
				+ tr("UI_TRADER_PRICE") % [trader.gear_silver(item), trader.gear_marks(item)]
			)
		)
		EquipmentPage._set_font_color(button, GearText.color_of(item))
	button.text = "\n".join(lines)
	button.set_pressed_no_signal(marked)
	var tip: PackedStringArray = GearText.detail_lines(item, trader.catalog)
	if not socketed.is_empty():
		tip.append(tr("UI_TRADER_TILE_CARDS") % "、".join(socketed))
	button.tooltip_text = "\n".join(tip)
	button.pressed.connect(toggle_gear.bind(uid))
	grid.add_child(button)
	gear_tiles[uid] = button


func _card_tile(card_id: String) -> void:
	var have: int = CardSockets.count(account, card_id)
	var marked: int = mini(selection.card_count(card_id), have)
	var button: Button = _tile()
	button.text = (
		"\n"
		. join(
			PackedStringArray(
				[
					CardText.name_of(card_id),
					tr("UI_TRADER_CARD_COUNT") % [have, marked],
					(
						tr("UI_TRADER_PRICE_EACH")
						% [trader.card_silver(card_id), trader.card_marks(card_id)]
					),
				]
			)
		)
	)
	EquipmentPage._set_font_color(button, LootText.CARD_COLOR)
	button.set_pressed_no_signal(marked > 0)
	button.tooltip_text = (
		CardText.effect_summary(card_id, trader.catalog.cards) + "\n" + tr("UI_TRADER_CARD_TIP")
	)
	button.pressed.connect(click_card.bind(card_id))
	button.gui_input.connect(_on_card_input.bind(card_id))
	grid.add_child(button)
	card_tiles[card_id] = button


func _on_card_input(event: InputEvent, card_id: String) -> void:
	var mouse: InputEventMouseButton = event as InputEventMouseButton
	if mouse != null and mouse.pressed and mouse.button_index == MOUSE_BUTTON_RIGHT:
		unclick_card(card_id)
		accept_event()


func _lock_text(lock: String, uid: int) -> String:
	if lock == Trader.LOCK_WORN_BY_OTHER:
		return tr("UI_TRADER_LOCK_WORN_BY_OTHER") % str(worn_by_others.get(uid, ""))
	return tr("UI_TRADER_LOCK_" + lock.to_upper())


static func _refine_text(item: Dictionary) -> String:
	var level: int = GearItem.refine(item)
	return "　+%d" % level if level > 0 else ""


func _confirm_text(summary: Dictionary) -> String:
	var lines: PackedStringArray = [
		(
			tr("UI_TRADER_CONFIRM_BODY")
			% [
				int(summary[Trader.KEY_GEAR_COUNT]),
				int(summary[Trader.KEY_CARD_COUNT]),
				int(summary[Trader.KEY_SILVER]),
				int(summary[Trader.KEY_MARKS]),
			]
		)
	]
	var returned: Dictionary = trader.socketed_in_marked(
		selection, account, character, worn_by_others
	)
	if not returned.is_empty():
		var names: PackedStringArray = []
		for card_id: String in returned:
			names.append("%s ×%d" % [CardText.name_of(card_id), int(returned[card_id])])
		lines.append(tr("UI_TRADER_CONFIRM_CARDS") % "、".join(names))
	return "\n\n".join(lines)


static func _sold_count(summary: Dictionary) -> int:
	return int(summary[Trader.KEY_GEAR_COUNT]) + int(summary[Trader.KEY_CARD_COUNT])


# ---- 購買頁 ----


func _build_buy_page() -> void:
	var intro: Label = _label(buy_page, NOTE_FONT_SIZE)
	intro.text = tr("UI_TRADER_BUY_INTRO")
	intro.add_theme_color_override("font_color", NOTE_COLOR)
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.custom_minimum_size = Vector2(GRID_SIZE.x, 0.0)
	var list: VBoxContainer = VBoxContainer.new()
	list.add_theme_constant_override("separation", 10)
	list.custom_minimum_size = Vector2(GRID_SIZE.x, GRID_SIZE.y)
	buy_page.add_child(list)
	# 介面在 open 之前就建好（還沒有 Trader），直接讀資料。
	for entry: Variant in GameData.ores.get("ores", []):
		if entry is Dictionary and OreSale.is_for_sale(entry):
			_ore_row(list, str((entry as Dictionary).get("id", "")))


func _ore_row(parent: Control, ore_id: String) -> void:
	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(0.0, ORE_ROW_HEIGHT)
	parent.add_child(panel)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	panel.add_child(row)
	var text: VBoxContainer = VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(text)
	var name_label: Label = _label(text, ROW_FONT_SIZE)
	name_label.text = tr(ore_name_key(ore_id))
	name_label.add_theme_color_override("font_color", FrontTheme.GOLD_COLOR)
	var desc: Label = _label(text, NOTE_FONT_SIZE)
	desc.add_theme_color_override("font_color", NOTE_COLOR)
	ore_desc_labels[ore_id] = desc
	var count_label: Label = _label(row, ROW_FONT_SIZE)
	count_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ore_count_labels[ore_id] = count_label
	for count: int in [1, -1]:
		var button: Button = _button(row, "", ROW_FONT_SIZE)
		button.custom_minimum_size = ORE_BUTTON_SIZE
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		button.set_meta("ore", ore_id)
		button.set_meta("bulk", count < 0)
		button.pressed.connect(_on_buy_pressed.bind(button))
		buy_buttons["%s:%s" % [ore_id, "bulk" if count < 0 else "1"]] = button


func _refresh_buy() -> void:
	var today: String = OreSale.today()
	for key: String in buy_buttons:
		var button: Button = buy_buttons[key]
		var ore_id: String = str(button.get_meta("ore"))
		var count: int = trader.bulk_count() if bool(button.get_meta("bulk")) else 1
		button.text = tr("UI_TRADER_BUY_BUTTON") % [count, trader.ore_price(ore_id) * count]
		button.disabled = trader.check_buy(account, ore_id, count, today) != Trader.OK
	for ore_id: String in ore_count_labels:
		ore_count_labels[ore_id].text = (
			tr("UI_TRADER_ORE_OWNED") % Trader.ore_count(account, ore_id)
		)
		var ore: Dictionary = trader.ore(ore_id)
		ore_desc_labels[ore_id].text = (
			(
				tr("UI_TRADER_ORE_RANGE")
				% [int(ore.get("refine_min", 0)), int(ore.get("refine_max", 0))]
			)
			+ "　"
			+ tr(ore_desc_key(ore_id))
		)
		var limit: int = OreSale.daily_limit(ore)
		if limit > 0:
			ore_desc_labels[ore_id].text += (
				"\n"
				+ tr("UI_TRADER_ORE_DAILY") % [limit, OreSale.remaining_on(account, ore, today)]
			)


func _on_buy_pressed(button: Button) -> void:
	var ore_id: String = str(button.get_meta("ore"))
	buy(ore_id, trader.bulk_count() if bool(button.get_meta("bulk")) else 1)


## 礦石名稱的翻譯 ID。
static func ore_name_key(ore_id: String) -> String:
	return ore_id.to_upper() + "_NAME"


## 礦石說明的翻譯 ID。
static func ore_desc_key(ore_id: String) -> String:
	return ore_id.to_upper() + "_DESC"


# ---- 確認視窗 ----


func _build_confirm() -> void:
	confirm_layer = Control.new()
	confirm_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	confirm_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	confirm_layer.visible = false
	add_child(confirm_layer)
	confirm_layer.add_child(_dim())
	var panel: PanelContainer = _center_panel(820.0)
	confirm_layer.add_child(panel)
	var column: VBoxContainer = _margin_column(panel, 24)
	var title: Label = _label(column, TITLE_FONT_SIZE)
	title.text = tr("UI_TRADER_CONFIRM_TITLE")
	title.add_theme_color_override("font_color", FrontTheme.GOLD_COLOR)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	confirm_label = _label(column, ROW_FONT_SIZE)
	confirm_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	confirm_label.custom_minimum_size = Vector2(740.0, 0.0)
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 24)
	column.add_child(buttons)
	cancel_button = _button(buttons, "UI_TRADER_CONFIRM_CANCEL", BUTTON_FONT_SIZE)
	cancel_button.custom_minimum_size = Vector2(220.0, 60.0)
	cancel_button.pressed.connect(close)
	confirm_button = _button(buttons, "UI_TRADER_CONFIRM_OK", BUTTON_FONT_SIZE)
	confirm_button.custom_minimum_size = Vector2(220.0, 60.0)
	confirm_button.pressed.connect(func() -> void: confirm_sell())


# ---- 元件 ----


func _tile() -> Button:
	var button: Button = Button.new()
	button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	button.toggle_mode = true
	button.focus_mode = Control.FOCUS_NONE
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size = TILE_SIZE
	button.clip_text = true
	button.add_theme_font_size_override("font_size", TILE_FONT_SIZE)
	return button


static func _dim() -> ColorRect:
	var dim: ColorRect = ColorRect.new()
	dim.color = DIM_COLOR
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return dim


static func _center_panel(width: float) -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.custom_minimum_size = Vector2(width, 0.0)
	# 不透明：3D 名牌（不做深度測試）會透出來。
	panel.add_theme_stylebox_override("panel", FrontTheme.panel_box(true))
	return panel


static func _margin_column(panel: PanelContainer, separation: int) -> VBoxContainer:
	var margin: MarginContainer = MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 32)
	panel.add_child(margin)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", separation)
	margin.add_child(column)
	return column


static func _button(parent: Control, key: String, font_size: int) -> Button:
	var button: Button = Button.new()
	button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	button.focus_mode = Control.FOCUS_NONE
	if not key.is_empty():
		button.text = TranslationServer.translate(key)
	button.add_theme_font_size_override("font_size", font_size)
	parent.add_child(button)
	return button


## 標題列下面那一行台詞（灰盒：淡金色、會換行）。
static func _npc_line(parent: Control) -> Label:
	var label: Label = _label(parent, LINE_FONT_SIZE)
	label.add_theme_color_override("font_color", LINE_COLOR)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


## 依帳號的進度換上這位 NPC 現在的台詞（HubLines）；沒有台詞時隱藏。
static func show_npc_line(label: Label, npc_id: String, account: Dictionary) -> void:
	var key: String = HubLines.line_for(GameData.hub, npc_id, account)
	label.text = TranslationServer.translate(key) if not key.is_empty() else ""
	label.visible = not key.is_empty()


static func _label(parent: Control, font_size: int) -> Label:
	var label: Label = Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label
