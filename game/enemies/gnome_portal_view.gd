class_name GnomePortalView
extends Node3D
## 金袋侏儒的傳送門灰盒（M-47.3）：GreedGnomes.gate_point 有值時，在那裡立一個會轉的金紫色光環
## （剛跳出來的 1 秒、逃生時開的門），地上一圈淡光。只有顯示。

const RING_RADIUS: float = 1.1
const RING_THICKNESS: float = 0.14
const RING_HEIGHT: float = 1.25
const RING_COLOR: Color = Color(0.75, 0.45, 1.0)
const CORE_COLOR: Color = Color(1.0, 0.8, 0.3, 0.35)
const GLOW_ENERGY: float = 2.0
const SPIN_RATE: float = 1.5
const GROUND_HEIGHT: float = 0.03

var ring: MeshInstance3D
var _core: MeshInstance3D
var _gnomes: GreedGnomes
var _spin: float = 0.0


func setup(gnomes: GreedGnomes) -> void:
	_gnomes = gnomes
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = RING_RADIUS - RING_THICKNESS
	torus.outer_radius = RING_RADIUS
	var glow: StandardMaterial3D = StandardMaterial3D.new()
	glow.albedo_color = RING_COLOR
	glow.emission_enabled = true
	glow.emission = RING_COLOR
	glow.emission_energy_multiplier = GLOW_ENERGY
	ring = MeshInstance3D.new()
	ring.name = "Ring"
	ring.mesh = torus
	ring.material_override = glow
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	var disc: CylinderMesh = CylinderMesh.new()
	disc.top_radius = RING_RADIUS * 1.4
	disc.bottom_radius = RING_RADIUS * 1.4
	disc.height = 0.01
	var floor_material: StandardMaterial3D = StandardMaterial3D.new()
	floor_material.albedo_color = CORE_COLOR
	floor_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	floor_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_core = MeshInstance3D.new()
	_core.name = "Floor"
	_core.mesh = disc
	_core.material_override = floor_material
	_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_core)
	visible = false


func sync(delta: float, now: float) -> void:
	var point: Vector2 = _gnomes.gate_point
	visible = point.is_finite() and now < _gnomes.gate_until
	if not visible:
		return
	_spin = fposmod(_spin + delta * SPIN_RATE * TAU, TAU)
	position = Vector3(point.x, 0.0, point.y)
	ring.position = Vector3(0.0, RING_HEIGHT, 0.0)
	# 直立的環（環面朝水平方向），繞垂直軸轉。
	ring.rotation = Vector3(PI * 0.5, _spin, 0.0)
	_core.position = Vector3(0.0, GROUND_HEIGHT, 0.0)
