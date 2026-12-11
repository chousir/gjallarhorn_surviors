class_name BattleHud
extends CanvasLayer
## 戰鬥 HUD（SV-02～04；灰盒：預設主題 + 文字）。版面對齊展示圖的資訊位置：
## - 左上（SV-03）：PlayerFrameHud——頭像、等級、角色名與職業、HP 條（含護盾）、本局經驗條、增益圖示；
##   下面是一般神祇的圖示列。
## - 上方中央（SV-02）：計時；下面一排擊殺、碎銀、下一個寶箱的價格；再下面是時段與天氣。
## - 右上（S1.4-10）：小地圖，左邊是 ＋／－ 縮放與 DPS（傷害統計）按鈕，下面是地圖名與座標；
##   傷害統計面板（S1.4-02，K 鍵或按鈕）開在地圖名的下面。
## - 下方（SV-04）：技能列（普攻 + 4 格），右邊是閃避的冷卻格（DodgeSlotHud，SX-37），
##   正上方是道具列（格數 = run_items.slots）。
## - 角色腳下：小 HP 條（FootHpBar）；頭上：施法條（CastBarHud，職業資料 cast_bars 開著時）。寶箱在畫面外時畫面邊緣有方向箭頭（ChestMarker）。
## - 升級三選一與寶箱（LevelUpPanel）；生成導演的橫幅、頭目血條、圍攻潮的邊緣閃紅（EventHud）。
## - 暫停選單（PauseMenu，Esc）；結算畫面（ResultPanel：陣亡、遠征成功、放棄遠征）。
## 文字一律走翻譯表（data/strings/zh_TW.csv）。介面在程式中建立。

## 按下重新開始；class_id 是要用的職業。
signal restart_requested(class_id: String)
## 在暫停選單確認放棄遠征。
signal abandon_requested
## 結算畫面的「返回號角堡」「再次遠征」（從主城出發的遠征）。
signal hub_requested
signal retry_requested

const MARGIN: float = 24.0
const FONT_SIZE: int = 28
const TIME_FONT_SIZE: int = 40
const STAT_FONT_SIZE: int = 26
const SMALL_FONT_SIZE: int = 22
const SECONDS_PER_MINUTE: int = 60
const ACTION_TOGGLE_STATS: StringName = &"toggle_damage_stats"
const SILVER_COLOR: Color = Color(1.0, 0.85, 0.3)
const PRICE_COLOR: Color = Color(1.0, 0.72, 0.35)
const TOAST_COLOR: Color = Color(1.0, 0.55, 0.45)
const BANNER_COLOR: Color = Color(0.92, 0.6, 1.0)
const PANEL_COLOR: Color = Color(0.06, 0.07, 0.09, 0.78)
const PANEL_BORDER: Color = Color(0.55, 0.5, 0.4)
const TOAST_DURATION: float = 1.6
const BANNER_FONT_SIZE: int = 40
const BANNER_TOP: float = 330.0
const MAP_BUTTON_SIZE: Vector2 = Vector2(60.0, 60.0)
## 技能列的高度（格子 + 兩行字），道具列排在它上面。
const SKILL_BAR_HEIGHT: float = 128.0
## 閃避格和技能列之間的距離（比技能格之間寬，看得出不是技能欄的一格）。
const DODGE_SLOT_GAP: float = 30.0
const RESULT_DIM: Color = Color(0.0, 0.0, 0.0, 0.6)
## 結算時成就通知的位置（結算面板下方）。
const RESULT_TOAST_TOP: float = 925.0

var player_frame: PlayerFrameHud
## 下面幾個是頭像框裡的元件（情境沿用舊的名稱）。
var hp_bar: ProgressBar
var hp_label: Label
var xp_bar: ProgressBar
var level_label: Label
## 上方中央：計時、擊殺、碎銀、寶箱價格、時段與天氣（整組在升級與寶箱面板顯示時藏起來）。
var top_center: VBoxContainer
var time_label: Label
var kills_label: Label
var silver_label: Label
var price_label: Label
var ambience_label: Label
## 打倒災主之後的拾取倒數（VictoryLap）。
var victory_label: Label
## 右上：小地圖與按鈕、地圖名與座標。
var minimap: MinimapHud
var zoom_in_button: Button
var zoom_out_button: Button
var map_label: Label
## 結算時蓋住戰場與 HUD 的半透明黑底。
var result_dim: ColorRect
var result_panel: ResultPanel
## 成就達成的通知：結算時顯示這一局剛達成的。
var achievement_toast: AchievementToast
## 結算統計欄的文字與標題（ResultPanel 的元件）。
var result_label: Label
var result_title: Label
var restart_buttons: Array[Button] = []
## 公告橫幅、圍攻潮預告的邊緣閃紅、頭目血條、號角低鳴的進度（有生成導演時才建立）。
var event_hud: EventHud
var skill_bar: SkillBarHud
var dodge_slot: DodgeSlotHud
var stats_panel: DamageStatsPanel
var stats_button: Button
var level_up: LevelUpPanel
var item_bar: ItemBarHud
var blessing_bar: BlessingBarHud
var toast_label: Label
var banner_label: Label
var chest_marker: ChestMarker
var foot_hp: FootHpBar
## 職業資料 cast_bars 為 false 時是 null。
var cast_bars: CastBarHud
var pause_menu: PauseMenu

var _battle: Battle
var _map_name: String = ""
var _toast_time: float = 0.0
var _banner_time: float = 0.0
var _banner_duration: float = 0.0


## 接上戰鬥。Arena 在 _ready 呼叫；class_id 決定頭像，map_id 決定小地圖上的地圖名。
func bind(battle: Battle, class_id: String, map_id: String) -> void:
	_battle = battle
	_map_name = tr("MAP_%s_NAME" % map_id.to_upper())
	if battle.director != null:
		event_hud = EventHud.new()
		add_child(event_hud)
		event_hud.setup(battle)
	player_frame = PlayerFrameHud.new()
	player_frame.position = Vector2(MARGIN, 16.0)
	add_child(player_frame)
	player_frame.setup(class_id, GameData.get_class_data(class_id))
	hp_bar = player_frame.hp_bar
	hp_label = player_frame.hp_label
	xp_bar = player_frame.xp_bar
	level_label = player_frame.level_label
	_build_top_center()
	_build_map_corner()
	_build_bottom()
	_build_messages()
	level_up = LevelUpPanel.new()
	add_child(level_up)
	level_up.setup(battle)
	result_dim = ColorRect.new()
	result_dim.color = RESULT_DIM
	result_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	result_dim.visible = false
	add_child(result_dim)
	result_panel = ResultPanel.new()
	add_child(result_panel)
	result_panel.restart_requested.connect(restart_requested.emit)
	result_panel.hub_requested.connect(hub_requested.emit)
	result_panel.retry_requested.connect(retry_requested.emit)
	achievement_toast = AchievementToast.new()
	achievement_toast.top = RESULT_TOAST_TOP
	add_child(achievement_toast)
	result_label = result_panel.stats_label
	result_title = result_panel.title
	restart_buttons = result_panel.restart_buttons
	pause_menu = PauseMenu.new()
	add_child(pause_menu)
	pause_menu.abandon_confirmed.connect(abandon_requested.emit)


## 需要世界鏡頭的元件（寶箱方向箭頭、腳下的 HP 條、頭上的施法條、小地圖的鏡頭範圍）。Arena 在 bind 之後呼叫；
## 畫在其他 HUD 的下面。
func bind_camera(camera: Camera3D) -> void:
	minimap.set_camera(camera as FollowCamera)
	chest_marker = ChestMarker.new()
	add_child(chest_marker)
	move_child(chest_marker, 0)
	chest_marker.setup(_battle, camera)
	foot_hp = FootHpBar.new()
	add_child(foot_hp)
	move_child(foot_hp, 0)
	foot_hp.setup(_battle, camera)
	if bool(GameData.get_class_data(_battle.class_id).get("cast_bars", false)):
		cast_bars = CastBarHud.new()
		add_child(cast_bars)
		move_child(cast_bars, 0)
		cast_bars.setup(_battle, camera)


## 時段與天氣的文字（Arena 抽好之後給）。
func set_ambience(text: String) -> void:
	ambience_label.text = text
	ambience_label.visible = not text.is_empty()


## 暫停選單開著（Arena 不推進戰鬥）。
func is_paused() -> bool:
	return pause_menu != null and pause_menu.visible


func _unhandled_input(event: InputEvent) -> void:
	if stats_panel != null and event.is_action_pressed(ACTION_TOGGLE_STATS):
		stats_panel.toggle()
		get_viewport().set_input_as_handled()


## 每幀依局內狀態更新數值。
func update_from(run: RunState) -> void:
	var delta: float = get_process_delta_time()
	player_frame.refresh(_battle)
	time_label.text = format_time(run.elapsed)
	kills_label.text = tr("UI_HUD_KILLS") % run.kills
	map_label.text = (
		tr("UI_HUD_MAP_COORDS")
		% [
			_map_name,
			MinimapHud.coordinates(_battle.motor.position, _battle.map.bounds).x,
			MinimapHud.coordinates(_battle.motor.position, _battle.map.bounds).y,
		]
	)
	skill_bar.refresh()
	dodge_slot.refresh(delta)
	stats_panel.tick(delta)
	level_up.sync()
	# 升級與寶箱面板的標題在畫面上方中央；面板顯示期間戰鬥停止，上方中央整組先藏起來。
	top_center.visible = not level_up.visible
	_update_loot(delta)
	victory_label.visible = _battle.victory.active
	if victory_label.visible:
		victory_label.text = tr("UI_HUD_VICTORY_PICKUP") % ceili(_battle.victory.remaining)
	if event_hud != null:
		event_hud.sync(delta)


## 顯示結算畫面（calamity_id：這張地圖的災主，通關時寫「已討伐」；settlement：遠征結算的摘要，
## 空字典 = 沒有登入角色，見 ResultPanel.present）；之後 Esc 不再打開暫停選單。
## loot：這一局撿到的永久裝備與卡片（GearDropField.collected）。
func show_result(
	run: RunState,
	class_id: String,
	calamity_id: String = "",
	settlement: Dictionary = {},
	loot: Array[Dictionary] = []
) -> void:
	pause_menu.enabled = false
	pause_menu.close()
	stats_panel.visible = false
	toast_label.visible = false
	banner_label.visible = false
	if event_hud != null:
		event_hud.visible = false
	result_dim.visible = true
	result_panel.present(run, class_id, calamity_id, settlement, loot)
	var reached: Variant = settlement.get(Session.KEY_ACHIEVEMENTS, PackedStringArray())
	if reached is PackedStringArray:
		achievement_toast.notify_compact(reached)


## 秒數 → 「分:秒」（兩位數）。
static func format_time(seconds: float) -> String:
	var total: int = floori(seconds)
	return "%02d:%02d" % [floori(total / float(SECONDS_PER_MINUTE)), total % SECONDS_PER_MINUTE]


func _build_top_center() -> void:
	top_center = VBoxContainer.new()
	top_center.set_anchors_preset(Control.PRESET_CENTER_TOP)
	top_center.grow_horizontal = Control.GROW_DIRECTION_BOTH
	top_center.offset_top = 6.0
	top_center.alignment = BoxContainer.ALIGNMENT_BEGIN
	top_center.add_theme_constant_override("separation", 2)
	top_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top_center)
	time_label = _make_label(TIME_FONT_SIZE)
	time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top_center.add_child(time_label)
	var panel: PanelContainer = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _panel_style())
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_center.add_child(panel)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 40)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(row)
	kills_label = _make_label(STAT_FONT_SIZE)
	row.add_child(kills_label)
	silver_label = _make_label(STAT_FONT_SIZE)
	silver_label.add_theme_color_override("font_color", SILVER_COLOR)
	row.add_child(silver_label)
	price_label = _make_label(STAT_FONT_SIZE)
	price_label.add_theme_color_override("font_color", PRICE_COLOR)
	row.add_child(price_label)
	ambience_label = _make_label(SMALL_FONT_SIZE)
	ambience_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ambience_label.visible = false
	top_center.add_child(ambience_label)
	victory_label = _make_label(TIME_FONT_SIZE)
	victory_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	victory_label.add_theme_color_override("font_color", SILVER_COLOR)
	victory_label.visible = false
	top_center.add_child(victory_label)


func _build_map_corner() -> void:
	minimap = MinimapHud.new()
	minimap.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	minimap.offset_left = -MARGIN - MinimapHud.MAP_SIZE.x
	minimap.offset_right = -MARGIN
	minimap.offset_top = 16.0
	minimap.offset_bottom = 16.0 + MinimapHud.MAP_SIZE.y
	add_child(minimap)
	minimap.setup(_battle, GameData.get_balance_section("minimap"))
	minimap.zoom_changed.connect(_sync_zoom_buttons)
	var buttons: VBoxContainer = VBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	buttons.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	buttons.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	buttons.offset_right = minimap.offset_left - 10.0
	buttons.offset_top = 16.0
	add_child(buttons)
	zoom_in_button = _map_button(buttons, "UI_MINIMAP_ZOOM_IN")
	zoom_in_button.pressed.connect(_on_zoom_in)
	zoom_out_button = _map_button(buttons, "UI_MINIMAP_ZOOM_OUT")
	zoom_out_button.pressed.connect(_on_zoom_out)
	stats_button = _map_button(buttons, "UI_STATS_BUTTON")
	_sync_zoom_buttons()
	map_label = _make_label(SMALL_FONT_SIZE)
	map_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	map_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	map_label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	map_label.offset_left = minimap.offset_left
	map_label.offset_right = minimap.offset_right
	map_label.offset_top = minimap.offset_bottom + 4.0
	add_child(map_label)
	stats_panel = DamageStatsPanel.new()
	stats_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	stats_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	stats_panel.offset_top = map_label.offset_top + SMALL_FONT_SIZE + 24.0
	stats_panel.offset_right = -MARGIN
	add_child(stats_panel)
	stats_panel.setup(_battle)
	stats_button.pressed.connect(stats_panel.toggle)


func _build_bottom() -> void:
	skill_bar = SkillBarHud.new()
	skill_bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	skill_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	skill_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	skill_bar.offset_bottom = -10.0
	add_child(skill_bar)
	item_bar = ItemBarHud.new()
	item_bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	item_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	item_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	item_bar.offset_bottom = -10.0 - SKILL_BAR_HEIGHT - 8.0
	add_child(item_bar)
	item_bar.setup(_battle)
	# 技能的 tooltip 要在道具列之後加進來（畫在上面）：普攻的 tooltip 比較長，會蓋到道具列。
	skill_bar.setup(_battle, self)
	dodge_slot = DodgeSlotHud.new()
	dodge_slot.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	var bar_half: float = (
		(
			SkillBarHud.SLOT_COUNT * SkillBarHud.SLOT_SIZE.x
			+ (SkillBarHud.SLOT_COUNT - 1) * SkillBarHud.SEPARATION
		)
		* 0.5
	)
	dodge_slot.offset_left = bar_half + DODGE_SLOT_GAP
	dodge_slot.offset_right = dodge_slot.offset_left + DodgeSlotHud.SLOT_SIZE.x
	dodge_slot.offset_top = -10.0
	dodge_slot.offset_bottom = -10.0
	dodge_slot.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(dodge_slot)
	dodge_slot.setup(_battle, self)
	blessing_bar = BlessingBarHud.new()
	blessing_bar.position = Vector2(MARGIN, player_frame.bottom() + 10.0)
	add_child(blessing_bar)
	blessing_bar.setup(_battle, self)


func _build_messages() -> void:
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
	banner_label.offset_top = BANNER_TOP
	banner_label.text = tr("UI_MAGNET_BANNER")
	banner_label.visible = false
	add_child(banner_label)
	_banner_duration = float(
		GameData.get_balance_section("magnet").get("banner_duration", TOAST_DURATION)
	)


## 碎銀、寶箱價格、道具列、一般神祇列、碎銀不足提示（TOAST_DURATION 秒）、磁鐵橫幅。
## 戰利品關閉時碎銀與價格不顯示（道具列照樣顯示：寶箱以外的方式拿不到道具，就是空的五格）。
func _update_loot(delta: float) -> void:
	var shown: bool = _battle.loot_enabled
	silver_label.visible = shown
	price_label.visible = shown
	item_bar.refresh()
	blessing_bar.refresh()
	if not shown:
		return
	silver_label.text = tr("UI_HUD_SILVER") % floori(_battle.silver)
	price_label.text = tr("UI_HUD_CHEST_PRICE") % _battle.chests.price()
	if _battle.step_chest_denied:
		toast_label.text = tr("UI_CHEST_DENIED") % _battle.chests.price()
		toast_label.add_theme_color_override("font_color", TOAST_COLOR)
		_toast_time = TOAST_DURATION
	var picked: Array[Dictionary] = _battle.drop_field.step_collected
	if not picked.is_empty():
		toast_label.text = LootText.pickup_text(picked.back())
		toast_label.add_theme_color_override("font_color", LootText.color_of(picked.back()))
		_toast_time = TOAST_DURATION
	if _battle.step_magnet:
		_banner_time = _banner_duration
	_toast_time = maxf(0.0, _toast_time - delta)
	_banner_time = maxf(0.0, _banner_time - delta)
	toast_label.visible = _toast_time > 0.0
	banner_label.visible = _banner_time > 0.0


func _on_zoom_in() -> void:
	minimap.zoom_in()


func _on_zoom_out() -> void:
	minimap.zoom_out()


func _sync_zoom_buttons() -> void:
	zoom_in_button.disabled = not minimap.can_zoom_in()
	zoom_out_button.disabled = not minimap.can_zoom_out()


func _map_button(parent: Control, key: String) -> Button:
	var button: Button = Button.new()
	button.text = tr(key)
	button.custom_minimum_size = MAP_BUTTON_SIZE
	button.add_theme_font_size_override("font_size", SMALL_FONT_SIZE + 4)
	button.focus_mode = Control.FOCUS_NONE
	parent.add_child(button)
	return button


static func _panel_style() -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = PANEL_COLOR
	style.border_color = PANEL_BORDER
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.content_margin_left = 28.0
	style.content_margin_right = 28.0
	style.content_margin_top = 4.0
	style.content_margin_bottom = 4.0
	return style


func _make_label(font_size: int) -> Label:
	var label: Label = Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 6)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
