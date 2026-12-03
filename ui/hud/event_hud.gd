class_name EventHud
extends Control
## 生成導演與事件的畫面提示：
## - 公告橫幅：頭目登場、災主降臨、圍攻潮預告、菁英小隊、定點防守的開始與結果（畫面上方三分之一）。
## - 圍攻潮預告期間畫面邊緣閃紅（EventDirector.warning_active）。音效掛點：AudioManager（目前是空殼）。
## - 頭目血條：場上有頭目或災主時，在上方計時下面顯示名稱與 HP（災主優先）；血條右邊是屬性與種族
##   （屬性色的方塊是圖示的佔位）。
## - 定點防守進度：已守住的秒數與剩餘時間。

const BANNER_FONT_SIZE: int = 44
const BOSS_FONT_SIZE: int = 26
const BANNER_COLOR: Color = Color(1.0, 0.82, 0.45)
const WARNING_COLOR: Color = Color(1.0, 0.35, 0.3)
const BOSS_BAR_SIZE: Vector2 = Vector2(640.0, 18.0)
const BOSS_BAR_COLOR: Color = Color(0.75, 0.15, 0.2)
const BOSS_TOP: float = 160.0
const BOSS_TAG_FONT_SIZE: int = 20
const BOSS_TAG_ICON: Vector2 = Vector2(18.0, 18.0)
const BOSS_TAG_GAP: float = 12.0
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
}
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
## 頭目的屬性與種族（血條右邊）：屬性色的方塊與文字。
var boss_tags: HBoxContainer
var boss_tag_icon: ColorRect
var boss_tag_label: Label
var defense_label: Label
var edge_flash: ColorRect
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
	_build_boss_tags()
	defense_label = _label(BOSS_FONT_SIZE, BANNER_COLOR)
	defense_label.offset_top = BANNER_TOP + BANNER_FONT_SIZE + 24.0
	add_child(defense_label)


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
			_banner_time = _banner_duration
	_banner_time = maxf(0.0, _banner_time - delta)
	banner_label.visible = _banner_time > 0.0
	var events: EventDirector = director.events
	edge_flash.visible = events.warning_active
	if events.warning_active:
		var pulse: float = 0.5 + 0.5 * sin(_clock * TAU * FLASH_RATE)
		_edge_material.set_shader_parameter("strength", FLASH_ALPHA * pulse)
	_sync_boss(director)
	defense_label.visible = events.defense_active
	if events.defense_active:
		defense_label.text = (
			tr("UI_EVENT_DEFENSE_PROGRESS")
			% [
				minf(events.defense_held, events.defense_hold_time),
				roundi(events.defense_hold_time),
				maxi(0, ceili(events.defense_deadline - director.elapsed)),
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
	if kind == EventDirector.KIND_ELITE_SQUAD:
		return tr(TEXT_KEYS[kind]) % id
	return tr(TEXT_KEYS[kind]) if TEXT_KEYS.has(kind) else ""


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
	boss_tags.visible = index != EnemyManager.NONE
	if index == EnemyManager.NONE:
		return
	boss_name.text = tr(monster_name_key(shown.monster_id))
	var monster: Dictionary = _battle.roster[_battle.enemies.types[index]]
	boss_tag_label.text = boss_tags_text(monster)
	boss_tag_icon.color = element_color(_battle.element_table, str(monster.get("element", "")))
	boss_bar.max_value = shown.max_hp
	boss_bar.value = _battle.enemies.hp[index]


## 「火屬性・動物型」（沒寫的屬性是無屬性）。
static func boss_tags_text(monster: Dictionary) -> String:
	var element: String = str(monster.get("element", ""))
	if element.is_empty():
		element = ElementIds.IDS[ElementIds.NEUTRAL]
	return (
		TranslationServer.translate("UI_BOSS_TAGS")
		% [
			TranslationServer.translate(GearText.element_name_key(element)),
			TranslationServer.translate(GearText.target_name_key(str(monster.get("race", ""))))
		]
	)


## 屬性的顏色（elements 平衡區段；沒有時白色）。
static func element_color(elements: Dictionary, element: String) -> Color:
	var entry: Variant = elements.get(element, {})
	if entry is Dictionary and (entry as Dictionary).has("color"):
		return Color(str((entry as Dictionary)["color"]))
	return Color.WHITE


func _build_boss_tags() -> void:
	boss_tags = HBoxContainer.new()
	boss_tags.set_anchors_preset(Control.PRESET_CENTER_TOP)
	boss_tags.offset_left = BOSS_BAR_SIZE.x * 0.5 + BOSS_TAG_GAP
	boss_tags.offset_top = (
		BOSS_TOP + BOSS_FONT_SIZE + 12.0 + (BOSS_BAR_SIZE.y - BOSS_TAG_FONT_SIZE) * 0.5
	)
	boss_tags.add_theme_constant_override("separation", 8)
	boss_tags.alignment = BoxContainer.ALIGNMENT_BEGIN
	boss_tags.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_tag_icon = ColorRect.new()
	boss_tag_icon.custom_minimum_size = BOSS_TAG_ICON
	boss_tag_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	boss_tag_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_tags.add_child(boss_tag_icon)
	boss_tag_label = _label(BOSS_TAG_FONT_SIZE, Color.WHITE)
	boss_tag_label.set_anchors_preset(Control.PRESET_TOP_LEFT)
	boss_tag_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	boss_tags.add_child(boss_tag_label)
	boss_tags.visible = false
	add_child(boss_tags)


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
