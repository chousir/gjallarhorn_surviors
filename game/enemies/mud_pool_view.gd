class_name MudPoolView
extends Node3D
## 死後泥坑（MudPools）的灰盒：每個格位一片貼地的深色圓盤，比地圖水坑高一點、比地面預警低；
## 最後 fade_time 秒淡出。顏色與透明度在 data/engine/appearance.json 的 mud_pool。只有顯示。

const CONFIG_KEY: String = "mud_pool"
## 圓盤離地的高度（地圖水坑 0.015，地面預警 0.04～0.05）。
const HEIGHT: float = 0.025
const THICKNESS: float = 0.01
const SEGMENTS: int = 32

var _pools: MudPools
var _alpha: float = 1.0
var _fade_time: float = 0.0
var _discs: Array[MeshInstance3D] = []
var _materials: Array[StandardMaterial3D] = []


func setup(pools: MudPools, config: Dictionary = GameData.appearance.get(CONFIG_KEY, {})) -> void:
	_pools = pools
	_alpha = clampf(float(config.get("alpha", 1.0)), 0.0, 1.0)
	_fade_time = maxf(0.0, float(config.get("fade_time", 0.0)))
	var color: Color = Color(str(config.get("color", "1a140e")))
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = 1.0
	mesh.bottom_radius = 1.0
	mesh.height = THICKNESS
	mesh.radial_segments = SEGMENTS
	mesh.rings = 1
	for slot: int in pools.capacity():
		var material: StandardMaterial3D = StandardMaterial3D.new()
		material.albedo_color = Color(color, _alpha)
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.roughness = 0.35
		material.metallic_specular = 0.7
		var disc: MeshInstance3D = MeshInstance3D.new()
		disc.name = "Mud%d" % slot
		disc.mesh = mesh
		disc.material_override = material
		disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		disc.visible = false
		add_child(disc)
		_discs.append(disc)
		_materials.append(material)


## 每幀呼叫：有泥坑的格位畫出來，空的藏起來。
func sync() -> void:
	for slot: int in _discs.size():
		var left: float = _pools.remaining[slot]
		var disc: MeshInstance3D = _discs[slot]
		disc.visible = left > 0.0
		if not disc.visible:
			continue
		var center: Vector2 = _pools.centers[slot]
		var radius: float = _pools.radii[slot]
		disc.position = Vector3(center.x, HEIGHT, center.y)
		disc.scale = Vector3(radius, 1.0, radius)
		_materials[slot].albedo_color.a = _alpha * fade(left)


## 剩 left 秒時的不透明度比例（最後 fade_time 秒從 1 降到 0）。
func fade(left: float) -> float:
	if _fade_time <= 0.0:
		return 1.0
	return clampf(left / _fade_time, 0.0, 1.0)


## 目前畫出幾灘（測試與情境用）。
func visible_count() -> int:
	var count: int = 0
	for disc: MeshInstance3D in _discs:
		if disc.visible:
			count += 1
	return count
