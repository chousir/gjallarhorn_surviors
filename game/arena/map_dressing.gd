class_name MapDressing
extends Node3D
## 地圖的灰盒裝飾（WP6.3）：格子版面（layout.tiles）的礦車軌道與礦燈，以及室內地圖跟著玩家的光源。
## 數值都在地圖檔：lighting（礦燈與玩家光源的顏色、亮度、範圍、高度）、greybox_colors（各種類的顏色）。
## 只有顯示，不影響戰鬥。沒有 tiles 或 lighting 的地圖（灰燼原野、測試地圖）什麼都不建。

## 軌道：每格兩條鐵軌，間距與粗細（世界單位）。
const RAIL_GAUGE: float = 0.9
const RAIL_WIDTH: float = 0.12
const RAIL_HEIGHT: float = 0.05
## 礦燈的灰盒：吊在空中的發光小球。
const LAMP_RADIUS: float = 0.22
const LAMP_GLOW: float = 2.5
const DEFAULT_RAIL_COLOR: String = "6b5a48"
const DEFAULT_LAMP_COLOR: String = "ffb26a"

## 建出來的礦燈光源（情境檢查用）。
var lamp_lights: Array[OmniLight3D] = []
## 跟著玩家的光源（沒有 lighting 時 null）。
var player_light: OmniLight3D = null


## 依地圖與地圖檔建出軌道與礦燈；player_root 是玩家的顯示節點（光源掛在它底下）。
func setup(map: ArenaMap, map_data: Dictionary, player_root: Node3D) -> void:
	var lighting: Dictionary = map_data.get("lighting", {})
	var colors: Dictionary = map_data.get("greybox_colors", {})
	if map.tiles != null:
		_build_rails(map.tiles, Color(str(colors.get("rail", DEFAULT_RAIL_COLOR))))
		_build_lamps(map.tiles.decor_points("lamp"), lighting)
	if not lighting.is_empty() and float(lighting.get("player_light_energy", 0.0)) > 0.0:
		player_light = OmniLight3D.new()
		player_light.name = "PlayerLight"
		player_light.light_color = Color(str(lighting.get("player_light_color", "ffffff")))
		player_light.light_energy = float(lighting.get("player_light_energy", 0.0))
		player_light.omni_range = float(lighting.get("player_light_range", 1.0))
		player_light.position = Vector3(0.0, float(lighting.get("player_light_height", 2.0)), 0.0)
		player_light.shadow_enabled = false
		player_root.add_child(player_light)


func _build_rails(tiles: TileLayout, color: Color) -> void:
	var points: PackedVector2Array = tiles.decor_points("rail")
	if points.is_empty():
		return
	var tile: float = tiles.tile_size
	var lookup: Dictionary[Vector2, bool] = {}
	for point: Vector2 in points:
		lookup[point] = true
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = Vector3(RAIL_WIDTH, RAIL_HEIGHT, tile)
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = 0.6
	material.roughness = 0.5
	mesh.material = material
	var multimesh: MultiMesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = points.size() * 2
	for k: int in points.size():
		var point: Vector2 = points[k]
		# 左右有軌道 = 東西向；否則南北向。
		var along_x: bool = (
			lookup.has(point + Vector2(tile, 0.0)) or lookup.has(point - Vector2(tile, 0.0))
		)
		var basis: Basis = Basis(Vector3.UP, PI * 0.5) if along_x else Basis.IDENTITY
		var side: Vector3 = Vector3(0.0, 0.0, 1.0) if along_x else Vector3(1.0, 0.0, 0.0)
		var center: Vector3 = Vector3(point.x, RAIL_HEIGHT * 0.5, point.y)
		multimesh.set_instance_transform(
			k * 2, Transform3D(basis, center + side * RAIL_GAUGE * 0.5)
		)
		multimesh.set_instance_transform(
			k * 2 + 1, Transform3D(basis, center - side * RAIL_GAUGE * 0.5)
		)
	var instance: MultiMeshInstance3D = MultiMeshInstance3D.new()
	instance.name = "Rails"
	instance.multimesh = multimesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)


func _build_lamps(points: PackedVector2Array, lighting: Dictionary) -> void:
	if points.is_empty():
		return
	var color: Color = Color(str(lighting.get("lamp_color", DEFAULT_LAMP_COLOR)))
	var height: float = float(lighting.get("lamp_height", 2.5))
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = LAMP_RADIUS
	sphere.height = LAMP_RADIUS * 2.0
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = LAMP_GLOW
	sphere.material = material
	for point: Vector2 in points:
		var bulb: MeshInstance3D = MeshInstance3D.new()
		bulb.mesh = sphere
		bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bulb.position = Vector3(point.x, height, point.y)
		add_child(bulb)
		var light: OmniLight3D = OmniLight3D.new()
		light.light_color = color
		light.light_energy = float(lighting.get("lamp_energy", 1.0))
		light.omni_range = float(lighting.get("lamp_range", 1.0))
		light.shadow_enabled = false
		light.position = bulb.position
		add_child(light)
		lamp_lights.append(light)
