extends GutTest
## 起手技能（WP5.8，07-talents.md 第 9 節 S1～S8）與「天賦決定局內卡池」的抽樣（S1.3-06、SX-03）：
## 可選清單（基礎技能 + 已學會的綠框、去掉放不出來的）、預設與記憶、開局學會、角色檔的新欄位，
## 以及兩個職業各用幾組配點抽一萬次升級卡，未學會的綠框技能一次都不能出現。

const DRAWS: int = 10000
const OPEN_MAP: Dictionary = {
	"bounds": {"min": [-40.0, -40.0], "max": [40.0, 40.0]},
	"cell_size": 1.0,
	"spawn": [0.0, 0.0],
	"obstacles": [],
}


func _battle(class_id: String) -> Battle:
	var battle: Battle = Battle.new(
		ArenaMap.from_layout(OPEN_MAP),
		GameData.get_class_data(class_id),
		GameData.map_monsters("map_test_arena"),
		GameData.balance,
		Rng.new(5),
		GameData.skills
	)
	battle.spawner.enabled = false
	battle.affix_table = GameData.affixes
	return battle


func _apply(battle: Battle, allocation: Dictionary) -> void:
	var tree: TalentTree = TalentTree.from_game_data(battle.class_id)
	battle.apply_talents(
		TalentLoadout.build(tree, allocation, battle.stats.weapon_class, battle.stats.has_shield),
		GameData.passives,
		tree.low_hp_threshold
	)


static func _character(class_id: String, job_level: int, talents: Dictionary) -> Dictionary:
	return {
		"name": "起手測試",
		"class_id": class_id,
		"base_level": 1,
		"job_level": job_level,
		"attributes": {},
		"talents": talents.duplicate(),
	}


func test_options_are_basic_skills_without_talents() -> void:
	assert_eq(
		Array(StartSkill.options("swordsman", GameData.skills, [], "one_hand_sword", true)),
		["sw_bash", "sw_provoke", "sw_whirlwind"],
		"SX-03：劍士的三個基礎技能，不含普攻"
	)
	assert_eq(
		Array(StartSkill.options("mage", GameData.skills, [], "staff", false)),
		["mg_einherjar_bolts", "mg_fire_bolt", "mg_frost_bolt"]
	)


## R6：放不出來的綠框技能不能選（長矛貫刺要長矛、盾牌猛擊要盾）。
func test_options_filter_uncastable() -> void:
	var unlocked: PackedStringArray = ["sw_sword_wave", "sw_spear_thrust", "sw_shield_slam"]
	var with_shield: PackedStringArray = StartSkill.options(
		"swordsman", GameData.skills, unlocked, "one_hand_sword", true
	)
	assert_true(with_shield.has("sw_sword_wave"))
	assert_true(with_shield.has("sw_shield_slam"))
	assert_false(with_shield.has("sw_spear_thrust"), "沒穿長矛")
	var spear: PackedStringArray = StartSkill.options(
		"swordsman", GameData.skills, unlocked, "spear", false
	)
	assert_true(spear.has("sw_spear_thrust"))
	assert_false(spear.has("sw_shield_slam"), "長矛不能配盾")
	assert_false(
		StartSkill.options("mage", GameData.skills, unlocked, "staff", false).has("sw_sword_wave"),
		"別的職業的技能"
	)


## 角色的選項：只看已確定（存在角色檔）的綠框；不合法的配點當作沒有。
func test_options_for_character() -> void:
	var class_data: Dictionary = GameData.get_class_data("mage")
	var hero: Dictionary = _character("mage", 3, {"tal_mg_fire_ball": 1, "tal_mg_frost_nova": 1})
	var options: PackedStringArray = StartSkill.options_for_character(
		hero, class_data, GameData.skills, "staff", false
	)
	assert_eq(
		Array(options),
		["mg_einherjar_bolts", "mg_fire_bolt", "mg_frost_bolt", "mg_fire_ball", "mg_frost_nova"]
	)
	var broken: Dictionary = _character("mage", 1, {"tal_mg_fire_ball": 1, "tal_mg_frost_nova": 1})
	assert_eq(
		(
			StartSkill
			. options_for_character(broken, class_data, GameData.skills, "staff", false)
			. size()
		),
		3,
		"Job Lv.1 只有 1 點：整個不算"
	)
	assert_eq(TalentTree.talents_of(broken).size(), 2, "不改角色檔")


func test_resolve() -> void:
	var choices: PackedStringArray = ["sw_bash", "sw_provoke", "sw_whirlwind", "sw_endure"]
	assert_eq(StartSkill.resolve("sw_endure", choices, "sw_bash"), "sw_endure", "記住的")
	assert_eq(StartSkill.resolve("sw_spear_thrust", choices, "sw_bash"), "sw_bash", "不能選了")
	assert_eq(StartSkill.resolve("", choices, "sw_bash"), "sw_bash", "沒選過")
	assert_eq(StartSkill.resolve("", ["sw_provoke"], "sw_bash"), "sw_provoke", "預設也不能選")
	assert_eq(StartSkill.resolve("sw_bash", [], "sw_bash"), "")


## S5：開局學會（learn_skill）後在技能欄第 1 格、等級 1；之後照常出現它的升級卡。bot 的校正同樣帶。
func test_bot_learns_start_skill() -> void:
	var run: BotRun = BotRun.create(GameData, "mage", "map_ashen_marches", 3, null, "mg_fire_bolt")
	assert_eq(run.battle.skills.skills.size(), 1)
	assert_eq(run.battle.skills.skills[0].id, "mg_fire_bolt")
	assert_eq(run.battle.skills.skills[0].level, 1)
	assert_true(run.battle.draft_context().owned.has("mg_fire_bolt"))
	var plain: BotRun = BotRun.create(GameData, "mage", "map_ashen_marches", 3)
	assert_eq(plain.battle.skills.skills.size(), 0, "沒指定時不帶")


## S3、S4：職業的預設，與角色檔的新欄位（讀檔時補空字串）。
func test_defaults_and_schema() -> void:
	assert_eq(str(GameData.get_class_data("swordsman")[StartSkill.DEFAULT_KEY]), "sw_bash")
	assert_eq(str(GameData.get_class_data("mage")[StartSkill.DEFAULT_KEY]), "mg_fire_bolt")
	for class_id: String in ["swordsman", "mage"]:
		var default_id: String = str(GameData.get_class_data(class_id)[StartSkill.DEFAULT_KEY])
		assert_true(bool(GameData.get_skill(default_id).get("is_basic_skill", false)), class_id)
	var old: Dictionary = SaveSchema.normalize_character({"version": 1, "name": "舊角色"})
	assert_eq(StartSkill.saved_of(old), "", "舊角色讀進來是空的")
	assert_eq(SaveSchema.version_of(old), 1, "版本不變")


## 沒有角色、沒有指定時：直接開遠征帶職業預設，情境（default_start_skill = false）不帶。
func test_arena_resolve_without_character() -> void:
	var class_data: Dictionary = GameData.get_class_data("swordsman")
	var saved: bool = Arena.default_start_skill
	Arena.default_start_skill = true
	assert_eq(Arena.resolve_start_skill(class_data, {}, "one_hand_sword", true), "sw_bash")
	Arena.default_start_skill = false
	assert_eq(Arena.resolve_start_skill(class_data, {}, "one_hand_sword", true), "")
	var hero: Dictionary = _character("swordsman", 1, {"tal_sw_endure": 1})
	assert_eq(Arena.resolve_start_skill(class_data, hero, "one_hand_sword", true), "", "情境沒選過")
	hero[StartSkill.KEY] = "sw_endure"
	assert_eq(Arena.resolve_start_skill(class_data, hero, "one_hand_sword", true), "sw_endure")
	hero[StartSkill.KEY] = "sw_spear_thrust"
	Arena.default_start_skill = true
	assert_eq(
		Arena.resolve_start_skill(class_data, hero, "one_hand_sword", true),
		"sw_bash",
		"記住的不能選了：用預設"
	)
	Arena.default_start_skill = saved


## S8、WP5.8 完成條件：各組配點抽一萬次，新技能卡只會是基礎技能與已學會的綠框技能。
func test_draft_never_offers_unlearned_skills() -> void:
	var cases: Array[Array] = [
		["swordsman", {}],
		["swordsman", {"tal_sw_sword_wave": 1, "tal_sw_endure": 1}],
		["mage", {}],
		["mage", {"tal_mg_fire_ball": 1, "tal_mg_chain_lightning": 1}],
		["mage", {"tal_mg_frost_nova": 1, "tal_mg_fire_wall": 1, "tal_mg_blizzard": 1}],
	]
	for entry: Array in cases:
		var class_id: String = entry[0]
		var battle: Battle = _battle(class_id)
		_apply(battle, entry[1])
		var allowed: PackedStringArray = StartSkill.options(
			class_id,
			GameData.skills,
			battle.unlocked_skills,
			battle.stats.weapon_class,
			battle.stats.has_shield
		)
		var context: DraftContext = battle.draft_context()
		var rng: Rng = Rng.new(17)
		var seen: Dictionary = {}
		var bad: Dictionary = {}
		for k: int in DRAWS:
			for card: DraftCard in DraftPool.draw(context, rng, 3):
				if card.kind != DraftCard.Kind.NEW_SKILL:
					continue
				seen[card.skill_id] = true
				if not allowed.has(card.skill_id):
					bad[card.skill_id] = true
		assert_eq(bad.keys(), [], "%s %s：未學會的技能" % [class_id, entry[1]])
		for skill_id: String in allowed:
			assert_true(seen.has(skill_id), "%s：%s 有出現過" % [class_id, skill_id])
