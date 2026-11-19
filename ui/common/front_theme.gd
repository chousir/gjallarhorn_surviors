class_name FrontTheme
extends RefCounted
## 局外介面的灰盒主題（WP4.2）：按鈕、輸入框、面板在深色背景上看得清楚；選中（toggle）的按鈕是鎏金色。
## 識別色取自 Logo（05-art-direction.md：鐵黑、鎏金）。正式的寫實材質 UI 在階段 8 換掉。

const BUTTON_COLOR: Color = Color(0.2, 0.21, 0.25)
const BUTTON_HOVER_COLOR: Color = Color(0.27, 0.28, 0.33)
const BUTTON_PRESSED_COLOR: Color = Color(0.42, 0.33, 0.14)
const BUTTON_DISABLED_COLOR: Color = Color(0.13, 0.13, 0.15)
const BORDER_COLOR: Color = Color(0.36, 0.37, 0.42)
const GOLD_COLOR: Color = Color(0.86, 0.69, 0.32)
const FONT_COLOR: Color = Color(0.92, 0.92, 0.94)
const FONT_DISABLED_COLOR: Color = Color(0.45, 0.46, 0.5)
const PANEL_COLOR: Color = Color(0.12, 0.12, 0.15, 0.98)
const INPUT_COLOR: Color = Color(0.15, 0.15, 0.18)
const CORNER_RADIUS: int = 6
const CONTENT_MARGIN: float = 10.0


static func build() -> Theme:
	var theme: Theme = Theme.new()
	theme.set_stylebox("normal", "Button", _box(BUTTON_COLOR, BORDER_COLOR, 1))
	theme.set_stylebox("hover", "Button", _box(BUTTON_HOVER_COLOR, BORDER_COLOR, 1))
	theme.set_stylebox("pressed", "Button", _box(BUTTON_PRESSED_COLOR, GOLD_COLOR, 2))
	theme.set_stylebox("hover_pressed", "Button", _box(BUTTON_PRESSED_COLOR, GOLD_COLOR, 2))
	theme.set_stylebox("disabled", "Button", _box(BUTTON_DISABLED_COLOR, BUTTON_DISABLED_COLOR, 1))
	theme.set_stylebox("focus", "Button", _focus_box())
	theme.set_color("font_color", "Button", FONT_COLOR)
	theme.set_color("font_hover_color", "Button", Color.WHITE)
	theme.set_color("font_pressed_color", "Button", Color.WHITE)
	theme.set_color("font_hover_pressed_color", "Button", Color.WHITE)
	theme.set_color("font_focus_color", "Button", FONT_COLOR)
	theme.set_color("font_disabled_color", "Button", FONT_DISABLED_COLOR)
	theme.set_stylebox("normal", "LineEdit", _box(INPUT_COLOR, BORDER_COLOR, 1))
	theme.set_stylebox("focus", "LineEdit", _box(INPUT_COLOR, GOLD_COLOR, 2))
	theme.set_stylebox("panel", "PanelContainer", panel_box(false))
	return theme


## 面板的底框；opaque 時底色完全不透明（主城的視窗：蓋在不做深度測試的 3D 名牌上面）。
static func panel_box(opaque: bool) -> StyleBoxFlat:
	var box: StyleBoxFlat = _box(PANEL_COLOR, BORDER_COLOR, 1)
	if opaque:
		box.bg_color.a = 1.0
	return box


static func _box(color: Color, border: Color, width: int) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = border
	box.set_border_width_all(width)
	box.set_corner_radius_all(CORNER_RADIUS)
	box.set_content_margin_all(CONTENT_MARGIN)
	return box


static func _focus_box() -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.draw_center = false
	box.border_color = GOLD_COLOR.darkened(0.2)
	box.set_border_width_all(1)
	box.set_corner_radius_all(CORNER_RADIUS)
	return box
