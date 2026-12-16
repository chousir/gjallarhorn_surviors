class_name EnemyVat
extends RefCounted
## 一般怪與菁英的正式模型（UV2 VAT，VatAsset）：EnemyView 的第二段。EnemyView 先照灰盒的規則把每隻怪的位置、閃白、
## 狀態旗標寫進實例緩衝區，這裡只對有模型的種類補寫朝向與動畫（custom.w），再依畫出的數量切換怪群低模，
## 並管理屍體（VatCorpses）與貼地圓影（BlobShadows）。
## 預設關閉（enabled），由命令列參數（ArenaModels）或情境在載入場景前打開；關閉時 EnemyView 不建立這個物件。
##
## 每隻的朝向記成單位向量，熱迴圈不用三角函式；出手的那一步播一次攻擊片段；凍結時定格。
## 會隱形的種類（靠近才現身、在霧裡半透明）沒有模型，照灰盒畫：模型的 shader 不挖像素。

const CLIP_IDLE: int = 0
const CLIP_MOVE: int = 1
const CLIP_ATTACK: int = 2
const CLIP_DEATH: int = 3
## custom.w：整數部分 = 片段，小數部分 = 播到哪裡（0～PHASE_MAX）。
const OFFSET_CLIP: int = 15
const PHASE_MAX: float = 0.9999
const STRIDE: int = EnemyView.STRIDE
## 怪物的陰影：csm = 太陽的即時陰影、blob = 貼地圓影、off = 沒有。
const SHADOW_CSM: String = "csm"
const SHADOW_BLOB: String = "blob"
const SHADOW_OFF: String = "off"
## 每秒轉向的比例、移動速度的平方低於這個值時算站著（面向玩家、播待機）。
const TURN_RATE: float = 12.0
const MOVE_SPEED_SQ_EPS: float = 0.0144
## 鑽在地下時往下沉的深度（身高的倍數），與圓影的直徑（碰撞半徑的倍數）。
const BURROW_DEPTH: float = 0.72
const BLOB_SCALE: float = 2.15
## 繪製範圍往外多留的寬度（公尺）：模型的武器比身高高、屍體會沉到地下。
const AABB_MARGIN: float = 3.0

static var enabled: bool = false
## 沒有自己模型的種類借用這個怪物 ID 的（情境與效能測試用；空字串 = 照灰盒畫）。
static var fallback_id: String = ""
static var shadow_mode: String = SHADOW_CSM

## 情境截圖用：固定的片段（-1 = 照常）、播到哪裡、朝向（弧度；NAN = 照常）。
var review_clip: int = -1
var review_phase: float = 0.0
var review_yaw: float = NAN

var _manager: EnemyManager
var _corpses: VatCorpses
var _blobs: BlobShadows = null
var _seen_step: int = -1
## 讀過的模型（怪物 ID → VatAsset；沒有模型的是 null）。
var _loaded: Dictionary[String, VatAsset] = {}
var _cursors: PackedInt32Array = []
## 每種怪一格（沒有模型的種類是 null／0）。
var _assets: Array[VatAsset] = []
var _multimeshes: Array[MultiMesh] = []
var _lod0_meshes: Array[Mesh] = []
var _horde_meshes: Array[Mesh] = []
var _has_model: PackedByteArray = []
var _switches_lod: PackedByteArray = []
var _using_horde: PackedByteArray = []
var _scales: PackedFloat32Array = []
var _blob_sizes: PackedFloat32Array = []
var _inv_strides: PackedFloat32Array = []
var _inv_idle_times: PackedFloat32Array = []
var _attack_times: PackedFloat32Array = []
## 每隻怪一格（EnemyManager 的索引）：記著哪一隻、朝向、循環片段播到哪裡、攻擊片段剩幾秒。
var _uids: PackedInt32Array = []
var _dir_x: PackedFloat32Array = []
var _dir_z: PackedFloat32Array = []
var _phases: PackedFloat32Array = []
var _attack_left: PackedFloat32Array = []


## parent：屍體與圓影掛在它底下；bounds：繪製範圍（同 EnemyView 的 MultiMesh）。
func _init(manager: EnemyManager, parent: Node3D, bounds: AABB) -> void:
	_manager = manager
	_uids.resize(manager.capacity)
	_dir_x.resize(manager.capacity)
	_dir_z.resize(manager.capacity)
	_phases.resize(manager.capacity)
	_attack_left.resize(manager.capacity)
	_corpses = VatCorpses.new(parent, bounds.grow(AABB_MARGIN))
	if shadow_mode == SHADOW_BLOB:
		_blobs = BlobShadows.new(parent, bounds, manager.capacity)


## 依序登記每一種怪。有模型時把 EnemyView 做好的 instance 換成模型（outline = 這個階級的外框，可以是 null），
## buffer 的縮放一起改好，回傳 true。
func add_type(
	monster: Dictionary,
	instance: MultiMeshInstance3D,
	buffer: PackedFloat32Array,
	outline: ShaderMaterial
) -> bool:
	var asset: VatAsset = _asset_for(monster)
	var scale: float = asset.scale_for(float(monster.get("height", 0.0))) if asset != null else 1.0
	_assets.append(asset)
	_multimeshes.append(instance.multimesh)
	_has_model.append(1 if asset != null else 0)
	_switches_lod.append(1 if asset != null and not EliteRoster.is_elite(monster) else 0)
	_using_horde.append(0)
	_cursors.append(0)
	_scales.append(scale)
	_blob_sizes.append(float(monster.get("radius", 0.0)) * BLOB_SCALE)
	_inv_strides.append(1.0 / maxf(asset.move_stride_m * scale, 0.1) if asset != null else 1.0)
	_inv_idle_times.append(1.0 / maxf(asset.idle_dur, 0.1) if asset != null else 1.0)
	_attack_times.append(maxf(asset.attack_dur, 0.01) if asset != null else 1.0)
	_lod0_meshes.append(
		VatAsset.mesh_with_outline(asset.lod0_mesh, outline) if asset != null else null
	)
	_horde_meshes.append(
		VatAsset.mesh_with_outline(asset.horde_mesh, outline) if asset != null else null
	)
	if asset == null:
		return false
	instance.multimesh.mesh = _lod0_meshes[-1]
	instance.multimesh.custom_aabb = instance.multimesh.custom_aabb.grow(AABB_MARGIN)
	instance.cast_shadow = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if shadow_mode == SHADOW_CSM
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	for slot: int in _manager.capacity:
		for offset: int in EnemyView.DIAGONAL_OFFSETS:
			buffer[slot * STRIDE + offset] = scale
	_corpses.add_asset(asset)
	return true


## 這種怪的模型（菁英用本體的），沒有時用 fallback_id 的；頭目與災主（BossView 畫）、會隱形的種類是 null。
func _asset_for(monster: Dictionary) -> VatAsset:
	var rank: String = str(monster.get("rank", "normal"))
	if (
		(rank != "normal" and rank != "elite")
		or float(monster.get(MonsterAbilities.KEY_STEALTH_REVEAL, 0.0)) > 0.0
		or monster.has(MonsterAbilities.KEY_FOG_VEIL)
	):
		return null
	for id: String in [str(monster.get(EliteRoster.KEY_BASE, monster.get("id", ""))), fallback_id]:
		if not _loaded.has(id):
			_loaded[id] = VatAsset.load_asset(id)
		if _loaded[id] != null:
			return _loaded[id]
	return null


## EnemyView.sync 寫完每種怪的 buffers 之後呼叫。delta：這一幀戰鬥前進的時間（停住時 0，動作跟著停）；
## fog：同 EnemyView.fog（藏在霧裡的不畫，EnemyView 沒有給它們位子，這裡也要跳過）。
func sync(
	buffers: Array[PackedFloat32Array], delta: float, player_pos: Vector2, fog: FogPatches
) -> void:
	var hiding: FogPatches = fog if fog != null and fog.hiding() else null
	if _manager.steps != _seen_step:
		_seen_step = _manager.steps
		for index: int in _manager.step_hit_indices:
			if index < _manager.count:
				_attack_left[index] = _attack_times[_manager.types[index]]
		_corpses.add_deaths(_manager, _scales, _assets, hiding)
	_cursors.fill(0)
	if _blobs != null:
		_blobs.begin()
	if review_clip >= 0 or not is_nan(review_yaw):
		_hold_pose(buffers, hiding)
	else:
		_animate(buffers, delta, player_pos, hiding)
	if _blobs != null:
		_blobs.commit()
	_switch_lods()
	_corpses.sync(delta)


func _animate(
	buffers: Array[PackedFloat32Array], delta: float, player_pos: Vector2, hiding: FogPatches
) -> void:
	var positions: PackedVector2Array = _manager.positions
	var velocities: PackedVector2Array = _manager.velocities
	var types: PackedInt32Array = _manager.types
	var uids: PackedInt32Array = _manager.uids
	var status_flags: PackedInt32Array = _manager.statuses.flags
	var turn: float = minf(1.0, TURN_RATE * delta)
	for index: int in _manager.count:
		var type_index: int = types[index]
		if _has_model[type_index] == 0:
			continue
		var position: Vector2 = positions[index]
		if hiding != null and hiding.conceals(position):
			continue
		var velocity: Vector2 = velocities[index]
		var speed_sq: float = velocity.length_squared()
		var moving: bool = speed_sq > MOVE_SPEED_SQ_EPS
		# 面向：移動時朝移動方向，站著時朝玩家；已經站在玩家身上時不轉。
		var facing: Vector2 = velocity if moving else player_pos - position
		var length_sq: float = facing.length_squared()
		var dir_x: float = _dir_x[index]
		var dir_z: float = _dir_z[index]
		if _uids[index] != uids[index]:
			# 這一格換了一隻怪：直接面向目標、從隨機的相位開始。
			_uids[index] = uids[index]
			_phases[index] = fposmod(float(uids[index]) * 0.5069, 1.0)
			_attack_left[index] = 0.0
			dir_x = 0.0
			dir_z = 1.0
			if length_sq > 0.0025:
				dir_x = facing.x / sqrt(length_sq)
				dir_z = facing.y / sqrt(length_sq)
		elif length_sq > 0.0025:
			var inverse: float = 1.0 / sqrt(length_sq)
			dir_x += (facing.x * inverse - dir_x) * turn
			dir_z += (facing.y * inverse - dir_z) * turn
			# 一階近似的正規化，省一次開根號。
			var fix: float = 1.5 - 0.5 * (dir_x * dir_x + dir_z * dir_z)
			dir_x *= fix
			dir_z *= fix
		_dir_x[index] = dir_x
		_dir_z[index] = dir_z
		var clip: float = _phases[index]
		if _attack_left[index] > 0.0:
			var left: float = maxf(0.0, _attack_left[index] - delta)
			_attack_left[index] = left
			clip = CLIP_ATTACK + minf(1.0 - left / _attack_times[type_index], PHASE_MAX)
		else:
			if (status_flags[index] & EnemyStatuses.FLAG_FREEZE) == 0:
				clip += (
					sqrt(speed_sq) * _inv_strides[type_index] * delta
					if moving
					else _inv_idle_times[type_index] * delta
				)
				clip -= floorf(clip)
				_phases[index] = clip
			clip = (CLIP_MOVE if moving else CLIP_IDLE) + minf(clip, PHASE_MAX)
		_write(buffers[type_index], type_index, dir_x, dir_z, clip)
		if _blobs != null and _manager.abilities.hidden[index] == 0:
			_blobs.add(position, _blob_sizes[type_index])


## 情境截圖用：全部停在 review_clip 的 review_phase、朝 review_yaw（沒指定時朝 +Z）。
func _hold_pose(buffers: Array[PackedFloat32Array], hiding: FogPatches) -> void:
	var yaw: float = 0.0 if is_nan(review_yaw) else review_yaw
	var clip: float = float(maxi(0, review_clip)) + clampf(review_phase, 0.0, PHASE_MAX)
	for index: int in _manager.count:
		var type_index: int = _manager.types[index]
		var position: Vector2 = _manager.positions[index]
		if _has_model[type_index] == 0 or (hiding != null and hiding.conceals(position)):
			continue
		_write(buffers[type_index], type_index, sin(yaw), cos(yaw), clip)
		if _blobs != null:
			_blobs.add(position, _blob_sizes[type_index])


## 寫這種怪的下一個實例：繞 Y 軸的旋轉 × 縮放、片段。
func _write(
	buffer: PackedFloat32Array, type_index: int, dir_x: float, dir_z: float, clip: float
) -> void:
	var base: int = _cursors[type_index] * STRIDE
	_cursors[type_index] += 1
	var scale: float = _scales[type_index]
	buffer[base] = dir_z * scale
	buffer[base + 2] = dir_x * scale
	buffer[base + 5] = scale
	buffer[base + 8] = -dir_x * scale
	buffer[base + 10] = dir_z * scale
	buffer[base + OFFSET_CLIP] = clip


## 畫出的模型總數到了門檻時，一般怪換成怪群低模（菁英不換）。
func _switch_lods() -> void:
	var shown: int = 0
	for amount: int in _cursors:
		shown += amount
	for type_index: int in _assets.size():
		if _switches_lod[type_index] == 0:
			continue
		var horde: int = 1 if shown >= _assets[type_index].horde_threshold else 0
		if horde == _using_horde[type_index]:
			continue
		_using_horde[type_index] = horde
		_multimeshes[type_index].mesh = (
			_horde_meshes[type_index] if horde != 0 else _lod0_meshes[type_index]
		)


## 這種怪是不是用模型畫（情境與測試用，以下同）。
func has_model(type_index: int) -> bool:
	return _has_model[type_index] != 0


## 這種怪的模型資產；沒有模型時 null。
func asset_of(type_index: int) -> VatAsset:
	return _assets[type_index]


## 這種怪的模型縮放倍率；沒有模型時 1。
func scale_of(type_index: int) -> float:
	return _scales[type_index]


## 這種怪現在是不是換成怪群低模。
func uses_horde_lod(type_index: int) -> bool:
	return _using_horde[type_index] != 0


## 場上正在播死亡動畫、還沒消失的屍體數量。
func corpse_count() -> int:
	return _corpses.active_count()
