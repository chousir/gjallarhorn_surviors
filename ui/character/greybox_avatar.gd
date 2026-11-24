class_name GreyboxAvatar
extends Node3D
## 灰盒的角色外觀：膠囊身體（服裝色）+ 球形頭（膚色）+ 髮型（data/engine/appearance.json 的幾何體，髮色）。
## 創角與選角的預覽用；之後主城的角色也可以用它。階段 7 換成模組化的 3D 部件（08-asset-pipeline.md）。
## 原點在腳底，面向 +Z。

const BODY_HEIGHT: float = 1.3
const BODY_RADIUS: Dictionary[String, float] = {"male": 0.3, "female": 0.26}
const HEAD_RADIUS: float = 0.22
const HEAD_CENTER_Y: float = 1.52
## 預設的灰盒髮色（顏色字串不合法時）。
const FALLBACK_COLOR: Color = Color(0.5, 0.5, 0.5)

var body: MeshInstance3D
var head: MeshInstance3D
## 頭部的節點：髮型的幾何體都掛在這裡（位置相對頭部中心）。
var head_pivot: Node3D

var _hair_parts: Array[MeshInstance3D] = []


func _init() -> void:
	body = MeshInstance3D.new()
	add_child(body)
	head_pivot = Node3D.new()
	head_pivot.position = Vector3(0.0, HEAD_CENTER_Y, 0.0)
	add_child(head_pivot)
	head = MeshInstance3D.new()
	var head_mesh: SphereMesh = SphereMesh.new()
	head_mesh.radius = HEAD_RADIUS
	head_mesh.height = HEAD_RADIUS * 2.0
	head.mesh = head_mesh
	head_pivot.add_child(head)


## 依角色檔的 gender 與 appearance（hair、hair_color、outfit_color）重建外觀。
func apply(gender: String, appearance_data: Dictionary, appearance: Dictionary) -> void:
	var capsule: CapsuleMesh = CapsuleMesh.new()
	capsule.radius = BODY_RADIUS.get(gender, BODY_RADIUS["male"])
	capsule.height = BODY_HEIGHT
	body.mesh = capsule
	body.position = Vector3(0.0, BODY_HEIGHT * 0.5, 0.0)
	body.material_override = _material(
		parse_color(str(appearance_data.get("outfit_color", "")), FALLBACK_COLOR)
	)
	head.material_override = _material(
		parse_color(str(appearance.get("skin_color", "")), FALLBACK_COLOR)
	)
	for part: MeshInstance3D in _hair_parts:
		part.queue_free()
	_hair_parts.clear()
	var style: Dictionary = CharacterProfile.hair_style(
		appearance, gender, int(appearance_data.get("hair", 0))
	)
	var hair_material: StandardMaterial3D = _material(
		parse_color(str(appearance_data.get("hair_color", "")), FALLBACK_COLOR)
	)
	for part: Variant in style.get("parts", []):
		if part is Dictionary:
			var instance: MeshInstance3D = build_part(part)
			instance.material_override = hair_material
			head_pivot.add_child(instance)
			_hair_parts.append(instance)


## 目前的髮型幾何體數量（測試與情境用）。
func hair_part_count() -> int:
	return _hair_parts.size()


## 十六進位色碼 → Color；不合法時回傳 fallback。
static func parse_color(hex: String, fallback: Color) -> Color:
	return Color.from_string(hex, fallback) if Color.html_is_valid(hex) else fallback


## 一個髮型幾何體：mesh 的種類、size、offset、rotation（角度）見 data/engine/appearance.json。
static func build_part(part: Dictionary) -> MeshInstance3D:
	var instance: MeshInstance3D = MeshInstance3D.new()
	var size: Array = part.get("size", [0.2])
	instance.mesh = _mesh(str(part.get("mesh", "sphere")), size)
	instance.position = _vector(part.get("offset", []))
	var degrees: Vector3 = _vector(part.get("rotation", []))
	instance.rotation = Vector3(deg_to_rad(degrees.x), deg_to_rad(degrees.y), deg_to_rad(degrees.z))
	return instance


static func _mesh(kind: String, size: Array) -> Mesh:
	var a: float = float(size[0]) if size.size() > 0 else 0.2
	var b: float = float(size[1]) if size.size() > 1 else a
	var c: float = float(size[2]) if size.size() > 2 else a
	match kind:
		"hemisphere":
			var cap: SphereMesh = SphereMesh.new()
			cap.radius = a
			cap.height = a
			cap.is_hemisphere = true
			return cap
		"box":
			var box: BoxMesh = BoxMesh.new()
			box.size = Vector3(a, b, c)
			return box
		"cylinder", "cone":
			var cylinder: CylinderMesh = CylinderMesh.new()
			cylinder.top_radius = 0.0 if kind == "cone" else a
			cylinder.bottom_radius = a
			cylinder.height = b
			return cylinder
		"capsule":
			var capsule: CapsuleMesh = CapsuleMesh.new()
			capsule.radius = a
			capsule.height = maxf(b, a * 2.0)
			return capsule
		"torus":
			var torus: TorusMesh = TorusMesh.new()
			torus.inner_radius = a
			torus.outer_radius = b
			return torus
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = a
	sphere.height = a * 2.0
	return sphere


static func _vector(values: Variant) -> Vector3:
	var list: Array = values if values is Array else []
	var result: Vector3 = Vector3.ZERO
	for i: int in mini(3, list.size()):
		result[i] = float(list[i])
	return result


static func _material(color: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.8
	return material
