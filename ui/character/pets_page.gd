class_name PetsPage
extends VBoxContainer
## 角色面板的「寵物」頁（WP6.2；SV-13、docs/design/09-pets.md 第 4.2 節）：
## - 上方：說明（寵物屬於帳號、每個角色帶一隻出戰；擊敗特定的怪物有機率掉寵物蛋）。
## - 左欄：帳號擁有的寵物（名稱、階段、親密度；出戰中的標「出戰中」）。點一下選為這個角色的出戰寵物，
##   再點一次取消。沒有寵物時寫怎麼取得。
## - 右欄：選取（或出戰中）的寵物的效果與配件。
## 出戰的寵物寫在角色檔（PetKeeper.set_active），發 pet_changed（面板轉成 gear_changed，Hub 存檔）。

signal pet_changed

const LIST_SIZE: Vector2 = Vector2(760.0, 560.0)
const DETAIL_SIZE: Vector2 = Vector2(900.0, 560.0)
const PET_ROW_SIZE: Vector2 = Vector2(720.0, 84.0)
const ROW_FONT_SIZE: int = 24
const NAME_FONT_SIZE: int = 28
const NOTE_FONT_SIZE: int = 20
const NOTE_COLOR: Color = Color(0.65, 0.66, 0.7)
const ACTIVE_COLOR: Color = Color(0.45, 0.85, 0.45)

var account: Dictionary = {}
var character: Dictionary = {}
var keeper: PetKeeper

var hint_label: Label
var empty_label: Label
var list_box: VBoxContainer
## 寵物 ID → 左欄的按鈕（情境點選用）。
var pet_buttons: Dictionary[String, Button] = {}
var detail_name: Label
var detail_text: Label


func _ready() -> void:
	add_theme_constant_override("separation", 12)
	keeper = PetKeeper.from_game_data()
	hint_label = TraderPanel._label(self, NOTE_FONT_SIZE)
	hint_label.text = tr("UI_PETS_PAGE_NOTE")
	hint_label.add_theme_color_override("font_color", NOTE_COLOR)
	var body: HBoxContainer = HBoxContainer.new()
	body.add_theme_constant_override("separation", 28)
	add_child(body)
	list_box = VBoxContainer.new()
	list_box.add_theme_constant_override("separation", 10)
	list_box.custom_minimum_size = LIST_SIZE
	body.add_child(list_box)
	empty_label = TraderPanel._label(list_box, ROW_FONT_SIZE)
	empty_label.text = tr("UI_PETS_PAGE_EMPTY")
	empty_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	empty_label.custom_minimum_size = Vector2(LIST_SIZE.x, 0.0)
	for id: String in keeper.ids():
		var button: Button = TraderPanel._button(list_box, "", ROW_FONT_SIZE)
		button.custom_minimum_size = PET_ROW_SIZE
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.pressed.connect(toggle.bind(id))
		pet_buttons[id] = button
	var detail: VBoxContainer = VBoxContainer.new()
	detail.add_theme_constant_override("separation", 12)
	detail.custom_minimum_size = DETAIL_SIZE
	body.add_child(detail)
	detail_name = TraderPanel._label(detail, NAME_FONT_SIZE)
	detail_name.add_theme_color_override("font_color", FrontTheme.GOLD_COLOR)
	detail_text = TraderPanel._label(detail, ROW_FONT_SIZE)
	detail_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail_text.custom_minimum_size = Vector2(DETAIL_SIZE.x, 0.0)


## 點寵物：還不是出戰的 → 設為出戰；已經是 → 取消。
func toggle(id: String) -> void:
	if not PetKeeper.owns(account, id):
		return
	var active: String = PetKeeper.active_of(character, account)
	PetKeeper.set_active(character, "" if active == id else id)
	pet_changed.emit()
	refresh()


func refresh() -> void:
	if keeper == null:
		return
	var active: String = PetKeeper.active_of(character, account)
	var owned: PackedStringArray = PetKeeper.owned_ids(account)
	empty_label.visible = owned.is_empty()
	for id: String in pet_buttons:
		var button: Button = pet_buttons[id]
		var pet: Dictionary = PetKeeper.entry(account, id)
		button.visible = not pet.is_empty()
		if pet.is_empty():
			continue
		var line: String = (
			"%s　%s　%d"
			% [
				tr(keeper.name_key(id, bool(pet[PetKeeper.KEY_EVOLVED]))),
				PetText.stage_name(keeper.stage_of(pet)),
				int(pet[PetKeeper.KEY_INTIMACY]),
			]
		)
		if id == active:
			line += "　" + tr("UI_PETS_PAGE_ACTIVE")
			button.add_theme_color_override("font_color", ACTIVE_COLOR)
		else:
			button.remove_theme_color_override("font_color")
		button.text = line
	var shown: String = (
		active if not active.is_empty() else (owned[0] if not owned.is_empty() else "")
	)
	detail_name.visible = not shown.is_empty()
	detail_text.visible = not shown.is_empty()
	if shown.is_empty():
		return
	var pet: Dictionary = PetKeeper.entry(account, shown)
	detail_name.text = tr(keeper.name_key(shown, bool(pet[PetKeeper.KEY_EVOLVED])))
	var lines: PackedStringArray = [
		tr("UI_PETS_PAGE_STATE_ACTIVE" if shown == active else "UI_PETS_PAGE_STATE_IDLE"),
		tr("UI_PET_EFFECT") % PetText.effect_text(keeper, pet),
	]
	if PetKeeper.accessory_active(pet):
		(
			lines
			. append(
				(
					tr("UI_PET_ACCESSORY_LINE")
					% [
						tr(keeper.accessory_key(shown)),
						tr("UI_PET_ACCESSORY_WORN"),
						PetText.accessory_text(keeper, pet),
					]
				)
			)
		)
	detail_text.text = "\n".join(lines)
