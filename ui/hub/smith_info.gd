class_name SmithInfo
extends VBoxContainer
## 鐵匠視窗的右邊：選取的裝備名稱與「+n → +n+1」，下面分左右兩欄、三塊（S1.9-06、SX-11）：
## 1. 精煉需求：礦石與碎銀（需要／持有，不夠時紅字）、成功率大字、+1～上限每一級的成功率（會失敗的紅字、
##    這次的目標框起來、已經過的變暗）、安全提示（+1～+n 不會失敗，n 從資料算）；不能精煉時的原因。
## （左欄）
## 2. 精煉後數值：目前 → 成功後，只列會變的（戰備值與基礎數值）。
## 3. 風險警告（只有會失敗的等級）：失敗時裝備毀損，鑲在上面的卡片退回收藏（列出是哪幾張）。（2、3 在右欄）
## 只顯示；規則在 Smith。

const WIDTH: float = 976.0
const COLUMN_GAP: float = 12.0
const COLUMN_WIDTH: float = (WIDTH - COLUMN_GAP) / 2.0
const NAME_FONT_SIZE: int = 24
const LEVEL_FONT_SIZE: int = 34
const TITLE_FONT_SIZE: int = 24
const ROW_FONT_SIZE: int = 22
const RATE_FONT_SIZE: int = 44
const CELL_FONT_SIZE: int = 16
const NOTE_FONT_SIZE: int = 19
const CELL_SIZE: Vector2 = Vector2(42.0, 52.0)
const NOTE_COLOR: Color = Color(0.65, 0.66, 0.7)
const DANGER_COLOR: Color = Color(0.95, 0.4, 0.35)
const SAFE_COLOR: Color = Color(0.45, 0.85, 0.45)
const BLOCK_COLOR: Color = Color(0.16, 0.16, 0.2)
const RISK_COLOR: Color = Color(0.3, 0.1, 0.09)
const CELL_COLOR: Color = Color(0.2, 0.2, 0.24)
const PASSED_MODULATE: Color = Color(1.0, 1.0, 1.0, 0.4)
## 超過目前上限、還不能精煉的那幾級。
const CAPPED_MODULATE: Color = Color(0.55, 0.55, 0.6, 0.55)

var name_label: Label
var level_label: Label
## 精煉需求。
var need_block: PanelContainer
var ore_label: Label
var silver_label: Label
var rate_label: Label
## 每一級的成功率（索引 = 等級 − 1）。
var rate_cells: Array[PanelContainer] = []
var rate_cell_labels: Array[Label] = []
var safe_label: Label
## 不能精煉的原因（可以精煉時隱藏）。
var deny_label: Label
## 精煉後數值：標題 + 每列「名稱、目前、→、成功後、升降」。
var after_block: PanelContainer
var compare_title: Label
var compare_grid: GridContainer
## 數值 ID → 升降文字（情境讀）。
var compare_deltas: Dictionary[String, Label] = {}
## 風險警告（會失敗時才顯示）。
var risk_block: PanelContainer
var risk_label: Label
var risk_cards_label: Label

var _rate_row: HBoxContainer
var _left: VBoxContainer
var _right: VBoxContainer


func _init() -> void:
	custom_minimum_size = Vector2(WIDTH, 0.0)
	add_theme_constant_override("separation", 10)
	name_label = TraderPanel._label(self, NAME_FONT_SIZE)
	name_label.clip_text = true
	name_label.custom_minimum_size = Vector2(WIDTH, 0.0)
	level_label = TraderPanel._label(self, LEVEL_FONT_SIZE)
	var columns: HBoxContainer = HBoxContainer.new()
	columns.add_theme_constant_override("separation", int(COLUMN_GAP))
	add_child(columns)
	_left = _column(columns)
	_right = _column(columns)
	_build_need()
	_build_after()
	_build_risk()


## 沒有選取時：只留提示。
func show_empty() -> void:
	name_label.visible = false
	level_label.text = tr("UI_SMITH_SELECT_HINT")
	level_label.add_theme_color_override("font_color", NOTE_COLOR)
	need_block.visible = false
	after_block.visible = false
	risk_block.visible = false


## 顯示一件裝備。reason：Smith.check_refine 的結果（不是 OK 時寫出原因）。
func show_item(item: Dictionary, smith: Smith, account: Dictionary, reason: String) -> void:
	name_label.visible = true
	name_label.text = "%s　%s" % [GearText.name_of(item), GearText.summary(item, smith.catalog)]
	name_label.add_theme_color_override("font_color", GearText.color_of(item))
	level_label.text = tr("UI_SMITH_LEVEL") % [GearItem.refine(item), smith.target_level(item)]
	level_label.add_theme_color_override("font_color", FrontTheme.GOLD_COLOR)
	need_block.visible = true
	after_block.visible = true
	_show_need(item, smith, account)
	deny_label.visible = reason != Smith.OK
	deny_label.text = tr("UI_SMITH_DENY_" + reason.to_upper()) if reason != Smith.OK else ""
	_show_compare(item, smith)
	risk_block.visible = smith.can_fail(item)
	var names: PackedStringArray = []
	for card_id: String in Smith.cards_on(item):
		names.append(CardText.name_of(card_id))
	risk_cards_label.visible = not names.is_empty()
	risk_cards_label.text = tr("UI_SMITH_RISK_CARDS") % "、".join(names)


# ---- 精煉需求 ----


func _build_need() -> void:
	need_block = _block(_left, BLOCK_COLOR, FrontTheme.BORDER_COLOR)
	var column: VBoxContainer = need_block.get_child(0) as VBoxContainer
	_title(column, "UI_SMITH_NEED_TITLE", FrontTheme.GOLD_COLOR)
	ore_label = TraderPanel._label(column, ROW_FONT_SIZE)
	silver_label = TraderPanel._label(column, ROW_FONT_SIZE)
	rate_label = TraderPanel._label(column, RATE_FONT_SIZE)
	rate_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rate_row = HBoxContainer.new()
	_rate_row.add_theme_constant_override("separation", 3)
	column.add_child(_rate_row)
	safe_label = TraderPanel._label(column, NOTE_FONT_SIZE)
	safe_label.add_theme_color_override("font_color", SAFE_COLOR)
	deny_label = TraderPanel._label(column, ROW_FONT_SIZE)
	deny_label.add_theme_color_override("font_color", DANGER_COLOR)
	deny_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	deny_label.custom_minimum_size = Vector2(COLUMN_WIDTH - 40.0, 0.0)


func _show_need(item: Dictionary, smith: Smith, account: Dictionary) -> void:
	var ore: String = smith.ore_id(item)
	var ore_have: int = Trader.ore_count(account, ore)
	var ore_need: int = smith.ore_cost(item)
	ore_label.text = (
		tr("UI_SMITH_ORE")
		% [tr(TraderPanel.ore_name_key(ore)) if not ore.is_empty() else "—", ore_need, ore_have]
	)
	ore_label.add_theme_color_override(
		"font_color", DANGER_COLOR if ore_have < ore_need else FrontTheme.FONT_COLOR
	)
	var silver_have: int = int(account.get(Trader.KEY_SILVER, 0))
	var silver_need: int = smith.silver_cost(item)
	silver_label.text = tr("UI_SMITH_SILVER") % [silver_need, silver_have]
	silver_label.add_theme_color_override(
		"font_color", DANGER_COLOR if silver_have < silver_need else FrontTheme.FONT_COLOR
	)
	var rate: float = smith.success_rate(item)
	rate_label.text = tr("UI_SMITH_RATE") % GearText.number(rate * 100.0)
	rate_label.add_theme_color_override("font_color", DANGER_COLOR if rate < 1.0 else SAFE_COLOR)
	_show_rates(smith, smith.max_level(account), GearItem.refine(item), smith.target_level(item))
	var safe: int = smith.safe_level()
	safe_label.visible = safe > 0
	safe_label.text = tr("UI_SMITH_SAFE") % safe


## +1～最高等級每一級的成功率；格子數跟著資料走，超過目前上限 cap 的變灰。
func _show_rates(smith: Smith, cap: int, current: int, target: int) -> void:
	var top: int = smith.top_level()
	while rate_cells.size() < top:
		_add_rate_cell()
	for index: int in rate_cells.size():
		var level: int = index + 1
		var cell: PanelContainer = rate_cells[index]
		cell.visible = level <= top
		var rate: float = smith.rate_for(level)
		var label: Label = rate_cell_labels[index]
		label.text = tr("UI_SMITH_RATE_CELL") % [level, GearText.number(rate * 100.0)]
		label.add_theme_color_override(
			"font_color", DANGER_COLOR if rate < 1.0 else FrontTheme.FONT_COLOR
		)
		var border: Color = FrontTheme.GOLD_COLOR if level == target else FrontTheme.BORDER_COLOR
		cell.add_theme_stylebox_override(
			"panel", _box(CELL_COLOR, border, 2 if level == target else 1, 2)
		)
		if level <= current:
			cell.modulate = PASSED_MODULATE
		elif level > cap:
			cell.modulate = CAPPED_MODULATE
		else:
			cell.modulate = Color.WHITE


func _add_rate_cell() -> void:
	var cell: PanelContainer = PanelContainer.new()
	cell.custom_minimum_size = CELL_SIZE
	_rate_row.add_child(cell)
	var label: Label = TraderPanel._label(cell, CELL_FONT_SIZE)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	rate_cells.append(cell)
	rate_cell_labels.append(label)


# ---- 精煉後數值 ----


func _build_after() -> void:
	after_block = _block(_right, BLOCK_COLOR, FrontTheme.BORDER_COLOR)
	var column: VBoxContainer = after_block.get_child(0) as VBoxContainer
	compare_title = _title(column, "", FrontTheme.GOLD_COLOR)
	compare_grid = GridContainer.new()
	compare_grid.columns = 5
	compare_grid.add_theme_constant_override("h_separation", 10)
	column.add_child(compare_grid)


## GearBag.compare（目前 → 成功後）裡有變的列。
func _show_compare(item: Dictionary, smith: Smith) -> void:
	CardsPage._clear(compare_grid)
	compare_deltas.clear()
	compare_title.text = tr("UI_SMITH_COMPARE_TITLE") % smith.target_level(item)
	var before_list: Array[Dictionary] = [item]
	var after_list: Array[Dictionary] = [smith.preview(item)]
	for row: Dictionary in GearBag.compare(after_list, before_list, smith.catalog):
		var stat: String = str(row[GearBag.KEY_STAT])
		var before: float = float(row[GearBag.KEY_BEFORE])
		var after: float = float(row[GearBag.KEY_AFTER])
		if absf(after - before) < GearText.EPSILON:
			continue
		var color: Color = GearText.delta_color(before, after)
		var cells: PackedStringArray = [
			GearText.stat_name(stat),
			GearText.stat_value(stat, before),
			"→",
			GearText.stat_value(stat, after),
			GearText.delta_text(stat, before, after),
		]
		for k: int in cells.size():
			var label: Label = TraderPanel._label(compare_grid, ROW_FONT_SIZE)
			label.text = cells[k]
			if k >= 3:
				label.add_theme_color_override("font_color", color)
		compare_deltas[stat] = compare_grid.get_child(compare_grid.get_child_count() - 1) as Label


# ---- 風險警告 ----


func _build_risk() -> void:
	risk_block = _block(_right, RISK_COLOR, DANGER_COLOR)
	var column: VBoxContainer = risk_block.get_child(0) as VBoxContainer
	_title(column, "UI_SMITH_RISK_TITLE", DANGER_COLOR)
	risk_label = TraderPanel._label(column, ROW_FONT_SIZE)
	risk_label.text = tr("UI_SMITH_RISK")
	risk_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	risk_label.custom_minimum_size = Vector2(COLUMN_WIDTH - 40.0, 0.0)
	risk_cards_label = TraderPanel._label(column, NOTE_FONT_SIZE)
	risk_cards_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	risk_cards_label.custom_minimum_size = Vector2(COLUMN_WIDTH - 40.0, 0.0)


# ---- 元件 ----


func _column(parent: Control) -> VBoxContainer:
	var column: VBoxContainer = VBoxContainer.new()
	column.custom_minimum_size = Vector2(COLUMN_WIDTH, 0.0)
	column.add_theme_constant_override("separation", 10)
	parent.add_child(column)
	return column


## 一塊有底色與框線的區塊；第一個子節點是放內容的 VBoxContainer。
func _block(parent: Control, color: Color, border: Color) -> PanelContainer:
	var block: PanelContainer = PanelContainer.new()
	block.add_theme_stylebox_override("panel", _box(color, border, 1, 14))
	parent.add_child(block)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	block.add_child(column)
	return block


func _title(parent: Control, key: String, color: Color) -> Label:
	var label: Label = TraderPanel._label(parent, TITLE_FONT_SIZE)
	if not key.is_empty():
		label.text = tr(key)
	label.add_theme_color_override("font_color", color)
	return label


static func _box(color: Color, border: Color, width: int, margin: float) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = border
	box.set_border_width_all(width)
	box.set_corner_radius_all(4)
	box.set_content_margin_all(margin)
	return box
