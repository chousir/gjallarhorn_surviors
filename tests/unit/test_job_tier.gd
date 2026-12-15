extends GutTest
## 職業階段（M-21、M-22、M-44；classes.md 第 1.2、2.2 節）：2 轉職業資料、技能欄格數、2 轉天賦的點數池與
## 存放欄位、存檔欄位的預設值。讀現行資料。

const SWORDSMAN: String = "swordsman"
const MAGE: String = "mage"
const FULL_POINTS: int = 50

var _base: TalentTree
var _second: TalentTree


func before_each() -> void:
	_base = TalentTree.from_game_data(SWORDSMAN)
	_second = TalentTiers.second_tree(GameData.talents, GameData.get_promotion(SWORDSMAN), _base)


func test_promotion_data() -> void:
	var blade: Dictionary = GameData.get_promotion(SWORDSMAN)
	var sage: Dictionary = GameData.get_promotion(MAGE)
	assert_eq(str(blade["id"]), "rune_blade")
	assert_eq(str(sage["id"]), "archmage")
	for entry: Dictionary in [blade, sage]:
		assert_eq(JobTier.of(entry), JobTier.SECOND)
		assert_false(bool(entry[JobTier.KEY_AVAILABLE]), "%s 不能轉職" % entry["id"])
		for class_data: Dictionary in GameData.classes:
			assert_ne(str(class_data["id"]), str(entry["id"]), "不在可選的職業清單")
	var bonuses: Dictionary = blade["promotion_bonuses"]
	assert_eq(float(bonuses["base_hp"]), 300.0, "classes.md 2.2")
	assert_eq(float(bonuses["base_armor"]), 10.0)
	assert_eq(_ints(bonuses["attributes"]), [10, 5, 10, 10, 0, 0], "STR／AGI／VIT／INT／DEX／LUK")
	bonuses = sage["promotion_bonuses"]
	assert_eq(float(bonuses["base_hp"]), 150.0)
	assert_eq(float(bonuses["base_armor"]), 4.0)
	assert_eq(_ints(bonuses["attributes"]), [0, 0, 0, 15, 15, 5])


func _ints(attributes: Dictionary) -> Array:
	return ["str", "agi", "vit", "int", "dex", "luk"].map(
		func(key: String) -> int: return int(attributes[key])
	)


func test_active_slots() -> void:
	var class_data: Dictionary = GameData.get_class_data(SWORDSMAN)
	var promotion: Dictionary = GameData.get_promotion(SWORDSMAN)
	assert_eq(JobTier.active_slots(class_data), 4, "S1.5-03：1 轉 4 格")
	assert_eq(JobTier.active_slots(class_data, promotion, 1), 4, "還沒轉職用 1 轉的格數")
	assert_eq(JobTier.active_slots(class_data, promotion, 2), 5, "M-21：2 轉 5 格")
	assert_eq(JobTier.active_slots(class_data, {}, 2), 4, "沒有 2 轉資料照舊")
	assert_eq(JobTier.active_slots({}), JobTier.DEFAULT_ACTIVE_SLOTS, "沒寫")


## 技能欄收到第 max_slots 格為止；卡池的快照用同一個數字。
func test_caster_follows_class_slots() -> void:
	for slots: int in [4, 5]:
		var class_data: Dictionary = GameData.get_class_data(SWORDSMAN).duplicate(true)
		class_data[JobTier.KEY_ACTIVE_SLOTS] = slots
		var battle: Battle = Battle.new(
			ArenaMap.new(),
			class_data,
			GameData.map_monsters("map_test_arena"),
			GameData.balance,
			Rng.new(1),
			GameData.skills
		)
		var added: int = 0
		for skill_id: String in GameData.skills:
			var data: Dictionary = GameData.skills[skill_id]
			if str(data["class"]) == SWORDSMAN and str(data["behavior"]) != "basic_attack":
				if battle.skills.add_skill(data) != null:
					added += 1
		assert_eq(added, slots, "收 %d 招" % slots)
		assert_eq(battle.draft_context().max_slots, slots, "卡池的格數")


## 2 轉的點數池：要已轉職而且 1 轉投滿 50 點；開放轉職之前角色一律是 1 轉，所以是 0。
func test_second_tier_points() -> void:
	var full: Dictionary = _fill(_base)
	assert_eq(_base.total(full), FULL_POINTS)
	var character: Dictionary = {"job_level": 50, "talents": full, "talents_t2": {}}
	assert_eq(TalentTiers.points(_base, character), FULL_POINTS, "1 轉 = Job 等級")
	assert_eq(TalentTiers.points(_second, character), 0, "還沒轉職")
	character[JobTier.KEY] = 2
	assert_eq(TalentTiers.points(_second, character), FULL_POINTS, "已轉職、1 轉投滿")
	var one: String = (full.keys() as Array).back()
	var partial: Dictionary = full.duplicate()
	partial.erase(one)
	character["talents"] = partial
	assert_eq(TalentTiers.points(_second, character), 0, "1 轉沒投滿")


func test_second_tier_commit_and_reset() -> void:
	var character: Dictionary = {
		"id": "a", "job_level": 50, "talents": _fill(_base), "talents_t2": {}, JobTier.KEY: 2
	}
	var picks: Dictionary = {"tal_rb_hybrid_core": 5, "tal_rb_earth_quaker": 1}
	assert_eq(_second.commit(character, picks), TalentTree.OK)
	assert_eq(character["talents_t2"], picks, "寫在 talents_t2")
	assert_eq(_base.total(TalentTiers.stored(_base, character)), FULL_POINTS, "1 轉不動")
	var account: Dictionary = {"silver": 1000}
	assert_eq(_second.reset(character, account), TalentTree.OK)
	assert_eq(character["talents_t2"], {}, "只重置 2 轉")
	assert_eq(_base.total(TalentTiers.stored(_base, character)), FULL_POINTS)
	assert_eq(_second.commit(character, picks), TalentTree.OK)
	assert_eq(_base.reset(character, account), TalentTree.OK)
	assert_eq(character["talents_t2"], {}, "1 轉重置時 2 轉一起清空")


## 還沒轉職的角色檔裡有 2 轉配點（存檔被改過）：讀檔整理時清掉，1 轉照舊。
func test_second_tier_sanitize() -> void:
	var character: Dictionary = {
		"id": "a",
		"job_level": 50,
		"talents": {"tal_sw_edge": 3},
		"talents_t2": {"tal_rb_hybrid_core": 1}
	}
	assert_true(_second.sanitize(character))
	assert_eq(character["talents_t2"], {})
	assert_eq(character["talents"], {"tal_sw_edge": 3})


## 存檔欄位：舊角色補上預設值，JSON 的浮點數轉回整數，不升版。
func test_save_fields() -> void:
	var old: Dictionary = SaveSchema.normalize_character({"version": 2, "id": "c"})
	assert_eq(old["job_tier"], 1)
	assert_eq(old["talents_t2"], {})
	var read: Dictionary = SaveSchema.normalize_character(
		{"version": 2, "id": "c", "job_tier": 2.0, "talents_t2": {"tal_rb_hybrid_core": 3.0}}
	)
	assert_typeof(read["job_tier"], TYPE_INT)
	assert_eq(read["talents_t2"], {"tal_rb_hybrid_core": 3})
	assert_typeof(read["talents_t2"]["tal_rb_hybrid_core"], TYPE_INT)
	assert_eq(int(read["version"]), SaveSchema.CHARACTER_VERSION, "不升版")


## 一棵樹依規則投滿 50 點（第一條分支剛好 50 點）。
func _fill(tree: TalentTree) -> Dictionary:
	var allocation: Dictionary = {}
	var changed: bool = true
	while changed:
		changed = false
		for node_id: String in tree.branch_nodes(tree.branches[0]):
			while tree.raise(allocation, node_id, FULL_POINTS) == TalentTree.OK:
				changed = true
	return allocation
