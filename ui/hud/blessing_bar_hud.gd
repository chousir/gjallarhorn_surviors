class_name BlessingBarHud
extends HBoxContainer
## 一般神祇的圖示列（SX-15，WP3B.3）：本局拿到的每位一般神祇一格（名字 + 拿了幾張卡），依取得順序。
## 滑鼠停在格子上顯示 tooltip：神祇的全名與每個詞條的合計（「STR +3」「物理傷害 +15%」）。
## 還沒拿到任何一位時整列不顯示。灰盒：文字格子，暫放在左上角道具列的下面（WP3.6 整理 HUD 時一起排）。
## tooltip 是 HUD 自己畫的面板（同 SkillBarHud），截圖與情境才看得到。只有內容改變時才重建格子。

const SLOT_SIZE: Vector2 = Vector2(92.0, 56.0)
const FONT_SIZE: int = 20
const SLOT_FONT_SIZE: int = 16
const SLOT_COLOR: Color = Color(0.16, 0.12, 0.07, 0.88)
const SLOT_BORDER: Color = Color(1.0, 0.72, 0.3)
const TOOLTIP_FONT_SIZE: int = 22
const TOOLTIP_GAP: float = 8.0
const TOOLTIP_COLOR: Color = Color(0.06, 0.07, 0.1, 0.97)

var title_label: Label
var slots: Array[PanelContainer] = []
var tooltip: PanelContainer
var tooltip_label: Label
## 目前顯示 tooltip 的格子（-1 = 沒有）。
var hovered: int = -1

var _battle: Battle
var _signature: String = "?"


func setup(battle: Battle, tooltip_parent: Node) -> void:
	_battle = battle
	add_theme_constant_override("separation", 8)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_label = Label.new()
	title_label.text = tr("UI_BLESSING_BAR")
	title_label.add_theme_font_size_override("font_size", FONT_SIZE)
	title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(title_label)
	tooltip = PanelContainer.new()
	tooltip.visible = false
	tooltip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = TOOLTIP_COLOR
	style.border_color = SLOT_BORDER
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(10.0)
	tooltip.add_theme_stylebox_override("panel", style)
	tooltip_label = Label.new()
	tooltip_label.add_theme_font_size_override("font_size", TOOLTIP_FONT_SIZE)
	tooltip.add_child(tooltip_label)
	tooltip_parent.add_child(tooltip)
	refresh()


## 每幀呼叫：內容有變才重建格子；tooltip 顯示中就重算內容。
func refresh() -> void:
	var blessings: RunBlessings = _battle.blessings
	var signature: String = str(blessings.totals)
	if signature != _signature:
		_signature = signature
		_rebuild(blessings)
	visible = not slots.is_empty()
	if hovered >= 0:
		_fill_tooltip(hovered)


## 顯示某一格的 tooltip（滑鼠停留時呼叫；情境也可以直接呼叫）。
func show_tooltip(index: int) -> void:
	if index < 0 or index >= slots.size():
		return
	hovered = index
	_fill_tooltip(index)
	tooltip.visible = true


func hide_tooltip() -> void:
	hovered = -1
	tooltip.visible = false


## 一格的文字：「名字 ×張數」（名字不含稱號）。
static func slot_text(blessings: RunBlessings, god_id: String) -> String:
	return "%s\n×%d" % [short_name(god_id), blessings.count_of(god_id)]


## tooltip 的每一行：全名，然後是每個拿過的詞條的合計（資料的順序）。
static func tooltip_lines(blessings: RunBlessings, god_id: String) -> PackedStringArray:
	var lines: PackedStringArray = [GodModifier.name_of(god_id)]
	for affix: Dictionary in RunBlessings.affixes_of(blessings.data_of(god_id)):
		var total: float = blessings.total_of(god_id, str(affix.get("stat", "")))
		if total > 0.0:
			lines.append(ItemText.effect_line(affix, total))
	return lines


## 神祇的名字，不含稱號（「摩迪（勇武）」→「摩迪」）。
static func short_name(god_id: String) -> String:
	return GodModifier.name_of(god_id).get_slice("（", 0)


func _rebuild(blessings: RunBlessings) -> void:
	for slot: PanelContainer in slots:
		remove_child(slot)
		slot.queue_free()
	slots.clear()
	if hovered >= blessings.order.size():
		hide_tooltip()
	for k: int in blessings.order.size():
		var panel: PanelContainer = PanelContainer.new()
		panel.custom_minimum_size = SLOT_SIZE
		panel.mouse_filter = Control.MOUSE_FILTER_STOP
		panel.mouse_entered.connect(show_tooltip.bind(k))
		panel.mouse_exited.connect(hide_tooltip)
		var style: StyleBoxFlat = StyleBoxFlat.new()
		style.bg_color = SLOT_COLOR
		style.border_color = SLOT_BORDER
		style.set_border_width_all(2)
		style.set_corner_radius_all(8)
		panel.add_theme_stylebox_override("panel", style)
		var label: Label = Label.new()
		label.text = slot_text(blessings, blessings.order[k])
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", SLOT_FONT_SIZE)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(label)
		add_child(panel)
		slots.append(panel)


func _fill_tooltip(index: int) -> void:
	var blessings: RunBlessings = _battle.blessings
	if index >= blessings.order.size():
		hide_tooltip()
		return
	tooltip_label.text = "\n".join(tooltip_lines(blessings, blessings.order[index]))
	tooltip.reset_size()
	var rect: Rect2 = slots[index].get_global_rect()
	tooltip.position = Vector2(rect.position.x, rect.end.y + TOOLTIP_GAP)
