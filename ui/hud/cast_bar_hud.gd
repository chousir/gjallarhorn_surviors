class_name CastBarHud
extends Control
## 角色頭上的施法條（SX-21）：正在詠唱的技能一個一條，寫技能名、填滿的部分是詠唱進度；由上而下照
## 技能欄的順序排，最下面那條貼著頭頂。詠唱時間為 0 的技能、二重詠唱的第二次不會詠唱，所以不顯示。
## 位置 = 玩家頭頂在畫面上的點往上 OFFSET。職業資料 cast_bars 為 true 時 BattleHud 才建立；
## 戰鬥結束後不畫。

const BAR_SIZE: Vector2 = Vector2(156.0, 20.0)
const ROW_GAP: float = 4.0
## 頭頂在世界中的高度（灰盒膠囊高 1.8）。
const HEAD_HEIGHT: float = 1.9
const OFFSET: Vector2 = Vector2(0.0, -10.0)
const FONT_SIZE: int = 15
const OUTLINE_SIZE: int = 4
const BACKGROUND: Color = Color(0.05, 0.05, 0.08, 0.8)
const FILL_COLOR: Color = Color(0.55, 0.72, 1.0, 0.9)
const BORDER_COLOR: Color = Color(0.85, 0.88, 1.0, 0.9)
const TEXT_COLOR: Color = Color(1.0, 1.0, 1.0)
const OUTLINE_COLOR: Color = Color(0.0, 0.0, 0.0, 0.85)

## 這一幀每條的位置與內容（情境與測試用）：[[技能 ID, 進度, Rect2], …]。
var bars: Array[Array] = []

var _battle: Battle
var _camera: Camera3D
var _names: Dictionary[String, String] = {}
var _drawn_any: bool = false


func setup(battle: Battle, camera: Camera3D) -> void:
	_battle = battle
	_camera = camera
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## 正在詠唱的技能，照技能欄順序：[[技能 ID, 進度], …]。
static func casting_rows(caster: SkillCaster) -> Array[Array]:
	var rows: Array[Array] = []
	for slot: int in caster.skills.size():
		var progress: float = caster.cast_progress(slot)
		if progress >= 0.0:
			rows.append([caster.skills[slot].id, progress])
	return rows


## count 條的位置：最下面那條的下緣在 head（頭頂的畫面座標）往上 OFFSET，往上疊。
static func row_rects(head: Vector2, count: int) -> Array[Rect2]:
	var rects: Array[Rect2] = []
	var bottom: float = head.y + OFFSET.y
	var top: float = bottom - count * BAR_SIZE.y - maxi(count - 1, 0) * ROW_GAP
	for k: int in count:
		var y: float = top + k * (BAR_SIZE.y + ROW_GAP)
		rects.append(Rect2(Vector2(head.x - BAR_SIZE.x * 0.5, y), BAR_SIZE))
	return rects


func _process(_delta: float) -> void:
	if _battle == null:
		return
	var rows: Array[Array] = []
	if not _battle.is_over():
		rows = casting_rows(_battle.skills)
	if rows.is_empty() and not _drawn_any:
		return
	bars.clear()
	if not rows.is_empty():
		var at: Vector2 = _battle.motor.position
		var head: Vector2 = _camera.unproject_position(Vector3(at.x, HEAD_HEIGHT, at.y))
		var rects: Array[Rect2] = row_rects(head, rows.size())
		for k: int in rows.size():
			bars.append([rows[k][0], rows[k][1], rects[k]])
	_drawn_any = not bars.is_empty()
	queue_redraw()


func _draw() -> void:
	var font: Font = get_theme_default_font()
	for bar: Array in bars:
		var rect: Rect2 = bar[2]
		var progress: float = bar[1]
		draw_rect(rect.grow(1.0), BACKGROUND)
		draw_rect(Rect2(rect.position, Vector2(rect.size.x * progress, rect.size.y)), FILL_COLOR)
		draw_rect(rect.grow(1.0), BORDER_COLOR, false, 1.0)
		var text: String = _name_of(str(bar[0]))
		var baseline: Vector2 = Vector2(
			rect.position.x,
			rect.position.y + (rect.size.y + font.get_ascent(FONT_SIZE)) * 0.5 - 2.0
		)
		draw_string_outline(
			font,
			baseline,
			text,
			HORIZONTAL_ALIGNMENT_CENTER,
			rect.size.x,
			FONT_SIZE,
			OUTLINE_SIZE,
			OUTLINE_COLOR
		)
		draw_string(
			font, baseline, text, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, FONT_SIZE, TEXT_COLOR
		)


func _name_of(skill_id: String) -> String:
	if not _names.has(skill_id):
		_names[skill_id] = SkillTooltip.tr_key("SKILL_%s_NAME" % skill_id.to_upper())
	return _names[skill_id]
