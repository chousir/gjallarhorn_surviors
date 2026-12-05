class_name FogPatchView
extends Node3D
## 局部濃霧的畫面（灰燼原野；FogPatches）：每個霧區一組疊起來的半透明水平圓片（LAYER_HEIGHTS 層，
## fog_patch.gdshader），跟著 FogPatches.strength 淡入淡出，玩家身邊 reveal_radius 以內挖空。
## 暫停中（頭目對戰）地圖自己的霧區不畫（FogPatches.counts）。
## 霧的材質排在其他半透明物件之前（RENDER_PRIORITY），地面的紅色預警畫在霧上面、看得清楚。
## 數值在地圖檔 hazards.fog_patches：color（霧色）、opacity（每一層的不透明度）。只有顯示。
## 節點數量少（同時通常 1～2 個霧區），用完的留著重複用。

const SHADER: Shader = preload("res://game/arena/fog_patch.gdshader")
const KEY_COLOR: String = "color"
const KEY_OPACITY: String = "opacity"
## 每一層離地的高度（公尺）。
const LAYER_HEIGHTS: PackedFloat32Array = [0.3, 1.0, 1.7]
## 圓片半徑 = 霧區半徑 × 這個（藏怪的範圍外還有一圈淡掉的霧）。
const MESH_SCALE: float = 1.3
## 比預設的 0 小：先畫霧，再畫預警範圍與其他半透明物件。
const RENDER_PRIORITY: int = -10

var fog: FogPatches

var _battle: Battle
var _mesh: PlaneMesh
var _color: Color = Color.GRAY
var _opacity: float = 0.3
## 每個霧區一個節點，底下 LAYER_HEIGHTS 層；材質依「霧區 × 層」排列。
var _patches: Array[Node3D] = []
var _materials: Array[ShaderMaterial] = []


func setup(battle: Battle, fog_patches: FogPatches, config: Dictionary) -> void:
	_battle = battle
	fog = fog_patches
	_color = Color(str(config.get(KEY_COLOR, "808080")))
	_opacity = clampf(float(config.get(KEY_OPACITY, 0.3)), 0.0, 1.0)
	_mesh = PlaneMesh.new()
	_mesh.size = Vector2(2.0, 2.0)


## 每幀呼叫：依目前的霧區擺放圓片、更新強度與玩家位置。
func sync() -> void:
	var director: SpawnDirector = _battle.director
	var now: float = director.elapsed if director != null else _battle.run.elapsed
	var player: Vector2 = _battle.motor.position
	var shown: int = fog.centers.size()
	while _patches.size() < shown:
		_add_patch()
	for k: int in _patches.size():
		var node: Node3D = _patches[k]
		node.visible = k < shown
		if k >= shown:
			continue
		var center: Vector2 = fog.centers[k]
		var radius: float = fog.radii[k]
		node.position = Vector3(center.x, 0.0, center.y)
		node.scale = Vector3(radius * MESH_SCALE, 1.0, radius * MESH_SCALE)
		var strength: float = fog.strength(k, now) if fog.counts(k) else 0.0
		for layer: int in LAYER_HEIGHTS.size():
			var material: ShaderMaterial = _materials[k * LAYER_HEIGHTS.size() + layer]
			material.set_shader_parameter(&"center", center)
			material.set_shader_parameter(&"radius", radius)
			material.set_shader_parameter(&"strength", strength)
			material.set_shader_parameter(&"player", player)


## 目前畫出幾個霧區（情境用）。
func shown_count() -> int:
	var shown: int = 0
	for node: Node3D in _patches:
		if node.visible:
			shown += 1
	return shown


func _add_patch() -> void:
	var node: Node3D = Node3D.new()
	node.name = "Fog%d" % _patches.size()
	add_child(node)
	for layer: int in LAYER_HEIGHTS.size():
		var material: ShaderMaterial = ShaderMaterial.new()
		material.shader = SHADER
		material.render_priority = RENDER_PRIORITY
		material.set_shader_parameter(&"fog_color", _color)
		material.set_shader_parameter(&"opacity", _opacity)
		material.set_shader_parameter(&"reveal_radius", fog.reveal_radius)
		material.set_shader_parameter(&"seed", float(_patches.size() * 7 + layer * 3))
		var instance: MeshInstance3D = MeshInstance3D.new()
		instance.mesh = _mesh
		instance.material_override = material
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		instance.position.y = LAYER_HEIGHTS[layer]
		node.add_child(instance)
		_materials.append(material)
	_patches.append(node)
