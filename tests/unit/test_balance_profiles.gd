extends GutTest
## 平衡矩陣的 bot 角色（tools/balance_profiles.json）在現行資料上建得出合法的角色：
## 天賦照規則加得上、沒有未生效的武器限制節點、起手技能可選、戰備值達到地圖門檻、
## Job 點數夠的範本點得到金框；偏好技能都是那個職業的技能。

const PROFILE_PATH: String = "res://tools/balance_profile.gd"
const PROFILE_COUNT: int = 6

var _builder: GDScript
var _config: Dictionary


func before_all() -> void:
	_builder = load(PROFILE_PATH)
	_config = _builder.load_config()


func test_six_profiles_cover_every_branch() -> void:
	var ids: PackedStringArray = _builder.profile_ids(_config)
	assert_eq(ids.size(), PROFILE_COUNT, "六個流派")
	for class_id: String in ["swordsman", "mage"]:
		var tree: TalentTree = TalentTree.from_game_data(class_id)
		for branch: String in tree.branches:
			assert_true(ids.has(branch), "分支 %s 有流派" % branch)


func test_every_profile_builds_legally() -> void:
	for map_id: Variant in _config["templates"]:
		var template: Dictionary = _config["templates"][map_id]
		for profile_id: String in _builder.profile_ids(_config):
			var made: Dictionary = _builder.create_run(_config, profile_id, str(map_id), 1, null)
			var built: Dictionary = made["built"]
			var label: String = "%s %s" % [profile_id, map_id]
			assert_eq(Array(built["problems"]), [], "%s：沒有問題" % label)
			assert_eq(
				int(built["talent_points"]),
				mini(int(template["job_level"]), 50),
				"%s：天賦點用完" % label
			)
			if int(template["job_level"]) > 30:
				assert_ne(str(built["keystone"]), "", "%s：點到金框" % label)
			var run: BotRun = made["run"]
			assert_not_null(run, label)
			if run == null:
				continue
			assert_eq(run.battle.base_level, int(template["base_level"]), "%s：Base 等級" % label)
			assert_eq(run.battle.skills.skills.size(), 1, "%s：帶起手技能" % label)


func test_preferred_skills_belong_to_class() -> void:
	for profile_id: String in _builder.profile_ids(_config):
		var entry: Dictionary = _builder.profile(_config, profile_id)
		for skill_id: Variant in entry["preferred"]:
			var data: Dictionary = GameData.get_skill(str(skill_id))
			assert_eq(
				str(data.get("class", "")), str(entry["class"]), "%s：%s" % [profile_id, skill_id]
			)
