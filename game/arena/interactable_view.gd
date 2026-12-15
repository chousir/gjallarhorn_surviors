class_name InteractableView
extends Node3D
## 場地互動物件的灰盒（M-46）：每個物件一根柱子（顏色 greybox_color、粗細 body_radius；資源物是箱子）。
## 預備中（ARMED）柱子閃紅、脹大（地上的預告圈由 ThreatView 畫）；充能中（respawn）只剩半透明的底座，
## 地上一圈隨充能進度長大的環；消失、暫停時藏起來。小地圖不畫。只有顯示。

const PILLAR_HEIGHT: float = 1.1
const CRATE_SIZE: float = 0.9
const ARMED_COLOR: Color = Color(1.0, 0.2, 0.1)
const CHARGE_COLOR: Color = Color(0.6, 0.6, 0.6, 0.35)
const ARMED_SWELL: float = 0.25
const FLASH_RATE: float = 12.0
const GROUND_HEIGHT: float = 0.04
const BASE_HEIGHT: float = 0.12

var _props: MapInteractables
var _bodies: Array[MeshInstance3D] = []
var _materials: Array[StandardMaterial3D] = []
var _colors: Array[Color] = []
var _warnings: Array[MeshInstance3D] = []
## 上一次畫的狀態（−1 = 還沒畫、藏起來）：完好的物件不會動，畫過就跳過。
var _drawn: PackedInt32Array = []
var _clock: float = 0.0


func setup(props: MapInteractables) -> void:
	_props = props
	_grow()


## 補上新放的物件（資源物會補充）的節點。
func _grow() -> void:
	for k: int in range(_bodies.size(), _props.count()):
		var spec: Dictionary = _props.spec(k)
		var body: float = _props.body_radius(k)
		var color: Color = Color.from_string(str(spec.get("greybox_color", "888888")), Color.GRAY)
		var material: StandardMaterial3D = StandardMaterial3D.new()
		material.albedo_color = color
		var mesh: Mesh = null
		if str(spec.get("kind", "")) == MapInteractables.KIND_LOOT:
			var box: BoxMesh = BoxMesh.new()
			box.size = Vector3.ONE * CRATE_SIZE
			mesh = box
		else:
			var pillar: CylinderMesh = CylinderMesh.new()
			pillar.top_radius = body * 0.8
			pillar.bottom_radius = body
			pillar.height = PILLAR_HEIGHT
			mesh = pillar
		var instance: MeshInstance3D = MeshInstance3D.new()
		instance.name = "Prop%d" % k
		instance.mesh = mesh
		instance.material_override = material
		add_child(instance)
		_bodies.append(instance)
		_materials.append(material)
		_colors.append(color)
		_drawn.append(-1)
		_warnings.append(_disc(float(spec.get("radius", 0.0))))


func _disc(radius: float) -> MeshInstance3D:
	var disc: CylinderMesh = CylinderMesh.new()
	disc.top_radius = maxf(radius, 0.1)
	disc.bottom_radius = maxf(radius, 0.1)
	disc.height = 0.01
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = disc
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.visible = false
	add_child(instance)
	return instance


func sync(delta: float) -> void:
	_clock += delta
	if _bodies.size() < _props.count():
		_grow()
	for k: int in _bodies.size():
		_sync_one(k)


func _sync_one(k: int) -> void:
	var body: MeshInstance3D = _bodies[k]
	var warning: MeshInstance3D = _warnings[k]
	var state: int = _props.states[k]
	var point: Vector2 = _props.positions[k]
	var hidden: bool = _props.paused or state == MapInteractables.STATE_GONE
	var shown: int = -1 if hidden else state
	if shown == _drawn[k] and state != MapInteractables.STATE_ARMED and _clock > 0.0:
		if hidden or state == MapInteractables.STATE_IDLE:
			return
	_drawn[k] = shown
	body.visible = not hidden
	warning.visible = false
	if hidden:
		return
	var ground: Vector3 = Vector3(point.x, 0.0, point.y)
	var material: StandardMaterial3D = _materials[k]
	var height: float = (body.mesh as Mesh).get_aabb().size.y
	if state == MapInteractables.STATE_CHARGING:
		# 充能中：壓扁成半透明底座，地上的環照進度長大。
		var total: float = maxf(_props.type_respawn[_props.types[k]], 0.001)
		var progress: float = clampf(1.0 - _props.timers[k] / total, 0.0, 1.0)
		body.scale = Vector3(1.0, BASE_HEIGHT / height, 1.0)
		body.position = ground + Vector3(0.0, BASE_HEIGHT * 0.5, 0.0)
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.albedo_color = CHARGE_COLOR
		warning.visible = true
		warning.scale = Vector3(progress, 1.0, progress)
		warning.position = ground + Vector3(0.0, GROUND_HEIGHT, 0.0)
		(warning.material_override as StandardMaterial3D).albedo_color = CHARGE_COLOR
		return
	var swell: float = 1.0
	material.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	material.albedo_color = _colors[k]
	if state == MapInteractables.STATE_ARMED:
		var flash: float = 0.5 + 0.5 * sin(_clock * FLASH_RATE)
		material.albedo_color = _colors[k].lerp(ARMED_COLOR, flash)
		swell += ARMED_SWELL * flash
	body.scale = Vector3.ONE * swell
	body.position = ground + Vector3(0.0, height * 0.5 * swell, 0.0)
