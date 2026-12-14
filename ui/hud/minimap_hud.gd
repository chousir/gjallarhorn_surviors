class_name MinimapHud
extends Control
## 小地圖（S1.4-10）：右上角的正方形，以玩家為中心、北方（−Z）朝上，和戰鬥鏡頭的方向一致。
## 畫出地圖範圍與地圖外（較暗）、障礙物的輪廓（室內地圖反過來：通道亮、岩壁暗）、玩家位置與朝向（箭頭）、寶箱（金色方塊，每一個都畫）、
## 菁英（橘點）、頭目與災主（紅色大點）、號角低鳴的圈與金色號角圖示（範圍外夾在邊緣）、未點燃的古代火盆（橘紅三角，範圍外夾在邊緣）、
## 地上的裝備與卡片（品質色的菱形）。地圖名與座標、＋／－ 與統計按鈕由 BattleHud
## 排在旁邊。小地圖不跟著鏡頭轉（維持北朝上）：另外畫出鏡頭照到的地面（旋轉後的梯形外框）與上緣的北方標記，
## 對照得出畫面朝哪個方向。縮放：平衡區段 minimap.spans 是各級顯示的世界寬度（單位），＋ 放大（看得較小範圍）。
## 座標 = 玩家位置 − 地圖範圍的左上角，取整數（所以永遠是正數，左上角是 (0, 0)）。
## 效能：每幀收集標記與重畫在 600 隻怪時太貴，所以改成每 refresh_interval 秒
## （平衡區段，0.05 = 每秒 20 次）更新一次；掃描怪物時用區域變數與預先算好的「種類 → 標記」表。
## 標記清單同時留給情境與測試檢查。

## 縮放改變（BattleHud 更新按鈕的可用狀態）。
signal zoom_changed

const MAP_SIZE: Vector2 = Vector2(260.0, 260.0)
const BACKGROUND: Color = Color(0.04, 0.04, 0.05, 0.92)
const GROUND: Color = Color(0.22, 0.23, 0.25, 0.95)
const OBSTACLE: Color = Color(0.5, 0.5, 0.54)
## 室內地圖（有格子版面）：岩壁佔大半，改成「通道亮、岩壁暗」，通道的走向才看得出來。
const INDOOR_GROUND: Color = Color(0.46, 0.43, 0.38, 0.95)
const INDOOR_OBSTACLE: Color = Color(0.1, 0.09, 0.08)
const BORDER: Color = Color(0.75, 0.65, 0.45)
const BOUNDS_LINE: Color = Color(1.0, 0.55, 0.2, 0.8)
const PLAYER_COLOR: Color = Color(0.45, 0.85, 1.0)
const CHEST_COLOR: Color = Color(1.0, 0.82, 0.2)
const ELITE_COLOR: Color = Color(1.0, 0.55, 0.15)
const BOSS_COLOR: Color = Color(1.0, 0.18, 0.2)
const BEACON_COLOR: Color = Color(1.0, 0.8, 0.4, 0.8)
## 古代火盆：可以點的是亮綠，鎖住或菁英還活著的轉暗。
const BRAZIER_COLOR: Color = Color(0.35, 0.95, 0.4)
const BRAZIER_DIM_COLOR: Color = Color(0.2, 0.42, 0.22)
const VIEW_COLOR: Color = Color(1.0, 1.0, 1.0, 0.55)
const NORTH_COLOR: Color = Color(0.95, 0.9, 0.75)
const NORTH_FONT_SIZE: int = 16
const PLAYER_ARROW: float = 11.0
const CHEST_MARK: float = 9.0
const ELITE_MARK: float = 4.0
const BOSS_MARK: float = 8.0
const DROP_MARK: float = 6.0
const BRAZIER_MARK: float = 7.0
const HORN_COLOR: Color = Color(1.0, 0.84, 0.25)
const HORN_MARK: float = 9.0
## 號角圖示的弧：從角口到角尖的角度範圍與取樣段數。
const HORN_ARC: Vector2 = Vector2(PI * 1.1, PI * 1.9)
const HORN_SEGMENTS: int = 8
## 金袋侏儒：金色錢袋（圓袋身＋束口），上下跳動（每秒 GNOME_BOUNCE_RATE 次、振幅 GNOME_BOUNCE 像素）。
const GNOME_COLOR: Color = Color(1.0, 0.78, 0.2)
const GNOME_MARK: float = 7.0
const GNOME_BOUNCE: float = 3.0
const GNOME_BOUNCE_RATE: float = 2.0
## 熔角銘文殘碑：金色直立長方形（碑形）。
const INSCRIPTION_COLOR: Color = Color(1.0, 0.8, 0.35)
const INSCRIPTION_MARK: Vector2 = Vector2(6.0, 11.0)
## 標記離邊緣的距離：範圍外的寶箱與頭目夾在邊緣上（看得出方向）。
const EDGE_INSET: float = 6.0
## 種類 → 標記（_type_marks 的值）。
const MARK_NONE: int = 0
const MARK_ELITE: int = 1
const MARK_BOSS: int = 2

## 各級顯示的世界寬度與目前的級數。
var spans: PackedFloat32Array = []
var zoom_index: int = 0
## 這一幀的中心（玩家位置）與各種標記的世界座標（情境與測試用）。
var center: Vector2 = Vector2.ZERO
var chest_points: PackedVector2Array = []
var elite_points: PackedVector2Array = []
var boss_points: PackedVector2Array = []
## 古代火盆（菁英還沒打完的）與是否轉暗（1 = 鎖住或已點燃）。
var brazier_points: PackedVector2Array = []
var brazier_dim: PackedByteArray = []
## 號角低鳴（在場上時一個）。
var horn_points: PackedVector2Array = []
## 金袋侏儒（在場上時一個；不畫成菁英點）。
var gnome_points: PackedVector2Array = []
## 還沒讀的熔角銘文殘碑（沒有時是空的）。
var inscription_points: PackedVector2Array = []
## 地上的裝備與卡片（位置與顏色）。
var drop_points: PackedVector2Array = []
var drop_colors: PackedColorArray = []
## 鏡頭照到的地面（世界座標，順序：左上、右上、右下、左下，可直接當多邊形畫）；沒有鏡頭時是空的。
var view_points: PackedVector2Array = []

var _battle: Battle
var _camera: FollowCamera
var _refresh_interval: float = 0.0
var _refresh_timer: float = 0.0
## 怪物種類索引 → MARK_*（種類表在戰鬥中不變，建一次）。
var _type_marks: PackedByteArray = []


func setup(battle: Battle, config: Dictionary) -> void:
	_battle = battle
	custom_minimum_size = MAP_SIZE
	size = MAP_SIZE
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var values: Variant = config.get("spans", [])
	if values is Array:
		for value: Variant in values as Array:
			spans.append(float(value))
	if spans.is_empty():
		spans.append(battle.map.bounds.size.x)
	zoom_index = clampi(int(config.get("default_zoom", 0)), 0, spans.size() - 1)
	_refresh_interval = float(config.get("refresh_interval", 0.0))
	for type_index: int in battle.enemies.type_rank.size():
		var rank: int = battle.enemies.type_rank[type_index]
		var mark: int = MARK_NONE
		if battle.enemies.type_ids[type_index].begins_with(GameData.EVENT_MONSTER_PREFIX):
			mark = MARK_NONE
		elif rank == EnemyManager.RANK_ELITE:
			mark = MARK_ELITE
		elif rank >= EnemyManager.RANK_MINIBOSS:
			mark = MARK_BOSS
		_type_marks.append(mark)


## 畫鏡頭照到的地面用（BattleHud.bind_camera 時設定；沒有時不畫）。
func set_camera(camera: FollowCamera) -> void:
	_camera = camera


## 目前顯示的世界寬度。
func span() -> float:
	return spans[zoom_index]


## 放大（看較小的範圍）；已經是最大倍率時不動。回傳是否改變。
func zoom_in() -> bool:
	return _set_zoom(zoom_index - 1)


## 縮小（看較大的範圍）。
func zoom_out() -> bool:
	return _set_zoom(zoom_index + 1)


func can_zoom_in() -> bool:
	return zoom_index > 0


func can_zoom_out() -> bool:
	return zoom_index < spans.size() - 1


## 世界座標 → 小地圖上的位置（以 map_size 的正方形、center 在正中央、寬 world_span 單位）。
static func world_to_map(
	point: Vector2, map_center: Vector2, world_span: float, map_size: Vector2
) -> Vector2:
	return map_size * 0.5 + (point - map_center) * (map_size.x / world_span)


## 顯示用的座標：位置 − 地圖範圍的左上角，取整數。
static func coordinates(point: Vector2, bounds: Rect2) -> Vector2i:
	var local: Vector2 = point - bounds.position
	return Vector2i(floori(local.x), floori(local.y))


func _process(delta: float) -> void:
	if _battle == null or not is_visible_in_tree():
		return
	_refresh_timer -= delta
	if _refresh_timer > 0.0:
		return
	_refresh_timer = _refresh_interval
	collect_markers()
	queue_redraw()


## 收集標記（由 _process 定時呼叫；測試可以直接呼叫）。
func collect_markers() -> void:
	center = _battle.motor.position
	view_points.clear()
	if _camera != null:
		var corners: PackedVector2Array = _camera.ground_corners()
		if corners.size() == 4:
			view_points.append_array([corners[0], corners[1], corners[3], corners[2]])
	chest_points.clear()
	if _battle.loot_enabled:
		chest_points.append_array(_battle.chests.positions)
	elite_points.clear()
	boss_points.clear()
	brazier_points.clear()
	brazier_dim.clear()
	inscription_points.clear()
	horn_points.clear()
	gnome_points.clear()
	if _battle.director != null:
		var events: EventDirector = _battle.director.events
		if events.defense_active:
			horn_points.append(events.defense_center)
		if events.gnomes.active():
			gnome_points.append(events.gnomes.position)
		if events.inscription_active:
			inscription_points.append(events.inscription_point)
		for k: int in events.brazier_points.size():
			if events.brazier_marked(k):
				brazier_points.append(events.brazier_points[k])
				brazier_dim.append(
					1 if events.brazier_lit[k] != 0 or events.braziers_locked() else 0
				)
	drop_points.clear()
	drop_colors.clear()
	var field: GearDropField = _battle.drop_field
	for k: int in field.count():
		drop_points.append(field.positions[k])
		drop_colors.append(LootText.color_of(field.drop_list[k]))
	var enemies: EnemyManager = _battle.enemies
	var marks: PackedByteArray = _type_marks
	var types: PackedInt32Array = enemies.types
	var positions: PackedVector2Array = enemies.positions
	# 局部濃霧藏住的菁英也不標（頭目照標）。
	var fog: FogPatches = _battle.map_hazards.fog if _battle.map_hazards != null else null
	var fogged: bool = fog != null and fog.hiding()
	for i: int in enemies.count:
		var mark: int = marks[types[i]]
		if mark == MARK_ELITE:
			if fogged and fog.conceals(positions[i]):
				continue
			elite_points.append(positions[i])
		elif mark == MARK_BOSS:
			boss_points.append(positions[i])


func _draw() -> void:
	if _battle == null:
		return
	var map: ArenaMap = _battle.map
	var scale_factor: float = MAP_SIZE.x / span()
	draw_rect(Rect2(Vector2.ZERO, MAP_SIZE), BACKGROUND)
	var bounds: Rect2 = Rect2(_to_map(map.bounds.position), map.bounds.size * scale_factor)
	var indoor: bool = map.tiles != null
	var obstacle: Color = INDOOR_OBSTACLE if indoor else OBSTACLE
	draw_rect(bounds, INDOOR_GROUND if indoor else GROUND)
	draw_rect(bounds, BOUNDS_LINE, false, 2.0)
	for rect: Rect2 in map.boxes:
		draw_rect(Rect2(_to_map(rect.position), rect.size * scale_factor), obstacle)
	for k: int in map.circle_centers.size():
		draw_circle(_to_map(map.circle_centers[k]), map.circle_radii[k] * scale_factor, obstacle)
	var events: EventDirector = _battle.director.events if _battle.director != null else null
	if events != null and events.defense_active:
		draw_arc(
			_to_map(events.defense_center),
			maxf(3.0, events.defense_radius * scale_factor),
			0.0,
			TAU,
			24,
			BEACON_COLOR,
			2.0
		)
	for point: Vector2 in elite_points:
		draw_circle(_to_map(point), ELITE_MARK, ELITE_COLOR)
	for point: Vector2 in chest_points:
		var at: Vector2 = _clamp_inside(_to_map(point))
		draw_rect(Rect2(at - Vector2.ONE * CHEST_MARK * 0.5, Vector2.ONE * CHEST_MARK), CHEST_COLOR)
	for k: int in drop_points.size():
		var drop_at: Vector2 = _clamp_inside(_to_map(drop_points[k]))
		var diamond: PackedVector2Array = [
			drop_at + Vector2(0.0, -DROP_MARK),
			drop_at + Vector2(DROP_MARK, 0.0),
			drop_at + Vector2(0.0, DROP_MARK),
			drop_at + Vector2(-DROP_MARK, 0.0),
		]
		draw_colored_polygon(diamond, drop_colors[k])
	for k: int in brazier_points.size():
		var at: Vector2 = _clamp_inside(_to_map(brazier_points[k]))
		var triangle: PackedVector2Array = [
			at + Vector2(0.0, -BRAZIER_MARK),
			at + Vector2(BRAZIER_MARK * 0.9, BRAZIER_MARK * 0.7),
			at + Vector2(-BRAZIER_MARK * 0.9, BRAZIER_MARK * 0.7),
		]
		draw_colored_polygon(triangle, BRAZIER_DIM_COLOR if brazier_dim[k] != 0 else BRAZIER_COLOR)
		triangle.append(triangle[0])
		draw_polyline(triangle, Color.BLACK, 1.5)
	for point: Vector2 in horn_points:
		var horn: PackedVector2Array = horn_icon(_clamp_inside(_to_map(point)), HORN_MARK)
		draw_colored_polygon(horn, HORN_COLOR)
		horn.append(horn[0])
		draw_polyline(horn, Color.BLACK, 1.5)
	for point: Vector2 in gnome_points:
		var bounce: float = (
			absf(sin(_battle.director.elapsed * PI * GNOME_BOUNCE_RATE)) * GNOME_BOUNCE
		)
		_draw_bag(_clamp_inside(_to_map(point)) - Vector2(0.0, bounce), GNOME_MARK)
	for point: Vector2 in inscription_points:
		var stele: Rect2 = Rect2(
			_clamp_inside(_to_map(point)) - INSCRIPTION_MARK * 0.5, INSCRIPTION_MARK
		)
		draw_rect(stele, INSCRIPTION_COLOR)
		draw_rect(stele, Color.BLACK, false, 1.5)
	for point: Vector2 in boss_points:
		draw_circle(_clamp_inside(_to_map(point)), BOSS_MARK, BOSS_COLOR)
	_draw_view()
	_draw_player()
	draw_rect(Rect2(Vector2.ZERO, MAP_SIZE), BORDER, false, 3.0)
	_draw_north()


## 錢袋：圓袋身、上面一個束口的小梯形。
func _draw_bag(at: Vector2, size: float) -> void:
	var body: Vector2 = at + Vector2(0.0, size * 0.25)
	draw_circle(body, size * 0.8, Color.BLACK)
	draw_circle(body, size * 0.8 - 1.5, GNOME_COLOR)
	var neck: PackedVector2Array = [
		at + Vector2(-size * 0.35, -size * 0.35),
		at + Vector2(size * 0.35, -size * 0.35),
		at + Vector2(size * 0.6, -size * 0.85),
		at + Vector2(-size * 0.6, -size * 0.85),
	]
	draw_colored_polygon(neck, GNOME_COLOR)
	neck.append(neck[0])
	draw_polyline(neck, Color.BLACK, 1.5)


func _draw_view() -> void:
	if view_points.size() != 4:
		return
	var outline: PackedVector2Array = []
	for point: Vector2 in view_points:
		outline.append(_to_map(point))
	outline.append(outline[0])
	draw_polyline(outline, VIEW_COLOR, 1.5)


## 上緣中央的「北」與小三角（北方 = −Z = 小地圖的上方）。
func _draw_north() -> void:
	var font: Font = get_theme_default_font()
	var text: String = tr("UI_MINIMAP_NORTH")
	var text_size: Vector2 = font.get_string_size(
		text, HORIZONTAL_ALIGNMENT_LEFT, -1, NORTH_FONT_SIZE
	)
	var top: float = EDGE_INSET
	var tip: Vector2 = Vector2(MAP_SIZE.x * 0.5, top - 2.0)
	draw_colored_polygon([tip, tip + Vector2(-5.0, 6.0), tip + Vector2(5.0, 6.0)], NORTH_COLOR)
	var at: Vector2 = Vector2(
		(MAP_SIZE.x - text_size.x) * 0.5, top + 6.0 + font.get_ascent(NORTH_FONT_SIZE)
	)
	draw_string_outline(
		font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, NORTH_FONT_SIZE, 3, Color.BLACK
	)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, NORTH_FONT_SIZE, NORTH_COLOR)


func _draw_player() -> void:
	var at: Vector2 = MAP_SIZE * 0.5
	var facing: Vector2 = _battle.motor.facing
	if facing.length_squared() < 1e-6:
		facing = Vector2.UP
	facing = facing.normalized()
	var side: Vector2 = Vector2(-facing.y, facing.x)
	var points: PackedVector2Array = [
		at + facing * PLAYER_ARROW,
		at - facing * PLAYER_ARROW * 0.6 + side * PLAYER_ARROW * 0.7,
		at - facing * PLAYER_ARROW * 0.3,
		at - facing * PLAYER_ARROW * 0.6 - side * PLAYER_ARROW * 0.7,
	]
	draw_colored_polygon(points, PLAYER_COLOR)
	points.append(points[0])
	draw_polyline(points, Color.BLACK, 1.5)


func _to_map(point: Vector2) -> Vector2:
	return world_to_map(point, center, span(), MAP_SIZE)


## 號角圖示（彎角：角口寬、往角尖收窄）的多邊形，中心在 at、大小 size。
static func horn_icon(at: Vector2, size: float) -> PackedVector2Array:
	var pivot: Vector2 = at + Vector2(0.0, size * 0.6)
	var outer: PackedVector2Array = []
	var inner: PackedVector2Array = []
	for k: int in HORN_SEGMENTS + 1:
		var t: float = float(k) / HORN_SEGMENTS
		var normal: Vector2 = Vector2.from_angle(lerpf(HORN_ARC.x, HORN_ARC.y, t))
		var half: float = lerpf(size * 0.45, size * 0.05, t)
		outer.append(pivot + normal * (size + half))
		inner.append(pivot + normal * (size - half))
	inner.reverse()
	outer.append_array(inner)
	return outer


func _clamp_inside(at: Vector2) -> Vector2:
	return at.clamp(Vector2.ONE * EDGE_INSET, MAP_SIZE - Vector2.ONE * EDGE_INSET)


func _set_zoom(index: int) -> bool:
	var clamped: int = clampi(index, 0, spans.size() - 1)
	if clamped == zoom_index:
		return false
	zoom_index = clamped
	zoom_changed.emit()
	queue_redraw()
	return true
