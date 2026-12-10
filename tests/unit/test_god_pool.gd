extends "res://tests/fixtures/baseline_test.gd"
## 神祇的卡池（S1.6-06～07、SX-07）：只出已擁有技能的神祇（普攻沒有神祇，M-12）、拿到後只出同一位的精煉、
## 轉化與一般神祇共用一個位置、
## 精煉上限、變換神祇特權、神祇卡套用，以及固定種子 2000 次寶箱抽樣。用正式的職業資料。

const EPSILON: float = 0.001
const OPEN_MAP: Dictionary = {
	"bounds": {"min": [-40.0, -40.0], "max": [40.0, 40.0]},
	"cell_size": 1.0,
	"spawn": [0.0, 0.0],
	"obstacles": [],
}

var _battle: Battle


func _setup(class_id: String) -> void:
	_battle = Battle.new(
		ArenaMap.from_layout(OPEN_MAP),
		GameData.get_class_data(class_id),
		GameData.map_monsters("map_test_arena"),
		GameData.balance,
		Rng.new(9),
		GameData.skills
	)
	_battle.spawner.enabled = false
	_battle.affix_table = GameData.affixes
	_battle.set_item_table(GameData.run_items)
	_battle.god_table = GameData.gods


func _god_ids() -> PackedStringArray:
	var ids: PackedStringArray = []
	for card: DraftCard in DraftPool.god_candidates(_battle.draft_context()):
		ids.append(card.item_id + ("+" if card.upgrade else ""))
	ids.sort()
	return ids


func test_candidates_only_for_owned_skills() -> void:
	_setup("swordsman")
	assert_eq(_god_ids(), PackedStringArray([]), "揮砍沒有神祇（維達移到盾擊）")
	_battle.learn_skill(GameData.get_skill("sw_bash"))
	_battle.learn_skill(GameData.get_skill("sw_endure"))
	assert_eq(_god_ids(), PackedStringArray(["god_tyr"]), "學了狂擊才出提爾；霸體沒有神祇")
	_battle.learn_skill(GameData.get_skill("sw_shield_slam"))
	assert_eq(_god_ids(), PackedStringArray(["god_tyr", "god_vidar"]), "學了盾擊才出維達")
	# 效果還沒實作的神祇不出現（目前 12 位都已實作，所以用一筆不認得的效果來驗證這條規則）。
	var table: Dictionary[String, Dictionary] = {}
	for god_id: String in GameData.gods:
		table[god_id] = GameData.gods[god_id]
	table["god_tyr"] = {
		"id": "god_tyr", "skill": "sw_bash", "class": "swordsman", "effect": "not_implemented_yet"
	}
	_battle.god_table = table
	assert_eq(_god_ids(), PackedStringArray(["god_vidar"]), "效果還沒實作的神祇不進卡池")
	_setup("mage")
	assert_eq(_god_ids(), PackedStringArray([]), "魔力彈沒有神祇")
	_battle.learn_skill(GameData.get_skill("mg_fire_ball"))
	assert_eq(_god_ids(), PackedStringArray(["god_baldr"]), "只出魔法師的神祇")


func test_after_first_god_only_refines() -> void:
	_setup("swordsman")
	_battle.learn_skill(GameData.get_skill("sw_bash"))
	_battle.learn_skill(GameData.get_skill("sw_shield_slam"))
	assert_true(_battle.add_god("god_tyr"), "取得提爾")
	assert_eq(_god_ids(), PackedStringArray(["god_tyr+"]), "之後只出提爾（精煉）")
	assert_true(_battle.add_god("god_tyr"), "再拿一次")
	assert_eq(_battle.god.refine, 1, "精煉 1")
	var context: DraftContext = _battle.draft_context()
	context.god_swap = true
	var ids: PackedStringArray = []
	for card: DraftCard in DraftPool.god_candidates(context):
		ids.append(card.item_id)
	ids.sort()
	assert_eq(ids, PackedStringArray(["god_tyr", "god_vidar"]), "有變換神祇特權時才出其他神祇（WP3.4）")
	_battle.god.refine = int(GameData.get_balance_section("gods")["max_refine"])
	assert_eq(_god_ids(), PackedStringArray([]), "精煉到上限後不再出現")


func test_god_card_applies_and_attaches() -> void:
	_setup("swordsman")
	var bash: SkillInstance = _battle.learn_skill(GameData.get_skill("sw_bash"))
	_battle.apply_card(DraftCard.god("god_tyr", false, 1.0))
	assert_eq(bash.god, _battle.god, "神祇掛在狂擊上")
	assert_almost_eq(bash.crit_bonus(), 0.1, EPSILON, "狂擊的爆擊率 +10%（M-13）")
	_battle.apply_card(DraftCard.god("god_tyr", true, 1.0))
	assert_eq(_battle.god.refine, 1, "精煉卡 +1")
	# 換神祇（變換神祇特權）：舊技能的神祇拿掉。
	assert_true(_battle.add_god("god_vidar"), "換成維達")
	assert_null(bash.god, "狂擊不再有神祇")
	assert_eq(_battle.god.refine, 0, "換神祇後精煉歸零")


## SX-07：轉化神祇與一般神祇共用一個位置；用變換神祇換成另一種時，原本那一位整個拿掉。
func test_one_god_across_kinds() -> void:
	_setup("swordsman")
	var bash: SkillInstance = _battle.learn_skill(GameData.get_skill("sw_bash"))
	var swap: String = DraftPrivileges.SWAP_GOD
	_battle.privileges.set_level(swap, 0)
	var str_before: float = _battle.stats.attribute(StatIds.STR)
	_battle.apply_card(DraftCard.god("god_tyr", false, 1.0))
	assert_eq(GodSlot.held(_battle), "god_tyr", "持有提爾")
	assert_true(DraftPool.blessing_candidates(_battle.draft_context()).is_empty(), "有轉化神祇時不出一般神祇")
	_battle.privileges.set_level(swap, 1)
	assert_false(DraftPool.blessing_candidates(_battle.draft_context()).is_empty(), "有變換神祇時一般神祇也會出")
	var blessing: DraftCard = DraftCard.blessing("god_modi", false, 1.0)
	blessing.values = [3.0, 0.1]
	_battle.apply_card(blessing)
	assert_null(_battle.god, "提爾拿掉")
	assert_null(bash.god, "狂擊上的神祇拿掉")
	assert_eq(_battle.privileges.uses(swap), 0, "用掉一次變換神祇")
	assert_eq(GodSlot.held(_battle), "god_modi", "換成摩迪")
	assert_almost_eq(_battle.stats.attribute(StatIds.STR), str_before + 3.0, EPSILON, "STR +3")
	assert_true(_god_ids().is_empty(), "有一般神祇時不出轉化神祇")
	_battle.privileges.set_level(swap, 1)
	_battle.apply_card(DraftCard.god("god_tyr", false, 1.0))
	assert_eq(_battle.god.id, "god_tyr", "換回提爾")
	assert_eq(bash.god, _battle.god, "掛回狂擊")
	assert_true(_battle.blessings.order.is_empty(), "摩迪拿掉")
	assert_almost_eq(_battle.stats.attribute(StatIds.STR), str_before, EPSILON, "STR 回到原本")
	assert_eq(_battle.privileges.uses(swap), 0, "再用掉一次")


func test_chest_sampling_respects_god_rules() -> void:
	_setup("swordsman")
	_battle.learn_skill(GameData.get_skill("sw_bash"))
	_battle.learn_skill(GameData.get_skill("sw_shield_slam"))
	var rng: Rng = Rng.new(31)
	var cards: int = int(GameData.get_balance_section("chests")["cards"])
	var seen: Dictionary = {}
	for n: int in 2000:
		for card: DraftCard in DraftPool.draw_items(_battle.draft_context(), rng, cards):
			if card.kind != DraftCard.Kind.GOD:
				continue
			seen[card.item_id] = int(seen.get(card.item_id, 0)) + 1
			assert_eq(card.quality, GodModifier.LEGENDARY_QUALITY, "神祇固定傳說")
	var keys: Array = seen.keys()
	keys.sort()
	assert_eq(keys, ["god_tyr", "god_vidar"], "只出已擁有技能的神祇（%s）" % [seen])
	_battle.add_god("god_vidar")
	seen.clear()
	for n: int in 2000:
		for card: DraftCard in DraftPool.draw_items(_battle.draft_context(), rng, cards):
			if card.kind == DraftCard.Kind.GOD:
				seen[card.item_id] = int(seen.get(card.item_id, 0)) + 1
				assert_true(card.upgrade, "已經有神祇：只會是精煉")
	assert_eq(seen.keys(), ["god_vidar"], "拿了維達之後只出維達")
	assert_gt(int(seen.get("god_vidar", 0)), 100, "精煉卡會出現（%d／2000）" % int(seen.get("god_vidar", 0)))
