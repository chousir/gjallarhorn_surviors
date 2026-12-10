class_name ExpeditionPanel
extends Control
## 統領的選圖介面（SV-11、S1.8-01～03、SX-08）。參考展示圖 art_source/mockups/14_map_select.jpg：
## - 左側：你的戰備值、地圖清單（名稱、災主、建議等級、已通關／可挑戰／未解鎖，未解鎖時寫原因）。
## - 右側：選中地圖的詳細——名稱、遠征簡介、頭目與災主的登場時間、怪物一覽（灰盒色塊 + 名稱）、
##   掉落預覽（裝備階級等）、解鎖條件（戰備值與前置通關，逐項打勾）。
## - 下方：關閉、難度調整（旁邊顯示目前的戰利品加成）、出發（未解鎖時停用）。
## 難度調整是蓋在上面的 DifficultyPanel。資料的讀寫在 Hub，這裡只顯示與發訊號。
## 試煉場（SX-18）是清單最後一項（索引 = catalog.count()）：右側改成說明，不能調難度。

signal depart_requested(map_id: String, difficulty: Dictionary, start_skill: String)

const PANEL_SIZE: Vector2 = Vector2(1720.0, 940.0)
const LIST_WIDTH: float = 560.0
const MAP_BUTTON_HEIGHT: float = 186.0
const TITLE_FONT_SIZE: int = 44
const NAME_FONT_SIZE: int = 32
const INFO_FONT_SIZE: int = 22
const DETAIL_TITLE_FONT_SIZE: int = 38
const HEADING_FONT_SIZE: int = 26
const BODY_FONT_SIZE: int = 22
const BOSS_CARD_SIZE: Vector2 = Vector2(176.0, 104.0)
const SWATCH_SIZE: Vector2 = Vector2(22.0, 22.0)
const DIM_COLOR: Color = Color(0.0, 0.0, 0.0, 0.6)
const CLEARED_COLOR: Color = Color(0.45, 0.85, 0.45)
const OPEN_COLOR: Color = Color(0.55, 0.75, 1.0)
const LOCKED_COLOR: Color = Color(0.95, 0.45, 0.4)
const MUTED_COLOR: Color = Color(0.62, 0.62, 0.66)
const DETAIL_COLOR: Color = Color(0.09, 0.09, 0.11, 1.0)
const CARD_COLOR: Color = Color(0.16, 0.16, 0.19, 1.0)
const SECONDS_PER_MINUTE: int = 60
const START_BUTTON_SIZE: Vector2 = Vector2(150.0, 52.0)

var catalog: MapCatalog
## 這一次出發要用的難度（難度調整直接改它）。
var settings: DifficultySettings
## 目前選中的地圖索引。
var selected: int = -1
## 開啟時的資料：戰備值、已通關的地圖、有地圖本體的 ID。
var gear_score: int = 0
var cleared_maps: Array = []
var built_maps: Dictionary = {}

var gs_label: Label
var map_buttons: Array[Button] = []
## 清單每一格的狀態文字（已通關／可挑戰／未解鎖）與鎖定原因。
var status_labels: Array[Label] = []
var reason_labels: Array[Label] = []
var detail_title: Label
var detail_info: Label
## 遠征簡介（story.md 的一段話；試煉場沒有）。
var brief_label: Label
var boss_row: HBoxContainer
var monster_flow: HFlowContainer
var loot_label: Label
var unlock_label: Label
## 試煉場的說明（選中試煉場時取代頭目、怪物、掉落、解鎖四區）。
var proving_label: Label
var close_button: Button
var difficulty_button: Button
var loot_bonus_label: Label
var depart_button: Button
## 起手技能（07-talents.md 第 9 節）：可選的技能 ID、目前選的、每個選項的按鈕。
var start_options: PackedStringArray = []
var start_skill: String = ""
var start_buttons: Array[Button] = []
var start_label: Label
var difficulty_panel: DifficultyPanel

var _list: VBoxContainer
var _group: ButtonGroup = ButtonGroup.new()
var _start_group: ButtonGroup = ButtonGroup.new()
var _start_row: HBoxContainer
var _detail_sections: Array[Control] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	catalog = MapCatalog.from_data(GameData.expeditions)
	settings = DifficultySettings.new(GameData.get_balance_section("difficulty"))
	var dim: ColorRect = ColorRect.new()
	dim.color = DIM_COLOR
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var panel: PanelContainer = PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.custom_minimum_size = PANEL_SIZE
	panel.add_theme_stylebox_override("panel", FrontTheme.panel_box(true))
	add_child(panel)
	var margin: MarginContainer = MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 28)
	panel.add_child(margin)
	var outer: VBoxContainer = VBoxContainer.new()
	outer.add_theme_constant_override("separation", 20)
	margin.add_child(outer)
	var title: Label = _label(outer, TITLE_FONT_SIZE, FrontTheme.GOLD_COLOR)
	title.text = tr("UI_EXPEDITION_TITLE")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var columns: HBoxContainer = HBoxContainer.new()
	columns.add_theme_constant_override("separation", 28)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(columns)
	_build_list(columns)
	_build_detail(columns)
	_build_start_row(outer)
	_build_buttons(outer)
	for i: int in catalog.count():
		_build_map_button(i)
	if has_proving():
		_build_proving_button()
	difficulty_panel = DifficultyPanel.new()
	add_child(difficulty_panel)
	difficulty_panel.confirmed.connect(_on_difficulty_confirmed)


## 打開介面。cleared：帳號已通關的地圖；built：已完成的地圖本體（MapCatalog.built_maps）；
## last：上次的遠征（帳號檔的 last_expedition：map_id、difficulty），用來預選地圖與難度。
func open(gs: int, cleared: Array, built: Dictionary, last: Dictionary = {}) -> void:
	gear_score = gs
	cleared_maps = cleared
	built_maps = built
	var last_difficulty: Variant = last.get(Session.KEY_DIFFICULTY, {})
	settings.load_positions(last_difficulty if last_difficulty is Dictionary else {})
	gs_label.text = tr("UI_EXPEDITION_GS") % gear_score
	for i: int in catalog.count():
		_fill_map_button(i)
	select(catalog.default_index(cleared_maps, built_maps, str(last.get(Session.KEY_MAP_ID, ""))))
	_update_loot_bonus()
	visible = true
	if depart_button.disabled:
		close_button.grab_focus()
	else:
		depart_button.grab_focus()


func close() -> void:
	difficulty_panel.close()
	visible = false


## 選中一張地圖（鎖定的也可以選來看條件，但不能出發）。
func select(index: int) -> void:
	if index < 0 or index >= map_buttons.size():
		return
	selected = index
	map_buttons[index].set_pressed_no_signal(true)
	var proving: bool = is_proving(index)
	for section: Control in _detail_sections:
		section.visible = not proving
	proving_label.visible = proving
	difficulty_button.disabled = proving
	if proving:
		_fill_proving_detail()
		depart_button.disabled = false
		return
	_fill_detail(index)
	depart_button.disabled = not catalog.is_unlocked(index, cleared_maps, built_maps)


## 清單最後有試煉場（expeditions.json 有寫、地圖檔存在）。
func has_proving() -> bool:
	return not catalog.proving_id.is_empty() and GameData.maps.has(catalog.proving_id)


func is_proving(index: int) -> bool:
	return has_proving() and index == catalog.count()


## 打開難度調整。
func open_difficulty() -> void:
	difficulty_panel.open(settings)


## 出發（選中的地圖已解鎖時）。
func depart() -> void:
	if depart_button.disabled or selected < 0:
		return
	var map_id: String = catalog.proving_id if is_proving(selected) else catalog.map_id(selected)
	var difficulty: Dictionary = {} if is_proving(selected) else settings.to_dict()
	close()
	depart_requested.emit(map_id, difficulty, start_skill)


## 起手技能的選項（主城依角色的天賦與裝備算好，StartSkill.options_for_character）與預選的那一個。
## options 是空的時整列隱藏、出發時不帶。
func set_start_skills(options: PackedStringArray, chosen: String) -> void:
	start_options = options
	for button: Button in start_buttons:
		button.queue_free()
	start_buttons.clear()
	for skill_id: String in options:
		var button: Button = Button.new()
		button.toggle_mode = true
		button.button_group = _start_group
		button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		button.text = tr("SKILL_%s_NAME" % skill_id.to_upper())
		button.tooltip_text = tr("SKILL_%s_DESC" % skill_id.to_upper())
		button.custom_minimum_size = START_BUTTON_SIZE
		button.add_theme_font_size_override("font_size", BODY_FONT_SIZE)
		button.pressed.connect(choose_start_skill.bind(skill_id))
		_start_row.add_child(button)
		start_buttons.append(button)
	_start_row.visible = not options.is_empty()
	start_skill = ""
	choose_start_skill(
		chosen if options.has(chosen) else (options[0] if not options.is_empty() else "")
	)


## 選一個起手技能（不在選項裡時不變）。
func choose_start_skill(skill_id: String) -> void:
	var at: int = start_options.find(skill_id)
	if at < 0:
		return
	start_skill = skill_id
	start_buttons[at].set_pressed_no_signal(true)
	start_label.text = tr("UI_EXPEDITION_START_SKILL") % tr("SKILL_%s_NAME" % skill_id.to_upper())


## 秒數 → 「2:30」。
static func format_minutes(seconds: float) -> String:
	var total: int = roundi(seconds)
	return "%d:%02d" % [floori(total / float(SECONDS_PER_MINUTE)), total % SECONDS_PER_MINUTE]


static func map_name_key(map_id: String) -> String:
	return "MAP_%s_NAME" % map_id.to_upper()


static func map_brief_key(map_id: String) -> String:
	return "MAP_%s_BRIEF" % map_id.to_upper()


func _build_list(parent: Control) -> void:
	_list = VBoxContainer.new()
	_list.custom_minimum_size = Vector2(LIST_WIDTH, 0.0)
	_list.add_theme_constant_override("separation", 14)
	parent.add_child(_list)
	gs_label = _label(_list, HEADING_FONT_SIZE, FrontTheme.GOLD_COLOR)
	gs_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _build_map_button(index: int) -> void:
	var button: Button = Button.new()
	button.toggle_mode = true
	button.button_group = _group
	button.custom_minimum_size = Vector2(LIST_WIDTH, MAP_BUTTON_HEIGHT)
	button.pressed.connect(select.bind(index))
	_list.add_child(button)
	map_buttons.append(button)
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	button.add_child(margin)
	var column: VBoxContainer = VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 2)
	margin.add_child(column)
	var map_id: String = catalog.map_id(index)
	var name_label: Label = _label(column, NAME_FONT_SIZE, FrontTheme.GOLD_COLOR)
	name_label.text = tr(map_name_key(map_id))
	var calamity: Label = _label(column, INFO_FONT_SIZE, FrontTheme.FONT_COLOR)
	calamity.text = tr("UI_EXPEDITION_CALAMITY") % tr(_monster_key(catalog.calamity(index)))
	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(row)
	var levels: Vector2i = catalog.level_range(index)
	var level_label: Label = _label(row, INFO_FONT_SIZE, FrontTheme.FONT_COLOR)
	level_label.text = tr("UI_EXPEDITION_LEVEL_RANGE") % [levels.x, levels.y]
	level_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_labels.append(_label(row, INFO_FONT_SIZE, OPEN_COLOR))
	reason_labels.append(_label(column, INFO_FONT_SIZE - 2, LOCKED_COLOR))


## 試煉場的按鈕：名稱與一行說明（隨時可以去）。
func _build_proving_button() -> void:
	var button: Button = Button.new()
	button.toggle_mode = true
	button.button_group = _group
	button.custom_minimum_size = Vector2(LIST_WIDTH, MAP_BUTTON_HEIGHT * 0.6)
	button.pressed.connect(select.bind(catalog.count()))
	_list.add_child(button)
	map_buttons.append(button)
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	button.add_child(margin)
	var column: VBoxContainer = VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(column)
	_label(column, NAME_FONT_SIZE, FrontTheme.GOLD_COLOR).text = tr(
		map_name_key(catalog.proving_id)
	)
	_label(column, INFO_FONT_SIZE, OPEN_COLOR).text = tr("UI_EXPEDITION_PROVING_INFO")


func _fill_proving_detail() -> void:
	detail_title.text = tr(map_name_key(catalog.proving_id))
	detail_info.text = tr("UI_EXPEDITION_PROVING_INFO")
	proving_label.text = tr("UI_EXPEDITION_PROVING_DESC")


func _fill_map_button(index: int) -> void:
	var unlocked: bool = catalog.is_unlocked(index, cleared_maps, built_maps)
	var status: Label = status_labels[index]
	if cleared_maps.has(catalog.map_id(index)):
		status.text = tr("UI_EXPEDITION_CLEARED")
		status.add_theme_color_override("font_color", CLEARED_COLOR)
	elif unlocked:
		status.text = tr("UI_EXPEDITION_OPEN")
		status.add_theme_color_override("font_color", OPEN_COLOR)
	else:
		status.text = tr("UI_EXPEDITION_LOCKED")
		status.add_theme_color_override("font_color", LOCKED_COLOR)
	reason_labels[index].visible = not unlocked
	reason_labels[index].text = "・".join(_lock_reasons(index))


## 還沒滿足的解鎖條件（清單裡的鎖定原因）。
func _lock_reasons(index: int) -> PackedStringArray:
	var state: Dictionary = catalog.status(index, gear_score, cleared_maps, built_maps)
	var reasons: PackedStringArray = []
	if not state[MapCatalog.KEY_REQUIRES_OK]:
		reasons.append(tr("UI_EXPEDITION_NEED_CLEAR") % tr(map_name_key(catalog.requires(index))))
	if not state[MapCatalog.KEY_BUILT]:
		reasons.append(tr("UI_EXPEDITION_NOT_BUILT"))
	return reasons


func _build_detail(parent: Control) -> void:
	var panel: PanelContainer = PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style: StyleBoxFlat = FrontTheme.panel_box(true)
	style.bg_color = DETAIL_COLOR
	panel.add_theme_stylebox_override("panel", style)
	parent.add_child(panel)
	var margin: MarginContainer = MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	panel.add_child(margin)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	margin.add_child(column)
	detail_title = _label(column, DETAIL_TITLE_FONT_SIZE, FrontTheme.GOLD_COLOR)
	detail_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detail_info = _label(column, BODY_FONT_SIZE, MUTED_COLOR)
	detail_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	brief_label = _label(column, BODY_FONT_SIZE, FrontTheme.FONT_COLOR)
	brief_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	brief_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_detail_sections.append(brief_label)
	_detail_sections.append(_heading(column, "UI_EXPEDITION_BOSSES"))
	boss_row = HBoxContainer.new()
	boss_row.add_theme_constant_override("separation", 12)
	boss_row.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(boss_row)
	_detail_sections.append(_heading(column, "UI_EXPEDITION_MONSTERS"))
	monster_flow = HFlowContainer.new()
	monster_flow.add_theme_constant_override("h_separation", 24)
	monster_flow.add_theme_constant_override("v_separation", 8)
	column.add_child(monster_flow)
	_detail_sections.append(_heading(column, "UI_EXPEDITION_LOOT"))
	loot_label = _label(column, BODY_FONT_SIZE, FrontTheme.FONT_COLOR)
	loot_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_sections.append(_heading(column, "UI_EXPEDITION_UNLOCK"))
	unlock_label = _label(column, BODY_FONT_SIZE, FrontTheme.FONT_COLOR)
	_detail_sections.append_array([boss_row, monster_flow, loot_label, unlock_label])
	proving_label = _label(column, BODY_FONT_SIZE, FrontTheme.FONT_COLOR)
	proving_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	proving_label.visible = false


func _fill_detail(index: int) -> void:
	var map_id: String = catalog.map_id(index)
	detail_title.text = tr(map_name_key(map_id))
	brief_label.text = tr(map_brief_key(map_id))
	var levels: Vector2i = catalog.level_range(index)
	detail_info.text = (
		tr("UI_EXPEDITION_DETAIL_INFO")
		% [levels.x, levels.y, tr(_monster_key(catalog.calamity(index)))]
	)
	_fill_bosses(map_id)
	_fill_monsters(map_id)
	var tiers: Vector2i = catalog.gear_tiers(index)
	loot_label.text = loot_text(tiers)
	unlock_label.text = "\n".join(_unlock_lines(index))


func _fill_bosses(map_id: String) -> void:
	for child: Node in boss_row.get_children():
		child.queue_free()
	if not built_maps.has(map_id):
		_label(boss_row, BODY_FONT_SIZE, MUTED_COLOR).text = tr("UI_EXPEDITION_UNKNOWN")
		return
	for boss: Dictionary in MapCatalog.bosses(GameData.get_map(map_id)):
		var card: PanelContainer = PanelContainer.new()
		card.custom_minimum_size = BOSS_CARD_SIZE
		var style: StyleBoxFlat = FrontTheme.panel_box(true)
		style.bg_color = CARD_COLOR
		if bool(boss["calamity"]):
			style.border_color = FrontTheme.GOLD_COLOR
			style.set_border_width_all(3)
		card.add_theme_stylebox_override("panel", style)
		boss_row.add_child(card)
		var column: VBoxContainer = VBoxContainer.new()
		column.alignment = BoxContainer.ALIGNMENT_CENTER
		card.add_child(column)
		var time: Label = _label(column, NAME_FONT_SIZE, FrontTheme.GOLD_COLOR)
		time.text = format_minutes(float(boss["time"]))
		time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var boss_name: Label = _label(column, BODY_FONT_SIZE - 2, FrontTheme.FONT_COLOR)
		boss_name.text = tr(_monster_key(str(boss["id"])))
		boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		boss_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		boss_name.custom_minimum_size = Vector2(BOSS_CARD_SIZE.x - 16.0, 0.0)


func _fill_monsters(map_id: String) -> void:
	for child: Node in monster_flow.get_children():
		child.queue_free()
	if not built_maps.has(map_id):
		_label(monster_flow, BODY_FONT_SIZE, MUTED_COLOR).text = tr("UI_EXPEDITION_UNKNOWN")
		return
	for monster_id: Variant in GameData.get_map(map_id).get("monsters", []):
		var chip: HBoxContainer = HBoxContainer.new()
		chip.add_theme_constant_override("separation", 8)
		monster_flow.add_child(chip)
		var swatch: ColorRect = ColorRect.new()
		swatch.custom_minimum_size = SWATCH_SIZE
		swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var data: Dictionary = GameData.get_monster(str(monster_id))
		swatch.color = Color(str(data.get("greybox_color", "888888")))
		chip.add_child(swatch)
		_label(chip, BODY_FONT_SIZE, FrontTheme.FONT_COLOR).text = tr(_monster_key(str(monster_id)))


## 解鎖條件逐項列出（✓ 已滿足、✗ 未滿足），最前面是建議戰備值與差距（只是參考，不影響解鎖）。
func _unlock_lines(index: int) -> PackedStringArray:
	var state: Dictionary = catalog.status(index, gear_score, cleared_maps, built_maps)
	var lines: PackedStringArray = [recommended_line(catalog.recommended_gs(index), gear_score)]
	var prerequisite: String = catalog.requires(index)
	if prerequisite.is_empty():
		lines.append(tr("UI_EXPEDITION_COND_NONE"))
	else:
		lines.append(
			(
				tr("UI_EXPEDITION_COND_CLEAR")
				% [_mark(state[MapCatalog.KEY_REQUIRES_OK]), tr(map_name_key(prerequisite))]
			)
		)
	if not state[MapCatalog.KEY_BUILT]:
		lines.append("✗ " + tr("UI_EXPEDITION_NOT_BUILT"))
	return lines


## 掉落預覽：一張地圖只掉一個階級時寫「Tier n」，否則「Tier n～m」（M-24）。
static func loot_text(tiers: Vector2i) -> String:
	if tiers.x == tiers.y:
		return TranslationServer.translate("UI_EXPEDITION_LOOT_TEXT_ONE") % tiers.x
	return TranslationServer.translate("UI_EXPEDITION_LOOT_TEXT") % [tiers.x, tiers.y]


## 建議戰備值一行：達到時寫「已達到」，不夠時寫差多少（M-34）。
static func recommended_line(recommended: int, gs: int) -> String:
	if gs >= recommended:
		return TranslationServer.translate("UI_EXPEDITION_RECOMMEND_GS_OK") % [recommended, gs]
	return (
		TranslationServer.translate("UI_EXPEDITION_RECOMMEND_GS_SHORT")
		% [recommended, gs, recommended - gs]
	)


func _build_start_row(parent: Control) -> void:
	_start_row = HBoxContainer.new()
	_start_row.add_theme_constant_override("separation", 12)
	parent.add_child(_start_row)
	start_label = _label(_start_row, HEADING_FONT_SIZE, FrontTheme.GOLD_COLOR)
	start_label.custom_minimum_size = Vector2(300.0, 0.0)
	start_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_start_row.visible = false


func _build_buttons(parent: Control) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	parent.add_child(row)
	close_button = _button(row, "UI_HUB_CLOSE", close)
	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	loot_bonus_label = _label(row, HEADING_FONT_SIZE, FrontTheme.GOLD_COLOR)
	loot_bonus_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	difficulty_button = _button(row, "UI_EXPEDITION_DIFFICULTY", open_difficulty)
	depart_button = _button(row, "UI_EXPEDITION_DEPART", depart)


func _on_difficulty_confirmed() -> void:
	_update_loot_bonus()
	difficulty_button.grab_focus()


func _update_loot_bonus() -> void:
	loot_bonus_label.text = (
		tr("UI_EXPEDITION_LOOT_TOTAL") % DifficultyPanel.bonus_percent(settings.loot_bonus())
	)


func _heading(parent: Control, key: String) -> Label:
	var heading: Label = _label(parent, HEADING_FONT_SIZE, FrontTheme.GOLD_COLOR)
	heading.text = tr(key)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return heading


static func _mark(ok: bool) -> String:
	return "✓" if ok else "✗"


static func _monster_key(monster_id: String) -> String:
	return EventHud.monster_name_key(monster_id)


static func _label(parent: Control, font_size: int, color: Color) -> Label:
	var label: Label = Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


func _button(parent: Control, key: String, handler: Callable) -> Button:
	var button: Button = Button.new()
	button.text = tr(key)
	button.custom_minimum_size = Vector2(240.0, 64.0)
	button.add_theme_font_size_override("font_size", 28)
	button.pressed.connect(handler)
	parent.add_child(button)
	return button
