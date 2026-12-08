class_name BossView
extends Node3D
## 頭目／災主獨立骨架呈現（render_mode = skeleton_node）：
## 以獨立 Skeleton3D + AnimationPlayer + boss_surface.gdshader 繪製頭目與災主，
## 與 BossController 的預備階段及地面紅圈同步，並於攻擊片段注入 Godot Method Call Track
## （on_attack_windup、on_hitbox_enable、on_hitbox_disable）驅動視覺蓄力與衝擊提示。
## 所有傷害與範圍判定仍維持在 core/ 與 BossController，本節點純屬呈現層。

const SURFACE_SHADER: Shader = preload("res://game/enemies/boss_surface.gdshader")
const BOSS_SEARCH_DIRS: PackedStringArray = [
	"res://assets/models/monsters/",
	"res://assets/models/review/monsters/",
]

## 現有地圖資料的頭目 ID 對應至正式 3D 頭目資產 ID。
const BOSS_ID_ALIASES: Dictionary = {
	"mini_boar_king": "mini_pyre_raider",
	"mini_draugr_captain": "mini_ashmist_stalker",
	"mini_twin_troll": "mini_ash_colossus",
	"mini_raven_witch": "mini_cinder_priest",
	"boss_frostmane": "boss_scorch_lord_askr",
}

const FLAG_FREEZE: int = 16
const TURN_RATE: float = 10.0
const MOVE_SPEED_SQ_EPS: float = 0.04
const CROSSFADE_SEC: float = 0.14
const DEATH_HOLD_SEC: float = 1.8
const DEATH_SINK_SEC: float = 0.9
const DEATH_SINK_DEPTH: float = 1.4
const METHOD_NAMES: PackedStringArray = [
	"on_attack_windup",
	"on_hitbox_enable",
	"on_hitbox_disable",
]

## 命令列或情境開關：啟用頭目獨立骨架模型、指定未建模型種類的備援頭目 ID。
static var boss_model_enabled: bool = false
static var boss_fallback_id: String = ""

var _battle: Battle
var _manager: EnemyManager
var _inv_flash_time: float = 0.0
var _type_asset_ids: PackedStringArray = []
var _type_scales: PackedFloat32Array = []
var _meta_cache: Dictionary[String, Dictionary] = {}
var _scene_cache: Dictionary[String, PackedScene] = {}
var _actors: Dictionary[int, BossActor] = {}
var _corpses: Array[BossActor] = []


## 檢查指定頭目資產 ID 是否已備妥 *_boss.meta.json。
static func boss_asset_dir(asset_id: String) -> String:
	if asset_id.is_empty():
		return ""
	for root: String in BOSS_SEARCH_DIRS:
		var dir: String = root + asset_id + "/"
		if FileAccess.file_exists(dir + asset_id + "_boss.meta.json"):
			return dir
	return ""


## 解析地圖資料中的怪物條目對應的正式頭目資產 ID（找不到時回傳空字串）。
static func resolve_asset_id(monster: Dictionary) -> String:
	if not boss_model_enabled:
		return ""
	var rank_str: String = str(monster.get("rank", "normal"))
	if rank_str != "miniboss" and rank_str != "boss":
		return ""
	var raw_id: String = str(monster.get("id", ""))
	var mapped: String = str(BOSS_ID_ALIASES.get(raw_id, raw_id))
	if not boss_asset_dir(mapped).is_empty():
		return mapped
	if not boss_fallback_id.is_empty() and not boss_asset_dir(boss_fallback_id).is_empty():
		return boss_fallback_id
	return ""


## 回傳這個怪物種類是否已由 BossView 接手繪製（供 EnemyView 略過灰盒膠囊）。
static func handles_monster(monster: Dictionary) -> bool:
	return not resolve_asset_id(monster).is_empty()


func setup(battle: Battle, roster: Array[Dictionary]) -> void:
	_battle = battle
	_manager = battle.enemies
	_inv_flash_time = 1.0 / _manager.hit_flash_time if _manager.hit_flash_time > 0.0 else 0.0
	_type_asset_ids.resize(roster.size())
	_type_scales.resize(roster.size())
	for ti: int in roster.size():
		var monster: Dictionary = roster[ti]
		var aid: String = resolve_asset_id(monster)
		_type_asset_ids[ti] = aid
		if aid.is_empty():
			_type_scales[ti] = 1.0
			continue
		var meta: Dictionary = _load_meta(aid)
		var ref_h: float = maxf(
			float(meta.get("scale_ref_height_m", meta.get("height_m", 2.4))), 0.1
		)
		var target_h: float = maxf(float(monster.get("height", ref_h)), 0.1)
		var vis_scale: float = maxf(float(meta.get("visual_scale", 1.0)), 0.1)
		_type_scales[ti] = (target_h / ref_h) * vis_scale


## 每幀同步場上存活頭目節點、動作、紅圈蓄力與死亡屍體。
func sync(delta: float) -> void:
	if _manager == null:
		return
	var controllers: Dictionary[int, BossController] = {}
	if _battle != null and _battle.director != null:
		for ctrl: BossController in _battle.director.bosses:
			controllers[ctrl.uid] = ctrl

	var seen: Dictionary[int, bool] = {}
	for index: int in _manager.count:
		var ti: int = _manager.types[index]
		if ti < 0 or ti >= _type_asset_ids.size():
			continue
		var aid: String = _type_asset_ids[ti]
		if aid.is_empty():
			continue
		var uid: int = _manager.uids[index]
		seen[uid] = true
		var actor: BossActor = _actors.get(uid, null)
		if actor == null:
			actor = _spawn_actor(uid, aid, _type_scales[ti], _manager.positions[index])
			if actor == null:
				continue
			_actors[uid] = actor
		var ctrl: BossController = controllers.get(uid, null)
		_update_actor(actor, index, ctrl, delta)

	var dead_uids: Array[int] = []
	for uid: int in _actors.keys():
		if not seen.has(uid):
			dead_uids.append(uid)
	for uid: int in dead_uids:
		var actor: BossActor = _actors[uid]
		_actors.erase(uid)
		_begin_death(actor)

	_update_corpses(delta)


## 查詢指定頭目 UID 的節點（情境與 QA 驗證用）。
func actor_of(uid: int) -> BossActor:
	return _actors.get(uid, null)


## 回傳所有存活頭目節點清單（情境用）。
func active_actors() -> Array[BossActor]:
	var out: Array[BossActor] = []
	for actor: BossActor in _actors.values():
		out.append(actor)
	return out


## 情境定格擺拍指定頭目的動作與朝向。
func review_pose(uid: int, clip_name: String, ratio: float, yaw_rad: float) -> bool:
	var actor: BossActor = _actors.get(uid, null)
	if actor == null or actor.anim == null:
		return false
	if not actor.anim.has_animation(clip_name):
		return false
	actor.manual_pose = true
	actor.rotation.y = yaw_rad
	var anim_res: Animation = actor.anim.get_animation(clip_name)
	actor.anim.play(clip_name, 0.0, 1.0)
	actor.anim.seek(anim_res.length * clampf(ratio, 0.0, 0.9999), true)
	actor.anim.pause()
	return true


func _load_meta(asset_id: String) -> Dictionary:
	if _meta_cache.has(asset_id):
		return _meta_cache[asset_id]
	var dir: String = boss_asset_dir(asset_id)
	if dir.is_empty():
		return {}
	var text: String = FileAccess.get_file_as_string(dir + asset_id + "_boss.meta.json")
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		var d: Dictionary = parsed as Dictionary
		d["_dir"] = dir
		_meta_cache[asset_id] = d
		return d
	return {}


func _spawn_actor(uid: int, asset_id: String, sc: float, pos: Vector2) -> BossActor:
	var meta: Dictionary = _load_meta(asset_id)
	if meta.is_empty():
		return null
	var glb_path: String = str(meta.get("_dir", "")) + str(meta.get("glb", ""))
	if not ResourceLoader.exists(glb_path):
		return null
	var packed: PackedScene = _scene_cache.get(asset_id, null)
	if packed == null:
		packed = load(glb_path) as PackedScene
		if packed == null:
			return null
		_scene_cache[asset_id] = packed

	var actor: BossActor = BossActor.new()
	actor.name = "%s_%d" % [asset_id, uid]
	actor.uid = uid
	actor.asset_id = asset_id
	actor.meta = meta
	actor.position = Vector3(pos.x, 0.0, pos.y)
	actor.scale = Vector3(sc, sc, sc)

	var model: Node3D = packed.instantiate() as Node3D
	model.name = "Model"
	actor.add_child(model)
	actor.model = model
	actor.skeleton = _find_type(model, "Skeleton3D") as Skeleton3D
	actor.anim = model.find_child("AnimationPlayer", true, false) as AnimationPlayer

	var relay: BossEventRelay = BossEventRelay.new()
	relay.name = "BossEvents"
	relay.owner_actor = actor
	model.add_child(relay)
	actor.relay = relay

	_apply_boss_materials(actor, model, meta)
	if actor.anim != null:
		_prepare_animations(actor, meta)
		if actor.anim.has_animation("idle"):
			actor.anim.play("idle")
			actor.current_clip = "idle"

	add_child(actor)
	return actor


func _apply_boss_materials(actor: BossActor, root: Node, meta: Dictionary) -> void:
	var emissive_str: String = str(meta.get("emissive_mode", "ember_orange"))
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(root, meshes)
	for mi: MeshInstance3D in meshes:
		if mi.mesh == null:
			continue
		var dup_mesh: Mesh = mi.mesh.duplicate() as Mesh
		for s: int in dup_mesh.get_surface_count():
			var src_mat: BaseMaterial3D = dup_mesh.surface_get_material(s) as BaseMaterial3D
			var mat: ShaderMaterial = ShaderMaterial.new()
			mat.shader = SURFACE_SHADER
			if src_mat != null:
				if src_mat.albedo_texture != null:
					mat.set_shader_parameter(&"albedo_tex", src_mat.albedo_texture)
				if src_mat is ORMMaterial3D and (src_mat as ORMMaterial3D).orm_texture != null:
					mat.set_shader_parameter(&"orm_tex", (src_mat as ORMMaterial3D).orm_texture)
				elif src_mat.roughness_texture != null:
					mat.set_shader_parameter(&"orm_tex", src_mat.roughness_texture)
				elif src_mat.ao_texture != null:
					mat.set_shader_parameter(&"orm_tex", src_mat.ao_texture)
				if src_mat.normal_texture != null:
					mat.set_shader_parameter(&"normal_tex", src_mat.normal_texture)
			if emissive_str == "ember_orange":
				mat.set_shader_parameter(&"emissive_mode", 2)
				mat.set_shader_parameter(&"eye_glow_color", Color(1.0, 0.42, 0.08))
				mat.set_shader_parameter(&"eye_glow_strength", 2.0)
			elif emissive_str == "ice_blue":
				mat.set_shader_parameter(&"emissive_mode", 1)
				mat.set_shader_parameter(&"eye_glow_color", Color(0.32, 0.78, 1.0))
				mat.set_shader_parameter(&"eye_glow_strength", 1.8)
			else:
				mat.set_shader_parameter(&"emissive_mode", 0)
				mat.set_shader_parameter(&"eye_glow_strength", 0.0)
			dup_mesh.surface_set_material(s, mat)
			actor.materials.append(mat)
		mi.mesh = dup_mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


## 複製獨立 AnimationLibrary、設定循環模式，並為所有攻擊片段寫入三事件 Method Call Track。
func _prepare_animations(actor: BossActor, meta: Dictionary) -> void:
	var anim: AnimationPlayer = actor.anim
	var src_lib: AnimationLibrary = anim.get_animation_library("")
	if src_lib == null:
		return
	var new_lib: AnimationLibrary = AnimationLibrary.new()
	var clips_meta: Dictionary = meta.get("clips", {})
	var relay_path: NodePath = anim.get_node(anim.root_node).get_path_to(actor.relay)
	for raw_name: StringName in src_lib.get_animation_list():
		var cname: String = str(raw_name)
		var dup_anim: Animation = src_lib.get_animation(raw_name).duplicate(true) as Animation
		var cmeta: Dictionary = clips_meta.get(cname, {})
		if bool(cmeta.get("loop", cname == "idle" or cname == "move")):
			dup_anim.loop_mode = Animation.LOOP_LINEAR
		else:
			dup_anim.loop_mode = Animation.LOOP_NONE
		if cname == "attack" or cname.begins_with("attack_"):
			var events: Dictionary = cmeta.get("windup_events", {})
			var t_windup: float = maxf(float(events.get("on_attack_windup", 0.0)), 0.015)
			var t_enable: float = float(
				events.get(
					"on_hitbox_enable", cmeta.get("attack_peak_time_s", dup_anim.length * 0.45)
				)
			)
			var t_disable: float = float(
				events.get("on_hitbox_disable", minf(dup_anim.length, t_enable + 0.25))
			)
			var track_idx: int = dup_anim.add_track(Animation.TYPE_METHOD)
			dup_anim.track_set_path(track_idx, relay_path)
			dup_anim.track_insert_key(
				track_idx,
				clampf(t_windup, 0.0, dup_anim.length),
				{"method": &"on_attack_windup", "args": []}
			)
			dup_anim.track_insert_key(
				track_idx,
				clampf(t_enable, 0.0, dup_anim.length),
				{"method": &"on_hitbox_enable", "args": []}
			)
			dup_anim.track_insert_key(
				track_idx,
				clampf(t_disable, 0.0, dup_anim.length),
				{"method": &"on_hitbox_disable", "args": []}
			)
		new_lib.add_animation(raw_name, dup_anim)
	anim.remove_animation_library("")
	anim.add_animation_library("", new_lib)


func _update_actor(actor: BossActor, index: int, ctrl: BossController, delta: float) -> void:
	var pos: Vector2 = _manager.positions[index]
	actor.position = Vector3(pos.x, 0.0, pos.y)

	var flash: float = clampf(_manager.flash_timers[index] * _inv_flash_time, 0.0, 1.0)
	var flags: int = _manager.statuses.flags[index]
	var tele_glow: float = actor.telegraph_glow
	if ctrl != null and ctrl.state == BossController.STATE_WINDUP:
		var dur: float = maxf(ctrl.windup_duration(), 0.05)
		tele_glow = maxf(tele_glow, clampf(ctrl.windup_elapsed() / dur, 0.15, 1.0))
	else:
		actor.telegraph_glow = move_toward(actor.telegraph_glow, 0.0, delta * 4.0)
		tele_glow = actor.telegraph_glow
	for mat: ShaderMaterial in actor.materials:
		mat.set_shader_parameter(&"flash_amount", flash)
		mat.set_shader_parameter(&"status_flags", flags)
		mat.set_shader_parameter(&"telegraph_glow", tele_glow)

	if actor.manual_pose:
		return

	var vel: Vector2 = _manager.velocities[index]
	var speed_sq: float = vel.x * vel.x + vel.y * vel.y
	var look_dir: Vector2 = Vector2.ZERO
	if ctrl != null and ctrl.state == BossController.STATE_WINDUP:
		look_dir = ctrl.aim_direction()
	elif speed_sq > MOVE_SPEED_SQ_EPS:
		look_dir = vel.normalized()
	elif _battle != null:
		var to_p: Vector2 = _battle.motor.position - pos
		if to_p.length_squared() > 0.0025:
			look_dir = to_p.normalized()
	if look_dir.length_squared() > 0.001:
		# glTF 匯出正面朝 +Z，節點繞 Y 旋轉 atan2(x, z) 即可面向目標方向
		var target_yaw: float = atan2(look_dir.x, look_dir.y)
		actor.rotation.y = lerp_angle(
			actor.rotation.y, target_yaw, 1.0 - exp(-TURN_RATE * maxf(delta, 0.0))
		)

	if actor.anim == null:
		return
	if (flags & FLAG_FREEZE) != 0:
		actor.anim.speed_scale = 0.0
		return

	var in_windup: bool = ctrl != null and ctrl.state == BossController.STATE_WINDUP
	if in_windup:
		var atk_sig: int = ctrl.casts_done * 100 + ctrl.attack_index
		if not actor.was_in_windup or actor.last_cast_sig != atk_sig:
			actor.was_in_windup = true
			actor.last_cast_sig = atk_sig
			var skill_id: String = str(ctrl.current_attack().get("id", ""))
			var clip_name: String = _pick_attack_clip(actor, skill_id)
			var cmeta: Dictionary = (actor.meta.get("clips", {}) as Dictionary).get(clip_name, {})
			var peak_t: float = float(cmeta.get("attack_peak_time_s", 0.7))
			var windup_s: float = maxf(ctrl.windup_duration(), 0.15)
			var play_speed: float = clampf(peak_t / windup_s, 0.55, 2.2)
			actor.anim.speed_scale = play_speed
			actor.anim.play(clip_name, 0.08, 1.0)
			actor.current_clip = clip_name
		return

	actor.was_in_windup = false
	# 攻擊揮擊收尾期間不立刻打斷，讓動作自然播完或過峰值後再切回移動／待機
	if (
		(actor.current_clip == "attack" or actor.current_clip.begins_with("attack_"))
		and actor.anim.is_playing()
	):
		return

	if speed_sq > MOVE_SPEED_SQ_EPS and actor.anim.has_animation("move"):
		var move_meta: Dictionary = (actor.meta.get("clips", {}) as Dictionary).get("move", {})
		var stride: float = maxf(float(move_meta.get("stride_m", 2.4)), 0.5) * actor.scale.x
		var dur: float = maxf(float(move_meta.get("duration_s", 0.8)), 0.1)
		var speed: float = sqrt(speed_sq)
		actor.anim.speed_scale = clampf((speed * dur) / stride, 0.45, 1.8)
		if actor.current_clip != "move" or not actor.anim.is_playing():
			actor.anim.play("move", CROSSFADE_SEC)
			actor.current_clip = "move"
	elif actor.anim.has_animation("idle"):
		actor.anim.speed_scale = 1.0
		if actor.current_clip != "idle" or not actor.anim.is_playing():
			actor.anim.play("idle", CROSSFADE_SEC)
			actor.current_clip = "idle"


func _pick_attack_clip(actor: BossActor, skill_id: String) -> String:
	var map_dict: Dictionary = actor.meta.get("skill_clip_map", {})
	var candidate: String = str(map_dict.get(skill_id, "attack"))
	if actor.anim.has_animation(candidate):
		return candidate
	if actor.anim.has_animation("attack"):
		return "attack"
	for cname: StringName in actor.anim.get_animation_list():
		if str(cname).begins_with("attack"):
			return str(cname)
	return "idle"


func _begin_death(actor: BossActor) -> void:
	actor.dying = true
	actor.death_age = 0.0
	for mat: ShaderMaterial in actor.materials:
		mat.set_shader_parameter(&"flash_amount", 0.0)
		mat.set_shader_parameter(&"status_flags", 0)
		mat.set_shader_parameter(&"telegraph_glow", 0.0)
	if actor.anim != null and actor.anim.has_animation("death"):
		actor.anim.speed_scale = 1.0
		actor.anim.play("death", 0.08)
		actor.current_clip = "death"
		actor.death_dur = actor.anim.get_animation("death").length
	else:
		actor.death_dur = 0.5
	_corpses.append(actor)


func _update_corpses(delta: float) -> void:
	var idx: int = 0
	while idx < _corpses.size():
		var actor: BossActor = _corpses[idx]
		actor.death_age += delta
		var sink_start: float = actor.death_dur + DEATH_HOLD_SEC
		if actor.death_age >= sink_start + DEATH_SINK_SEC:
			actor.queue_free()
			_corpses.remove_at(idx)
			continue
		if actor.death_age > sink_start:
			var t: float = clampf((actor.death_age - sink_start) / DEATH_SINK_SEC, 0.0, 1.0)
			actor.position.y = -t * DEATH_SINK_DEPTH * maxf(1.0, actor.scale.y)
		idx += 1


static func _find_type(root: Node, type_name: String) -> Node:
	if root.is_class(type_name):
		return root
	for child: Node in root.get_children():
		var found: Node = _find_type(child, type_name)
		if found != null:
			return found
	return null


static func _collect_meshes(root: Node, out: Array[MeshInstance3D]) -> void:
	if root is MeshInstance3D:
		out.append(root as MeshInstance3D)
	for child: Node in root.get_children():
		_collect_meshes(child, out)


class BossActor:
	extends Node3D
	var uid: int = 0
	var asset_id: String = ""
	var meta: Dictionary = {}
	var model: Node3D
	var skeleton: Skeleton3D
	var anim: AnimationPlayer
	var relay: BossEventRelay
	var materials: Array[ShaderMaterial] = []
	var current_clip: String = ""
	var was_in_windup: bool = false
	var last_cast_sig: int = -1
	var manual_pose: bool = false
	var telegraph_glow: float = 0.0
	var dying: bool = false
	var death_age: float = 0.0
	var death_dur: float = 1.5
	var event_log: Array[Dictionary] = []


class BossEventRelay:
	extends Node
	var owner_actor: BossActor

	func on_attack_windup() -> void:
		if owner_actor == null:
			return
		owner_actor.telegraph_glow = 0.65
		(
			owner_actor
			. event_log
			. append(
				{
					"method": "on_attack_windup",
					"clip": owner_actor.current_clip,
					"time_msec": Time.get_ticks_msec(),
				}
			)
		)

	func on_hitbox_enable() -> void:
		if owner_actor == null:
			return
		owner_actor.telegraph_glow = 1.0
		(
			owner_actor
			. event_log
			. append(
				{
					"method": "on_hitbox_enable",
					"clip": owner_actor.current_clip,
					"time_msec": Time.get_ticks_msec(),
				}
			)
		)

	func on_hitbox_disable() -> void:
		if owner_actor == null:
			return
		owner_actor.telegraph_glow = 0.0
		(
			owner_actor
			. event_log
			. append(
				{
					"method": "on_hitbox_disable",
					"clip": owner_actor.current_clip,
					"time_msec": Time.get_ticks_msec(),
				}
			)
		)
