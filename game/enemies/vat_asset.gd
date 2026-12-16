class_name VatAsset
extends RefCounted
## 一種怪的 UV2 頂點動畫貼圖（VAT）資產：全模與怪群低模的網格（材質已換成 enemy_vat.gdshader）、
## 四支片段（待機、移動、攻擊、死亡）的長度與步距。來源是 <ID>_vat.meta.json 與同資料夾的 .glb、位移與法線貼圖。

const SHADER: Shader = preload("res://game/enemies/enemy_vat.gdshader")
const OUTLINE_SHADER: Shader = preload("res://game/enemies/enemy_vat_outline.gdshader")
## 片段的順序 = EnemyVat.CLIP_*（custom.w 的整數部分）。
const CLIPS: PackedStringArray = ["idle", "move", "attack", "death"]
const ICE_EYE_STRENGTH: float = 1.6
## 有外框的怪邊光也用外框的顏色，比一般怪強。
const OUTLINED_RIM_STRENGTH: float = 0.58
const OUTLINED_RIM_POWER: float = 2.2

var id: String = ""
var meta: Dictionary = {}
var lod0_mesh: Mesh
var horde_mesh: Mesh
## 模型的身高、飛行的怪離地的高度（已經烘在動畫裡；情境取景用）。
var height_m: float = 1.7
var hover_z_m: float = 0.0
var idle_dur: float = 2.0
var move_stride_m: float = 2.5
var attack_dur: float = 1.5
var attack_peak_ratio: float = 0.417
var death_dur: float = 2.33
## 畫出這麼多隻模型時換成怪群低模。
var horde_threshold: int = 120
var corpse_capacity: int = 96
## 死亡片段播完後停多久、花多久沉到地下（秒）。
var corpse_fade_delay: float = 1.2
var corpse_fade_dur: float = 0.8


## 讀進這隻怪的模型；沒有檔案或讀不出網格時回傳 null。
static func load_asset(monster_id: String) -> VatAsset:
	var found: Dictionary = MonsterModels.read_meta(monster_id, MonsterModels.VAT_META)
	if found.is_empty():
		return null
	var asset: VatAsset = VatAsset.new()
	asset.id = monster_id
	asset.meta = found
	asset._read_meta()
	asset.lod0_mesh = asset._load_lod("lod0")
	if asset.lod0_mesh == null:
		return null
	asset.horde_mesh = asset._load_lod("horde")
	if asset.horde_mesh == null:
		asset.horde_mesh = asset.lod0_mesh
	return asset


func scale_for(height: float) -> float:
	return MonsterModels.scale_for(meta, height)


## 加上外框（這個階級的外框材質；null = 不加）的網格；材質另外複製一份。
static func mesh_with_outline(mesh: Mesh, outline: ShaderMaterial) -> Mesh:
	if outline == null:
		return mesh
	var material: ShaderMaterial = mesh.surface_get_material(0).duplicate() as ShaderMaterial
	var next: ShaderMaterial = MonsterModels.outline_with(outline, OUTLINE_SHADER)
	for key: StringName in [&"vat_pos_tex", &"vat_nrm_tex"]:
		next.set_shader_parameter(key, material.get_shader_parameter(key))
	for clip: int in CLIPS.size():
		next.set_shader_parameter(_clip_key(clip), material.get_shader_parameter(_clip_key(clip)))
	material.set_shader_parameter(&"rim_color", outline.get_shader_parameter(&"outline_color"))
	material.set_shader_parameter(&"rim_strength", OUTLINED_RIM_STRENGTH)
	material.set_shader_parameter(&"rim_power", OUTLINED_RIM_POWER)
	material.next_pass = next
	var copy: Mesh = mesh.duplicate() as Mesh
	copy.surface_set_material(0, material)
	return copy


func _read_meta() -> void:
	height_m = float(meta.get("height_m", height_m))
	hover_z_m = float(meta.get("hover_z_m", hover_z_m))
	horde_threshold = int(meta.get("horde_switch_threshold", horde_threshold))
	corpse_capacity = int(meta.get("corpse_pool_capacity", corpse_capacity))
	corpse_fade_delay = float(meta.get("corpse_fade_delay_s", corpse_fade_delay))
	corpse_fade_dur = float(meta.get("corpse_fade_duration_s", corpse_fade_dur))
	idle_dur = float(_clip("idle").get("duration_s", idle_dur))
	move_stride_m = float(_clip("move").get("stride_m", move_stride_m))
	attack_dur = float(_clip("attack").get("duration_s", attack_dur))
	attack_peak_ratio = float(_clip("attack").get("attack_peak_ratio", attack_peak_ratio))
	death_dur = float(_clip("death").get("duration_s", death_dur))


func _clip(clip: String) -> Dictionary:
	return (meta.get("clips", {}) as Dictionary).get(clip, {})


## 說明檔的 lod0 或 horde：網格與它的位移、法線貼圖。
func _load_lod(lod: String) -> Mesh:
	var dir: String = MonsterModels.dir_of(id, MonsterModels.VAT_META)
	var files: Dictionary = meta.get(lod, {})
	var glb: String = str(files.get("glb", ""))
	if glb.is_empty() or not ResourceLoader.exists(dir + glb):
		return null
	var root: Node = (load(dir + glb) as PackedScene).instantiate()
	var found: MeshInstance3D = MonsterModels.first_mesh(root)
	var mesh: Mesh = found.mesh.duplicate() as Mesh if found != null else null
	root.free()
	if mesh == null:
		return null
	var eyes: String = "ice_blue" if bool(meta.get("has_emissive_eyes", false)) else "none"
	var material: ShaderMaterial = MonsterModels.make_material(
		SHADER,
		mesh.surface_get_material(0) as BaseMaterial3D,
		str(meta.get("emissive_mode", eyes)),
		ICE_EYE_STRENGTH
	)
	material.set_shader_parameter(&"vat_pos_tex", load(dir + str(files.get("vat_pos", ""))))
	material.set_shader_parameter(&"vat_nrm_tex", load(dir + str(files.get("vat_nrm", ""))))
	for k: int in CLIPS.size():
		var clip: Dictionary = _clip(CLIPS[k])
		var info: Vector4 = Vector4(
			float(clip.get("start_row", 0)),
			float(clip.get("frame_count", 1)),
			1.0 if bool(clip.get("loop", false)) else 0.0,
			0.0
		)
		material.set_shader_parameter(_clip_key(k), info)
	mesh.surface_set_material(0, material)
	return mesh


static func _clip_key(clip: int) -> StringName:
	return StringName("clip_info_%d" % clip)
