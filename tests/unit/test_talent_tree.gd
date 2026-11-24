extends "res://tests/fixtures/baseline_test.gd"
## 天賦樹的規則引擎（S1.3-01～08、SX-04；docs/design/07-talents.md 第 1 節的拒絕表逐條）：
## 可用點數、加點、拿回暫存的點、整份檢查、讀檔整理、確定、重置費用。用正式資料 data/talents/
## （劍士），「別的職業的節點」另外加一筆假的魔法師節點。資料本身的檢查在 test_talent_data。

const SWORDSMAN: String = "swordsman"
## 第 1 列（武器分支）。
const EDGE: String = "tal_sw_edge"
const BASH_STUDY: String = "tal_sw_bash_study"
const SWORD_WAVE: String = "tal_sw_sword_wave"
## 第 2 列：前置 = 狂擊鑽研。
const BONE_SHAKER: String = "tal_sw_bone_shaker"
## 第 2 列、沒有前置、限單手劍。
const LIGHT_BLADE: String = "tal_sw_light_blade"
const FLAME_BURST: String = "tal_sw_flame_burst"
## 第 3 列。
const WIDE_ARC: String = "tal_sw_wide_arc"
## 狂怒分支第 1 列。
const HAWK_EYE: String = "tal_sw_hawk_eye"
const MAGE_NODE: String = "tal_mg_test"

var _tree: TalentTree


func before_each() -> void:
	super()
	var data: Dictionary = GameData.talents.duplicate(true)
	(
		(data["nodes"] as Array)
		. append(
			{
				"id": MAGE_NODE,
				"class": "mage",
				"branch": "mg_test",
				"row": 1,
				"col": 1,
				"max": 1,
				"frame": "normal",
				"requires": "",
				"weapon": "",
				"effects": [],
			}
		)
	)
	_tree = TalentTree.from_data(data, SWORDSMAN)


func test_rules_from_data() -> void:
	assert_eq(_tree.max_points, 50, "S1.3-01：上限 50 點")
	assert_eq(_tree.points_per_row, 5, "S1.3-02：每 5 點開一列")
	assert_eq(_tree.rows, 7, "S1.3-02：7 列")
	assert_eq(_tree.branches.size(), 3, "三條分支")
	assert_false(_tree.nodes.has(MAGE_NODE), "只收自己職業的節點")
	for row: int in range(1, 8):
		assert_eq(_tree.row_threshold(row), 5 * (row - 1), "第 %d 列的門檻" % row)


func test_available_points_follow_job_level() -> void:
	assert_eq(_tree.available_points(0), 0)
	assert_eq(_tree.available_points(3), 3, "每升 1 級 Job 得 1 點")
	assert_eq(_tree.available_points(50), 50)
	assert_eq(_tree.available_points(60), 50, "上限 50 點")


func test_raise_first_row() -> void:
	var allocation: Dictionary = {}
	assert_eq(_tree.raise(allocation, EDGE, 2), TalentTree.OK)
	assert_eq(_tree.raise(allocation, EDGE, 2), TalentTree.OK)
	assert_eq(allocation, {EDGE: 2})
	assert_eq(_tree.total(allocation), 2)


## 拒絕表：可用點數不夠。
func test_deny_no_points() -> void:
	var allocation: Dictionary = {EDGE: 3}
	assert_eq(_tree.raise(allocation, BASH_STUDY, 3), TalentTree.DENY_NO_POINTS)
	assert_eq(allocation, {EDGE: 3}, "被拒絕時不改")


## 拒絕表：超過 50 點（Job 50 已投入 50 點）。
func test_deny_over_cap() -> void:
	var allocation: Dictionary = _full_allocation()
	assert_eq(_tree.total(allocation), 50)
	assert_eq(_tree.validate(allocation, 50), TalentTree.OK, "50 點的合法配點")
	assert_eq(_tree.can_raise(allocation, "tal_sw_berserk_roar", 60), TalentTree.DENY_NO_POINTS)


## 拒絕表：超過節點上限。
func test_deny_maxed() -> void:
	var allocation: Dictionary = {EDGE: 5}
	assert_eq(_tree.raise(allocation, EDGE, 10), TalentTree.DENY_MAXED)
	assert_eq(_tree.raise(allocation, SWORD_WAVE, 10), TalentTree.OK)
	assert_eq(_tree.raise(allocation, SWORD_WAVE, 10), TalentTree.DENY_MAXED, "綠框上限 1")


## 拒絕表：那一列還沒開（分支只投入 4 點）。
func test_deny_row_locked() -> void:
	var allocation: Dictionary = {EDGE: 4}
	assert_eq(_tree.can_raise(allocation, LIGHT_BLADE, 10), TalentTree.DENY_ROW)
	allocation[EDGE] = 5
	assert_eq(_tree.can_raise(allocation, LIGHT_BLADE, 10), TalentTree.OK, "第 5 點開第 2 列")
	assert_eq(_tree.can_raise(allocation, WIDE_ARC, 20), TalentTree.DENY_ROW, "第 3 列要 10 點")


## 列的點數只算同一條分支。
func test_rows_count_branch_only() -> void:
	var allocation: Dictionary = {HAWK_EYE: 5}
	assert_eq(_tree.can_raise(allocation, LIGHT_BLADE, 10), TalentTree.DENY_ROW)


## 拒絕表：前置沒點滿（狂擊鑽研 4／5，加震骨）。
func test_deny_prerequisite() -> void:
	var allocation: Dictionary = {BASH_STUDY: 4, EDGE: 1}
	assert_eq(_tree.can_raise(allocation, BONE_SHAKER, 10), TalentTree.DENY_PREREQ)
	allocation[BASH_STUDY] = 5
	assert_eq(_tree.can_raise(allocation, BONE_SHAKER, 10), TalentTree.OK, "前置點滿就可以（R1）")


## 拒絕表：別的職業的節點、不存在的節點。
func test_deny_class_and_unknown() -> void:
	var allocation: Dictionary = {}
	assert_eq(_tree.raise(allocation, MAGE_NODE, 10), TalentTree.DENY_CLASS)
	assert_eq(_tree.raise(allocation, "tal_nothing", 10), TalentTree.DENY_UNKNOWN)
	assert_eq(_tree.validate({MAGE_NODE: 1}, 10), TalentTree.DENY_CLASS)
	assert_eq(_tree.validate({"tal_nothing": 1}, 10), TalentTree.DENY_UNKNOWN)
	assert_eq(allocation, {})


## 拿回暫存的點：只能拿回比已確定的多的部分。
func test_lower_only_pending() -> void:
	var saved: Dictionary = {EDGE: 2}
	var allocation: Dictionary = {EDGE: 3}
	assert_eq(_tree.lower(allocation, saved, EDGE), TalentTree.OK)
	assert_eq(allocation, {EDGE: 2})
	assert_eq(_tree.lower(allocation, saved, EDGE), TalentTree.DENY_SAVED, "確定後不能單點退回")
	assert_eq(_tree.lower({}, {}, BASH_STUDY), TalentTree.DENY_SAVED, "0 級沒有東西可以拿回")


## 拒絕表：拿回會讓其他暫存的點不合法（開列的第 5 點、前置）。
func test_deny_lower_breaking_others() -> void:
	var allocation: Dictionary = {EDGE: 5, LIGHT_BLADE: 1}
	assert_eq(_tree.lower(allocation, {}, EDGE), TalentTree.DENY_BREAKS, "第 2 列的點靠這第 5 點")
	assert_eq(_tree.lower(allocation, {}, LIGHT_BLADE), TalentTree.OK)
	assert_eq(_tree.lower(allocation, {}, EDGE), TalentTree.OK, "後面的拿回之後就可以")
	var chained: Dictionary = {BASH_STUDY: 5, BONE_SHAKER: 1}
	assert_eq(_tree.lower(chained, {}, BASH_STUDY), TalentTree.DENY_BREAKS, "震骨的前置")
	assert_eq(chained, {BASH_STUDY: 5, BONE_SHAKER: 1}, "被拒絕時不改")


## 拒絕表：讀檔時的不合法狀態整個重置（不扣碎銀）；合法的原樣保留。
func test_sanitize_on_load() -> void:
	var good: Dictionary = {"id": "a", "job_level": 6, "talents": {EDGE: 5.0, LIGHT_BLADE: 1.0}}
	assert_false(_tree.sanitize(good))
	assert_eq(good["talents"], {EDGE: 5, LIGHT_BLADE: 1}, "JSON 的浮點數轉回整數")
	var too_many: Dictionary = {"id": "b", "job_level": 3, "talents": {EDGE: 5}}
	assert_true(_tree.sanitize(too_many), "點數超過 Job 等級")
	assert_eq(too_many["talents"], {})
	var broken_row: Dictionary = {"id": "c", "job_level": 10, "talents": {LIGHT_BLADE: 1}}
	assert_true(_tree.sanitize(broken_row), "列沒開")
	var broken_prereq: Dictionary = {
		"id": "d", "job_level": 10, "talents": {BASH_STUDY: 4, EDGE: 1, BONE_SHAKER: 1}
	}
	assert_true(_tree.sanitize(broken_prereq), "前置不滿")
	var over_max: Dictionary = {"id": "e", "job_level": 10, "talents": {SWORD_WAVE: 2}}
	assert_true(_tree.sanitize(over_max), "超過上限")
	assert_eq(over_max["talents"], {})


func test_commit_writes_character() -> void:
	var character: Dictionary = {"job_level": 6, "talents": {}}
	assert_eq(_tree.commit(character, {EDGE: 5, LIGHT_BLADE: 1, HAWK_EYE: 0}), TalentTree.OK)
	assert_eq(character["talents"], {EDGE: 5, LIGHT_BLADE: 1}, "0 級不記")
	assert_eq(
		_tree.commit(character, {EDGE: 5, LIGHT_BLADE: 2}), TalentTree.DENY_NO_POINTS, "超過 Job"
	)
	assert_eq(character["talents"], {EDGE: 5, LIGHT_BLADE: 1}, "被拒絕時不改")


## 重置（SX-04、R3）：每點 5 碎銀，扣帳號的碎銀、清空天賦。
func test_reset_costs_silver() -> void:
	var character: Dictionary = {"job_level": 10, "talents": {EDGE: 5, LIGHT_BLADE: 3}}
	var account: Dictionary = {"silver": 39}
	assert_eq(_tree.reset_cost(TalentTree.talents_of(character)), 40)
	assert_eq(_tree.reset(character, account), TalentTree.DENY_SILVER)
	assert_eq(account["silver"], 39, "碎銀不夠時不改")
	assert_eq(character["talents"], {EDGE: 5, LIGHT_BLADE: 3})
	account["silver"] = 100
	assert_eq(_tree.reset(character, account), TalentTree.OK)
	assert_eq(account["silver"], 60)
	assert_eq(character["talents"], {})
	assert_eq(_tree.reset(character, account), TalentTree.DENY_EMPTY, "沒有點數時不能重置")
	assert_eq(_tree.reset_cost(_full_allocation()), 250, "50 點 = 250 碎銀")


## 金框要在那條分支投入 30 點才開（第 7 列）。
func test_core_needs_thirty_points() -> void:
	var allocation: Dictionary = _weapon_to(29)
	assert_eq(_tree.total(allocation), 29)
	assert_eq(_tree.can_raise(allocation, "tal_sw_break_formation", 50), TalentTree.DENY_ROW)
	allocation = _weapon_to(30)
	assert_eq(_tree.can_raise(allocation, "tal_sw_break_formation", 50), TalentTree.OK)


## 依加點規則一點一點點武器分支（不點限武器的節點），點到 points 點為止。
func _weapon_to(points: int) -> Dictionary:
	var order: PackedStringArray = [
		EDGE,
		BASH_STUDY,
		SWORD_WAVE,
		FLAME_BURST,
		"tal_sw_wave_split",
		BONE_SHAKER,
		WIDE_ARC,
		"tal_sw_burst_study",
		"tal_sw_thousand_edges",
		"tal_sw_ember_spread",
		"tal_sw_battle_tempo",
		"tal_sw_steel_resonance",
	]
	var allocation: Dictionary = {}
	for node_id: String in order:
		while _tree.total(allocation) < points and _tree.raise(allocation, node_id, 50) == "":
			pass
	return allocation


## 合法的 50 點：武器 30 點（含金框 31）+ 狂怒 19 點。
func _full_allocation() -> Dictionary:
	var allocation: Dictionary = _weapon_to(30)
	assert_eq(_tree.raise(allocation, "tal_sw_break_formation", 50), TalentTree.OK)
	var fury: PackedStringArray = [
		HAWK_EYE, "tal_sw_swift_cut", "tal_sw_rend", "tal_sw_heavy_edge", "tal_sw_cleave"
	]
	for node_id: String in fury:
		while _tree.total(allocation) < 50 and _tree.raise(allocation, node_id, 50) == "":
			pass
	return allocation
