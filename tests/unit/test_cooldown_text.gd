extends "res://tests/fixtures/baseline_test.gd"
## 冷卻縮減點數的文字：卡片寫「冷卻縮減 +7.5」，tooltip 的冷卻那一行寫實際秒數與縮短的百分比。


func test_card_text_uses_points() -> void:
	var label: String = SkillTooltip.tr_key("AFFIX_COOLDOWN")
	assert_eq(label, "冷卻縮減", "詞條名稱")
	assert_eq(LevelUpPanel.affix_line("cooldown", 6.0), "冷卻縮減 +6", "整數不帶小數")
	assert_eq(LevelUpPanel.affix_line("cooldown", 7.5), "冷卻縮減 +7.5", "優良品質 7.5")
	assert_eq(LevelUpPanel.affix_line("damage", 0.18), "傷害 +18%", "其他詞條仍是百分比")


func test_tooltip_cooldown_line() -> void:
	# 急速 8.4 + 18 點：100 ÷ 108.4 × (1 − 0.25 × 18 ÷ 38) → 基礎 5 秒 → 4.07 秒（−19%）。
	var cooldown: Dictionary = GameData.get_balance_section("curves").get("cooldown", {})
	var actual: float = Formulas.actual_cooldown(
		5.0,
		8.4,
		100.0,
		18.0,
		float(cooldown.get("separate_cap", 0.0)),
		float(cooldown.get("separate_half", 0.0))
	)
	assert_eq(SkillTooltip.cooldown_line(actual, 5.0), "冷卻 4.07 秒（−19%）", "縮短時寫百分比")
	assert_eq(SkillTooltip.cooldown_line(5.0, 5.0), "冷卻 5.00 秒", "沒有縮短時只寫秒數")
	assert_eq(SkillTooltip.cooldown_line(0.0, 0.0), "冷卻 0.00 秒", "基礎冷卻 0 不除以 0")


## 新技能卡的標籤行：類型・詠唱・冷卻（瞬發的不寫詠唱）。
func test_new_skill_card_shows_cast_and_cooldown() -> void:
	var map: ArenaMap = ArenaMap.from_layout(GameData.get_map("map_test_arena").get("layout", {}))
	var battle: Battle = Battle.new(
		map,
		GameData.get_class_data("mage"),
		GameData.map_monsters("map_test_arena"),
		GameData.balance,
		Rng.new(3),
		GameData.skills
	)
	var cast_skill: String = ""
	var instant_skill: String = ""
	for skill_id: String in GameData.skills:
		var data: Dictionary = GameData.skills[skill_id]
		if str(data.get("class", "")) != "mage" or bool(data.get("is_basic_skill", false)):
			continue
		var preview: SkillInstance = SkillInstance.new(data, null)
		if preview.cast_time(battle.stats) > 0.0 and cast_skill.is_empty():
			cast_skill = skill_id
		elif preview.cast_time(battle.stats) <= 0.0 and instant_skill.is_empty():
			instant_skill = skill_id
	assert_false(cast_skill.is_empty(), "魔法師有要詠唱的技能")
	var card: DraftCard = DraftCard.new()
	card.kind = DraftCard.Kind.NEW_SKILL
	card.skill_id = cast_skill
	var subtitle: String = str(LevelUpPanel.describe(card, battle)["subtitle"])
	var data: Dictionary = GameData.skills[cast_skill]
	var preview: SkillInstance = SkillInstance.new(data, null)
	var cast_text: String = ("%.1f" % preview.cast_time(battle.stats)).trim_suffix(".0")
	var cooldown_text: String = ("%.1f" % preview.cooldown(battle.stats)).trim_suffix(".0")
	assert_string_contains(subtitle, "詠唱 %s 秒" % cast_text, "寫詠唱（%s）" % subtitle)
	assert_string_contains(subtitle, "冷卻 %s 秒" % cooldown_text, "寫冷卻（%s）" % subtitle)
	if not instant_skill.is_empty():
		card.skill_id = instant_skill
		subtitle = str(LevelUpPanel.describe(card, battle)["subtitle"])
		assert_false(subtitle.contains("詠唱"), "瞬發的不寫詠唱（%s）" % subtitle)
		assert_string_contains(subtitle, "冷卻", "瞬發的也寫冷卻")
