class_name BattleHud
extends CanvasLayer
## 階段 1 的最小 HUD 與結算畫面（灰盒：預設主題 + 文字標籤，05-art-direction.md）。
## - 上方：經驗條（滿版）、本局等級、計時、擊殺數。
## - 下方：HP 條與數值。
## - 技能列（SV-04，WP2.6）：普攻 + 4 格，冷卻、等級、滑鼠停留的拆解 tooltip。
## - 傷害統計面板（S1.4-02，WP2.6）：K 鍵或右上角的按鈕開關。
## - 升級三選一（SV-06～07，WP3.1）：LevelUpPanel，有待處理的升級就蓋在畫面上；寶箱（WP3.2）共用同一個面板。
## - 戰利品（WP3.2）：左上角碎銀與道具列；碎銀不足的提示；磁鐵橫幅；寶箱在畫面外時的方向標記。
## - 一般神祇的圖示列（WP3B.3）：道具列的下面，拿到第一位之後才出現。
## - 死亡時：結算面板（存活時間、本局等級、擊殺數）與兩個「重新開始」按鈕（劍士／魔法師）。
## 文字一律走翻譯表（data/strings/zh_TW.csv）。介面在程式中建立，階段 3 換成正式的 HUD 場景。

## 按下重新開始；class_id 是要用的職業。
signal restart_requested(class_id: String)

const MARGIN: float = 24.0
const XP_BAR_HEIGHT: float = 14.0
const HP_BAR_SIZE: Vector2 = Vector2(480.0, 26.0)
const FONT_SIZE: int = 28
const RESULT_FONT_SIZE: int = 32
const TITLE_FONT_SIZE: int = 56
const XP_COLOR: Color = Color(0.35, 0.65, 1.0)
const HP_COLOR: Color = Color(0.85, 0.2, 0.2)
const BAR_BACKGROUND: Color = Color(0.08, 0.08, 0.1, 0.85)
const SECONDS_PER_MINUTE: int = 60
## 重新開始按鈕對應的職業（順序即按鈕順序）。
const RESTART_CLASSES: Array[String] = ["swordsman", "mage"]
const ACTION_TOGGLE_STATS: StringName = &"toggle_damage_stats"
const SILVER_COLOR: Color = Color(1.0, 0.85, 0.3)
const TOAST_COLOR: Color = Color(1.0, 0.55, 0.45)
const BANNER_COLOR: Color = Color(0.92, 0.6, 1.0)
const TOAST_DURATION: float = 1.6
const BANNER_FONT_SIZE: int = 40

var xp_bar: ProgressBar
var hp_bar: ProgressBar
var level_label: Label
var time_label: Label
var kills_label: Label
var hp_label: Label
var result_panel: PanelContainer
var result_label: Label
## 結算的標題（陣亡／遠征成功）。
var result_title: Label
## 公告橫幅、圍攻潮預告的邊緣閃紅、頭目血條、定點防守進度（WP3.5；有生成導演時才建立）。
var event_hud: EventHud
var restart_buttons: Array[Button] = []
var skill_bar: SkillBarHud
var stats_panel: DamageStatsPanel
var stats_button: Button
var level_up: LevelUpPanel
var silver_label: Label
var item_bar: ItemBarHud
var blessing_bar: BlessingBarHud
var toast_label: Label
var banner_label: Label
var chest_marker: ChestMarker

var _battle: Battle
var _toast_time: float = 0.0
var _banner_time: float = 0.0
var _banner_duration: float = 0.0


func _ready() -> void:
	_build_top()
	_build_bottom()
	_build_result()


## 接上戰鬥（技能列、傷害統計需要）。Arena 在 _ready 呼叫。
func bind(battle: Battle) -> void:
	_battle = battle
	_build_loot(battle)
	skill_bar = SkillBarHud.new()
	skill_bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	skill_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	skill_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	skill_bar.offset_bottom = -MARGIN - HP_BAR_SIZE.y - FONT_SIZE - 40.0
	add_child(skill_bar)
	skill_bar.setup(battle, self)
	stats_button = Button.new()
	stats_button.text = tr("UI_STATS_BUTTON")
	stats_button.add_theme_font_size_override("font_size", FONT_SIZE - 6)
	stats_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	stats_button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	stats_button.offset_top = XP_BAR_HEIGHT + FONT_SIZE + 24.0
	stats_button.offset_right = -MARGIN
	stats_button.focus_mode = Control.FOCUS_NONE
	add_child(stats_button)
	stats_panel = DamageStatsPanel.new()
	stats_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	stats_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	stats_panel.offset_top = XP_BAR_HEIGHT + FONT_SIZE + 80.0
	stats_panel.offset_right = -MARGIN
	add_child(stats_panel)
	stats_panel.setup(battle)
	stats_button.pressed.connect(stats_panel.toggle)
	if battle.director != null:
		event_hud = EventHud.new()
		add_child(event_hud)
		move_child(event_hud, 0)
		event_hud.setup(battle)
	level_up = LevelUpPanel.new()
	add_child(level_up)
	level_up.setup(battle)


## 寶箱的方向標記需要世界鏡頭（Arena 在 bind 之後呼叫）。
func bind_camera(camera: Camera3D) -> void:
	chest_marker = ChestMarker.new()
	add_child(chest_marker)
	move_child(chest_marker, 0)
	chest_marker.setup(_battle, camera)


func _unhandled_input(event: InputEvent) -> void:
	if stats_panel != null and event.is_action_pressed(ACTION_TOGGLE_STATS):
		stats_panel.toggle()
		get_viewport().set_input_as_handled()


## 每幀依局內狀態更新數值。
func update_from(run: RunState) -> void:
	xp_bar.max_value = run.xp_to_next
	xp_bar.value = run.xp
	level_label.text = tr("UI_HUD_LEVEL") % run.level
	time_label.text = format_time(run.elapsed)
	kills_label.text = tr("UI_HUD_KILLS") % run.kills
	hp_bar.max_value = run.max_hp
	hp_bar.value = run.hp
	if run.shield > 0.0:
		hp_label.text = (
			tr("UI_HUD_HP_SHIELD") % [ceili(run.hp), ceili(run.max_hp), ceili(run.shield)]
		)
	else:
		hp_label.text = tr("UI_HUD_HP") % [ceili(run.hp), ceili(run.max_hp)]
	if skill_bar != null:
		skill_bar.refresh()
		stats_panel.tick(get_process_delta_time())
		level_up.sync()
		# 升級與寶箱面板的標題在畫面上方中央，和計時疊在一起；面板顯示期間戰鬥停止，計時先藏起來。
		time_label.visible = not level_up.visible
	if _battle != null:
		_update_loot(get_process_delta_time())
	if event_hud != null:
		event_hud.sync(get_process_delta_time())


func _build_loot(battle: Battle) -> void:
	var column: VBoxContainer = VBoxContainer.new()
	column.position = Vector2(MARGIN, XP_BAR_HEIGHT + FONT_SIZE + 22.0)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(column)
	silver_label = _make_label(FONT_SIZE - 4)
	silver_label.add_theme_color_override("font_color", SILVER_COLOR)
	column.add_child(silver_label)
	item_bar = ItemBarHud.new()
	column.add_child(item_bar)
	item_bar.setup(battle)
	blessing_bar = BlessingBarHud.new()
	column.add_child(blessing_bar)
	blessing_bar.setup(battle, self)
	toast_label = _make_label(FONT_SIZE)
	toast_label.add_theme_color_override("font_color", TOAST_COLOR)
	toast_label.set_anchors_preset(Control.PRESET_CENTER)
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	toast_label.offset_top = 70.0
	toast_label.visible = false
	add_child(toast_label)
	banner_label = _make_label(BANNER_FONT_SIZE)
	banner_label.add_theme_color_override("font_color", BANNER_COLOR)
	banner_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	banner_label.offset_top = XP_BAR_HEIGHT + FONT_SIZE + 40.0
	banner_label.text = tr("UI_MAGNET_BANNER")
	banner_label.visible = false
	add_child(banner_label)
	_banner_duration = float(
		GameData.get_balance_section("magnet").get("banner_duration", TOAST_DURATION)
	)


## 碎銀、道具列、碎銀不足提示（顯示 TOAST_DURATION 秒）、磁鐵橫幅（balance 的 magnet.banner_duration）。
func _update_loot(delta: float) -> void:
	var shown: bool = _battle.loot_enabled
	silver_label.visible = shown
	item_bar.visible = shown
	if not shown:
		blessing_bar.visible = false
		return
	blessing_bar.refresh()
	silver_label.text = tr("UI_HUD_SILVER") % floori(_battle.silver)
	item_bar.refresh()
	if _battle.step_chest_denied:
		toast_label.text = tr("UI_CHEST_DENIED") % _battle.chests.price()
		_toast_time = TOAST_DURATION
	if _battle.step_magnet:
		_banner_time = _banner_duration
	_toast_time = maxf(0.0, _toast_time - delta)
	_banner_time = maxf(0.0, _banner_time - delta)
	toast_label.visible = _toast_time > 0.0
	banner_label.visible = _banner_time > 0.0


## 顯示結算面板，並讓第一個重新開始按鈕取得焦點（Enter／Space 即可重新開始）。
func show_result(run: RunState, class_id: String) -> void:
	var lines: PackedStringArray = [
		tr("UI_RESULT_TIME") % format_time(run.elapsed),
		tr("UI_RESULT_LEVEL") % run.level,
		tr("UI_RESULT_KILLS") % run.kills,
	]
	result_label.text = "\n".join(lines)
	result_title.text = tr("UI_RESULT_CLEARED" if run.cleared else "UI_RESULT_TITLE")
	result_panel.visible = true
	var focus: int = maxi(0, RESTART_CLASSES.find(class_id))
	restart_buttons[focus].grab_focus()


## 秒數 → 「分:秒」（兩位數）。
static func format_time(seconds: float) -> String:
	var total: int = floori(seconds)
	return "%02d:%02d" % [floori(total / float(SECONDS_PER_MINUTE)), total % SECONDS_PER_MINUTE]


func _build_top() -> void:
	xp_bar = _make_bar(XP_COLOR)
	xp_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	xp_bar.offset_bottom = XP_BAR_HEIGHT
	add_child(xp_bar)
	level_label = _make_label(FONT_SIZE)
	level_label.position = Vector2(MARGIN, XP_BAR_HEIGHT + 6.0)
	add_child(level_label)
	time_label = _make_label(FONT_SIZE)
	time_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	time_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	time_label.offset_top = XP_BAR_HEIGHT + 6.0
	add_child(time_label)
	kills_label = _make_label(FONT_SIZE)
	kills_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	kills_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	kills_label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	kills_label.offset_top = XP_BAR_HEIGHT + 6.0
	kills_label.offset_right = -MARGIN
	add_child(kills_label)


func _build_bottom() -> void:
	hp_bar = _make_bar(HP_COLOR)
	hp_bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hp_bar.offset_left = -HP_BAR_SIZE.x * 0.5
	hp_bar.offset_right = HP_BAR_SIZE.x * 0.5
	hp_bar.offset_top = -MARGIN - HP_BAR_SIZE.y
	hp_bar.offset_bottom = -MARGIN
	add_child(hp_bar)
	hp_label = _make_label(FONT_SIZE)
	hp_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hp_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hp_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hp_label.offset_bottom = -MARGIN - HP_BAR_SIZE.y - 4.0
	add_child(hp_label)


func _build_result() -> void:
	result_panel = PanelContainer.new()
	result_panel.set_anchors_preset(Control.PRESET_CENTER)
	result_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	result_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	result_panel.visible = false
	add_child(result_panel)
	var margin: MarginContainer = MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, int(MARGIN * 2.0))
	result_panel.add_child(margin)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", int(MARGIN))
	margin.add_child(column)
	result_title = _make_label(TITLE_FONT_SIZE)
	result_title.text = tr("UI_RESULT_TITLE")
	result_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(result_title)
	result_label = _make_label(RESULT_FONT_SIZE)
	result_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(result_label)
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.add_theme_constant_override("separation", int(MARGIN))
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(buttons)
	for class_id: String in RESTART_CLASSES:
		var button: Button = Button.new()
		button.text = tr("UI_RESULT_RESTART_AS") % tr("CLASS_%s_NAME" % class_id.to_upper())
		button.add_theme_font_size_override("font_size", RESULT_FONT_SIZE)
		button.pressed.connect(restart_requested.emit.bind(class_id))
		buttons.add_child(button)
		restart_buttons.append(button)


func _make_bar(fill_color: Color) -> ProgressBar:
	var bar: ProgressBar = ProgressBar.new()
	bar.show_percentage = false
	var fill: StyleBoxFlat = StyleBoxFlat.new()
	fill.bg_color = fill_color
	var background: StyleBoxFlat = StyleBoxFlat.new()
	background.bg_color = BAR_BACKGROUND
	bar.add_theme_stylebox_override("fill", fill)
	bar.add_theme_stylebox_override("background", background)
	return bar


func _make_label(font_size: int) -> Label:
	var label: Label = Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 6)
	return label
