class_name GhostCartView
extends Node3D
## 靈異礦車的灰盒顯示：每台一個發光的車身（顏色是地圖檔 hazards.ghost_carts.color）、一盞跟著車的光，
## 以及前方 warn_length 的預警光帶（貼地、半透明、會閃）。只有顯示，位置每幀照 GhostCarts 更新。

const BODY_SIZE: Vector3 = Vector3(1.3, 0.9, 1.6)
const BODY_HEIGHT: float = 0.6
const BODY_GLOW: float = 2.2
const BODY_ALPHA: float = 0.85
const LIGHT_ENERGY: float = 2.0
const LIGHT_RANGE: float = 6.0
const LIGHT_HEIGHT: float = 1.2
## 預警光帶：寬度、離地高度、透明度（閃動的最低與最高）、閃動的速度（每秒弧度）。
const WARN_WIDTH: float = 1.2
const WARN_HEIGHT: float = 0.06
const WARN_ALPHA_MIN: float = 0.18
const WARN_ALPHA_MAX: float = 0.45
const WARN_PULSE: float = 9.0
const DEFAULT_COLOR: String = "7fe0ff"

var carts: GhostCarts = null
var bodies: Array[MeshInstance3D] = []
var warnings: Array[MeshInstance3D] = []
var lights: Array[OmniLight3D] = []

var _warn_material: StandardMaterial3D
var _warn_color: Color
var _time: float = 0.0


func setup(ghost_carts: GhostCarts, color_hex: String) -> void:
	carts = ghost_carts
	var color: Color = Color(color_hex if not color_hex.is_empty() else DEFAULT_COLOR)
	var body_material: StandardMaterial3D = StandardMaterial3D.new()
	body_material.albedo_color = Color(color, BODY_ALPHA)
	body_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	body_material.emission_enabled = true
	body_material.emission = color
	body_material.emission_energy_multiplier = BODY_GLOW
	var body_mesh: BoxMesh = BoxMesh.new()
	body_mesh.size = BODY_SIZE
	body_mesh.material = body_material
	_warn_color = color
	_warn_material = StandardMaterial3D.new()
	_warn_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_warn_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_warn_material.albedo_color = Color(color, WARN_ALPHA_MAX)
	var warn_mesh: BoxMesh = BoxMesh.new()
	warn_mesh.size = Vector3(WARN_WIDTH, 0.02, maxf(0.01, carts.warn_length))
	warn_mesh.material = _warn_material
	for k: int in carts.count():
		var body: MeshInstance3D = MeshInstance3D.new()
		body.name = "Cart%d" % k
		body.mesh = body_mesh
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(body)
		bodies.append(body)
		var light: OmniLight3D = OmniLight3D.new()
		light.light_color = color
		light.light_energy = LIGHT_ENERGY
		light.omni_range = LIGHT_RANGE
		light.shadow_enabled = false
		add_child(light)
		lights.append(light)
		var warning: MeshInstance3D = MeshInstance3D.new()
		warning.name = "CartWarning%d" % k
		warning.mesh = warn_mesh
		warning.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(warning)
		warnings.append(warning)
	sync(0.0)


func sync(delta: float) -> void:
	if carts == null:
		return
	_time += delta
	var pulse: float = 0.5 + 0.5 * sin(_time * WARN_PULSE)
	_warn_material.albedo_color = Color(_warn_color, lerpf(WARN_ALPHA_MIN, WARN_ALPHA_MAX, pulse))
	for k: int in mini(carts.count(), bodies.size()):
		var at: Vector2 = carts.positions[k]
		var heading: Vector2 = carts.heading_vector(k)
		var forward: Vector3 = Vector3(heading.x, 0.0, heading.y)
		var basis: Basis = Basis.looking_at(forward, Vector3.UP)
		bodies[k].transform = Transform3D(basis, Vector3(at.x, BODY_HEIGHT, at.y))
		lights[k].position = Vector3(at.x, LIGHT_HEIGHT, at.y)
		var middle: Vector2 = at + heading * carts.warn_length * 0.5
		warnings[k].transform = Transform3D(basis, Vector3(middle.x, WARN_HEIGHT, middle.y))
