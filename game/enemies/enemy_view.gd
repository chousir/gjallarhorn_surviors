class_name EnemyView
extends Node3D
## 把 EnemyManager 的怪物畫出來（04-architecture.md 第 5 節）：每種怪一個 MultiMeshInstance3D，
## 不為每隻怪建立節點。灰盒階段是依種類上色的膠囊，體型取自 data/monsters/ 的 radius／height。
##
## 每幀把所有怪依種類填進各自的實例緩衝區（Godot 4.7.2 的格式：每個實例 16 個 float，
## 前 12 個是 3×4 的變換矩陣，逐列排列，所以位移在第 3、7、11 個；後 4 個是 custom data），
## 再整塊交給 MultiMesh。旋轉與縮放固定不變，所以每隻怪每幀只需要改寫位置與閃白三個數字。
## 鑽地的怪在地下時往下沉，只露出頂端（像土堆）；會隱形的怪用隱形版 shader，隱形中只畫一部分像素。
## 特性 fog_veil 的怪也用隱形版 shader：在霧裡時（EnemyManager.veiled）畫成半透明（畫的像素比隱形多）。
## 有局部濃霧（fog）時，藏在霧裡的一般怪與菁英不畫（FogPatches.conceals；頭目與災主照畫）。
## 菁英、頭目、災主多一道外框材質（顏色、寬度、脈動依階級，data/engine/appearance.json 的 enemy_outline）；
## 正在出招預備時，狀態旗標多一個 FLAG_WINDUP，外框變亮變粗；頭目與災主預備時身體另外縮放脈動
## （1 ～ windup_scale，週期 windup_pulse_period 秒，從 1 開始）。頭目換階段站定演出時旗標多一個
## FLAG_TRANSITION，外框往 transition_color 強烈閃爍、更粗。
##
## 正式模型（階段 7，預設關閉）：一般怪與菁英由 vat 把同一個緩衝區補上朝向與動畫、網格換成模型；
## 頭目與災主由 BossView 用骨架模型畫，這裡照算、只是不顯示。

const SHADER: Shader = preload("res://game/enemies/enemy_greybox.gdshader")
## 外框（05-art-direction.md 的灰盒色碼）：第二道材質，把模型沿法線放大一點、只畫背面。
const OUTLINE_SHADER: Shader = preload("res://game/enemies/enemy_outline.gdshader")
const STEALTH_SHADER: Shader = preload("res://game/enemies/enemy_stealth.gdshader")
## 每個實例在緩衝區佔幾個 float，以及其中各欄位的位置。
const STRIDE: int = 16
const OFFSET_X: int = 3
const OFFSET_Y: int = 7
const OFFSET_Z: int = 11
const OFFSET_FLASH: int = 12
## custom.y：異常狀態旗標（EnemyStatuses.FLAG_* 的組合），shader 依旗標上色。
const OFFSET_STATUS: int = 13
## 寫進 custom.y 的額外位元：正在出招預備（外框 shader 讀）。不和 EnemyStatuses.FLAG_* 重疊。
const FLAG_WINDUP: int = 512
## 頭目換階段的站定演出（外框 shader 讀）。
const FLAG_TRANSITION: int = 1024
## custom.y 從第 16 個位元起是顯示中的持續傷害的層數（shader 依層數調深淺）。
const STACK_SHIFT: int = 16
const DOT_MASK: int = (
	EnemyStatuses.FLAG_BURN
	| EnemyStatuses.FLAG_BLEED
	| EnemyStatuses.FLAG_POISON
	| EnemyStatuses.FLAG_FROSTBITE
)

## appearance.json 裡外框設定的鍵。
const OUTLINE_KEY: String = "enemy_outline"
## custom.z：隱形中 CONCEAL_STEALTH、在霧裡半透明 CONCEAL_VEIL、平常 0（隱形版 shader 讀）。
const OFFSET_CONCEAL: int = 14
const CONCEAL_STEALTH: float = 1.0
const CONCEAL_VEIL: float = 0.5
## 鑽在地下時露出地面的高度（身體半徑的倍數）。
const BURROW_SHOW: float = 0.6
## 變換矩陣對角線（縮放為 1）的位置。
const DIAGONAL_OFFSETS: PackedInt32Array = [0, 5, 10]
## 火盆菁英頭上的火冠（M-47.2）：一圈火舌的半徑、每根的大小、根數、離頭頂多高、顏色與光。
const CROWN_RADIUS: float = 0.45
const CROWN_TONGUE: Vector2 = Vector2(0.14, 0.5)
const CROWN_TONGUES: int = 6
const CROWN_GAP: float = 0.25
const CROWN_COLOR: Color = Color(1.0, 0.5, 0.1)
const CROWN_LIGHT_ENERGY: float = 1.5
const CROWN_LIGHT_RANGE: float = 5.0

## 灰燼原野的局部濃霧（沒有時 null）：藏在霧裡的一般怪與菁英不畫。
var fog: FogPatches = null
## 生成導演（沒有時 null）：頭目與災主的出招預備從它的 bosses 取得。
var director: SpawnDirector = null
## 火冠戴在哪一隻（EventDirector.brazier_elite_uid；0 = 沒有）；情境用。
var crown_index: int = EnemyManager.NONE
## 一般怪與菁英的正式模型；null = 全部照灰盒畫（EnemyVat.enabled 沒開時）。
var vat: EnemyVat = null
var _crown: Node3D

var _manager: EnemyManager
var _instances: Array[MultiMeshInstance3D] = []
var _multimeshes: Array[MultiMesh] = []
var _buffers: Array[PackedFloat32Array] = []
var _cursors: PackedInt32Array = []
var _inv_flash_time: float = 0.0
## 每種怪：平常的膠囊中心高度、鑽在地下時的中心高度（不會鑽地的同平常）、是否會隱形、
## 是否有 fog_veil。
var _center_heights: PackedFloat32Array = []
var _sunk_heights: PackedFloat32Array = []
var _stealthy: PackedByteArray = []
var _veils: PackedByteArray = []
## 每種怪：會不會被濃霧藏住（一般怪與菁英 1，頭目與災主 0）。
var _concealable: PackedByteArray = []
## 每種怪：有沒有外框（有才檢查出招預備）。
var _outlined: PackedByteArray = []
## 每種怪的外框材質（沒有外框時 null；測試用）。
var _outlines: Array[ShaderMaterial] = []
## 這一幀正在出招預備的頭目與災主（EnemyManager 的索引）。
var _windup_bosses: PackedInt32Array = []
## 這一幀頭目與災主的額外旗標與身體縮放（EnemyManager 的索引 → 值；沒有的是 0 與 1）。
var _boss_flags: Dictionary[int, int] = {}
var _boss_scales: Dictionary[int, float] = {}
## 預備時身體縮放的上限與週期（appearance.json 的 enemy_outline）。
var _windup_scale: float = 1.0
var _windup_pulse_period: float = 0.0
## 每種怪的高度（縮放時讓腳維持在地面）。
var _heights: PackedFloat32Array = []


## monsters：data/monsters/ 的怪物清單（順序須與 EnemyManager 相同）；bounds：地圖範圍。
## outline_config：appearance.json 的 enemy_outline（預設讀 GameData）。
func setup(
	manager: EnemyManager,
	monsters: Array[Dictionary],
	bounds: Rect2,
	outline_config: Dictionary = GameData.appearance.get(OUTLINE_KEY, {})
) -> void:
	_manager = manager
	_windup_scale = float(outline_config.get("windup_scale", 1.0))
	_windup_pulse_period = float(outline_config.get("windup_pulse_period", 0.0))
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
	if EnemyVat.enabled:
		vat = EnemyVat.new(manager, self, aabb)
	for monster: Dictionary in monsters:
		_add_type(monster, aabb, outline_config)
	for rank: int in manager.type_rank:
		_concealable.append(1 if rank < EnemyManager.RANK_MINIBOSS else 0)
	_crown = _make_crown()
	add_child(_crown)


## 每幀在 EnemyManager.step 之後呼叫：把怪物的位置與閃白寫進各種類的實例緩衝區。
## delta（這一幀戰鬥前進的時間）與 player_pos 只有正式模型用：動畫與朝向。
func sync(delta: float = 0.0, player_pos: Vector2 = Vector2.ZERO) -> void:
	_cursors.fill(0)
	var positions: PackedVector2Array = _manager.positions
	var types: PackedInt32Array = _manager.types
	var flash_timers: PackedFloat32Array = _manager.flash_timers
	var status_flags: PackedInt32Array = _manager.statuses.flags
	var dot_stacks: PackedInt32Array = _manager.statuses.dot_stacks
	var hidden: PackedByteArray = _manager.abilities.hidden
	var veiled: PackedByteArray = _manager.veiled
	var fogged: bool = fog != null and fog.hiding()
	var casts: Array[MonsterCast] = _manager.abilities.casts
	_collect_windup_bosses()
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
		var flags: int = status_flags[index]
		if (flags & DOT_MASK) != 0:
			# 顯示中的那一系，順序同 shader 的上色：燃燒 > 凋零 > 流血 > 凍傷。
			var kind: int = EnemyStatuses.Dot.FROSTBITE
			if (flags & EnemyStatuses.FLAG_BURN) != 0:
				kind = EnemyStatuses.Dot.BURN
			elif (flags & EnemyStatuses.FLAG_POISON) != 0:
				kind = EnemyStatuses.Dot.POISON
			elif (flags & EnemyStatuses.FLAG_BLEED) != 0:
				kind = EnemyStatuses.Dot.BLEED
			flags |= dot_stacks[index * EnemyStatuses.DOT_KINDS + kind] << STACK_SHIFT
		var scale: float = 1.0
		if _outlined[type_index] != 0:
			var cast: MonsterCast = casts[index]
			if (cast != null and cast.active) or _windup_bosses.has(index):
				flags |= FLAG_WINDUP
			flags |= _boss_flags.get(index, 0)
			scale = _boss_scales.get(index, 1.0)
			# 實例每幀依序重新排，有外框的種類每個實例都要寫縮放（不然會沿用上一隻的）。
			for offset: int in DIAGONAL_OFFSETS:
				buffer[base + offset] = scale
		buffer[base + OFFSET_STATUS] = float(flags)
		var concealed: bool = hidden[index] != 0
		buffer[base + OFFSET_Y] = (
			_sunk_heights[type_index]
			if concealed
			else _center_heights[type_index] + (scale - 1.0) * _heights[type_index] * 0.5
		)
		var conceal: float = 0.0
		if concealed and _stealthy[type_index] != 0:
			conceal = CONCEAL_STEALTH
		elif _veils[type_index] != 0 and veiled[index] != 0:
			conceal = CONCEAL_VEIL
		buffer[base + OFFSET_CONCEAL] = conceal
	if vat != null:
		vat.sync(_buffers, delta, player_pos, fog)
	for type_index: int in _multimeshes.size():
		var multimesh: MultiMesh = _multimeshes[type_index]
		if _cursors[type_index] > 0:
			multimesh.buffer = _buffers[type_index]
		multimesh.visible_instance_count = _cursors[type_index]
	_sync_crown()


func _sync_crown() -> void:
	var uid: int = director.events.brazier_elite_uid if director != null else 0
	crown_index = _manager.index_of_uid(uid)
	_crown.visible = crown_index != EnemyManager.NONE
	if not _crown.visible:
		return
	var at: Vector2 = _manager.positions[crown_index]
	var top: float = _heights[_manager.types[crown_index]]
	_crown.position = Vector3(at.x, top + CROWN_GAP, at.y)
	_crown.rotation.y += get_process_delta_time()


func _make_crown() -> Node3D:
	var crown: Node3D = Node3D.new()
	crown.name = "BrazierCrown"
	crown.visible = false
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = 0.0
	mesh.bottom_radius = CROWN_TONGUE.x
	mesh.height = CROWN_TONGUE.y
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = CROWN_COLOR
	for k: int in CROWN_TONGUES:
		var tongue: MeshInstance3D = MeshInstance3D.new()
		tongue.mesh = mesh
		tongue.material_override = material
		tongue.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var angle: float = TAU * float(k) / float(CROWN_TONGUES)
		tongue.position = Vector3(cos(angle), 0.0, sin(angle)) * CROWN_RADIUS
		tongue.position.y = CROWN_TONGUE.y * 0.5
		crown.add_child(tongue)
	var light: OmniLight3D = OmniLight3D.new()
	light.light_color = CROWN_COLOR
	light.light_energy = CROWN_LIGHT_ENERGY
	light.omni_range = CROWN_LIGHT_RANGE
	light.position = Vector3(0.0, CROWN_TONGUE.y, 0.0)
	crown.add_child(light)
	return crown


## 某一種怪目前畫出幾個實例（測試與情境用）。
func visible_count(type_index: int) -> int:
	return _multimeshes[type_index].visible_instance_count


## 這種怪是不是由這裡顯示（頭目與災主有骨架模型時由 BossView 畫；測試與情境用）。
func draws_type(type_index: int) -> bool:
	return _instances[type_index].visible


## 某一種怪第 slot 個畫出的實例寫進 custom.y 的旗標（測試與情境用）。
func instance_flags(type_index: int, slot: int) -> int:
	return int(_buffers[type_index][slot * STRIDE + OFFSET_STATUS])


## 某一種怪第 slot 個畫出的實例寫進 custom.z 的值（CONCEAL_*；測試與情境用）。
func instance_conceal(type_index: int, slot: int) -> float:
	return _buffers[type_index][slot * STRIDE + OFFSET_CONCEAL]


## 某一種怪第 slot 個畫出的實例的縮放（測試與情境用）。
func instance_scale(type_index: int, slot: int) -> float:
	return _buffers[type_index][slot * STRIDE]


## 預備了 elapsed 秒的身體縮放。
func windup_scale_at(elapsed: float) -> float:
	if _windup_pulse_period <= 0.0:
		return 1.0
	var wave: float = 0.5 - 0.5 * cos(TAU * elapsed / _windup_pulse_period)
	return 1.0 + (_windup_scale - 1.0) * wave


## 某一種怪的外框材質（沒有外框時 null；測試與情境用）。
func outline_material(type_index: int) -> ShaderMaterial:
	return _outlines[type_index]


func _collect_windup_bosses() -> void:
	_windup_bosses.clear()
	_boss_flags.clear()
	_boss_scales.clear()
	if director == null:
		return
	for boss: BossController in director.bosses:
		var index: int = boss.index_in(_manager)
		if index == EnemyManager.NONE:
			continue
		if boss.state == BossController.STATE_WINDUP:
			_windup_bosses.append(index)
			_boss_scales[index] = windup_scale_at(boss.windup_elapsed())
		elif boss.is_transitioning():
			_boss_flags[index] = FLAG_TRANSITION


func _add_type(monster: Dictionary, aabb: AABB, outline_config: Dictionary) -> void:
	var height: float = float(monster.get("height", 0.0))
	var radius: float = float(monster.get("radius", 0.0))
	var mesh: CapsuleMesh = CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	var burrows: bool = str((monster.get("move", {}) as Dictionary).get("id", "")) == "burrow"
	var stealthy: bool = float(monster.get(MonsterAbilities.KEY_STEALTH_REVEAL, 0.0)) > 0.0
	var veils: bool = monster.has(MonsterAbilities.KEY_FOG_VEIL)
	_center_heights.append(height * 0.5)
	_heights.append(height)
	_sunk_heights.append(radius * BURROW_SHOW - height * 0.5 if burrows else height * 0.5)
	_stealthy.append(1 if stealthy else 0)
	_veils.append(1 if veils else 0)
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = STEALTH_SHADER if stealthy or veils else SHADER
	material.set_shader_parameter(&"base_color", Color(str(monster.get("greybox_color", ""))))
	material.set_shader_parameter(&"max_stacks", float(_manager.statuses.max_stacks))
	var outline: ShaderMaterial = _outline_for(str(monster.get("rank", "")), outline_config)
	material.next_pass = outline
	_outlines.append(outline)
	_outlined.append(1 if outline != null else 0)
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
	instance.visible = BossView.asset_id_of(monster).is_empty()
	add_child(instance)
	_instances.append(instance)
	_multimeshes.append(multimesh)
	_buffers.append(buffer)
	if vat != null and vat.add_type(monster, instance, buffer, outline):
		# 模型的原點在腳底（膠囊在中心）。
		_center_heights[-1] = 0.0
		_sunk_heights[-1] = -height * EnemyVat.BURROW_DEPTH if burrows else 0.0


## 這個階級的外框材質；設定裡沒有這個階級時 null（不畫外框）。
static func _outline_for(rank: String, config: Dictionary) -> ShaderMaterial:
	var ranks: Dictionary = config.get("ranks", {})
	if not ranks.has(rank):
		return null
	var entry: Dictionary = ranks[rank]
	var outline: ShaderMaterial = ShaderMaterial.new()
	outline.shader = OUTLINE_SHADER
	outline.set_shader_parameter(&"outline_color", Color(str(entry.get("color", "ffffff"))))
	outline.set_shader_parameter(&"width", float(entry.get("width", 0.0)))
	outline.set_shader_parameter(&"pulse_min", float(entry.get("pulse_min", 1.0)))
	outline.set_shader_parameter(&"pulse_period", float(entry.get("pulse_period", 0.0)))
	outline.set_shader_parameter(&"windup_color", Color(str(config.get("windup_color", "ffffff"))))
	outline.set_shader_parameter(&"windup_mix", float(config.get("windup_mix", 0.0)))
	outline.set_shader_parameter(
		&"windup_width_scale", float(config.get("windup_width_scale", 1.0))
	)
	outline.set_shader_parameter(
		&"transition_color", Color(str(config.get("transition_color", "ffffff")))
	)
	outline.set_shader_parameter(
		&"transition_period", float(config.get("transition_flash_period", 0.0))
	)
	outline.set_shader_parameter(
		&"transition_width_scale", float(config.get("transition_width_scale", 1.0))
	)
	return outline
