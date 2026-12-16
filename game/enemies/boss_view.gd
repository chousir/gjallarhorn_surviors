class_name BossView
extends Node3D
## 頭目與災主的正式模型（骨架 + AnimationPlayer + boss_surface.gdshader）：每隻一個節點，依 BossController 的狀態
## 播放待機、移動、招式與死亡。預備動作的峰值對齊這一招的預備時間，攻擊片段另外寫進三個事件
## （on_attack_windup、on_hitbox_enable、on_hitbox_disable）驅動蓄力的光。
## 預設關閉（enabled），由命令列參數（ArenaModels）或情境在載入場景前打開。傷害與範圍判定都在 BossController，
## 這裡只管畫面。
##
## 狀態旗標（異常狀態、持續傷害的層數、預備、換階段）、預備時的身體脈動、霧裡半透明都讀 EnemyView 這一幀算好的值，
## 外框也用 EnemyView 的材質參數，所以和灰盒一致；EnemyView 照樣算這些種類，只是不畫出來。

const SURFACE_SHADER: Shader = preload("res://game/enemies/boss_surface.gdshader")
const OUTLINE_SHADER: Shader = preload("res://game/enemies/boss_outline.gdshader")
const ICE_EYE_STRENGTH: float = 1.8
const TURN_RATE: float = 10.0
const MOVE_SPEED_SQ_EPS: float = 0.04
const CROSSFADE_SEC: float = 0.14
## 死亡片段播完後停多久、花多久沉到地下（秒）、沉多深（公尺，模型放大時跟著放大）。
const DEATH_HOLD_SEC: float = 1.8
const DEATH_SINK_SEC: float = 0.9
const DEATH_SINK_DEPTH: float = 1.4

static var enabled: bool = false
## 沒有自己模型的頭目借用這個頭目 ID 的（空字串 = 照灰盒畫）。
static var fallback_id: String = ""

var _battle: Battle
var _manager: EnemyManager
var _enemy_view: EnemyView
var _inv_flash_time: float = 0.0
## 每種怪：用哪一份模型（空字串 = 沒有）、縮放倍率。
var _asset_ids: PackedStringArray = []
var _scales: PackedFloat32Array = []
var _any_model: bool = false
var _metas: Dictionary[String, Dictionary] = {}
var _scenes: Dictionary[String, PackedScene] = {}
var _actors: Dictionary[int, BossActor] = {}
var _corpses: Array[BossActor] = []


## 這種怪用哪一份頭目模型；關閉、不是頭目、沒有檔案時是空字串。
static func asset_id_of(monster: Dictionary) -> String:
	if not enabled or not str(monster.get("rank", "")) in ["miniboss", "boss"]:
		return ""
	for id: String in [str(monster.get("id", "")), fallback_id]:
		if not MonsterModels.dir_of(id, MonsterModels.BOSS_META).is_empty():
			return id
	return ""


## enemy_view：已經 setup 過（外框材質從那裡來）。
func setup(battle: Battle, enemy_view: EnemyView) -> void:
	_battle = battle
	_manager = battle.enemies
	_enemy_view = enemy_view
	_inv_flash_time = 1.0 / _manager.hit_flash_time if _manager.hit_flash_time > 0.0 else 0.0
	for monster: Dictionary in battle.roster:
		var id: String = asset_id_of(monster)
		_asset_ids.append(id)
		if id.is_empty():
			_scales.append(1.0)
			continue
		_any_model = true
		if not _metas.has(id):
			_metas[id] = MonsterModels.read_meta(id, MonsterModels.BOSS_META)
		_scales.append(MonsterModels.scale_for(_metas[id], float(monster.get("height", 0.0))))


## 每幀在 EnemyView.sync 之後呼叫。delta：這一幀戰鬥前進的時間（停住時 0，動作跟著停）。
func sync(delta: float) -> void:
	if not _any_model:
		return
	var controllers: Dictionary[int, BossController] = {}
	if _battle.director != null:
		for boss: BossController in _battle.director.bosses:
			controllers[boss.uid] = boss
	var alive: Dictionary[int, bool] = {}
	# EnemyView 依索引順序排每種怪的實例，所以同一種的第幾隻就是第幾個實例。
	var slots: Dictionary[int, int] = {}
	for index: int in _manager.count:
		var type_index: int = _manager.types[index]
		if _asset_ids[type_index].is_empty():
			continue
		var slot: int = slots.get(type_index, 0)
		slots[type_index] = slot + 1
		var uid: int = _manager.uids[index]
		alive[uid] = true
		if not _actors.has(uid):
			_actors[uid] = _spawn_actor(uid, type_index)
			_actors[uid].position = _ground(_manager.positions[index])
		_update_actor(_actors[uid], index, slot, controllers.get(uid, null), delta)
	for uid: int in _actors.keys():
		if not alive.has(uid):
			_begin_death(_actors[uid])
			_actors.erase(uid)
	_update_corpses(delta)


## 這隻頭目的節點；沒有時 null（情境用，以下同）。
func actor_of(uid: int) -> BossActor:
	return _actors.get(uid, null)


## 停在某個片段的某個比例（0～1）、朝 yaw，之後不再自動換動作。沒有這個片段時回傳 false。
func review_pose(uid: int, clip: String, ratio: float, yaw: float) -> bool:
	var actor: BossActor = actor_of(uid)
	if actor == null or not actor.anim.has_animation(clip):
		return false
	actor.manual_pose = true
	actor.rotation.y = yaw
	actor.anim.play(clip, 0.0, 1.0)
	actor.anim.seek(actor.anim.get_animation(clip).length * clampf(ratio, 0.0, 0.9999), true)
	actor.anim.pause()
	return true


static func _ground(at: Vector2) -> Vector3:
	return Vector3(at.x, 0.0, at.y)


func _spawn_actor(uid: int, type_index: int) -> BossActor:
	var id: String = _asset_ids[type_index]
	if not _scenes.has(id):
		var dir: String = MonsterModels.dir_of(id, MonsterModels.BOSS_META)
		_scenes[id] = load(dir + str(_metas[id].get("glb", ""))) as PackedScene
	var actor: BossActor = BossActor.new()
	actor.name = "%s_%d" % [id, uid]
	actor.uid = uid
	actor.asset_id = id
	actor.meta = _metas[id]
	actor.base_scale = _scales[type_index]
	actor.scale = Vector3.ONE * actor.base_scale
	actor.model = _scenes[id].instantiate() as Node3D
	actor.model.name = "Model"
	actor.add_child(actor.model)
	actor.anim = actor.model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	actor.relay = BossEventRelay.new()
	actor.relay.name = "BossEvents"
	actor.relay.actor = actor
	actor.model.add_child(actor.relay)
	_dress(actor, _enemy_view.outline_material(type_index))
	_prepare_animations(actor)
	# 動作由 sync 推進（戰鬥停住時跟著停），不跟著引擎的每幀自動播。
	actor.anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	actor.play("idle", 0.0)
	add_child(actor)
	return actor


## 換成自己的材質；外框（outline，可以是 null）整隻共用一份。
static func _dress(actor: BossActor, outline: ShaderMaterial) -> void:
	if outline != null:
		actor.outline = MonsterModels.outline_with(outline, OUTLINE_SHADER)
	for node: Node in actor.model.find_children("*", "MeshInstance3D", true, false):
		var instance: MeshInstance3D = node as MeshInstance3D
		var mesh: Mesh = instance.mesh.duplicate() as Mesh
		for surface: int in mesh.get_surface_count():
			var material: ShaderMaterial = MonsterModels.make_material(
				SURFACE_SHADER,
				mesh.surface_get_material(surface) as BaseMaterial3D,
				str(actor.meta.get("emissive_mode", "ember_orange")),
				ICE_EYE_STRENGTH
			)
			material.next_pass = actor.outline
			mesh.surface_set_material(surface, material)
			actor.materials.append(material)
		instance.mesh = mesh


## 每隻用自己的動畫庫：設定循環，並在攻擊片段寫入三個事件。
static func _prepare_animations(actor: BossActor) -> void:
	var source: AnimationLibrary = actor.anim.get_animation_library(&"")
	var library: AnimationLibrary = AnimationLibrary.new()
	var relay_path: NodePath = actor.anim.get_node(actor.anim.root_node).get_path_to(actor.relay)
	for clip: StringName in source.get_animation_list():
		var animation: Animation = source.get_animation(clip).duplicate(true) as Animation
		var info: Dictionary = actor.clip_info(clip)
		var loops: bool = bool(info.get("loop", clip == &"idle" or clip == &"move"))
		animation.loop_mode = Animation.LOOP_LINEAR if loops else Animation.LOOP_NONE
		if str(clip).begins_with("attack"):
			var events: Dictionary = info.get("windup_events", {})
			var peak: float = float(info.get("attack_peak_time_s", animation.length * 0.45))
			var hit: float = float(events.get("on_hitbox_enable", peak))
			var track: int = animation.add_track(Animation.TYPE_METHOD)
			animation.track_set_path(track, relay_path)
			for event: Array in [
				[&"on_attack_windup", maxf(float(events.get("on_attack_windup", 0.0)), 0.015)],
				[&"on_hitbox_enable", hit],
				[&"on_hitbox_disable", float(events.get("on_hitbox_disable", hit + 0.25))],
			]:
				animation.track_insert_key(
					track,
					clampf(float(event[1]), 0.0, animation.length),
					{"method": event[0], "args": []}
				)
		library.add_animation(clip, animation)
	actor.anim.remove_animation_library(&"")
	actor.anim.add_animation_library(&"", library)


## index、slot：EnemyManager 的索引、EnemyView 這種怪的第幾個實例。boss：出招的控制器（試煉場的頭目也有；
## 沒有時 null，只走路）。
func _update_actor(
	actor: BossActor, index: int, slot: int, boss: BossController, delta: float
) -> void:
	var type_index: int = _manager.types[index]
	var winding_up: bool = boss != null and boss.state == BossController.STATE_WINDUP
	var flags: int = _enemy_view.instance_flags(type_index, slot)
	actor.position = _ground(_manager.positions[index])
	# 預備時身體跟著灰盒的節奏脈動（原點在腳底，縮放時腳不離地）。
	actor.scale = Vector3.ONE * actor.base_scale * _enemy_view.instance_scale(type_index, slot)
	var glow: float = actor.telegraph_glow
	if winding_up:
		var progress: float = boss.windup_elapsed() / maxf(boss.windup_duration(), 0.05)
		glow = maxf(glow, clampf(progress, 0.15, 1.0))
	else:
		actor.telegraph_glow = move_toward(actor.telegraph_glow, 0.0, delta * 4.0)
		glow = actor.telegraph_glow
	actor.shade(
		flags,
		clampf(_manager.flash_timers[index] * _inv_flash_time, 0.0, 1.0),
		glow,
		_enemy_view.instance_conceal(type_index, slot)
	)
	if actor.manual_pose:
		return
	var velocity: Vector2 = _manager.velocities[index]
	var moving: bool = velocity.length_squared() > MOVE_SPEED_SQ_EPS
	var facing: Vector2 = _battle.motor.position - _manager.positions[index]
	if winding_up:
		facing = boss.aim_direction()
	elif moving:
		facing = velocity
	if facing.length_squared() > 0.0025:
		# 模型的正面是 +Z，繞 Y 轉 atan2(x, z) 就朝向目標。
		actor.rotation.y = lerp_angle(
			actor.rotation.y, atan2(facing.x, facing.y), 1.0 - exp(-TURN_RATE * delta)
		)
	if (flags & EnemyStatuses.FLAG_FREEZE) != 0:
		return
	if winding_up:
		_start_attack(actor, boss)
	else:
		actor.last_cast = -1
		# 揮出去之後讓攻擊片段播完，再回到走路或待機。
		if not (actor.clip.begins_with("attack") and actor.anim.is_playing()):
			_walk_or_idle(actor, velocity.length() if moving else 0.0)
	actor.anim.advance(delta)


## 新的一招開始時播它的片段（說明檔的 skill_clip_map），調整速度讓動作的峰值落在預備結束的那一刻。
func _start_attack(actor: BossActor, boss: BossController) -> void:
	var cast: int = boss.casts_done * 100 + boss.attack_index
	if actor.last_cast == cast:
		return
	actor.last_cast = cast
	var clip: String = actor.attack_clip(str(boss.current_attack().get("id", "")))
	var peak: float = float(actor.clip_info(clip).get("attack_peak_time_s", 0.7))
	actor.anim.speed_scale = clampf(peak / maxf(boss.windup_duration(), 0.15), 0.55, 2.2)
	actor.play(clip, 0.08)


func _walk_or_idle(actor: BossActor, speed: float) -> void:
	var clip: String = "move" if speed > 0.0 and actor.anim.has_animation("move") else "idle"
	actor.anim.speed_scale = 1.0
	if clip == "move":
		var info: Dictionary = actor.clip_info(clip)
		var stride: float = maxf(float(info.get("stride_m", 2.4)), 0.5) * actor.base_scale
		var duration: float = maxf(float(info.get("duration_s", 0.8)), 0.1)
		actor.anim.speed_scale = clampf(speed * duration / stride, 0.45, 1.8)
	if actor.clip != clip or not actor.anim.is_playing():
		actor.play(clip, CROSSFADE_SEC)


## 屍體沒有外框（外框是活著的敵人的標記）。
func _begin_death(actor: BossActor) -> void:
	actor.scale = Vector3.ONE * actor.base_scale
	actor.shade(0, 0.0, 0.0, 0.0)
	for material: ShaderMaterial in actor.materials:
		material.next_pass = null
	actor.anim.speed_scale = 1.0
	actor.death_time = 0.5
	if actor.anim.has_animation("death"):
		actor.play("death", 0.08)
		actor.death_time = actor.anim.get_animation("death").length
	_corpses.append(actor)


func _update_corpses(delta: float) -> void:
	for k: int in range(_corpses.size() - 1, -1, -1):
		var actor: BossActor = _corpses[k]
		actor.anim.advance(delta)
		actor.dead_for += delta
		var sunk: float = (actor.dead_for - actor.death_time - DEATH_HOLD_SEC) / DEATH_SINK_SEC
		actor.position.y = (
			-clampf(sunk, 0.0, 1.0) * DEATH_SINK_DEPTH * maxf(1.0, actor.base_scale)
		)
		if sunk >= 1.0:
			_corpses.remove_at(k)
			actor.queue_free()


## 場上的一隻頭目：模型、動畫、材質與呈現用的狀態。
class BossActor:
	extends Node3D
	var uid: int = 0
	var asset_id: String = ""
	var meta: Dictionary = {}
	var model: Node3D
	var anim: AnimationPlayer
	var relay: BossEventRelay
	var materials: Array[ShaderMaterial] = []
	var outline: ShaderMaterial = null
	## 顯示成資料身高的縮放（預備時的脈動另外乘上去）。
	var base_scale: float = 1.0
	## 目前的片段、正在播的是哪一招（-1 = 不是招式）。
	var clip: String = ""
	var last_cast: int = -1
	## 情境定格擺拍中：不自動換動作。
	var manual_pose: bool = false
	## 蓄力的光（0～1），由攻擊片段的事件設定。
	var telegraph_glow: float = 0.0
	var dead_for: float = 0.0
	var death_time: float = 0.0
	## 攻擊片段送出的事件（情境檢查用）。
	var event_log: Array[Dictionary] = []

	func clip_info(clip_name: String) -> Dictionary:
		return (meta.get("clips", {}) as Dictionary).get(clip_name, {})

	func play(clip_name: String, blend: float) -> void:
		clip = clip_name
		anim.play(clip_name, blend)

	## 這一招播哪個片段：說明檔的 skill_clip_map，沒有對應時用第一個攻擊片段，再沒有是待機。
	func attack_clip(skill_id: String) -> String:
		var mapped: String = str((meta.get("skill_clip_map", {}) as Dictionary).get(skill_id, ""))
		if anim.has_animation(mapped):
			return mapped
		for candidate: StringName in anim.get_animation_list():
			if str(candidate).begins_with("attack"):
				return str(candidate)
		return "idle"

	## flags：EnemyView 寫給這隻的整數（旗標與層數）；conceal：EnemyView.CONCEAL_*（在霧裡半透明）。
	func shade(flags: int, flash: float, glow: float, conceal: float) -> void:
		for material: ShaderMaterial in materials:
			material.set_shader_parameter(&"status_flags", flags)
			material.set_shader_parameter(&"flash_amount", flash)
			material.set_shader_parameter(&"telegraph_glow", glow)
			material.set_shader_parameter(&"veil", conceal)
		if outline != null:
			outline.set_shader_parameter(&"status_flags", flags)


## 接攻擊片段裡的事件軌。
class BossEventRelay:
	extends Node
	var actor: BossActor

	func on_attack_windup() -> void:
		_log(&"on_attack_windup", 0.65)

	func on_hitbox_enable() -> void:
		_log(&"on_hitbox_enable", 1.0)

	func on_hitbox_disable() -> void:
		_log(&"on_hitbox_disable", 0.0)

	func _log(method: StringName, glow: float) -> void:
		actor.telegraph_glow = glow
		actor.event_log.append(
			{"method": str(method), "clip": actor.clip, "time_msec": Time.get_ticks_msec()}
		)
