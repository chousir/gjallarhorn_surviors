class_name PickupView
extends Node3D
## 把 PickupManager 的魂晶畫出來：每個顏色階級一個 MultiMesh（藍／綠／紅的發光菱形，
## 05-art-direction.md 灰盒色碼），不為每顆建立節點。
## 實例緩衝區格式同 EnemyView（每個實例 12 個 float 的 3×4 變換矩陣，逐列排列）。
## 菱形繞 Y 軸轉 45 度擺放，旋轉固定，每幀只改寫位移。

const STRIDE: int = 12
const OFFSET_X: int = 3
const OFFSET_Y: int = 7
const OFFSET_Z: int = 11
const HOVER_HEIGHT: float = 0.6
const SHARD_SIZE: float = 0.8
## 各階級的顏色：藍、綠、紅（經驗量由少到多）。
const TIER_COLORS: Array[Color] = [
	Color(0.3, 0.6, 1.0), Color(0.35, 0.95, 0.45), Color(1.0, 0.3, 0.3)
]
const EMISSION_ENERGY: float = 0.5

var _manager: PickupManager
## 各階級的顏色（預設魂晶的三色；碎銀、磁鐵各用一色，WP3.2）。
var _colors: Array[Color] = []
var _multimeshes: Array[MultiMesh] = []
var _buffers: Array[PackedFloat32Array] = []
var _cursors: PackedInt32Array = []


func setup(
	manager: PickupManager,
	bounds: Rect2,
	colors: Array[Color] = TIER_COLORS,
	size: float = SHARD_SIZE,
	hover: float = HOVER_HEIGHT
) -> void:
	_manager = manager
	_colors = colors
	var aabb: AABB = AABB(
		Vector3(bounds.position.x, 0.0, bounds.position.y),
		Vector3(bounds.size.x, hover * 2.0 + size, bounds.size.y)
	)
	# 繞 Y 軸 45 度、等比例縮放的旋轉矩陣（逐列）。
	var basis: Basis = Basis(Vector3.UP, PI * 0.25).scaled(Vector3.ONE * size)
	for tier: int in _colors.size():
		var mesh: SphereMesh = SphereMesh.new()
		# 4 條經線、2 層：上下兩個尖端的菱形（八面體）。
		mesh.radial_segments = 4
		mesh.rings = 1
		mesh.radius = 0.5
		mesh.height = 1.6
		var material: StandardMaterial3D = StandardMaterial3D.new()
		material.albedo_color = _colors[tier]
		material.emission_enabled = true
		material.emission = _colors[tier]
		material.emission_energy_multiplier = EMISSION_ENERGY
		mesh.material = material
		var multi: MultiMesh = MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = mesh
		multi.instance_count = manager.capacity
		multi.visible_instance_count = 0
		multi.custom_aabb = aabb
		var buffer: PackedFloat32Array = []
		buffer.resize(manager.capacity * STRIDE)
		for slot: int in manager.capacity:
			var base: int = slot * STRIDE
			for row: int in 3:
				for column: int in 3:
					buffer[base + row * 4 + column] = basis[column][row]
			buffer[base + OFFSET_Y] = hover
		var instance: MultiMeshInstance3D = MultiMeshInstance3D.new()
		instance.name = "Tier%d" % tier
		instance.multimesh = multi
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(instance)
		_multimeshes.append(multi)
		_buffers.append(buffer)
	_cursors.resize(_colors.size())


func sync() -> void:
	_cursors.fill(0)
	var positions: PackedVector2Array = _manager.positions
	var tiers: PackedInt32Array = _manager.tiers
	var last_tier: int = _colors.size() - 1
	for index: int in _manager.count:
		var tier: int = mini(tiers[index], last_tier)
		var buffer: PackedFloat32Array = _buffers[tier]
		var base: int = _cursors[tier] * STRIDE
		_cursors[tier] += 1
		var position: Vector2 = positions[index]
		buffer[base + OFFSET_X] = position.x
		buffer[base + OFFSET_Z] = position.y
	for tier: int in _multimeshes.size():
		if _cursors[tier] > 0:
			_multimeshes[tier].buffer = _buffers[tier]
		_multimeshes[tier].visible_instance_count = _cursors[tier]


## 某一階級目前畫出幾顆（情境用）。
func visible_count(tier: int) -> int:
	return _multimeshes[tier].visible_instance_count
