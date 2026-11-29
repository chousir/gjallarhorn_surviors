extends AutoTestScenario
## pilot_character：角色試作（docs/reports/pilot-character-f.md）在灰燼原野的樣子。
## 把灰盒玩家的膠囊換成 assets/models/review/pilot_f/pilot_f.glb（Mixamo 骨架、四個動作），
## 身體用 character_body.gdshader 套隱藏遮罩與頭皮遮罩。
## 截圖：每個動作停在中間那一格，戰鬥鏡頭（55°、距離 40）與近拍各一張；
## 再用近拍看四種穿法（整套、沒穿上衣、沒穿下衣、沒穿鞋）的遮罩。
## 最後把 AO 關掉，再拍一次揮砍與整套的近拍（檔名加 _noao），同一組光下比較 AO 的效果。
## 光照固定（--time=、--weather=，預設正午、晴朗），每次跑的截圖才能互相比較。
## --sheet=1：改拍動作拼圖：每個動作 6 格（10%～90%），正面與側面各一張（sheet_<動作>_<格>_<front|side>）。
## 模型檔不進版控（.gitignore）：找不到時情境判為失敗並說明。

const ARENA_SCENE: String = "res://game/arena/arena.tscn"
const MAP_ID: String = "map_ashen_marches"
const MODEL_DIR: String = "res://assets/models/review/pilot_f/"
const MODEL_PATH: String = MODEL_DIR + "pilot_f.glb"
const MASK_PREFIX: String = MODEL_DIR + "pilot_f_mask_"
const BODY_SHADER: String = "res://game/player/character_body.gdshader"
const GARMENTS: Array[String] = ["top", "bottom", "shoes"]
const CLIPS: Array[String] = ["idle", "run", "cast", "slash"]
const LOOPED: Array[String] = ["idle", "run"]
const BONE_COUNT: int = 65
## 身體網格的高度（pilot_assemble.py 對齊成 1.70 m）。
const MODEL_HEIGHT: float = 1.70
const HEIGHT_TOLERANCE: float = 0.05
## 近拍：鏡頭到角色的水平距離、高度，對準的高度。
const CLOSE_DISTANCE: float = 4.2
const CLOSE_HEIGHT: float = 1.6
const CLOSE_TARGET_HEIGHT: float = 0.9
## 模型正面朝 +Z（glTF），玩家節點的正面是 -Z（Arena.facing_to_yaw）。
const MODEL_YAW: float = PI
const DEFAULT_TIME: String = "noon"
const DEFAULT_WEATHER: String = "clear"
const SHEET_RATIOS: Array[float] = [0.1, 0.25, 0.4, 0.55, 0.7, 0.9]

var _arena: Arena
var _model: Node3D
var _anim: AnimationPlayer
var _body_material: ShaderMaterial
var _parts: Dictionary[String, MeshInstance3D] = {}
var _close_camera: Camera3D


func run() -> void:
	if not check(
		ResourceLoader.exists(MODEL_PATH), "試作模型存在（不進版控，先跑 tools/blender/pilot_export.py）"
	):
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
	var time_id: String = args.get("time", DEFAULT_TIME)
	var weather_id: String = args.get("weather", DEFAULT_WEATHER)
	_arena._apply_ambience(RunAmbience.make(Arena._ambience_config(), time_id, weather_id))
	print("[pilot_character] 光照 %s／%s" % [time_id, weather_id])
	if not _attach_model():
		return
	await wait_seconds(1.0)
	if args.has("sheet"):
		for clip: String in CLIPS:
			for index: int in SHEET_RATIOS.size():
				await _pose(clip, SHEET_RATIOS[index])
				await _close_shot("sheet_%s_%d_front" % [clip, index])
				await _close_shot("sheet_%s_%d_side" % [clip, index], PI / 2.0)
		return
	for clip: String in CLIPS:
		await _pose(clip, 0.5)
		await screenshot("%s_combat" % clip)
		await _close_shot("%s_close" % clip)
	await _pose("idle", 0.3)
	_wear(["top", "bottom", "shoes"])
	await _close_shot("outfit_full_close")
	_wear(["bottom", "shoes"])
	await _close_shot("outfit_no_top_close")
	_wear(["top", "shoes"])
	await _close_shot("outfit_no_bottom_close")
	_wear(["top", "bottom"])
	await _close_shot("outfit_no_shoes_close")
	_wear(["top", "bottom", "shoes"])
	await _close_shot("outfit_full_close_ao")
	_set_ao(false)
	await _close_shot("outfit_full_close_noao")
	await _pose("slash", 0.5)
	await _close_shot("slash_close_noao")
	_set_ao(true)
	await _close_shot("slash_close_ao")


## AO 開關：身體用 shader 的 ao_strength，其他部件用匯入材質的 ao_enabled。
func _set_ao(on: bool) -> void:
	_body_material.set_shader_parameter("ao_strength", 1.0 if on else 0.0)
	for part: String in _parts:
		if part == "body_head":
			continue
		var material: BaseMaterial3D = _parts[part].mesh.surface_get_material(0) as BaseMaterial3D
		material.ao_enabled = on


func _attach_model() -> bool:
	var player: Node3D = _arena.get_node("%Player") as Node3D
	for child_name: String in ["Body", "Weapon"]:
		var child: Node3D = player.get_node_or_null(child_name) as Node3D
		if child != null:
			child.visible = false
	_model = (load(MODEL_PATH) as PackedScene).instantiate() as Node3D
	_model.rotation.y = MODEL_YAW
	player.add_child(_model)
	for part: String in ["body_head", "hair"] + GARMENTS:
		var mesh: MeshInstance3D = _model.find_child(part, true, false) as MeshInstance3D
		if not check(mesh != null, "模型裡有部件 %s" % part):
			return false
		_parts[part] = mesh
	var skeleton: Skeleton3D = _find_skeleton(_model)
	if not check(skeleton != null, "有 Skeleton3D"):
		return false
	# 頭頂骨（HeadTop_End，名稱的冒號匯入後可能被換掉）的靜止位置 = 光頭的頭頂
	var head_y: float = -1.0
	for bone: int in skeleton.get_bone_count():
		if skeleton.get_bone_name(bone).ends_with("HeadTop_End"):
			var rest: Transform3D = skeleton.global_transform * skeleton.get_bone_global_rest(bone)
			head_y = rest.origin.y - player.global_position.y
	print(
		(
			"[pilot_character] 頭頂骨的靜止高度 %.3f m；骨架縮放 %s"
			% [head_y, str(skeleton.global_transform.basis.get_scale())]
		)
	)
	check(absf(head_y - MODEL_HEIGHT) <= HEIGHT_TOLERANCE, "頭頂約 %.2f m" % MODEL_HEIGHT)
	check(
		skeleton != null and skeleton.get_bone_count() == BONE_COUNT, "Mixamo 骨架 %d 根" % BONE_COUNT
	)
	_anim = _model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if not check(_anim != null, "有 AnimationPlayer"):
		return false
	for clip: String in CLIPS:
		if not check(_anim.has_animation(clip), "有動作 %s" % clip):
			return false
	for clip: String in LOOPED:
		_anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	_body_material = _make_body_material(_parts["body_head"])
	_parts["body_head"].material_override = _body_material
	_wear(["top", "bottom", "shoes"])
	_close_camera = Camera3D.new()
	_close_camera.fov = 30.0
	_arena.add_child(_close_camera)
	return true


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child: Node in node.get_children():
		var found: Skeleton3D = _find_skeleton(child)
		if found != null:
			return found
	return null


## 身體的材質：從匯入的 glTF 材質取貼圖，換成帶遮罩的 shader。
func _make_body_material(body: MeshInstance3D) -> ShaderMaterial:
	var source: BaseMaterial3D = body.mesh.surface_get_material(0) as BaseMaterial3D
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = load(BODY_SHADER) as Shader
	material.set_shader_parameter("albedo_tex", source.albedo_texture)
	material.set_shader_parameter("normal_tex", source.normal_texture)
	var orm: Texture2D = source.roughness_texture
	if source is ORMMaterial3D:
		orm = (source as ORMMaterial3D).orm_texture
	material.set_shader_parameter("orm_tex", orm)
	material.set_shader_parameter("scalp_mask", load(MASK_PREFIX + "scalp_hair.png") as Texture2D)
	material.set_shader_parameter("hair_color", _mean_color(_parts["hair"]))
	return material


## 髮色：頭髮 BaseColor 貼圖的平均（縮成 1×1）。
func _mean_color(mesh: MeshInstance3D) -> Color:
	var material: BaseMaterial3D = mesh.mesh.surface_get_material(0) as BaseMaterial3D
	var image: Image = material.albedo_texture.get_image()
	if image.is_compressed():
		image.decompress()
	image.resize(1, 1, Image.INTERPOLATE_BILINEAR)
	return image.get_pixel(0, 0)


## 只顯示 worn 裡的衣服，身體只用這幾件的遮罩。
func _wear(worn: Array[String]) -> void:
	for part: String in GARMENTS:
		var on: bool = worn.has(part)
		_parts[part].visible = on
		var mask: Texture2D = load(MASK_PREFIX + "hide_%s.png" % part) as Texture2D if on else null
		_body_material.set_shader_parameter("hide_%s" % part, mask)


## 停在動作的某個比例（0～1）那一格。
func _pose(clip: String, ratio: float) -> void:
	_anim.play(clip)
	_anim.seek(_anim.get_animation(clip).length * ratio, true)
	_anim.pause()
	await wait_frames(2)


## yaw：鏡頭繞角色轉的角度（0 = 正面，PI / 2 = 角色的左側）。
func _close_shot(step: String, yaw: float = 0.0) -> void:
	var player: Node3D = _arena.get_node("%Player") as Node3D
	var center: Vector3 = player.global_position
	var main_camera: Camera3D = get_viewport().get_camera_3d()
	var offset: Vector3 = Vector3(0.0, CLOSE_HEIGHT, CLOSE_DISTANCE).rotated(Vector3.UP, yaw)
	_close_camera.global_position = center + offset
	_close_camera.look_at(center + Vector3(0.0, CLOSE_TARGET_HEIGHT, 0.0), Vector3.UP)
	_close_camera.make_current()
	await wait_frames(2)
	await screenshot(step)
	main_camera.make_current()
	await wait_frames(1)
