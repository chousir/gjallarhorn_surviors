class_name EquipCandidates
extends VBoxContainer
## 裝備頁下方右格「此欄位可替換 (n)」：背包裡能放進選取那一欄、現在就能穿的裝備（GearBag.candidates）。
## 每件一列：名稱（品質色）與單件戰備值；點那一列在「比較」格顯示（candidate_selected），
## 右邊的「裝備」直接穿上（equip_pressed）。

signal candidate_selected(uid: int)
signal equip_pressed(uid: int)

const WIDTH: float = 560.0
const LIST_HEIGHT: float = 330.0
const ROW_HEIGHT: float = 64.0
const EQUIP_BUTTON_SIZE: Vector2 = Vector2(110.0, 52.0)
const TITLE_FONT_SIZE: int = 24
const ROW_FONT_SIZE: int = 20
const NOTE_COLOR: Color = Color(0.65, 0.66, 0.7)

var scroll: ScrollContainer
var title_label: Label
var empty_label: Label
var list_box: VBoxContainer
## uid → 那一列的按鈕、「裝備」按鈕（情境點選用）。
var row_buttons: Dictionary[int, Button] = {}
var equip_buttons: Dictionary[int, Button] = {}


func _init() -> void:
	custom_minimum_size = Vector2(WIDTH, 0.0)
	add_theme_constant_override("separation", 8)
	title_label = EquipmentPage._label(self, TITLE_FONT_SIZE)
	title_label.add_theme_color_override("font_color", FrontTheme.GOLD_COLOR)
	empty_label = EquipmentPage._label(self, ROW_FONT_SIZE)
	empty_label.add_theme_color_override("font_color", NOTE_COLOR)
	empty_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	empty_label.text = tr("UI_GEAR_CANDIDATES_NONE")
	scroll = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(WIDTH, LIST_HEIGHT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	list_box = VBoxContainer.new()
	list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_box.add_theme_constant_override("separation", 4)
	scroll.add_child(list_box)


## 改寬度（清單跟著改）。
func set_width(width: float) -> void:
	custom_minimum_size = Vector2(width, 0.0)
	scroll.custom_minimum_size = Vector2(width, LIST_HEIGHT)


## list 裡有沒有 uid（0 = 沒有選取，算沒有）。
static func has_uid(list: Array[Dictionary], uid: int) -> bool:
	return (
		uid > 0
		and list.any(
			func(item: Dictionary) -> bool: return int(item.get(GearItem.KEY_UID, 0)) == uid
		)
	)


## 重列清單；selected_uid 那一列標成按下。
func show_list(items: Array[Dictionary], catalog: GearCatalog, selected_uid: int) -> void:
	title_label.text = tr("UI_GEAR_CANDIDATES") % items.size()
	empty_label.visible = items.is_empty()
	GearDetailBox._clear(list_box)
	row_buttons.clear()
	equip_buttons.clear()
	for item: Dictionary in items:
		var uid: int = int(item.get(GearItem.KEY_UID, 0))
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		list_box.add_child(row)
		var button: Button = Button.new()
		button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size = Vector2(0.0, ROW_HEIGHT)
		button.add_theme_font_size_override("font_size", ROW_FONT_SIZE)
		button.text = (
			"%s\n%s"
			% [GearText.name_of(item), GearText.gear_score_text(GearItem.gear_score(item, catalog))]
		)
		button.set_pressed_no_signal(uid == selected_uid)
		EquipmentPage._set_font_color(button, GearText.color_of(item))
		button.pressed.connect(candidate_selected.emit.bind(uid))
		row.add_child(button)
		row_buttons[uid] = button
		var equip: Button = Button.new()
		equip.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		equip.text = tr("UI_GEAR_EQUIP")
		equip.focus_mode = Control.FOCUS_NONE
		equip.custom_minimum_size = EQUIP_BUTTON_SIZE
		equip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		equip.add_theme_font_size_override("font_size", ROW_FONT_SIZE)
		equip.pressed.connect(equip_pressed.emit.bind(uid))
		row.add_child(equip)
		equip_buttons[uid] = equip
