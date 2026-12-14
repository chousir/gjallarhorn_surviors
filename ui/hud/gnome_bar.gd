class_name GnomeBar
extends Control
## 金袋侏儒的血條（M-47.3）：場上有侏儒時在上方（有頭目血條時在它下面）顯示名稱、剩餘秒數與金色格子
## （命中次數制，一格一下；打掉的格子變暗）。EventHud 擁有、每幀 sync。

const SEGMENT_SIZE: Vector2 = Vector2(56.0, 16.0)
const SEGMENT_GAP: float = 6.0
const GOLD: Color = Color(1.0, 0.78, 0.2)
const SPENT: Color = Color(0.25, 0.2, 0.1, 0.8)
const OUTLINE: Color = Color(0.0, 0.0, 0.0, 0.85)
const FONT_SIZE: int = 22
## 沒有／有頭目血條時的上緣。
const TOP: float = 160.0
const TOP_UNDER_BOSS: float = 226.0

var label: Label
## 現在畫的格數與剩下的格數（測試與情境用）。
var segments: int = 0
var filled: int = 0

var _battle: Battle


func setup(battle: Battle) -> void:
	_battle = battle
	set_anchors_preset(Control.PRESET_CENTER_TOP)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	label = Label.new()
	label.add_theme_font_size_override("font_size", FONT_SIZE)
	label.add_theme_color_override("font_color", GOLD)
	label.add_theme_color_override("font_outline_color", OUTLINE)
	label.add_theme_constant_override("outline_size", 8)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	visible = false


func sync(under_boss: bool) -> void:
	var gnomes: GreedGnomes = _battle.director.events.gnomes
	visible = gnomes.active()
	if not visible:
		return
	offset_top = TOP_UNDER_BOSS if under_boss else TOP
	var enemies: EnemyManager = _battle.enemies
	var type: int = gnomes.type_index(enemies)
	segments = enemies.type_hit_count[type] if type != EnemyManager.NONE else 0
	filled = gnomes.hits_left(enemies)
	var width: float = segments * SEGMENT_SIZE.x + maxf(0.0, segments - 1) * SEGMENT_GAP
	offset_left = -width * 0.5
	offset_right = width * 0.5
	label.text = (
		tr("UI_EVENT_GNOME_BAR")
		% [
			tr(EventHud.monster_name_key(str(gnomes.config().get("monster", "")))),
			ceili(gnomes.time_left(_battle.director.elapsed))
		]
	)
	label.position = Vector2(0.0, 0.0)
	label.size = Vector2(width, FONT_SIZE + 8.0)
	queue_redraw()


func _draw() -> void:
	if not visible:
		return
	var top: float = FONT_SIZE + 12.0
	for k: int in segments:
		var rect: Rect2 = Rect2(Vector2(k * (SEGMENT_SIZE.x + SEGMENT_GAP), top), SEGMENT_SIZE)
		draw_rect(rect.grow(2.0), OUTLINE)
		draw_rect(rect, GOLD if k < filled else SPENT)
