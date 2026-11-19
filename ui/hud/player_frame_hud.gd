class_name PlayerFrameHud
extends Control
## 左上角的頭像框（SV-03，WP3.6）：頭像（灰盒：職業色方塊 + 職業名的第一個字）、等級、角色名與職業、
## HP 條（護盾是 HP 條下緣的淡藍細條，長度 = 護盾 ÷ 最大 HP）、本局經驗條、增益圖示列。
## 角色名：從主城出發的遠征是角色的名稱（WP4.5，Arena 呼叫 set_display_name）；直接開遠征場景
## （沒有登入角色）時是預設名（UI_HUD_DEFAULT_NAME）。

const PORTRAIT_SIZE: Vector2 = Vector2(104.0, 104.0)
const BAR_LEFT: float = 120.0
const BAR_WIDTH: float = 380.0
const HP_BAR_HEIGHT: float = 30.0
const XP_BAR_HEIGHT: float = 12.0
const NAME_FONT_SIZE: int = 24
const HP_FONT_SIZE: int = 20
const LEVEL_FONT_SIZE: int = 26
const INITIAL_FONT_SIZE: int = 56
const HP_COLOR: Color = Color(0.8, 0.16, 0.16)
const SHIELD_COLOR: Color = Color(0.6, 0.9, 1.0, 0.95)
const SHIELD_HEIGHT: float = 6.0
const XP_COLOR: Color = Color(0.95, 0.75, 0.3)
const BAR_BACKGROUND: Color = Color(0.08, 0.08, 0.1, 0.85)
const PORTRAIT_BORDER: Color = Color(0.75, 0.65, 0.45)

var portrait: Panel
var initial_label: Label
var level_label: Label
var name_label: Label
var hp_bar: ProgressBar
var shield_bar: ProgressBar
var hp_label: Label
var xp_bar: ProgressBar
var buff_bar: BuffBarHud

var _class_name_text: String = ""


## class_data：classes.json 的職業（頭像顏色用 greybox_body_color）。
func setup(class_id: String, class_data: Dictionary) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(BAR_LEFT + BAR_WIDTH, PORTRAIT_SIZE.y + LEVEL_FONT_SIZE + 16.0)
	portrait = Panel.new()
	portrait.size = PORTRAIT_SIZE
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(str(class_data.get("greybox_body_color", "666666"))).darkened(0.35)
	style.border_color = PORTRAIT_BORDER
	style.set_border_width_all(3)
	style.set_corner_radius_all(int(PORTRAIT_SIZE.x * 0.5))
	portrait.add_theme_stylebox_override("panel", style)
	add_child(portrait)
	var class_name_text: String = tr("CLASS_%s_NAME" % class_id.to_upper())
	initial_label = _label(INITIAL_FONT_SIZE)
	initial_label.text = class_name_text.left(1)
	initial_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	initial_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	initial_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	portrait.add_child(initial_label)
	level_label = _label(LEVEL_FONT_SIZE)
	level_label.position = Vector2(0.0, PORTRAIT_SIZE.y + 2.0)
	level_label.size = Vector2(PORTRAIT_SIZE.x, LEVEL_FONT_SIZE + 8.0)
	level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(level_label)
	_class_name_text = class_name_text
	name_label = _label(NAME_FONT_SIZE)
	set_display_name("")
	name_label.position = Vector2(BAR_LEFT, 0.0)
	add_child(name_label)
	hp_bar = make_bar(HP_COLOR, BAR_BACKGROUND)
	hp_bar.position = Vector2(BAR_LEFT, 36.0)
	hp_bar.size = Vector2(BAR_WIDTH, HP_BAR_HEIGHT)
	add_child(hp_bar)
	# 護盾是貼在 HP 條下緣的一條細條（疊在整條上會把 HP 的顏色蓋掉）。
	shield_bar = make_bar(SHIELD_COLOR, Color.TRANSPARENT)
	shield_bar.position = hp_bar.position + Vector2(0.0, HP_BAR_HEIGHT - SHIELD_HEIGHT)
	shield_bar.size = Vector2(BAR_WIDTH, SHIELD_HEIGHT)
	add_child(shield_bar)
	hp_label = _label(HP_FONT_SIZE)
	hp_label.position = hp_bar.position
	hp_label.size = hp_bar.size
	hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(hp_label)
	xp_bar = make_bar(XP_COLOR, BAR_BACKGROUND)
	xp_bar.position = Vector2(BAR_LEFT, 36.0 + HP_BAR_HEIGHT + 6.0)
	xp_bar.size = Vector2(BAR_WIDTH, XP_BAR_HEIGHT)
	add_child(xp_bar)
	buff_bar = BuffBarHud.new()
	buff_bar.position = Vector2(BAR_LEFT, xp_bar.position.y + XP_BAR_HEIGHT + 10.0)
	add_child(buff_bar)


## 角色名（空字串 = 預設名「遠征者」）＋職業。
func set_display_name(display_name: String) -> void:
	var shown: String = display_name if not display_name.is_empty() else tr("UI_HUD_DEFAULT_NAME")
	name_label.text = tr("UI_HUD_NAME_CLASS") % [shown, _class_name_text]


func refresh(battle: Battle) -> void:
	var run: RunState = battle.run
	level_label.text = tr("UI_HUD_LEVEL") % run.level
	hp_bar.max_value = run.max_hp
	hp_bar.value = run.hp
	shield_bar.max_value = run.max_hp
	shield_bar.value = minf(run.shield, run.max_hp)
	shield_bar.visible = run.shield > 0.0
	if run.shield > 0.0:
		hp_label.text = (
			tr("UI_HUD_HP_SHIELD") % [ceili(run.hp), ceili(run.max_hp), ceili(run.shield)]
		)
	else:
		hp_label.text = tr("UI_HUD_HP") % [ceili(run.hp), ceili(run.max_hp)]
	xp_bar.max_value = run.xp_to_next
	xp_bar.value = run.xp
	buff_bar.refresh(battle)


## 頭像框的下緣（畫布座標），一般神祇的圖示列排在它下面。
func bottom() -> float:
	var buffs: float = buff_bar.position.y + BuffBarHud.SLOT_SIZE.y
	return position.y + maxf(PORTRAIT_SIZE.y + LEVEL_FONT_SIZE + 12.0, buffs)


static func make_bar(fill_color: Color, background_color: Color) -> ProgressBar:
	var bar: ProgressBar = ProgressBar.new()
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill: StyleBoxFlat = StyleBoxFlat.new()
	fill.bg_color = fill_color
	var background: StyleBoxFlat = StyleBoxFlat.new()
	background.bg_color = background_color
	bar.add_theme_stylebox_override("fill", fill)
	bar.add_theme_stylebox_override("background", background)
	return bar


static func _label(font_size: int) -> Label:
	var label: Label = Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 6)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
