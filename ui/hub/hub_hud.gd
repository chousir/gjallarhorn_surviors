class_name HubHud
extends CanvasLayer
## 主城的介面（WP4.3；S1.4-05、SV-01）。灰盒版面，參考展示圖 art_source/mockups/13_hub.jpg：
## - 左上：角色名、職業與 Base／Job 等級、碎銀與盟約印記。
## - 上方中央：地名「號角堡・盟誓廣場」。
## - 右上：快捷按鈕「角色 C」「切換角色 X」「選項 Esc」（按鈕不拿焦點，空白鍵不會誤按）。
## - 下方中央：靠近 NPC 時的互動提示「與 〇〇 交談 [空白鍵]」。
## - 功能視窗（HubDialog）、統領的選圖介面（ExpeditionPanel，WP4.4）、角色面板（CharacterPanel，WP4.5）、
##   行商（TraderPanel，WP5.5）、鐵匠（SmithPanel，WP5.6）與選項選單（HubMenu）。
## 資料的讀寫與按鍵都在 Hub，這裡只顯示與發訊號。

signal character_pressed
signal switch_pressed
signal options_pressed

const MARGIN: float = 24.0
const NAME_FONT_SIZE: int = 30
const INFO_FONT_SIZE: int = 22
const PLATE_FONT_SIZE: int = 32
const SHORTCUT_FONT_SIZE: int = 24
const PROMPT_FONT_SIZE: int = 28
const PROMPT_BOTTOM: float = 120.0
const PLATE_COLOR: Color = Color(0.1, 0.1, 0.12, 0.97)
const PROMPT_COLOR: Color = Color(0.12, 0.11, 0.08, 0.97)

var root: Control
var name_label: Label
var level_label: Label
var currency_label: Label
var plate_label: Label
var character_button: Button
var switch_button: Button
var options_button: Button
var prompt_panel: PanelContainer
var prompt_label: Label
var dialog: HubDialog
var menu: HubMenu
var expedition: ExpeditionPanel
var character_panel: CharacterPanel
var trader: TraderPanel
var smith: SmithPanel
var skald: SkaldPanel
var beastmaster: BeastmasterPanel
## 成就達成的通知（WP6.1）。
var achievement_toast: AchievementToast


func _ready() -> void:
	root = Control.new()
	root.theme = FrontTheme.build()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_build_frame()
	_build_plate()
	_build_shortcuts()
	_build_prompt()
	dialog = HubDialog.new()
	root.add_child(dialog)
	expedition = ExpeditionPanel.new()
	root.add_child(expedition)
	character_panel = CharacterPanel.new()
	root.add_child(character_panel)
	trader = TraderPanel.new()
	root.add_child(trader)
	smith = SmithPanel.new()
	root.add_child(smith)
	skald = SkaldPanel.new()
	root.add_child(skald)
	beastmaster = BeastmasterPanel.new()
	root.add_child(beastmaster)
	menu = HubMenu.new()
	root.add_child(menu)
	achievement_toast = AchievementToast.new()
	root.add_child(achievement_toast)


## 左上的角色資訊（角色檔與帳號檔的內容）。
func bind_character(character: Dictionary, account: Dictionary) -> void:
	var display_name: String = str(character.get("name", ""))
	name_label.text = display_name if not display_name.is_empty() else tr("UI_HUD_DEFAULT_NAME")
	level_label.text = (
		tr("UI_HUB_FRAME_LEVEL")
		% [
			tr(CharacterSelect.class_name_key(str(character.get("class_id", "")))),
			int(character.get("base_level", 1)),
			int(character.get("job_level", 0)),
		]
	)
	currency_label.text = (
		tr("UI_HUB_FRAME_CURRENCY") % [int(account.get("silver", 0)), int(account.get("marks", 0))]
	)


## 互動提示：npc_id 空字串時隱藏。
func set_prompt(npc_id: String) -> void:
	prompt_panel.visible = not npc_id.is_empty()
	if prompt_panel.visible:
		prompt_label.text = (
			tr("UI_HUB_TALK") % tr(HubLayout.name_key(npc_id)) + "　[%s]" % tr("UI_HUB_KEY_SPACE")
		)


## 成就達成的通知（WP6.1；Achievements.newly_reached 的結果，空的時什麼都不做）。
func notify_achievements(ids: PackedStringArray) -> void:
	achievement_toast.notify(ids)


## 有視窗或選單開著（玩家不能移動、不能交談）。
func is_modal() -> bool:
	return (
		dialog.visible
		or menu.visible
		or expedition.visible
		or character_panel.visible
		or trader.visible
		or smith.visible
		or skald.visible
		or beastmaster.visible
	)


func _build_frame() -> void:
	var panel: PanelContainer = _plate_panel(PLATE_COLOR)
	panel.position = Vector2(MARGIN, MARGIN)
	panel.custom_minimum_size = Vector2(420.0, 0.0)
	root.add_child(panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	panel.add_child(column)
	name_label = _label(column, NAME_FONT_SIZE)
	name_label.add_theme_color_override("font_color", FrontTheme.GOLD_COLOR)
	level_label = _label(column, INFO_FONT_SIZE)
	currency_label = _label(column, INFO_FONT_SIZE)


func _build_plate() -> void:
	var panel: PanelContainer = _plate_panel(PLATE_COLOR)
	panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.offset_top = MARGIN
	root.add_child(panel)
	plate_label = _label(panel, PLATE_FONT_SIZE)
	plate_label.text = tr("HUB_GJALLARHOLD_NAME")
	plate_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _build_shortcuts() -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	row.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	row.offset_right = -MARGIN
	row.offset_top = MARGIN
	root.add_child(row)
	character_button = _shortcut(row, "UI_HUB_CHARACTER", "C", character_pressed.emit)
	switch_button = _shortcut(row, "UI_HUB_SWITCH", "X", switch_pressed.emit)
	options_button = _shortcut(row, "UI_HUB_OPTIONS", "Esc", options_pressed.emit)


func _build_prompt() -> void:
	prompt_panel = _plate_panel(PROMPT_COLOR)
	(prompt_panel.get_theme_stylebox("panel") as StyleBoxFlat).border_color = FrontTheme.GOLD_COLOR
	prompt_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	prompt_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	prompt_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	prompt_panel.offset_bottom = -PROMPT_BOTTOM
	prompt_panel.visible = false
	root.add_child(prompt_panel)
	prompt_label = _label(prompt_panel, PROMPT_FONT_SIZE)
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _shortcut(parent: Control, key: String, hint: String, handler: Callable) -> Button:
	var button: Button = Button.new()
	button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	button.text = "%s　%s" % [tr(key), hint]
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(0.0, 56.0)
	button.add_theme_font_size_override("font_size", SHORTCUT_FONT_SIZE)
	button.pressed.connect(handler)
	parent.add_child(button)
	return button


static func _plate_panel(color: Color) -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = FrontTheme.BORDER_COLOR
	style.set_border_width_all(1)
	style.set_corner_radius_all(FrontTheme.CORNER_RADIUS)
	style.content_margin_left = 24.0
	style.content_margin_right = 24.0
	style.content_margin_top = 10.0
	style.content_margin_bottom = 10.0
	panel.add_theme_stylebox_override("panel", style)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return panel


static func _label(parent: Control, font_size: int) -> Label:
	var label: Label = Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label
