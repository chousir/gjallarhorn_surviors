class_name EnemyView
extends Node3D
## 把 EnemyManager 的怪物畫出來（04-architecture.md 第 5 節）：每種怪一個 MultiMeshInstance3D，
## 不為每隻怪建立節點。灰盒階段是依種類上色的膠囊，體型取自 data/monsters/ 的 radius／height。
##
## 每幀把所有怪依種類填進各自的實例緩衝區（Godot 4.7.2 的格式：每個實例 16 個 float，
## 前 12 個是 3×4 的變換矩陣，逐列排列，所以位移在第 3、7、11 個；後 4 個是 custom data），
## 再整塊交給 MultiMesh。旋轉與縮放固定不變，所以每隻怪每幀只需要改寫位置與閃白三個數字。
## 鑽地的怪在地下時往下沉，只露出頂端（像土堆）；會隱形的怪用隱形版 shader，隱形中只畫一部分像素。
## 有局部濃霧（fog）時，藏在霧裡的一般怪與菁英不畫（FogPatches.conceals；頭目與災主照畫）。

const SHADER: Shader = preload("res://game/enemies/enemy_greybox.gdshader")
## 菁英的黃色外框（05-art-direction.md 的灰盒色碼：同色加大 + 黃色外框光）：第二道材質，
## 把模型沿法線放大一點、只畫背面。只有菁英的種類有這道材質。
const OUTLINE_SHADER: Shader = preload("res://game/enemies/enemy_elite_outline.gdshader")
const STEALTH_SHADER: Shader = preload("res://game/enemies/enemy_stealth.gdshader")
## 每個實例在緩衝區佔幾個 float，以及其中各欄位的位置。
const STRIDE: int = 16
const OFFSET_X: int = 3
const OFFSET_Y: int = 7
const OFFSET_Z: int = 11
const OFFSET_FLASH: int = 12
## custom.y：異常狀態旗標（EnemyStatuses.FLAG_* 的組合），shader 依旗標上色。
const OFFSET_STATUS: int = 13
## custom.z：隱形中（隱形版 shader 讀）。
const OFFSET_CONCEAL: int = 14
## 鑽在地下時露出地面的高度（身體半徑的倍數）。
const BURROW_SHOW: float = 0.6
## 變換矩陣對角線（縮放為 1）的位置。
const DIAGONAL_OFFSETS: PackedInt32Array = [0, 5, 10]

## 灰燼原野的局部濃霧（沒有時 null）：藏在霧裡的一般怪與菁英不畫。
var fog: FogPatches = null

var _manager: EnemyManager
var _multimeshes: Array[MultiMesh] = []
var _buffers: Array[PackedFloat32Array] = []
var _cursors: PackedInt32Array = []
var _inv_flash_time: float = 0.0
## 每種怪：平常的膠囊中心高度、鑽在地下時的中心高度（不會鑽地的同平常）、是否會隱形。
var _center_heights: PackedFloat32Array = []
var _sunk_heights: PackedFloat32Array = []
var _stealthy: PackedByteArray = []
## 每種怪：會不會被濃霧藏住（一般怪與菁英 1，頭目與災主 0）。
var _concealable: PackedByteArray = []


## monsters：data/monsters/ 的怪物清單（順序須與 EnemyManager 相同）；bounds：地圖範圍。
func setup(manager: EnemyManager, monsters: Array[Dictionary], bounds: Rect2) -> void:
	_manager = manager
	_inv_flash_time = 1.0 / manager.hit_flash_time if manager.hit_flash_time > 0.0 else 0.0
	_cursors.resize(monsters.size())
	var max_height: float = 0.0
	for monster: Dictionary in monsters:
		max_height = maxf(max_height, float(monster.get("height", 0.0)))
	# 實例會散佈在整張地圖上；直接給定範圍，引擎就不必每幀重算包圍盒。
	var aabb: AABB = AABB(
		Vector3(bounds.position.x, 0.0, bounds.position.y),
		Vector3(bounds.size.x, max_height, bounds.size.y)
	)
	for monster: Dictionary in monsters:
		_add_type(monster, aabb)
	for rank: int in manager.type_rank:
		_concealable.append(1 if rank < EnemyManager.RANK_MINIBOSS else 0)


## 每幀在 EnemyManager.step 之後呼叫：把怪物的位置與閃白寫進各種類的實例緩衝區。
func sync() -> void:
	_cursors.fill(0)
	var positions: PackedVector2Array = _manager.positions
	var types: PackedInt32Array = _manager.types
	var flash_timers: PackedFloat32Array = _manager.flash_timers
	var status_flags: PackedInt32Array = _manager.statuses.flags
	var hidden: PackedByteArray = _manager.abilities.hidden
	var fogged: bool = fog != null and fog.hiding()
	for index: int in _manager.count:
		var type_index: int = types[index]
		var position: Vector2 = positions[index]
		if fogged and _concealable[type_index] != 0 and fog.conceals(position):
			continue
		var buffer: PackedFloat32Array = _buffers[type_index]
		var base: int = _cursors[type_index] * STRIDE
		_cursors[type_index] += 1
		buffer[base + OFFSET_X] = position.x
		buffer[base + OFFSET_Z] = position.y
		buffer[base + OFFSET_FLASH] = flash_timers[index] * _inv_flash_time
		buffer[base + OFFSET_STATUS] = float(status_flags[index])
		var concealed: bool = hidden[index] != 0
		buffer[base + OFFSET_Y] = (
			_sunk_heights[type_index] if concealed else _center_heights[type_index]
		)
		buffer[base + OFFSET_CONCEAL] = 1.0 if concealed and _stealthy[type_index] != 0 else 0.0
	for type_index: int in _multimeshes.size():
		var multimesh: MultiMesh = _multimeshes[type_index]
		if _cursors[type_index] > 0:
			multimesh.buffer = _buffers[type_index]
		multimesh.visible_instance_count = _cursors[type_index]


## 某一種怪目前畫出幾個實例（測試與情境用）。
func visible_count(type_index: int) -> int:
	return _multimeshes[type_index].visible_instance_count


func _add_type(monster: Dictionary, aabb: AABB) -> void:
	var height: float = float(monster.get("height", 0.0))
	var radius: float = float(monster.get("radius", 0.0))
	var mesh: CapsuleMesh = CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	var burrows: bool = str((monster.get("move", {}) as Dictionary).get("id", "")) == "burrow"
	var stealthy: bool = float(monster.get(MonsterAbilities.KEY_STEALTH_REVEAL, 0.0)) > 0.0
	_center_heights.append(height * 0.5)
	_sunk_heights.append(radius * BURROW_SHOW - height * 0.5 if burrows else height * 0.5)
	_stealthy.append(1 if stealthy else 0)
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = STEALTH_SHADER if stealthy else SHADER
	material.set_shader_parameter(&"base_color", Color(str(monster.get("greybox_color", ""))))
	if EliteRoster.is_elite(monster):
		var outline: ShaderMaterial = ShaderMaterial.new()
		outline.shader = OUTLINE_SHADER
		material.next_pass = outline
	mesh.material = material
	var multimesh: MultiMesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = mesh
	multimesh.instance_count = _manager.capacity
	multimesh.visible_instance_count = 0
	multimesh.custom_aabb = aabb
	# 緩衝區先填好不會變的部分：縮放為 1、膠囊中心在半高處。
	var buffer: PackedFloat32Array = []
	buffer.resize(_manager.capacity * STRIDE)
	for slot: int in _manager.capacity:
		var base: int = slot * STRIDE
		for offset: int in DIAGONAL_OFFSETS:
			buffer[base + offset] = 1.0
		buffer[base + OFFSET_Y] = height * 0.5
	var instance: MultiMeshInstance3D = MultiMeshInstance3D.new()
	instance.name = str(monster.get("id", "enemy"))
	instance.multimesh = multimesh
	add_child(instance)
	_multimeshes.append(multimesh)
	_buffers.append(buffer)
