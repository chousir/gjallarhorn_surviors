class_name PilotAvatar
extends Node3D
## 角色試作（docs/reports/pilot-character-f.md）的外觀：優先載入分檔
## （rig_f.glb + body_head_f.glb + parts/*.glb + props/*.glb），並保留單檔 pilot_f.glb 備援。
## 身體用 character_body.gdshader，可穿戴部件共用 character_part.gdshader。
## 動作用 AnimationTree：待機與跑步依移動速度交叉淡入，跑步的播放速度跟著移動速度；
## 持盾時同步疊加左手單臂軌道（idle__hand_l_shield / run__hand_l_shield）；
## 施法是 OneShot：站著時全身播，移動時只蓋上半身（脊椎以上），腿照跑。
## 給情境 pilot_character 與試玩用（arena 的命令列 --pilot_model）；模型檔不進版控，找不到時 available() 為 false。

const MODEL_DIR: String = "res://assets/models/review/pilot_f/"
const MANIFEST_PATH: String = MODEL_DIR + "character_manifest.json"
const RIG_PATH: String = MODEL_DIR + "rig_f.glb"
const BODY_PATH: String = MODEL_DIR + "body_head_f.glb"
const PARTS_DIR: String = MODEL_DIR + "parts/"
const PROPS_DIR: String = MODEL_DIR + "props/"
const STAFF_PROP_PATH: String = PROPS_DIR + "weapon_oak_staff.glb"
const SHIELD_PROP_PATH: String = PROPS_DIR + "shield_round_01.glb"
const MODEL_PATH: String = MODEL_DIR + "pilot_f.glb"
const MASK_PREFIX: String = MODEL_DIR + "pilot_f_mask_"
const BODY_SHADER: String = "res://game/player/character_body.gdshader"
const PART_SHADER: String = "res://game/player/character_part.gdshader"
const PARTS: Array[String] = ["body_head", "hair", "top", "bottom", "shoes"]
const GARMENTS: Array[String] = ["top", "bottom", "shoes"]
const WEARABLE_SLOTS: Array[String] = ["hair", "headgear", "top", "bottom", "shoes"]
const OPTIONAL_SLOTS: Array[String] = ["headgear"]
const DEFAULT_PART_IDS: Dictionary[String, String] = {
	"hair": "hair_f_01",
	"headgear": "",
	"top": "top_robe_f",
	"bottom": "bottom_robe_f",
	"shoes": "shoes_robe_f",
}
const LOOPED: Array[String] = ["idle", "run", "idle__hand_l_shield", "run__hand_l_shield"]
## 模型正面朝 +Z（glTF），玩家節點的正面是 -Z（Arena.facing_to_yaw）。
const MODEL_YAW: float = PI
## 灰盒法杖備援參數（僅於找不到 props/weapon_oak_staff.glb 時使用）。
const STAFF_LENGTH: float = 1.7
const STAFF_GRIP: float = 1.05
const STAFF_RADIUS: float = 0.016
const STAFF_COLOR: Color = Color(0.36, 0.25, 0.16)
const CRYSTAL_RADIUS: float = 0.05
const CRYSTAL_COLOR: Color = Color(0.55, 0.8, 1.0)
const CRYSTAL_GLOW: float = 1.6
## 跑步動作原本的前進速度（公尺／秒）：2.935 m ÷ 21 格 ÷ 30 fps。
const RUN_CLIP_SPEED: float = 4.19
const RUN_SPEED_MIN: float = 0.6
const RUN_SPEED_MAX: float = 1.6
## 移動速度超過這個值算在跑（公尺／秒）；待機與跑步的交叉淡入時間（秒）。
const MOVING_SPEED: float = 0.3
const LOCOMOTION_BLEND: float = 0.18
## 施法：淡入淡出時間、最短的播放時間（攻擊間隔比片段短時加速播放）。
const CAST_FADE_IN: float = 0.12
const CAST_FADE_OUT: float = 0.25
const CAST_MIN_TIME: float = 0.6
## 眨眼：間隔（秒，隨機）、快閉、停留、慢張、雙眨機率與間隔。
const BLINK_INTERVAL: Vector2 = Vector2(2.4, 5.4)
const BLINK_CLOSE: float = 0.055
const BLINK_HOLD: float = 0.032
const BLINK_OPEN: float = 0.125
const DOUBLE_BLINK_CHANCE: float = 0.22
const DOUBLE_BLINK_GAP: float = 0.13
## 待機微眼動（Micro-Saccade）：換焦間隔、最大水平／垂直偏移、追蹤速率。
const GAZE_INTERVAL: Vector2 = Vector2(0.85, 2.35)
const GAZE_RANGE: Vector2 = Vector2(0.045, 0.025)
const GAZE_SMOOTH: float = 14.0
## 施法與左手持盾單臂層的起始骨頭（名稱結尾）。
const UPPER_BODY_ROOT: String = "Spine1"
const LEFT_ARM_ROOT: String = "LeftArm"

var model: Node3D
var anim: AnimationPlayer
var tree: AnimationTree
var skeleton: Skeleton3D
var body_material: ShaderMaterial
var parts: Dictionary[String, MeshInstance3D] = {}
var part_materials: Dictionary[String, ShaderMaterial] = {}
var is_split: bool = false
var socket: Node3D
var socket_hand_r: Node3D
var socket_hand_l: Node3D
var socket_head: Node3D
var staff: Node3D
var shield: Node3D
## 眨眼與微眼動（情境固定畫面時用 set_blink / set_gaze 會暫停自動更新）。
var blink_enabled: bool = true
var gaze_enabled: bool = true
var _cast_clip: String = "cast"
var _run_blend: float = 0.0
var _moving: bool = false
var _shield_visible: bool = false
var _pose_tree_mode: bool = false
var _blink_wait: float = 1.0
var _blink_time: float = -1.0
var _double_blink_queued: bool = false
var _gaze_wait: float = 0.6
var _gaze_current: Vector2 = Vector2.ZERO
var _gaze_target: Vector2 = Vector2.ZERO
var _blink_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _hide_masks: Dictionary[String, Texture2D] = {}
var _scalp_mask: Texture2D
var _eyes_mask_path: String = ""
var _eyes_json_path: String = ""
var _available_parts: Dictionary[String, Array] = {}
var _active_part_ids: Dictionary[String, String] = {}
var _part_meta: Dictionary[String, Dictionary] = {}
var _hair_requested_visible: bool = true
var _headgear_visible: bool = false
var _hair_tint_override: Color = Color(1.0, 1.0, 1.0)
var _hair_tint_strength: float = 0.0


static func split_available() -> bool:
	return ResourceLoader.exists(RIG_PATH) and ResourceLoader.exists(BODY_PATH)


static func available() -> bool:
	return split_available() or ResourceLoader.exists(MODEL_PATH)


## 載入模型、換材質、掛法杖與圓盾、建 AnimationTree。缺東西時回傳 false（missing 說明缺什麼）。
func setup(missing: Array[String]) -> bool:
	if split_available():
		return _setup_split(missing)
	return _setup_combined(missing)


func _setup_split(missing: Array[String]) -> bool:
	is_split = true
	model = (load(RIG_PATH) as PackedScene).instantiate() as Node3D
	model.rotation.y = MODEL_YAW
	add_child(model)
	skeleton = _find(model, "Skeleton3D") as Skeleton3D
	anim = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	socket_hand_r = model.find_child("socket_hand_r", true, false) as Node3D
	socket_hand_l = model.find_child("socket_hand_l", true, false) as Node3D
	socket_head = model.find_child("socket_head", true, false) as Node3D
	socket = socket_hand_r
	if socket == null:
		socket = model.find_child("staff_socket", true, false) as Node3D
	if skeleton == null:
		missing.append("Skeleton3D")
	if anim == null:
		missing.append("AnimationPlayer")
	if socket == null:
		missing.append("socket_hand_r")
	if not missing.is_empty():
		return false

	var body_mesh: MeshInstance3D = _attach_split_mesh(BODY_PATH, "body_head")
	if body_mesh == null:
		missing.append("body_head")
	else:
		parts["body_head"] = body_mesh

	_load_manifest()
	for slot: String in WEARABLE_SLOTS:
		var part_id: String = _pick_initial_part_id(slot)
		if part_id.is_empty():
			if not OPTIONAL_SLOTS.has(slot):
				missing.append(DEFAULT_PART_IDS.get(slot, slot))
			continue
		if not _mount_part(slot, part_id):
			if not OPTIONAL_SLOTS.has(slot):
				missing.append(part_id)

	if not missing.is_empty():
		return false

	_eyes_mask_path = MODEL_DIR + "body_head_f_mask_eyes.png"
	_eyes_json_path = MODEL_DIR + "body_head_f_eyes.json"
	return _finalize_setup()


func _setup_combined(missing: Array[String]) -> bool:
	is_split = false
	model = (load(MODEL_PATH) as PackedScene).instantiate() as Node3D
	model.rotation.y = MODEL_YAW
	add_child(model)
	for part: String in PARTS:
		var mesh: MeshInstance3D = model.find_child(part, true, false) as MeshInstance3D
		if mesh == null:
			missing.append(part)
			continue
		parts[part] = mesh
	skeleton = _find(model, "Skeleton3D") as Skeleton3D
	anim = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	socket = model.find_child("staff_socket", true, false) as Node3D
	if skeleton == null:
		missing.append("Skeleton3D")
	if anim == null:
		missing.append("AnimationPlayer")
	if socket == null:
		missing.append("staff_socket")
	if not missing.is_empty():
		return false
	for slot: String in GARMENTS:
		var hide_path: String = MASK_PREFIX + "hide_%s.png" % slot
		if ResourceLoader.exists(hide_path):
			_hide_masks[slot] = load(hide_path) as Texture2D
	var scalp_path: String = MASK_PREFIX + "scalp_hair.png"
	if ResourceLoader.exists(scalp_path):
		_scalp_mask = load(scalp_path) as Texture2D
	_eyes_mask_path = MASK_PREFIX + "eyes.png"
	_eyes_json_path = MASK_PREFIX + "eyes.json"
	return _finalize_setup()


func _finalize_setup() -> bool:
	for clip: String in LOOPED:
		if anim.has_animation(clip):
			anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	body_material = _make_body_material()
	parts["body_head"].material_override = body_material
	_sync_hair_color_to_body()
	set_hair_visible(true)
	set_headgear_visible(parts.has("headgear"))
	wear(GARMENTS)
	_attach_staff()
	_attach_shield()
	set_shield_visible(false)
	return true


func _load_manifest() -> void:
	_available_parts.clear()
	if not FileAccess.file_exists(MANIFEST_PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST_PATH))
	if not (parsed is Dictionary):
		return
	var parts_map: Variant = (parsed as Dictionary).get("parts", {})
	if not (parts_map is Dictionary):
		return
	for slot_key: Variant in (parts_map as Dictionary).keys():
		var arr: Variant = (parts_map as Dictionary)[slot_key]
		if arr is Array:
			_available_parts[str(slot_key)] = (arr as Array).duplicate()


func _pick_initial_part_id(slot: String) -> String:
	var avail: Array = _available_parts.get(slot, [])
	if not avail.is_empty():
		return str(avail[avail.size() - 1])
	return DEFAULT_PART_IDS.get(slot, "")


func _load_part_meta(part_id: String) -> Dictionary:
	var meta_path: String = PARTS_DIR + "%s.meta.json" % part_id
	if not FileAccess.file_exists(meta_path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(meta_path))
	if parsed is Dictionary:
		return parsed as Dictionary
	return {}


func _mount_part(slot: String, part_id: String) -> bool:
	var glb_path: String = PARTS_DIR + "%s.glb" % part_id
	if not ResourceLoader.exists(glb_path):
		return false
	var mesh_inst: MeshInstance3D = _attach_split_mesh(glb_path, part_id)
	if mesh_inst == null:
		return false
	if parts.has(slot) and is_instance_valid(parts[slot]):
		parts[slot].queue_free()
	parts[slot] = mesh_inst
	_active_part_ids[slot] = part_id
	var meta_doc: Dictionary = _load_part_meta(part_id)
	_part_meta[slot] = meta_doc
	var pmat: ShaderMaterial = _make_part_material(mesh_inst, part_id, meta_doc, slot)
	mesh_inst.material_override = pmat
	part_materials[slot] = pmat
	var hide_path: String = PARTS_DIR + "%s_mask_hide.png" % part_id
	if ResourceLoader.exists(hide_path):
		_hide_masks[slot] = load(hide_path) as Texture2D
	else:
		_hide_masks.erase(slot)
	if slot == "hair":
		var scalp_path: String = PARTS_DIR + "%s_mask_scalp.png" % part_id
		_scalp_mask = load(scalp_path) as Texture2D if ResourceLoader.exists(scalp_path) else null
		var def_tint: Variant = meta_doc.get("default_tint", null)
		if def_tint is String and not (def_tint as String).is_empty():
			_hair_tint_override = Color.html(def_tint as String)
			_hair_tint_strength = 1.0
		else:
			_hair_tint_override = Color(1.0, 1.0, 1.0)
			_hair_tint_strength = 0.0
	return true


## 查詢某槽位在 manifest 中可用的分檔部件 ID 清單。
func available_parts(slot: String) -> Array[String]:
	var out: Array[String] = []
	for item: Variant in _available_parts.get(slot, []):
		out.append(str(item))
	return out


## 切換單一槽位的分檔部件（空字串則卸除該槽位顯示）。
func equip_part(slot: String, part_id: String) -> bool:
	if not is_split:
		return false
	if part_id.is_empty():
		if parts.has(slot):
			parts[slot].visible = false
		if slot == "headgear":
			_headgear_visible = false
			_sync_headgear_hair_mode()
		elif slot == "hair":
			set_hair_visible(false)
		return true
	if not _mount_part(slot, part_id):
		return false
	if slot == "hair":
		_sync_hair_color_to_body()
		set_hair_visible(_hair_requested_visible)
		_sync_headgear_hair_mode()
	elif slot == "headgear":
		_headgear_visible = true
		parts["headgear"].visible = true
		_sync_headgear_hair_mode()
	elif GARMENTS.has(slot) and body_material != null:
		body_material.set_shader_parameter("hide_%s" % slot, _hide_masks.get(slot, null))
	return true


## 從獨立部件 .glb 取出第一個（或同名）MeshInstance3D 並掛載至共用 Skeleton3D。
func _attach_split_mesh(glb_path: String, expected_name: String) -> MeshInstance3D:
	var scene: PackedScene = load(glb_path) as PackedScene
	if scene == null:
		return null
	var wrapper: Node3D = scene.instantiate() as Node3D
	var mesh_inst: MeshInstance3D = wrapper.find_child(expected_name, true, false) as MeshInstance3D
	if mesh_inst == null:
		mesh_inst = _find(wrapper, "MeshInstance3D") as MeshInstance3D
	if mesh_inst == null:
		wrapper.free()
		return null
	var saved_xform: Transform3D = mesh_inst.transform
	mesh_inst.get_parent().remove_child(mesh_inst)
	mesh_inst.owner = null
	skeleton.add_child(mesh_inst)
	mesh_inst.transform = saved_xform
	mesh_inst.skeleton = mesh_inst.get_path_to(skeleton)
	wrapper.free()
	return mesh_inst


## 只顯示 worn 裡的衣服，身體只用這幾件的遮罩。
func wear(worn: Array[String]) -> void:
	for part: String in GARMENTS:
		var on: bool = worn.has(part)
		if parts.has(part):
			parts[part].visible = on
		var mask: Texture2D = _hide_masks.get(part, null) if on else null
		body_material.set_shader_parameter("hide_%s" % part, mask)


## 切換髮型顯示，同時開關頭皮染色遮罩（光頭時不染頭皮）。
func set_hair_visible(on: bool) -> void:
	_hair_requested_visible = on
	if body_material != null:
		body_material.set_shader_parameter("scalp_mask", _scalp_mask if on else null)
	_sync_headgear_hair_mode()


## 切換頭飾顯示，並依 .meta.json 的 hair_mode（keep／cap／full）自動連動髮型裁切或隱藏。
func set_headgear_visible(on: bool) -> void:
	_headgear_visible = on and parts.has("headgear")
	if parts.has("headgear"):
		parts["headgear"].visible = _headgear_visible
	_sync_headgear_hair_mode()


func _sync_headgear_hair_mode() -> void:
	var mode: String = "keep"
	if _headgear_visible and _part_meta.has("headgear"):
		mode = str(_part_meta["headgear"].get("hair_mode", "cap"))
	var show_hair: bool = _hair_requested_visible and mode != "full"
	if parts.has("hair"):
		parts["hair"].visible = show_hair
	set_hide_crown(_headgear_visible and mode == "cap")


## 切換髮型的戴帽壓縮形變（優先使用 hat_shrink BlendShape 保持拓撲連續；無形變鍵時才退回帽線裁切）。
func set_hide_crown(on: bool) -> void:
	var hair_mesh: MeshInstance3D = parts.get("hair", null) as MeshInstance3D
	var bs_idx: int = hair_mesh.find_blend_shape_by_name("hat_shrink") if hair_mesh != null else -1
	if bs_idx >= 0:
		hair_mesh.set_blend_shape_value(bs_idx, 1.0 if on else 0.0)
		if part_materials.has("hair"):
			part_materials["hair"].set_shader_parameter("hide_crown", 0.0)
	elif part_materials.has("hair"):
		part_materials["hair"].set_shader_parameter("hide_crown", 1.0 if on else 0.0)


## 替指定可穿戴部件染色（染髮時同步更新基底身體的頭皮色）。
func set_part_tint(slot: String, color: Color, strength: float = 1.0) -> void:
	if not part_materials.has(slot):
		return
	part_materials[slot].set_shader_parameter("tint", color)
	part_materials[slot].set_shader_parameter("tint_strength", clampf(strength, 0.0, 1.0))
	if slot == "hair":
		_hair_tint_override = color
		_hair_tint_strength = clampf(strength, 0.0, 1.0)
		_sync_hair_color_to_body()


func _sync_hair_color_to_body() -> void:
	if body_material == null or not parts.has("hair"):
		return
	var base_col: Color = _mean_color(parts["hair"])
	var final_col: Color = base_col.lerp(_hair_tint_override, _hair_tint_strength)
	body_material.set_shader_parameter("hair_color", final_col)


## 切換左手圓盾顯示，並於 AnimationTree 同步開關左手持盾單臂層。
func set_shield_visible(on: bool) -> void:
	_shield_visible = on
	if shield != null:
		shield.visible = on
	if tree != null and not _pose_tree_mode and _has_shield_layers():
		tree.set("parameters/left_shield_layer/blend_amount", 1.0 if on else 0.0)


## AO 開關：身體與分檔部件統一由 shader 的 ao_strength 控制；單檔備援用材質的 ao_enabled。
func set_ao(on: bool) -> void:
	var strength: float = 1.0 if on else 0.0
	body_material.set_shader_parameter("ao_strength", strength)
	for part: String in parts:
		if part == "body_head":
			continue
		if part_materials.has(part):
			part_materials[part].set_shader_parameter("ao_strength", strength)
		else:
			var material: BaseMaterial3D = (
				parts[part].mesh.surface_get_material(0) as BaseMaterial3D
			)
			if material != null:
				material.ao_enabled = on


## 停在某個動作的某個比例（0～1）那一格（情境用；不經過 AnimationTree）。
func pose(clip: String, ratio: float) -> void:
	if tree != null:
		tree.active = false
	anim.play(clip)
	anim.seek(anim.get_animation(clip).length * ratio, true)
	anim.pause()


## 停在指定影格並選擇性疊加左手持盾單臂層（情境驗證雙手掛點用）。
func pose_with_shield(clip: String, ratio: float, shield_on: bool) -> void:
	set_shield_visible(shield_on)
	var layer_clip: String = "%s__hand_l_shield" % clip
	if not shield_on or not anim.has_animation(layer_clip):
		pose(clip, ratio)
		return
	anim.stop()
	if tree != null:
		tree.queue_free()
	_pose_tree_mode = true
	tree = AnimationTree.new()
	tree.name = "PoseShieldTree"
	model.add_child(tree)
	tree.anim_player = tree.get_path_to(anim)
	var root: AnimationNodeBlendTree = AnimationNodeBlendTree.new()
	var base_node: AnimationNodeAnimation = AnimationNodeAnimation.new()
	base_node.animation = clip
	var layer_node: AnimationNodeAnimation = AnimationNodeAnimation.new()
	layer_node.animation = layer_clip
	var blend: AnimationNodeBlend2 = AnimationNodeBlend2.new()
	blend.filter_enabled = true
	for path: NodePath in _bone_chain_paths(LEFT_ARM_ROOT):
		blend.set_filter_path(path, true)
	root.add_node("base", base_node, Vector2(0, 0))
	root.add_node("layer", layer_node, Vector2(0, 200))
	root.add_node("blend", blend, Vector2(240, 100))
	root.connect_node("blend", 0, "base")
	root.connect_node("blend", 1, "layer")
	root.connect_node("output", 0, "blend")
	tree.tree_root = root
	tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	tree.active = true
	tree.set("parameters/blend/blend_amount", 1.0)
	tree.advance(0.0)
	var target_sec: float = anim.get_animation(clip).length * ratio
	if target_sec > 0.0:
		tree.advance(target_sec)


## 開始用 AnimationTree 驅動（試玩）。cast_clip：攻擊時播哪一個施法動作。
func start_tree(cast_clip: String = "cast") -> void:
	anim.stop()
	if tree != null and not _pose_tree_mode and cast_clip == _cast_clip:
		tree.active = true
		return
	if tree != null:
		tree.queue_free()
	_pose_tree_mode = false
	_cast_clip = cast_clip
	tree = AnimationTree.new()
	tree.name = "AnimationTree"
	model.add_child(tree)
	tree.anim_player = tree.get_path_to(anim)
	tree.tree_root = _build_tree()
	tree.active = true
	if _has_shield_layers():
		tree.set("parameters/left_shield_layer/blend_amount", 1.0 if _shield_visible else 0.0)


## 每格呼叫：speed = 水平移動速度（公尺／秒）。
func drive(speed: float, delta: float) -> void:
	if tree == null or _pose_tree_mode:
		return
	_moving = speed > MOVING_SPEED
	var target: float = 1.0 if _moving else 0.0
	_run_blend = move_toward(_run_blend, target, delta / LOCOMOTION_BLEND)
	tree.set("parameters/locomotion/blend_amount", _run_blend)
	var scale: float = clampf(speed / RUN_CLIP_SPEED, RUN_SPEED_MIN, RUN_SPEED_MAX)
	tree.set("parameters/run_speed/scale", scale if target > 0.0 else 1.0)
	if _has_shield_layers():
		tree.set("parameters/shield_locomotion/blend_amount", _run_blend)
		tree.set("parameters/shield_run_speed/scale", scale if target > 0.0 else 1.0)


## 出手一次：播施法（interval = 攻擊間隔，片段比它長時加速）。
func cast(interval: float) -> void:
	if tree == null or _pose_tree_mode:
		return
	var length: float = anim.get_animation(_cast_clip).length
	var span: float = maxf(CAST_MIN_TIME, interval)
	tree.set("parameters/cast_speed/scale", maxf(1.0, length / span))
	tree.set("parameters/cast_upper_speed/scale", maxf(1.0, length / span))
	var fire: String = "cast_upper" if _moving else "cast"
	tree.set("parameters/%s/request" % fire, AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


func _has_shield_layers() -> bool:
	return anim.has_animation("idle__hand_l_shield") and anim.has_animation("run__hand_l_shield")


func _build_tree() -> AnimationNodeBlendTree:
	var root: AnimationNodeBlendTree = AnimationNodeBlendTree.new()
	var idle: AnimationNodeAnimation = AnimationNodeAnimation.new()
	idle.animation = "idle"
	var run: AnimationNodeAnimation = AnimationNodeAnimation.new()
	run.animation = "run"
	var cast_anim: AnimationNodeAnimation = AnimationNodeAnimation.new()
	cast_anim.animation = _cast_clip
	var run_speed: AnimationNodeTimeScale = AnimationNodeTimeScale.new()
	var cast_speed: AnimationNodeTimeScale = AnimationNodeTimeScale.new()
	# 一個節點的輸出只能接一個輸入，上半身的施法另建一組。
	var cast_upper_anim: AnimationNodeAnimation = AnimationNodeAnimation.new()
	cast_upper_anim.animation = _cast_clip
	var cast_upper_speed: AnimationNodeTimeScale = AnimationNodeTimeScale.new()
	var locomotion: AnimationNodeBlend2 = AnimationNodeBlend2.new()
	locomotion.sync = false
	var cast: AnimationNodeOneShot = AnimationNodeOneShot.new()
	cast.fadein_time = CAST_FADE_IN
	cast.fadeout_time = CAST_FADE_OUT
	var cast_upper: AnimationNodeOneShot = AnimationNodeOneShot.new()
	cast_upper.fadein_time = CAST_FADE_IN
	cast_upper.fadeout_time = CAST_FADE_OUT
	cast_upper.filter_enabled = true
	for path: NodePath in _bone_chain_paths(UPPER_BODY_ROOT):
		cast_upper.set_filter_path(path, true)
	root.add_node("idle", idle, Vector2(0, 0))
	root.add_node("run", run, Vector2(0, 200))
	root.add_node("run_speed", run_speed, Vector2(200, 200))
	root.add_node("locomotion", locomotion, Vector2(400, 100))
	root.add_node("cast_clip", cast_anim, Vector2(200, 400))
	root.add_node("cast_speed", cast_speed, Vector2(400, 400))
	root.add_node("cast_upper_clip", cast_upper_anim, Vector2(200, 600))
	root.add_node("cast_upper_speed", cast_upper_speed, Vector2(400, 600))
	root.add_node("cast_upper", cast_upper, Vector2(600, 100))
	root.add_node("cast", cast, Vector2(800, 200))
	root.connect_node("run_speed", 0, "run")
	root.connect_node("locomotion", 0, "idle")
	root.connect_node("locomotion", 1, "run_speed")
	root.connect_node("cast_speed", 0, "cast_clip")
	root.connect_node("cast_upper", 0, "locomotion")
	root.connect_node("cast_upper_speed", 0, "cast_upper_clip")
	root.connect_node("cast_upper", 1, "cast_upper_speed")
	root.connect_node("cast", 0, "cast_upper")
	root.connect_node("cast", 1, "cast_speed")
	if _has_shield_layers():
		var sh_idle: AnimationNodeAnimation = AnimationNodeAnimation.new()
		sh_idle.animation = "idle__hand_l_shield"
		var sh_run: AnimationNodeAnimation = AnimationNodeAnimation.new()
		sh_run.animation = "run__hand_l_shield"
		var sh_run_speed: AnimationNodeTimeScale = AnimationNodeTimeScale.new()
		var sh_loco: AnimationNodeBlend2 = AnimationNodeBlend2.new()
		sh_loco.sync = false
		var sh_layer: AnimationNodeBlend2 = AnimationNodeBlend2.new()
		sh_layer.filter_enabled = true
		for path: NodePath in _bone_chain_paths(LEFT_ARM_ROOT):
			sh_layer.set_filter_path(path, true)
		root.add_node("shield_idle", sh_idle, Vector2(400, 800))
		root.add_node("shield_run", sh_run, Vector2(400, 1000))
		root.add_node("shield_run_speed", sh_run_speed, Vector2(600, 1000))
		root.add_node("shield_locomotion", sh_loco, Vector2(800, 880))
		root.add_node("left_shield_layer", sh_layer, Vector2(1020, 320))
		root.connect_node("shield_run_speed", 0, "shield_run")
		root.connect_node("shield_locomotion", 0, "shield_idle")
		root.connect_node("shield_locomotion", 1, "shield_run_speed")
		root.connect_node("left_shield_layer", 0, "cast")
		root.connect_node("left_shield_layer", 1, "shield_locomotion")
		root.connect_node("output", 0, "left_shield_layer")
	else:
		root.connect_node("output", 0, "cast")
	return root


## 指定起始骨頭（名稱結尾）與其全部子骨頭的軌道路徑，相對 AnimationPlayer 的 root。
func _bone_chain_paths(root_suffix: String) -> Array[NodePath]:
	var out: Array[NodePath] = []
	var root_bone: int = -1
	for bone: int in skeleton.get_bone_count():
		if skeleton.get_bone_name(bone).ends_with(root_suffix):
			root_bone = bone
	if root_bone < 0:
		return out
	var base: String = str(anim.get_node(anim.root_node).get_path_to(skeleton))
	var stack: Array[int] = [root_bone]
	while not stack.is_empty():
		var bone: int = stack.pop_back()
		out.append(NodePath("%s:%s" % [base, skeleton.get_bone_name(bone)]))
		for child: int in skeleton.get_bone_children(bone):
			stack.append(child)
	return out


func _attach_staff() -> void:
	staff = Node3D.new()
	staff.name = "Staff"
	socket.add_child(staff)
	# 掛點跟著骨架縮放（Mixamo 0.01），道具用公尺建，所以抵銷縮放。
	var socket_scale: float = socket.global_basis.get_scale().x
	if socket_scale > 0.0:
		staff.scale = Vector3.ONE / socket_scale
	if socket_hand_r != null and ResourceLoader.exists(STAFF_PROP_PATH):
		var prop_scene: PackedScene = load(STAFF_PROP_PATH) as PackedScene
		if prop_scene != null:
			var inst: Node3D = prop_scene.instantiate() as Node3D
			staff.add_child(inst)
			return
	# 舊單檔備援：沿自己 Y 軸建灰盒法杖，需繞 X 轉 -90° 對應舊掛點軸向。
	staff.rotation.x = -PI / 2.0
	var shaft: MeshInstance3D = MeshInstance3D.new()
	var cylinder: CylinderMesh = CylinderMesh.new()
	cylinder.top_radius = STAFF_RADIUS
	cylinder.bottom_radius = STAFF_RADIUS * 1.2
	cylinder.height = STAFF_LENGTH
	var wood: StandardMaterial3D = StandardMaterial3D.new()
	wood.albedo_color = STAFF_COLOR
	wood.roughness = 0.7
	cylinder.material = wood
	shaft.mesh = cylinder
	shaft.position.y = STAFF_LENGTH * 0.5 - STAFF_GRIP
	staff.add_child(shaft)
	var crystal: MeshInstance3D = MeshInstance3D.new()
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = CRYSTAL_RADIUS
	sphere.height = CRYSTAL_RADIUS * 2.6
	var glow: StandardMaterial3D = StandardMaterial3D.new()
	glow.albedo_color = CRYSTAL_COLOR
	glow.emission_enabled = true
	glow.emission = CRYSTAL_COLOR
	glow.emission_energy_multiplier = CRYSTAL_GLOW
	sphere.material = glow
	crystal.mesh = sphere
	crystal.position.y = STAFF_LENGTH - STAFF_GRIP + CRYSTAL_RADIUS
	staff.add_child(crystal)


func _attach_shield() -> void:
	if socket_hand_l == null or not ResourceLoader.exists(SHIELD_PROP_PATH):
		return
	var prop_scene: PackedScene = load(SHIELD_PROP_PATH) as PackedScene
	if prop_scene == null:
		return
	shield = Node3D.new()
	shield.name = "Shield"
	socket_hand_l.add_child(shield)
	var socket_scale: float = socket_hand_l.global_basis.get_scale().x
	if socket_scale > 0.0:
		shield.scale = Vector3.ONE / socket_scale
	var inst: Node3D = prop_scene.instantiate() as Node3D
	shield.add_child(inst)


## 可穿戴部件材質：共用 character_part.gdshader，讀取 glTF PBR 貼圖、cap／dye 遮罩與預設染色。
func _make_part_material(
	mesh_inst: MeshInstance3D, part_id: String, meta_doc: Dictionary = {}, slot: String = ""
) -> ShaderMaterial:
	var source: BaseMaterial3D = mesh_inst.mesh.surface_get_material(0) as BaseMaterial3D
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = load(PART_SHADER) as Shader
	if source != null:
		material.set_shader_parameter("albedo_tex", source.albedo_texture)
		material.set_shader_parameter("normal_tex", source.normal_texture)
		var orm: Texture2D = source.roughness_texture
		if source is ORMMaterial3D:
			orm = (source as ORMMaterial3D).orm_texture
		material.set_shader_parameter("orm_tex", orm)
	var cap_path: String = PARTS_DIR + "%s_mask_cap.png" % part_id
	if ResourceLoader.exists(cap_path):
		material.set_shader_parameter("cap_mask", load(cap_path) as Texture2D)
	var dye_path: String = PARTS_DIR + "%s_mask_dye.png" % part_id
	if ResourceLoader.exists(dye_path):
		material.set_shader_parameter("dye_mask", load(dye_path) as Texture2D)
	var def_tint: Variant = meta_doc.get("default_tint", null)
	if def_tint is String and not (def_tint as String).is_empty():
		material.set_shader_parameter("tint", Color.html(def_tint as String))
		material.set_shader_parameter("tint_strength", 1.0)
	if slot == "hair":
		# 烘焙髮貼圖線性亮度中位數為 0.25，對齊染色基準避免暗部塌陷，並以柔緞絲光取代死黑與塑膠反光
		material.set_shader_parameter("hair_mode", 1.0)
		material.set_shader_parameter("tint_ref_luma", 0.25)
		material.set_shader_parameter("detail_contrast", 1.55)
		material.set_shader_parameter("roughness_scale", 0.76)
		material.set_shader_parameter("roughness_min", 0.48)
		material.set_shader_parameter("roughness_max", 0.64)
		material.set_shader_parameter("specular_level", 0.50)
		material.set_shader_parameter("normal_depth", 1.20)
		material.set_shader_parameter("hair_sheen", 0.10)
		material.set_shader_parameter("hair_sheen_roughness", 0.54)
		material.set_shader_parameter("hair_albedo_floor", 0.022)
	return material


## 身體的材質：從匯入的 glTF 材質取貼圖，換成帶遮罩的 shader。
func _make_body_material() -> ShaderMaterial:
	var source: BaseMaterial3D = parts["body_head"].mesh.surface_get_material(0) as BaseMaterial3D
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = load(BODY_SHADER) as Shader
	material.set_shader_parameter("albedo_tex", source.albedo_texture)
	material.set_shader_parameter("normal_tex", source.normal_texture)
	var orm: Texture2D = source.roughness_texture
	if source is ORMMaterial3D:
		orm = (source as ORMMaterial3D).orm_texture
	material.set_shader_parameter("orm_tex", orm)
	material.set_shader_parameter("scalp_mask", _scalp_mask)
	if parts.has("hair"):
		material.set_shader_parameter("hair_color", _mean_color(parts["hair"]))
	_apply_eyes(material)
	return material


## 眼睛遮罩與說明（tools/blender/gen_eyes.py）；沒有時眼睛照原樣。
func _apply_eyes(material: ShaderMaterial) -> void:
	if _eyes_mask_path.is_empty() or not ResourceLoader.exists(_eyes_mask_path):
		return
	material.set_shader_parameter("eye_mask", load(_eyes_mask_path) as Texture2D)
	if not FileAccess.file_exists(_eyes_json_path):
		return
	var info: Variant = JSON.parse_string(FileAccess.get_file_as_string(_eyes_json_path))
	if info is Dictionary:
		var dict: Dictionary = info as Dictionary
		var lid: Array = dict.get("eyelid_color", [])
		if lid.size() == 3:
			material.set_shader_parameter("eyelid_color", Color(lid[0], lid[1], lid[2]))
		material.set_shader_parameter("eye_aspect", float(dict.get("aspect", 2.6)))
		var iris_c: Array = dict.get("iris_center_local", [])
		if iris_c.size() == 2:
			material.set_shader_parameter(
				"iris_center", Vector2(float(iris_c[0]), float(iris_c[1]))
			)
		if dict.has("iris_radius"):
			material.set_shader_parameter("iris_radius", float(dict["iris_radius"]))


func _process(delta: float) -> void:
	if body_material == null:
		return
	if blink_enabled:
		_update_blink(delta)
	if gaze_enabled:
		_update_gaze(delta)


func _update_blink(delta: float) -> void:
	if _blink_time < 0.0:
		_blink_wait -= delta
		if _blink_wait <= 0.0:
			_blink_time = 0.0
		return
	_blink_time += delta
	var amount: float = 0.0
	if _blink_time < BLINK_CLOSE:
		var t_close: float = _blink_time / BLINK_CLOSE
		# 快閉曲線（ease-in）
		amount = t_close * t_close
	elif _blink_time < BLINK_CLOSE + BLINK_HOLD:
		amount = 1.0
	elif _blink_time < BLINK_CLOSE + BLINK_HOLD + BLINK_OPEN:
		var t_open: float = (_blink_time - BLINK_CLOSE - BLINK_HOLD) / BLINK_OPEN
		# 慢張曲線（ease-out 回彈）
		var inv: float = 1.0 - t_open
		amount = inv * inv * inv
	else:
		_blink_time = -1.0
		if _double_blink_queued:
			_double_blink_queued = false
			_blink_wait = _blink_rng.randf_range(BLINK_INTERVAL.x, BLINK_INTERVAL.y)
		elif _blink_rng.randf() < DOUBLE_BLINK_CHANCE:
			_double_blink_queued = true
			_blink_wait = DOUBLE_BLINK_GAP
		else:
			_blink_wait = _blink_rng.randf_range(BLINK_INTERVAL.x, BLINK_INTERVAL.y)
	body_material.set_shader_parameter("blink", amount)


func _update_gaze(delta: float) -> void:
	_gaze_wait -= delta
	if _gaze_wait <= 0.0:
		_gaze_wait = _blink_rng.randf_range(GAZE_INTERVAL.x, GAZE_INTERVAL.y)
		if _blink_rng.randf() < 0.35:
			_gaze_target = Vector2.ZERO
		else:
			_gaze_target = Vector2(
				_blink_rng.randf_range(-GAZE_RANGE.x, GAZE_RANGE.x),
				_blink_rng.randf_range(-GAZE_RANGE.y, GAZE_RANGE.y)
			)
	var blend: float = minf(1.0, delta * GAZE_SMOOTH)
	_gaze_current = _gaze_current.lerp(_gaze_target, blend)
	body_material.set_shader_parameter("eye_gaze_offset", _gaze_current)


## 直接設定眨眼的程度（0 = 張開，1 = 閉上；情境用）。
func set_blink(amount: float) -> void:
	blink_enabled = false
	body_material.set_shader_parameter("blink", amount)


## 直接設定微眼動偏移（情境特寫對照用）。
func set_gaze(offset: Vector2) -> void:
	gaze_enabled = false
	_gaze_current = offset
	_gaze_target = offset
	body_material.set_shader_parameter("eye_gaze_offset", offset)


## 髮色：頭髮 BaseColor 貼圖的平均（縮成 1×1）。
static func _mean_color(mesh: MeshInstance3D) -> Color:
	var material: BaseMaterial3D = mesh.mesh.surface_get_material(0) as BaseMaterial3D
	var image: Image = material.albedo_texture.get_image()
	if image.is_compressed():
		image.decompress()
	image.resize(1, 1, Image.INTERPOLATE_BILINEAR)
	return image.get_pixel(0, 0)


static func _find(node: Node, type_name: String) -> Node:
	if node.is_class(type_name):
		return node
	for child: Node in node.get_children():
		var found: Node = _find(child, type_name)
		if found != null:
			return found
	return null
