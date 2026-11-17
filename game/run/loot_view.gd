class_name LootView
extends Node3D
## 戰利品的灰盒顯示（WP3.2）：碎銀（黃色小菱形）、磁鐵（紫色大菱形）、寶箱（木色箱子 + 金色箱蓋，
## 上下浮動並緩慢旋轉，05-art-direction.md 的灰盒原則：形狀與顏色可辨識即可）。
## 烤肉（WP3.6）是橘褐色的大菱形。
## 碎銀、磁鐵、烤肉沿用 PickupView（MultiMesh）；寶箱最多幾個（balance 的 chests.max_on_field），
## 用一般的 MeshInstance3D，需要時才建立、用不到的藏起來。

const SILVER_COLOR: Color = Color(1.0, 0.82, 0.2)
const MAGNET_COLOR: Color = Color(0.85, 0.35, 1.0)
const MEAT_COLOR: Color = Color(0.9, 0.42, 0.18)
const MEAT_SIZE: float = 1.0
const MEAT_HOVER: float = 0.6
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
const CHEST_PHASE_STEP: float = 1.3

var silver_view: PickupView
var magnet_view: PickupView
var meat_view: PickupView
## 寶箱的節點（索引 = ChestField.positions 的索引；多出來的是藏起來的）。
var chest_nodes: Array[Node3D] = []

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
	meat_view = PickupView.new()
	meat_view.name = "Meat"
	add_child(meat_view)
	meat_view.setup(battle.meat.pickups, bounds, [MEAT_COLOR], MEAT_SIZE, MEAT_HOVER)


func sync(delta: float) -> void:
	_time += delta
	silver_view.sync()
	magnet_view.sync()
	meat_view.sync()
	var positions: PackedVector2Array = _battle.chests.positions
	var shown: int = positions.size() if _battle.loot_enabled else 0
	while chest_nodes.size() < shown:
		chest_nodes.append(_add_chest())
	for index: int in chest_nodes.size():
		var chest: Node3D = chest_nodes[index]
		chest.visible = index < shown
		if not chest.visible:
			continue
		# 每個寶箱的浮動與旋轉錯開一點，並排時不會整齊劃一。
		var phase: float = _time + float(index) * CHEST_PHASE_STEP
		chest.position = Vector3(
			positions[index].x, CHEST_BOB_HEIGHT * sin(phase * CHEST_BOB_SPEED), positions[index].y
		)
		chest.rotation.y = phase * CHEST_SPIN_SPEED


## 目前畫出幾個寶箱（情境用）。
func visible_chests() -> int:
	var total: int = 0
	for chest: Node3D in chest_nodes:
		if chest.visible:
			total += 1
	return total


func _add_chest() -> Node3D:
	var chest: Node3D = Node3D.new()
	chest.name = "Chest%d" % chest_nodes.size()
	add_child(chest)
	chest.add_child(_box(CHEST_BODY_SIZE, CHEST_BODY_COLOR, CHEST_BODY_SIZE.y * 0.5, 0.0))
	chest.add_child(
		_box(CHEST_LID_SIZE, CHEST_LID_COLOR, CHEST_BODY_SIZE.y + CHEST_LID_SIZE.y * 0.5, 0.6)
	)
	return chest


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
