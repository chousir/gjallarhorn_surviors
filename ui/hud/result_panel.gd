class_name ResultPanel
extends PanelContainer
## 結算畫面（WP3.6）：標題（陣亡／遠征成功／放棄遠征）與三欄——
## 1. 遠征統計：存活時間、擊殺數、本局等級；通關時多一行「災主〇〇 已討伐」。
## 2. 技能傷害排行：每個技能一列（名稱、總傷害、佔比與比例條），依總傷害由高到低（DamageReport）。
## 3. 戰利品（永久獎勵）：Base 經驗、Job 經驗、碎銀的欄位先留空（「—」），階段 4、5 接上。
## 下方是兩個「以〇〇重新開始」按鈕（選職業的流程在階段 4）。

signal restart_requested(class_id: String)

const MARGIN: int = 40
const TITLE_FONT_SIZE: int = 60
const HEADING_FONT_SIZE: int = 32
const FONT_SIZE: int = 26
const ROW_FONT_SIZE: int = 22
const COLUMN_WIDTH: float = 400.0
const RANK_COLUMN_WIDTH: float = 520.0
const RANK_BAR_SIZE: Vector2 = Vector2(480.0, 10.0)
const RANK_BAR_COLOR: Color = Color(0.95, 0.75, 0.3)
const HEADING_COLOR: Color = Color(1.0, 0.85, 0.55)
const PANEL_COLOR: Color = Color(0.07, 0.075, 0.09, 0.97)
const PANEL_BORDER: Color = Color(0.6, 0.52, 0.38)
const CLEARED_COLOR: Color = Color(1.0, 0.8, 0.35)
const DEFEAT_COLOR: Color = Color(1.0, 0.45, 0.4)
## 排行最多列幾個技能（普攻 + 4 格技能 + 神祇的延遲效果等，6 列足夠）。
const MAX_RANK_ROWS: int = 6
## 重新開始按鈕對應的職業（順序即按鈕順序）。
const RESTART_CLASSES: Array[String] = ["swordsman", "mage"]
## 結算的三種結果。
const OUTCOME_DEFEAT: int = 0
const OUTCOME_CLEARED: int = 1
const OUTCOME_ABANDONED: int = 2
const TITLE_KEYS: PackedStringArray = [
	"UI_RESULT_TITLE", "UI_RESULT_CLEARED", "UI_RESULT_ABANDONED"
]
const REWARD_KEYS: PackedStringArray = [
	"UI_RESULT_REWARD_BASE_XP", "UI_RESULT_REWARD_JOB_XP", "UI_RESULT_REWARD_SILVER"
]

var title: Label
## 統計欄的文字（每行一項）。
var stats_label: Label
## 排行的每一列：名稱與數字一個 Label、下面一條比例條。
var rank_labels: Array[Label] = []
var rank_bars: Array[ProgressBar] = []
var rank_empty: Label
var reward_labels: Array[Label] = []
var restart_buttons: Array[Button] = []


## 錨點要在加進場景樹之前設定：進樹之後 set_anchors_preset 會保留目前位置（把偏移改成負的），面板就不會置中。
func _init() -> void:
	set_anchors_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH


func _ready() -> void:
	visible = false
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = PANEL_COLOR
	style.border_color = PANEL_BORDER
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	add_theme_stylebox_override("panel", style)
	var margin: MarginContainer = MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, MARGIN)
	add_child(margin)
	var outer: VBoxContainer = VBoxContainer.new()
	outer.add_theme_constant_override("separation", MARGIN)
	margin.add_child(outer)
	title = _label(TITLE_FONT_SIZE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	outer.add_child(title)
	var columns: HBoxContainer = HBoxContainer.new()
	columns.add_theme_constant_override("separation", MARGIN)
	outer.add_child(columns)
	var stats: VBoxContainer = _column(columns, "UI_RESULT_STATS_HEADING", COLUMN_WIDTH)
	stats_label = _label(FONT_SIZE)
	stats.add_child(stats_label)
	var ranking: VBoxContainer = _column(columns, "UI_RESULT_RANKING_HEADING", RANK_COLUMN_WIDTH)
	for k: int in MAX_RANK_ROWS:
		var row: Label = _label(ROW_FONT_SIZE)
		ranking.add_child(row)
		rank_labels.append(row)
		var bar: ProgressBar = PlayerFrameHud.make_bar(RANK_BAR_COLOR, Color(0.1, 0.1, 0.12, 0.9))
		bar.custom_minimum_size = RANK_BAR_SIZE
		bar.max_value = 1.0
		bar.step = 0.0
		ranking.add_child(bar)
		rank_bars.append(bar)
	rank_empty = _label(ROW_FONT_SIZE)
	rank_empty.text = tr("UI_STATS_EMPTY")
	ranking.add_child(rank_empty)
	var rewards: VBoxContainer = _column(columns, "UI_RESULT_REWARDS_HEADING", COLUMN_WIDTH)
	for key: String in REWARD_KEYS:
		var line: Label = _label(FONT_SIZE)
		line.text = tr(key) % tr("UI_RESULT_REWARD_PENDING")
		rewards.add_child(line)
		reward_labels.append(line)
	var note: Label = _label(ROW_FONT_SIZE - 2)
	note.text = tr("UI_RESULT_REWARDS_NOTE")
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(COLUMN_WIDTH, 0.0)
	note.modulate = Color(1.0, 1.0, 1.0, 0.7)
	rewards.add_child(note)
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.add_theme_constant_override("separation", MARGIN)
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	outer.add_child(buttons)
	for class_id: String in RESTART_CLASSES:
		var button: Button = Button.new()
		button.text = tr("UI_RESULT_RESTART_AS") % tr("CLASS_%s_NAME" % class_id.to_upper())
		button.add_theme_font_size_override("font_size", FONT_SIZE + 4)
		button.pressed.connect(_on_restart.bind(class_id))
		buttons.add_child(button)
		restart_buttons.append(button)


## 這一局的結果（OUTCOME_*）。
static func outcome_of(run: RunState) -> int:
	if run.cleared:
		return OUTCOME_CLEARED
	if run.abandoned:
		return OUTCOME_ABANDONED
	return OUTCOME_DEFEAT


## 填入內容並顯示；讓這次職業的重新開始按鈕取得焦點（Enter／Space 即可重新開始）。
## calamity_id：這張地圖的災主（通關時寫「已討伐」；沒有時留空）。
func present(run: RunState, class_id: String, calamity_id: String) -> void:
	var outcome: int = outcome_of(run)
	title.text = tr(TITLE_KEYS[outcome])
	title.add_theme_color_override(
		"font_color", CLEARED_COLOR if outcome == OUTCOME_CLEARED else DEFEAT_COLOR
	)
	var lines: PackedStringArray = [
		tr("UI_RESULT_TIME") % BattleHud.format_time(run.elapsed),
		tr("UI_RESULT_KILLS") % run.kills,
		tr("UI_RESULT_LEVEL") % run.level,
	]
	if outcome == OUTCOME_CLEARED and not calamity_id.is_empty():
		lines.append("")
		lines.append(tr("UI_RESULT_CALAMITY_SLAIN") % tr(EventHud.monster_name_key(calamity_id)))
	stats_label.text = "\n".join(lines)
	_fill_ranking(run)
	visible = true
	var focus: int = maxi(0, RESTART_CLASSES.find(class_id))
	restart_buttons[focus].grab_focus()


func _fill_ranking(run: RunState) -> void:
	var rows: Array[Dictionary] = DamageReport.rows(run.damage_by_source, run.elapsed)
	for k: int in MAX_RANK_ROWS:
		var shown: bool = k < rows.size()
		rank_labels[k].visible = shown
		rank_bars[k].visible = shown
		if not shown:
			continue
		var row: Dictionary = rows[k]
		var share: float = float(row[DamageReport.KEY_SHARE])
		rank_labels[k].text = (
			tr("UI_RESULT_RANK_ROW")
			% [
				k + 1,
				tr("SKILL_%s_NAME" % str(row[DamageReport.KEY_ID]).to_upper()),
				float(row[DamageReport.KEY_TOTAL]),
				share * 100.0,
			]
		)
		rank_bars[k].value = share
	rank_empty.visible = rows.is_empty()


func _on_restart(class_id: String) -> void:
	restart_requested.emit(class_id)


func _column(parent: Control, heading_key: String, width: float) -> VBoxContainer:
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	column.custom_minimum_size = Vector2(width, 0.0)
	parent.add_child(column)
	var heading: Label = _label(HEADING_FONT_SIZE)
	heading.text = tr(heading_key)
	heading.add_theme_color_override("font_color", HEADING_COLOR)
	column.add_child(heading)
	return column


static func _label(font_size: int) -> Label:
	var label: Label = Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	return label
