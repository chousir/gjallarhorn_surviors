extends GutTest
## 附加能力的說明文字（SX-39）：逐行加行號、第 4 行標成傳說、擲到的屬性或種族代入、
## 新數值的百分比與名稱；舊裝備照舊（不加行號、傳說的指定技能傷害在最後）。讀現行資料與翻譯表。

const TOLERANCE: float = 0.0001

var _catalog: GearCatalog


func before_all() -> void:
	_catalog = GearCatalog.from_game_data()


func _row(id: String, stat: String, value: float) -> Dictionary:
	return {GearItem.KEY_ID: id, GearItem.KEY_STAT: stat, GearItem.KEY_VALUE: value}


func _lined_item() -> Dictionary:
	var affixes: Array[Dictionary] = [
		_row("atk", "equipment_atk", 12.0),
		_row("vs_element", "damage_vs_element:fire", 0.08),
		_row("vs_race", "damage_vs:animal", 0.06),
		_row("crit", "crit_bonus", 0.03),
	]
	var item: Dictionary = GearItem.make(
		"eq_broadsword", 3, GearItem.QUALITY_LEGENDARY, 30.0, affixes, {}, 2, false
	)
	item[GearItem.KEY_LINES] = true
	return item


func test_lined_rows_numbered_and_gold_fourth() -> void:
	var rows: Array[Dictionary] = GearText.detail_rows(_lined_item(), _catalog)
	assert_eq(rows.size(), 5, "基礎數值 + 4 行")
	assert_false(bool(rows[0]["legendary"]), "基礎數值不是傳說行")
	assert_eq(str(rows[1]["text"]), tr("UI_GEAR_AFFIX_LINE") % [1, "ATK +12"], "第 1 行有行號")
	assert_true(str(rows[4]["text"]).begins_with("4. "), "第 4 行的行號")
	assert_true(bool(rows[4]["legendary"]), "第 4 行標成傳說")
	for k: int in range(1, 4):
		assert_false(bool(rows[k]["legendary"]), "第 %d 行不是傳說" % k)


func test_targets_substituted() -> void:
	var rows: Array[Dictionary] = GearText.detail_rows(_lined_item(), _catalog)
	var element_text: String = str(rows[2]["text"])
	assert_true(element_text.contains(tr("ELEMENT_FIRE")), "代入屬性：%s" % element_text)
	assert_true(element_text.contains("8.0%"), "百分比 × 100：%s" % element_text)
	var race_text: String = str(rows[3]["text"])
	assert_true(race_text.contains(tr("RACE_ANIMAL")), "代入種族：%s" % race_text)
	for row: Dictionary in rows:
		assert_false(str(row["text"]).contains("{"), "沒有留下佔位：%s" % row["text"])


func test_resist_and_flat_lines() -> void:
	var resist: String = GearText.affix_line(_row("resist_element", "resist_element:water", 0.04))
	assert_true(resist.contains(tr("ELEMENT_WATER")) and resist.contains("4.0%"), resist)
	var race: String = GearText.affix_line(_row("resist_race", "resist_race:dragon", 0.05))
	assert_true(race.contains(tr("RACE_DRAGON")) and race.contains("5.0%"), race)
	assert_eq(GearText.affix_line(_row("regen", "regen_bonus", 1.2)), "每秒回復 +1.2", "回復一位小數")
	assert_eq(GearText.affix_line(_row("def", "def", 4.0)), "DEF +4", "DEF 整數")
	var crit_damage: String = GearText.affix_line(_row("crit_damage", "crit_damage_bonus", 0.07))
	assert_true(crit_damage.contains("7.0%"), "爆擊傷害是百分比：%s" % crit_damage)


func test_legacy_item_unchanged() -> void:
	var affixes: Array[Dictionary] = [_row("str", "str", 4.0), _row("crit", "crit_bonus", 0.03)]
	var bonus: Dictionary = {GearItem.KEY_SKILL: "sw_bash", GearItem.KEY_VALUE: 0.15}
	var item: Dictionary = GearItem.make(
		"eq_broadsword", 2, GearItem.QUALITY_LEGENDARY, 30.0, affixes, bonus, 2, false
	)
	var rows: Array[Dictionary] = GearText.detail_rows(item, _catalog)
	assert_eq(rows.size(), 4, "基礎數值、兩條詞綴、技能傷害")
	assert_eq(str(rows[1]["text"]), "STR +4", "舊裝備不加行號")
	assert_true(str(rows[3]["text"]).contains(tr("SKILL_SW_BASH_NAME")), "最後是指定技能傷害")
	for row: Dictionary in rows:
		assert_false(bool(row["legendary"]), "舊裝備沒有傳說行的顏色")


func test_compare_names_and_values() -> void:
	for stat: String in [
		"atk_pct",
		"matk_pct",
		"crit_damage_bonus",
		"melee_range_bonus",
		"regen_bonus",
		"silver_gain",
		"xp_gain",
		"pickup_radius",
		"damage_vs:normal",
	]:
		var name: String = GearText.stat_name(stat)
		assert_false(name.begins_with("UI_GEAR_STATNAME_"), "%s 有名稱" % stat)
		assert_false(name.contains("CARD_TARGET_"), "%s 有名稱" % stat)
	assert_eq(GearText.stat_value("atk_pct", 0.025), "2.5%", "ATK% 是百分比")
	assert_eq(GearText.stat_value("regen_bonus", 1.24), "1.2", "回復一位小數")
	assert_eq(GearText.stat_name("damage_vs:normal"), "對一般敵人傷害", "對一般敵人")


## 生成器產生的新裝備帶著 lines 標記；直接用 make 的舊格式沒有。
func test_generated_items_are_lined() -> void:
	var generator: GearGenerator = GearGenerator.new(_catalog)
	var item: Dictionary = generator.generate("eq_amulet", 1, 2, "mage", Rng.new(3))
	assert_true(GearItem.has_lines(item), "新裝備逐行顯示")
	var legacy: Dictionary = GearItem.make("eq_amulet", 1, 2, 3.0, [], {}, 1, false)
	assert_false(GearItem.has_lines(legacy), "舊格式沒有標記")
