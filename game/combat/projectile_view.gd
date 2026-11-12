class_name ProjectileView
extends MultiMeshInstance3D
## 把 ProjectileManager 的投射物畫出來：一個 MultiMesh 的發光小球，不為每顆建立節點。
## 實例緩衝區格式同 EnemyView（每個實例 12 個 float 的 3×4 變換矩陣，逐列排列，位移在第 3、7、11 個）。
## 每顆的縮放 = 該投射物的直徑 × VISUAL_SCALE（網格是直徑 1 的球）；畫得比判定大一點才看得清楚。

const STRIDE: int = 12
const OFFSET_X: int = 3
const OFFSET_Y: int = 7
const OFFSET_Z: int = 11
const DIAGONAL_OFFSETS: PackedInt32Array = [0, 5, 10]
## 投射物離地的高度（約在角色胸口）。
const FLIGHT_HEIGHT: float = 1.0
const COLOR: Color = Color(0.85, 0.6, 1.0)
const VISUAL_SCALE: float = 1.8

var _manager: ProjectileManager
var _buffer: PackedFloat32Array = []


func setup(manager: ProjectileManager, bounds: Rect2) -> void:
	_manager = manager
	var mesh: SphereMesh = SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 12
	mesh.rings = 6
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = COLOR
	mesh.material = material
	var multi: MultiMesh = MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = manager.capacity
	multi.visible_instance_count = 0
	multi.custom_aabb = AABB(
		Vector3(bounds.position.x, 0.0, bounds.position.y),
		Vector3(bounds.size.x, FLIGHT_HEIGHT * 2.0, bounds.size.y)
	)
	multimesh = multi
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_buffer.resize(manager.capacity * STRIDE)


func sync() -> void:
	var count: int = _manager.count
	var positions: PackedVector2Array = _manager.positions
	var radii: PackedFloat32Array = _manager.radii
	for index: int in count:
		var base: int = index * STRIDE
		var size: float = radii[index] * 2.0 * VISUAL_SCALE
		for offset: int in DIAGONAL_OFFSETS:
			_buffer[base + offset] = size
		var position: Vector2 = positions[index]
		_buffer[base + OFFSET_X] = position.x
		_buffer[base + OFFSET_Y] = FLIGHT_HEIGHT
		_buffer[base + OFFSET_Z] = position.y
	if count > 0:
		multimesh.buffer = _buffer
	multimesh.visible_instance_count = count
