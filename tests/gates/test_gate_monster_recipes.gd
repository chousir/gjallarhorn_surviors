extends GutTest
## 閘門：怪物的 3D 配方（recipes/monsters/*.json）對得上遊戲資料。
## (1) 檔名 = id = profile.monster_id，資料裡有這隻怪；(2) 放進遊戲後的體型照資料的 height、碰撞半徑相同；
## (3) 頭目每一招都有對應的攻擊片段；(4) 這台電腦有檢視模型時，它的說明檔和配方的體型欄位一致。

const Checks = preload("res://tests/gates/gate_checks.gd")
const RECIPE_DIR: String = "res://recipes/monsters"
const MODE_VAT: String = "multimesh_vat"
const MODE_SKELETON: String = "skeleton_node"
## 顯示高度和資料差多少以內算對（比例）。
const HEIGHT_TOLERANCE: float = 0.02
## 說明檔和配方要相同的欄位 → 沒寫時的預設值（null = 同 height_m）。
const META_FIELDS: Dictionary[String, Variant] = {
	"height_m": 0.0,
	"scale_ref_height_m": null,
	"visual_scale": 1.0,
	"hover_z_m": 0.0,
	"logic_radius_m": 0.0,
}


## 一份配方的問題。monster：同 ID 的遊戲資料（沒有時是空的）。
static func problems_of(
	file_id: String, recipe: Dictionary, monster: Dictionary
) -> PackedStringArray:
	var result: PackedStringArray = []
	var profile: Dictionary = recipe.get("profile", {})
	for found: String in [str(recipe.get("id", "")), str(profile.get("monster_id", ""))]:
		if found != file_id:
			result.append("ID 是 %s，檔名是 %s" % [found, file_id])
	if monster.is_empty():
		result.append("遊戲資料沒有這隻怪")
		return result
	var boss: bool = str(monster.get("rank", "normal")) in ["miniboss", "boss"]
	if str(profile.get("render_mode", "")) != (MODE_SKELETON if boss else MODE_VAT):
		result.append("呈現方式 %s 不符合階級" % profile.get("render_mode", ""))
	if not is_equal_approx(_number(profile, "logic_radius_m"), float(monster.get("radius", 0.0))):
		result.append("碰撞半徑 %s，資料是 %s" % [profile.get("logic_radius_m"), monster.get("radius")])
	var height: float = float(monster.get("height", 0.0))
	var scale: float = MonsterModels.scale_for(profile, height)
	var shown: float = _number(profile, "height_m") * scale
	var hover: float = _number(profile, "hover_z_m") * scale
	if hover > 0.0:
		# 飛行的怪：資料的 height 是身體在空中的高度。
		if height <= hover or height >= hover + shown:
			result.append("飛在 %.2f～%.2f 公尺，資料的高度是 %.2f" % [hover, hover + shown, height])
	elif absf(shown - height) > height * HEIGHT_TOLERANCE:
		result.append("顯示高度 %.2f 公尺，資料是 %.2f" % [shown, height])
	if boss:
		var clips: Dictionary = (recipe.get("animations", {}) as Dictionary).get(
			"skill_clip_map", {}
		)
		for skill_id: String in skill_ids(monster):
			if not clips.has(skill_id):
				result.append("招式 %s 沒有對應的片段" % skill_id)
	return result


## 頭目會用的招式 ID（含每個階段換上的）。
static func skill_ids(monster: Dictionary) -> PackedStringArray:
	var result: PackedStringArray = []
	var lists: Array = [monster.get("skills", [])]
	for phase: Dictionary in monster.get("phases", []):
		lists.append(phase.get("skills", []))
	for list: Array in lists:
		for skill: Variant in list:
			var id: String = str(skill.get("id", "")) if skill is Dictionary else str(skill)
			if not result.has(id):
				result.append(id)
	return result


## 說明檔（meta）和配方（profile）不同的體型欄位。
static func meta_problems(profile: Dictionary, meta: Dictionary) -> PackedStringArray:
	var result: PackedStringArray = []
	for field: String in META_FIELDS:
		if not is_equal_approx(_number(profile, field), _number(meta, field)):
			result.append(
				"%s：配方 %s、說明檔 %s" % [field, _number(profile, field), _number(meta, field)]
			)
	return result


static func _number(source: Dictionary, field: String) -> float:
	var fallback: Variant = META_FIELDS.get(field, 0.0)
	if fallback == null:
		fallback = source.get("height_m", 0.0)
	return float(source.get(field, fallback))


static func _recipe(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


static func _monsters_by_id() -> Dictionary[String, Dictionary]:
	var result: Dictionary[String, Dictionary] = {}
	for monster: Dictionary in GameData.monsters:
		result[str(monster.get("id", ""))] = monster
	return result


func test_self_check() -> void:
	var monster: Dictionary = {"id": "mob_a", "rank": "normal", "radius": 0.4, "height": 1.8}
	var profile: Dictionary = {
		"monster_id": "mob_a", "render_mode": MODE_VAT, "logic_radius_m": 0.4, "height_m": 1.7
	}
	var recipe: Dictionary = {"id": "mob_a", "profile": profile}
	assert_eq(problems_of("mob_a", recipe, monster), PackedStringArray(), "正確的配方")
	assert_eq(problems_of("mob_b", recipe, monster).size(), 2, "檔名和兩個 ID 不同")
	assert_eq(problems_of("mob_a", recipe, {}).size(), 1, "資料沒有這隻")
	profile["visual_scale"] = 1.5
	assert_eq(problems_of("mob_a", recipe, monster).size(), 1, "額外放大後比資料高")
	profile.erase("visual_scale")
	profile["hover_z_m"] = 0.9
	assert_eq(problems_of("mob_a", recipe, monster), PackedStringArray(), "飛在資料的高度上")
	profile["hover_z_m"] = 3.0
	assert_eq(problems_of("mob_a", recipe, monster).size(), 1, "飛得比資料高")
	profile.erase("hover_z_m")
	profile["logic_radius_m"] = 0.5
	profile["render_mode"] = MODE_SKELETON
	assert_eq(problems_of("mob_a", recipe, monster).size(), 2, "半徑與呈現方式不符")
	var boss: Dictionary = {
		"rank": "boss",
		"radius": 0.5,
		"height": 1.7,
		"skills": ["cone"],
		"phases": [{"skills": [{"id": "fog"}, "cone"]}],
	}
	assert_eq(skill_ids(boss), PackedStringArray(["cone", "fog"]), "含階段換上的招，不重複")
	recipe["animations"] = {"skill_clip_map": {"cone": "attack"}}
	assert_eq(problems_of("mob_a", recipe, boss), PackedStringArray(["招式 fog 沒有對應的片段"]))
	assert_eq(meta_problems({"height_m": 2.0}, {"height_m": 2.0, "visual_scale": 1.0}).size(), 0)
	assert_eq(meta_problems({"height_m": 2.0}, {"height_m": 2.0, "visual_scale": 2.0}).size(), 1)


func test_recipes_match_game_data() -> void:
	var monsters: Dictionary[String, Dictionary] = _monsters_by_id()
	var problems: PackedStringArray = []
	var paths: PackedStringArray = Checks.list_files(RECIPE_DIR, ["json"])
	assert_gt(paths.size(), 0, "有怪物配方")
	for path: String in paths:
		var id: String = path.get_file().get_basename()
		for problem: String in problems_of(id, _recipe(path), monsters.get(id, {})):
			problems.append("%s：%s" % [Checks.relative(path), problem])
	assert_true(problems.is_empty(), "怪物配方和遊戲資料對不上：\n" + "\n".join(problems))


## 檢視模型不進版控：沒有的就不比。
func test_review_models_match_recipes() -> void:
	var problems: PackedStringArray = []
	for path: String in Checks.list_files(RECIPE_DIR, ["json"]):
		var id: String = path.get_file().get_basename()
		var profile: Dictionary = _recipe(path).get("profile", {})
		var skeleton: bool = str(profile.get("render_mode", "")) == MODE_SKELETON
		var meta: Dictionary = MonsterModels.read_meta(
			id, MonsterModels.BOSS_META if skeleton else MonsterModels.VAT_META
		)
		if meta.is_empty():
			continue
		for problem: String in meta_problems(profile, meta):
			problems.append("%s %s" % [id, problem])
	assert_true(problems.is_empty(), "檢視模型的說明檔和配方不同（重跑管線，或重新複製 review）：\n" + "\n".join(problems))
