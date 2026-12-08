class_name EnemyView
extends Node3D
## 把 EnemyManager 的怪物畫出來（04-architecture.md 第 5 節）：每種怪一個 MultiMeshInstance3D，
## 不為每隻怪建立節點。灰盒種類畫膠囊；已備妥 UV2 VAT 資產的種類在啟用 VAT 模式時以正式 3D
## MultiMesh + UV2 VAT 繪製（含怪群低模自動切換、零三角函式平滑面向、死亡屍體池與陰影策略切換）。
##
## 實例緩衝區格式（Godot 4.7.2，每個實例 16 個 float）：
## - 0..11：3×4 變換矩陣（逐列排列，位移在第 3、7、11 個）
## - 12（custom.x）：受擊閃白（0..1）
## - 13（custom.y）：異常狀態旗標（EnemyStatuses.FLAG_*）
## - 14（custom.z）：隱形旗標（隱形版 shader 讀）
## - 15（custom.w）：VAT 片段與相位（floor = clip_id 0..3，fract = phase 0..0.9999）

const SHADER: Shader = preload("res://game/enemies/enemy_greybox.gdshader")
const OUTLINE_SHADER: Shader = preload("res://game/enemies/enemy_elite_outline.gdshader")
const STEALTH_SHADER: Shader = preload("res://game/enemies/enemy_stealth.gdshader")
const VAT_SHADER: Shader = preload("res://game/enemies/enemy_vat.gdshader")
const VAT_OUTLINE_SHADER: Shader = preload("res://game/enemies/enemy_vat_elite_outline.gdshader")
const BLOB_SHADOW_SHADER: Shader = preload("res://game/enemies/enemy_blob_shadow.gdshader")

const STRIDE: int = 16
const OFFSET_X: int = 3
const OFFSET_Y: int = 7
const OFFSET_Z: int = 11
const OFFSET_FLASH: int = 12
const OFFSET_STATUS: int = 13
const OFFSET_CONCEAL: int = 14
const OFFSET_VAT: int = 15
const BURROW_SHOW: float = 0.6
const DIAGONAL_OFFSETS: PackedInt32Array = [0, 5, 10]

const CLIP_IDLE: int = 0
const CLIP_MOVE: int = 1
const CLIP_ATTACK: int = 2
const CLIP_DEATH: int = 3
## 異常狀態凍結位元（同 EnemyStatuses.FLAG_FREEZE），凍結時定格動畫。
const FLAG_FREEZE: int = 16
const TURN_RATE: float = 12.0
const MOVE_SPEED_SQ_EPS: float = 0.0144
const BLOB_SHADOW_Y: float = 0.02
const CORPSE_SINK_DEPTH: float = 0.75

## 怪物陰影策略：csm（實時方向光陰影）、blob（MultiMesh 貼地圓影）、off（關閉投射陰影）。
const SHADOW_CSM: String = "csm"
const SHADOW_BLOB: String = "blob"
const SHADOW_OFF: String = "off"

## VAT 模型搜尋目錄（優先正式目錄，其次首筆驗收目錄）。
const VAT_SEARCH_DIRS: PackedStringArray = [
	"res://assets/models/monsters/",
	"res://assets/models/review/monsters/",
]

## 現有地圖資料中的怪物 ID 對應至正式 3D 資產 ID。
const VAT_ID_ALIASES: Dictionary = {
	"mob_ash_wolf": "mob_charred_hound",
	"mob_toad": "mob_ash_crawler",
	"mob_raven": "mob_scorched_raven",
	"mob_draugr_archer": "mob_ember_hurler",
	"mob_twig": "mob_charred_walker",
}

## 命令列或情境開關：啟用正式 VAT 怪物、指定未建模型種類的備援 VAT ID、指定陰影策略。
static var vat_enabled: bool = false
static var vat_fallback_id: String = ""
static var shadow_mode: String = SHADOW_CSM

## 情境截圖用：強制鎖定 VAT 動畫片段與相位（< 0 表示關閉覆寫）。
var review_clip_override: int = -1
var review_phase_override: float = 0.0
var review_yaw_override: float = NAN

var _manager: EnemyManager
var _multimeshes: Array[MultiMesh] = []
var _instances: Array[MultiMeshInstance3D] = []
var _buffers: Array[PackedFloat32Array] = []
var _cursors: PackedInt32Array = []
var _inv_flash_time: float = 0.0
var _center_heights: PackedFloat32Array = []
var _sunk_heights: PackedFloat32Array = []
var _stealthy: PackedByteArray = []
var _has_any_vat: bool = false
var _all_normal_vat: bool = false

## VAT 相關平鋪陣列（避免 600 隻熱迴圈解參考 RefCounted 與重複除法）。
var _is_vat: PackedByteArray = []
var _is_elite: PackedByteArray = []
var _handled_by_boss: PackedByteArray = []
var _using_horde: PackedByteArray = []
var _vat_scales: PackedFloat32Array = []
var _vat_radii: PackedFloat32Array = []
var _type_inv_stride: PackedFloat32Array = []
var _type_inv_idle_dur: PackedFloat32Array = []
var _type_attack_dur: PackedFloat32Array = []
var _type_inv_attack_dur: PackedFloat32Array = []
var _type_step_stride: PackedFloat32Array = []
var _type_step_idle: PackedFloat32Array = []
var _vat_assets: Array[VatAsset] = []
var _vat_lod0_meshes: Array[Mesh] = []
var _vat_horde_meshes: Array[Mesh] = []
var _asset_cache: Dictionary[String, VatAsset] = {}
var _corpse_pools: Dictionary[String, CorpsePool] = {}

## 每隻活怪的呈現狀態（以單位向量 dir_x/dir_z 記朝向，熱迴圈零三角函式）。
var _slot_uids: PackedInt32Array = []
var _slot_dir_x: PackedFloat32Array = []
var _slot_dir_z: PackedFloat32Array = []
var _slot_phase: PackedFloat32Array = []
var _slot_attack_t: PackedFloat32Array = []

## 怪群貼地圓影池（僅 shadow_mode == SHADOW_BLOB 時建立）。
var _blob_multimesh: MultiMesh = null
var _blob_instance: MultiMeshInstance3D = null
var _blob_buffer: PackedFloat32Array = []


## 檢查指定怪物 ID 的 VAT 資產是否存在。
static func vat_asset_dir(monster_id: String) -> String:
	if monster_id.is_empty():
		return ""
	for root: String in VAT_SEARCH_DIRS:
		var dir: String = root + monster_id + "/"
		if FileAccess.file_exists(dir + monster_id + "_vat.meta.json"):
			return dir
	return ""


## monsters：data/monsters/ 的怪物清單（順序須與 EnemyManager 相同）；bounds：地圖範圍。
func setup(manager: EnemyManager, monsters: Array[Dictionary], bounds: Rect2) -> void:
	_manager = manager
	_inv_flash_time = 1.0 / manager.hit_flash_time if manager.hit_flash_time > 0.0 else 0.0
	_cursors.resize(monsters.size())
	_slot_uids.resize(manager.capacity)
	_slot_uids.fill(0)
	_slot_dir_x.resize(manager.capacity)
	_slot_dir_x.fill(0.0)
	_slot_dir_z.resize(manager.capacity)
	_slot_dir_z.fill(1.0)
	_slot_phase.resize(manager.capacity)
	_slot_phase.fill(0.0)
	_slot_attack_t.resize(manager.capacity)
	_slot_attack_t.fill(0.0)

	var max_height: float = 0.0
	for monster: Dictionary in monsters:
		max_height = maxf(max_height, float(monster.get("height", 0.0)))
	var aabb: AABB = AABB(
		Vector3(bounds.position.x, -1.0, bounds.position.y),
		Vector3(bounds.size.x, max_height * 2.5 + 3.0, bounds.size.y)
	)
	var vat_count: int = 0
	for monster: Dictionary in monsters:
		if _add_type(monster, aabb):
			vat_count += 1
	_has_any_vat = vat_count > 0
	_all_normal_vat = vat_count == monsters.size() and vat_count > 0
	_type_step_stride.resize(monsters.size())
	_type_step_idle.resize(monsters.size())
	if _has_any_vat and shadow_mode == SHADOW_BLOB:
		_setup_blob_shadows(aabb)


## 每幀在 EnemyManager.step 之後呼叫：同步活怪位置、朝向、VAT 相位與死亡屍體池。
func sync(delta: float = 0.0, player_pos: Vector2 = Vector2.ZERO) -> void:
	if not _has_any_vat:
		_sync_greybox_only()
		return
	if review_clip_override >= 0 or not is_nan(review_yaw_override):
		_sync_review_override(player_pos)
		return
	_sync_vat_fast(delta, player_pos)


func _sync_greybox_only() -> void:
	_cursors.fill(0)
	var positions: PackedVector2Array = _manager.positions
	var types: PackedInt32Array = _manager.types
	var flash_timers: PackedFloat32Array = _manager.flash_timers
	var status_flags: PackedInt32Array = _manager.statuses.flags
	var hidden: PackedByteArray = _manager.abilities.hidden
	for index: int in _manager.count:
		var type_index: int = types[index]
		var buffer: PackedFloat32Array = _buffers[type_index]
		var base: int = _cursors[type_index] * STRIDE
		_cursors[type_index] += 1
		var position: Vector2 = positions[index]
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
		if _handled_by_boss[type_index] != 0:
			multimesh.visible_instance_count = 0
			continue
		if _cursors[type_index] > 0:
			multimesh.buffer = _buffers[type_index]
		multimesh.visible_instance_count = _cursors[type_index]


func _sync_vat_fast(delta: float, player_pos: Vector2) -> void:
	var cursors: PackedInt32Array = _cursors
	cursors.fill(0)
	# 只對本幀實際出手攻擊的少數幾隻怪啟動攻擊動畫（O(hits) 取代 O(600) 檢查）
	var slot_atk: PackedFloat32Array = _slot_attack_t
	var atk_durs: PackedFloat32Array = _type_attack_dur
	var types: PackedInt32Array = _manager.types
	for hi: int in _manager.step_hit_indices:
		if hi >= 0 and hi < _manager.count:
			slot_atk[hi] = atk_durs[types[hi]]

	var type_count: int = _multimeshes.size()
	var step_stride: PackedFloat32Array = _type_step_stride
	var step_idle: PackedFloat32Array = _type_step_idle
	for ti: int in type_count:
		step_stride[ti] = delta * _type_inv_stride[ti]
		step_idle[ti] = delta * _type_inv_idle_dur[ti]

	var positions: PackedVector2Array = _manager.positions
	var velocities: PackedVector2Array = _manager.velocities
	var uids: PackedInt32Array = _manager.uids
	var flash_timers: PackedFloat32Array = _manager.flash_timers
	var status_flags: PackedInt32Array = _manager.statuses.flags
	var hidden: PackedByteArray = _manager.abilities.hidden
	var is_vat: PackedByteArray = _is_vat
	var stealthy: PackedByteArray = _stealthy
	var center_heights: PackedFloat32Array = _center_heights
	var sunk_heights: PackedFloat32Array = _sunk_heights
	var vat_scales: PackedFloat32Array = _vat_scales
	var vat_radii: PackedFloat32Array = _vat_radii
	var inv_atk_durs: PackedFloat32Array = _type_inv_attack_dur
	var slot_uids: PackedInt32Array = _slot_uids
	var slot_dx: PackedFloat32Array = _slot_dir_x
	var slot_dz: PackedFloat32Array = _slot_dir_z
	var slot_phase: PackedFloat32Array = _slot_phase
	var buffers: Array[PackedFloat32Array] = _buffers
	var inv_flash: float = _inv_flash_time
	var has_blob: bool = _blob_multimesh != null
	var blob_buf: PackedFloat32Array = _blob_buffer
	var blob_cursor: int = 0
	var total_vat_visible: int = 0
	var turn_blend: float = minf(1.0, TURN_RATE * delta) if delta > 0.0 else 1.0
	var px: float = player_pos.x
	var pz: float = player_pos.y
	var all_vat: bool = _all_normal_vat

	for index: int in _manager.count:
		var type_index: int = types[index]
		var buffer: PackedFloat32Array = buffers[type_index]
		var slot_pos: int = cursors[type_index]
		cursors[type_index] = slot_pos + 1
		var base: int = slot_pos * STRIDE
		var position: Vector2 = positions[index]
		var flags: int = status_flags[index]
		buffer[base + OFFSET_X] = position.x
		buffer[base + OFFSET_Z] = position.y
		buffer[base + OFFSET_FLASH] = flash_timers[index] * inv_flash
		buffer[base + OFFSET_STATUS] = float(flags)

		if not all_vat and is_vat[type_index] == 0:
			var concealed_gb: bool = hidden[index] != 0
			buffer[base + OFFSET_Y] = (
				sunk_heights[type_index] if concealed_gb else center_heights[type_index]
			)
			buffer[base + OFFSET_CONCEAL] = (
				1.0 if concealed_gb and stealthy[type_index] != 0 else 0.0
			)
			continue

		total_vat_visible += 1
		var uid: int = uids[index]
		var vel: Vector2 = velocities[index]
		var speed_sq: float = vel.x * vel.x + vel.y * vel.y
		var dx: float = slot_dx[index]
		var dz: float = slot_dz[index]
		var phase: float = slot_phase[index]
		var atk_t: float = slot_atk[index]

		if slot_uids[index] != uid:
			slot_uids[index] = uid
			phase = fposmod(float(uid * 37) * 0.0137, 1.0)
			atk_t = 0.0
			if speed_sq > 0.001:
				var inv_v: float = 1.0 / sqrt(speed_sq)
				dx = vel.x * inv_v
				dz = vel.y * inv_v
			else:
				dx = 0.0
				dz = 1.0

		var clip_val: float
		if speed_sq > MOVE_SPEED_SQ_EPS:
			var speed: float = sqrt(speed_sq)
			var inv_s: float = 1.0 / speed
			dx += (vel.x * inv_s - dx) * turn_blend
			dz += (vel.y * inv_s - dz) * turn_blend
			# 一階牛頓反平方根近似：免除第二個 sqrt 與除法
			var inv_d: float = 1.5 - 0.5 * (dx * dx + dz * dz)
			dx *= inv_d
			dz *= inv_d
			if atk_t > 0.0:
				atk_t = maxf(0.0, atk_t - delta)
				clip_val = 2.0 + clampf(1.0 - atk_t * inv_atk_durs[type_index], 0.0, 0.9999)
			elif (flags & FLAG_FREEZE) == 0:
				phase += speed * step_stride[type_index]
				if phase >= 1.0:
					phase -= floorf(phase)
				clip_val = 1.0 + phase
			else:
				clip_val = phase
		else:
			var to_x: float = px - position.x
			var to_z: float = pz - position.y
			var to_sq: float = to_x * to_x + to_z * to_z
			if to_sq > 0.0025:
				var inv_to: float = 1.0 / sqrt(to_sq)
				dx += (to_x * inv_to - dx) * turn_blend
				dz += (to_z * inv_to - dz) * turn_blend
				var inv_d2: float = 1.5 - 0.5 * (dx * dx + dz * dz)
				dx *= inv_d2
				dz *= inv_d2
			if atk_t > 0.0:
				atk_t = maxf(0.0, atk_t - delta)
				clip_val = 2.0 + clampf(1.0 - atk_t * inv_atk_durs[type_index], 0.0, 0.9999)
			else:
				if (flags & FLAG_FREEZE) == 0:
					phase += step_idle[type_index]
					if phase >= 1.0:
						phase -= floorf(phase)
				clip_val = phase

		slot_dx[index] = dx
		slot_dz[index] = dz
		slot_phase[index] = phase
		slot_atk[index] = atk_t

		var sc: float = vat_scales[type_index]
		var cs: float = dz * sc
		var sn: float = dx * sc
		buffer[base + 0] = cs
		buffer[base + 2] = sn
		buffer[base + 8] = -sn
		buffer[base + 10] = cs
		buffer[base + OFFSET_VAT] = clip_val
		if hidden[index] != 0:
			buffer[base + OFFSET_Y] = sunk_heights[type_index]
		else:
			buffer[base + OFFSET_Y] = 0.0
			if has_blob:
				var bbase: int = blob_cursor * 12
				var bs: float = vat_radii[type_index] * 2.15
				blob_buf[bbase + 0] = bs
				blob_buf[bbase + 5] = 1.0
				blob_buf[bbase + 10] = bs
				blob_buf[bbase + 3] = position.x
				blob_buf[bbase + 7] = BLOB_SHADOW_Y
				blob_buf[bbase + 11] = position.y
				blob_cursor += 1

	_cursors = cursors
	_slot_uids = slot_uids
	_slot_dir_x = slot_dx
	_slot_dir_z = slot_dz
	_slot_phase = slot_phase
	_slot_attack_t = slot_atk
	_blob_buffer = blob_buf

	for type_index: int in type_count:
		var multimesh: MultiMesh = _multimeshes[type_index]
		if _handled_by_boss[type_index] != 0:
			multimesh.visible_instance_count = 0
			continue
		if is_vat[type_index] != 0 and _is_elite[type_index] == 0:
			var want_horde: int = (
				1 if total_vat_visible >= _vat_assets[type_index].horde_threshold else 0
			)
			if want_horde != _using_horde[type_index]:
				_using_horde[type_index] = want_horde
				multimesh.mesh = (
					_vat_horde_meshes[type_index]
					if want_horde != 0
					else _vat_lod0_meshes[type_index]
				)
		var vis_count: int = cursors[type_index]
		if vis_count > 0:
			multimesh.buffer = buffers[type_index]
		multimesh.visible_instance_count = vis_count

	if has_blob:
		if blob_cursor > 0:
			_blob_multimesh.buffer = _blob_buffer
		_blob_multimesh.visible_instance_count = blob_cursor

	_sync_corpses(delta)


## 情境擺拍專用路徑：鎖定指定動作片段、相位與朝向，與 600 隻戰鬥熱迴圈完全隔離。
func _sync_review_override(_player_pos: Vector2) -> void:
	_cursors.fill(0)
	var dx: float = sin(review_yaw_override) if not is_nan(review_yaw_override) else 0.0
	var dz: float = cos(review_yaw_override) if not is_nan(review_yaw_override) else 1.0
	var clip_id: int = maxi(0, review_clip_override)
	var phase: float = clampf(review_phase_override, 0.0, 0.9999)
	var packed: float = float(clip_id) + phase
	for index: int in _manager.count:
		var ti: int = _manager.types[index]
		var buffer: PackedFloat32Array = _buffers[ti]
		var base: int = _cursors[ti] * STRIDE
		_cursors[ti] += 1
		var position: Vector2 = _manager.positions[index]
		buffer[base + OFFSET_X] = position.x
		buffer[base + OFFSET_Z] = position.y
		buffer[base + OFFSET_FLASH] = _manager.flash_timers[index] * _inv_flash_time
		buffer[base + OFFSET_STATUS] = float(_manager.statuses.flags[index])
		if _is_vat[ti] == 0:
			buffer[base + OFFSET_Y] = _center_heights[ti]
			continue
		var sc: float = _vat_scales[ti]
		buffer[base + 0] = dz * sc
		buffer[base + 2] = dx * sc
		buffer[base + 5] = sc
		buffer[base + 8] = -dx * sc
		buffer[base + 10] = dz * sc
		buffer[base + OFFSET_Y] = 0.0
		buffer[base + OFFSET_VAT] = packed
	for ti: int in _multimeshes.size():
		if _handled_by_boss[ti] != 0:
			_multimeshes[ti].visible_instance_count = 0
			continue
		if _cursors[ti] > 0:
			_multimeshes[ti].buffer = _buffers[ti]
		_multimeshes[ti].visible_instance_count = _cursors[ti]


## 某一種怪目前畫出幾個實例（測試與情境用）。
func visible_count(type_index: int) -> int:
	return _multimeshes[type_index].visible_instance_count


## 檢查某個種類是否使用 VAT 正式模型（情境與 QA 斷言用）。
func is_vat_type(type_index: int) -> bool:
	return type_index >= 0 and type_index < _is_vat.size() and _is_vat[type_index] != 0


## 檢查某個種類目前是否切換為怪群低模（情境與 QA 斷言用）。
func is_using_horde_lod(type_index: int) -> bool:
	return type_index >= 0 and type_index < _using_horde.size() and _using_horde[type_index] != 0


## 目前場上正在播放死亡動畫的屍體總數（情境與 QA 用）。
func active_corpse_count() -> int:
	var total: int = 0
	for pool: CorpsePool in _corpse_pools.values():
		total += pool.active
	return total


## 取得某個種類的 VAT 詮釋資訊（情境截圖與對時用）。
func vat_asset_of(type_index: int) -> VatAsset:
	if type_index < 0 or type_index >= _vat_assets.size():
		return null
	return _vat_assets[type_index]


## 取得某個種類實際套用的 VAT 視覺縮放倍率（情境鏡頭取景用）。
func vat_scale_of(type_index: int) -> float:
	if type_index < 0 or type_index >= _vat_scales.size():
		return 1.0
	return _vat_scales[type_index]


func _sync_corpses(delta: float) -> void:
	if _corpse_pools.is_empty():
		return
	if not _manager.step_deaths_pos.is_empty() and delta > 0.0:
		var dpos: PackedVector2Array = _manager.step_deaths_pos
		var dtypes: PackedInt32Array = _manager.step_deaths_types
		var dvel: PackedVector2Array = _manager.step_deaths_vel
		for k: int in dpos.size():
			var ti: int = dtypes[k]
			if ti < 0 or ti >= _is_vat.size() or _is_vat[ti] == 0:
				continue
			var asset: VatAsset = _vat_assets[ti]
			var pool: CorpsePool = _corpse_pools.get(asset.id, null)
			if pool == null:
				continue
			var slot: int = pool.active
			if slot >= pool.capacity:
				var oldest: int = 0
				for j: int in range(1, pool.capacity):
					if pool.age[j] > pool.age[oldest]:
						oldest = j
				slot = oldest
			else:
				pool.active += 1
			pool.pos_x[slot] = dpos[k].x
			pool.pos_z[slot] = dpos[k].y
			var v: Vector2 = dvel[k]
			var vsq: float = v.x * v.x + v.y * v.y
			if vsq > 0.001:
				var inv_v: float = 1.0 / sqrt(vsq)
				pool.dir_x[slot] = v.x * inv_v
				pool.dir_z[slot] = v.y * inv_v
			else:
				pool.dir_x[slot] = 0.0
				pool.dir_z[slot] = 1.0
			pool.scale_val[slot] = _vat_scales[ti]
			pool.age[slot] = 0.0

	for pool: CorpsePool in _corpse_pools.values():
		if pool.active == 0:
			if pool.multimesh.visible_instance_count != 0:
				pool.multimesh.visible_instance_count = 0
			continue
		var asset: VatAsset = pool.asset
		var death_dur: float = asset.death_dur
		var inv_death_dur: float = 1.0 / maxf(death_dur, 0.01)
		var fade_start: float = death_dur + asset.corpse_fade_delay
		var inv_fade_dur: float = 1.0 / maxf(asset.corpse_fade_dur, 0.01)
		var life_end: float = fade_start + asset.corpse_fade_dur
		var p_buf: PackedFloat32Array = pool.buffer
		var p_x: PackedFloat32Array = pool.pos_x
		var p_z: PackedFloat32Array = pool.pos_z
		var p_dx: PackedFloat32Array = pool.dir_x
		var p_dz: PackedFloat32Array = pool.dir_z
		var p_sc: PackedFloat32Array = pool.scale_val
		var p_age: PackedFloat32Array = pool.age
		var active: int = pool.active
		var idx: int = 0
		while idx < active:
			var t: float = p_age[idx] + delta
			p_age[idx] = t
			if t >= life_end:
				active -= 1
				if idx != active:
					p_x[idx] = p_x[active]
					p_z[idx] = p_z[active]
					p_dx[idx] = p_dx[active]
					p_dz[idx] = p_dz[active]
					p_sc[idx] = p_sc[active]
					p_age[idx] = p_age[active]
				continue
			var base: int = idx * STRIDE
			var sc: float = p_sc[idx]
			var cs: float = p_dz[idx] * sc
			var sn: float = p_dx[idx] * sc
			var phase: float = minf(t * inv_death_dur, 0.9999)
			var sink_t: float = clampf((t - fade_start) * inv_fade_dur, 0.0, 1.0)
			p_buf[base + 0] = cs
			p_buf[base + 2] = sn
			p_buf[base + 5] = sc
			p_buf[base + 8] = -sn
			p_buf[base + 10] = cs
			p_buf[base + OFFSET_X] = p_x[idx]
			p_buf[base + OFFSET_Y] = -sink_t * CORPSE_SINK_DEPTH * maxf(1.0, sc)
			p_buf[base + OFFSET_Z] = p_z[idx]
			p_buf[base + OFFSET_VAT] = 3.0 + phase
			idx += 1
		pool.active = active
		pool.buffer = p_buf
		pool.pos_x = p_x
		pool.pos_z = p_z
		pool.dir_x = p_dx
		pool.dir_z = p_dz
		pool.scale_val = p_sc
		pool.age = p_age
		if active > 0:
			pool.multimesh.buffer = p_buf
		pool.multimesh.visible_instance_count = active


func _add_type(monster: Dictionary, aabb: AABB) -> bool:
	var height: float = float(monster.get("height", 0.0))
	var radius: float = float(monster.get("radius", 0.0))
	var burrows: bool = str((monster.get("move", {}) as Dictionary).get("id", "")) == "burrow"
	var stealthy: bool = float(monster.get(MonsterAbilities.KEY_STEALTH_REVEAL, 0.0)) > 0.0
	var is_elite: bool = EliteRoster.is_elite(monster)
	var rank_str: String = str(monster.get("rank", "normal"))
	_stealthy.append(1 if stealthy else 0)
	_is_elite.append(1 if is_elite else 0)
	_handled_by_boss.append(1 if BossView.handles_monster(monster) else 0)
	_using_horde.append(0)
	_vat_radii.append(radius)

	var asset: VatAsset = null
	if vat_enabled and (rank_str == "normal" or rank_str == "elite"):
		var base_id: String = str(monster.get(EliteRoster.KEY_BASE, monster.get("id", "")))
		var resolved_id: String = str(VAT_ID_ALIASES.get(base_id, base_id))
		asset = _load_vat_asset(resolved_id)
		if asset == null and not vat_fallback_id.is_empty():
			asset = _load_vat_asset(vat_fallback_id)

	if asset != null:
		_center_heights.append(0.0)
		_sunk_heights.append(-height * 0.72 if burrows else 0.0)
		_is_vat.append(1)
		var sc: float = (height / maxf(asset.scale_ref_height_m, 0.1)) * asset.visual_scale
		_vat_scales.append(sc)
		_vat_radii[_vat_radii.size() - 1] = radius * maxf(1.0, asset.visual_scale)
		_type_inv_stride.append(1.0 / maxf(asset.move_stride_m * sc, 0.1))
		_type_inv_idle_dur.append(1.0 / maxf(asset.idle_dur, 0.1))
		_type_attack_dur.append(asset.attack_dur)
		_type_inv_attack_dur.append(1.0 / maxf(asset.attack_dur, 0.01))
		_vat_assets.append(asset)
		var lod0_m: Mesh = _mesh_for_type(asset.lod0_mesh, asset.lod0_material, is_elite)
		var horde_m: Mesh = _mesh_for_type(asset.horde_mesh, asset.horde_material, is_elite)
		_vat_lod0_meshes.append(lod0_m)
		_vat_horde_meshes.append(horde_m)
		var multimesh: MultiMesh = MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.use_custom_data = true
		multimesh.mesh = lod0_m
		multimesh.instance_count = _manager.capacity
		multimesh.visible_instance_count = 0
		multimesh.custom_aabb = aabb
		var buffer: PackedFloat32Array = _make_scaled_buffer(_manager.capacity, 0.0, sc)
		var instance: MultiMeshInstance3D = MultiMeshInstance3D.new()
		instance.name = str(monster.get("id", "enemy"))
		instance.multimesh = multimesh
		instance.cast_shadow = (
			GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			if shadow_mode == SHADOW_CSM
			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		)
		add_child(instance)
		_multimeshes.append(multimesh)
		_instances.append(instance)
		_buffers.append(buffer)
		_ensure_corpse_pool(asset, aabb)
		return true

	_center_heights.append(height * 0.5)
	_sunk_heights.append(radius * BURROW_SHOW - height * 0.5 if burrows else height * 0.5)
	_is_vat.append(0)
	_vat_scales.append(1.0)
	_type_inv_stride.append(1.0)
	_type_inv_idle_dur.append(1.0)
	_type_attack_dur.append(1.0)
	_type_inv_attack_dur.append(1.0)
	_vat_assets.append(null)
	_vat_lod0_meshes.append(null)
	_vat_horde_meshes.append(null)
	var mesh: CapsuleMesh = CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = STEALTH_SHADER if stealthy else SHADER
	material.set_shader_parameter(&"base_color", Color(str(monster.get("greybox_color", ""))))
	if is_elite:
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
	var buffer: PackedFloat32Array = _make_scaled_buffer(_manager.capacity, height * 0.5, 1.0)
	var instance: MultiMeshInstance3D = MultiMeshInstance3D.new()
	instance.name = str(monster.get("id", "enemy"))
	instance.multimesh = multimesh
	add_child(instance)
	_multimeshes.append(multimesh)
	_instances.append(instance)
	_buffers.append(buffer)
	return false


func _ensure_corpse_pool(asset: VatAsset, aabb: AABB) -> void:
	if _corpse_pools.has(asset.id):
		return
	var pool: CorpsePool = CorpsePool.new()
	pool.asset = asset
	pool.capacity = asset.corpse_capacity
	pool.pos_x.resize(pool.capacity)
	pool.pos_z.resize(pool.capacity)
	pool.dir_x.resize(pool.capacity)
	pool.dir_z.resize(pool.capacity)
	pool.scale_val.resize(pool.capacity)
	pool.age.resize(pool.capacity)
	pool.buffer = _make_scaled_buffer(pool.capacity, 0.0, 1.0)
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = asset.horde_mesh if asset.horde_mesh != null else asset.lod0_mesh
	mm.instance_count = pool.capacity
	mm.visible_instance_count = 0
	mm.custom_aabb = aabb
	var inst: MultiMeshInstance3D = MultiMeshInstance3D.new()
	inst.name = asset.id + "_corpses"
	inst.multimesh = mm
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(inst)
	pool.multimesh = mm
	pool.instance = inst
	_corpse_pools[asset.id] = pool


func _setup_blob_shadows(aabb: AABB) -> void:
	var quad: PlaneMesh = PlaneMesh.new()
	quad.size = Vector2(1.0, 1.0)
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = BLOB_SHADOW_SHADER
	quad.material = mat
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = false
	mm.mesh = quad
	mm.instance_count = _manager.capacity
	mm.visible_instance_count = 0
	mm.custom_aabb = aabb
	_blob_buffer.resize(_manager.capacity * 12)
	_blob_buffer.fill(0.0)
	var inst: MultiMeshInstance3D = MultiMeshInstance3D.new()
	inst.name = "BlobShadows"
	inst.multimesh = mm
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(inst)
	_blob_multimesh = mm
	_blob_instance = inst


func _load_vat_asset(monster_id: String) -> VatAsset:
	if _asset_cache.has(monster_id):
		return _asset_cache[monster_id]
	var dir: String = vat_asset_dir(monster_id)
	if dir.is_empty():
		return null
	var meta_text: String = FileAccess.get_file_as_string(dir + monster_id + "_vat.meta.json")
	var parsed: Variant = JSON.parse_string(meta_text)
	if not (parsed is Dictionary):
		return null
	var meta: Dictionary = parsed as Dictionary
	var lod0_info: Dictionary = meta.get("lod0", {})
	var horde_info: Dictionary = meta.get("horde", {})
	var clips: Dictionary = meta.get("clips", {})

	var asset: VatAsset = VatAsset.new()
	asset.id = monster_id
	asset.height_m = float(meta.get("height_m", 1.7))
	asset.scale_ref_height_m = float(meta.get("scale_ref_height_m", asset.height_m))
	asset.visual_scale = maxf(float(meta.get("visual_scale", 1.0)), 0.1)
	asset.hover_z_m = float(meta.get("hover_z_m", 0.0))
	asset.horde_threshold = int(meta.get("horde_switch_threshold", 120))
	asset.corpse_capacity = int(meta.get("corpse_pool_capacity", 96))
	asset.corpse_fade_delay = float(meta.get("corpse_fade_delay_s", 1.2))
	asset.corpse_fade_dur = float(meta.get("corpse_fade_duration_s", 0.8))
	var idle_c: Dictionary = clips.get("idle", {})
	var move_c: Dictionary = clips.get("move", {})
	var atk_c: Dictionary = clips.get("attack", {})
	var death_c: Dictionary = clips.get("death", {})
	asset.idle_dur = float(idle_c.get("duration_s", 2.0))
	asset.move_stride_m = float(move_c.get("stride_m", 2.5))
	asset.attack_dur = float(atk_c.get("duration_s", 1.5))
	asset.attack_peak_ratio = float(atk_c.get("attack_peak_ratio", 0.417))
	asset.death_dur = float(death_c.get("duration_s", 2.33))

	var has_eyes: bool = bool(meta.get("has_emissive_eyes", false))
	var emissive_mode_str: String = str(
		meta.get("emissive_mode", "ice_blue" if has_eyes else "none")
	)
	var lod0_pair: Array = _load_vat_lod(dir, lod0_info, clips, emissive_mode_str)
	var horde_pair: Array = _load_vat_lod(dir, horde_info, clips, emissive_mode_str)
	if lod0_pair.is_empty():
		return null
	asset.lod0_mesh = lod0_pair[0] as Mesh
	asset.lod0_material = lod0_pair[1] as ShaderMaterial
	if not horde_pair.is_empty():
		asset.horde_mesh = horde_pair[0] as Mesh
		asset.horde_material = horde_pair[1] as ShaderMaterial
	else:
		asset.horde_mesh = asset.lod0_mesh
		asset.horde_material = asset.lod0_material
	_asset_cache[monster_id] = asset
	return asset


func _load_vat_lod(
	dir: String, info: Dictionary, clips: Dictionary, emissive_mode_str: String
) -> Array:
	var glb_name: String = str(info.get("glb", ""))
	if glb_name.is_empty() or not ResourceLoader.exists(dir + glb_name):
		return []
	var packed: PackedScene = load(dir + glb_name) as PackedScene
	if packed == null:
		return []
	var root: Node = packed.instantiate()
	var mi: MeshInstance3D = _find_mesh_instance(root)
	if mi == null or mi.mesh == null:
		root.queue_free()
		return []
	var src_mesh: Mesh = mi.mesh.duplicate() as Mesh
	var std_mat: StandardMaterial3D = src_mesh.surface_get_material(0) as StandardMaterial3D
	root.queue_free()

	var pos_tex: Texture2D = load(dir + str(info.get("vat_pos", ""))) as Texture2D
	var nrm_tex: Texture2D = load(dir + str(info.get("vat_nrm", ""))) as Texture2D
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = VAT_SHADER
	if std_mat != null:
		if std_mat.albedo_texture != null:
			mat.set_shader_parameter(&"albedo_tex", std_mat.albedo_texture)
		if std_mat.roughness_texture != null:
			mat.set_shader_parameter(&"orm_tex", std_mat.roughness_texture)
		elif std_mat.ao_texture != null:
			mat.set_shader_parameter(&"orm_tex", std_mat.ao_texture)
		if std_mat.normal_texture != null:
			mat.set_shader_parameter(&"normal_tex", std_mat.normal_texture)
	mat.set_shader_parameter(&"vat_pos_tex", pos_tex)
	mat.set_shader_parameter(&"vat_nrm_tex", nrm_tex)
	if emissive_mode_str == "ember_orange":
		mat.set_shader_parameter(&"emissive_mode", 2)
		mat.set_shader_parameter(&"eye_glow_color", Color(1.0, 0.42, 0.08))
		mat.set_shader_parameter(&"eye_glow_strength", 2.0)
	elif emissive_mode_str == "ice_blue":
		mat.set_shader_parameter(&"emissive_mode", 1)
		mat.set_shader_parameter(&"eye_glow_color", Color(0.32, 0.78, 1.0))
		mat.set_shader_parameter(&"eye_glow_strength", 1.6)
	else:
		mat.set_shader_parameter(&"emissive_mode", 0)
		mat.set_shader_parameter(&"eye_glow_strength", 0.0)
	_bind_clip_uniforms(mat, clips)
	src_mesh.surface_set_material(0, mat)
	return [src_mesh, mat]


static func _mesh_for_type(base_mesh: Mesh, base_mat: ShaderMaterial, is_elite: bool) -> Mesh:
	if not is_elite:
		return base_mesh
	var dup_mesh: Mesh = base_mesh.duplicate() as Mesh
	var dup_mat: ShaderMaterial = base_mat.duplicate() as ShaderMaterial
	var outline: ShaderMaterial = ShaderMaterial.new()
	outline.shader = VAT_OUTLINE_SHADER
	outline.set_shader_parameter(&"vat_pos_tex", base_mat.get_shader_parameter(&"vat_pos_tex"))
	outline.set_shader_parameter(&"vat_nrm_tex", base_mat.get_shader_parameter(&"vat_nrm_tex"))
	for i: int in 4:
		var pname: StringName = StringName("clip_info_%d" % i)
		outline.set_shader_parameter(pname, base_mat.get_shader_parameter(pname))
	dup_mat.set_shader_parameter(&"rim_color", Color(1.0, 0.82, 0.15))
	dup_mat.set_shader_parameter(&"rim_strength", 0.58)
	dup_mat.set_shader_parameter(&"rim_power", 2.2)
	dup_mat.next_pass = outline
	dup_mesh.surface_set_material(0, dup_mat)
	return dup_mesh


static func _bind_clip_uniforms(mat: ShaderMaterial, clips: Dictionary) -> void:
	var order: PackedStringArray = ["idle", "move", "attack", "death"]
	for i: int in order.size():
		var c: Dictionary = clips.get(order[i], {})
		var v: Vector4 = Vector4(
			float(c.get("start_row", 0)),
			float(c.get("frame_count", 1)),
			1.0 if bool(c.get("loop", false)) else 0.0,
			0.0
		)
		mat.set_shader_parameter(StringName("clip_info_%d" % i), v)


static func _find_mesh_instance(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D:
		return node as MeshInstance3D
	for child: Node in node.get_children():
		var found: MeshInstance3D = _find_mesh_instance(child)
		if found != null:
			return found
	return null


static func _make_scaled_buffer(cap: int, y_val: float, sc: float) -> PackedFloat32Array:
	var buffer: PackedFloat32Array = []
	buffer.resize(cap * STRIDE)
	for slot: int in cap:
		var base: int = slot * STRIDE
		for offset: int in DIAGONAL_OFFSETS:
			buffer[base + offset] = sc
		buffer[base + OFFSET_Y] = y_val
	return buffer


class VatAsset:
	extends RefCounted
	var id: String = ""
	var lod0_mesh: Mesh
	var horde_mesh: Mesh
	var lod0_material: ShaderMaterial
	var horde_material: ShaderMaterial
	var height_m: float = 1.7
	var scale_ref_height_m: float = 1.7
	var visual_scale: float = 1.0
	var hover_z_m: float = 0.0
	var idle_dur: float = 2.0
	var move_stride_m: float = 2.5
	var attack_dur: float = 1.5
	var attack_peak_ratio: float = 0.417
	var death_dur: float = 2.33
	var horde_threshold: int = 120
	var corpse_capacity: int = 96
	var corpse_fade_delay: float = 1.2
	var corpse_fade_dur: float = 0.8


class CorpsePool:
	extends RefCounted
	var asset: VatAsset
	var multimesh: MultiMesh
	var instance: MultiMeshInstance3D
	var buffer: PackedFloat32Array = []
	var capacity: int = 96
	var active: int = 0
	var pos_x: PackedFloat32Array = []
	var pos_z: PackedFloat32Array = []
	var dir_x: PackedFloat32Array = []
	var dir_z: PackedFloat32Array = []
	var scale_val: PackedFloat32Array = []
	var age: PackedFloat32Array = []
