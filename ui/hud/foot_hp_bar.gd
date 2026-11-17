class_name FootHpBar
extends Control
## 角色腳下的小 HP 條（3A 修訂，WP3.6）：被包圍時不必把視線移到畫面左上角。位置 = 玩家腳下在畫面上的點
## 往下 OFFSET；HP 越低顏色越紅（綠 → 黃 → 紅），有護盾時上面疊一條淡藍色。戰鬥結束後不畫。

const SIZE: Vector2 = Vector2(76.0, 9.0)
const OFFSET: Vector2 = Vector2(0.0, 22.0)
const BACKGROUND: Color = Color(0.05, 0.05, 0.06, 0.8)
const HIGH_COLOR: Color = Color(0.35, 0.9, 0.35)
const MID_COLOR: Color = Color(1.0, 0.82, 0.25)
const LOW_COLOR: Color = Color(0.95, 0.2, 0.15)
const SHIELD_COLOR: Color = Color(0.6, 0.88, 1.0, 0.85)
const SHIELD_HEIGHT: float = 3.0

## 這一幀 HP 條左上角的位置（畫布座標；情境用）。
var bar_rect: Rect2 = Rect2()

var _battle: Battle
var _camera: Camera3D


func setup(battle: Battle, camera: Camera3D) -> void:
	_battle = battle
	_camera = camera
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## HP 比例 → 顏色（> 50% 綠、25%～50% 黃、< 25% 紅，中間線性內插）。
static func color_for(ratio: float) -> Color:
	if ratio >= 0.5:
		return MID_COLOR.lerp(HIGH_COLOR, clampf((ratio - 0.5) / 0.5, 0.0, 1.0))
	return LOW_COLOR.lerp(MID_COLOR, clampf((ratio - 0.25) / 0.25, 0.0, 1.0))


func _process(_delta: float) -> void:
	if _battle == null:
		return
	visible = not _battle.is_over()
	if not visible:
		return
	var feet: Vector3 = Vector3(_battle.motor.position.x, 0.0, _battle.motor.position.y)
	var at: Vector2 = _camera.unproject_position(feet) + OFFSET
	bar_rect = Rect2(at - Vector2(SIZE.x * 0.5, 0.0), SIZE)
	queue_redraw()


func _draw() -> void:
	if _battle == null or _battle.run.max_hp <= 0.0:
		return
	var run: RunState = _battle.run
	var ratio: float = clampf(run.hp / run.max_hp, 0.0, 1.0)
	draw_rect(bar_rect.grow(1.0), BACKGROUND)
	draw_rect(Rect2(bar_rect.position, Vector2(SIZE.x * ratio, SIZE.y)), color_for(ratio))
	if run.shield > 0.0:
		var shield: float = clampf(run.shield / run.max_hp, 0.0, 1.0)
		draw_rect(Rect2(bar_rect.position, Vector2(SIZE.x * shield, SHIELD_HEIGHT)), SHIELD_COLOR)
