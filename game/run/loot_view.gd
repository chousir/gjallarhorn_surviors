class_name LootView
extends Node3D
## 戰利品的灰盒顯示：碎銀（黃色小菱形）、磁鐵（紫色大菱形）、寶箱（木色箱子 + 金色箱蓋，
## 上下浮動並緩慢旋轉，05-art-direction.md 的灰盒原則：形狀與顏色可辨識即可）。
## 烤肉是橘褐色的大菱形。限時藥水是中型菱形，顏色依加成的數值（發現率青、經驗綠、碎銀橙）。
## 碎銀、磁鐵、烤肉沿用 PickupView（MultiMesh）；寶箱最多幾個（balance 的 chests.max_on_field），
## 用一般的 MeshInstance3D，需要時才建立、用不到的藏起來。
## 永久裝備與卡片（M-33）：品質色的光柱 + 浮動旋轉的造型（LootShapes：裝備依類別 9 種、發品質色的光；
## 卡片一種、發橘光；寵物蛋一種），一局最多約十件，同樣用一般節點。

const SILVER_COLOR: Color = Color(1.0, 0.82, 0.2)
const MAGNET_COLOR: Color = Color(0.85, 0.35, 1.0)
const MEAT_COLOR: Color = Color(0.9, 0.42, 0.18)
const MEAT_SIZE: float = 1.0
## 藥水的顏色（依 stat）；沒有列出的用 POTION_DEFAULT_COLOR。
const POTION_COLORS: Dictionary[String, Color] = {
	"discovery": Color(0.3, 0.9, 1.0),
	"xp_gain": Color(0.35, 1.0, 0.45),
	"silver_gain": Color(1.0, 0.55, 0.15),
}
const POTION_DEFAULT_COLOR: Color = Color(1.0, 1.0, 1.0)
const POTION_SIZE: float = 0.85
const POTION_HOVER: float = 0.7
const MEAT_HOVER: float = 0.6
const SILVER_SIZE: float = 0.55
## 局外碎銀袋（場地資源物掉的）：比碎銀大很多的銀白色。
const HOME_BAG_COLOR: Color = Color(0.85, 0.95, 1.0)
const HOME_BAG_SIZE: float = 1.2
const HOME_BAG_HOVER: float = 0.7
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
const DROP_HEIGHT: float = 1.1
const DROP_BEAM_HEIGHT: float = 4.0
const DROP_BEAM_RADIUS: float = 0.14
const DROP_BEAM_ALPHA: float = 0.45
const DROP_SPIN_SPEED: float = 1.8
## 造型的縮放（鏡頭離地遠，原尺寸的造型被光柱蓋住看不清）。
const DROP_SHAPE_SCALE: float = 1.5
## 造型的發光強度：依品質（白到橘）遞增，越好的越亮。
const DROP_GLOW_BY_QUALITY: PackedFloat32Array = [0.35, 0.6, 0.8, 1.0, 1.3]
## 地上掉落物節點的 meta：目前的造型（LootShapes 的 ID）。
const META_SHAPE: StringName = &"loot_shape"
## 地上掉落物節點的 meta：造型共用的材質。
const META_MATERIAL: StringName = &"loot_material"

var silver_view: PickupView
var magnet_view: PickupView
var meat_view: PickupView
## 局外碎銀袋（地圖沒有場地互動物件時 null）。
var home_bag_view: PickupView = null
## 每種藥水一個（索引 = RunPotions.table 的索引）。
var potion_views: Array[PickupView] = []
## 寶箱的節點（索引 = ChestField.positions 的索引；多出來的是藏起來的）。
var chest_nodes: Array[Node3D] = []
## 地上的裝備與卡片（索引 = GearDropField.positions 的索引；多出來的是藏起來的）。
var drop_nodes: Array[Node3D] = []

var _battle: Battle
var _catalog: GearCatalog
var _time: float = 0.0


func setup(battle: Battle, bounds: Rect2) -> void:
	_battle = battle
	_catalog = GearCatalog.from_game_data()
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
	if battle.interactables != null:
		home_bag_view = PickupView.new()
		home_bag_view.name = "HomeBags"
		add_child(home_bag_view)
		home_bag_view.setup(
			battle.interactables.loot.bags, bounds, [HOME_BAG_COLOR], HOME_BAG_SIZE, HOME_BAG_HOVER
		)
	for k: int in battle.potions.pickups.size():
		var view: PickupView = PickupView.new()
		view.name = "Potion%d" % k
		add_child(view)
		var stat: String = str(battle.potions.table[k].get("stat", ""))
		var color: Color = POTION_COLORS.get(stat, POTION_DEFAULT_COLOR)
		view.setup(battle.potions.pickups[k], bounds, [color], POTION_SIZE, POTION_HOVER)
		potion_views.append(view)


func sync(delta: float) -> void:
	_time += delta
	silver_view.sync()
	magnet_view.sync()
	meat_view.sync()
	if home_bag_view != null:
		home_bag_view.sync()
	for view: PickupView in potion_views:
		view.sync()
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
	_sync_drops()


## 地上的裝備與卡片：位置、造型（LootShapes.shape_of）、顏色（LootText.glow_color）。
func _sync_drops() -> void:
	var field: GearDropField = _battle.drop_field
	var shown: int = field.count()
	while drop_nodes.size() < shown:
		drop_nodes.append(_add_drop())
	for index: int in drop_nodes.size():
		var node: Node3D = drop_nodes[index]
		node.visible = index < shown
		if not node.visible:
			continue
		var drop: Dictionary = field.drop_list[index]
		var color: Color = LootText.glow_color(drop)
		var phase: float = _time + float(index) * CHEST_PHASE_STEP
		node.position = Vector3(field.positions[index].x, 0.0, field.positions[index].y)
		var shape: Node3D = _shape_node(node, LootShapes.shape_of(drop, _catalog))
		shape.position.y = DROP_HEIGHT + CHEST_BOB_HEIGHT * sin(phase * CHEST_BOB_SPEED)
		shape.rotation.y = phase * DROP_SPIN_SPEED
		var material: StandardMaterial3D = node.get_meta(META_MATERIAL)
		material.albedo_color = color
		material.emission = color
		material.emission_energy_multiplier = _glow(drop)
		var beam: MeshInstance3D = node.get_child(0)
		(beam.material_override as StandardMaterial3D).albedo_color = Color(color, DROP_BEAM_ALPHA)


## 目前地上第 index 件的造型（情境用；沒有畫出時是空字串）。
func drop_shape(index: int) -> String:
	if index < 0 or index >= drop_nodes.size() or not drop_nodes[index].visible:
		return ""
	return str(drop_nodes[index].get_meta(META_SHAPE, ""))


## 節點的造型換成 shape（同一格換了不同的掉落物時才重建）。
func _shape_node(node: Node3D, shape: String) -> Node3D:
	if str(node.get_meta(META_SHAPE, "")) == shape and node.get_child_count() > 1:
		return node.get_child(1)
	if node.get_child_count() > 1:
		var old: Node = node.get_child(1)
		node.remove_child(old)
		old.queue_free()
	var holder: Node3D = LootShapes.build(shape, node.get_meta(META_MATERIAL))
	holder.scale = Vector3.ONE * DROP_SHAPE_SCALE
	node.add_child(holder)
	node.set_meta(META_SHAPE, shape)
	return holder


func _glow(drop: Dictionary) -> float:
	var quality: int = GearItem.QUALITY_LEGENDARY
	if str(drop.get(GearDrops.KEY_KIND, "")) == GearDrops.KIND_GEAR:
		quality = GearItem.quality(drop.get(GearDrops.KEY_ITEM, {}))
	return DROP_GLOW_BY_QUALITY[clampi(quality, 0, DROP_GLOW_BY_QUALITY.size() - 1)]


## 目前畫出幾件裝備與卡片（情境用）。
func visible_drops() -> int:
	var total: int = 0
	for node: Node3D in drop_nodes:
		if node.visible:
			total += 1
	return total


func _add_drop() -> Node3D:
	var node: Node3D = Node3D.new()
	node.name = "Drop%d" % drop_nodes.size()
	add_child(node)
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.emission_enabled = true
	node.set_meta(META_MATERIAL, material)
	var beam_mesh: CylinderMesh = CylinderMesh.new()
	beam_mesh.top_radius = DROP_BEAM_RADIUS * 0.4
	beam_mesh.bottom_radius = DROP_BEAM_RADIUS
	beam_mesh.height = DROP_BEAM_HEIGHT
	var beam: MeshInstance3D = MeshInstance3D.new()
	beam.mesh = beam_mesh
	beam.position.y = DROP_BEAM_HEIGHT * 0.5
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var beam_material: StandardMaterial3D = StandardMaterial3D.new()
	beam_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam.material_override = beam_material
	node.add_child(beam)
	return node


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
