extends GutTest
## 素質重置（SX-23；03-formulas.md 第 1.1 節）：返還的點數、花費（一次固定 100 碎銀）、
## 碎銀不夠或沒有可重置時擋下、重置後用返還的點數可以剛好配回原本的素質。config 自己給（不讀資料檔的數值）。

const CONFIG: Dictionary = {
	"initial_value": 1,
	"max_value": 99,
	"point_cost": "floor((value - 1) / 10) + 2",
	"points_per_level": "floor(level / 5) + 3",
	"reset_silver": 100,
}


func _character(attributes: Dictionary, unspent: int) -> Dictionary:
	return {"id": "c", "attributes": attributes.duplicate(), "unspent_points": unspent}


func test_refund_and_cost() -> void:
	# STR 1 → 12：1～10 每點 2、11 是 3 → 23；AGI 1 → 3：2 + 2 = 4。
	var character: Dictionary = _character({"str": 12, "agi": 3}, 5)
	assert_eq(AttributeReset.refund(character, CONFIG), 27, "返還 23 + 4 點")
	assert_eq(AttributeReset.cost(character, CONFIG), 100, "一次 100 碎銀")
	var big: Dictionary = _character({"str": 41, "int": 30, "dex": 22}, 0)
	assert_gt(AttributeReset.refund(big, CONFIG), 27, "返還的點數比較多")
	assert_eq(AttributeReset.cost(big, CONFIG), 100, "返還點數不影響花費")
	assert_eq(AttributeReset.refund(_character({}, 0), CONFIG), 0, "都在初始值：0")


func test_apply_resets_and_charges() -> void:
	var character: Dictionary = _character({"str": 12, "agi": 3, "vit": 1}, 5)
	var account: Dictionary = {"silver": 130}
	assert_eq(AttributeReset.apply(character, account, CONFIG), AttributeReset.OK, "成功")
	assert_eq(int(account["silver"]), 30, "扣 100 碎銀")
	assert_eq(int(character["unspent_points"]), 32, "剩餘 5 + 返還 27")
	for attribute: StringName in StatIds.ATTRIBUTES:
		assert_eq(int(character["attributes"][String(attribute)]), 1, "%s 回到 1" % attribute)


func test_denied() -> void:
	var character: Dictionary = _character({"str": 12, "agi": 3}, 5)
	var poor: Dictionary = {"silver": 99}
	assert_eq(AttributeReset.check(character, poor, CONFIG), AttributeReset.DENY_SILVER, "差 1 碎銀")
	assert_eq(AttributeReset.apply(character, poor, CONFIG), AttributeReset.DENY_SILVER, "不重置")
	assert_eq(int(poor["silver"]), 99, "碎銀不變")
	assert_eq(int(character["attributes"]["str"]), 12, "素質不變")
	assert_eq(int(character["unspent_points"]), 5, "剩餘點數不變")
	var fresh: Dictionary = _character({}, 48)
	assert_eq(
		AttributeReset.check(fresh, {"silver": 999}, CONFIG), AttributeReset.DENY_EMPTY, "沒有可重置的"
	)
	assert_eq(
		AttributeReset.check(character, {"silver": 100}, CONFIG), AttributeReset.OK, "剛好 100 也可以"
	)


func test_refund_buys_back_the_same_build() -> void:
	var before: Dictionary = {"str": 31, "agi": 22, "vit": 9, "int": 1, "dex": 15, "luk": 4}
	var character: Dictionary = _character(before, 7)
	AttributeReset.apply(character, {"silver": 9999}, CONFIG)
	var allocation: AttributeAllocation = CharacterSheet.allocation_of(character, CONFIG)
	assert_true(allocation.apply_target(before), "返還的點數配得回原本的素質")
	assert_eq(allocation.remaining, 7, "配回去之後剩下原本沒用的 7 點")


func test_reasons_have_translations() -> void:
	for key: String in [AttributeReset.DENY_EMPTY, AttributeReset.DENY_SILVER]:
		assert_ne(TranslationServer.translate(key), key, "有翻譯：%s" % key)
