extends GutTest
## 技能標示（SX-28）：類型・物理／吃 ATK・近戰／遠程／光環・屬性・目標規則。
## 升級卡（新技能卡、強化卡）與技能 tooltip 共用 SkillLabels；schema 的每個 enum 值都要有翻譯。

const SCHEMA_PATH: String = "res://docs/schema/skill.schema.json"
const FIELDS: PackedStringArray = [
	"damage_category", "range_style", "element", "target_rule", "skill_type"
]


func _battle(class_id: String) -> Battle:
	var map: ArenaMap = ArenaMap.from_layout(GameData.get_map("map_test_arena").get("layout", {}))
	return Battle.new(
		map,
		GameData.get_class_data(class_id),
		GameData.map_monsters("map_test_arena"),
		GameData.balance,
		Rng.new(5),
		GameData.skills
	)


## schema 列出的每個值（含現行資料沒用到的毒、土、風、暗）都有翻譯，畫面不會出現翻譯鍵。
func test_every_enum_value_has_text() -> void:
	var schema: Dictionary = DataLoader.load_json_dictionary(SCHEMA_PATH)
	var properties: Dictionary = schema.get("properties", {})
	var definitions: Dictionary = schema.get("definitions", {})
	for field: String in FIELDS:
		var spec: Dictionary = properties.get(field, {})
		var values: Array = spec.get("enum", [])
		if values.is_empty():
			values = (definitions.get(field, {}) as Dictionary).get("enum", [])
		assert_gt(values.size(), 0, "%s 有 enum" % field)
		for value: Variant in values:
			var key: String = SkillLabels.key_of(field, str(value))
			assert_ne(key, "", "%s 是顯性欄位" % field)
			assert_ne(tr(key), key, "%s = %s 有翻譯（%s）" % [field, value, key])


func test_line_text() -> void:
	assert_eq(
		SkillLabels.line(GameData.get_skill("sw_flame_burst")), "範圍・物理／吃 ATK・光環・火屬性・範圍內全部", "烈焰爆斬"
	)
	assert_eq(
		SkillLabels.line(GameData.get_skill("mg_basic"), false),
		"魔法／吃 MATK・遠程・無屬性・單一目標",
		"魔力彈（不含類型）"
	)
	assert_eq(SkillLabels.line(GameData.get_skill("sw_endure")), "增益・不造成傷害・光環・無屬性・自身", "增益技")
	var blade: Dictionary = DataLoader.load_json_dictionary(
		"res://tests/fixtures/skill_examples/ex_spell_blade.json"
	)
	assert_string_contains(SkillLabels.line(blade), "物理＋魔法／吃 ATK＋MATK", "混合技（格式範例）")
	assert_eq(SkillLabels.line({}), "", "沒有欄位時是空字串")


## 新技能卡與強化卡都有標示行；強化卡的副標加上類型。
func test_cards_show_labels() -> void:
	var battle: Battle = _battle("swordsman")
	var card: DraftCard = DraftCard.new()
	card.kind = DraftCard.Kind.NEW_SKILL
	card.skill_id = "sw_flame_burst"
	var texts: Dictionary = LevelUpPanel.describe(card, battle)
	assert_eq(str(texts["traits"]), "物理／吃 ATK・光環\n火屬性・範圍內全部", "新技能卡（兩行）")
	assert_string_contains(str(texts["subtitle"]), "範圍", "類型仍在副標")
	var affix: DraftCard = DraftCard.new()
	affix.kind = DraftCard.Kind.AFFIX
	affix.skill_id = "sw_basic"
	affix.affix_id = "damage"
	affix.value = 0.1
	texts = LevelUpPanel.describe(affix, battle)
	assert_eq(str(texts["traits"]), "物理／吃 ATK・近戰\n無屬性・單一目標", "強化卡（揮砍）")
	assert_eq(str(texts["subtitle"]), "單體・Lv.1 → Lv.2", "強化卡的副標：類型・等級變化")


## tooltip 第一行是名稱、接著兩行是標示（主動技能與普攻）。
func test_tooltip_second_line() -> void:
	var battle: Battle = _battle("mage")
	var skill: SkillInstance = battle.learn_skill(GameData.get_skill("mg_chain_lightning"))
	var lines: PackedStringArray = SkillTooltip.lines(battle, skill)
	assert_string_contains(lines[0], tr("SKILL_MG_CHAIN_LIGHTNING_NAME"), "第一行是名稱")
	assert_eq(lines[1], "多目標・魔法／吃 MATK・遠程", "連鎖閃電：類型・傷害種類・距離")
	assert_eq(lines[2], "風屬性・連鎖", "連鎖閃電：屬性・目標規則")
	var basic: PackedStringArray = SkillTooltip.basic_lines(battle)
	assert_eq(basic[0], tr("SKILL_MG_BASIC_NAME"), "普攻第一行是名稱")
	assert_eq(basic[1], "單體・魔法／吃 MATK・遠程", "魔力彈")
	assert_eq(basic[2], "無屬性・單一目標", "魔力彈第二行")
	assert_eq(SkillLabels.tooltip_lines({}), PackedStringArray(), "沒有欄位時不加行")
