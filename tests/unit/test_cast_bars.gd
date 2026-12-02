extends GutTest
## 施法條（SX-21）：每一格的詠唱進度、只列正在詠唱的技能且照技能欄順序、條的排列、職業資料的開關。

const SEED: int = 91
const DELTA: float = 1.0 / 60.0
const GRUNT: String = "mob_test_grunt"
const VIEW: Rect2 = Rect2(-24.0, -14.0, 48.0, 28.0)


func _mage_battle() -> Battle:
	var map: ArenaMap = ArenaMap.from_layout(GameData.get_map("map_test_arena").get("layout", {}))
	var battle: Battle = Battle.new(
		map,
		GameData.get_class_data("mage"),
		GameData.map_monsters("map_test_arena"),
		GameData.balance,
		Rng.new(SEED),
		GameData.skills
	)
	battle.spawner.enabled = false
	battle.player_damage_enabled = false
	return battle


func _learn(battle: Battle, skill_id: String) -> void:
	battle.learn_skill(GameData.get_skill(skill_id))


func test_progress_runs_from_zero_to_release() -> void:
	var battle: Battle = _mage_battle()
	_learn(battle, "mg_fire_bolt")
	battle.enemies.spawn(
		battle.enemies.type_index_of(GRUNT), battle.motor.position + Vector2(4.0, 0.0)
	)
	assert_eq(battle.skills.cast_progress(0), -1.0, "還沒詠唱")
	var seen: PackedFloat32Array = []
	for k: int in 120:
		battle.step(DELTA, ViewFrame.from_rect(VIEW))
		var progress: float = battle.skills.cast_progress(0)
		if progress >= 0.0:
			seen.append(progress)
		elif not seen.is_empty():
			break
	assert_gt(seen.size(), 10, "詠唱了好幾步（%d）" % seen.size())
	assert_lt(seen[0], 0.1, "從接近 0 開始")
	assert_gt(seen[seen.size() - 1], 0.9, "放出前接近 1")
	for k: int in range(1, seen.size()):
		assert_true(seen[k] >= seen[k - 1], "進度只增不減")
	assert_eq(battle.skills.cast_progress(0), -1.0, "放出後不再詠唱")
	assert_eq(battle.skills.skills[0].cast_count, 1, "放出一次")
	assert_eq(battle.skills.cast_progress(4), -1.0, "超出格數")


func test_instant_skills_never_show() -> void:
	var battle: Battle = _mage_battle()
	_learn(battle, "mg_einherjar_bolts")
	assert_eq(float(GameData.get_skill("mg_einherjar_bolts")["base_cast"]), 0.0, "這招沒有詠唱")
	battle.enemies.spawn(
		battle.enemies.type_index_of(GRUNT), battle.motor.position + Vector2(4.0, 0.0)
	)
	for k: int in 180:
		battle.step(DELTA, ViewFrame.from_rect(VIEW))
		assert_eq(battle.skills.cast_progress(0), -1.0, "詠唱時間為 0 不顯示")
	assert_gt(battle.skills.skills[0].cast_count, 0, "有放出來")


func test_rows_follow_skill_bar_order() -> void:
	var battle: Battle = _mage_battle()
	for skill_id: String in ["mg_fire_bolt", "mg_einherjar_bolts", "mg_frost_bolt", "mg_blizzard"]:
		_learn(battle, skill_id)
	var skills: Array[SkillInstance] = battle.skills.skills
	assert_eq(skills.size(), 4)
	# 第 1、3、4 格在詠唱（第 2 格是瞬發），進度直接寫進技能狀態。
	for slot: int in [3, 0, 2]:
		skills[slot].casting = true
		skills[slot].cast_total = 1.0
		skills[slot].cast_remaining = 1.0 - 0.2 * slot
	var rows: Array[Array] = CastBarHud.casting_rows(battle.skills)
	assert_eq(rows.size(), 3, "三條")
	assert_eq(
		[rows[0][0], rows[1][0], rows[2][0]],
		["mg_fire_bolt", "mg_frost_bolt", "mg_blizzard"],
		"照技能欄順序，跳過沒在詠唱的"
	)
	assert_almost_eq(float(rows[1][1]), 0.4, 0.0001, "第 3 格的進度")
	skills[0].casting = false
	assert_eq(CastBarHud.casting_rows(battle.skills).size(), 2, "放出後那條消失")


func test_row_rects_stack_upward_from_the_head() -> void:
	var head: Vector2 = Vector2(960.0, 500.0)
	var rects: Array[Rect2] = CastBarHud.row_rects(head, 3)
	assert_eq(rects.size(), 3)
	var bottom: float = head.y + CastBarHud.OFFSET.y
	assert_almost_eq(rects[2].end.y, bottom, 0.001, "最下面那條貼著頭頂")
	for k: int in 3:
		assert_almost_eq(rects[k].get_center().x, head.x, 0.001, "置中在頭上")
		assert_eq(rects[k].size, CastBarHud.BAR_SIZE)
	for k: int in 2:
		assert_almost_eq(
			rects[k + 1].position.y - rects[k].end.y, CastBarHud.ROW_GAP, 0.001, "上下間隔"
		)
	assert_true(CastBarHud.row_rects(head, 0).is_empty(), "沒有在詠唱就沒有條")


func test_class_switch() -> void:
	assert_true(bool(GameData.get_class_data("mage").get("cast_bars", false)), "魔法師開著")
	assert_false(bool(GameData.get_class_data("swordsman").get("cast_bars", true)), "劍士關著")
