extends GutTest
## 種族與屬性的顯示（SX-38）：角色面板的「種族與屬性」列（CharacterSheet.affinity_rows：只列非零、
## 抗性夾上限、順序）、數值的名稱與百分比（GearText）、頭目血條旁的屬性與種族（EventHud）。
## 讀現行資料（抗性上限 0.5）。

const EPSILON: float = 0.0001


func _stats() -> CharacterStats:
	return CharacterStats.new(GameData.get_class_data("swordsman"), {}, GameData.balance)


func _races() -> PackedStringArray:
	return PackedStringArray(GameData.balance.get(CardCatalog.KEY_RACES, []))


func _ranks() -> PackedStringArray:
	return EnemyManager.RANK_IDS.slice(EnemyManager.RANK_ELITE)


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


func test_boss_tags() -> void:
	assert_eq(EventHud.boss_tags_text({"element": "fire", "race": "animal"}), "火屬性・動物型", "屬性・種族")
	assert_eq(EventHud.boss_tags_text({"race": "demon"}), "無屬性・邪惡型", "沒寫屬性是無屬性")
	var elements: Dictionary = GameData.balance.get("elements", {})
	assert_eq(EventHud.element_color(elements, "fire"), Color("ff7a2a"), "屬性色")
	assert_eq(EventHud.element_color(elements, "nope"), Color.WHITE, "沒有的屬性是白色")


## 每一隻頭目與災主都有合法的屬性與種族，顯示得出名稱。
func test_every_boss_has_tags() -> void:
	var bosses: int = 0
	for monster: Dictionary in GameData.monsters:
		var rank: String = str(monster.get("rank", ""))
		if rank != "miniboss" and rank != "boss":
			continue
		bosses += 1
		var text: String = EventHud.boss_tags_text(monster)
		assert_false(
			text.contains("ELEMENT_") or text.contains("RACE_"), "%s：%s" % [monster["id"], text]
		)
	assert_gt(bosses, 3, "讀到頭目與災主")
