class_name GearDetailBox
extends VBoxContainer
## 一件裝備的詳細資料與比較（SV-13 的裝備比較）：名稱（品質色）、階級／品質／類別（滑鼠停留顯示
## 「看階級比看名稱重要」的提示，S1.9-03）、基礎數值與詞綴、卡片插槽、單件戰備值、說明；下方是比較表
## （GearBag.compare 的每一列：名稱、換下的、→、換上的、升降箭頭，升綠降紅）。

const WIDTH: float = 560.0
const NAME_FONT_SIZE: int = 30
const ROW_FONT_SIZE: int = 22
const NOTE_FONT_SIZE: int = 20
const COMPARE_NAME_WIDTH: float = 190.0
const COMPARE_VALUE_WIDTH: float = 100.0
const COMPARE_ARROW_WIDTH: float = 34.0
const NOTE_COLOR: Color = Color(0.65, 0.66, 0.7)
const WARN_COLOR: Color = Color(0.95, 0.6, 0.35)

var name_label: Label
var summary_label: Label
var lines_box: VBoxContainer
var note_label: Label
var compare_header: Label
var compare_grid: GridContainer
## 顯示「卡片：…」那一行（裝備頁的已裝備格關掉：插槽另外用按鈕顯示）。
var show_cards_line: bool = true
## 比較表每一列的升降文字（情境與測試讀）：數值 ID → Label。
var delta_labels: Dictionary[String, Label] = {}


func _init() -> void:
	custom_minimum_size = Vector2(WIDTH, 0.0)
	add_theme_constant_override("separation", 6)
	name_label = _label(self, NAME_FONT_SIZE)
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	summary_label = _label(self, ROW_FONT_SIZE)
	# 有 tooltip 的 Label 要接滑鼠。
	summary_label.mouse_filter = Control.MOUSE_FILTER_STOP
	summary_label.mouse_default_cursor_shape = Control.CURSOR_HELP
	lines_box = VBoxContainer.new()
	lines_box.add_theme_constant_override("separation", 2)
	add_child(lines_box)
	note_label = _label(self, NOTE_FONT_SIZE)
	note_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note_label.add_theme_color_override("font_color", WARN_COLOR)
	compare_header = _label(self, ROW_FONT_SIZE)
	compare_header.add_theme_color_override("font_color", FrontTheme.GOLD_COLOR)
	compare_header.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	compare_grid = GridContainer.new()
	compare_grid.columns = 5
	compare_grid.add_theme_constant_override("h_separation", 10)
	compare_grid.add_theme_constant_override("v_separation", 0)
	add_child(compare_grid)


## 顯示一件裝備。compare_rows 空 = 不顯示比較表；note：額外的說明（例如不能穿的原因）。
func show_item(
	item: Dictionary,
	catalog: GearCatalog,
	compare_rows: Array[Dictionary] = [],
	compare_title: String = "",
	note: String = ""
) -> void:
	name_label.text = GearText.name_of(item)
	name_label.add_theme_color_override("font_color", GearText.color_of(item))
	summary_label.text = GearText.summary(item, catalog)
	summary_label.tooltip_text = tr("UI_GEAR_TIER_TIP")
	_clear(lines_box)
	for row: Dictionary in GearText.detail_rows(item, catalog):
		var line: Label = _label(lines_box, ROW_FONT_SIZE)
		line.text = str(row["text"])
		if bool(row["legendary"]):
			line.add_theme_color_override(
				"font_color", LootText.quality_color(GearItem.QUALITY_LEGENDARY)
			)
	# 「戰備值 25　卡片插槽 1」同一行（比較表長時面板才放得下）。
	var score: Label = _label(lines_box, ROW_FONT_SIZE)
	score.text = (
		GearText.gear_score_text(GearItem.gear_score(item, catalog))
		+ "　"
		+ tr("UI_GEAR_CARD_SLOTS") % (item.get(GearItem.KEY_CARDS, []) as Array).size()
	)
	score.add_theme_color_override("font_color", FrontTheme.GOLD_COLOR)
	# 鑲著的卡片：「卡片：焦骨獵犬卡片、（空）」；沒有插槽時不顯示。
	var sockets: PackedStringArray = CardSockets.slots(item)
	if show_cards_line and not sockets.is_empty():
		var names: PackedStringArray = []
		for card_id: String in sockets:
			names.append(
				tr("UI_GEAR_CARD_EMPTY") if card_id.is_empty() else CardText.name_of(card_id)
			)
		var cards_line: Label = _label(lines_box, ROW_FONT_SIZE)
		cards_line.text = tr("UI_GEAR_CARDS_LINE") % "、".join(names)
		cards_line.add_theme_color_override("font_color", LootText.CARD_COLOR)
	if GearItem.is_starter(item):
		var starter: Label = _label(lines_box, NOTE_FONT_SIZE)
		starter.text = tr("GEAR_STARTER")
		starter.add_theme_color_override("font_color", GearText.STARTER_COLOR)
	note_label.text = note
	note_label.visible = not note.is_empty()
	_show_compare(compare_rows, compare_title)


## 沒有選取時：只顯示一行說明。
func show_empty(text: String) -> void:
	name_label.text = text
	name_label.add_theme_color_override("font_color", NOTE_COLOR)
	summary_label.text = ""
	summary_label.tooltip_text = ""
	_clear(lines_box)
	note_label.text = ""
	note_label.visible = false
	_show_compare([], "")


## 只顯示比較表（裝備頁的「比較」格）：上方一行 heading（換成哪一件、或還沒選時的說明），下面是比較表。
func show_compare_only(heading: String, rows: Array[Dictionary], title: String) -> void:
	show_empty(heading)
	_show_compare(rows, title)


func _show_compare(rows: Array[Dictionary], title: String) -> void:
	_clear(compare_grid)
	delta_labels.clear()
	compare_header.text = title
	compare_header.visible = not rows.is_empty()
	compare_grid.visible = not rows.is_empty()
	for row: Dictionary in rows:
		var stat: String = str(row[GearBag.KEY_STAT])
		var before: float = float(row[GearBag.KEY_BEFORE])
		var after: float = float(row[GearBag.KEY_AFTER])
		var cells: Array[Label] = []
		for k: int in 5:
			cells.append(_label(compare_grid, ROW_FONT_SIZE))
		cells[0].text = GearText.stat_name(stat)
		cells[0].custom_minimum_size = Vector2(COMPARE_NAME_WIDTH, 0.0)
		cells[1].text = GearText.stat_value(stat, before)
		cells[1].custom_minimum_size = Vector2(COMPARE_VALUE_WIDTH, 0.0)
		cells[1].horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		cells[2].text = "→"
		cells[2].custom_minimum_size = Vector2(COMPARE_ARROW_WIDTH, 0.0)
		cells[2].horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cells[3].text = GearText.stat_value(stat, after)
		cells[3].custom_minimum_size = Vector2(COMPARE_VALUE_WIDTH, 0.0)
		cells[3].horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		cells[4].text = GearText.delta_text(stat, before, after)
		var color: Color = GearText.delta_color(before, after)
		cells[3].add_theme_color_override("font_color", color)
		cells[4].add_theme_color_override("font_color", color)
		delta_labels[stat] = cells[4]


static func _clear(container: Node) -> void:
	for child: Node in container.get_children():
		container.remove_child(child)
		child.queue_free()


static func _label(parent: Control, font_size: int) -> Label:
	var label: Label = Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label
