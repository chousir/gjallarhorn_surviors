extends GutTest
## 主城 NPC 的進度台詞（SX-43）：條件挑選（HubLines）——沒寫條件的永遠符合、通關、紀錄門檻、
## 多個條件要全部符合、不認得的條件不符合、取最後一個符合的；現行資料三位 NPC 的進度順序。

const LINES: Array = [
	{"text": "L_PROLOGUE"},
	{"when": {"cleared": "map_a"}, "text": "L_A"},
	{"when": {"cleared": "map_b"}, "text": "L_B"},
	{"when": {"record_min": {"key": "horn_inscriptions", "count": 3}}, "text": "L_HORN"},
	{"when": {"weather": "rain"}, "text": "L_NEVER"},
]


func _account(cleared: Array, inscriptions: int) -> Dictionary:
	var account: Dictionary = {"cleared_maps": cleared}
	if inscriptions > 0:
		Achievements.add_record(account, Achievements.RECORD_INSCRIPTIONS, inscriptions)
	return account


func test_pick_takes_the_last_match() -> void:
	assert_eq(HubLines.pick(LINES, {}), "L_PROLOGUE", "新帳號：序章")
	assert_eq(HubLines.pick(LINES, _account(["map_a"], 0)), "L_A", "通關 A")
	assert_eq(HubLines.pick(LINES, _account(["map_a", "map_b"], 2)), "L_B", "通關 B、銘文 2 塊")
	assert_eq(HubLines.pick(LINES, _account(["map_a"], 3)), "L_HORN", "銘文 3 塊（沒通關 B 也算）")
	assert_eq(HubLines.pick(LINES, _account(["map_a", "map_b"], 3)), "L_HORN", "全部達成")
	assert_eq(HubLines.pick([], {}), "", "沒有台詞")
	assert_eq(HubLines.pick([{"when": {"cleared": "map_a"}, "text": "L_A"}], {}), "", "都不符合")


func test_all_conditions_must_hold() -> void:
	var when: Dictionary = {
		"cleared": "map_a", "record_min": {"key": "horn_inscriptions", "count": 2}
	}
	assert_false(HubLines.matches(when, _account(["map_a"], 1)), "紀錄不夠")
	assert_false(HubLines.matches(when, _account([], 2)), "沒通關")
	assert_true(HubLines.matches(when, _account(["map_a"], 2)), "兩個都符合")
	assert_true(HubLines.matches({}, {}), "沒寫條件")
	assert_false(HubLines.matches({"record_min": 3}, {}), "record_min 不是物件")


## 現行資料：序章 → 通關灰燼邊疆（行商）→ 通關尼達維勒深淵（鐵匠、史官）→ 銘文 3／3。
func test_live_progression() -> void:
	var hub: Dictionary = GameData.hub
	var fresh: Dictionary = _account([], 0)
	var ashen: Dictionary = _account(["map_ashen_marches"], 0)
	var deeps: Dictionary = _account(["map_ashen_marches", "map_nidavellir_deeps"], 2)
	var horn: Dictionary = _account(["map_ashen_marches", "map_nidavellir_deeps"], 3)
	var expected: Dictionary = {
		"npc_trader":
		[
			"NPC_TRADER_LINE_PROLOGUE",
			"NPC_TRADER_LINE_ASHEN",
			"NPC_TRADER_LINE_ASHEN",
			"NPC_TRADER_LINE_ASHEN"
		],
		"npc_smith":
		[
			"NPC_SMITH_LINE_PROLOGUE",
			"NPC_SMITH_LINE_PROLOGUE",
			"NPC_SMITH_LINE_DEEPS",
			"NPC_SMITH_LINE_INSCRIPTIONS"
		],
		"npc_skald":
		[
			"NPC_SKALD_LINE_PROLOGUE",
			"NPC_SKALD_LINE_PROLOGUE",
			"NPC_SKALD_LINE_DEEPS",
			"NPC_SKALD_LINE_INSCRIPTIONS"
		],
	}
	for npc_id: String in expected:
		var stages: Array = expected[npc_id]
		var accounts: Array[Dictionary] = [fresh, ashen, deeps, horn]
		for k: int in accounts.size():
			assert_eq(
				HubLines.line_for(hub, npc_id, accounts[k]), stages[k], "%s 第 %d 階段" % [npc_id, k]
			)
			assert_ne(tr(stages[k]), stages[k], "%s 有翻譯" % stages[k])
	assert_eq(HubLines.line_for(hub, "npc_marshal", fresh), "", "統領沒有進度台詞")
