class_name SkillView
extends Node3D
## 技能的灰盒顯示：詠唱預警（金色圓，S1.4-08）、一次性特效（光束、圓）、持續區域、環繞物。
## 數量都很少，用固定數量的節點（物件池），執行中不建立也不刪除節點。正式特效在階段 8。

## 詠唱預警的顏色：己方金色（04-architecture.md 第 7 節）。
const WARNING_COLOR: Color = Color(1.0, 0.8, 0.25)
const WARNING_ALPHA_MIN: float = 0.15
const WARNING_ALPHA_MAX: float = 0.5
const EFFECT_ALPHA: float = 0.7
const ZONE_ALPHA: float = 0.32
const ORB_COLOR: Color = Color(1.0, 0.55, 0.2)
const GROUND_HEIGHT: float = 0.04
const BEAM_HEIGHT: float = 1.0
const BEAM_WIDTH: float = 0.12
const ORB_HEIGHT: float = 0.9
const WARNING_POOL: int = 8
const ZONE_POOL: int = 12
const ORB_POOL: int = 24

var _battle: Battle
var _warnings: Array[MeshInstance3D] = []
var _effects: Array[MeshInstance3D] = []
var _effect_serials: PackedInt32Array = []
var _zones: Array[MeshInstance3D] = []
var _orbs: Array[MeshInstance3D] = []
var _disc: CylinderMesh
var _beam: BoxMesh
var _orb: SphereMesh


func setup(battle: Battle) -> void:
	_battle = battle
	_disc = CylinderMesh.new()
	_disc.top_radius = 1.0
	_disc.bottom_radius = 1.0
	_disc.height = 0.02
	_disc.radial_segments = 48
	_beam = BoxMesh.new()
	_beam.size = Vector3(BEAM_WIDTH, BEAM_WIDTH, 1.0)
	_orb = SphereMesh.new()
	_orb.radius = 1.0
	_orb.height = 2.0
	for k: int in WARNING_POOL:
		_warnings.append(_make(_disc, WARNING_COLOR))
	for k: int in SkillEffects.CAPACITY:
		_effects.append(_make(_disc, Color.WHITE))
	_effect_serials.resize(SkillEffects.CAPACITY)
	_effect_serials.fill(-1)
	for k: int in ZONE_POOL:
		_zones.append(_make(_disc, Color.WHITE))
	for k: int in ORB_POOL:
		_orbs.append(_make(_orb, ORB_COLOR, false))


func sync() -> void:
	_sync_warnings()
	_sync_effects()
	_sync_zones()
	_sync_orbs()


## 情境用：目前看得到幾個預警、特效、區域、環繞物。
func visible_counts() -> Dictionary[String, int]:
	return {
		"warnings": _count_visible(_warnings),
		"effects": _count_visible(_effects),
		"zones": _count_visible(_zones),
		"orbs": _count_visible(_orbs),
	}


func _sync_warnings() -> void:
	var warnings: Array[Array] = _battle.skills.warnings(_battle)
	for k: int in WARNING_POOL:
		var node: MeshInstance3D = _warnings[k]
		node.visible = k < warnings.size()
		if not node.visible:
			continue
		var center: Vector2 = warnings[k][0]
		var radius: float = warnings[k][1]
		var progress: float = warnings[k][2]
		node.position = Vector3(center.x, GROUND_HEIGHT, center.y)
		node.scale = Vector3(radius, 1.0, radius)
		_set_alpha(node, lerpf(WARNING_ALPHA_MIN, WARNING_ALPHA_MAX, progress))


func _sync_effects() -> void:
	var effects: SkillEffects = _battle.effects
	for slot: int in SkillEffects.CAPACITY:
		var node: MeshInstance3D = _effects[slot]
		node.visible = effects.is_active(slot)
		if not node.visible:
			continue
		if _effect_serials[slot] != effects.serials[slot]:
			_effect_serials[slot] = effects.serials[slot]
			_place_effect(node, effects, slot)
		_set_alpha(node, EFFECT_ALPHA * (1.0 - effects.ages[slot] / SkillEffects.LIFETIME))


func _place_effect(node: MeshInstance3D, effects: SkillEffects, slot: int) -> void:
	var start: Vector2 = effects.starts[slot]
	var end: Vector2 = effects.ends[slot]
	var material: StandardMaterial3D = node.material_override as StandardMaterial3D
	material.albedo_color = effects.colors[slot]
	node.rotation = Vector3.ZERO
	if effects.kinds[slot] == SkillEffects.KIND_LINE:
		node.mesh = _beam
		var middle: Vector2 = (start + end) * 0.5
		var length: float = start.distance_to(end)
		node.position = Vector3(middle.x, BEAM_HEIGHT, middle.y)
		node.scale = Vector3(1.0, 1.0, maxf(length, 0.01))
		node.rotation.y = atan2(end.x - start.x, end.y - start.y)
	else:
		node.mesh = _disc
		node.position = Vector3(start.x, GROUND_HEIGHT * 2.0, start.y)
		node.scale = Vector3(end.x, 1.0, end.x)


func _sync_zones() -> void:
	var zones: ZoneManager = _battle.zones
	for k: int in ZONE_POOL:
		var node: MeshInstance3D = _zones[k]
		node.visible = k < zones.count()
		if not node.visible:
			continue
		var center: Vector2 = zones.centers[k]
		node.position = Vector3(center.x, GROUND_HEIGHT * 1.5, center.y)
		node.scale = Vector3(zones.radii[k], 1.0, zones.radii[k])
		var material: StandardMaterial3D = node.material_override as StandardMaterial3D
		material.albedo_color = SkillBehavior.effect_color(zones.owners[k])
		_set_alpha(node, ZONE_ALPHA * clampf(zones.remaining[k] / 0.5, 0.0, 1.0))


func _sync_orbs() -> void:
	var orbits: OrbitManager = _battle.orbits
	for k: int in ORB_POOL:
		var node: MeshInstance3D = _orbs[k]
		node.visible = k < orbits.positions.size()
		if not node.visible:
			continue
		var position: Vector2 = orbits.positions[k]
		node.position = Vector3(position.x, ORB_HEIGHT, position.y)
		node.scale = Vector3.ONE * orbits.orb_radii[k]


func _make(mesh: Mesh, color: Color, transparent: bool = true) -> MeshInstance3D:
	var node: MeshInstance3D = MeshInstance3D.new()
	node.mesh = mesh
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	if transparent:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visible = false
	add_child(node)
	return node


static func _set_alpha(node: MeshInstance3D, alpha: float) -> void:
	var material: StandardMaterial3D = node.material_override as StandardMaterial3D
	material.albedo_color.a = alpha


static func _count_visible(nodes: Array[MeshInstance3D]) -> int:
	var shown: int = 0
	for node: MeshInstance3D in nodes:
		if node.visible:
			shown += 1
	return shown
