class_name EventHud
extends Control
## 生成導演與事件的畫面提示：
## - 公告橫幅：頭目登場、災主降臨、圍攻潮預告、菁英小隊、號角低鳴的出現・開始・結果、
##   古代火盆的出現・點燃・熄滅、熔角銘文殘碑的出現・讀完（畫面上方三分之一）。讀完時橫幅寫塊數，
##   那一塊的碑文用小字寫在橫幅下面（detail_label），兩者停留 LORE_DURATION_SCALE 倍的時間。
## - 圍攻潮預告期間畫面邊緣閃紅（EventDirector.warning_active）。音效掛點：AudioManager（目前是空殼）。
## - 頭目血條：場上有頭目或災主時，在上方計時下面顯示名稱與 HP（災主優先）。不寫屬性與種族
##   （2026-12-04 使用者：保留神秘感；在卡片正面揭露，CardFace）。
## - 號角低鳴：等待中寫「走進光圈」與消失前的秒數；進行中寫已守住的秒數與剩餘時間。
## - 金袋侏儒：現身、打倒（寫帶回的碎銀）、逃走的橫幅；在場時頭目血條下面是金色格子（GnomeBar）。

const BANNER_FONT_SIZE: int = 44
const BOSS_FONT_SIZE: int = 26
const BANNER_COLOR: Color = Color(1.0, 0.82, 0.45)
const WARNING_COLOR: Color = Color(1.0, 0.35, 0.3)
const BOSS_BAR_SIZE: Vector2 = Vector2(640.0, 18.0)
const BOSS_BAR_COLOR: Color = Color(0.75, 0.15, 0.2)
const BOSS_TOP: float = 160.0
const BANNER_TOP: float = 250.0
## 邊緣閃紅：閃爍的頻率（每秒幾次）與最深的不透明度。
const FLASH_RATE: float = 3.0
const FLASH_ALPHA: float = 0.55
## 公告種類 → 翻譯鍵（頭目、災主帶怪物名稱，菁英小隊帶數量）。
const TEXT_KEYS: Dictionary[String, String] = {
	SpawnDirector.ANNOUNCE_BOSS: "UI_BOSS_ARRIVES",
	SpawnDirector.ANNOUNCE_CALAMITY: "UI_CALAMITY_ARRIVES",
	BossController.ANNOUNCE_PHASE: "UI_BOSS_PHASE",
	EventDirector.KIND_SIEGE_WARNING: "UI_SIEGE_WARNING",
	EventDirector.KIND_ELITE_SQUAD: "UI_EVENT_ELITE_SQUAD",
	EventDirector.KIND_DEFENSE_START: "UI_EVENT_DEFENSE_START",
	EventDirector.KIND_DEFENSE_SUCCESS: "UI_EVENT_DEFENSE_SUCCESS",
	EventDirector.KIND_DEFENSE_FAIL: "UI_EVENT_DEFENSE_FAIL",
	EventDirector.KIND_DEFENSE_APPEAR: "UI_EVENT_DEFENSE_APPEAR",
	EventDirector.KIND_BRAZIER_APPEAR: "UI_EVENT_BRAZIER_APPEAR",
	EventDirector.KIND_BRAZIER_LIT: "UI_EVENT_BRAZIER_LIT",
	EventDirector.KIND_BRAZIER_CLEARED: "UI_EVENT_BRAZIER_CLEARED",
	EventDirector.KIND_INSCRIPTION_APPEAR: "UI_EVENT_INSCRIPTION_APPEAR",
	EventDirector.KIND_INSCRIPTION_READ: "UI_EVENT_INSCRIPTION_READ",
	GreedGnomes.KIND_APPEAR: "UI_EVENT_GNOME_APPEAR",
	GreedGnomes.KIND_KILLED: "UI_EVENT_GNOME_KILLED",
	GreedGnomes.KIND_ESCAPED: "UI_EVENT_GNOME_ESCAPED",
}
## 第 n 塊殘碑的碑文（n 從 1 起）。
const INSCRIPTION_TEXT_KEY: String = "UI_EVENT_INSCRIPTION_TEXT_%d"
## 有碑文的橫幅停留的倍數（要讀完一句話）。
const LORE_DURATION_SCALE: float = 2.0
const EDGE_SHADER_CODE: String = """
shader_type canvas_item;
uniform float strength = 0.0;
void fragment() {
	vec2 d = abs(UV - vec2(0.5)) * 2.0;
	float edge = smoothstep(0.62, 1.0, max(d.x, d.y));
	COLOR = vec4(0.9, 0.05, 0.05, edge * strength);
}
"""

var banner_label: Label
var boss_name: Label
var boss_bar: ProgressBar
var defense_label: Label
## 橫幅下面的小字（殘碑的碑文）；目前的文字（測試與情境用）。
var detail_label: Label
var detail_text: String = ""
var edge_flash: ColorRect
var gnome_bar: GnomeBar
## 目前橫幅的文字（測試與情境用）。
var banner_text: String = ""

var _battle: Battle
var _banner_time: float = 0.0
var _banner_duration: float = 0.0
var _clock: float = 0.0
## 已經讀到 director.history 的哪裡。
var _read: int = 0
var _edge_material: ShaderMaterial


func setup(battle: Battle) -> void:
	_battle = battle
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_duration = float(GameData.get_balance_section("director").get("banner_duration", 3.0))
	edge_flash = ColorRect.new()
	edge_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	edge_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader: Shader = Shader.new()
	shader.code = EDGE_SHADER_CODE
	_edge_material = ShaderMaterial.new()
	_edge_material.shader = shader
	edge_flash.material = _edge_material
	edge_flash.visible = false
	add_child(edge_flash)
	banner_label = _label(BANNER_FONT_SIZE, BANNER_COLOR)
	banner_label.offset_top = BANNER_TOP
	banner_label.visible = false
	add_child(banner_label)
	boss_name = _label(BOSS_FONT_SIZE, Color.WHITE)
	boss_name.offset_top = BOSS_TOP
	add_child(boss_name)
	boss_bar = ProgressBar.new()
	boss_bar.show_percentage = false
	boss_bar.set_anchors_preset(Control.PRESET_CENTER_TOP)
	boss_bar.custom_minimum_size = BOSS_BAR_SIZE
	boss_bar.offset_left = -BOSS_BAR_SIZE.x * 0.5
	boss_bar.offset_right = BOSS_BAR_SIZE.x * 0.5
	boss_bar.offset_top = BOSS_TOP + BOSS_FONT_SIZE + 12.0
	boss_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill: StyleBoxFlat = StyleBoxFlat.new()
	fill.bg_color = BOSS_BAR_COLOR
	boss_bar.add_theme_stylebox_override("fill", fill)
	add_child(boss_bar)
	defense_label = _label(BOSS_FONT_SIZE, BANNER_COLOR)
	defense_label.offset_top = BANNER_TOP + BANNER_FONT_SIZE + 24.0
	add_child(defense_label)
	detail_label = _label(BOSS_FONT_SIZE, BANNER_COLOR)
	detail_label.visible = false
	add_child(detail_label)
	gnome_bar = GnomeBar.new()
	add_child(gnome_bar)
	gnome_bar.setup(battle)


func sync(delta: float) -> void:
	var director: SpawnDirector = _battle.director
	_clock += delta
	while _read < director.history.size():
		var announcement: Dictionary = director.history[_read]
		_read += 1
		var text: String = describe(announcement)
		if not text.is_empty():
			banner_text = text
			banner_label.text = text
			var warning: bool = (
				str(announcement.get("kind", "")) == EventDirector.KIND_SIEGE_WARNING
				or str(announcement.get("kind", "")) == SpawnDirector.ANNOUNCE_CALAMITY
			)
			banner_label.add_theme_color_override(
				"font_color", WARNING_COLOR if warning else BANNER_COLOR
			)
			detail_text = detail(announcement)
			detail_label.text = detail_text
			_banner_time = _banner_duration * (LORE_DURATION_SCALE if detail_text != "" else 1.0)
	_banner_time = maxf(0.0, _banner_time - delta)
	banner_label.visible = _banner_time > 0.0
	detail_label.visible = banner_label.visible and detail_text != ""
	var events: EventDirector = director.events
	edge_flash.visible = events.warning_active
	if events.warning_active:
		var pulse: float = 0.5 + 0.5 * sin(_clock * TAU * FLASH_RATE)
		_edge_material.set_shader_parameter("strength", FLASH_ALPHA * pulse)
	_sync_boss(director)
	gnome_bar.sync(boss_bar.visible)
	defense_label.visible = events.defense_active
	# 號角的進度也在橫幅下面時，碑文再往下一行。
	detail_label.offset_top = (
		BANNER_TOP
		+ BANNER_FONT_SIZE
		+ 24.0
		+ (BOSS_FONT_SIZE + 16.0 if defense_label.visible else 0.0)
	)
	if events.defense_active and not events.defense_started:
		defense_label.text = (
			tr("UI_EVENT_DEFENSE_WAITING")
			% maxi(0, ceili(events.defense_sink_at - director.elapsed))
		)
	elif events.defense_active:
		defense_label.text = (
			tr("UI_EVENT_DEFENSE_PROGRESS")
			% [
				minf(events.defense_held, events.defense_hold_time),
				roundi(events.defense_hold_time)
			]
		)


## 公告的顯示文字（沒有對應文字時回傳空字串）。
func describe(announcement: Dictionary) -> String:
	var kind: String = str(announcement.get("kind", ""))
	var id: String = str(announcement.get("id", ""))
	if kind == SpawnDirector.ANNOUNCE_BOSS or kind == SpawnDirector.ANNOUNCE_CALAMITY:
		return tr(TEXT_KEYS[kind]) % tr(monster_name_key(id))
	if kind == BossController.ANNOUNCE_PHASE:
		# 資料可以指定自己的翻譯鍵；文字裡有 %s 時填頭目名稱。
		var text: String = tr(str(announcement.get("text", TEXT_KEYS[kind])))
		return text % tr(monster_name_key(id)) if text.contains("%s") else text
	if kind == EventDirector.KIND_ELITE_SQUAD or kind == EventDirector.KIND_BRAZIER_APPEAR:
		return tr(TEXT_KEYS[kind]) % id
	if kind == EventDirector.KIND_BRAZIER_CLEARED or kind == GreedGnomes.KIND_KILLED:
		return tr(TEXT_KEYS[kind]) % int(id)
	if kind == EventDirector.KIND_INSCRIPTION_READ:
		var cap: int = int(_battle.director.events.inscription_config().get("record_cap", 0))
		return tr(TEXT_KEYS[kind]) % [int(id), cap]
	return tr(TEXT_KEYS[kind]) if TEXT_KEYS.has(kind) else ""


## 橫幅下面的小字：讀完殘碑時是那一塊的碑文；其他公告沒有（空字串）。
func detail(announcement: Dictionary) -> String:
	if str(announcement.get("kind", "")) != EventDirector.KIND_INSCRIPTION_READ:
		return ""
	return tr(INSCRIPTION_TEXT_KEY % int(str(announcement.get("id", "0"))))


static func monster_name_key(monster_id: String) -> String:
	return "MONSTER_%s_NAME" % monster_id.to_upper()


## 怪物的顯示名稱；菁英版（ID 以 EliteRoster.ELITE_SUFFIX 結尾）是「菁英・原本的名稱」。
static func monster_label(monster_id: String) -> String:
	if monster_id.ends_with(EliteRoster.ELITE_SUFFIX):
		var base: String = monster_id.trim_suffix(EliteRoster.ELITE_SUFFIX)
		return (
			TranslationServer.translate("UI_MONSTER_ELITE")
			% TranslationServer.translate(monster_name_key(base))
		)
	return TranslationServer.translate(monster_name_key(monster_id))


## 血條顯示災主（有的話），否則最早登場的頭目。
func _sync_boss(director: SpawnDirector) -> void:
	var shown: BossController = null
	for boss: BossController in director.bosses:
		if shown == null or (boss.calamity and not shown.calamity):
			shown = boss
	var index: int = shown.index_in(_battle.enemies) if shown != null else EnemyManager.NONE
	boss_name.visible = index != EnemyManager.NONE
	boss_bar.visible = index != EnemyManager.NONE
	if index == EnemyManager.NONE:
		return
	boss_name.text = tr(monster_name_key(shown.monster_id))
	boss_bar.max_value = shown.max_hp
	boss_bar.value = _battle.enemies.hp[index]


static func _label(font_size: int, color: Color) -> Label:
	var label: Label = Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	label.add_theme_constant_override("outline_size", 8)
	label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
