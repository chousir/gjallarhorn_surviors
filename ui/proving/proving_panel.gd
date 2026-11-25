class_name ProvingPanel
extends CanvasLayer
## 試煉場的左側面板（SX-18），可以收合。五區：
## - 怪物：全部怪物（含菁英版、頭目、災主）、數量、生成距離、靜止木樁；生成、清除全部。
## - 角色：職業（換職業會重新載入試煉場）、Base 等級、本局等級、六素質、武器類別、盾牌。
## - 技能：技能列只放一個技能、等級；普攻開關。
## - 神祇：任一位（轉化或一般）、精煉層數。
## - 測試無敵；離開試煉場。
## 動作都在 ProvingGrounds（情境也直接呼叫那邊）。介面在程式中建立，文字走翻譯表。

signal class_requested(class_id: String)
signal leave_requested

const TOP: float = 150.0
const MARGIN: float = 12.0
const PANEL_WIDTH: float = 460.0
const FONT_SIZE: int = 18
const SPIN_WIDTH: float = 84.0
const PANEL_COLOR: Color = Color(0.07, 0.07, 0.09, 0.88)
const HEADING_COLOR: Color = Color(0.95, 0.8, 0.45)
const CLASS_IDS: PackedStringArray = ["swordsman", "mage"]

var battle: Battle
var config: Dictionary = {}
## 收合時只剩標題按鈕。
var body: PanelContainer
var toggle_button: Button
var monster_picker: OptionButton
var count_box: SpinBox
var distance_box: SpinBox
var anchored_box: CheckBox
var class_picker: OptionButton
var base_level_box: SpinBox
var run_level_box: SpinBox
var attribute_boxes: Dictionary[StringName, SpinBox] = {}
var weapon_picker: OptionButton
var shield_box: CheckBox
var skill_picker: OptionButton
var skill_level_box: SpinBox
var attack_box: CheckBox
var god_picker: OptionButton
var refine_box: SpinBox
var invincible_box: CheckBox
var status_label: Label

## 選單的 ID（索引同選項；技能與神祇的第 0 項是「無」= 空字串）。
var monster_ids: PackedStringArray = []
var skill_ids: PackedStringArray = []
var god_ids: PackedStringArray = []
var weapon_ids: PackedStringArray = []


## owner_battle：試煉場的戰鬥；proving_config：地圖檔的 "proving"（ProvingGrounds.config_of）。
func setup(owner_battle: Battle, proving_config: Dictionary) -> void:
	battle = owner_battle
	config = proving_config
	layer = 5
	var column: VBoxContainer = VBoxContainer.new()
	column.position = Vector2(MARGIN, TOP)
	column.add_theme_constant_override("separation", 4)
	add_child(column)
	toggle_button = _button(column, tr("UI_PROVING_TITLE"), toggle)
	toggle_button.custom_minimum_size = Vector2(PANEL_WIDTH, 0.0)
	body = PanelContainer.new()
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = PANEL_COLOR
	style.set_content_margin_all(10.0)
	body.add_theme_stylebox_override("panel", style)
	column.add_child(body)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(PANEL_WIDTH, float(config.get("panel_height", 760.0)))
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	var content: VBoxContainer = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 6)
	scroll.add_child(content)
	_build_monsters(content)
	_build_character(content)
	_build_skill(content)
	_build_god(content)
	invincible_box = _check(content, tr("UI_PROVING_INVINCIBLE"), battle.test_invincible)
	invincible_box.toggled.connect(set_invincible)
	_button(content, tr("UI_PROVING_LEAVE"), leave_requested.emit)
	status_label = _label(content, "")
	refresh()


func toggle() -> void:
	body.visible = not body.visible


func is_open() -> bool:
	return body.visible


func set_invincible(on: bool) -> void:
	battle.test_invincible = on
	refresh()


## 依目前的設定生成選中的怪。
func spawn_selected() -> int:
	if monster_picker.selected < 0:
		return 0
	var spawned: int = ProvingGrounds.spawn(
		battle,
		monster_ids[monster_picker.selected],
		int(count_box.value),
		distance_box.value,
		anchored_box.button_pressed
	)
	refresh()
	return spawned


func clear_all() -> void:
	ProvingGrounds.clear(battle)
	refresh()


## 套用角色欄（等級、素質、武器、盾牌）；HP 補滿。
func apply_character() -> void:
	var values: Dictionary[StringName, float] = {}
	for stat_id: StringName in attribute_boxes:
		values[stat_id] = attribute_boxes[stat_id].value
	CharacterSheet.set_attributes(battle.stats.block, values)
	if weapon_picker.selected >= 0:
		battle.stats.weapon_class = weapon_ids[weapon_picker.selected]
	battle.stats.has_shield = shield_box.button_pressed
	ProvingGrounds.set_levels(battle, int(base_level_box.value), int(run_level_box.value))
	refresh()


func apply_skill() -> void:
	var skill_id: String = skill_ids[skill_picker.selected] if skill_picker.selected >= 0 else ""
	ProvingGrounds.set_single_skill(battle, skill_id, int(skill_level_box.value))
	refresh()


func set_basic_attack(on: bool) -> void:
	battle.basic_attack_enabled = on
	refresh()


func apply_god() -> void:
	var god_id: String = god_ids[god_picker.selected] if god_picker.selected >= 0 else ""
	ProvingGrounds.set_god(battle, god_id, int(refine_box.value))
	refresh()


## 選一個選項（情境用；找不到時不變）。
static func pick(picker: OptionButton, ids: PackedStringArray, id: String) -> void:
	var at: int = ids.find(id)
	if at >= 0:
		picker.select(at)


## 狀態列：場上怪物數、技能、神祇、ATK／MATK、最大 HP。
func refresh() -> void:
	if status_label == null:
		return
	var skills: PackedStringArray = []
	for skill: SkillInstance in battle.skills.skills:
		skills.append("%s Lv.%d" % [tr("SKILL_%s_NAME" % skill.id.to_upper()), skill.level])
	var gods: PackedStringArray = []
	if battle.god != null:
		gods.append("%s +%d" % [GodModifier.name_of(battle.god.id), battle.god.refine])
	for god_id: String in battle.blessings.order:
		gods.append("%s ×%d" % [GodModifier.name_of(god_id), battle.blessings.count_of(god_id)])
	status_label.text = (
		tr("UI_PROVING_STATUS")
		% [
			battle.enemies.count,
			"、".join(skills) if not skills.is_empty() else "—",
			"、".join(gods) if not gods.is_empty() else "—",
			battle.stats.atk(),
			battle.stats.matk(),
			battle.run.max_hp
		]
	)
	invincible_box.set_pressed_no_signal(battle.test_invincible)
	attack_box.set_pressed_no_signal(battle.basic_attack_enabled)


# ---- 介面 ----


func _build_monsters(parent: VBoxContainer) -> void:
	_heading(parent, "UI_PROVING_MONSTERS")
	monster_picker = OptionButton.new()
	monster_picker.add_theme_font_size_override("font_size", FONT_SIZE)
	monster_picker.fit_to_longest_item = false
	monster_picker.custom_minimum_size = Vector2(PANEL_WIDTH - 20.0, 0.0)
	for monster: Dictionary in battle.roster:
		var id: String = str(monster.get("id", ""))
		monster_ids.append(id)
		monster_picker.add_item(
			(
				tr("UI_PROVING_MONSTER_ITEM")
				% [
					EventHud.monster_label(id),
					tr("UI_RANK_%s" % str(monster.get("rank", "normal")).to_upper())
				]
			)
		)
	parent.add_child(monster_picker)
	var row: HBoxContainer = _row(parent)
	_label(row, tr("UI_PROVING_COUNT"))
	count_box = _spin(row, 1, int(config.get("max_spawn", 100)), 1)
	_label(row, tr("UI_PROVING_DISTANCE"))
	distance_box = _spin(
		row,
		float(config.get("min_distance", 2.0)),
		float(config.get("max_distance", 30.0)),
		float(config.get("spawn_distance", 8.0))
	)
	anchored_box = _check(parent, tr("UI_PROVING_ANCHORED"), false)
	var buttons: HBoxContainer = _row(parent)
	_button(buttons, tr("UI_PROVING_SPAWN"), spawn_selected)
	_button(buttons, tr("UI_PROVING_CLEAR"), clear_all)


func _build_character(parent: VBoxContainer) -> void:
	_heading(parent, "UI_PROVING_CHARACTER")
	var row: HBoxContainer = _row(parent)
	class_picker = OptionButton.new()
	class_picker.add_theme_font_size_override("font_size", FONT_SIZE)
	for class_id: String in CLASS_IDS:
		class_picker.add_item(tr(CharacterSelect.class_name_key(class_id)))
	class_picker.select(maxi(0, CLASS_IDS.find(battle.class_id)))
	class_picker.item_selected.connect(_on_class_selected)
	row.add_child(class_picker)
	_label(row, tr("UI_PROVING_BASE_LEVEL"))
	base_level_box = _spin(row, 1, int(config.get("max_base_level", 99)), battle.base_level)
	_label(row, tr("UI_PROVING_RUN_LEVEL"))
	run_level_box = _spin(row, 1, int(config.get("max_run_level", 60)), battle.run.level)
	var grid: GridContainer = GridContainer.new()
	grid.columns = 6
	parent.add_child(grid)
	for stat_id: StringName in StatIds.ATTRIBUTES:
		_label(grid, String(stat_id).to_upper())
		attribute_boxes[stat_id] = _spin(
			grid, 0, int(config.get("max_attribute", 300)), battle.stats.attribute(stat_id)
		)
	var gear: HBoxContainer = _row(parent)
	weapon_picker = OptionButton.new()
	weapon_picker.add_theme_font_size_override("font_size", FONT_SIZE)
	for weapon_id: Variant in GameData.get_balance_section("weapon_classes"):
		weapon_ids.append(str(weapon_id))
		weapon_picker.add_item(tr("GEAR_WEAPON_%s" % str(weapon_id).to_upper()))
	pick(weapon_picker, weapon_ids, battle.stats.weapon_class)
	gear.add_child(weapon_picker)
	shield_box = _check(gear, tr("UI_PROVING_SHIELD"), battle.stats.has_shield)
	_button(gear, tr("UI_PROVING_APPLY"), apply_character)


func _build_skill(parent: VBoxContainer) -> void:
	_heading(parent, "UI_PROVING_SKILL")
	skill_picker = OptionButton.new()
	skill_picker.add_theme_font_size_override("font_size", FONT_SIZE)
	skill_ids.append("")
	skill_picker.add_item(tr("UI_PROVING_NONE"))
	var class_skills: PackedStringArray = []
	for skill_id: String in GameData.skills:
		var data: Dictionary = GameData.skills[skill_id]
		if (
			str(data.get("class", "")) == battle.class_id
			and str(data.get("behavior", "")) != "basic_attack"
		):
			class_skills.append(skill_id)
	class_skills.sort()
	for skill_id: String in class_skills:
		skill_ids.append(skill_id)
		skill_picker.add_item(tr("SKILL_%s_NAME" % skill_id.to_upper()))
	if not battle.skills.skills.is_empty():
		pick(skill_picker, skill_ids, battle.skills.skills[0].id)
	parent.add_child(skill_picker)
	var row: HBoxContainer = _row(parent)
	_label(row, tr("UI_PROVING_SKILL_LEVEL"))
	skill_level_box = _spin(row, 1, int(config.get("max_skill_level", 20)), 1)
	_button(row, tr("UI_PROVING_APPLY"), apply_skill)
	attack_box = _check(parent, tr("UI_PROVING_BASIC_ATTACK"), battle.basic_attack_enabled)
	attack_box.toggled.connect(set_basic_attack)


func _build_god(parent: VBoxContainer) -> void:
	_heading(parent, "UI_PROVING_GOD")
	god_picker = OptionButton.new()
	god_picker.add_theme_font_size_override("font_size", FONT_SIZE)
	god_ids.append("")
	god_picker.add_item(tr("UI_PROVING_NONE"))
	for god_id: String in battle.god_table:
		var data: Dictionary = battle.god_table[god_id]
		if not RunBlessings.is_blessing(data) and not GodModifier.is_implemented(data):
			continue
		god_ids.append(god_id)
		god_picker.add_item(GodModifier.name_of(god_id))
	parent.add_child(god_picker)
	var row: HBoxContainer = _row(parent)
	_label(row, tr("UI_PROVING_REFINE"))
	refine_box = _spin(row, 0, maxi(ProvingGrounds.max_refine(), 1), 0)
	_button(row, tr("UI_PROVING_APPLY"), apply_god)


func _on_class_selected(index: int) -> void:
	if CLASS_IDS[index] != battle.class_id:
		class_requested.emit(CLASS_IDS[index])


func _heading(parent: Control, key: String) -> void:
	var label: Label = _label(parent, tr(key))
	label.add_theme_color_override("font_color", HEADING_COLOR)


func _row(parent: Control) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	parent.add_child(row)
	return row


func _label(parent: Control, text: String) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.add_theme_font_size_override("font_size", FONT_SIZE)
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(label)
	return label


func _button(parent: Control, text: String, action: Callable) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	button.add_theme_font_size_override("font_size", FONT_SIZE)
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _check(parent: Control, text: String, on: bool) -> CheckBox:
	var box: CheckBox = CheckBox.new()
	box.text = text
	box.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	box.add_theme_font_size_override("font_size", FONT_SIZE)
	box.focus_mode = Control.FOCUS_NONE
	box.button_pressed = on
	parent.add_child(box)
	return box


func _spin(parent: Control, minimum: float, maximum: float, value: float) -> SpinBox:
	var box: SpinBox = SpinBox.new()
	box.min_value = minimum
	box.max_value = maximum
	box.step = 1
	box.value = value
	box.custom_minimum_size = Vector2(SPIN_WIDTH, 0.0)
	box.get_line_edit().add_theme_font_size_override("font_size", FONT_SIZE)
	parent.add_child(box)
	return box
