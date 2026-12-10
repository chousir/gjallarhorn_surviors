class_name SkaldPanel
extends Control
## 吟遊史官的視窗（S1.10-06、S1.6-08 的局外升級）。灰盒版面，結構照 TraderPanel：
## - 上方：標題、右上的傳頌點數；分頁「強化」「成就」（成就分頁的標籤上有可領取的數量）。
## - 強化：上方一行寫兩個階段（M-42：階段一升滿的點數；階段二的點數與「鎖定／已解鎖」）。
##   五種抽選特權一列一種——名稱與說明、圓點（實心 = 目前等級、空心 = 還能升的、方框 = 階段二鎖定中的）、
##   每局次數、「升級（n 點）」按鈕（點數不夠時停用並寫原因、到階段一上限時寫「階段二鎖定」、到上限時寫「已達上限」）。
## - 成就：清單（依 data/progression/achievements.json 的順序）——名稱、條件、進度（數字 + 進度條）、點數、狀態
##   （未達成／「領取」按鈕／已領取）；下方「全部領取」。
## 規則與帳號檔的修改在 Achievements、PrivilegeShop；這裡只顯示。領取或升級後發 changed（Hub 存帳號檔）。
## Esc 由 Hub 轉交 close()。

signal changed

const NPC_ID: String = "npc_skald"
const TAB_UPGRADE: String = "upgrade"
const TAB_ACHIEVEMENTS: String = "achievements"
const TABS: PackedStringArray = [TAB_UPGRADE, TAB_ACHIEVEMENTS]
const PANEL_WIDTH: float = 1440.0
const LIST_HEIGHT: float = 600.0
const TITLE_FONT_SIZE: int = 38
const TAB_FONT_SIZE: int = 26
const NAME_FONT_SIZE: int = 28
const ROW_FONT_SIZE: int = 24
const NOTE_FONT_SIZE: int = 20
const DOT_FONT_SIZE: int = 30
const BUTTON_FONT_SIZE: int = 26
const NOTE_COLOR: Color = Color(0.65, 0.66, 0.7)
const DONE_COLOR: Color = Color(0.45, 0.85, 0.45)
const LOCKED_COLOR: Color = Color(0.55, 0.55, 0.58)
const ROW_COLOR: Color = Color(1.0, 1.0, 1.0, 0.04)
const DOT_FULL: String = "●"
const DOT_EMPTY: String = "○"
const DOT_LOCKED: String = "□"
const UPGRADE_BUTTON_SIZE: Vector2 = Vector2(260.0, 56.0)
const CLAIM_BUTTON_SIZE: Vector2 = Vector2(150.0, 48.0)
const BAR_SIZE: Vector2 = Vector2(220.0, 12.0)
## 強化頁每一列的欄寬：說明（會換行）、圓點（最多 10 個）、次數。和成就頁同寬，換分頁時面板不跳動。
const DESC_WIDTH: float = 480.0
const DOTS_WIDTH: float = 310.0
const USES_WIDTH: float = 180.0

var account: Dictionary = {}
## 平衡區段 privileges 區段。
var config: Dictionary = {}
var achievements: Achievements
var current_tab: String = TAB_UPGRADE

var title_label: Label
## NPC 的進度台詞（HubLines；沒有台詞時隱藏）。
var line_label: Label
var points_label: Label
var tab_buttons: Dictionary[String, Button] = {}
var upgrade_page: VBoxContainer
## 兩個階段的那一行。
var stage_label: Label
var achievement_page: VBoxContainer
## 特權 ID → 圓點、每局次數、升級按鈕（情境讀、點）。
var dot_labels: Dictionary[String, Label] = {}
var uses_labels: Dictionary[String, Label] = {}
var upgrade_buttons: Dictionary[String, Button] = {}
## 成就 ID → 進度文字、狀態文字、領取按鈕。
var progress_labels: Dictionary[String, Label] = {}
var state_labels: Dictionary[String, Label] = {}
var claim_buttons: Dictionary[String, Button] = {}
var summary_label: Label
var claim_all_button: Button
var message_label: Label
var close_button: Button

var _progress_bars: Dictionary[String, ProgressBar] = {}
var _name_labels: Dictionary[String, Label] = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	add_child(TraderPanel._dim())
	var panel: PanelContainer = TraderPanel._center_panel(PANEL_WIDTH)
	add_child(panel)
	var column: VBoxContainer = TraderPanel._margin_column(panel, 14)
	var head: HBoxContainer = HBoxContainer.new()
	column.add_child(head)
	title_label = TraderPanel._label(head, TITLE_FONT_SIZE)
	title_label.text = tr("NPC_SKALD_NAME")
	title_label.add_theme_color_override("font_color", FrontTheme.GOLD_COLOR)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	points_label = TraderPanel._label(head, ROW_FONT_SIZE)
	points_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line_label = TraderPanel._npc_line(column)
	var tabs: HBoxContainer = HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	column.add_child(tabs)
	for tab: String in TABS:
		var button: Button = TraderPanel._button(tabs, "", TAB_FONT_SIZE)
		button.toggle_mode = true
		button.custom_minimum_size = Vector2(240.0, 52.0)
		button.pressed.connect(select_tab.bind(tab))
		tab_buttons[tab] = button
	upgrade_page = VBoxContainer.new()
	upgrade_page.add_theme_constant_override("separation", 10)
	upgrade_page.custom_minimum_size = Vector2(0.0, LIST_HEIGHT)
	column.add_child(upgrade_page)
	_build_upgrade_page()
	achievement_page = VBoxContainer.new()
	achievement_page.add_theme_constant_override("separation", 10)
	column.add_child(achievement_page)
	message_label = TraderPanel._label(column, ROW_FONT_SIZE)
	message_label.add_theme_color_override("font_color", FrontTheme.GOLD_COLOR)
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_theme_constant_override("separation", 16)
	column.add_child(buttons)
	close_button = TraderPanel._button(buttons, "UI_HUB_CLOSE", BUTTON_FONT_SIZE)
	close_button.custom_minimum_size = Vector2(200.0, 60.0)
	close_button.pressed.connect(close)


## 開啟（預設在強化分頁）。成就清單依目前的資料重建。
func open(
	owner_account: Dictionary, privilege_config: Dictionary, table: Achievements = null
) -> void:
	account = owner_account
	config = privilege_config
	achievements = table if table != null else Achievements.from_game_data()
	_build_achievement_page()
	TraderPanel.show_npc_line(line_label, NPC_ID, account)
	message_label.text = ""
	visible = true
	select_tab(TAB_UPGRADE)


func close() -> void:
	visible = false


func select_tab(tab: String) -> void:
	current_tab = tab
	refresh()


## 升級一種特權；回傳 PrivilegeShop 的結果（OK 或 DENY_*）。
func upgrade(id: String) -> String:
	var cost: int = PrivilegeShop.upgrade_cost(account, config, id)
	var reason: String = PrivilegeShop.upgrade(account, config, id)
	if reason == PrivilegeShop.OK:
		message_label.text = (
			tr("UI_SKALD_UPGRADED")
			% [
				tr(_privilege_name_key(id)),
				PrivilegeShop.level(account, config, id),
				cost,
			]
		)
		changed.emit()
	else:
		message_label.text = tr("UI_SKALD_DENY_" + reason.to_upper())
	refresh()
	return reason


## 領取一個成就；回傳得到的點數（不能領取時 0）。
func claim(id: String) -> int:
	var points: int = achievements.claim(account, id)
	if points > 0:
		message_label.text = (tr("UI_SKALD_CLAIMED") % [tr(Achievements.name_key(id)), points])
		changed.emit()
	refresh()
	return points


func claim_all() -> int:
	var count: int = achievements.claimable_ids(account).size()
	var points: int = achievements.claim_all(account)
	if points > 0:
		message_label.text = tr("UI_SKALD_CLAIMED_ALL") % [count, points]
		changed.emit()
	refresh()
	return points


func refresh() -> void:
	points_label.text = tr("UI_SKALD_POINTS") % int(account.get(PrivilegeShop.KEY_SAGA, 0))
	var claimable: int = achievements.claimable_ids(account).size() if achievements != null else 0
	tab_buttons[TAB_UPGRADE].text = tr("UI_SKALD_TAB_UPGRADE")
	tab_buttons[TAB_ACHIEVEMENTS].text = (
		tr("UI_SKALD_TAB_ACHIEVEMENTS_CLAIMABLE") % claimable
		if claimable > 0
		else tr("UI_SKALD_TAB_ACHIEVEMENTS")
	)
	for tab: String in TABS:
		tab_buttons[tab].set_pressed_no_signal(tab == current_tab)
	upgrade_page.visible = current_tab == TAB_UPGRADE
	achievement_page.visible = current_tab == TAB_ACHIEVEMENTS
	_refresh_upgrades()
	if achievements != null:
		_refresh_achievements()


## 圓點：level 個實心、(unlocked − level) 個空心、(max − unlocked) 個方框（階段二鎖定中）。
static func dots(level: int, unlocked: int, max_level: int) -> String:
	return (
		DOT_FULL.repeat(maxi(0, level))
		+ DOT_EMPTY.repeat(maxi(0, unlocked - maxi(0, level)))
		+ DOT_LOCKED.repeat(maxi(0, max_level - maxi(unlocked, level)))
	)


## 兩個階段的那一行（階段一升滿的點數；階段二的點數與鎖定與否）。
static func stage_text(account_data: Dictionary, privilege_config: Dictionary) -> String:
	var open_key: String = (
		"UI_SKALD_STAGE_TWO_OPEN"
		if PrivilegeShop.stage_two_open(account_data, privilege_config)
		else "UI_SKALD_STAGE_TWO_LOCKED"
	)
	return (
		TranslationServer.translate("UI_SKALD_STAGES")
		% [
			PrivilegeShop.stage_cost(privilege_config, 1),
			PrivilegeShop.stage_cost(privilege_config, 2),
			TranslationServer.translate(open_key),
		]
	)


## 成就的條件文字（依種類；目標是地圖或怪物的名稱，其他是數量）。
static func condition_text(table: Achievements, index: int) -> String:
	var kind: String = table.kind_of(index)
	var key: String = Achievements.kind_key(kind)
	if kind == Achievements.KIND_CLEAR_MAP:
		return (
			TranslationServer.translate(key)
			% TranslationServer.translate("MAP_%s_NAME" % table.target_of(index).to_upper())
		)
	if kind == Achievements.KIND_SLAY:
		return (
			TranslationServer.translate(key)
			% TranslationServer.translate(EventHud.monster_name_key(table.target_of(index)))
		)
	return TranslationServer.translate(key) % table.goal_of(index)


func _refresh_upgrades() -> void:
	var saga: int = int(account.get(PrivilegeShop.KEY_SAGA, 0))
	stage_label.text = stage_text(account, config)
	for id: String in DraftPrivileges.IDS:
		var level: int = PrivilegeShop.level(account, config, id)
		var top: int = PrivilegeShop.max_level(config, id)
		var unlocked: int = PrivilegeShop.unlocked_max(account, config, id)
		dot_labels[id].text = dots(level, unlocked, top)
		uses_labels[id].text = tr("UI_SKALD_USES") % [level, unlocked]
		var button: Button = upgrade_buttons[id]
		if level >= top:
			button.text = tr("UI_SKALD_MAXED")
			button.disabled = true
		elif level >= unlocked:
			button.text = tr("UI_SKALD_STAGE_LOCKED")
			button.disabled = true
		else:
			var cost: int = PrivilegeShop.upgrade_cost(account, config, id)
			button.text = tr("UI_SKALD_UPGRADE") % cost
			button.disabled = saga < cost


func _refresh_achievements() -> void:
	var earned: int = 0
	for i: int in achievements.size():
		var id: String = achievements.id_of(i)
		if not progress_labels.has(id):
			continue
		var progress: int = achievements.progress(account, i)
		var goal: int = achievements.goal_of(i)
		progress_labels[id].text = "%d／%d" % [progress, goal]
		_progress_bars[id].max_value = float(goal)
		_progress_bars[id].value = float(progress)
		var state: int = achievements.state_of(account, i)
		claim_buttons[id].visible = state == Achievements.STATE_CLAIMABLE
		state_labels[id].visible = state != Achievements.STATE_CLAIMABLE
		if state == Achievements.STATE_CLAIMED:
			earned += achievements.points_of(i)
			state_labels[id].text = tr("UI_SKALD_STATE_CLAIMED")
			state_labels[id].add_theme_color_override("font_color", DONE_COLOR)
		else:
			state_labels[id].text = tr("UI_SKALD_STATE_LOCKED")
			state_labels[id].add_theme_color_override("font_color", LOCKED_COLOR)
		_name_labels[id].add_theme_color_override(
			"font_color",
			(
				FrontTheme.GOLD_COLOR
				if state == Achievements.STATE_CLAIMABLE
				else (Color.WHITE if state == Achievements.STATE_CLAIMED else LOCKED_COLOR)
			)
		)
	summary_label.text = tr("UI_SKALD_SUMMARY") % [earned, achievements.total_points()]
	claim_all_button.disabled = achievements.claimable_ids(account).is_empty()


func _build_upgrade_page() -> void:
	var note: Label = TraderPanel._label(upgrade_page, NOTE_FONT_SIZE)
	note.text = tr("UI_SKALD_UPGRADE_NOTE")
	note.add_theme_color_override("font_color", NOTE_COLOR)
	stage_label = TraderPanel._label(upgrade_page, ROW_FONT_SIZE)
	stage_label.add_theme_color_override("font_color", FrontTheme.GOLD_COLOR)
	for id: String in DraftPrivileges.IDS:
		var row: HBoxContainer = _row(upgrade_page)
		var text: VBoxContainer = VBoxContainer.new()
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(text)
		var name_label: Label = TraderPanel._label(text, NAME_FONT_SIZE)
		name_label.text = tr(_privilege_name_key(id))
		var desc: Label = TraderPanel._label(text, NOTE_FONT_SIZE)
		desc.text = tr("PRIVILEGE_%s_DESC" % id.to_upper())
		desc.add_theme_color_override("font_color", NOTE_COLOR)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.custom_minimum_size = Vector2(DESC_WIDTH, 0.0)
		var dot: Label = TraderPanel._label(row, DOT_FONT_SIZE)
		dot.add_theme_color_override("font_color", FrontTheme.GOLD_COLOR)
		dot.custom_minimum_size = Vector2(DOTS_WIDTH, 0.0)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dot_labels[id] = dot
		var uses: Label = TraderPanel._label(row, ROW_FONT_SIZE)
		uses.custom_minimum_size = Vector2(USES_WIDTH, 0.0)
		uses.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		uses_labels[id] = uses
		var button: Button = TraderPanel._button(row, "", BUTTON_FONT_SIZE)
		button.custom_minimum_size = UPGRADE_BUTTON_SIZE
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		button.pressed.connect(func() -> void: upgrade(id))
		upgrade_buttons[id] = button


func _build_achievement_page() -> void:
	for child: Node in achievement_page.get_children():
		achievement_page.remove_child(child)
		child.queue_free()
	progress_labels.clear()
	state_labels.clear()
	claim_buttons.clear()
	_progress_bars.clear()
	_name_labels.clear()
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0.0, LIST_HEIGHT - 70.0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	achievement_page.add_child(scroll)
	var list: VBoxContainer = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)
	for i: int in achievements.size():
		_build_achievement_row(list, i)
	var foot: HBoxContainer = HBoxContainer.new()
	foot.add_theme_constant_override("separation", 16)
	achievement_page.add_child(foot)
	summary_label = TraderPanel._label(foot, ROW_FONT_SIZE)
	summary_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	summary_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	claim_all_button = TraderPanel._button(foot, "UI_SKALD_CLAIM_ALL", BUTTON_FONT_SIZE)
	claim_all_button.custom_minimum_size = Vector2(220.0, 52.0)
	claim_all_button.pressed.connect(func() -> void: claim_all())


func _build_achievement_row(list: VBoxContainer, index: int) -> void:
	var id: String = achievements.id_of(index)
	var row: HBoxContainer = _row(list)
	var text: VBoxContainer = VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text)
	var name_label: Label = TraderPanel._label(text, ROW_FONT_SIZE)
	name_label.text = tr(Achievements.name_key(id))
	_name_labels[id] = name_label
	var desc: Label = TraderPanel._label(text, NOTE_FONT_SIZE)
	desc.text = condition_text(achievements, index)
	desc.add_theme_color_override("font_color", NOTE_COLOR)
	var progress_box: VBoxContainer = VBoxContainer.new()
	progress_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(progress_box)
	var progress: Label = TraderPanel._label(progress_box, NOTE_FONT_SIZE)
	progress.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	progress_labels[id] = progress
	var bar: ProgressBar = ProgressBar.new()
	bar.custom_minimum_size = BAR_SIZE
	bar.show_percentage = false
	var fill: StyleBoxFlat = StyleBoxFlat.new()
	fill.bg_color = FrontTheme.GOLD_COLOR
	fill.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("fill", fill)
	progress_box.add_child(bar)
	_progress_bars[id] = bar
	var points: Label = TraderPanel._label(row, ROW_FONT_SIZE)
	points.text = tr("UI_SKALD_REWARD") % achievements.points_of(index)
	points.custom_minimum_size = Vector2(120.0, 0.0)
	points.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	points.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var state_box: CenterContainer = CenterContainer.new()
	state_box.custom_minimum_size = Vector2(CLAIM_BUTTON_SIZE.x + 10.0, 0.0)
	row.add_child(state_box)
	var state: Label = TraderPanel._label(state_box, NOTE_FONT_SIZE)
	state_labels[id] = state
	var button: Button = TraderPanel._button(state_box, "UI_SKALD_CLAIM", BUTTON_FONT_SIZE)
	button.custom_minimum_size = CLAIM_BUTTON_SIZE
	button.pressed.connect(func() -> void: claim(id))
	claim_buttons[id] = button


static func _row(parent: Control) -> HBoxContainer:
	var panel: PanelContainer = PanelContainer.new()
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = ROW_COLOR
	style.set_corner_radius_all(4)
	style.content_margin_left = 16.0
	style.content_margin_right = 16.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	panel.add_theme_stylebox_override("panel", style)
	parent.add_child(panel)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	panel.add_child(row)
	return row


static func _privilege_name_key(id: String) -> String:
	return "PRIVILEGE_%s_NAME" % id.to_upper()
