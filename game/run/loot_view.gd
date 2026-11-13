class_name LootView
extends Node3D
## 戰利品的灰盒顯示（WP3.2）：碎銀（黃色小菱形）、磁鐵（紫色大菱形）、寶箱（木色箱子 + 金色箱蓋，
## 上下浮動並緩慢旋轉，05-art-direction.md 的灰盒原則：形狀與顏色可辨識即可）。
## 碎銀與磁鐵沿用 PickupView（MultiMesh）；寶箱只有一個，用一般的 MeshInstance3D。

const SILVER_COLOR: Color = Color(1.0, 0.82, 0.2)
const MAGNET_COLOR: Color = Color(0.85, 0.35, 1.0)
const SILVER_SIZE: float = 0.55
const MAGNET_SIZE: float = 1.1
const SILVER_HOVER: float = 0.45
const MAGNET_HOVER: float = 0.8
const CHEST_BODY_SIZE: Vector3 = Vector3(1.3, 0.8, 0.9)
const CHEST_LID_SIZE: Vector3 = Vector3(1.4, 0.3, 1.0)
const CHEST_BODY_COLOR: Color = Color(0.5, 0.3, 0.14)
const CHEST_LID_COLOR: Color = Color(1.0, 0.78, 0.25)
const CHEST_BOB_HEIGHT: float = 0.12
const CHEST_BOB_SPEED: float = 2.5
const CHEST_SPIN_SPEED: float = 0.6

var silver_view: PickupView
var magnet_view: PickupView
var chest: Node3D

var _battle: Battle
var _time: float = 0.0


func setup(battle: Battle, bounds: Rect2) -> void:
	_battle = battle
	silver_view = PickupView.new()
	silver_view.name = "Silver"
	add_child(silver_view)
	silver_view.setup(battle.silver_pickups, bounds, [SILVER_COLOR], SILVER_SIZE, SILVER_HOVER)
	magnet_view = PickupView.new()
	magnet_view.name = "Magnets"
	add_child(magnet_view)
	magnet_view.setup(battle.magnets, bounds, [MAGNET_COLOR], MAGNET_SIZE, MAGNET_HOVER)
	chest = Node3D.new()
	chest.name = "Chest"
	chest.visible = false
	add_child(chest)
	chest.add_child(_box(CHEST_BODY_SIZE, CHEST_BODY_COLOR, CHEST_BODY_SIZE.y * 0.5, 0.0))
	chest.add_child(
		_box(CHEST_LID_SIZE, CHEST_LID_COLOR, CHEST_BODY_SIZE.y + CHEST_LID_SIZE.y * 0.5, 0.6)
	)


func sync(delta: float) -> void:
	_time += delta
	silver_view.sync()
	magnet_view.sync()
	var chests: ChestField = _battle.chests
	chest.visible = _battle.loot_enabled and chests.active
	if chest.visible:
		chest.position = Vector3(
			chests.position.x, CHEST_BOB_HEIGHT * sin(_time * CHEST_BOB_SPEED), chests.position.y
		)
		chest.rotation.y = _time * CHEST_SPIN_SPEED


static func _box(size: Vector3, color: Color, height: float, emission: float) -> MeshInstance3D:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	if emission > 0.0:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = emission
	mesh.material = material
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = mesh
	instance.position.y = height
	return instance
