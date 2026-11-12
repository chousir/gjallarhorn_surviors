class_name Arena
extends Node3D
## 灰盒戰鬥場景：依地圖資料建出地面與障礙物，處理玩家移動輸入，讓鏡頭跟隨，
## 並每幀推進怪物生成器與怪群（WP1.2）。
##
## 邏輯都在 ArenaMap／PlayerMotor／EnemyManager／EnemySpawner（XZ 平面的 Vector2），
## 本腳本只負責輸入、每幀的呼叫順序，以及把邏輯狀態畫出來。
## 直接啟動：Godot --path . res://game/arena/arena.tscn

const ACTION_LEFT: StringName = &"move_left"
const ACTION_RIGHT: StringName = &"move_right"
const ACTION_UP: StringName = &"move_up"
const ACTION_DOWN: StringName = &"move_down"
const ACTION_CLICK: StringName = &"move_click"
## 灰盒色碼（05-art-direction.md）：障礙物為深灰。
const OBSTACLE_COLOR: Color = Color(0.25, 0.25, 0.27)
## 地面往地圖外多鋪的寬度：鏡頭夾限後畫面上方兩角會照到地圖外（見 FollowCamera），
## 外圍以較暗的地面顯示，不露出背景。
const GROUND_PADDING: float = 30.0

## 要載入的地圖 ID（data/maps/<ID>.json）。
@export var map_id: String = "map_test_arena"

## 地圖邏輯。
var map: ArenaMap
## 玩家移動邏輯。
var motor: PlayerMotor
## 本場戰鬥的亂數來源（生成器等共用）。情境可以改 rng.seed 以固定結果。
var rng: Rng = Rng.new()
## 怪群邏輯。
var enemies: EnemyManager
## 怪物生成器。把 spawner.enabled 設為 false 可停止自動生成。
var spawner: EnemySpawner

var _turn_rate: float = 0.0

@onready var camera: FollowCamera = %Camera
@onready var _player_view: Node3D = %Player
@onready var _player_body: MeshInstance3D = %Player.get_node("Body")
@onready var _ground: MeshInstance3D = %Ground
@onready var _obstacles: Node3D = %Obstacles
@onready var _destination_marker: Node3D = %DestinationMarker
@onready var _enemy_view: EnemyView = %Enemies


func _ready() -> void:
	var map_data: Dictionary = GameData.get_map(map_id)
	map = ArenaMap.from_layout(map_data.get("layout", {}))
	var player_config: Dictionary = GameData.get_balance_section("player")
	_turn_rate = float(player_config.get("turn_rate", 0.0))
	motor = PlayerMotor.new(map, player_config, GameData.get_balance_section("navigation"))
	_build_ground()
	_build_obstacles()
	# 灰盒膠囊的粗細跟著碰撞半徑（balance.json 的 player.radius）。
	(_player_body.mesh as CapsuleMesh).radius = motor.radius
	camera.configure(GameData.get_balance_section("camera"), map.bounds)
	camera.snap_to(motor.position)
	enemies = EnemyManager.new(map, GameData.monsters, GameData.get_balance_section("enemies"))
	spawner = EnemySpawner.new(
		enemies, map, rng, GameData.monsters, GameData.get_balance_section("spawner")
	)
	_enemy_view.setup(enemies, GameData.monsters, map.bounds)
	_player_view.rotation.y = facing_to_yaw(motor.facing)
	_update_views(0.0)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(ACTION_CLICK):
		return
	var mouse: InputEventMouseButton = event as InputEventMouseButton
	if mouse == null:
		return
	var hit: Variant = screen_to_ground(mouse.position)
	if hit is Vector2:
		motor.set_destination(hit)
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	var input_direction: Vector2 = Input.get_vector(
		ACTION_LEFT, ACTION_RIGHT, ACTION_UP, ACTION_DOWN
	)
	motor.step(input_direction, delta)
	_update_views(delta)
	camera.follow(motor.position, delta)
	spawner.step(delta, camera.view_bounds())
	enemies.step(delta, motor.position, motor.radius)
	_enemy_view.sync()


## 畫面座標（視埠座標）→ 地面上的 XZ 位置；照不到地面時回傳 null。
func screen_to_ground(screen_point: Vector2) -> Variant:
	var origin: Vector3 = camera.project_ray_origin(screen_point)
	var direction: Vector3 = camera.project_ray_normal(screen_point)
	var hit: Variant = Plane(Vector3.UP, 0.0).intersects_ray(origin, direction)
	if hit == null:
		return null
	var point: Vector3 = hit
	return Vector2(point.x, point.z)


## 地面 XZ 位置 → 畫面座標（視埠座標）。
func ground_to_screen(point: Vector2) -> Vector2:
	return camera.unproject_position(Vector3(point.x, 0.0, point.y))


## 朝向向量 → 繞 Y 軸的旋轉角，使節點的前方（-Z）指向該方向。
static func facing_to_yaw(facing: Vector2) -> float:
	return atan2(-facing.x, -facing.y)


func _update_views(delta: float) -> void:
	_player_view.position = Vector3(motor.position.x, 0.0, motor.position.y)
	var target_yaw: float = facing_to_yaw(motor.facing)
	_player_view.rotation.y = lerp_angle(
		_player_view.rotation.y, target_yaw, 1.0 - exp(-_turn_rate * delta)
	)
	_destination_marker.visible = motor.has_destination()
	if _destination_marker.visible:
		var destination: Vector2 = motor.get_destination()
		_destination_marker.position = Vector3(destination.x, 0.0, destination.y)


func _build_ground() -> void:
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = map.bounds.size + Vector2(GROUND_PADDING, GROUND_PADDING) * 2.0
	_ground.mesh = plane
	var center: Vector2 = map.bounds.get_center()
	_ground.position = Vector3(center.x, 0.0, center.y)
	var material: ShaderMaterial = _ground.material_override as ShaderMaterial
	material.set_shader_parameter(&"bounds_min", map.bounds.position)
	material.set_shader_parameter(&"bounds_max", map.bounds.end)


func _build_obstacles() -> void:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = OBSTACLE_COLOR
	material.roughness = 0.9
	for i: int in map.boxes.size():
		var rect: Rect2 = map.boxes[i]
		var height: float = map.box_heights[i]
		var box: BoxMesh = BoxMesh.new()
		box.size = Vector3(rect.size.x, height, rect.size.y)
		var center: Vector2 = rect.get_center()
		_add_obstacle_mesh(box, Vector3(center.x, height * 0.5, center.y), material)
	for i: int in map.circle_centers.size():
		var height: float = map.circle_heights[i]
		var cylinder: CylinderMesh = CylinderMesh.new()
		cylinder.top_radius = map.circle_radii[i]
		cylinder.bottom_radius = map.circle_radii[i]
		cylinder.height = height
		var center: Vector2 = map.circle_centers[i]
		_add_obstacle_mesh(cylinder, Vector3(center.x, height * 0.5, center.y), material)


func _add_obstacle_mesh(mesh: Mesh, at: Vector3, material: Material) -> void:
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	_obstacles.add_child(instance)
