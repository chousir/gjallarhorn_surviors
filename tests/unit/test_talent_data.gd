extends GutTest
## data/talents.json 的資料檢查（WP5.7；S1.3-02～09、SX-03、SX-05；07-talents.md 第 3.4 節的可行性檢查）：
## 欄位與型別、位置不重複、前置在同一欄的上方且中間沒有別的節點、金框在第 7 列、綠框剛好是非基礎技能、
## 每條分支的列容量夠開下一列、總點數約 50、效果引用的技能／數值／被動／詞條都存在、翻譯文字齊全。
## 兩個職業都檢查（魔法師：WP5.8，07-talents.md 第 7 節）。

const SWORDSMAN: String = "swordsman"
const MAGE: String = "mage"
const CLASSES: PackedStringArray = [SWORDSMAN, MAGE]
## 職業 → 節點數、各分支總點數（07-talents.md 3.4、7.4）。
const NODE_COUNTS: Dictionary = {SWORDSMAN: 53, MAGE: 53}
const BRANCH_TOTALS: Dictionary = {SWORDSMAN: [50, 49, 49], MAGE: [48, 49, 49]}
const PREFIXES: Dictionary = {SWORDSMAN: "tal_sw_", MAGE: "tal_mg_"}
const FRAMES: PackedStringArray = ["normal", "skill", "core"]
const WEAPONS: PackedStringArray = [
	"", "one_hand_sword", "two_hand_sword", "spear", "shield", "staff", "rune_book"
]
const TYPES: PackedStringArray = ["stat", "skill", "passive", "skill_affix", "on_hit", "keystone"]
const KEYSTONES: PackedStringArray = [
	"break_formation",
	"blood_rage",
	"blade_dance",
	"citadel",
	"wildfire",
	"shatter",
	"overload",
	"arcane_torrent"
]
const KINDS: PackedStringArray = ["flat", "add_pct"]
const CONDITIONS: PackedStringArray = ["low_hp", "buff:sw_endure"]

var _trees: Dictionary = {}


func before_all() -> void:
	for class_id: String in CLASSES:
		_trees[class_id] = TalentTree.from_game_data(class_id)


func test_node_fields() -> void:
	for class_id: String in CLASSES:
		_check_node_fields(class_id, _trees[class_id])


func _check_node_fields(class_id: String, _tree: TalentTree) -> void:
	assert_eq(_tree.nodes.size(), int(NODE_COUNTS[class_id]), "%s 的節點數" % class_id)
	var positions: Dictionary = {}
	for node_id: String in _tree.nodes:
		var node: Dictionary = _tree.nodes[node_id]
		assert_true(node_id.begins_with(str(PREFIXES[class_id])), "ID 前綴：%s" % node_id)
		assert_eq(str(node["class"]), class_id, node_id)
		assert_true(_tree.branches.has(str(node["branch"])), "分支：%s" % node_id)
		var row: int = int(node["row"])
		var col: int = int(node["col"])
		assert_between(row, 1, 7, "列：%s" % node_id)
		assert_between(col, 1, 4, "欄：%s" % node_id)
		assert_between(int(node["max"]), 1, 5, "S1.3-03 上限 1～5：%s" % node_id)
		assert_true(FRAMES.has(str(node["frame"])), "框：%s" % node_id)
		assert_true(WEAPONS.has(str(node["weapon"])), "武器限制：%s" % node_id)
		var key: String = "%s/%d/%d" % [node["branch"], row, col]
		assert_false(positions.has(key), "位置重複：%s" % node_id)
		positions[key] = node_id
		assert_false((node["effects"] as Array).is_empty(), "要有效果：%s" % node_id)
		if str(node["frame"]) == TalentTree.FRAME_CORE:
			assert_eq(row, 7, "S1.3-07 金框在第 7 列：%s" % node_id)
			assert_eq(int(node["max"]), 1)
		if str(node["frame"]) == TalentTree.FRAME_SKILL:
			assert_eq(int(node["max"]), 1, "綠框只有 1 級：%s" % node_id)


## 前置：箭頭只往下、同一欄、中間沒有別的節點（介面畫直線）。
func test_prerequisites_point_down() -> void:
	for class_id: String in CLASSES:
		_check_prerequisites(_trees[class_id])


func _check_prerequisites(_tree: TalentTree) -> void:
	for node_id: String in _tree.nodes:
		var node: Dictionary = _tree.nodes[node_id]
		var requires: String = str(node["requires"])
		if requires.is_empty():
			continue
		assert_true(_tree.nodes.has(requires), "前置存在：%s" % node_id)
		var before: Dictionary = _tree.nodes[requires]
		assert_eq(str(before["branch"]), str(node["branch"]), "同一條分支：%s" % node_id)
		assert_eq(int(before["col"]), int(node["col"]), "同一欄：%s" % node_id)
		assert_lt(int(before["row"]), int(node["row"]), "前置在上方：%s" % node_id)
		for row: int in range(int(before["row"]) + 1, int(node["row"])):
			assert_eq(
				_tree.node_at(str(node["branch"]), row, int(node["col"])),
				"",
				"箭頭經過的格子是空的：%s" % node_id
			)


## 3.4 節：每條分支第 1～j 列的上限總和 ≥ 5j（第 j + 1 列才開得了），總點數約 50。
func test_branch_capacity() -> void:
	for class_id: String in CLASSES:
		_check_capacity(class_id, _trees[class_id])


func _check_capacity(class_id: String, _tree: TalentTree) -> void:
	assert_eq(_tree.branches.size(), 3, "%s 三條分支" % class_id)
	var totals: Array = []
	for branch: String in _tree.branches:
		var per_row: Array[int] = [0, 0, 0, 0, 0, 0, 0, 0]
		for node_id: String in _tree.branch_nodes(branch):
			per_row[int(_tree.nodes[node_id]["row"])] += int(_tree.nodes[node_id]["max"])
		var cumulative: int = 0
		for row: int in range(1, 7):
			cumulative += per_row[row]
			assert_gte(cumulative, 5 * row, "%s 第 1～%d 列" % [branch, row])
		totals.append(cumulative + per_row[7])
	assert_eq(totals, BRANCH_TOTALS[class_id], "%s 各分支的總點數" % class_id)


## 綠框剛好是那個職業的非基礎技能（= 原本 classes.json 的 pre_talent_unlocked_skills），每條分支第 1 列都有一個。
func test_green_frames_match_skills() -> void:
	for class_id: String in CLASSES:
		_check_green_frames(class_id, _trees[class_id])


func _check_green_frames(class_id: String, _tree: TalentTree) -> void:
	var unlocks: PackedStringArray = []
	var first_row: Dictionary = {}
	for node_id: String in _tree.nodes:
		var node: Dictionary = _tree.nodes[node_id]
		for effect: Dictionary in node["effects"]:
			if str(effect["type"]) == TalentLoadout.TYPE_SKILL:
				assert_eq(str(node["frame"]), TalentTree.FRAME_SKILL, "學技能的是綠框：%s" % node_id)
				var skill: Dictionary = GameData.get_skill(str(effect["skill"]))
				assert_eq(str(skill.get("class", "")), class_id)
				assert_false(bool(skill.get("is_basic_skill", true)), "基礎技能不用綠框（SX-03）")
				unlocks.append(str(effect["skill"]))
				if int(node["row"]) == 1:
					first_row[str(node["branch"])] = true
	var expected: Array = GameData.get_class_data(class_id)["pre_talent_unlocked_skills"]
	assert_eq(unlocks.size(), expected.size())
	for skill_id: Variant in expected:
		assert_true(unlocks.has(str(skill_id)), "綠框缺：%s" % skill_id)
	assert_eq(first_row.size(), 3, "每條分支第 1 列都有綠框")


func test_effects_reference_existing_data() -> void:
	for class_id: String in CLASSES:
		_check_effects(_trees[class_id])


func _check_effects(_tree: TalentTree) -> void:
	var stat_ids: Array = (
		(load("res://core/stats/stat_ids.gd") as GDScript).get_script_constant_map().values()
	)
	for node_id: String in _tree.nodes:
		for effect: Dictionary in _tree.nodes[node_id]["effects"]:
			var type: String = str(effect["type"])
			assert_true(TYPES.has(type), "效果種類：%s" % node_id)
			match type:
				"stat":
					var stat: String = str(effect["stat"])
					var known: bool = (
						stat_ids.has(StringName(stat))
						or stat.begins_with(StatIds.SKILL_DAMAGE_PREFIX)
						or StatIds.TARGET_STATUSES.has(
							stat.trim_prefix(StatIds.DAMAGE_VS_STATUS_PREFIX)
						)
					)
					assert_true(known, "數值 ID：%s %s" % [node_id, stat])
					if stat.begins_with(StatIds.SKILL_DAMAGE_PREFIX):
						var skill_id: String = stat.substr(StatIds.SKILL_DAMAGE_PREFIX.length())
						assert_true(GameData.skills.has(skill_id), "技能：%s" % stat)
					assert_true(KINDS.has(str(effect.get("kind", "flat"))))
					var condition: String = str(effect.get("condition", ""))
					assert_true(condition.is_empty() or CONDITIONS.has(condition), node_id)
					assert_gt(float(effect["per_level"]), 0.0)
				"skill_affix":
					assert_true(GameData.skills.has(str(effect["skill"])), node_id)
					assert_true(GameData.affixes.has(str(effect["affix"])), node_id)
				"on_hit":
					assert_true(GameData.skills.has(str(effect["skill"])), node_id)
					assert_ne(float(effect["per_level"]), 0.0, node_id)
				"passive":
					assert_true(GameData.passives.has(str(effect["passive"])), node_id)
					assert_eq(
						int(_tree.nodes[node_id]["max"]),
						int(GameData.passives[str(effect["passive"])]["max_level"]),
						"被動的等級 = 節點的上限"
					)
				"keystone":
					assert_true(KEYSTONES.has(str(effect["keystone"])), node_id)


func test_strings_exist() -> void:
	for class_id: String in CLASSES:
		_check_strings(_trees[class_id])


func _check_strings(_tree: TalentTree) -> void:
	for node_id: String in _tree.nodes:
		var weapon: String = str(_tree.nodes[node_id]["weapon"])
		if not weapon.is_empty():
			var weapon_key: String = "UI_TALENT_WEAPON_" + weapon.to_upper()
			assert_ne(tr(weapon_key), weapon_key, "翻譯：%s" % weapon_key)
		for suffix: String in ["_NAME", "_DESC"]:
			var key: String = node_id.to_upper() + suffix
			assert_ne(tr(key), key, "翻譯：%s" % key)
	for branch: String in _tree.branches:
		for suffix: String in ["_NAME", "_DESC"]:
			var key: String = "TALENT_BRANCH_%s%s" % [branch.to_upper(), suffix]
			assert_ne(tr(key), key, "翻譯：%s" % key)
