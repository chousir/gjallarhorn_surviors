class_name ChestMarker
extends Control
## 寶箱方向標記（3A 修訂第 12 項；每個寶箱一個）：寶箱不在畫面內時，在畫面邊緣畫一個
## 指向它的黃色箭頭。寶箱在畫面內（含邊距）時不畫；場上有多個時，只畫離玩家最近的 MAX_MARKERS 個
## 畫面外的寶箱。座標換算用世界鏡頭的 unproject_position。
## 古代火盆（火山黑日）也一樣：菁英還沒打完的每座在畫面外時畫綠色箭頭（鎖住或已點燃的轉暗）。
## 還沒讀的熔角銘文殘碑：畫面外時畫淡金色的箭頭。
## 號角低鳴在場上（等待中或進行中）：畫面外時畫亮金色的箭頭。
## 金袋侏儒在場上：畫面外時畫金色的箭頭。

const COLOR: Color = Color(1.0, 0.82, 0.2)
const BRAZIER_COLOR: Color = MinimapHud.BRAZIER_COLOR
const BRAZIER_DIM_COLOR: Color = MinimapHud.BRAZIER_DIM_COLOR
const INSCRIPTION_COLOR: Color = Color(1.0, 0.9, 0.6)
const HORN_COLOR: Color = Color(1.0, 0.84, 0.25)
const GNOME_COLOR: Color = MinimapHud.GNOME_COLOR
const OUTLINE: Color = Color(0.1, 0.07, 0.0, 0.85)
## 箭頭離畫面邊緣的距離，以及「算在畫面內」的邊距。
const EDGE_MARGIN: float = 48.0
const ARROW_LENGTH: float = 30.0
const ARROW_WIDTH: float = 18.0
const CHEST_HEIGHT: float = 0.6
## 最多同時顯示幾個箭頭（D-13：最近的 3 個）。
const MAX_MARKERS: int = 3

## 這一幀是否有箭頭、每個箭頭的位置與方向（由近到遠；情境用）。tip／direction 是最近的那一個。
var showing: bool = false
var tips: PackedVector2Array = []
var directions: PackedVector2Array = []
var tip: Vector2 = Vector2.ZERO
var direction: Vector2 = Vector2.RIGHT
## 火盆的箭頭（位置、方向、是否轉暗）。
var brazier_tips: PackedVector2Array = []
var brazier_directions: PackedVector2Array = []
var brazier_dim: PackedByteArray = []
## 殘碑的箭頭（有的話一個）。
var inscription_tips: PackedVector2Array = []
var inscription_directions: PackedVector2Array = []
## 號角的箭頭（有的話一個）。
var horn_tips: PackedVector2Array = []
var horn_directions: PackedVector2Array = []
## 金袋侏儒的箭頭（有的話一個）。
var gnome_tips: PackedVector2Array = []
var gnome_directions: PackedVector2Array = []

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
	tips.clear()
	directions.clear()
	brazier_tips.clear()
	brazier_directions.clear()
	brazier_dim.clear()
	inscription_tips.clear()
	inscription_directions.clear()
	horn_tips.clear()
	horn_directions.clear()
	gnome_tips.clear()
	gnome_directions.clear()
	if _battle == null or _camera == null:
		return
	if not _battle.loot_enabled or _battle.awaiting_draft():
		return
	var rect: Rect2 = get_rect()
	var half: Vector2 = rect.size * 0.5 - Vector2(EDGE_MARGIN, EDGE_MARGIN)
	if _battle.director != null:
		var events: EventDirector = _battle.director.events
		for k: int in events.brazier_points.size():
			if not events.brazier_marked(k):
				continue
			var away: Vector2 = _screen_offset(events.brazier_points[k])
			if away != Vector2.ZERO:
				var heading: Vector2 = away.normalized()
				brazier_tips.append(_edge_point(rect, half, heading))
				brazier_directions.append(heading)
				brazier_dim.append(
					1 if events.brazier_lit[k] != 0 or events.braziers_locked() else 0
				)
		if events.inscription_active:
			var offset: Vector2 = _screen_offset(events.inscription_point)
			if offset != Vector2.ZERO:
				var toward: Vector2 = offset.normalized()
				inscription_tips.append(_edge_point(rect, half, toward))
				inscription_directions.append(toward)
		if events.defense_active:
			var horn_offset: Vector2 = _screen_offset(events.defense_center)
			if horn_offset != Vector2.ZERO:
				var horn_toward: Vector2 = horn_offset.normalized()
				horn_tips.append(_edge_point(rect, half, horn_toward))
				horn_directions.append(horn_toward)
		if events.gnomes.active():
			var gnome_offset: Vector2 = _screen_offset(events.gnomes.position)
			if gnome_offset != Vector2.ZERO:
				var gnome_toward: Vector2 = gnome_offset.normalized()
				gnome_tips.append(_edge_point(rect, half, gnome_toward))
				gnome_directions.append(gnome_toward)
	# 畫面外的寶箱依離玩家的距離排序，取最近的幾個。
	var player: Vector2 = _battle.motor.position
	var offscreen: Array[Vector3] = []
	for chest: Vector2 in _battle.chests.positions:
		var offset: Vector2 = _screen_offset(chest)
		if offset != Vector2.ZERO:
			offscreen.append(Vector3(chest.distance_squared_to(player), offset.x, offset.y))
	offscreen.sort()
	for k: int in mini(offscreen.size(), MAX_MARKERS):
		var toward: Vector2 = Vector2(offscreen[k].y, offscreen[k].z).normalized()
		tips.append(_edge_point(rect, half, toward))
		directions.append(toward)
	showing = not tips.is_empty()
	if showing:
		tip = tips[0]
		direction = directions[0]


## 從畫面中心沿方向射線到內縮矩形（半寬 half）的邊界。
static func _edge_point(rect: Rect2, half: Vector2, toward: Vector2) -> Vector2:
	var scale_x: float = half.x / absf(toward.x) if absf(toward.x) > 1e-4 else INF
	var scale_y: float = half.y / absf(toward.y) if absf(toward.y) > 1e-4 else INF
	return rect.get_center() + toward * minf(scale_x, scale_y)


## 寶箱相對於畫面中心的位移（畫布座標）；在畫面內（不必畫箭頭）時回傳零向量。
func _screen_offset(chest: Vector2) -> Vector2:
	var world: Vector3 = Vector3(chest.x, CHEST_HEIGHT, chest.y)
	var screen: Vector2 = _camera.unproject_position(world)
	var rect: Rect2 = get_rect()
	if rect.grow(-EDGE_MARGIN * 0.5).has_point(screen) and not _camera.is_position_behind(world):
		return Vector2.ZERO
	var offset: Vector2 = screen - rect.get_center()
	return offset if offset.length_squared() >= 1.0 else Vector2.ZERO


func _draw() -> void:
	for k: int in tips.size():
		_draw_arrow(tips[k], directions[k], COLOR)
	for k: int in brazier_tips.size():
		var color: Color = BRAZIER_DIM_COLOR if brazier_dim[k] != 0 else BRAZIER_COLOR
		_draw_arrow(brazier_tips[k], brazier_directions[k], color)
	for k: int in inscription_tips.size():
		_draw_arrow(inscription_tips[k], inscription_directions[k], INSCRIPTION_COLOR)
	for k: int in horn_tips.size():
		_draw_arrow(horn_tips[k], horn_directions[k], HORN_COLOR)
	for k: int in gnome_tips.size():
		_draw_arrow(gnome_tips[k], gnome_directions[k], GNOME_COLOR)


func _draw_arrow(at: Vector2, toward: Vector2, color: Color) -> void:
	var side: Vector2 = Vector2(-toward.y, toward.x) * ARROW_WIDTH * 0.5
	var base: Vector2 = at - toward * ARROW_LENGTH
	var points: PackedVector2Array = [at, base + side, base - side]
	draw_colored_polygon(points, color)
	points.append(at)
	draw_polyline(points, OUTLINE, 2.0)
