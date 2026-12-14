class_name ResultPanel
extends PanelContainer
## 結算畫面：標題（陣亡／遠征成功／放棄遠征）與三欄——
## 1. 遠征統計：存活時間、擊殺數、本局等級；通關時多一行「災主〇〇 已討伐」。
## 2. 技能傷害排行：每個技能一列（名稱、總傷害、佔比與比例條），依總傷害由高到低（DamageReport）。
## 3. 戰利品（永久獎勵）：從主城出發的遠征顯示 Base／Job 經驗、升級提示（等級變化與素質點）、
##    首次通關、戰利品加成；列出這一局撿到的裝備與卡片（直接開遠征場景時也列，但不存）。
##    碎銀一行留著（局內碎銀不帶回，S1.1-03；帳號的碎銀來自販賣）。
## 下方按鈕：從主城出發 =「返回號角堡」「再次遠征」；直接開遠征場景（沒有登入角色）=「以〇〇重新開始」。

signal restart_requested(class_id: String)
signal hub_requested
signal retry_requested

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
## 結算摘要（Session.settle_expedition）裡由 Arena 補上的鍵：戰利品加成、地圖 ID。
const KEY_LOOT_BONUS: String = "loot_bonus"
const KEY_MAP_ID: String = "map_id"
## 經驗等級差的倍率（結算經驗 ÷ 未打折的；只在 curves.exp_level 開啟時有）。
const KEY_LEVEL_RATIO: String = "level_ratio"
const LEVEL_UP_COLOR: Color = Color(1.0, 0.85, 0.45)
## 裝備與卡片清單最多幾列（多的併成最後一列「另外 N 項」）：每局裝備最多 8 + 災主 1，卡片通常 0～2。
const MAX_LOOT_ROWS: int = 10
const LOOT_FONT_SIZE: int = 20
const LOOT_ROW_SEPARATION: int = 0

var title: Label
## 統計欄的文字（每行一項）。
var stats_label: Label
## 排行的每一列：名稱與數字一個 Label、下面一條比例條。
var rank_labels: Array[Label] = []
var rank_bars: Array[ProgressBar] = []
var rank_empty: Label
var reward_labels: Array[Label] = []
var restart_buttons: Array[Button] = []
## 升級提示（Base／Job 的等級變化、首次通關；沒有時隱藏）。
var level_up_label: Label
var rewards_note: Label
## 撿到的裝備與卡片：標題、每一列、沒有時的「沒有」。
var loot_heading: Label
var loot_labels: Array[Label] = []
var loot_empty: Label
## 從主城出發的遠征才顯示。
var hub_button: Button
var retry_button: Button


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
	level_up_label = _label(FONT_SIZE)
	level_up_label.add_theme_color_override("font_color", LEVEL_UP_COLOR)
	level_up_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	level_up_label.custom_minimum_size = Vector2(COLUMN_WIDTH, 0.0)
	level_up_label.visible = false
	rewards.add_child(level_up_label)
	loot_heading = _label(FONT_SIZE)
	loot_heading.text = tr("UI_RESULT_LOOT_HEADING")
	loot_heading.add_theme_color_override("font_color", HEADING_COLOR)
	rewards.add_child(loot_heading)
	# 清單的列距比欄位的其他行緊，十列 + 三行升級提示也放得進 1080 高。
	var loot_rows: VBoxContainer = VBoxContainer.new()
	loot_rows.add_theme_constant_override("separation", LOOT_ROW_SEPARATION)
	rewards.add_child(loot_rows)
	for k: int in MAX_LOOT_ROWS:
		var row: Label = _label(LOOT_FONT_SIZE)
		row.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		row.visible = false
		loot_rows.add_child(row)
		loot_labels.append(row)
	loot_empty = _label(LOOT_FONT_SIZE)
	loot_empty.text = tr("UI_RESULT_LOOT_EMPTY")
	loot_empty.modulate = Color(1.0, 1.0, 1.0, 0.7)
	loot_rows.add_child(loot_empty)
	rewards_note = _label(ROW_FONT_SIZE - 2)
	rewards_note.text = tr("UI_RESULT_REWARDS_NOTE")
	rewards_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rewards_note.custom_minimum_size = Vector2(COLUMN_WIDTH, 0.0)
	rewards_note.modulate = Color(1.0, 1.0, 1.0, 0.7)
	rewards.add_child(rewards_note)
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
	hub_button = _button(buttons, "UI_RESULT_TO_HUB", hub_requested.emit)
	retry_button = _button(buttons, "UI_RESULT_RETRY", retry_requested.emit)


## 這一局的結果（OUTCOME_*）。
static func outcome_of(run: RunState) -> int:
	if run.cleared:
		return OUTCOME_CLEARED
	if run.abandoned:
		return OUTCOME_ABANDONED
	return OUTCOME_DEFEAT


## 填入內容並顯示。calamity_id：這張地圖的災主（通關時寫「已討伐」；沒有時留空）。
## settlement：遠征結算的摘要（CharacterProgress.apply + first_clear、loot_bonus、map_id）。
## 有摘要時顯示獎勵與「返回號角堡」「再次遠征」（返回取得焦點）；空字典時顯示重新開始按鈕，
## 這次職業的按鈕取得焦點（Enter／Space 即可重新開始）。
## loot：這一局撿到的裝備與卡片（GearDropField.collected）。
func present(
	run: RunState,
	class_id: String,
	calamity_id: String,
	settlement: Dictionary = {},
	loot: Array[Dictionary] = []
) -> void:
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
	var expedition: bool = not settlement.is_empty()
	if expedition and float(settlement.get(KEY_LOOT_BONUS, 0.0)) > 0.0:
		lines.append(tr("UI_RESULT_LOOT_BONUS") % roundi(float(settlement[KEY_LOOT_BONUS]) * 100.0))
	if expedition and settlement.has(KEY_LEVEL_RATIO):
		lines.append(
			tr("UI_RESULT_LEVEL_RATIO") % level_ratio_text(float(settlement[KEY_LEVEL_RATIO]))
		)
	stats_label.text = "\n".join(lines)
	_fill_ranking(run)
	_fill_rewards(settlement)
	fill_loot(loot)
	for button: Button in restart_buttons:
		button.visible = not expedition
	hub_button.visible = expedition
	retry_button.visible = expedition
	visible = true
	if expedition:
		hub_button.grab_focus()
	else:
		restart_buttons[maxi(0, RESTART_CLASSES.find(class_id))].grab_focus()


## 經驗等級差的百分比：整數就寫整數（100、50），否則一位小數（12.5）。
static func level_ratio_text(ratio: float) -> String:
	var percent: float = snappedf(ratio * 100.0, 0.1)
	return str(roundi(percent)) if is_equal_approx(percent, roundf(percent)) else "%.1f" % percent


## 升級提示的每一行：Base 升級（含素質點）、Job 升級、首次通關。
func level_up_lines(settlement: Dictionary) -> PackedStringArray:
	var lines: PackedStringArray = []
	var base_from: int = int(settlement.get(CharacterProgress.KEY_BASE_FROM, 0))
	var base_to: int = int(settlement.get(CharacterProgress.KEY_BASE_TO, 0))
	if base_to > base_from:
		lines.append(
			(
				tr("UI_RESULT_BASE_UP")
				% [base_from, base_to, int(settlement.get(CharacterProgress.KEY_POINTS, 0))]
			)
		)
	var job_from: int = int(settlement.get(CharacterProgress.KEY_JOB_FROM, 0))
	var job_to: int = int(settlement.get(CharacterProgress.KEY_JOB_TO, 0))
	if job_to > job_from:
		lines.append(tr("UI_RESULT_JOB_UP") % [job_from, job_to])
	var home_silver: int = int(settlement.get(Session.KEY_HOME_SILVER, 0))
	if home_silver > 0:
		lines.append(tr("UI_RESULT_HOME_SILVER") % home_silver)
	if bool(settlement.get(Session.KEY_FIRST_CLEAR, false)):
		var map_key: String = "MAP_%s_NAME" % str(settlement.get(KEY_MAP_ID, "")).to_upper()
		lines.append(tr("UI_RESULT_FIRST_CLEAR") % tr(map_key))
	# 剛達成的成就：只寫一行「成就達成 n 項」，名稱在畫面上方的通知。
	var reached: Variant = settlement.get(Session.KEY_ACHIEVEMENTS, PackedStringArray())
	if reached is PackedStringArray and not (reached as PackedStringArray).is_empty():
		lines.append(tr("UI_RESULT_ACHIEVEMENTS") % (reached as PackedStringArray).size())
	# 寵物：孵化的寵物、出戰寵物的親密度。
	var hatched: Variant = settlement.get(Session.KEY_PETS_HATCHED, PackedStringArray())
	if hatched is PackedStringArray:
		for pet_id: String in hatched:
			lines.append(tr("UI_RESULT_PET_HATCHED") % tr(PetKeeper.id_name_key(pet_id)))
	var pet_gain: Dictionary = settlement.get(Session.KEY_PET_GAIN, {})
	if not pet_gain.is_empty():
		var keeper: PetKeeper = PetKeeper.from_game_data()
		var pet_id: String = str(pet_gain.get(PetKeeper.KEY_ID, ""))
		(
			lines
			. append(
				(
					tr("UI_RESULT_PET_INTIMACY")
					% [
						tr(
							keeper.name_key(
								pet_id, bool(pet_gain.get(PetKeeper.KEY_EVOLVED, false))
							)
						),
						int(pet_gain.get("gain", 0)),
						tr("UI_PET_STAGE_%d" % int(pet_gain.get("stage", 0))),
					]
				)
			)
		)
	return lines


## 獎勵欄：Base／Job 經驗與升級提示（沒有摘要時維持「—」與說明）。
func _fill_rewards(settlement: Dictionary) -> void:
	if settlement.is_empty():
		level_up_label.visible = false
		rewards_note.text = tr("UI_RESULT_REWARDS_NOTE")
		return
	reward_labels[0].text = (
		tr(REWARD_KEYS[0])
		% (tr("UI_RESULT_REWARD_GAIN") % int(settlement[CharacterProgress.KEY_BASE_XP]))
	)
	reward_labels[1].text = (
		tr(REWARD_KEYS[1])
		% (tr("UI_RESULT_REWARD_GAIN") % int(settlement[CharacterProgress.KEY_JOB_XP]))
	)
	level_up_label.text = "\n".join(level_up_lines(settlement))
	level_up_label.visible = not level_up_label.text.is_empty()
	rewards_note.text = tr("UI_RESULT_REWARDS_NOTE_EXPEDITION")


## 裝備與卡片清單（LootText.summary_rows；超過 MAX_LOOT_ROWS 時最後一列是「另外 N 項」）。
func fill_loot(loot: Array[Dictionary]) -> void:
	var rows: Array[Dictionary] = LootText.summary_rows(loot)
	for k: int in MAX_LOOT_ROWS:
		var label: Label = loot_labels[k]
		label.visible = k < rows.size()
		if not label.visible:
			continue
		if k == MAX_LOOT_ROWS - 1 and rows.size() > MAX_LOOT_ROWS:
			label.text = tr("UI_RESULT_LOOT_MORE") % (rows.size() - k)
			label.add_theme_color_override("font_color", Color.WHITE)
			continue
		label.text = str(rows[k]["text"])
		label.add_theme_color_override("font_color", rows[k]["color"] as Color)
	loot_empty.visible = rows.is_empty()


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


func _button(parent: Control, key: String, handler: Callable) -> Button:
	var button: Button = Button.new()
	button.text = tr(key)
	button.add_theme_font_size_override("font_size", FONT_SIZE + 4)
	button.pressed.connect(handler)
	button.visible = false
	parent.add_child(button)
	return button


static func _label(font_size: int) -> Label:
	var label: Label = Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	return label
