extends AutoTestScenario
## pilot_character：角色試作（docs/reports/pilot-character-f.md）在灰燼原野的樣子。
## 把灰盒玩家的膠囊換成 PilotAvatar（分檔 rig_f.glb + body_head_f.glb + parts/*.glb，或單檔備援）。
## 預設截圖：三個動作戰鬥鏡頭與近拍、臉部特寫與眨眼對照、四種穿法遮罩與 AO 開關對照。
## --outfit_matrix=1：拍 hair_f_01 戴／脫 × 法袍三件（top/bottom/shoes）全部 16 種穿脫組合，另附 1 張帽線裁切驗證。
## --sheet=1：拍動作拼圖（每個動作 8 格 × 正面／側面／背面）。
## --at=<動作>:<格>：拍指定影格（30 fps，從 1 起算）五個視角近拍。
## --no_shadow=1：關掉方向光陰影。
## --play=1：用 AnimationTree 實際走一段、停下、施法並連拍。

const ARENA_SCENE: String = "res://game/arena/arena.tscn"
const MAP_ID: String = "map_ashen_marches"
const CLIPS: Array[String] = ["idle", "run", "cast"]
## 骨架最少骨數（Mixamo 65 + 裙片 3；啟用側護骨與長髮骨為 70～72 根）。
const MIN_BONE_COUNT: int = 68
const MAX_BONE_COUNT: int = 74
## 身體網格高度（公尺）。
const MODEL_HEIGHT: float = 1.70
const HEIGHT_TOLERANCE: float = 0.05
## 近拍：鏡頭到角色的水平距離、高度，對準的高度。
const CLOSE_DISTANCE: float = 4.2
const CLOSE_HEIGHT: float = 1.6
const CLOSE_TARGET_HEIGHT: float = 0.9
## 臉部特寫：鏡頭距離、對準的高度。
const FACE_DISTANCE: float = 0.9
const FACE_HEIGHT: float = 1.58
const DEFAULT_TIME: String = "noon"
const DEFAULT_WEATHER: String = "clear"
const SHEET_RATIOS: Array[float] = [0.0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875]
const SHEET_VIEWS: Dictionary[String, float] = {"front": 0.0, "side": PI / 2.0, "back": PI}
const AT_VIEWS: Dictionary[String, float] = {
	"front": 0.0, "front_l": PI / 4.0, "side": PI / 2.0, "back": PI, "front_r": -PI / 4.0
}
const CLIP_FPS: float = 30.0
## --play：往哪裡走（相對起點，公尺）、走多久、拍照間隔。
const PLAY_MOVE: Vector2 = Vector2(8.0, 3.0)
const PLAY_MOVE_TIME: float = 2.0
const PLAY_STILL_TIME: float = 0.75
const PLAY_SHOT_INTERVAL: float = 0.25
const PLAY_CAST_INTERVAL: float = 1.2
## --play 的跟拍鏡頭：相對角色的位置（世界座標）、對準的高度。
const PLAY_CAMERA_OFFSET: Vector3 = Vector3(3.2, 1.7, 3.2)
const PLAY_CAMERA_TARGET: float = 0.9

var _arena: Arena
var _avatar: PilotAvatar
var _close_camera: Camera3D


func run() -> void:
	if not check(PilotAvatar.available(), "試作模型存在（不進版控，先跑 tools/pipeline/run.py）"):
		return
	Arena.map_override = MAP_ID
	Arena.requested_class_id = "mage"
	Arena.level_up_draft = false
	get_tree().change_scene_to_file(ARENA_SCENE)
	await wait_frames(3)
	_arena = get_tree().current_scene as Arena
	if not check(_arena != null, "已載入灰燼原野"):
		return
	_arena.debug_panel.set_invincible(true)
	# 不生怪：沒有目標就不會自動攻擊，施法由情境自己觸發
	_arena.spawner.enabled = false
	_arena.enemies.clear()
	var time_id: String = args.get("time", DEFAULT_TIME)
	var weather_id: String = args.get("weather", DEFAULT_WEATHER)
	_arena._apply_ambience(RunAmbience.make(Arena._ambience_config(), time_id, weather_id))
	print("[pilot_character] 光照 %s／%s" % [time_id, weather_id])
	if args.has("no_shadow"):
		for light: Node in _arena.find_children("*", "DirectionalLight3D", true, false):
			(light as DirectionalLight3D).shadow_enabled = false
	if not _attach_model():
		return
	await wait_seconds(1.0)
	if args.has("outfit_matrix"):
		await _outfit_matrix()
	elif args.has("sheet"):
		await _sheet()
	elif args.has("at"):
		if args.has("hair"):
			_avatar.equip_part("hair", str(args["hair"]))
		if args.has("hat"):
			_avatar.set_headgear_visible(str(args["hat"]) == "1")
		var spec: PackedStringArray = str(args["at"]).split(":")
		var clip: String = spec[0]
		var seconds: float = (float(spec[1]) - 1.0) / CLIP_FPS
		_avatar.pose(clip, seconds / _avatar.anim.get_animation(clip).length)
		await wait_frames(2)
		for view: String in AT_VIEWS:
			await _close_shot("at_%s" % view, AT_VIEWS[view], 2.6, 1.3, 1.0)
	elif args.has("play"):
		await _play()
	else:
		await _default_shots()


func _default_shots() -> void:
	for clip: String in CLIPS:
		await _pose(clip, 0.5)
		await screenshot("%s_combat" % clip)
		await _close_shot("%s_close" % clip)
	await _pose("idle", 0.3)
	_avatar.set_blink(0.0)
	_avatar.set_gaze(Vector2.ZERO)
	await _close_shot("face_close", 0.0, FACE_DISTANCE, FACE_HEIGHT, FACE_HEIGHT)
	await _close_shot("face_close_side", PI / 4.0, FACE_DISTANCE, FACE_HEIGHT, FACE_HEIGHT)
	_avatar.set_gaze(Vector2(0.045, -0.015))
	await _close_shot("face_gaze_l", 0.0, FACE_DISTANCE, FACE_HEIGHT, FACE_HEIGHT)
	_avatar.set_gaze(Vector2(-0.045, 0.015))
	await _close_shot("face_gaze_r", 0.0, FACE_DISTANCE, FACE_HEIGHT, FACE_HEIGHT)
	_avatar.set_gaze(Vector2.ZERO)
	_avatar.set_blink(0.5)
	await _close_shot("face_blink_half", 0.0, FACE_DISTANCE, FACE_HEIGHT, FACE_HEIGHT)
	_avatar.set_blink(1.0)
	await _close_shot("face_blink_closed", 0.0, FACE_DISTANCE, FACE_HEIGHT, FACE_HEIGHT)
	_avatar.set_blink(0.0)
	_avatar.body_material.set_shader_parameter("eye_mask", null)
	await _close_shot("face_close_plain", 0.0, FACE_DISTANCE, FACE_HEIGHT, FACE_HEIGHT)
	_avatar._apply_eyes(_avatar.body_material)
	_avatar.wear(["top", "bottom", "shoes"])
	await _close_shot("outfit_full_close")
	_avatar.wear(["bottom", "shoes"])
	await _close_shot("outfit_no_top_close")
	_avatar.wear(["top", "shoes"])
	await _close_shot("outfit_no_bottom_close")
	_avatar.wear(["top", "bottom"])
	await _close_shot("outfit_no_shoes_close")
	_avatar.wear(["top", "bottom", "shoes"])
	_avatar.set_ao(false)
	await _close_shot("outfit_full_close_noao")
	await _pose("cast", 0.5)
	await _close_shot("cast_close_noao")
	_avatar.set_ao(true)
	await _hair_headgear_shots()
	await _props_grip_shots()


## 驗證髮色染色＋頭皮同步（#1c1b20 曜石黑），以及有頭飾／長髮時之最厚組合戴帽與脫帽特寫。
func _hair_headgear_shots() -> void:
	await _pose("idle", 0.3)
	_avatar.set_blink(0.0)
	_avatar.set_gaze(Vector2.ZERO)
	_avatar.wear(["top", "bottom", "shoes"])
	if _avatar.is_split:
		_avatar.set_part_tint("hair", Color.html("#1c1b20"), 1.0)
		await _close_shot("hair_tint_obsidian", 0.0, FACE_DISTANCE * 1.15, FACE_HEIGHT, FACE_HEIGHT)
		_avatar.set_part_tint("hair", Color(1.0, 1.0, 1.0), 0.0)
	var hairs: Array[String] = _avatar.available_parts("hair")
	var has_long_hair: bool = hairs.has("hair_f_long_black")
	if has_long_hair:
		_avatar.equip_part("hair", "hair_f_long_black")
	if _avatar.parts.has("headgear"):
		_avatar.set_headgear_visible(true)
		_avatar.pose_with_shield("idle", 0.3, true)
		await wait_frames(2)
		await _close_shot("combo_hat_front", 0.0, 2.8, 1.55, 1.15)
		await _close_shot("combo_hat_side", PI / 2.0, 2.8, 1.55, 1.15)
		await _close_shot("combo_hat_back", PI, 2.8, 1.55, 1.15)
		await _close_shot("combo_hat_head_close", PI / 6.0, 1.45, 1.68, 1.58)
		_avatar.pose_with_shield("run", 0.5, true)
		await wait_frames(2)
		await _close_shot("combo_hat_run_front", 0.0, 2.8, 1.55, 1.15)
		await _close_shot("combo_hat_run_side", PI / 2.0, 2.8, 1.55, 1.15)
		await _close_shot("combo_hat_run_back", PI, 2.8, 1.55, 1.15)
		_avatar.set_headgear_visible(false)
		_avatar.set_shield_visible(false)
		await _pose("idle", 0.3)
		await _close_shot("combo_nohat_front", 0.0, 2.5, 1.55, 1.25)
		await _close_shot("combo_nohat_side", PI / 2.0, 2.5, 1.55, 1.25)
		await _close_shot("combo_nohat_back", PI, 2.5, 1.55, 1.25)
		await _pose("run", 0.5)
		await _close_shot("combo_nohat_run_side", PI / 2.0, 2.6, 1.55, 1.25)
		await _close_shot("combo_nohat_run_back", PI, 2.6, 1.55, 1.25)
	if has_long_hair and hairs.has("hair_f_01"):
		_avatar.equip_part("hair", "hair_f_01")


## 拍攝右手法杖與左手圓盾的全身與手掌握點特寫。
func _props_grip_shots() -> void:
	_avatar.set_blink(0.0)
	await _pose("idle", 0.3)
	if _avatar.socket_hand_r != null:
		await _socket_closeup("grip_staff_r_close", _avatar.socket_hand_r, -PI / 5.0, 0.80)
		await _socket_closeup("grip_staff_r_side", _avatar.socket_hand_r, -PI * 0.55, 0.78)
	if _avatar.shield != null:
		_avatar.pose_with_shield("idle", 0.3, true)
		await wait_frames(2)
		await _close_shot("idle_shield_close")
		await _socket_closeup("grip_shield_l_front", _avatar.socket_hand_l, PI * 0.35, 1.25)
		await _socket_closeup("grip_shield_l_back", _avatar.socket_hand_l, PI * 0.78, 0.95)
		_avatar.pose_with_shield("run", 0.5, true)
		await wait_frames(2)
		await _close_shot("run_shield_close")
		_avatar.set_shield_visible(false)
	await _pose("cast", 0.18)
	await _close_shot("cast_windup_close", -PI / 8.0)
	await _pose("cast", 0.46)
	await _close_shot("cast_apex_side", -PI / 3.0)
	if _avatar.socket_hand_r != null:
		await _socket_closeup("cast_hand_close", _avatar.socket_hand_r, -PI / 5.0, 0.78)
	await _pose("cast", 0.85)
	await _close_shot("cast_recover_close")


func _socket_closeup(step: String, target_node: Node3D, yaw: float, distance: float) -> void:
	var player: Node3D = _arena.get_node("%Player") as Node3D
	var center: Vector3 = target_node.global_position
	var main_camera: Camera3D = get_viewport().get_camera_3d()
	var front: Vector3 = -player.global_basis.z
	var offset: Vector3 = (front * distance).rotated(Vector3.UP, yaw) + Vector3(0.0, 0.12, 0.0)
	_close_camera.global_position = center + offset
	_close_camera.look_at(center, Vector3.UP)
	_close_camera.make_current()
	await wait_frames(2)
	await screenshot(step)
	main_camera.make_current()
	await wait_frames(1)


## 拍攝 hair_f_01 戴／脫 × 法袍三件全部 16 種組合，以及帽線遮罩驗證。
func _outfit_matrix() -> void:
	await _pose("idle", 0.3)
	_avatar.set_blink(0.0)
	var flags: Array[bool] = [true, false]
	for hair_on: bool in flags:
		_avatar.set_hair_visible(hair_on)
		for top_on: bool in flags:
			for bottom_on: bool in flags:
				for shoes_on: bool in flags:
					var worn: Array[String] = []
					if top_on:
						worn.append("top")
					if bottom_on:
						worn.append("bottom")
					if shoes_on:
						worn.append("shoes")
					_avatar.wear(worn)
					var label: String = (
						"matrix_h%d_t%d_b%d_s%d"
						% [int(hair_on), int(top_on), int(bottom_on), int(shoes_on)]
					)
					await _close_shot(label)
	_avatar.set_hair_visible(true)
	_avatar.wear(["top", "bottom", "shoes"])
	_avatar.set_hide_crown(true)
	await _close_shot("matrix_hair_cap_preview", PI / 6.0, 2.2, 1.55, 1.48)
	_avatar.set_hide_crown(false)


func _sheet() -> void:
	for clip: String in CLIPS:
		for index: int in SHEET_RATIOS.size():
			await _pose(clip, SHEET_RATIOS[index])
			for view: String in SHEET_VIEWS:
				await _close_shot("sheet_%s_%d_%s" % [clip, index, view], SHEET_VIEWS[view])


## 實際跑 AnimationTree：用 debug 的移動輸入走一段、停下、連續施法。
func _play() -> void:
	_avatar.start_tree("cast")
	var shots: int = 0
	var elapsed: float = 0.0
	var next_shot: float = 0.0
	var next_cast: float = PLAY_MOVE_TIME + PLAY_STILL_TIME
	var total: float = PLAY_MOVE_TIME + PLAY_STILL_TIME + PLAY_CAST_INTERVAL * 2.0
	_arena.motor.set_destination(_arena.motor.position + PLAY_MOVE)
	var stopped: bool = false
	var player: Node3D = _arena.get_node("%Player") as Node3D
	_close_camera.make_current()
	while elapsed < total:
		var center: Vector3 = player.global_position
		_close_camera.global_position = center + PLAY_CAMERA_OFFSET
		_close_camera.look_at(center + Vector3(0.0, PLAY_CAMERA_TARGET, 0.0), Vector3.UP)
		if elapsed >= PLAY_MOVE_TIME and not stopped:
			_arena.motor.clear_destination()
			stopped = true
		if elapsed >= next_cast:
			_avatar.cast(PLAY_CAST_INTERVAL)
			next_cast += PLAY_CAST_INTERVAL
		if elapsed >= next_shot:
			await screenshot("play_%02d" % shots)
			shots += 1
			next_shot += PLAY_SHOT_INTERVAL
		await get_tree().process_frame
		elapsed += get_process_delta_time()


func _attach_model() -> bool:
	var player: Node3D = _arena.get_node("%Player") as Node3D
	# 和 arena --pilot_model 走同一段程式（部件缺少時 arena 會 push_warning，情境因此失敗）
	_arena.models.build_pilot_avatar()
	_avatar = _arena.models.pilot_avatar
	if not check(_avatar != null, "arena 建出 PilotAvatar"):
		return false
	var skeleton: Skeleton3D = _avatar.skeleton
	var head_y: float = -1.0
	for bone: int in skeleton.get_bone_count():
		if skeleton.get_bone_name(bone).ends_with("HeadTop_End"):
			var rest: Transform3D = skeleton.global_transform * skeleton.get_bone_global_rest(bone)
			head_y = rest.origin.y - player.global_position.y
	print(
		(
			"[pilot_character] 模式=%s；頭頂骨靜止高度 %.3f m；骨架縮放 %s"
			% [
				"split" if _avatar.is_split else "combined",
				head_y,
				str(skeleton.global_transform.basis.get_scale()),
			]
		)
	)
	check(absf(head_y - MODEL_HEIGHT) <= HEIGHT_TOLERANCE, "頭頂高度在 %.2f m 誤差內" % MODEL_HEIGHT)
	var bcount: int = skeleton.get_bone_count()
	check(
		bcount >= MIN_BONE_COUNT and bcount <= MAX_BONE_COUNT,
		"骨架骨數 %d 位於 %d～%d 範圍" % [bcount, MIN_BONE_COUNT, MAX_BONE_COUNT]
	)
	if _avatar.is_split:
		check(_avatar.socket_hand_r != null, "右手掛點 socket_hand_r 存在")
		check(_avatar.socket_hand_l != null, "左手掛點 socket_hand_l 存在")
		check(_avatar.staff != null and _avatar.staff.get_child_count() > 0, "右手法杖已掛載")
		check(_avatar.shield != null and _avatar.shield.get_child_count() > 0, "左手圓盾已掛載")
	for clip: String in CLIPS:
		if not check(_avatar.anim.has_animation(clip), "有動作 %s" % clip):
			return false
	_close_camera = Camera3D.new()
	_close_camera.fov = 30.0
	_arena.add_child(_close_camera)
	return true


func _pose(clip: String, ratio: float) -> void:
	_avatar.pose(clip, ratio)
	await wait_frames(2)


## yaw：鏡頭繞角色轉的角度（0 = 正面，PI / 2 = 側面）。
func _close_shot(
	step: String,
	yaw: float = 0.0,
	distance: float = CLOSE_DISTANCE,
	height: float = CLOSE_HEIGHT,
	target_height: float = CLOSE_TARGET_HEIGHT
) -> void:
	var player: Node3D = _arena.get_node("%Player") as Node3D
	var center: Vector3 = player.global_position
	var main_camera: Camera3D = get_viewport().get_camera_3d()
	var front: Vector3 = -player.global_basis.z
	var offset: Vector3 = (front * distance).rotated(Vector3.UP, yaw) + Vector3(0.0, height, 0.0)
	_close_camera.global_position = center + offset
	_close_camera.look_at(center + Vector3(0.0, target_height, 0.0), Vector3.UP)
	_close_camera.make_current()
	await wait_frames(2)
	await screenshot(step)
	main_camera.make_current()
	await wait_frames(1)
