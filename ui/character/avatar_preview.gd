class_name AvatarPreview
extends SubViewportContainer
## 角色外觀的 3D 預覽（WP4.2）：獨立 World3D 的 SubViewport，裡面一個 GreyboxAvatar、鏡頭、燈光，
## 角色慢慢自轉。創角與選角畫面共用。

## 自轉速度（弧度／秒）；0 = 不轉。
const SPIN_SPEED: float = 0.6
const CAMERA_POSITION: Vector3 = Vector3(0.0, 1.35, 3.3)
const CAMERA_TARGET: Vector3 = Vector3(0.0, 1.05, 0.0)
const CAMERA_FOV: float = 40.0
const AMBIENT_COLOR: Color = Color(0.55, 0.57, 0.62)
const BACKGROUND_COLOR: Color = Color(0.16, 0.17, 0.2)
const FLOOR_COLOR: Color = Color(0.26, 0.27, 0.3)
const FLOOR_RADIUS: float = 0.75

var avatar: GreyboxAvatar
var viewport: SubViewport
## 是否自轉（情境截圖時可以關掉並指定角度）。
var spinning: bool = true


func _init() -> void:
	stretch = true
	viewport = SubViewport.new()
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_4X
	add_child(viewport)
	var environment: Environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = BACKGROUND_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = AMBIENT_COLOR
	var world: WorldEnvironment = WorldEnvironment.new()
	world.environment = environment
	viewport.add_child(world)
	var light: DirectionalLight3D = DirectionalLight3D.new()
	light.rotation = Vector3(deg_to_rad(-40.0), deg_to_rad(30.0), 0.0)
	light.shadow_enabled = true
	viewport.add_child(light)
	var camera: Camera3D = Camera3D.new()
	camera.fov = CAMERA_FOV
	camera.transform = Transform3D(
		Basis.looking_at(CAMERA_TARGET - CAMERA_POSITION), CAMERA_POSITION
	)
	viewport.add_child(camera)
	var floor_disc: MeshInstance3D = MeshInstance3D.new()
	var disc: CylinderMesh = CylinderMesh.new()
	disc.top_radius = FLOOR_RADIUS
	disc.bottom_radius = FLOOR_RADIUS
	disc.height = 0.04
	floor_disc.mesh = disc
	floor_disc.position = Vector3(0.0, -0.02, 0.0)
	var floor_material: StandardMaterial3D = StandardMaterial3D.new()
	floor_material.albedo_color = FLOOR_COLOR
	floor_disc.material_override = floor_material
	viewport.add_child(floor_disc)
	avatar = GreyboxAvatar.new()
	viewport.add_child(avatar)


func _process(delta: float) -> void:
	if spinning and is_visible_in_tree():
		avatar.rotation.y = wrapf(avatar.rotation.y + SPIN_SPEED * delta, -PI, PI)


## 依角色資料（gender、appearance）更新外觀。
func show_character(gender: String, appearance_data: Dictionary) -> void:
	avatar.apply(gender, appearance_data, GameData.appearance)


## 停止自轉並面向指定角度（弧度，0 = 正面）。
func face(angle: float) -> void:
	spinning = false
	avatar.rotation.y = angle
