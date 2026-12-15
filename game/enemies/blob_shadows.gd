class_name BlobShadows
extends RefCounted
## 怪群的貼地圓影（EnemyVat.shadow_mode = blob 時）：一個 MultiMesh，每隻怪一片貼在地上的方片。

const SHADER: Shader = preload("res://game/enemies/enemy_blob_shadow.gdshader")
const STRIDE: int = 12
## 離地高度（公尺），避免和地面重疊閃爍。
const HEIGHT: float = 0.02

var _multimesh: MultiMesh
var _buffer: PackedFloat32Array = []
var _used: int = 0


func _init(parent: Node3D, bounds: AABB, capacity: int) -> void:
	var quad: PlaneMesh = PlaneMesh.new()
	quad.size = Vector2.ONE
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = SHADER
	quad.material = material
	_multimesh = MultiMesh.new()
	_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_multimesh.mesh = quad
	_multimesh.instance_count = capacity
	_multimesh.visible_instance_count = 0
	_multimesh.custom_aabb = bounds
	_buffer.resize(capacity * STRIDE)
	var instance: MultiMeshInstance3D = MultiMeshInstance3D.new()
	instance.name = "BlobShadows"
	instance.multimesh = _multimesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)


func begin() -> void:
	_used = 0


func add(at: Vector2, size: float) -> void:
	var base: int = _used * STRIDE
	_used += 1
	_buffer[base] = size
	_buffer[base + 3] = at.x
	_buffer[base + 5] = 1.0
	_buffer[base + 7] = HEIGHT
	_buffer[base + 10] = size
	_buffer[base + 11] = at.y


func commit() -> void:
	if _used > 0:
		_multimesh.buffer = _buffer
	_multimesh.visible_instance_count = _used
