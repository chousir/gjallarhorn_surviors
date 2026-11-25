class_name ItemBarHud
extends HBoxContainer
## 道具列（S1.6-02）：「道具 n／格數」+ 格數個格子（run_items.slots），已持有的格子寫名稱與等級，空格寫「＋」。
## 戰鬥 HUD 左上角與寶箱介面共用。只有道具改變時才重寫文字。

const SLOT_SIZE: Vector2 = Vector2(92.0, 64.0)
const FONT_SIZE: int = 20
const SLOT_FONT_SIZE: int = 16
const SLOT_COLOR: Color = Color(0.1, 0.11, 0.15, 0.85)
const SLOT_BORDER: Color = Color(0.55, 0.58, 0.68)
const EMPTY_TEXT: String = "＋"

var count_label: Label
var slots: Array[Label] = []

var _battle: Battle
var _signature: String = "?"


func setup(battle: Battle) -> void:
	_battle = battle
	add_theme_constant_override("separation", 8)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	count_label = Label.new()
	count_label.add_theme_font_size_override("font_size", FONT_SIZE)
	count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(count_label)
	for k: int in battle.inventory.max_slots:
		var panel: PanelContainer = PanelContainer.new()
		panel.custom_minimum_size = SLOT_SIZE
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var style: StyleBoxFlat = StyleBoxFlat.new()
		style.bg_color = SLOT_COLOR
		style.border_color = SLOT_BORDER
		style.set_border_width_all(2)
		style.set_corner_radius_all(8)
		panel.add_theme_stylebox_override("panel", style)
		var label: Label = Label.new()
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", SLOT_FONT_SIZE)
		panel.add_child(label)
		add_child(panel)
		slots.append(label)
	refresh()


func refresh() -> void:
	var inventory: RunInventory = _battle.inventory
	var signature: String = str(inventory.levels)
	if signature == _signature:
		return
	_signature = signature
	count_label.text = tr("UI_CHEST_SLOTS") % [inventory.count(), inventory.max_slots]
	for k: int in slots.size():
		slots[k].text = (
			ItemText.slot_text(inventory, inventory.order[k])
			if k < inventory.count()
			else EMPTY_TEXT
		)
