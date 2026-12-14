class_name LootShapes
extends RefCounted
## 地上掉落物的灰盒造型（M-33）：裝備 9 種（單手劍、雙手劍、法杖、盾、頭飾、上衣、下衣、鞋子、飾品），
## 同類共用一個造型；卡片一種、寵物蛋一種。每個造型由幾個基本幾何拼成、共用一個材質
## （顏色由 LootView 依品質設定）。

const SWORD: String = "sword"
const GREATSWORD: String = "greatsword"
const STAFF: String = "staff"
const SHIELD: String = "shield"
const HEAD: String = "head"
const ARMOR: String = "armor"
const BOTTOM: String = "bottom"
const BOOTS: String = "boots"
const ACCESSORY: String = "accessory"
const CARD: String = "card"
const EGG: String = "egg"
const ORE: String = "ore"
## 裝備的 9 種造型，依 M-33 的順序。
const GEAR_SHAPES: PackedStringArray = [
	SWORD, GREATSWORD, STAFF, SHIELD, HEAD, ARMOR, BOTTOM, BOOTS, ACCESSORY
]
## 武器類別（基底的 weapon_class）對應的造型；沒有列出的武器用單手劍。
const WEAPON_SHAPES: Dictionary[String, String] = {
	"one_hand_sword": SWORD,
	"two_hand_sword": GREATSWORD,
	"staff": STAFF,
}
## 非武器部位（GearSlots）對應的造型。
const SLOT_SHAPES: Dictionary[String, String] = {
	GearSlots.HEAD: HEAD,
	GearSlots.ARMOR: ARMOR,
	GearSlots.SHIELD: SHIELD,
	GearSlots.BOTTOM: BOTTOM,
	GearSlots.BOOTS: BOOTS,
	GearSlots.ACCESSORY: ACCESSORY,
}

## 每個造型的零件：[種類, 尺寸, 位置, 旋轉（度）]。種類 box 的尺寸是長寬高；
## cylinder 是 (半徑, 高, 0)；sphere 是 (半徑, 高, 是否半球 0／1)；torus 是 (內徑, 外徑, 0)。
const PARTS: Dictionary[String, Array] = {
	SWORD:
	[
		["box", Vector3(0.1, 0.75, 0.03), Vector3(0.0, 0.15, 0.0), Vector3.ZERO],
		["box", Vector3(0.3, 0.05, 0.06), Vector3(0.0, -0.24, 0.0), Vector3.ZERO],
		["cylinder", Vector3(0.03, 0.2, 0.0), Vector3(0.0, -0.36, 0.0), Vector3.ZERO],
	],
	GREATSWORD:
	[
		["box", Vector3(0.16, 1.1, 0.04), Vector3(0.0, 0.25, 0.0), Vector3.ZERO],
		["box", Vector3(0.46, 0.07, 0.08), Vector3(0.0, -0.33, 0.0), Vector3.ZERO],
		["cylinder", Vector3(0.035, 0.3, 0.0), Vector3(0.0, -0.51, 0.0), Vector3.ZERO],
	],
	STAFF:
	[
		["cylinder", Vector3(0.035, 1.2, 0.0), Vector3(0.0, 0.0, 0.0), Vector3.ZERO],
		["sphere", Vector3(0.12, 0.24, 0.0), Vector3(0.0, 0.66, 0.0), Vector3.ZERO],
	],
	SHIELD:
	[
		["cylinder", Vector3(0.38, 0.07, 0.0), Vector3.ZERO, Vector3(90.0, 0.0, 0.0)],
		["sphere", Vector3(0.09, 0.18, 0.0), Vector3(0.0, 0.0, 0.05), Vector3.ZERO],
	],
	HEAD:
	[
		["sphere", Vector3(0.28, 0.28, 1.0), Vector3(0.0, -0.05, 0.0), Vector3.ZERO],
		["box", Vector3(0.05, 0.2, 0.04), Vector3(0.0, -0.08, 0.27), Vector3.ZERO],
	],
	ARMOR:
	[
		["box", Vector3(0.5, 0.55, 0.25), Vector3.ZERO, Vector3.ZERO],
		["box", Vector3(0.18, 0.15, 0.27), Vector3(-0.32, 0.2, 0.0), Vector3.ZERO],
		["box", Vector3(0.18, 0.15, 0.27), Vector3(0.32, 0.2, 0.0), Vector3.ZERO],
	],
	BOTTOM:
	[
		["box", Vector3(0.45, 0.12, 0.22), Vector3(0.0, 0.25, 0.0), Vector3.ZERO],
		["box", Vector3(0.18, 0.5, 0.2), Vector3(-0.12, -0.06, 0.0), Vector3.ZERO],
		["box", Vector3(0.18, 0.5, 0.2), Vector3(0.12, -0.06, 0.0), Vector3.ZERO],
	],
	BOOTS:
	[
		["box", Vector3(0.14, 0.3, 0.16), Vector3(-0.11, 0.05, 0.0), Vector3.ZERO],
		["box", Vector3(0.14, 0.1, 0.3), Vector3(-0.11, -0.15, 0.07), Vector3.ZERO],
		["box", Vector3(0.14, 0.3, 0.16), Vector3(0.11, 0.05, 0.0), Vector3.ZERO],
		["box", Vector3(0.14, 0.1, 0.3), Vector3(0.11, -0.15, 0.07), Vector3.ZERO],
	],
	ACCESSORY:
	[
		["torus", Vector3(0.15, 0.22, 0.0), Vector3.ZERO, Vector3(90.0, 0.0, 0.0)],
		["sphere", Vector3(0.07, 0.14, 0.0), Vector3(0.0, 0.22, 0.0), Vector3.ZERO],
	],
	CARD: [["box", Vector3(0.5, 0.7, 0.04), Vector3.ZERO, Vector3.ZERO]],
	EGG: [["sphere", Vector3(0.25, 0.6, 0.0), Vector3.ZERO, Vector3.ZERO]],
	ORE:
	[
		["box", Vector3(0.4, 0.3, 0.35), Vector3.ZERO, Vector3(0.0, 25.0, 15.0)],
		["box", Vector3(0.22, 0.2, 0.2), Vector3(0.2, 0.12, 0.05), Vector3(10.0, -20.0, 30.0)],
	],
}


## 掉落物（GearDrops 的掉落物字典）的造型。
static func shape_of(drop: Dictionary, catalog: GearCatalog) -> String:
	var kind: String = str(drop.get(GearDrops.KEY_KIND, ""))
	if kind == PetKeeper.KIND_EGG:
		return EGG
	if kind == GearDrops.KIND_CARD:
		return CARD
	if kind == GearDrops.KIND_ORE:
		return ORE
	var base_id: String = GearItem.base_id(drop.get(GearDrops.KEY_ITEM, {}))
	var slot: String = catalog.slot_of(base_id)
	if slot == GearSlots.WEAPON:
		return WEAPON_SHAPES.get(str(catalog.base(base_id).get("weapon_class", "")), SWORD)
	return SLOT_SHAPES.get(slot, ARMOR)


## 建一個造型：零件都用 material。
static func build(shape: String, material: Material) -> Node3D:
	var holder: Node3D = Node3D.new()
	holder.name = shape.capitalize().replace(" ", "")
	for part: Array in PARTS.get(shape, PARTS[CARD]):
		var size: Vector3 = part[1]
		var instance: MeshInstance3D = MeshInstance3D.new()
		instance.mesh = _mesh(str(part[0]), size)
		instance.material_override = material
		instance.position = part[2]
		instance.rotation_degrees = part[3]
		holder.add_child(instance)
	return holder


static func _mesh(kind: String, size: Vector3) -> Mesh:
	match kind:
		"cylinder":
			var cylinder: CylinderMesh = CylinderMesh.new()
			cylinder.top_radius = size.x
			cylinder.bottom_radius = size.x
			cylinder.height = size.y
			return cylinder
		"sphere":
			var sphere: SphereMesh = SphereMesh.new()
			sphere.radius = size.x
			sphere.height = size.y
			sphere.is_hemisphere = size.z > 0.0
			return sphere
		"torus":
			var torus: TorusMesh = TorusMesh.new()
			torus.inner_radius = size.x
			torus.outer_radius = size.y
			return torus
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	return box
