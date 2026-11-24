extends "res://tests/fixtures/baseline_test.gd"
## AttributeAllocation（S1.2-02～03；03-formulas.md 第 1 節）：創角 48 點、加點的本次消耗、
## 點數不足時不能加、退回、重置、推薦配點、上限、以已存檔的值為下限（角色面板）。

const STR: String = "str"
const AGI: String = "agi"
const VIT: String = "vit"


func _config() -> Dictionary:
	return GameData.get_balance_section("attributes")


func _fresh() -> AttributeAllocation:
	return AttributeAllocation.for_creation(_config())


func test_creation_starts_with_48_points_and_initial_values() -> void:
	var allocation: AttributeAllocation = _fresh()
	assert_eq(allocation.remaining, 48, "創角 48 點（S1.2-02）")
	assert_eq(allocation.values.size(), 6, "六項素質")
	for attribute: StringName in StatIds.ATTRIBUTES:
		assert_eq(allocation.values[str(attribute)], int(_config()["initial_value"]))


func test_raise_cost_matches_formula_and_increases_with_value() -> void:
	var allocation: AttributeAllocation = _fresh()
	assert_eq(allocation.raise_cost(STR), 2, "v=1 → 2")
	for i: int in 9:
		allocation.raise(STR)
	assert_eq(allocation.values[STR], 10)
	assert_eq(allocation.raise_cost(STR), 2, "v=10 → 2")
	allocation.raise(STR)
	assert_eq(allocation.raise_cost(STR), 3, "v=11 → 3（S1.2-03：越高越貴）")
	assert_eq(allocation.remaining, 48 - 20, "1→11 花 20 點")


func test_all_points_into_one_attribute_reaches_20_with_1_left() -> void:
	# 03-formulas.md 第 1 節的測試向量：1→11 花 20、11→20 花 27、剩 1。
	var allocation: AttributeAllocation = _fresh()
	while allocation.raise(STR):
		pass
	assert_eq(allocation.values[STR], 20)
	assert_eq(allocation.remaining, 1)
	assert_false(allocation.can_raise(STR), "剩 1 點、本次消耗 3：不能加")
	assert_false(allocation.raise(STR), "點數不足時加點失敗")
	assert_eq(allocation.values[STR], 20, "失敗時數值不變")
	assert_false(allocation.can_raise(AGI), "其他素質本次消耗 2，也不能加")


func test_lower_refunds_the_cost_of_that_point() -> void:
	var allocation: AttributeAllocation = _fresh()
	assert_false(allocation.can_lower(STR), "在下限時不能退回")
	for i: int in 11:
		allocation.raise(STR)
	var before: int = allocation.remaining
	assert_true(allocation.lower(STR))
	assert_eq(allocation.values[STR], 11)
	assert_eq(allocation.remaining, before + 3, "退回 11→12 那一點的 3 點")
	assert_true(allocation.lower(STR))
	assert_eq(allocation.remaining, before + 3 + 2, "再退回 10→11 那一點的 2 點")


func test_reset_returns_everything() -> void:
	var allocation: AttributeAllocation = _fresh()
	allocation.raise(STR)
	allocation.raise(VIT)
	allocation.raise(VIT)
	assert_eq(allocation.spent(), 6)
	allocation.reset()
	assert_eq(allocation.remaining, 48)
	assert_eq(allocation.spent(), 0)
	assert_eq(allocation.values[VIT], 1)


func test_recommended_allocations_fit_in_48_points() -> void:
	use_live_data()
	# 職業的推薦配點（data/classes/ 的 default_attributes）一定要買得起。
	for entry: Dictionary in GameData.classes:
		var allocation: AttributeAllocation = _fresh()
		var target: Dictionary = entry["default_attributes"]
		assert_true(allocation.apply_target(target), "%s 的推薦配點可以套用" % entry["id"])
		for key: String in allocation.values:
			assert_eq(allocation.values[key], int(target.get(key, 1)), "%s %s" % [entry["id"], key])
		assert_between(allocation.remaining, 0, 1, "%s 的推薦配點把點數用完（最多剩 1）" % entry["id"])


func test_apply_target_over_budget_keeps_current_values() -> void:
	var allocation: AttributeAllocation = _fresh()
	allocation.raise(AGI)
	assert_false(allocation.apply_target({STR: 30}), "1→30 需要 75 點，超過 48")
	assert_eq(allocation.values[AGI], 2, "失敗時維持原狀")
	assert_eq(allocation.remaining, 46)
	assert_false(allocation.apply_target({STR: 0}), "低於下限不行")


func test_max_value_caps_raising() -> void:
	var config: Dictionary = _config().duplicate()
	config["max_value"] = 5
	var allocation: AttributeAllocation = AttributeAllocation.new({}, 100, config)
	for i: int in 10:
		allocation.raise(STR)
	assert_eq(allocation.values[STR], 5, "停在上限")
	assert_true(allocation.is_maxed(STR))
	assert_eq(allocation.raise_cost(STR), 0, "到上限時沒有本次消耗")
	assert_false(allocation.can_raise(STR))


func test_floors_from_saved_values_for_character_panel() -> void:
	# 角色面板：已存檔的值是下限，只能分配新得到的點數。
	var saved: Dictionary = {STR: 15, AGI: 4, VIT: 7, "int": 1, "dex": 3, "luk": 1}
	var allocation: AttributeAllocation = AttributeAllocation.new(saved, 7, _config())
	assert_eq(allocation.raise_cost(STR), 3, "v=15 → 3")
	assert_false(allocation.can_lower(STR), "不能退回已存檔的點數")
	assert_true(allocation.raise(STR))
	assert_true(allocation.raise(STR))
	assert_eq(allocation.remaining, 1)
	assert_true(allocation.lower(STR))
	assert_eq(allocation.remaining, 4)
	assert_eq(allocation.to_dictionary()[STR], 16)
