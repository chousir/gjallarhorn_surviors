class_name SmithPanel
extends Control
## 符文鐵匠的視窗（WP5.6；S1.9-06、SX-11、S1.10-05）。灰盒版面，結構照 TraderPanel：
## - 上方：標題、右上的碎銀與盟約印記；分頁「武器」「防具」「全部」（S1.10-05）。
## - 左邊：可精煉的裝備格子（初始裝備不列；別的角色穿著中、已到上限的鎖定）。點一下選取。
## - 右邊：目前等級 → 目標等級、成功率、消耗的礦石與碎銀（持有幾個）、失敗的後果；下方是成功後的樣子與
##   數值比較（只列會變的：戰備值與基礎數值）與這件裝備的詳細資料（GearDetailBox）。
## - 「精煉」：沒有選取或不能精煉時停用（S1.10-05）。會失敗的（+5 起）先跳二次確認，列出會失去的裝備、卡片
##   與穿著中的欄位（S1.9-06、SX-11）；+1～+4 直接精煉。
## - 成功與失敗的回饋（灰盒）：全畫面閃一下金色／紅色 + 中央大字；失敗時面板晃動。
## 規則與帳號檔的修改在 Smith；這裡只顯示。精煉後發 changed（Hub 存帳號檔與角色檔、更新左上的碎銀）。
## Esc 由 Hub 轉交 close()（確認視窗開著時先關確認視窗）。

signal changed

const PANEL_WIDTH: float = 1520.0
const GRID_SIZE: Vector2 = Vector2(860.0, 600.0)
const GRID_COLUMNS: int = 2
const TILE_SIZE: Vector2 = Vector2(414.0, 112.0)
const DETAIL_HEIGHT: float = 250.0
const TITLE_FONT_SIZE: int = 38
const TAB_FONT_SIZE: int = 26
const TILE_FONT_SIZE: int = 20
const ROW_FONT_SIZE: int = 24
const LEVEL_FONT_SIZE: int = 34
const NOTE_FONT_SIZE: int = 20
const BUTTON_FONT_SIZE: int = 28
const FEEDBACK_FONT_SIZE: int = 64
const DIM_COLOR: Color = Color(0.0, 0.0, 0.0, 0.55)
const NOTE_COLOR: Color = Color(0.65, 0.66, 0.7)
const LOCK_COLOR: Color = Color(0.85, 0.45, 0.4)
const DANGER_COLOR: Color = Color(0.95, 0.4, 0.35)
const SAFE_COLOR: Color = Color(0.45, 0.85, 0.45)
const LOCKED_MODULATE: Color = Color(1.0, 1.0, 1.0, 0.5)
const SUCCESS_FLASH: Color = Color(1.0, 0.82, 0.38, 0.4)
const FAIL_FLASH: Color = Color(0.85, 0.12, 0.08, 0.45)
const FLASH_TIME: float = 0.8
const FEEDBACK_HOLD: float = 1.2
const FEEDBACK_FADE: float = 0.5
const SHAKE_OFFSET: float = 18.0
const SHAKE_STEPS: int = 6
const SHAKE_STEP_TIME: float = 0.045

var smith: Smith
var account: Dictionary = {}
var character: Dictionary = {}
## 別的角色穿著中的 uid → 角色名（Session.worn_by_others）。
var worn_by_others: Dictionary = {}
## 擲成功率用（情境換成固定種子）。
var rng: Rng = Rng.new()
var current_tab: String = Smith.CATEGORY_WEAPON
## 選取的裝備 uid（0 = 沒有）。
var selected_uid: int = 0
## 最近一次精煉的結果（Smith.refine 的回傳值；情境與測試讀）。
var last_result: Dictionary = {}

var title_label: Label
var currency_label: Label
var tab_buttons: Dictionary[String, Button] = {}
var grid: GridContainer
## 裝備 uid → 格子（情境點選用）。
var gear_tiles: Dictionary[int, Button] = {}
var empty_label: Label
var level_label: Label
var rate_label: Label
var ore_label: Label
var silver_label: Label
var risk_label: Label
## 不能精煉的原因（礦石不足等；可以精煉時隱藏）。
var deny_label: Label
## 成功後會改變的數值（戰備值、基礎數值）：標題 + 每列「名稱、目前、→、成功後、升降」。
var compare_title: Label
var compare_grid: GridContainer
## 數值 ID → 升降文字（情境讀）。
var compare_deltas: Dictionary[String, Label] = {}
## 目前這件裝備的詳細資料。
var detail: GearDetailBox
var message_label: Label
var refine_button: Button
var close_button: Button
## 二次確認視窗。
var confirm_layer: Control
var confirm_label: Label
var confirm_button: Button
var cancel_button: Button
## 回饋演出。
var feedback_flash: ColorRect
var feedback_label: Label

var _panel: PanelContainer
var _feedback_tween: Tween
var _shake_tween: Tween
## 晃動前面板的位置（中途停止時放回去）。
var _panel_origin: Vector2 = Vector2.ZERO


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	add_child(TraderPanel._dim())
	_panel = TraderPanel._center_panel(PANEL_WIDTH)
	add_child(_panel)
	var column: VBoxContainer = TraderPanel._margin_column(_panel, 14)
	var head: HBoxContainer = HBoxContainer.new()
	column.add_child(head)
	title_label = TraderPanel._label(head, TITLE_FONT_SIZE)
	title_label.text = tr("NPC_SMITH_NAME")
	title_label.add_theme_color_override("font_color", FrontTheme.GOLD_COLOR)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	currency_label = TraderPanel._label(head, ROW_FONT_SIZE)
	currency_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var tabs: HBoxContainer = HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	column.add_child(tabs)
	for tab: String in Smith.TABS:
		var button: Button = TraderPanel._button(tabs, _tab_key(tab), TAB_FONT_SIZE)
		button.toggle_mode = true
		button.custom_minimum_size = Vector2(180.0, 52.0)
		button.pressed.connect(select_tab.bind(tab))
		tab_buttons[tab] = button
	var body: HBoxContainer = HBoxContainer.new()
	body.add_theme_constant_override("separation", 28)
	column.add_child(body)
	_build_grid(body)
	_build_info(body)
	var rule: Label = TraderPanel._label(column, NOTE_FONT_SIZE)
	rule.text = tr("UI_SMITH_RULE")
	rule.add_theme_color_override("font_color", NOTE_COLOR)
	rule.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rule.custom_minimum_size = Vector2(PANEL_WIDTH - 64.0, 0.0)
	message_label = TraderPanel._label(column, ROW_FONT_SIZE)
	message_label.add_theme_color_override("font_color", FrontTheme.GOLD_COLOR)
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_theme_constant_override("separation", 16)
	column.add_child(buttons)
	close_button = TraderPanel._button(buttons, "UI_HUB_CLOSE", BUTTON_FONT_SIZE)
	close_button.custom_minimum_size = Vector2(200.0, 60.0)
	close_button.pressed.connect(close)
	refine_button = TraderPanel._button(buttons, "UI_SMITH_REFINE", BUTTON_FONT_SIZE)
	refine_button.custom_minimum_size = Vector2(200.0, 60.0)
	refine_button.pressed.connect(func() -> void: request_refine())
	_build_confirm()
	_build_feedback()


## 開啟（預設在武器分頁、沒有選取）。
func open(
	forge: Smith, owner_account: Dictionary, current: Dictionary, others: Dictionary = {}
) -> void:
	smith = forge
	account = owner_account
	character = current
	worn_by_others = others
	selected_uid = 0
	last_result = {}
	message_label.text = ""
	confirm_layer.visible = false
	_stop_feedback()
	visible = true
	select_tab(Smith.CATEGORY_WEAPON)


## Esc：確認視窗開著時只關確認視窗。
func close() -> void:
	if confirm_layer.visible:
		confirm_layer.visible = false
		return
	visible = false
	selected_uid = 0
	_stop_feedback()


## 切換分頁；選取的裝備不在這一頁時取消選取。
func select_tab(tab: String) -> void:
	current_tab = tab
	if selected_uid != 0 and not _listed(selected_uid):
		selected_uid = 0
	refresh()


## 點一下裝備：選取（鎖定的不選）。
func select_item(uid: int) -> void:
	var item: Dictionary = GearLoadout.find(account, uid)
	if not item.is_empty() and smith.lock_reason(item, worn_by_others) == Smith.LOCK_NONE:
		selected_uid = uid
		message_label.text = ""
	refresh()


## 「精煉」：會失敗的先跳二次確認，+1～+4 直接精煉。回傳是否已經精煉（跳確認視窗時是 false）。
func request_refine() -> bool:
	if smith.check_refine(account, selected_uid, worn_by_others) != Smith.OK:
		refresh()
		return false
	var item: Dictionary = GearLoadout.find(account, selected_uid)
	if smith.can_fail(item):
		# 上一次的演出還在時先收掉，免得蓋住確認視窗的內文。
		_stop_feedback()
		confirm_label.text = _confirm_text(item)
		confirm_layer.visible = true
		return false
	confirm_refine()
	return true


## 確認後精煉。回傳 Smith.refine 的結果。
func confirm_refine() -> Dictionary:
	confirm_layer.visible = false
	var item: Dictionary = GearLoadout.find(account, selected_uid)
	var item_name: String = GearText.name_of(item) if not item.is_empty() else ""
	last_result = smith.refine(account, character, selected_uid, rng, worn_by_others)
	var reason: String = str(last_result[Smith.KEY_REASON])
	if reason != Smith.OK:
		message_label.text = tr("UI_SMITH_DENY_" + reason.to_upper())
		refresh()
		return last_result
	if bool(last_result[Smith.KEY_SUCCESS]):
		message_label.text = (
			tr("UI_SMITH_SUCCESS_MESSAGE") % [item_name, int(last_result[Smith.KEY_LEVEL])]
		)
		_play_feedback(true, tr("UI_SMITH_SUCCESS") % int(last_result[Smith.KEY_LEVEL]))
	else:
		selected_uid = 0
		message_label.text = _failure_message(item_name)
		_play_feedback(false, tr("UI_SMITH_FAIL"))
	changed.emit()
	refresh()
	return last_result


func refresh() -> void:
	if smith == null:
		return
	currency_label.text = (
		tr("UI_HUB_FRAME_CURRENCY")
		% [int(account.get(Trader.KEY_SILVER, 0)), int(account.get(Trader.KEY_MARKS, 0))]
	)
	for tab: String in tab_buttons:
		var count: int = smith.items(account, character, tab).size()
		tab_buttons[tab].text = "%s %d" % [tr(_tab_key(tab)), count]
		tab_buttons[tab].set_pressed_no_signal(tab == current_tab)
	_rebuild_grid()
	_refresh_info()


# ---- 格子 ----


func _build_grid(parent: Control) -> void:
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.custom_minimum_size = GRID_SIZE
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(scroll)
	var holder: VBoxContainer = VBoxContainer.new()
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(holder)
	grid = GridContainer.new()
	grid.columns = GRID_COLUMNS
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	holder.add_child(grid)
	empty_label = TraderPanel._label(holder, ROW_FONT_SIZE)
	empty_label.add_theme_color_override("font_color", NOTE_COLOR)
	empty_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	empty_label.custom_minimum_size = Vector2(GRID_SIZE.x - 20.0, 0.0)


func _rebuild_grid() -> void:
	CardsPage._clear(grid)
	gear_tiles.clear()
	for item: Dictionary in smith.items(account, character, current_tab):
		_gear_tile(item)
	empty_label.visible = grid.get_child_count() == 0
	empty_label.text = tr("UI_SMITH_EMPTY")


func _gear_tile(item: Dictionary) -> void:
	var uid: int = int(item.get(GearItem.KEY_UID, 0))
	var lock: String = smith.lock_reason(item, worn_by_others)
	var button: Button = _tile()
	var socketed: int = Smith.cards_on(item).size()
	var summary: String = GearText.summary(item, smith.catalog) + TraderPanel._refine_text(item)
	if socketed > 0:
		summary += tr("UI_TRADER_TILE_SOCKETED") % socketed
	var status: String
	if lock != Smith.LOCK_NONE:
		status = _lock_text(lock, uid)
		button.modulate = LOCKED_MODULATE
		EquipmentPage._set_font_color(button, LOCK_COLOR)
	else:
		status = (
			tr("UI_SMITH_TILE_STATUS")
			% [
				GearItem.refine(item),
				smith.target_level(item),
				GearText.number(smith.success_rate(item) * 100.0),
			]
		)
		if not GearLoadout.slot_of_uid(character, uid).is_empty():
			status += "　" + tr("UI_SMITH_WORN")
		EquipmentPage._set_font_color(button, GearText.color_of(item))
	button.text = "\n".join(PackedStringArray([GearText.name_of(item), summary, status]))
	button.set_pressed_no_signal(uid == selected_uid)
	button.tooltip_text = "\n".join(GearText.detail_lines(item, smith.catalog))
	button.pressed.connect(select_item.bind(uid))
	grid.add_child(button)
	gear_tiles[uid] = button


func _lock_text(lock: String, uid: int) -> String:
	if lock == Smith.LOCK_WORN_BY_OTHER:
		return tr("UI_SMITH_LOCK_WORN_BY_OTHER") % str(worn_by_others.get(uid, ""))
	return tr("UI_SMITH_LOCK_" + lock.to_upper())


# ---- 右邊的資訊 ----


func _build_info(parent: Control) -> void:
	var info: VBoxContainer = VBoxContainer.new()
	info.add_theme_constant_override("separation", 6)
	info.custom_minimum_size = Vector2(GearDetailBox.WIDTH, 0.0)
	parent.add_child(info)
	level_label = TraderPanel._label(info, LEVEL_FONT_SIZE)
	level_label.add_theme_color_override("font_color", FrontTheme.GOLD_COLOR)
	rate_label = TraderPanel._label(info, ROW_FONT_SIZE)
	ore_label = TraderPanel._label(info, ROW_FONT_SIZE)
	silver_label = TraderPanel._label(info, ROW_FONT_SIZE)
	risk_label = TraderPanel._label(info, NOTE_FONT_SIZE)
	risk_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	risk_label.custom_minimum_size = Vector2(GearDetailBox.WIDTH, 0.0)
	deny_label = TraderPanel._label(info, ROW_FONT_SIZE)
	deny_label.add_theme_color_override("font_color", DANGER_COLOR)
	compare_title = TraderPanel._label(info, ROW_FONT_SIZE)
	compare_title.add_theme_color_override("font_color", FrontTheme.GOLD_COLOR)
	compare_grid = GridContainer.new()
	compare_grid.columns = 5
	compare_grid.add_theme_constant_override("h_separation", 10)
	info.add_child(compare_grid)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(GearDetailBox.WIDTH + 20.0, DETAIL_HEIGHT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	info.add_child(scroll)
	detail = GearDetailBox.new()
	scroll.add_child(detail)


func _refresh_info() -> void:
	var item: Dictionary = GearLoadout.find(account, selected_uid)
	for control: Control in [rate_label, ore_label, silver_label, risk_label, compare_title]:
		control.visible = not item.is_empty()
	compare_grid.visible = not item.is_empty()
	deny_label.visible = false
	if item.is_empty():
		selected_uid = 0
		level_label.text = tr("UI_SMITH_SELECT_HINT")
		level_label.add_theme_color_override("font_color", NOTE_COLOR)
		detail.show_empty("")
		refine_button.disabled = true
		return
	level_label.add_theme_color_override("font_color", FrontTheme.GOLD_COLOR)
	level_label.text = (tr("UI_SMITH_LEVEL") % [GearItem.refine(item), smith.target_level(item)])
	var rate: float = smith.success_rate(item)
	rate_label.text = tr("UI_SMITH_RATE") % GearText.number(rate * 100.0)
	rate_label.add_theme_color_override("font_color", DANGER_COLOR if rate < 1.0 else SAFE_COLOR)
	var ore: String = smith.ore_id(item)
	var ore_have: int = Trader.ore_count(account, ore)
	var ore_need: int = smith.ore_cost(item)
	ore_label.text = (
		tr("UI_SMITH_ORE")
		% [tr(TraderPanel._ore_name_key(ore)) if not ore.is_empty() else "—", ore_need, ore_have]
	)
	ore_label.add_theme_color_override(
		"font_color", DANGER_COLOR if ore_have < ore_need else Color.WHITE
	)
	var silver_have: int = int(account.get(Trader.KEY_SILVER, 0))
	var silver_need: int = smith.silver_cost(item)
	silver_label.text = tr("UI_SMITH_SILVER") % [silver_need, silver_have]
	silver_label.add_theme_color_override(
		"font_color", DANGER_COLOR if silver_have < silver_need else Color.WHITE
	)
	risk_label.text = tr("UI_SMITH_RISK") if smith.can_fail(item) else tr("UI_SMITH_SAFE")
	risk_label.add_theme_color_override(
		"font_color", DANGER_COLOR if smith.can_fail(item) else NOTE_COLOR
	)
	_show_compare(item)
	detail.show_item(item, smith.catalog)
	var reason: String = smith.check_refine(account, selected_uid, worn_by_others)
	deny_label.visible = reason != Smith.OK
	deny_label.text = tr("UI_SMITH_DENY_" + reason.to_upper()) if reason != Smith.OK else ""
	refine_button.disabled = reason != Smith.OK


## 成功後的數值：GearBag.compare（目前 → 成功後）裡有變的列。
func _show_compare(item: Dictionary) -> void:
	CardsPage._clear(compare_grid)
	compare_deltas.clear()
	compare_title.text = tr("UI_SMITH_COMPARE_TITLE") % smith.target_level(item)
	var before_list: Array[Dictionary] = [item]
	var after_list: Array[Dictionary] = [smith.preview(item)]
	for row: Dictionary in GearBag.compare(after_list, before_list, smith.catalog):
		var stat: String = str(row[GearBag.KEY_STAT])
		var before: float = float(row[GearBag.KEY_BEFORE])
		var after: float = float(row[GearBag.KEY_AFTER])
		if absf(after - before) < GearText.EPSILON:
			continue
		var color: Color = GearText.delta_color(before, after)
		var cells: PackedStringArray = [
			GearText.stat_name(stat),
			GearText.stat_value(stat, before),
			"→",
			GearText.stat_value(stat, after),
			GearText.delta_text(stat, before, after),
		]
		for k: int in cells.size():
			var label: Label = TraderPanel._label(compare_grid, ROW_FONT_SIZE)
			label.text = cells[k]
			if k >= 3:
				label.add_theme_color_override("font_color", color)
		compare_deltas[stat] = compare_grid.get_child(compare_grid.get_child_count() - 1) as Label


# ---- 二次確認 ----


func _build_confirm() -> void:
	confirm_layer = Control.new()
	confirm_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	confirm_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	confirm_layer.visible = false
	add_child(confirm_layer)
	confirm_layer.add_child(TraderPanel._dim())
	var panel: PanelContainer = TraderPanel._center_panel(880.0)
	confirm_layer.add_child(panel)
	var column: VBoxContainer = TraderPanel._margin_column(panel, 24)
	var title: Label = TraderPanel._label(column, TITLE_FONT_SIZE)
	title.text = tr("UI_SMITH_CONFIRM_TITLE")
	title.add_theme_color_override("font_color", DANGER_COLOR)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	confirm_label = TraderPanel._label(column, ROW_FONT_SIZE)
	confirm_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	confirm_label.custom_minimum_size = Vector2(800.0, 0.0)
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 24)
	column.add_child(buttons)
	cancel_button = TraderPanel._button(buttons, "UI_SMITH_CONFIRM_CANCEL", BUTTON_FONT_SIZE)
	cancel_button.custom_minimum_size = Vector2(240.0, 60.0)
	cancel_button.pressed.connect(close)
	confirm_button = TraderPanel._button(buttons, "UI_SMITH_CONFIRM_OK", BUTTON_FONT_SIZE)
	confirm_button.custom_minimum_size = Vector2(240.0, 60.0)
	confirm_button.add_theme_color_override("font_color", DANGER_COLOR)
	confirm_button.pressed.connect(func() -> void: confirm_refine())


## 二次確認的內文：成功率、失敗時會失去的東西（裝備、卡片、穿著中的欄位）、消耗。
func _confirm_text(item: Dictionary) -> String:
	var item_name: String = GearText.name_of(item)
	var level: int = GearItem.refine(item)
	var lines: PackedStringArray = [
		(
			tr("UI_SMITH_CONFIRM_BODY")
			% [
				item_name,
				level,
				smith.target_level(item),
				GearText.number(smith.success_rate(item) * 100.0),
			]
		),
		tr("UI_SMITH_CONFIRM_LOSE"),
		tr("UI_SMITH_CONFIRM_LOSE_ITEM") % [item_name, level],
	]
	var names: PackedStringArray = []
	for card_id: String in Smith.cards_on(item):
		names.append(CardText.name_of(card_id))
	if not names.is_empty():
		lines.append(tr("UI_SMITH_CONFIRM_LOSE_CARDS") % "、".join(names))
	var slot: String = GearLoadout.slot_of_uid(character, int(item.get(GearItem.KEY_UID, 0)))
	if slot == GearSlots.WEAPON:
		lines.append(tr("UI_SMITH_CONFIRM_LOSE_WEAPON"))
	elif not slot.is_empty():
		lines.append(tr("UI_SMITH_CONFIRM_LOSE_SLOT") % GearText.equip_slot_name(slot))
	var ore: String = smith.ore_id(item)
	lines.append(
		(
			tr("UI_SMITH_CONFIRM_COST")
			% [tr(TraderPanel._ore_name_key(ore)), smith.ore_cost(item), smith.silver_cost(item)]
		)
	)
	return "\n".join(lines)


func _failure_message(item_name: String) -> String:
	var text: String = tr("UI_SMITH_FAIL_MESSAGE") % item_name
	var lost: PackedStringArray = last_result[Smith.KEY_LOST_CARDS]
	if not lost.is_empty():
		var names: PackedStringArray = []
		for card_id: String in lost:
			names.append(CardText.name_of(card_id))
		text += tr("UI_SMITH_FAIL_CARDS") % "、".join(names)
	if int(last_result[Smith.KEY_REEQUIPPED]) != 0:
		text += tr("UI_SMITH_FAIL_REEQUIPPED")
	return text


# ---- 回饋演出 ----


func _build_feedback() -> void:
	feedback_flash = ColorRect.new()
	feedback_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	feedback_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	feedback_flash.color = Color(0.0, 0.0, 0.0, 0.0)
	add_child(feedback_flash)
	feedback_label = TraderPanel._label(self, FEEDBACK_FONT_SIZE)
	feedback_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	feedback_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	feedback_label.grow_vertical = Control.GROW_DIRECTION_BOTH
	feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	feedback_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	feedback_label.add_theme_constant_override("outline_size", 14)
	feedback_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
	feedback_label.visible = false


func _play_feedback(success: bool, text: String) -> void:
	_stop_feedback()
	var flash: Color = SUCCESS_FLASH if success else FAIL_FLASH
	feedback_flash.color = flash
	feedback_label.text = text
	feedback_label.add_theme_color_override(
		"font_color", FrontTheme.GOLD_COLOR if success else DANGER_COLOR
	)
	feedback_label.modulate = Color.WHITE
	feedback_label.visible = true
	_feedback_tween = create_tween()
	_feedback_tween.tween_property(
		feedback_flash, "color", Color(flash.r, flash.g, flash.b, 0.0), FLASH_TIME
	)
	(
		_feedback_tween
		. parallel()
		. tween_property(feedback_label, "modulate:a", 0.0, FEEDBACK_FADE)
		. set_delay(FEEDBACK_HOLD)
	)
	_feedback_tween.tween_callback(func() -> void: feedback_label.visible = false)
	if not success:
		var origin: Vector2 = _panel.position
		_panel_origin = origin
		_shake_tween = create_tween()
		for k: int in SHAKE_STEPS:
			var offset: float = (
				SHAKE_OFFSET * (1.0 - float(k) / SHAKE_STEPS) * (1.0 if k % 2 == 0 else -1.0)
			)
			_shake_tween.tween_property(
				_panel, "position", origin + Vector2(offset, 0.0), SHAKE_STEP_TIME
			)
		_shake_tween.tween_property(_panel, "position", origin, SHAKE_STEP_TIME)


func _stop_feedback() -> void:
	if _feedback_tween != null and _feedback_tween.is_valid():
		_feedback_tween.kill()
	if _shake_tween != null and _shake_tween.is_valid():
		_shake_tween.kill()
		_panel.position = _panel_origin
	feedback_flash.color = Color(0.0, 0.0, 0.0, 0.0)
	feedback_label.visible = false


# ---- 元件 ----


func _listed(uid: int) -> bool:
	for item: Dictionary in smith.items(account, character, current_tab):
		if int(item.get(GearItem.KEY_UID, 0)) == uid:
			return true
	return false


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


static func _tab_key(tab: String) -> String:
	return "UI_SMITH_TAB_" + (tab.to_upper() if not tab.is_empty() else "ALL")
