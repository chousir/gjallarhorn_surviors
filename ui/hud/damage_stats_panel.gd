class_name DamageStatsPanel
extends PanelContainer
## 傷害統計面板（S1.4-02）：K 鍵或按鈕開關。兩頁：
## - 造成的傷害：本局各技能的總傷害、DPS、佔比與合計（DamageReport）。
## - 受到的傷害（SX-18）：依怪物與招式列出總傷害、單次最大、每秒傷害（DamageTakenLog），「重設」從現在重新算。
## 開著的時候每 REFRESH_INTERVAL 秒更新一次。灰盒：預設主題，文字走翻譯表。

const REFRESH_INTERVAL: float = 0.25
const FONT_SIZE: int = 22
const WIDTH: float = 520.0
const PAGE_DEALT: int = 0
const PAGE_TAKEN: int = 1

var battle: Battle
var title: Label
var body: Label
var page: int = PAGE_DEALT
var dealt_button: Button
var taken_button: Button
var reset_button: Button

var _timer: float = 0.0
var _pages: ButtonGroup = ButtonGroup.new()


func setup(owner_battle: Battle) -> void:
	battle = owner_battle
	visible = false
	custom_minimum_size = Vector2(WIDTH, 0.0)
	var column: VBoxContainer = VBoxContainer.new()
	add_child(column)
	title = _label()
	title.text = tr("UI_STATS_TITLE")
	column.add_child(title)
	var tabs: HBoxContainer = HBoxContainer.new()
	column.add_child(tabs)
	dealt_button = _tab(tabs, "UI_STATS_PAGE_DEALT", PAGE_DEALT)
	taken_button = _tab(tabs, "UI_STATS_PAGE_TAKEN", PAGE_TAKEN)
	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_child(spacer)
	reset_button = Button.new()
	reset_button.text = tr("UI_STATS_RESET")
	reset_button.add_theme_font_size_override("font_size", FONT_SIZE - 2)
	reset_button.focus_mode = Control.FOCUS_NONE
	reset_button.pressed.connect(reset_taken)
	tabs.add_child(reset_button)
	body = _label()
	column.add_child(body)
	show_page(PAGE_DEALT)


func toggle() -> void:
	visible = not visible
	if visible:
		refresh()


func tick(delta: float) -> void:
	if not visible:
		return
	_timer -= delta
	if _timer <= 0.0:
		_timer = REFRESH_INTERVAL
		refresh()


func show_page(which: int) -> void:
	page = which
	(dealt_button if page == PAGE_DEALT else taken_button).set_pressed_no_signal(true)
	reset_button.visible = page == PAGE_TAKEN
	refresh()


## 受到的傷害從現在重新算。
func reset_taken() -> void:
	battle.damage_taken.reset(battle.run.elapsed)
	refresh()


## 重算目前這一頁的內容。
func refresh() -> void:
	if body == null:
		return
	body.text = "\n".join(taken_lines() if page == PAGE_TAKEN else dealt_lines())


## 造成的傷害：每個技能一行，最後一行合計。
func dealt_lines() -> PackedStringArray:
	var run: RunState = battle.run
	var rows: Array[Dictionary] = DamageReport.rows(run.damage_by_source, run.elapsed)
	var lines: PackedStringArray = []
	for row: Dictionary in rows:
		var name_key: String = DamageReport.name_key(str(row[DamageReport.KEY_ID]))
		lines.append(
			(
				tr("UI_STATS_ROW")
				% [
					tr(name_key),
					float(row[DamageReport.KEY_TOTAL]),
					float(row[DamageReport.KEY_DPS]),
					float(row[DamageReport.KEY_SHARE]) * 100.0
				]
			)
		)
	if lines.is_empty():
		lines.append(tr("UI_STATS_EMPTY"))
	else:
		var sum: float = DamageReport.total(run.damage_by_source)
		lines.append(tr("UI_STATS_TOTAL") % [sum, sum / run.elapsed if run.elapsed > 0.0 else 0.0])
	return lines


## 受到的傷害：每個「怪物・招式」一行，最後一行合計。
func taken_lines() -> PackedStringArray:
	var log: DamageTakenLog = battle.damage_taken
	var now: float = battle.run.elapsed
	var lines: PackedStringArray = []
	for row: Dictionary in log.rows(now):
		lines.append(
			(
				tr("UI_STATS_TAKEN_ROW")
				% [
					source_label(
						str(row[DamageTakenLog.KEY_MONSTER]), str(row[DamageTakenLog.KEY_ABILITY])
					),
					float(row[DamageTakenLog.KEY_TOTAL]),
					float(row[DamageTakenLog.KEY_MAX]),
					float(row[DamageTakenLog.KEY_DPS])
				]
			)
		)
	if lines.is_empty():
		lines.append(tr("UI_STATS_TAKEN_EMPTY"))
	else:
		var sum: float = log.total()
		var span: float = now - log.reset_at
		lines.append(tr("UI_STATS_TAKEN_TOTAL") % [sum, sum / span if span > 0.0 else 0.0])
	return lines


## 「怪物・招式」的顯示名稱。
static func source_label(monster_id: String, ability_id: String) -> String:
	var ability: String = (
		TranslationServer.translate("UI_STATS_TAKEN_CONTACT")
		if ability_id == DamageTakenLog.ABILITY_CONTACT
		else TranslationServer.translate(ability_name_key(ability_id))
	)
	return (
		TranslationServer.translate("UI_STATS_TAKEN_SOURCE")
		% [EventHud.monster_label(monster_id), ability]
	)


## 怪物技能的名稱鍵（data/monsters/abilities.json 的 name）；場地互動物件用自己的。
static func ability_name_key(ability_id: String) -> String:
	if MapInteractables.is_prop_id(ability_id):
		return MapInteractables.name_key(ability_id)
	return "MOB_ABILITY_%s_NAME" % ability_id.to_upper()


func _tab(parent: Control, key: String, which: int) -> Button:
	var button: Button = Button.new()
	button.text = tr(key)
	button.toggle_mode = true
	button.button_group = _pages
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", FONT_SIZE - 2)
	button.pressed.connect(show_page.bind(which))
	parent.add_child(button)
	return button


func _label() -> Label:
	var label: Label = Label.new()
	label.add_theme_font_size_override("font_size", FONT_SIZE)
	return label
