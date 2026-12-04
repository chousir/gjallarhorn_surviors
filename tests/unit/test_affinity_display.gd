extends GutTest
## 種族與屬性的顯示（SX-38）：角色面板的「種族與屬性」列（CharacterSheet.affinity_rows：只列非零、
## 抗性夾上限、順序）、數值的名稱與百分比（GearText）、卡片正面的屬性與種族（CardFace；頭目血條不寫）。
## 讀現行資料（抗性上限 0.5）。

const EPSILON: float = 0.0001


func _stats() -> CharacterStats:
	return CharacterStats.new(GameData.get_class_data("swordsman"), {}, GameData.balance)


func _races() -> PackedStringArray:
	return PackedStringArray(GameData.balance.get(CardCatalog.KEY_RACES, []))


func _ranks() -> PackedStringArray:
	return EnemyManager.RANK_IDS


func test_no_rows_without_bonuses() -> void:
	assert_eq(CharacterSheet.affinity_rows(_stats(), _races(), _ranks()).size(), 0, "沒有加成就沒有列")


func test_rows_order_and_cap() -> void:
	var stats: CharacterStats = _stats()
	for pair: Array in [
		[StatIds.resist_element("fire"), 0.2],
		[StatIds.resist_race("animal"), 0.8],
		[StatIds.damage_vs_element("water"), 0.1],
		[StatIds.damage_vs("boss"), 0.12],
		[StatIds.damage_vs("demon"), 0.15],
	]:
		stats.block.add_modifier(Modifier.flat(pair[0], pair[1], "test"))
	var rows: Array[Dictionary] = CharacterSheet.affinity_rows(stats, _races(), _ranks())
	var ids: PackedStringArray = []
	for row: Dictionary in rows:
		ids.append(str(row[CharacterSheet.KEY_ID]))
	assert_eq(
		ids,
		PackedStringArray(
			[
				"damage_vs:demon",
				"damage_vs:boss",
				"damage_vs_element:water",
				"resist_race:animal",
				"resist_element:fire"
			]
		),
		"對種族 → 對階級 → 對屬性 → 種族抗性 → 屬性抗性"
	)
	assert_almost_eq(float(rows[3][CharacterSheet.KEY_VALUE]), 0.5, EPSILON, "種族抗性夾在上限 0.5")


func test_stat_names_and_values() -> void:
	assert_eq(GearText.stat_name("damage_vs_element:fire"), "對火屬性傷害", "對屬性")
	assert_eq(GearText.stat_name("resist_race:animal"), "動物型抗性", "種族抗性")
	assert_eq(GearText.stat_name("resist_element:water"), "水屬性抗性", "屬性抗性")
	assert_eq(GearText.stat_name("damage_vs:boss"), "對災主傷害", "對階級")
	assert_eq(GearText.stat_value("resist_element:water", 0.25), "25.0%", "百分比")
	assert_eq(GearText.stat_value("damage_vs_element:fire", 0.1), "10.0%", "百分比")


func test_card_face_tags() -> void:
	assert_eq(CardFace.element_of({"element": "fire", "race": "animal"}), "fire", "屬性")
	assert_eq(CardFace.element_of({"race": "demon"}), "neutral", "沒寫屬性是無屬性")
	var elements: Dictionary = GameData.balance.get("elements", {})
	assert_eq(CardFace.element_color(elements, "fire"), Color("ff7a2a"), "屬性色")
	assert_eq(CardFace.element_color(elements, "nope"), Color.WHITE, "沒有的屬性是白色")


## 每一張卡都找得到來源怪物，屬性與種族顯示得出名稱（卡片正面）。
func test_every_card_has_tags() -> void:
	var catalog: CardCatalog = CardCatalog.from_game_data()
	for card_id: String in catalog.ids():
		var monster: Dictionary = CardsPage.source_monster(card_id)
		assert_false(monster.is_empty(), "%s 的來源怪物" % card_id)
		var element: String = tr(GearText.element_name_key(CardFace.element_of(monster)))
		var race: String = tr(GearText.target_name_key(str(monster.get("race", ""))))
		assert_false(
			element.contains("ELEMENT_") or race.contains("RACE_") or race.contains("CARD_TARGET_"),
			"%s：%s・%s" % [card_id, element, race]
		)
	assert_gt(catalog.ids().size(), 10, "讀到卡片")
