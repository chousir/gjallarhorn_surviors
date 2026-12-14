class_name ThreatView
extends Node3D
## 畫出對玩家的威脅：敵方投射物（一個 MultiMesh 的紅色小球）、頭目的預警範圍、
## 事件的地面標示：號角低鳴的號角與圈（等待中圈會脈動，填色是走進圈的進度；進行中填色是守住的進度）、
## 守成的震波（往外擴散的環）、火山黑日的古代火盆（石盆、點燃圈與進度；點燃後是火焰與光），
## 以及熔角銘文殘碑（石碑、刻痕的微光、解讀圈與進度；讀完就收起）。預警範圍的外框是整個範圍（淡紅），裡面的填色隨預警進度長大（圓與扇形由中心
## 往外、長條由起點往前；環整片隨進度變濃），結算的那一刻變亮閃一下；傷害為 0 的預告（召喚位置、
## 彈幕蓄力）是紫色。結算後持續的毒池閃完以後維持填滿的顏色，直到消失。
## 範圍的節點放在一個物件池裡重複使用；一般怪也會放毒池與扇形，600 隻時同時可能上百個，
## 所以材質依顏色共用，這一幀和上一幀畫的一樣（持續中的毒池）就不重設節點。

const STRIDE: int = 12
const OFFSET_X: int = 3
const OFFSET_Y: int = 7
const OFFSET_Z: int = 11
const DIAGONAL_OFFSETS: PackedInt32Array = [0, 5, 10]
const SHOT_HEIGHT: float = 1.0
const SHOT_VISUAL_SCALE: float = 1.6
const SHOT_COLOR: Color = Color(1.0, 0.3, 0.15)
## 預警範圍離地的高度（外框、填色）。
const AREA_HEIGHT: float = 0.04
const FILL_HEIGHT: float = 0.05
const AREA_COLOR: Color = Color(1.0, 0.15, 0.1, 0.22)
const FILL_COLOR: Color = Color(1.0, 0.25, 0.1, 0.45)
const FLASH_COLOR: Color = Color(1.0, 0.6, 0.3, 0.75)
const MARK_COLOR: Color = Color(0.7, 0.4, 1.0, 0.3)
const DEFENSE_COLOR: Color = Color(1.0, 0.85, 0.3, 0.22)
const DEFENSE_FILL_COLOR: Color = Color(1.0, 0.85, 0.3, 0.45)
## 號角等待中：圈的透明度在這兩個值之間脈動（每秒 HORN_PULSE_RATE 次）。
const HORN_IDLE_ALPHA: Vector2 = Vector2(0.12, 0.4)
const HORN_PULSE_RATE: float = 1.2
## 號角的灰盒：立在圈心的金色錐體（底半徑、高度）。
const HORN_COLOR: Color = Color(0.85, 0.66, 0.25)
const HORN_SIZE: Vector2 = Vector2(0.35, 1.8)
## 震波：擴散到 shockwave_radius 要幾秒，起始的不透明度。
const SHOCKWAVE_TIME: float = 0.45
const SHOCKWAVE_COLOR: Color = Color(1.0, 0.92, 0.6, 0.7)
## 火盆的灰盒：石盆（上半徑、下半徑、高度）、點燃圈與進度、火焰與火光。
const BRAZIER_BOWL: Vector3 = Vector3(0.75, 0.45, 0.9)
const BRAZIER_STONE: Color = Color(0.22, 0.2, 0.19)
const BRAZIER_RING_COLOR: Color = Color(1.0, 0.45, 0.15, 0.25)
const BRAZIER_FILL_COLOR: Color = Color(1.0, 0.5, 0.15, 0.5)
const FLAME_COLOR: Color = Color(1.0, 0.55, 0.15)
const FLAME_SIZE: Vector2 = Vector2(0.5, 1.3)
const FLAME_LIGHT_ENERGY: float = 2.5
const FLAME_LIGHT_RANGE: float = 8.0
const CIRCLE_SEGMENTS: int = 40
## 熔角銘文殘碑：石碑（寬、高、厚）、石色、刻痕的光（自發光，礦坑暗處也看得到）、解讀圈與進度的顏色。
const STELE_SIZE: Vector3 = Vector3(0.9, 1.7, 0.35)
const STELE_STONE: Color = Color(0.2, 0.19, 0.22)
const RUNE_SIZE: Vector3 = Vector3(0.55, 1.1, 0.04)
const RUNE_COLOR: Color = Color(1.0, 0.78, 0.3)
const RUNE_GLOW_ENERGY: float = 1.2
const INSCRIPTION_RING_COLOR: Color = Color(1.0, 0.8, 0.35, 0.22)
const INSCRIPTION_FILL_COLOR: Color = Color(1.0, 0.8, 0.35, 0.5)
## 環的填色透明度隨進度變化：量化成這麼多階，材質才能依顏色共用。
const RING_ALPHA_STEPS: float = 32.0

var _battle: Battle
var _shots: MultiMeshInstance3D
var _shot_buffer: PackedFloat32Array = []
## 物件池：每個範圍一組（外框、填色）。
var _areas: Array[MeshInstance3D] = []
var _fills: Array[MeshInstance3D] = []
## 每組上一次畫的範圍、進度、是否閃光；三者與位置方向都沒變就跳過。
var _placed: Array[HazardField.Hazard] = []
var _placed_progress: PackedFloat32Array = []
var _placed_flash: PackedByteArray = []
var _placed_origin: PackedVector2Array = []
var _placed_direction: PackedVector2Array = []
## 依顏色共用的材質；狀態、屬性的染色（解析過的 color）。
var _materials: Dictionary[Color, StandardMaterial3D] = {}
var _status_tints: Dictionary[String, Color] = {}
var _element_tints: Dictionary[String, Color] = {}
var _disc: ArrayMesh
var _strip: ArrayMesh
## 扇形的網格依半角快取（同一招的半角固定）；環的網格依內外半徑的比例快取。
var _sectors: Dictionary[int, ArrayMesh] = {}
var _rings: Dictionary[int, ArrayMesh] = {}
var _defense_ring: MeshInstance3D
var _defense_fill: MeshInstance3D
var _defense_ring_material: StandardMaterial3D
var _horn: MeshInstance3D
var _shockwave: MeshInstance3D
var _shockwave_material: StandardMaterial3D
var _shockwave_time: float = -1.0
var _shockwave_radius: float = 0.0
var _seen_shockwaves: int = 0
var _clock: float = 0.0
## 火盆的物件池（每座一組：石盆、點燃圈、進度、火焰）。
var _bowls: Array[MeshInstance3D] = []
var _brazier_rings: Array[MeshInstance3D] = []
var _brazier_fills: Array[MeshInstance3D] = []
var _flames: Array[MeshInstance3D] = []
## 殘碑（每局最多一塊）：用到時才建。
var _stele: MeshInstance3D
var _inscription_ring: MeshInstance3D
var _inscription_fill: MeshInstance3D


func setup(battle: Battle, bounds: Rect2) -> void:
	_battle = battle
	_disc = _make_sector(PI)
	_strip = _make_strip()
	_shots = MultiMeshInstance3D.new()
	_shots.name = "HostileShots"
	add_child(_shots)
	var mesh: SphereMesh = SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 10
	mesh.rings = 5
	mesh.material = _material(SHOT_COLOR)
	var multi: MultiMesh = MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = battle.hostile.capacity
	multi.visible_instance_count = 0
	multi.custom_aabb = AABB(
		Vector3(bounds.position.x, 0.0, bounds.position.y),
		Vector3(bounds.size.x, SHOT_HEIGHT * 2.0, bounds.size.y)
	)
	_shots.multimesh = multi
	_shots.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shot_buffer.resize(battle.hostile.capacity * STRIDE)
	_defense_ring_material = _material(DEFENSE_COLOR)
	_defense_ring = _make_instance(_disc, _defense_ring_material)
	_defense_fill = _make_instance(_disc, _material(DEFENSE_FILL_COLOR))
	var horn_mesh: CylinderMesh = CylinderMesh.new()
	horn_mesh.top_radius = 0.0
	horn_mesh.bottom_radius = HORN_SIZE.x
	horn_mesh.height = HORN_SIZE.y
	_horn = _make_instance(horn_mesh, _prop_material(HORN_COLOR, 0.8))
	_shockwave_material = _material(SHOCKWAVE_COLOR)
	_shockwave = _make_instance(_make_ring(0.82), _shockwave_material)


func sync() -> void:
	_clock += get_process_delta_time()
	_sync_shots()
	_sync_hazards()
	_sync_defense()
	_sync_shockwave()
	_sync_braziers()
	_sync_inscription()


func _sync_shots() -> void:
	var hostile: HostileProjectiles = _battle.hostile
	for index: int in hostile.count:
		var base: int = index * STRIDE
		var size: float = hostile.radii[index] * 2.0 * SHOT_VISUAL_SCALE
		for offset: int in DIAGONAL_OFFSETS:
			_shot_buffer[base + offset] = size
		var position: Vector2 = hostile.positions[index]
		_shot_buffer[base + OFFSET_X] = position.x
		_shot_buffer[base + OFFSET_Y] = SHOT_HEIGHT
		_shot_buffer[base + OFFSET_Z] = position.y
	if hostile.count > 0:
		_shots.multimesh.buffer = _shot_buffer
	_shots.multimesh.visible_instance_count = hostile.count


func _sync_hazards() -> void:
	var hazards: Array[HazardField.Hazard] = _battle.hazards.hazards
	while _areas.size() < hazards.size():
		_areas.append(_make_instance(_disc, _shared(AREA_COLOR)))
		_fills.append(_make_instance(_disc, _shared(FILL_COLOR)))
		_placed.append(null)
		_placed_progress.append(-1.0)
		_placed_flash.append(0)
		_placed_origin.append(Vector2.ZERO)
		_placed_direction.append(Vector2.ZERO)
	for k: int in _areas.size():
		if k >= hazards.size():
			if _placed[k] != null:
				_placed[k] = null
				_areas[k].visible = false
				_fills[k].visible = false
			continue
		var hazard: HazardField.Hazard = hazards[k]
		var progress: float = hazard.progress()
		var flashing: bool = hazard.resolved and hazard.elapsed < hazard.windup + HazardField.LINGER
		if (
			_placed[k] == hazard
			and _placed_progress[k] == progress
			and (_placed_flash[k] != 0) == flashing
			and _placed_origin[k] == hazard.origin
			and _placed_direction[k] == hazard.direction
		):
			continue
		_placed[k] = hazard
		_placed_progress[k] = progress
		_placed_flash[k] = 1 if flashing else 0
		_placed_origin[k] = hazard.origin
		_placed_direction[k] = hazard.direction
		_areas[k].visible = true
		_place(k, hazard, progress, flashing)


## 第 k 組節點畫成 hazard：外框是整個範圍，填色依進度長大。
func _place(k: int, hazard: HazardField.Hazard, progress: float, flashing: bool) -> void:
	var area: MeshInstance3D = _areas[k]
	var fill: MeshInstance3D = _fills[k]
	var yaw: float = -atan2(hazard.direction.y, hazard.direction.x)
	var mark: bool = hazard.damage <= 0.0 and hazard.tick_damage <= 0.0 and hazard.percent <= 0.0
	# 有命中狀態的招用狀態的顏色（hit_statuses 的 color），否則用屬性的顏色（elements 的 color）；
	# 透明度照預設的外框與填色。
	var area_color: Color = AREA_COLOR
	var fill_color: Color = FILL_COLOR
	var tint: Color = _tint(hazard.status, hazard.element)
	if tint.a > 0.0:
		area_color = Color(tint, AREA_COLOR.a)
		fill_color = Color(tint, FILL_COLOR.a)
	if hazard.shape == HazardField.SHAPE_RING and not hazard.resolved:
		fill_color.a *= roundf(progress * RING_ALPHA_STEPS) / RING_ALPHA_STEPS
	_assign(area, MARK_COLOR if mark else area_color)
	_assign(fill, FLASH_COLOR if flashing else (MARK_COLOR if mark else fill_color))
	area.position = Vector3(hazard.origin.x, AREA_HEIGHT, hazard.origin.y)
	fill.position = Vector3(hazard.origin.x, FILL_HEIGHT, hazard.origin.y)
	area.rotation.y = yaw
	fill.rotation.y = yaw
	match hazard.shape:
		HazardField.SHAPE_CIRCLE:
			area.mesh = _disc
			fill.mesh = _disc
			area.scale = Vector3(hazard.size.x, 1.0, hazard.size.x)
			fill.scale = area.scale * Vector3(progress, 1.0, progress)
		HazardField.SHAPE_CONE:
			var sector: ArrayMesh = _sector(hazard.size.y)
			area.mesh = sector
			fill.mesh = sector
			area.scale = Vector3(hazard.size.x, 1.0, hazard.size.x)
			fill.scale = area.scale * Vector3(progress, 1.0, progress)
		HazardField.SHAPE_LINE:
			area.mesh = _strip
			fill.mesh = _strip
			area.scale = Vector3(hazard.size.x, 1.0, hazard.size.y)
			fill.scale = Vector3(hazard.size.x * progress, 1.0, hazard.size.y)
		HazardField.SHAPE_RING:
			var ring: ArrayMesh = _ring(hazard.size.y / maxf(hazard.size.x, 0.001))
			area.mesh = ring
			fill.mesh = ring
			area.scale = Vector3(hazard.size.x, 1.0, hazard.size.x)
			fill.scale = area.scale
	fill.visible = progress > 0.0


func _sync_defense() -> void:
	var events: EventDirector = _battle.director.events if _battle.director != null else null
	var active: bool = events != null and events.defense_active
	_defense_ring.visible = active
	_defense_fill.visible = active
	_horn.visible = active
	if not active:
		return
	var center: Vector3 = Vector3(events.defense_center.x, AREA_HEIGHT, events.defense_center.y)
	_defense_ring.position = center
	_defense_fill.position = center + Vector3(0.0, FILL_HEIGHT - AREA_HEIGHT, 0.0)
	_horn.position = center + Vector3(0.0, HORN_SIZE.y * 0.5, 0.0)
	var radius: float = events.defense_radius
	var ratio: float = 0.0
	var ring: Color = DEFENSE_COLOR
	if events.defense_started:
		ratio = events.defense_held / maxf(events.defense_hold_time, 0.001)
	else:
		ratio = events.defense_arming / maxf(events.defense_start_time, 0.001)
		var pulse: float = 0.5 + 0.5 * sin(_clock * TAU * HORN_PULSE_RATE)
		ring.a = lerpf(HORN_IDLE_ALPHA.x, HORN_IDLE_ALPHA.y, pulse)
	_defense_ring_material.albedo_color = ring
	ratio = clampf(ratio, 0.0, 1.0)
	_defense_ring.scale = Vector3(radius, 1.0, radius)
	_defense_fill.scale = Vector3(radius * ratio, 1.0, radius * ratio)
	_defense_fill.visible = ratio > 0.0


## 守成的那一步起，震波從號角往外擴散到 shockwave_radius 並淡出。
func _sync_shockwave() -> void:
	var events: EventDirector = _battle.director.events if _battle.director != null else null
	if events != null and events.shockwaves != _seen_shockwaves:
		_seen_shockwaves = events.shockwaves
		_shockwave_time = 0.0
		_shockwave_radius = float(
			GameData.get_balance_section("events").get("defense", {}).get("shockwave_radius", 0.0)
		)
		_shockwave.position = Vector3(
			events.last_shockwave_at.x, FILL_HEIGHT, events.last_shockwave_at.y
		)
	if _shockwave_time < 0.0:
		_shockwave.visible = false
		return
	var ratio: float = clampf(_shockwave_time / SHOCKWAVE_TIME, 0.0, 1.0)
	var radius: float = maxf(_shockwave_radius * ratio, 0.01)
	_shockwave.scale = Vector3(radius, 1.0, radius)
	var color: Color = SHOCKWAVE_COLOR
	color.a *= 1.0 - ratio
	_shockwave_material.albedo_color = color
	_shockwave.visible = true
	_shockwave_time += get_process_delta_time()
	if ratio >= 1.0:
		_shockwave_time = -1.0


func _sync_braziers() -> void:
	var events: EventDirector = _battle.director.events if _battle.director != null else null
	var count: int = events.brazier_points.size() if events != null else 0
	while _bowls.size() < count:
		_add_brazier()
	if count == 0 and _bowls.is_empty():
		return
	var config: Dictionary = events.brazier_config() if events != null else {}
	var radius: float = float(config.get("light_radius", 0.0))
	var needed: float = maxf(float(config.get("light_time", 0.0)), 0.001)
	for k: int in _bowls.size():
		var shown: bool = k < count
		_bowls[k].visible = shown
		if not shown:
			_brazier_rings[k].visible = false
			_brazier_fills[k].visible = false
			_flames[k].visible = false
			continue
		var point: Vector2 = events.brazier_points[k]
		var lit: bool = events.brazier_lit[k] != 0
		_bowls[k].position = Vector3(point.x, BRAZIER_BOWL.z * 0.5, point.y)
		_flames[k].position = Vector3(point.x, BRAZIER_BOWL.z + FLAME_SIZE.y * 0.5, point.y)
		_flames[k].visible = lit
		# 鎖住時點不了，點燃圈不畫。
		_brazier_rings[k].visible = not lit and not events.braziers_locked()
		var ratio: float = clampf(events.brazier_progress[k] / needed, 0.0, 1.0)
		_brazier_fills[k].visible = _brazier_rings[k].visible and ratio > 0.0
		if lit:
			continue
		_brazier_rings[k].position = Vector3(point.x, AREA_HEIGHT, point.y)
		_brazier_rings[k].scale = Vector3(radius, 1.0, radius)
		_brazier_fills[k].position = Vector3(point.x, FILL_HEIGHT, point.y)
		_brazier_fills[k].scale = Vector3(radius * ratio, 1.0, radius * ratio)


func _sync_inscription() -> void:
	var events: EventDirector = _battle.director.events if _battle.director != null else null
	var shown: bool = events != null and events.inscription_active
	if not shown:
		if _stele != null:
			_stele.visible = false
			_inscription_ring.visible = false
			_inscription_fill.visible = false
		return
	if _stele == null:
		_build_stele()
	var config: Dictionary = events.inscription_config()
	var radius: float = float(config.get("radius", 0.0))
	var ratio: float = clampf(
		events.inscription_progress / maxf(float(config.get("read_time", 0.0)), 0.001), 0.0, 1.0
	)
	var point: Vector2 = events.inscription_point
	_stele.visible = true
	_stele.position = Vector3(point.x, STELE_SIZE.y * 0.5, point.y)
	_inscription_ring.visible = true
	_inscription_ring.position = Vector3(point.x, AREA_HEIGHT, point.y)
	_inscription_ring.scale = Vector3(radius, 1.0, radius)
	_inscription_fill.visible = ratio > 0.0
	_inscription_fill.position = Vector3(point.x, FILL_HEIGHT, point.y)
	_inscription_fill.scale = Vector3(radius * ratio, 1.0, radius * ratio)


## 石碑面向鏡頭預設的方向（+Z），正面嵌一片發光的刻痕。
func _build_stele() -> void:
	var stone: BoxMesh = BoxMesh.new()
	stone.size = STELE_SIZE
	_stele = _make_instance(stone, _prop_material(STELE_STONE, 0.0))
	_stele.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var rune_mesh: BoxMesh = BoxMesh.new()
	rune_mesh.size = RUNE_SIZE
	var rune_material: StandardMaterial3D = _prop_material(RUNE_COLOR, 0.6)
	rune_material.emission_enabled = true
	rune_material.emission = RUNE_COLOR
	rune_material.emission_energy_multiplier = RUNE_GLOW_ENERGY
	var rune: MeshInstance3D = MeshInstance3D.new()
	rune.mesh = rune_mesh
	rune.material_override = rune_material
	rune.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rune.position = Vector3(0.0, 0.05, (STELE_SIZE.z + RUNE_SIZE.z) * 0.5)
	_stele.add_child(rune)
	_inscription_ring = _make_instance(_disc, _shared(INSCRIPTION_RING_COLOR))
	_inscription_fill = _make_instance(_disc, _shared(INSCRIPTION_FILL_COLOR))


func _add_brazier() -> void:
	var bowl_mesh: CylinderMesh = CylinderMesh.new()
	bowl_mesh.top_radius = BRAZIER_BOWL.x
	bowl_mesh.bottom_radius = BRAZIER_BOWL.y
	bowl_mesh.height = BRAZIER_BOWL.z
	var bowl: MeshInstance3D = _make_instance(bowl_mesh, _prop_material(BRAZIER_STONE, 0.0))
	bowl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_bowls.append(bowl)
	_brazier_rings.append(_make_instance(_disc, _shared(BRAZIER_RING_COLOR)))
	_brazier_fills.append(_make_instance(_disc, _shared(BRAZIER_FILL_COLOR)))
	var flame_mesh: CylinderMesh = CylinderMesh.new()
	flame_mesh.top_radius = 0.0
	flame_mesh.bottom_radius = FLAME_SIZE.x
	flame_mesh.height = FLAME_SIZE.y
	var flame_material: StandardMaterial3D = _material(FLAME_COLOR)
	flame_material.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	var flame: MeshInstance3D = _make_instance(flame_mesh, flame_material)
	var light: OmniLight3D = OmniLight3D.new()
	light.light_color = FLAME_COLOR
	light.light_energy = FLAME_LIGHT_ENERGY
	light.omni_range = FLAME_LIGHT_RANGE
	light.position = Vector3(0.0, FLAME_SIZE.y * 0.5, 0.0)
	flame.add_child(light)
	_flames.append(flame)


## 狀態的顏色優先（hit_statuses 的 color），否則屬性的顏色；都沒有時透明度 0（用預設色）。
func _tint(status: String, element: String) -> Color:
	if not _status_tints.has(status):
		_status_tints[status] = _parse_tint(_battle.status_table.get(status, {}))
	var tint: Color = _status_tints[status]
	if tint.a > 0.0:
		return tint
	if not _element_tints.has(element):
		_element_tints[element] = _parse_tint(_battle.element_table.get(element, {}))
	return _element_tints[element]


static func _parse_tint(entry: Dictionary) -> Color:
	return Color.html(str(entry["color"])) if entry.has("color") else Color(0.0, 0.0, 0.0, 0.0)


func _assign(instance: MeshInstance3D, color: Color) -> void:
	var material: StandardMaterial3D = _shared(color)
	if instance.material_override != material:
		instance.material_override = material


func _shared(color: Color) -> StandardMaterial3D:
	if not _materials.has(color):
		_materials[color] = _material(color)
	return _materials[color]


func _sector(half_angle: float) -> ArrayMesh:
	var key: int = roundi(rad_to_deg(half_angle) * 10.0)
	if not _sectors.has(key):
		_sectors[key] = _make_sector(half_angle)
	return _sectors[key]


func _ring(inner_ratio: float) -> ArrayMesh:
	var key: int = roundi(inner_ratio * 1000.0)
	if not _rings.has(key):
		_rings[key] = _make_ring(inner_ratio)
	return _rings[key]


## 外半徑 1、內半徑 inner_ratio 的環。
static func _make_ring(inner_ratio: float) -> ArrayMesh:
	var vertices: PackedVector3Array = []
	for segment: int in CIRCLE_SEGMENTS:
		var from: float = TAU * segment / CIRCLE_SEGMENTS
		var to: float = TAU * (segment + 1) / CIRCLE_SEGMENTS
		var outer_from: Vector3 = Vector3(cos(from), 0.0, sin(from))
		var outer_to: Vector3 = Vector3(cos(to), 0.0, sin(to))
		vertices.append(outer_from * inner_ratio)
		vertices.append(outer_to)
		vertices.append(outer_from)
		vertices.append(outer_from * inner_ratio)
		vertices.append(outer_to * inner_ratio)
		vertices.append(outer_to)
	return _mesh_from(vertices)


## 半徑 1、朝 +X、半角 half_angle 的扇形（half_angle = PI 時是整個圓）。
static func _make_sector(half_angle: float) -> ArrayMesh:
	var vertices: PackedVector3Array = []
	var segments: int = maxi(4, ceili(CIRCLE_SEGMENTS * half_angle / PI))
	for segment: int in segments:
		var from: float = lerpf(-half_angle, half_angle, float(segment) / segments)
		var to: float = lerpf(-half_angle, half_angle, float(segment + 1) / segments)
		vertices.append(Vector3.ZERO)
		vertices.append(Vector3(cos(to), 0.0, sin(to)))
		vertices.append(Vector3(cos(from), 0.0, sin(from)))
	return _mesh_from(vertices)


## 從原點朝 +X 長 1、半寬 1 的長條。
static func _make_strip() -> ArrayMesh:
	var vertices: PackedVector3Array = [
		Vector3(0.0, 0.0, -1.0),
		Vector3(1.0, 0.0, -1.0),
		Vector3(1.0, 0.0, 1.0),
		Vector3(0.0, 0.0, -1.0),
		Vector3(1.0, 0.0, 1.0),
		Vector3(0.0, 0.0, 1.0),
	]
	return _mesh_from(vertices)


static func _mesh_from(vertices: PackedVector3Array) -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _make_instance(mesh: Mesh, material: Material) -> MeshInstance3D:
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.visible = false
	add_child(instance)
	return instance


## 有光照的道具材質（號角、石盆）：會隨天色變暗。
static func _prop_material(color: Color, metallic: float) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = 0.6
	return material


static func _material(color: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_color = color
	return material
