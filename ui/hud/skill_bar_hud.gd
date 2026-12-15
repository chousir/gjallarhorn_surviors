class_name SkillBarHud
extends HBoxContainer
## 技能列（SV-04）：普攻 + 主動技能欄（SkillCaster.max_slots 格），顯示圖示（灰盒佔位圖）、冷卻（由下往上變暗 + 剩餘秒數），
## 名稱與等級寫在格子下面（寫在格子裡會和置中的冷卻秒數重疊）。
## 滑鼠停在格子上時顯示拆解 tooltip（SV-05，內容由 SkillTooltip 產生）。tooltip 是 HUD 自己畫的面板，
## 不用引擎的浮動提示，截圖與情境才看得到。介面在程式中建立（灰盒），文字走翻譯表。
## 升級畫面（LevelUpPanel）也用同一個元件顯示技能欄（tooltip 改在格子下方）。

const SLOT_SIZE: Vector2 = Vector2(80.0, 80.0)
const ICON: Texture2D = preload("res://assets/icons/skill_placeholder.png")
const COOLDOWN_SHADE: Color = Color(0.0, 0.0, 0.0, 0.65)
const FONT_SIZE: int = 18
const CAPTION_FONT_SIZE: int = 16
const SEPARATION: int = 14
const TOOLTIP_FONT_SIZE: int = 22
const TOOLTIP_WIDTH: float = 420.0
const TOOLTIP_GAP: float = 12.0
## tooltip 的底色不透明：升級畫面上會疊在卡片上。
const TOOLTIP_COLOR: Color = Color(0.06, 0.07, 0.1, 0.97)
const TOOLTIP_BORDER: Color = Color(0.55, 0.6, 0.7)

var battle: Battle
var slots: Array[Control] = []
var tooltip: PanelContainer
var tooltip_label: Label
## 目前顯示 tooltip 的格子（-1 = 沒有）。
var hovered: int = -1
## tooltip 顯示在格子下方（預設上方）。
var tooltip_below: bool = false

var _shades: Array[ColorRect] = []
var _cooldown_labels: Array[Label] = []
var _level_labels: Array[Label] = []
var _name_labels: Array[Label] = []


func setup(owner_battle: Battle, tooltip_parent: Node) -> void:
	battle = owner_battle
	add_theme_constant_override("separation", SEPARATION)
	for index: int in 1 + battle.skills.max_slots:
		_add_slot(index)
	tooltip = PanelContainer.new()
	tooltip.visible = false
	tooltip.custom_minimum_size = Vector2(TOOLTIP_WIDTH, 0.0)
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = TOOLTIP_COLOR
	style.border_color = TOOLTIP_BORDER
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(10.0)
	tooltip.add_theme_stylebox_override("panel", style)
	tooltip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tooltip_label = Label.new()
	tooltip_label.add_theme_font_size_override("font_size", TOOLTIP_FONT_SIZE)
	tooltip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tooltip.add_child(tooltip_label)
	tooltip_parent.add_child(tooltip)


## 整列的寬度（setup 之後才有格子）。
func bar_width() -> float:
	return slots.size() * SLOT_SIZE.x + (slots.size() - 1) * SEPARATION


## 每幀更新：各格的名稱、等級、冷卻；tooltip 顯示中就重算內容。
func refresh() -> void:
	var skills: Array[SkillInstance] = battle.skills.skills
	for index: int in slots.size():
		var name_text: String = ""
		var level_text: String = ""
		var remaining: float = 0.0
		var total: float = 0.0
		if index == 0:
			name_text = SkillTooltip.tr_key("SKILL_%s_NAME" % battle.attack.id.to_upper())
			level_text = SkillTooltip.tr_key("UI_SKILLBAR_LEVEL") % battle.attack.level
			remaining = battle.attack.cooldown
			total = battle.attack.interval
		elif index - 1 < skills.size():
			var skill: SkillInstance = skills[index - 1]
			name_text = SkillTooltip.tr_key("SKILL_%s_NAME" % skill.id.to_upper())
			level_text = SkillTooltip.tr_key("UI_SKILLBAR_LEVEL") % skill.level
			remaining = skill.cooldown_remaining
			total = skill.cooldown(battle.stats)
		else:
			name_text = SkillTooltip.tr_key("UI_SKILLBAR_EMPTY")
		_name_labels[index].text = name_text
		_level_labels[index].text = level_text
		var fraction: float = clampf(remaining / total, 0.0, 1.0) if total > 0.0 else 0.0
		_shades[index].anchor_top = 1.0 - fraction
		_cooldown_labels[index].text = "%.1f" % remaining if remaining > 0.05 else ""
	if hovered >= 0:
		_fill_tooltip(hovered)


## 顯示某一格的 tooltip（滑鼠停留時呼叫；情境也可以直接呼叫）。
func show_tooltip(index: int) -> void:
	hovered = index
	_fill_tooltip(index)
	tooltip.visible = not tooltip_label.text.is_empty()


func hide_tooltip() -> void:
	hovered = -1
	tooltip.visible = false


## 第 index 格的名稱與等級文字（情境用）。
func slot_text(index: int) -> String:
	return "%s %s" % [_name_labels[index].text, _level_labels[index].text]


func _fill_tooltip(index: int) -> void:
	var lines: PackedStringArray = []
	if index == 0:
		lines = SkillTooltip.basic_lines(battle)
	elif index - 1 < battle.skills.skills.size():
		lines = SkillTooltip.lines(battle, battle.skills.skills[index - 1])
	tooltip_label.text = "\n".join(lines)
	tooltip.reset_size()
	var slot: Control = slots[index]
	var rect: Rect2 = slot.get_global_rect()
	var y: float = rect.position.y - tooltip.get_combined_minimum_size().y - TOOLTIP_GAP
	if tooltip_below:
		# 格子下面還有名稱與等級兩行字，tooltip 排在整欄的下面。
		y = (slot.get_parent() as Control).get_global_rect().end.y + TOOLTIP_GAP
	tooltip.position = Vector2(rect.position.x, y)


func _add_slot(index: int) -> void:
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var slot: Panel = Panel.new()
	slot.custom_minimum_size = SLOT_SIZE
	slot.mouse_filter = Control.MOUSE_FILTER_STOP
	slot.mouse_entered.connect(show_tooltip.bind(index))
	slot.mouse_exited.connect(hide_tooltip)
	var icon: TextureRect = TextureRect.new()
	icon.texture = ICON
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(icon)
	var shade: ColorRect = ColorRect.new()
	shade.color = COOLDOWN_SHADE
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.anchor_top = 1.0
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(shade)
	var cooldown_label: Label = _label(Control.PRESET_CENTER)
	cooldown_label.add_theme_font_size_override("font_size", FONT_SIZE + 10)
	slot.add_child(cooldown_label)
	column.add_child(slot)
	var name_label: Label = _caption()
	column.add_child(name_label)
	var level_label: Label = _caption()
	column.add_child(level_label)
	add_child(column)
	slots.append(slot)
	_shades.append(shade)
	_name_labels.append(name_label)
	_level_labels.append(level_label)
	_cooldown_labels.append(cooldown_label)


## 格子下面的一行字（名稱或等級）：寬度和格子相同，太長時以「…」截斷。
func _caption() -> Label:
	var label: Label = Label.new()
	label.add_theme_font_size_override("font_size", CAPTION_FONT_SIZE)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 5)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.custom_minimum_size = Vector2(SLOT_SIZE.x, 0.0)
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.clip_text = true
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _label(preset: Control.LayoutPreset) -> Label:
	var label: Label = Label.new()
	label.add_theme_font_size_override("font_size", FONT_SIZE)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 5)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.set_anchors_preset(preset)
	label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
