class_name CardFace
extends Button
## 卡片頁右欄的一張卡（2026-12-04 使用者：頭目不在血條旁寫屬性與種族，改由卡片揭露）。
## - 正面：卡名、圖示（灰盒佔位：屬性色的底與怪物名稱）、來源怪物的屬性與種族。
## - 背面：卡片加的能力（一行一個）與可插部位。
## 點一下翻面；換一張卡時回到正面。

const CARD_SIZE: Vector2 = Vector2(320.0, 450.0)
const ART_HEIGHT: float = 230.0
const TITLE_FONT_SIZE: int = 24
const ART_FONT_SIZE: int = 30
const BODY_FONT_SIZE: int = 22
const SWATCH_SIZE: Vector2 = Vector2(20.0, 20.0)
const MARGIN: int = 16
const BORDER_WIDTH: int = 3
const CORNER_RADIUS: int = 10
const CARD_BG: Color = Color(0.14, 0.12, 0.1)
const BACK_BG: Color = Color(0.1, 0.11, 0.15)
## 圖示的底色：屬性色往黑色混這個比例。
const ART_DARKEN: float = 0.55
## 翻面：先縮到 0 再展開，各半。
const FLIP_SECONDS: float = 0.24

var card_id: String = ""
var showing_back: bool = false

var front: VBoxContainer
var back: VBoxContainer
var title_label: Label
var art_rect: ColorRect
var art_label: Label
var element_swatch: ColorRect
var element_label: Label
var race_label: Label
var back_title: Label
var effects_label: Label
var slots_label: Label
var _tween: Tween


func _init() -> void:
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = CARD_SIZE
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_build_front()
	_build_back()
	pressed.connect(flip)
	resized.connect(func() -> void: pivot_offset = size * 0.5)
	_apply_side()


## 顯示一張卡（回到正面）。catalog 是卡片表；monster 是來源怪物的資料（找不到時空字典）。
func show_card(id: String, catalog: CardCatalog, monster: Dictionary, elements: Dictionary) -> void:
	card_id = id
	showing_back = false
	if _tween != null and _tween.is_valid():
		_tween.kill()
	scale = Vector2.ONE
	var element: String = element_of(monster)
	title_label.text = CardText.name_of(id)
	art_label.text = EventHud.monster_label(GearDrops.card_monster(id))
	var color: Color = element_color(elements, element)
	art_rect.color = color.lerp(Color.BLACK, ART_DARKEN)
	element_swatch.color = color
	element_label.text = TranslationServer.translate(GearText.element_name_key(element))
	race_label.text = TranslationServer.translate(
		GearText.target_name_key(str(monster.get("race", "")))
	)
	effects_label.text = "\n".join(CardText.effect_lines(id, catalog))
	var slot_names: PackedStringArray = []
	for slot_type: String in catalog.slots_of(id):
		slot_names.append(GearText.slot_name(slot_type))
	slots_label.text = TranslationServer.translate("UI_CARD_PAGE_SLOTS") % "、".join(slot_names)
	_apply_side()


## 翻面（有動畫；headless 或測試時一樣會換面，只是看不到）。
func flip() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "scale:x", 0.0, FLIP_SECONDS * 0.5)
	_tween.tween_callback(_swap_side)
	_tween.tween_property(self, "scale:x", 1.0, FLIP_SECONDS * 0.5)


## 沒寫屬性的怪是無屬性。
static func element_of(monster: Dictionary) -> String:
	var element: String = str(monster.get("element", ""))
	return ElementIds.IDS[ElementIds.NEUTRAL] if element.is_empty() else element


## 屬性的顏色（elements 平衡區段；沒有時白色）。
static func element_color(elements: Dictionary, element: String) -> Color:
	var entry: Variant = elements.get(element, {})
	if entry is Dictionary and (entry as Dictionary).has("color"):
		return Color(str((entry as Dictionary)["color"]))
	return Color.WHITE


func _swap_side() -> void:
	showing_back = not showing_back
	_apply_side()


func _apply_side() -> void:
	front.visible = not showing_back
	back.visible = showing_back
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = BACK_BG if showing_back else CARD_BG
	style.border_color = LootText.CARD_COLOR
	style.set_border_width_all(BORDER_WIDTH)
	style.set_corner_radius_all(CORNER_RADIUS)
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		add_theme_stylebox_override(state, style)


func _side_box() -> VBoxContainer:
	var box: VBoxContainer = VBoxContainer.new()
	box.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, MARGIN
	)
	box.add_theme_constant_override("separation", 12)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	return box


func _build_front() -> void:
	front = _side_box()
	title_label = _label(front, TITLE_FONT_SIZE, LootText.CARD_COLOR)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	art_rect = ColorRect.new()
	art_rect.custom_minimum_size = Vector2(0.0, ART_HEIGHT)
	art_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	front.add_child(art_rect)
	art_label = _label(art_rect, ART_FONT_SIZE, FrontTheme.FONT_COLOR)
	art_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	art_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	art_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var element_row: HBoxContainer = HBoxContainer.new()
	element_row.add_theme_constant_override("separation", 10)
	element_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	front.add_child(element_row)
	element_swatch = ColorRect.new()
	element_swatch.custom_minimum_size = SWATCH_SIZE
	element_swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	element_swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	element_row.add_child(element_swatch)
	element_label = _label(element_row, BODY_FONT_SIZE, FrontTheme.FONT_COLOR)
	race_label = _label(front, BODY_FONT_SIZE, FrontTheme.FONT_COLOR)


func _build_back() -> void:
	back = _side_box()
	back_title = _label(back, TITLE_FONT_SIZE, LootText.CARD_COLOR)
	back_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	back_title.text = tr("UI_CARD_FACE_BACK")
	effects_label = _label(back, BODY_FONT_SIZE, FrontTheme.FONT_COLOR)
	effects_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	effects_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	slots_label = _label(back, BODY_FONT_SIZE, CardsPage.NOTE_COLOR)
	slots_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


static func _label(parent: Control, font_size: int, color: Color) -> Label:
	var label: Label = Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label
