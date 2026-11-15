class_name DebugPanel
extends CanvasLayer
## 除錯面板（WP2.3，只在開發版出現：Arena 以 OS.is_debug_build() 判斷）。F1 開關。
## 可以：學會或移除技能、設定技能等級、調整六項素質、在玩家周圍生成指定的怪、切換無敵、調整時間倍率。
## 介面在程式中建立（預設主題），文字走翻譯表。離開場景時把時間倍率恢復為 1。

const ACTION_TOGGLE: StringName = &"toggle_debug_panel"
const MARGIN: float = 16.0
const FONT_SIZE: int = 20
const PANEL_WIDTH: float = 420.0
const SPIN_WIDTH: float = 86.0
const MAX_ATTRIBUTE: int = 300
const MAX_SKILL_LEVEL: int = 20
const MAX_SPAWN: int = 200
## 生成的怪放在玩家周圍這個距離的圓上。
const SPAWN_RING: float = 9.0
const TIME_SCALE_MIN: float = 0.25
const TIME_SCALE_MAX: float = 4.0

var battle: Battle
var panel: PanelContainer
var skill_picker: OptionButton
var level_box: SpinBox
var attribute_boxes: Dictionary[StringName, SpinBox] = {}
var monster_picker: OptionButton
var spawn_count: SpinBox
var invincible: CheckBox
var weapon_picker: OptionButton
var shield_box: CheckBox
## 抽選特權的等級（WP3.4；階段 6 之前從這裡設定）。
var privilege_boxes: Dictionary[String, SpinBox] = {}
## 普攻被動的等級（WP3B.2；階段 5 的天賦樹之前從這裡設定）。只列出目前職業的被動。
var passive_boxes: Dictionary[String, SpinBox] = {}
var time_scale: HSlider
var time_scale_label: Label
var status_label: Label

var _skill_ids: PackedStringArray = []


func _ready() -> void:
	layer = 10
	panel = PanelContainer.new()
	panel.position = Vector2(MARGIN, 64.0)
	panel.custom_minimum_size = Vector2(PANEL_WIDTH, 0.0)
	panel.visible = false
	add_child(panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	panel.add_child(column)
	column.add_child(_label(tr("UI_DEBUG_TITLE")))
	_build_skills(column)
	_build_attributes(column)
	_build_weapon(column)
	_build_privileges(column)
	_build_passives(column)
	_build_spawn(column)
	_build_toggles(column)
	status_label = _label("")
	column.add_child(status_label)


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(ACTION_TOGGLE):
		toggle()
		get_viewport().set_input_as_handled()


func toggle() -> void:
	panel.visible = not panel.visible
	if panel.visible:
		_refresh()


# ---- 動作（情境也直接呼叫） ----


func learn(skill_id: String) -> bool:
	var learned: bool = battle.learn_skill(GameData.get_skill(skill_id)) != null
	_refresh()
	return learned


func forget(skill_id: String) -> void:
	battle.skills.remove_skill(battle, skill_id)
	_refresh()


func set_level(skill_id: String, level: int) -> void:
	var skill: SkillInstance = battle.skills.get_skill(skill_id)
	if skill != null:
		skill.level = level
	_refresh()


## 把六項素質設成指定值（取代原本的素質修正），並重算最大 HP。
func set_attributes(values: Dictionary[StringName, float]) -> void:
	var block: StatBlock = battle.stats.block
	block.remove_by_source(CharacterStats.ATTRIBUTE_SOURCE)
	for stat_id: StringName in StatIds.ATTRIBUTES:
		block.add_modifier(
			Modifier.flat(
				stat_id,
				values.get(stat_id, 0.0),
				CharacterStats.ATTRIBUTE_SOURCE,
				Modifier.SourceKind.ATTRIBUTE
			)
		)
	battle.refresh_stats()
	_refresh()


## 在玩家周圍的圓上平均生成 amount 隻指定的怪。
func spawn(monster_id: String, amount: int) -> int:
	var enemies: EnemyManager = battle.enemies
	var type_index: int = enemies.type_index_of(monster_id)
	var spawned: int = 0
	for k: int in amount:
		var angle: float = TAU * float(k) / float(maxi(amount, 1))
		var at: Vector2 = battle.motor.position + Vector2.from_angle(angle) * SPAWN_RING
		if enemies.spawn(type_index, at) != EnemyManager.NONE:
			spawned += 1
	return spawned


## 設定抽選特權的等級；本局剩下的次數同時重設為新的等級（WP3.4）。
func set_privilege_level(id: String, level: int) -> void:
	battle.privileges.set_level(id, level)
	var box: SpinBox = privilege_boxes.get(id)
	if box != null:
		box.set_value_no_signal(battle.privileges.levels[id])
	_refresh()


## 設定普攻被動的等級（0 = 關閉；WP3B.2）。不是目前職業普攻的被動時沒有效果。
func set_passive_level(id: String, level: int) -> void:
	var data: Dictionary = GameData.passives.get(id, {})
	battle.attack.set_passive(data, level)
	var box: SpinBox = passive_boxes.get(id)
	if box != null:
		box.set_value_no_signal(int(battle.attack.passive_levels.get(id, 0)))
	_refresh()


func set_invincible(on: bool) -> void:
	battle.player_damage_enabled = not on
	_refresh()


func set_time_scale(value: float) -> void:
	Engine.time_scale = clampf(value, TIME_SCALE_MIN, TIME_SCALE_MAX)
	if time_scale_label != null:
		time_scale_label.text = tr("UI_DEBUG_TIME_SCALE") % Engine.time_scale


# ---- 介面 ----


func _build_skills(column: VBoxContainer) -> void:
	column.add_child(_label(tr("UI_DEBUG_SKILLS")))
	skill_picker = OptionButton.new()
	for skill_id: String in GameData.skills:
		# 普攻不佔技能欄，不列出。
		if str(GameData.skills[skill_id].get("behavior", "")) != "basic_attack":
			_skill_ids.append(skill_id)
	_skill_ids.sort()
	for skill_id: String in _skill_ids:
		skill_picker.add_item("%s（%s）" % [tr("SKILL_%s_NAME" % skill_id.to_upper()), skill_id])
	column.add_child(skill_picker)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_child(_button(tr("UI_DEBUG_LEARN"), _on_learn))
	row.add_child(_button(tr("UI_DEBUG_REMOVE"), _on_remove))
	level_box = _spin(1, MAX_SKILL_LEVEL, 1)
	row.add_child(level_box)
	row.add_child(_button(tr("UI_DEBUG_SET_LEVEL"), _on_set_level))
	column.add_child(row)


func _build_attributes(column: VBoxContainer) -> void:
	column.add_child(_label(tr("UI_DEBUG_ATTRIBUTES")))
	var grid: GridContainer = GridContainer.new()
	grid.columns = 6
	for stat_id: StringName in StatIds.ATTRIBUTES:
		var name_label: Label = _label(String(stat_id).to_upper())
		name_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		grid.add_child(name_label)
		var box: SpinBox = _spin(0, MAX_ATTRIBUTE, int(battle.stats.attribute(stat_id)))
		attribute_boxes[stat_id] = box
		grid.add_child(box)
	column.add_child(grid)
	column.add_child(_button(tr("UI_DEBUG_APPLY"), _apply_attribute_boxes))


func _build_weapon(column: VBoxContainer) -> void:
	column.add_child(_label(tr("UI_DEBUG_WEAPON")))
	var row: HBoxContainer = HBoxContainer.new()
	weapon_picker = OptionButton.new()
	var weapons: Array = GameData.get_balance_section("weapon_classes").keys()
	for weapon_id: Variant in weapons:
		weapon_picker.add_item(str(weapon_id))
	weapon_picker.select(maxi(0, weapons.find(battle.stats.weapon_class)))
	weapon_picker.item_selected.connect(_on_weapon_selected)
	row.add_child(weapon_picker)
	shield_box = CheckBox.new()
	shield_box.text = tr("UI_DEBUG_SHIELD")
	shield_box.add_theme_font_size_override("font_size", FONT_SIZE)
	shield_box.button_pressed = battle.stats.has_shield
	shield_box.toggled.connect(set_shield)
	row.add_child(shield_box)
	column.add_child(row)


## 切換武器類別（影響普攻間隔與技能的武器限制）。
func set_weapon(weapon_id: String) -> void:
	battle.stats.weapon_class = weapon_id
	_refresh()


func set_shield(on: bool) -> void:
	battle.stats.has_shield = on
	_refresh()


func _on_weapon_selected(index: int) -> void:
	set_weapon(weapon_picker.get_item_text(index))


func _build_privileges(column: VBoxContainer) -> void:
	column.add_child(_label(tr("UI_DEBUG_PRIVILEGES")))
	var grid: GridContainer = GridContainer.new()
	grid.columns = 4
	var privileges: DraftPrivileges = battle.privileges
	for id: String in DraftPrivileges.IDS:
		var name_label: Label = _label(tr("PRIVILEGE_%s_NAME" % id.to_upper()))
		name_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		grid.add_child(name_label)
		var box: SpinBox = _spin(0, int(privileges.max_levels[id]), int(privileges.levels[id]))
		box.value_changed.connect(func(value: float) -> void: set_privilege_level(id, int(value)))
		privilege_boxes[id] = box
		grid.add_child(box)
	column.add_child(grid)


func _build_passives(column: VBoxContainer) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	for id: String in GameData.passives:
		var data: Dictionary = GameData.passives[id]
		if str(data.get("skill", "")) != battle.attack.id:
			continue
		var name_label: Label = _label(tr("%s_NAME" % id.to_upper()))
		name_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		row.add_child(name_label)
		var level: int = int(battle.attack.passive_levels.get(id, 0))
		var box: SpinBox = _spin(0, int(data.get("max_level", 0)), level)
		box.value_changed.connect(_on_passive_changed.bind(id))
		passive_boxes[id] = box
		row.add_child(box)
	if passive_boxes.is_empty():
		return
	column.add_child(_label(tr("UI_DEBUG_PASSIVES")))
	column.add_child(row)


func _on_passive_changed(value: float, id: String) -> void:
	set_passive_level(id, int(value))


func _build_spawn(column: VBoxContainer) -> void:
	column.add_child(_label(tr("UI_DEBUG_SPAWN")))
	var row: HBoxContainer = HBoxContainer.new()
	monster_picker = OptionButton.new()
	for monster: Dictionary in GameData.monsters:
		monster_picker.add_item(str(monster.get("id", "")))
	row.add_child(monster_picker)
	spawn_count = _spin(1, MAX_SPAWN, 10)
	row.add_child(spawn_count)
	row.add_child(_button(tr("UI_DEBUG_SPAWN_BUTTON"), _on_spawn))
	column.add_child(row)


func _build_toggles(column: VBoxContainer) -> void:
	invincible = CheckBox.new()
	invincible.text = tr("UI_DEBUG_INVINCIBLE")
	invincible.add_theme_font_size_override("font_size", FONT_SIZE)
	invincible.toggled.connect(set_invincible)
	column.add_child(invincible)
	time_scale_label = _label("")
	column.add_child(time_scale_label)
	time_scale = HSlider.new()
	time_scale.min_value = TIME_SCALE_MIN
	time_scale.max_value = TIME_SCALE_MAX
	time_scale.step = 0.25
	time_scale.value = 1.0
	time_scale.value_changed.connect(set_time_scale)
	column.add_child(time_scale)
	set_time_scale(1.0)


func _on_learn() -> void:
	learn(_picked_skill())


func _on_remove() -> void:
	forget(_picked_skill())


func _on_set_level() -> void:
	set_level(_picked_skill(), int(level_box.value))


func _on_spawn() -> void:
	spawn(monster_picker.get_item_text(monster_picker.selected), int(spawn_count.value))


func _apply_attribute_boxes() -> void:
	var values: Dictionary[StringName, float] = {}
	for stat_id: StringName in attribute_boxes:
		values[stat_id] = attribute_boxes[stat_id].value
	set_attributes(values)


func _picked_skill() -> String:
	return _skill_ids[skill_picker.selected] if skill_picker.selected >= 0 else ""


## 更新狀態列：目前的技能與等級、ATK／MATK、最大 HP。
func _refresh() -> void:
	if status_label == null:
		return
	var learned: PackedStringArray = []
	for skill: SkillInstance in battle.skills.skills:
		learned.append("%s Lv.%d" % [tr("SKILL_%s_NAME" % skill.id.to_upper()), skill.level])
	status_label.text = (
		tr("UI_DEBUG_STATUS")
		% [
			"、".join(learned) if not learned.is_empty() else "—",
			battle.stats.atk(),
			battle.stats.matk(),
			battle.run.max_hp
		]
	)
	for stat_id: StringName in attribute_boxes:
		attribute_boxes[stat_id].set_value_no_signal(battle.stats.attribute(stat_id))
	invincible.set_pressed_no_signal(not battle.player_damage_enabled)
	shield_box.set_pressed_no_signal(battle.stats.has_shield)


func _label(text: String) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", FONT_SIZE)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _button(text: String, action: Callable) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.add_theme_font_size_override("font_size", FONT_SIZE)
	button.pressed.connect(action)
	return button


func _spin(minimum: int, maximum: int, value: int) -> SpinBox:
	var box: SpinBox = SpinBox.new()
	box.min_value = minimum
	box.max_value = maximum
	box.step = 1
	box.value = value
	box.custom_minimum_size = Vector2(SPIN_WIDTH, 0.0)
	return box
