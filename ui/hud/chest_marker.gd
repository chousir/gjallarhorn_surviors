class_name ChestMarker
extends Control
## 寶箱方向標記（WP3.2，3A 修訂第 12 項）：寶箱不在畫面內時，在畫面邊緣畫一個指向它的黃色箭頭。
## 寶箱在畫面內（含邊距）時不畫。座標換算用世界鏡頭的 unproject_position。

const COLOR: Color = Color(1.0, 0.82, 0.2)
const OUTLINE: Color = Color(0.1, 0.07, 0.0, 0.85)
## 箭頭離畫面邊緣的距離，以及「算在畫面內」的邊距。
const EDGE_MARGIN: float = 48.0
const ARROW_LENGTH: float = 30.0
const ARROW_WIDTH: float = 18.0
const CHEST_HEIGHT: float = 0.6

## 這一幀是否顯示、箭頭的位置與方向（情境用）。
var showing: bool = false
var tip: Vector2 = Vector2.ZERO
var direction: Vector2 = Vector2.RIGHT

var _battle: Battle
var _camera: Camera3D


func setup(battle: Battle, camera: Camera3D) -> void:
	_battle = battle
	_camera = camera
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	update_marker()
	queue_redraw()


func update_marker() -> void:
	showing = false
	if _battle == null or _camera == null:
		return
	var chests: ChestField = _battle.chests
	if not _battle.loot_enabled or not chests.active or _battle.awaiting_draft():
		return
	var world: Vector3 = Vector3(chests.position.x, CHEST_HEIGHT, chests.position.y)
	var screen: Vector2 = _camera.unproject_position(world)
	var rect: Rect2 = get_rect()
	if rect.grow(-EDGE_MARGIN * 0.5).has_point(screen) and not _camera.is_position_behind(world):
		return
	var center: Vector2 = rect.get_center()
	var offset: Vector2 = screen - center
	if offset.length_squared() < 1.0:
		return
	direction = offset.normalized()
	var half: Vector2 = rect.size * 0.5 - Vector2(EDGE_MARGIN, EDGE_MARGIN)
	# 沿方向射線到內縮矩形的邊界。
	var scale_x: float = half.x / absf(direction.x) if absf(direction.x) > 1e-4 else INF
	var scale_y: float = half.y / absf(direction.y) if absf(direction.y) > 1e-4 else INF
	tip = center + direction * minf(scale_x, scale_y)
	showing = true


func _draw() -> void:
	if not showing:
		return
	var side: Vector2 = Vector2(-direction.y, direction.x) * ARROW_WIDTH * 0.5
	var base: Vector2 = tip - direction * ARROW_LENGTH
	var points: PackedVector2Array = [tip, base + side, base - side]
	draw_colored_polygon(points, COLOR)
	points.append(tip)
	draw_polyline(points, OUTLINE, 2.0)
