class_name ThreatView
extends Node3D
## 畫出對玩家的威脅：敵方投射物（一個 MultiMesh 的紅色小球）、頭目的預警範圍、
## 定點防守的烽火圈。預警範圍的外框是整個範圍（淡紅），裡面的填色隨預警進度長大（圓與扇形由中心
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
const CIRCLE_SEGMENTS: int = 40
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
	_defense_ring = _make_instance(_disc, _material(DEFENSE_COLOR))
	_defense_fill = _make_instance(_disc, _material(DEFENSE_FILL_COLOR))


func sync() -> void:
	_sync_shots()
	_sync_hazards()
	_sync_defense()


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
	if not active:
		return
	var center: Vector3 = Vector3(events.defense_center.x, AREA_HEIGHT, events.defense_center.y)
	_defense_ring.position = center
	_defense_fill.position = center + Vector3(0.0, FILL_HEIGHT - AREA_HEIGHT, 0.0)
	var radius: float = events.defense_radius
	var ratio: float = clampf(events.defense_held / maxf(events.defense_hold_time, 0.001), 0.0, 1.0)
	_defense_ring.scale = Vector3(radius, 1.0, radius)
	_defense_fill.scale = Vector3(radius * ratio, 1.0, radius * ratio)
	_defense_fill.visible = ratio > 0.0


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


static func _material(color: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_color = color
	return material
