class_name PuddleView
extends Node3D
## 水坑的灰盒（Puddles）：每個水坑一片貼地的深色反光圓盤，比地面高一點點、比地面預警低。
## 顏色在地圖檔 hazards.puddles.color。階段 7 再換材質。只有顯示。

const KEY_COLOR: String = "color"
## 圓盤離地的高度（地面預警在 0.04～0.05）。
const HEIGHT: float = 0.015
const THICKNESS: float = 0.01
const SEGMENTS: int = 40


func setup(puddles: Puddles, config: Dictionary) -> void:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = Color(str(config.get(KEY_COLOR, "2b3540")))
	material.metallic = 0.3
	material.metallic_specular = 0.9
	material.roughness = 0.08
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = 1.0
	mesh.bottom_radius = 1.0
	mesh.height = THICKNESS
	mesh.radial_segments = SEGMENTS
	mesh.rings = 1
	mesh.material = material
	for k: int in puddles.size():
		var instance: MeshInstance3D = MeshInstance3D.new()
		instance.name = "Puddle%d" % k
		instance.mesh = mesh
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var center: Vector2 = puddles.centers[k]
		var radius: float = puddles.radii[k]
		instance.position = Vector3(center.x, HEIGHT, center.y)
		instance.scale = Vector3(radius, 1.0, radius)
		add_child(instance)
