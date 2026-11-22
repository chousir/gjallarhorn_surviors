class_name PetView
extends Node3D
## 出戰寵物的灰盒（WP6.2）：每隻不同的形狀與顏色（pets.json 的 shape、color；進化後 evolved_color、
## 放大 evolved_scale），跟著 PetCompanion.position 移動，上下輕輕浮動；做動作時閃一下。

const HEIGHT: float = 0.35
const SIZE: float = 0.6
const BOB_HEIGHT: float = 0.08
const BOB_SPEED: float = 5.0
const FLASH_TIME: float = 0.15
const FLASH_ENERGY: float = 2.5

var body: MeshInstance3D
var _pet: PetCompanion
var _material: StandardMaterial3D
var _time: float = 0.0
var _flash: float = 0.0


func setup(pet: PetCompanion, keeper: PetKeeper) -> void:
	_pet = pet
	var data: Dictionary = keeper.definition(pet.id)
	var color: Color = Color(str(data.get("evolved_color" if pet.evolved else "color", "ffffff")))
	var scale_factor: float = keeper.rule("evolved_scale") if pet.evolved else 1.0
	body = MeshInstance3D.new()
	body.name = "Body"
	body.mesh = _mesh(str(data.get("shape", "")), SIZE * scale_factor)
	_material = StandardMaterial3D.new()
	_material.albedo_color = color
	_material.roughness = 0.6
	_material.emission_enabled = true
	_material.emission = color
	_material.emission_energy_multiplier = 0.0
	body.material_override = _material
	add_child(body)
	sync(0.0)


func sync(delta: float) -> void:
	if _pet == null:
		return
	_time += delta
	if _pet.step_acted:
		_flash = FLASH_TIME
	_flash = maxf(0.0, _flash - delta)
	_material.emission_energy_multiplier = FLASH_ENERGY * _flash / FLASH_TIME
	position = Vector3(
		_pet.position.x, HEIGHT + BOB_HEIGHT * sin(_time * BOB_SPEED), _pet.position.y
	)


static func _mesh(shape: String, size: float) -> Mesh:
	match shape:
		"sphere":
			var sphere: SphereMesh = SphereMesh.new()
			sphere.radius = size * 0.5
			sphere.height = size
			return sphere
		"capsule":
			var capsule: CapsuleMesh = CapsuleMesh.new()
			capsule.radius = size * 0.35
			capsule.height = size * 1.2
			return capsule
		"cylinder":
			var cylinder: CylinderMesh = CylinderMesh.new()
			cylinder.top_radius = size * 0.3
			cylinder.bottom_radius = size * 0.45
			cylinder.height = size
			return cylinder
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(size * 0.6, size * 0.7, size * 1.2)
	return box
