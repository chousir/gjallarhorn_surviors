class_name BeastmasterPanel
extends Control
## 馴獸師的視窗（S1.10-07、docs/design/09-pets.md 第 4.1 節）。灰盒版面，結構照 SkaldPanel：
## - 上方：標題、右上的盟約印記。
## - 左邊：四隻寵物（名稱、階段；還沒有的寫「未取得」）。點一下選取。
## - 右邊：選取的寵物——名稱（進化後是新名稱）、階段與親密度條、目前效果、下一階段、配件、
##   還沒有時寫蛋的來源；按鈕「餵食」「購買配件／穿上／卸下」「進化」（進化先跳確認視窗 ConfirmDialog）。
## 規則與帳號檔的修改在 PetKeeper；這裡只顯示。有變更後發 changed（Hub 存帳號檔）。Esc 由 Hub 轉交 close()。

signal changed

const PANEL_WIDTH: float = 1440.0
const LIST_WIDTH: float = 360.0
const DETAIL_HEIGHT: float = 560.0
const TITLE_FONT_SIZE: int = 38
const NAME_FONT_SIZE: int = 32
const ROW_FONT_SIZE: int = 24
const NOTE_FONT_SIZE: int = 20
const BUTTON_FONT_SIZE: int = 24
const PET_BUTTON_SIZE: Vector2 = Vector2(340.0, 96.0)
const ACTION_BUTTON_SIZE: Vector2 = Vector2(300.0, 56.0)
const BAR_SIZE: Vector2 = Vector2(520.0, 16.0)
const NOTE_COLOR: Color = Color(0.65, 0.66, 0.7)
const LOCKED_COLOR: Color = Color(0.55, 0.55, 0.58)
const ACTIVE_COLOR: Color = Color(0.45, 0.85, 0.45)

var account: Dictionary = {}
var keeper: PetKeeper
var selected: String = ""
## 進化的確認視窗。
var confirm_dialog: ConfirmDialog

var title_label: Label
var marks_label: Label
## 寵物 ID → 左邊的按鈕。
var pet_buttons: Dictionary[String, Button] = {}
var name_label: Label
var stage_label: Label
var intimacy_bar: ProgressBar
var effect_label: Label
var next_label: Label
var accessory_label: Label
var source_label: Label
var feed_button: Button
var accessory_button: Button
var evolve_button: Button
var message_label: Label
var close_button: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	add_child(TraderPanel._dim())
	var panel: PanelContainer = TraderPanel._center_panel(PANEL_WIDTH)
	add_child(panel)
	var column: VBoxContainer = TraderPanel._margin_column(panel, 14)
	var head: HBoxContainer = HBoxContainer.new()
	column.add_child(head)
	title_label = TraderPanel._label(head, TITLE_FONT_SIZE)
	title_label.text = tr("NPC_BEASTMASTER_NAME")
	title_label.add_theme_color_override("font_color", FrontTheme.GOLD_COLOR)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	marks_label = TraderPanel._label(head, ROW_FONT_SIZE)
	marks_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var body: HBoxContainer = HBoxContainer.new()
	body.add_theme_constant_override("separation", 28)
	body.custom_minimum_size = Vector2(0.0, DETAIL_HEIGHT)
	column.add_child(body)
	var list: VBoxContainer = VBoxContainer.new()
	list.add_theme_constant_override("separation", 10)
	list.custom_minimum_size = Vector2(LIST_WIDTH, 0.0)
	body.add_child(list)
	for id: String in PetKeeper.from_game_data().ids():
		var button: Button = TraderPanel._button(list, "", ROW_FONT_SIZE)
		button.toggle_mode = true
		button.custom_minimum_size = PET_BUTTON_SIZE
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.pressed.connect(select.bind(id))
		pet_buttons[id] = button
	_build_detail(body)
	message_label = TraderPanel._label(column, ROW_FONT_SIZE)
	message_label.add_theme_color_override("font_color", FrontTheme.GOLD_COLOR)
	var note: Label = TraderPanel._label(column, NOTE_FONT_SIZE)
	note.text = tr("UI_PET_RULES_NOTE")
	note.add_theme_color_override("font_color", NOTE_COLOR)
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	column.add_child(buttons)
	close_button = TraderPanel._button(buttons, "UI_HUB_CLOSE", BUTTON_FONT_SIZE + 2)
	close_button.custom_minimum_size = Vector2(200.0, 60.0)
	close_button.pressed.connect(close)
	confirm_dialog = ConfirmDialog.new()
	add_child(confirm_dialog)


func _build_detail(body: HBoxContainer) -> void:
	var detail: VBoxContainer = VBoxContainer.new()
	detail.add_theme_constant_override("separation", 12)
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(detail)
	name_label = TraderPanel._label(detail, NAME_FONT_SIZE)
	name_label.add_theme_color_override("font_color", FrontTheme.GOLD_COLOR)
	stage_label = TraderPanel._label(detail, ROW_FONT_SIZE)
	intimacy_bar = ProgressBar.new()
	intimacy_bar.custom_minimum_size = BAR_SIZE
	intimacy_bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	intimacy_bar.show_percentage = false
	var fill: StyleBoxFlat = StyleBoxFlat.new()
	fill.bg_color = FrontTheme.GOLD_COLOR
	fill.set_corner_radius_all(3)
	intimacy_bar.add_theme_stylebox_override("fill", fill)
	detail.add_child(intimacy_bar)
	for label_name: String in ["effect", "next", "accessory", "source"]:
		var label: Label = TraderPanel._label(detail, ROW_FONT_SIZE)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size = Vector2(880.0, 0.0)
		match label_name:
			"effect":
				effect_label = label
			"next":
				next_label = label
				label.add_theme_color_override("font_color", NOTE_COLOR)
			"accessory":
				accessory_label = label
			"source":
				source_label = label
				label.add_theme_color_override("font_color", NOTE_COLOR)
	var spacer: Control = Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail.add_child(spacer)
	var actions: HBoxContainer = HBoxContainer.new()
	actions.add_theme_constant_override("separation", 16)
	detail.add_child(actions)
	feed_button = TraderPanel._button(actions, "", BUTTON_FONT_SIZE)
	feed_button.custom_minimum_size = ACTION_BUTTON_SIZE
	feed_button.pressed.connect(func() -> void: feed())
	accessory_button = TraderPanel._button(actions, "", BUTTON_FONT_SIZE)
	accessory_button.custom_minimum_size = ACTION_BUTTON_SIZE
	accessory_button.pressed.connect(func() -> void: press_accessory())
	evolve_button = TraderPanel._button(actions, "", BUTTON_FONT_SIZE)
	evolve_button.custom_minimum_size = ACTION_BUTTON_SIZE
	evolve_button.pressed.connect(func() -> void: press_evolve())


## 開啟：預設選第一隻已經有的寵物（都沒有時第一隻）。
func open(owner_account: Dictionary, table: PetKeeper = null) -> void:
	account = owner_account
	keeper = table if table != null else PetKeeper.from_game_data()
	var owned: PackedStringArray = PetKeeper.owned_ids(account)
	selected = owned[0] if not owned.is_empty() else keeper.ids()[0]
	confirm_dialog.close()
	message_label.text = ""
	visible = true
	refresh()


## 關閉；確認視窗開著時只關確認視窗（Esc 由 Hub 轉交到這裡）。
func close() -> void:
	if confirm_dialog.visible:
		confirm_dialog.close()
		return
	visible = false


func select(id: String) -> void:
	selected = id
	message_label.text = ""
	refresh()


func feed() -> String:
	var reason: String = keeper.feed(account, selected)
	_report(reason, "UI_PET_FED")
	return reason


## 配件按鈕：還沒有 → 購買；有 → 穿上或卸下。
func press_accessory() -> String:
	var pet: Dictionary = PetKeeper.entry(account, selected)
	var reason: String
	if pet.is_empty() or not bool(pet[PetKeeper.KEY_ACCESSORY]):
		reason = keeper.buy_accessory(account, selected)
		_report(reason, "UI_PET_ACCESSORY_BOUGHT")
	else:
		var on: bool = not bool(pet[PetKeeper.KEY_EQUIPPED])
		reason = PetKeeper.set_equipped(account, selected, on)
		_report(reason, "UI_PET_EQUIPPED" if on else "UI_PET_UNEQUIPPED")
	return reason


## 進化按鈕：可以進化時打開確認視窗（這時還不扣印記）。回傳 PetKeeper.OK 或原因。
func press_evolve() -> String:
	var reason: String = keeper.check_evolve(account, selected)
	if reason != PetKeeper.OK:
		_report(reason, "")
		return reason
	var cost: int = int(keeper.rule("evolve_cost"))
	var marks: int = int(account.get(PetKeeper.KEY_MARKS, 0))
	(
		confirm_dialog
		. open(
			tr("UI_PET_EVOLVE_TITLE"),
			(
				tr("UI_PET_EVOLVE_BODY")
				% [
					tr(keeper.name_key(selected, false)),
					tr(keeper.name_key(selected, true)),
					cost,
					marks,
				]
			),
			tr("UI_PET_EVOLVE_OK"),
			confirm_evolve,
			marks >= cost
		)
	)
	return reason


## 確認視窗按下「確定進化」。回傳 PetKeeper.OK 或原因。
func confirm_evolve() -> String:
	var reason: String = keeper.evolve(account, selected)
	_report(reason, "UI_PET_EVOLVED")
	return reason


func _report(reason: String, success_key: String) -> void:
	if reason == PetKeeper.OK:
		var pet: Dictionary = PetKeeper.entry(account, selected)
		message_label.text = (
			tr(success_key)
			% tr(keeper.name_key(selected, bool(pet.get(PetKeeper.KEY_EVOLVED, false))))
		)
		changed.emit()
	else:
		message_label.text = tr("UI_PET_DENY_" + reason.to_upper())
	refresh()


func refresh() -> void:
	marks_label.text = tr("UI_PET_MARKS") % int(account.get(PetKeeper.KEY_MARKS, 0))
	for id: String in pet_buttons:
		var pet: Dictionary = PetKeeper.entry(account, id)
		var button: Button = pet_buttons[id]
		button.set_pressed_no_signal(id == selected)
		if pet.is_empty():
			button.text = "%s\n%s" % [tr(keeper.name_key(id)), tr("UI_PET_NOT_OWNED")]
			button.add_theme_color_override("font_color", LOCKED_COLOR)
		else:
			button.text = (
				"%s\n%s　%d"
				% [
					tr(keeper.name_key(id, bool(pet[PetKeeper.KEY_EVOLVED]))),
					PetText.stage_name(keeper.stage_of(pet)),
					int(pet[PetKeeper.KEY_INTIMACY]),
				]
			)
			button.remove_theme_color_override("font_color")
	_refresh_detail()


func _refresh_detail() -> void:
	var pet: Dictionary = PetKeeper.entry(account, selected)
	var owned: bool = not pet.is_empty()
	var preview: Dictionary = pet if owned else {PetKeeper.KEY_ID: selected}
	var evolved: bool = bool(preview.get(PetKeeper.KEY_EVOLVED, false))
	name_label.text = tr(keeper.name_key(selected, evolved))
	stage_label.visible = owned
	intimacy_bar.visible = owned
	source_label.visible = not owned
	source_label.text = PetText.source_text(keeper, selected, account)
	effect_label.text = tr("UI_PET_EFFECT") % PetText.effect_text(keeper, preview)
	var stage: int = keeper.stage_of(preview)
	next_label.visible = owned and stage + 1 < PetKeeper.STAGE_COUNT
	if next_label.visible:
		var next_pet: Dictionary = preview.duplicate()
		next_pet[PetKeeper.KEY_INTIMACY] = keeper.next_threshold(preview)
		next_label.text = (
			tr("UI_PET_NEXT_STAGE")
			% [PetText.stage_name(stage + 1), PetText.effect_text(keeper, next_pet)]
		)
	var accessory_name: String = tr(keeper.accessory_key(selected))
	var accessory_state: String = "UI_PET_ACCESSORY_LOCKED"
	if bool(preview.get(PetKeeper.KEY_ACCESSORY, false)):
		accessory_state = (
			"UI_PET_ACCESSORY_WORN"
			if bool(preview.get(PetKeeper.KEY_EQUIPPED, false))
			else "UI_PET_ACCESSORY_OFF"
		)
	accessory_label.text = (
		tr("UI_PET_ACCESSORY_LINE")
		% [accessory_name, tr(accessory_state), PetText.accessory_text(keeper, preview)]
	)
	if owned:
		stage_label.text = (
			tr("UI_PET_STAGE_LINE")
			% [
				PetText.stage_name(stage),
				int(pet[PetKeeper.KEY_INTIMACY]),
				int(keeper.rule("max_intimacy")),
			]
		)
		intimacy_bar.max_value = keeper.rule("max_intimacy")
		intimacy_bar.value = float(pet[PetKeeper.KEY_INTIMACY])
	_refresh_buttons(owned, pet)


func _refresh_buttons(owned: bool, pet: Dictionary) -> void:
	feed_button.visible = owned
	accessory_button.visible = owned
	evolve_button.visible = owned
	if not owned:
		return
	feed_button.text = (
		tr("UI_PET_FEED") % [int(keeper.rule("feed_cost")), int(keeper.rule("feed_intimacy"))]
	)
	feed_button.disabled = keeper.check_feed(account, selected) != PetKeeper.OK
	if bool(pet[PetKeeper.KEY_ACCESSORY]):
		accessory_button.text = tr(
			"UI_PET_UNEQUIP" if bool(pet[PetKeeper.KEY_EQUIPPED]) else "UI_PET_EQUIP"
		)
		accessory_button.disabled = false
	else:
		accessory_button.text = tr("UI_PET_BUY_ACCESSORY") % int(keeper.rule("accessory_cost"))
		accessory_button.disabled = keeper.check_accessory(account, selected) != PetKeeper.OK
	if bool(pet[PetKeeper.KEY_EVOLVED]):
		evolve_button.text = tr("UI_PET_EVOLVED_DONE")
		evolve_button.disabled = true
	else:
		evolve_button.text = tr("UI_PET_EVOLVE") % int(keeper.rule("evolve_cost"))
		evolve_button.disabled = keeper.check_evolve(account, selected) != PetKeeper.OK
