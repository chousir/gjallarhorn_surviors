class_name DodgeSlotHud
extends VBoxContainer
## 閃避的冷卻格（SX-37）：技能列右邊一格，圖示（灰盒佔位圖）與冷卻（由下往上變暗 + 剩餘秒數），
## 格子下面是名稱（衝刺／瞬移）與按鍵。按下卻沒有發動（冷卻中、定身：Battle.dodge_denials
## 變多）時格子閃紅。滑鼠停在格子上顯示說明（距離、時間、無敵、冷卻取自職業資料）。
## 職業沒有閃避時整格不顯示。介面在程式中建立（灰盒），文字走翻譯表。

const SLOT_SIZE: Vector2 = SkillBarHud.SLOT_SIZE
const ICON: Texture2D = SkillBarHud.ICON
const COOLDOWN_SHADE: Color = SkillBarHud.COOLDOWN_SHADE
## 圖示的色調：和技能格的佔位圖分得開。
const ICON_TINT: Color = Color(0.7, 0.95, 1.0)
const DENIED_COLOR: Color = Color(1.0, 0.25, 0.2, 0.55)
const DENIED_FLASH_TIME: float = 0.25
const FONT_SIZE: int = 28
const CAPTION_FONT_SIZE: int = SkillBarHud.CAPTION_FONT_SIZE
const TOOLTIP_FONT_SIZE: int = SkillBarHud.TOOLTIP_FONT_SIZE
const TOOLTIP_WIDTH: float = 380.0
const TOOLTIP_GAP: float = SkillBarHud.TOOLTIP_GAP
const TOOLTIP_PADDING: float = 10.0
## 冷卻秒數小於這個值就不寫。
const COOLDOWN_TEXT_MIN: float = 0.05

var battle: Battle
var slot: Panel
var name_label: Label
var key_label: Label
var cooldown_label: Label
var tooltip: PanelContainer
var tooltip_label: Label

var _shade: ColorRect
var _denied: ColorRect
var _seen_denials: int = 0
var _denied_timer: float = 0.0


func setup(owner_battle: Battle, tooltip_parent: Node) -> void:
	battle = owner_battle
	_seen_denials = battle.dodge_denials
	add_theme_constant_override("separation", 0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = not battle.motor.dodge_kind.is_empty()
	slot = Panel.new()
	slot.custom_minimum_size = SLOT_SIZE
	slot.mouse_filter = Control.MOUSE_FILTER_STOP
	slot.mouse_entered.connect(show_tooltip)
	slot.mouse_exited.connect(hide_tooltip)
	var icon: TextureRect = TextureRect.new()
	icon.texture = ICON
	icon.modulate = ICON_TINT
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(icon)
	_shade = _overlay(COOLDOWN_SHADE)
	_shade.anchor_top = 1.0
	_denied = _overlay(DENIED_COLOR)
	_denied.visible = false
	cooldown_label = _label(FONT_SIZE)
	cooldown_label.set_anchors_preset(Control.PRESET_CENTER)
	cooldown_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	cooldown_label.grow_vertical = Control.GROW_DIRECTION_BOTH
	slot.add_child(cooldown_label)
	add_child(slot)
	name_label = _caption()
	name_label.text = tr(_name_key())
	key_label = _caption()
	key_label.text = tr("UI_DODGE_KEY_SHORT")
	_build_tooltip(tooltip_parent)


## 每幀更新冷卻與閃紅。
func refresh(delta: float) -> void:
	if not visible:
		return
	var motor: PlayerMotor = battle.motor
	var fraction: float = (
		clampf(motor.dodge_cooldown_left / motor.dodge_cooldown, 0.0, 1.0)
		if motor.dodge_cooldown > 0.0
		else 0.0
	)
	_shade.anchor_top = 1.0 - fraction
	cooldown_label.text = (
		"%.1f" % motor.dodge_cooldown_left if motor.dodge_cooldown_left > COOLDOWN_TEXT_MIN else ""
	)
	if battle.dodge_denials != _seen_denials:
		_seen_denials = battle.dodge_denials
		_denied_timer = DENIED_FLASH_TIME
	_denied_timer = maxf(_denied_timer - delta, 0.0)
	_denied.visible = _denied_timer > 0.0
	_denied.color.a = DENIED_COLOR.a * _denied_timer / DENIED_FLASH_TIME
	if tooltip.visible:
		_place_tooltip()


## 正在閃紅（情境用）。
func is_flashing() -> bool:
	return _denied.visible


func show_tooltip() -> void:
	tooltip_label.text = description()
	tooltip.visible = true
	_place_tooltip()


## 說明排在格子上方、右緣對齊格子（格子在畫面偏右，往左展開才不會超出畫面）。
func _place_tooltip() -> void:
	tooltip.reset_size()
	var rect: Rect2 = slot.get_global_rect()
	var size: Vector2 = tooltip.get_combined_minimum_size()
	tooltip.position = Vector2(rect.end.x - size.x, rect.position.y - size.y - TOOLTIP_GAP)


func hide_tooltip() -> void:
	tooltip.visible = false


## 說明文字：名稱、效果（距離、時間、無敵、冷卻取自職業資料）、按鍵。
func description() -> String:
	var motor: PlayerMotor = battle.motor
	var body: String = (
		(
			tr("UI_DODGE_BLINK_DESC")
			% [
				_number(motor.dodge_distance),
				_number(motor.dodge_invulnerable),
				_number(motor.dodge_cooldown),
			]
		)
		if motor.dodge_kind == DodgeRules.KIND_BLINK
		else (
			tr("UI_DODGE_DASH_DESC")
			% [
				_number(motor.dodge_duration),
				_number(motor.dodge_distance),
				_number(motor.dodge_invulnerable),
				_number(motor.dodge_cooldown),
			]
		)
	)
	return "\n".join([tr(_name_key()), body, tr("UI_DODGE_KEY")])


func _name_key() -> String:
	return (
		"UI_DODGE_BLINK_NAME"
		if battle.motor.dodge_kind == DodgeRules.KIND_BLINK
		else "UI_DODGE_DASH_NAME"
	)


## 最多兩位小數、去掉多餘的 0（4 → 「4」、0.15 → 「0.15」）。
static func _number(value: float) -> String:
	return ("%.2f" % value).rstrip("0").rstrip(".")


func _build_tooltip(parent: Node) -> void:
	tooltip = PanelContainer.new()
	tooltip.visible = false
	tooltip.custom_minimum_size = Vector2(TOOLTIP_WIDTH, 0.0)
	tooltip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = SkillBarHud.TOOLTIP_COLOR
	style.border_color = SkillBarHud.TOOLTIP_BORDER
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(TOOLTIP_PADDING)
	tooltip.add_theme_stylebox_override("panel", style)
	tooltip_label = Label.new()
	tooltip_label.add_theme_font_size_override("font_size", TOOLTIP_FONT_SIZE)
	tooltip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# 自動換行的 Label 沒有最小寬度時會一個字一行，面板被撐成細長條。
	tooltip_label.custom_minimum_size = Vector2(TOOLTIP_WIDTH - TOOLTIP_PADDING * 2.0, 0.0)
	tooltip.add_child(tooltip_label)
	parent.add_child(tooltip)


func _overlay(color: Color) -> ColorRect:
	var rect: ColorRect = ColorRect.new()
	rect.color = color
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(rect)
	return rect


## 格子下面的一行字：寬度和格子相同，太長時以「…」截斷。
func _caption() -> Label:
	var label: Label = _label(CAPTION_FONT_SIZE)
	label.custom_minimum_size = Vector2(SLOT_SIZE.x, 0.0)
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.clip_text = true
	add_child(label)
	return label


func _label(font_size: int) -> Label:
	var label: Label = Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 5)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
