class_name TitleScreen
extends Control
## 標題畫面（WP4.2）：Logo（assets/branding/）、中文副標、開始、設定、離開。
## Logo 是白底的圖，背景用接近白的顏色接起來；正式的背景與音樂在階段 8（phase-08 的標題畫面）。

signal start_pressed
signal settings_pressed
signal quit_pressed

const LOGO_PATH: String = "res://assets/branding/logo_source.jpg"
## 把 Logo 的白底（含 JPG 的壓縮雜訊）換成背景色。
const LOGO_MATTE_SHADER: String = "res://ui/main/logo_matte.gdshader"
const BACKGROUND_COLOR: Color = Color(0.992, 0.992, 0.988)
const LOGO_SIZE: Vector2 = Vector2(1180.0, 660.0)
const SUBTITLE_COLOR: Color = Color(0.16, 0.14, 0.12)
const SUBTITLE_FONT_SIZE: int = 34
const BUTTON_FONT_SIZE: int = 32
const BUTTON_SIZE: Vector2 = Vector2(360.0, 66.0)

var start_button: Button
var settings_button: Button
var quit_button: Button


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _ready() -> void:
	var background: ColorRect = ColorRect.new()
	background.color = BACKGROUND_COLOR
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	center.add_child(column)
	var logo: TextureRect = TextureRect.new()
	logo.texture = load(LOGO_PATH) as Texture2D
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = LOGO_SIZE
	var matte: ShaderMaterial = ShaderMaterial.new()
	matte.shader = load(LOGO_MATTE_SHADER) as Shader
	matte.set_shader_parameter("background", BACKGROUND_COLOR)
	logo.material = matte
	column.add_child(logo)
	var subtitle: Label = Label.new()
	subtitle.text = "UI_APP_SUBTITLE"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", SUBTITLE_FONT_SIZE)
	subtitle.add_theme_color_override("font_color", SUBTITLE_COLOR)
	column.add_child(subtitle)
	var buttons: VBoxContainer = VBoxContainer.new()
	buttons.add_theme_constant_override("separation", 14)
	buttons.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(buttons)
	start_button = _button(buttons, "UI_TITLE_START", start_pressed.emit)
	settings_button = _button(buttons, "UI_TITLE_SETTINGS", settings_pressed.emit)
	quit_button = _button(buttons, "UI_TITLE_QUIT", quit_pressed.emit)


func focus_default() -> void:
	start_button.grab_focus()


static func _button(parent: Control, key: String, handler: Callable) -> Button:
	var button: Button = Button.new()
	button.text = key
	button.custom_minimum_size = BUTTON_SIZE
	button.add_theme_font_size_override("font_size", BUTTON_FONT_SIZE)
	button.pressed.connect(handler)
	parent.add_child(button)
	return button
