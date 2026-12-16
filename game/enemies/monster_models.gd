class_name MonsterModels
extends RefCounted
## 正式怪物模型的共用部分（VatAsset 與 BossView 都用）：找資料夾、讀說明檔、把匯入的 glTF 材質換成自己的 shader。
## 模型由怪物管線（pipelines/monster）產生，放在 <目錄>/<怪物 ID>/。正式目錄沒有時找檢視目錄：
## 它不進版控，從 %EG_ART_SOURCE%/review 複製（docs/design/08-asset-pipeline.md 第 7 節）。

## 搜尋目錄，前面的優先。
const SEARCH_DIRS: PackedStringArray = [
	"res://assets/models/monsters/",
	"res://assets/models/review/monsters/",
]
## 說明檔的檔名結尾：怪群模型（VAT）、頭目骨架。
const VAT_META: String = "_vat.meta.json"
const BOSS_META: String = "_boss.meta.json"
const EMBER_EYES: Color = Color(1.0, 0.42, 0.08)
const EMBER_STRENGTH: float = 2.0
const ICE_EYES: Color = Color(0.32, 0.78, 1.0)
const MIN_SCALE: float = 0.1


## 這隻怪的模型資料夾（結尾有 /）；沒有說明檔時是空字串。
static func dir_of(monster_id: String, meta_suffix: String) -> String:
	if monster_id.is_empty():
		return ""
	for root: String in SEARCH_DIRS:
		var dir: String = "%s%s/" % [root, monster_id]
		if FileAccess.file_exists(dir + monster_id + meta_suffix):
			return dir
	return ""


## 說明檔的內容；沒有檔案或不是物件時是空的。
static func read_meta(monster_id: String, meta_suffix: String) -> Dictionary:
	var dir: String = dir_of(monster_id, meta_suffix)
	if dir.is_empty():
		return {}
	var parsed: Variant = JSON.parse_string(
		FileAccess.get_file_as_string(dir + monster_id + meta_suffix)
	)
	return parsed if parsed is Dictionary else {}


## 顯示成 height 公尺高的縮放倍率：分母是說明檔的 scale_ref_height_m（沒寫時用模型身高 height_m），
## 再乘 visual_scale（沒寫時 1）。
static func scale_for(meta: Dictionary, height: float) -> float:
	var reference: float = float(meta.get("scale_ref_height_m", meta.get("height_m", height)))
	var extra: float = float(meta.get("visual_scale", 1.0))
	return maxf(height, MIN_SCALE) / maxf(reference, MIN_SCALE) * maxf(extra, MIN_SCALE)


## 匯入的 glTF 材質 → 新的 ShaderMaterial：貼圖（底色、ORM、法線）與自發光照搬。
## mode：說明檔的 emissive_mode（ember_orange、ice_blue，其他 = 不發光）；ice_strength：冰藍眼的亮度。
static func make_material(
	shader: Shader, source: BaseMaterial3D, mode: String, ice_strength: float
) -> ShaderMaterial:
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = shader
	if source != null:
		var orm: Texture2D = null
		if source is ORMMaterial3D:
			orm = (source as ORMMaterial3D).orm_texture
		if orm == null:
			orm = source.roughness_texture
		if orm == null:
			orm = source.ao_texture
		if orm != null:
			material.set_shader_parameter(&"orm_tex", orm)
		if source.albedo_texture != null:
			material.set_shader_parameter(&"albedo_tex", source.albedo_texture)
		if source.normal_texture != null:
			material.set_shader_parameter(&"normal_tex", source.normal_texture)
	match mode:
		"ember_orange":
			material.set_shader_parameter(&"emissive_mode", 2)
			material.set_shader_parameter(&"eye_glow_color", EMBER_EYES)
			material.set_shader_parameter(&"eye_glow_strength", EMBER_STRENGTH)
		"ice_blue":
			material.set_shader_parameter(&"emissive_mode", 1)
			material.set_shader_parameter(&"eye_glow_color", ICE_EYES)
			material.set_shader_parameter(&"eye_glow_strength", ice_strength)
		_:
			material.set_shader_parameter(&"emissive_mode", 0)
			material.set_shader_parameter(&"eye_glow_strength", 0.0)
	return material


## 把這個階級的外框（EnemyView 的 outline_material）換成模型用的 shader：參數照抄，另外複製一份。
static func outline_with(outline: ShaderMaterial, shader: Shader) -> ShaderMaterial:
	var copy: ShaderMaterial = outline.duplicate() as ShaderMaterial
	copy.shader = shader
	return copy


static func first_mesh(root: Node) -> MeshInstance3D:
	if root is MeshInstance3D:
		return root as MeshInstance3D
	for child: Node in root.get_children():
		var found: MeshInstance3D = first_mesh(child)
		if found != null:
			return found
	return null
