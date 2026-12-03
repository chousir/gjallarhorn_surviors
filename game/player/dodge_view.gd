class_name DodgeView
extends Node3D
## 閃避的灰盒特效（SX-37）：
## - 衝刺：沿路留下殘影（玩家身體形狀的半透明膠囊，起點一個、衝刺中每 GHOST_INTERVAL 秒一個），各自淡出。
## - 瞬移：起點與落點各亮一道光柱，放大並淡出；臉貼著牆留在原地時只有原地一道。
## 發動時呼叫音效（AudioManager.cue）。Arena 在 motor.dodge_count 變多的那一幀呼叫 trigger，每幀呼叫 sync；
## 暫停時 delta 為 0，特效停住。特效留得比衝刺本身（0.15 秒）久，截圖才拍得到。

const SFX_DASH: StringName = &"dodge_dash"
const SFX_BLINK: StringName = &"dodge_blink"
## 殘影：存在多久、多久留一個、一開始的不透明度、最多同時幾個、顏色往白色混多少。
const GHOST_LIFE: float = 0.4
const GHOST_INTERVAL: float = 0.03
const GHOST_ALPHA: float = 0.5
const GHOST_POOL: int = 12
const GHOST_LIGHTEN: float = 0.35
## 光柱：存在多久、一開始的不透明度、粗細從幾倍放大到幾倍、半徑、高度、顏色。
const FLASH_LIFE: float = 0.4
const FLASH_ALPHA: float = 0.85
const FLASH_START_SCALE: float = 0.5
const FLASH_END_SCALE: float = 1.8
const FLASH_RADIUS: float = 0.6
const FLASH_HEIGHT: float = 2.6
const FLASH_COLOR: Color = Color(0.9, 0.8, 1.0)

var _motor: PlayerMotor
## 身體相對玩家節點的位移（膠囊的中心在半個身高的地方）。
var _body_offset: Vector3 = Vector3.ZERO
var _ghosts: Array[MeshInstance3D] = []
var _ghost_materials: Array[StandardMaterial3D] = []
var _ghost_ages: PackedFloat32Array = []
var _next_ghost: int = 0
var _ghost_timer: float = 0.0
var _flashes: Array[MeshInstance3D] = []
var _flash_materials: Array[StandardMaterial3D] = []
var _flash_ages: PackedFloat32Array = []


## body：玩家的身體（殘影用它的網格與位置）；body_color：身體的顏色。
func setup(motor: PlayerMotor, body: MeshInstance3D, body_color: Color) -> void:
	_motor = motor
	_body_offset = body.position
	var ghost_color: Color = body_color.lerp(Color.WHITE, GHOST_LIGHTEN)
	for k: int in GHOST_POOL:
		var material: StandardMaterial3D = _fade_material(ghost_color)
		_ghosts.append(_instance(body.mesh, material))
		_ghost_materials.append(material)
		_ghost_ages.append(GHOST_LIFE)
	var column: CylinderMesh = CylinderMesh.new()
	column.top_radius = FLASH_RADIUS
	column.bottom_radius = FLASH_RADIUS
	column.height = FLASH_HEIGHT
	for k: int in 2:
		var material: StandardMaterial3D = _fade_material(FLASH_COLOR)
		_flashes.append(_instance(column, material))
		_flash_materials.append(material)
		_flash_ages.append(FLASH_LIFE)


## 剛發動一次閃避（motor.dodge_origin 是起點）。
func trigger(motor: PlayerMotor) -> void:
	if motor.dodge_kind == DodgeRules.KIND_BLINK:
		_flash(0, motor.dodge_origin)
		if motor.position != motor.dodge_origin:
			_flash(1, motor.position)
		AudioManager.cue(SFX_BLINK)
	else:
		_ghost(motor.dodge_origin)
		_ghost_timer = GHOST_INTERVAL
		AudioManager.cue(SFX_DASH)


func sync(delta: float) -> void:
	if delta <= 0.0:
		return
	if _motor.is_dashing():
		_ghost_timer -= delta
		if _ghost_timer <= 0.0:
			_ghost(_motor.position)
			_ghost_timer += GHOST_INTERVAL
	for k: int in _ghosts.size():
		_ghost_ages[k] += delta
		var left: float = 1.0 - _ghost_ages[k] / GHOST_LIFE
		_ghosts[k].visible = left > 0.0
		_ghost_materials[k].albedo_color.a = GHOST_ALPHA * maxf(left, 0.0)
	for k: int in _flashes.size():
		_flash_ages[k] += delta
		var progress: float = _flash_ages[k] / FLASH_LIFE
		_flashes[k].visible = progress < 1.0
		var width: float = lerpf(FLASH_START_SCALE, FLASH_END_SCALE, minf(progress, 1.0))
		_flashes[k].scale = Vector3(width, 1.0, width)
		_flash_materials[k].albedo_color.a = FLASH_ALPHA * maxf(1.0 - progress, 0.0)


## 看得到的殘影數與光柱數（情境用）。
func visible_ghosts() -> int:
	return _count_visible(_ghosts)


func visible_flashes() -> int:
	return _count_visible(_flashes)


func _ghost(point: Vector2) -> void:
	var ghost: MeshInstance3D = _ghosts[_next_ghost]
	ghost.position = Vector3(point.x, 0.0, point.y) + _body_offset
	ghost.visible = true
	_ghost_materials[_next_ghost].albedo_color.a = GHOST_ALPHA
	_ghost_ages[_next_ghost] = 0.0
	_next_ghost = (_next_ghost + 1) % _ghosts.size()


func _flash(index: int, point: Vector2) -> void:
	var flash: MeshInstance3D = _flashes[index]
	flash.position = Vector3(point.x, FLASH_HEIGHT * 0.5, point.y)
	flash.scale = Vector3(FLASH_START_SCALE, 1.0, FLASH_START_SCALE)
	flash.visible = true
	_flash_materials[index].albedo_color.a = FLASH_ALPHA
	_flash_ages[index] = 0.0


func _instance(mesh: Mesh, material: StandardMaterial3D) -> MeshInstance3D:
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.visible = false
	add_child(instance)
	return instance


static func _fade_material(color: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = color
	return material


static func _count_visible(instances: Array[MeshInstance3D]) -> int:
	var count: int = 0
	for instance: MeshInstance3D in instances:
		if instance.visible:
			count += 1
	return count
