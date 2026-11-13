extends GutTest
## 寶箱流程（WP3.2，S1.6-01～02、SV-09～10、SV-14）：價格、寶箱位置、卡池過濾、開箱扣款與暫停、
## 升級與寶箱同時待處理、磁鐵、碎銀掉落。

const SEED: int = 23
const VIEW: Rect2 = Rect2(-10.0, -10.0, 20.0, 20.0)
const SAMPLES: int = 400


func _battle(class_id: String = "swordsman") -> Battle:
	var map: ArenaMap = ArenaMap.from_layout(GameData.get_map("map_test_arena").get("layout", {}))
	var battle: Battle = Battle.new(
		map,
		GameData.get_class_data(class_id),
		GameData.monsters,
		GameData.balance,
		Rng.new(SEED),
		GameData.skills
	)
	battle.affix_table = GameData.affixes
	battle.set_item_table(GameData.run_items)
	battle.spawner.enabled = false
	battle.loot_enabled = true
	battle.player_damage_enabled = false
	# 寶箱由測試自己放。
	battle.chests.timer = 1e9
	return battle


## 把寶箱放在玩家旁邊，走一步碰到它。
func _touch_chest(battle: Battle) -> void:
	battle.chests.place(battle.motor.position + Vector2(0.5, 0.0))
	battle.step(0.05, VIEW)


# ---- 價格（第 14 節、SV-09） ----


func test_price_sequence() -> void:
	var chests: ChestField = ChestField.new({}, GameData.get_balance_section("chest_price"))
	var prices: Array[int] = []
	for k: int in 4:
		prices.append(chests.price())
		chests.place(Vector2.ZERO)
		chests.take()
	assert_eq(prices, [30, 57, 86, 117], "30 → 57 → 86 → 117")


# ---- 寶箱位置 ----


func test_chest_position_rules() -> void:
	var battle: Battle = _battle()
	var config: Dictionary = GameData.get_balance_section("chests")
	var rng: Rng = Rng.new(5)
	var found: int = 0
	# 先走幾步讓流場以玩家為目標建好，「走得到」的檢查才有作用（沒有目標時一律算走得到）。
	for k: int in 30:
		battle.step(0.05, VIEW)
	assert_true(battle.enemies.flow.target_point().is_finite(), "流場已經有目標")
	var player: Vector2 = battle.motor.position
	for k: int in 100:
		var point: Vector2 = battle.chests.pick_position(player, battle.map, battle.spawner, rng)
		if not point.is_finite():
			continue
		found += 1
		var distance: float = point.distance_to(player)
		assert_between(
			distance,
			float(config["min_distance"]) - 1e-3,
			float(config["max_distance"]) + 1e-3,
			"距離在範圍內"
		)
		assert_false(battle.map.overlaps_circle(point, battle.chests.radius), "不與障礙物重疊")
		assert_true(battle.map.bounds.has_point(point), "在地圖範圍內")
		assert_true(battle.spawner.is_reachable(point), "流場走得到（%s）" % point)
	assert_gt(found, 90, "絕大多數都放得下（%d／100）" % found)


func test_chest_appears_after_first_delay() -> void:
	var battle: Battle = _battle()
	battle.chests.timer = float(GameData.get_balance_section("chests")["first_delay"])
	var steps: int = 0
	while not battle.chests.active and steps < 400:
		battle.step(0.05, VIEW)
		steps += 1
	assert_true(battle.chests.active, "first_delay 之後出現寶箱")
	assert_almost_eq(
		steps * 0.05, float(GameData.get_balance_section("chests")["first_delay"]), 0.11, "出現的時間"
	)


# ---- 卡池（S1.6-02、SV-10、射程祝福） ----


func test_range_blessing_never_offered_to_mage() -> void:
	for class_id: String in ["mage", "swordsman"]:
		var battle: Battle = _battle(class_id)
		var rng: Rng = Rng.new(7)
		var seen: int = 0
		for k: int in SAMPLES:
			for card: DraftCard in DraftPool.draw_items(battle.draft_context(), rng, 3):
				if card.item_id == "bls_range":
					seen += 1
		if class_id == "mage":
			assert_eq(seen, 0, "魔法師抽 %d 次都沒有射程祝福" % SAMPLES)
		else:
			assert_gt(seen, 0, "劍士抽得到射程祝福（%d 次）" % seen)


func test_draw_has_no_duplicates_and_valid_values() -> void:
	var battle: Battle = _battle()
	var rng: Rng = Rng.new(9)
	for k: int in SAMPLES:
		var cards: Array[DraftCard] = DraftPool.draw_items(battle.draft_context(), rng, 3)
		assert_eq(cards.size(), 3, "三張")
		var ids: PackedStringArray = []
		for card: DraftCard in cards:
			assert_false(ids.has(card.item_id), "同一組沒有重複的道具")
			ids.append(card.item_id)
			var data: Dictionary = GameData.run_items[card.item_id]
			assert_between(card.quality, 0, 4, "品質 0～4")
			assert_almost_eq(
				card.value,
				Formulas.quality_value(float(data["min"]), float(data["max"]), card.quality),
				1e-6,
				"數值依品質"
			)
			assert_false(card.upgrade, "還沒有道具，都是新的")
		if k > 20:
			break


func test_full_slots_offer_only_owned_items() -> void:
	var battle: Battle = _battle()
	var owned: PackedStringArray = ["elx_crit", "elx_damage", "bls_haste", "dish_luk", "bls_area"]
	for item_id: String in owned:
		battle.add_item(item_id, float(GameData.run_items[item_id]["min"]), 0)
	var rng: Rng = Rng.new(11)
	for k: int in SAMPLES:
		for card: DraftCard in DraftPool.draw_items(battle.draft_context(), rng, 3):
			assert_true(owned.has(card.item_id), "滿格只出已持有的：%s" % card.item_id)
			assert_true(card.upgrade, "標示為升級")
		if k > 50:
			break


func test_discovery_shifts_chest_quality() -> void:
	var battle: Battle = _battle()
	battle.add_item("elx_discovery", 0.2, 4)
	var context: DraftContext = battle.draft_context()
	assert_almost_eq(context.discovery, 0.2, 1e-6, "發現率進到卡池")
	context.discovery = 1.0
	var rng: Rng = Rng.new(13)
	for k: int in 100:
		for card: DraftCard in DraftPool.draw_items(context, rng, 3):
			assert_gt(card.quality, 0, "發現率 100% 時沒有普通品質")


# ---- 開箱 ----


func test_not_enough_silver_denies_without_charge() -> void:
	var battle: Battle = _battle()
	battle.silver = 29.0
	_touch_chest(battle)
	assert_true(battle.step_chest_denied, "碎銀不足提示")
	assert_almost_eq(battle.silver, 29.0, 1e-6, "沒有扣款")
	assert_true(battle.chests.active, "寶箱還在")
	assert_false(battle.awaiting_draft(), "沒有暫停")
	battle.step(0.05, VIEW)
	assert_false(battle.step_chest_denied, "待在寶箱上不會每一步都提示")


func test_standing_on_chest_opens_when_silver_arrives() -> void:
	var battle: Battle = _battle()
	battle.silver = 20.0
	_touch_chest(battle)
	assert_true(battle.step_chest_denied, "走進來時碎銀不足")
	battle.silver_pickups.drop(battle.motor.position, 10.0)
	battle.step(0.05, VIEW)
	assert_true(battle.awaiting_draft(), "站在寶箱上撿到碎銀，夠了就打開")
	assert_almost_eq(battle.silver, 0.0, 1e-6, "扣 30")
	assert_false(battle.step_chest_denied, "打開的那一步沒有不足提示")


func test_open_charges_pauses_and_applies() -> void:
	var battle: Battle = _battle()
	battle.silver = 40.0
	_touch_chest(battle)
	assert_almost_eq(battle.silver, 10.0, 1e-6, "扣 30")
	assert_false(battle.chests.active, "寶箱消失")
	assert_eq(battle.chests.opened, 1, "開啟數 1")
	assert_eq(battle.chests.price(), 57, "下一個 57")
	assert_true(battle.awaiting_draft(), "等待選卡")
	assert_eq(battle.draft_mode(), Battle.DRAFT_CHEST, "寶箱模式")
	assert_eq(battle.current_draft().size(), 3, "三張")
	var elapsed: float = battle.run.elapsed
	battle.step(0.5, VIEW)
	assert_eq(battle.run.elapsed, elapsed, "選卡期間戰鬥停止")
	var chosen: String = battle.current_draft()[1].item_id
	assert_true(battle.choose_card(1), "選第二張")
	assert_true(battle.inventory.has_item(chosen), "取得 %s" % chosen)
	assert_false(battle.awaiting_draft(), "選完繼續")
	battle.step(0.5, VIEW)
	assert_gt(battle.run.elapsed, elapsed, "計時繼續")


func test_zero_candidates_does_not_charge() -> void:
	var battle: Battle = _battle()
	var empty: Dictionary[String, Dictionary] = {}
	battle.set_item_table(empty)
	battle.silver = 100.0
	_touch_chest(battle)
	assert_almost_eq(battle.silver, 100.0, 1e-6, "沒有卡可抽時不扣款")
	assert_false(battle.awaiting_draft(), "不暫停")
	assert_true(battle.chests.active, "寶箱還在")


func test_level_up_and_chest_in_same_step() -> void:
	var battle: Battle = _battle()
	battle.draft_enabled = true
	battle.silver = 30.0
	battle.chests.place(battle.motor.position + Vector2(0.5, 0.0))
	battle.pickups.drop(battle.motor.position, battle.run.xp_to_next + 0.01)
	battle.step(0.05, VIEW)
	assert_eq(battle.pending_levels, 1, "升了一級")
	assert_false(battle.chest_cards.is_empty(), "也打開了寶箱")
	assert_eq(battle.draft_mode(), Battle.DRAFT_LEVEL, "先處理升級")
	var level_cards: Array[DraftCard] = battle.current_draft()
	assert_ne(level_cards[0].kind, DraftCard.Kind.ITEM, "第一組是升級卡")
	assert_true(battle.choose_card(0), "選升級卡")
	assert_true(battle.awaiting_draft(), "還有寶箱")
	assert_eq(battle.draft_mode(), Battle.DRAFT_CHEST, "接著是寶箱")
	assert_eq(battle.current_draft()[0].kind, DraftCard.Kind.ITEM, "第二組是道具卡")
	assert_true(battle.choose_card(2), "選寶箱卡")
	assert_false(battle.awaiting_draft(), "全部處理完")
	assert_eq(battle.inventory.count(), 1, "一件道具")


# ---- 碎銀與磁鐵 ----


func test_kill_drops_silver() -> void:
	var battle: Battle = _battle()
	battle.enemies.spawn(0, battle.motor.position + Vector2(1.5, 0.0))
	var steps: int = 0
	while battle.run.kills == 0 and steps < 400:
		battle.step(0.05, VIEW)
		steps += 1
	assert_eq(battle.run.kills, 1, "打死一隻")
	assert_eq(battle.silver_pickups.total_dropped, 1, "掉一顆碎銀（drop_chance 1.0）")
	for k: int in 40:
		battle.step(0.05, VIEW)
	assert_almost_eq(battle.silver, 1.0, 1e-6, "走過去撿到 1 碎銀")


func test_loot_disabled_drops_nothing() -> void:
	var battle: Battle = _battle()
	battle.loot_enabled = false
	battle.enemies.spawn(0, battle.motor.position + Vector2(1.5, 0.0))
	for k: int in 400:
		battle.step(0.05, VIEW)
		if battle.run.kills > 0:
			break
	assert_eq(battle.silver_pickups.total_dropped, 0, "關閉時不掉碎銀")
	assert_eq(battle.magnets.total_dropped, 0, "也不掉磁鐵")
	assert_false(battle.chests.active, "也沒有寶箱")


func test_attract_all_pulls_existing_only() -> void:
	var manager: PickupManager = PickupManager.new(GameData.get_balance_section("pickups"))
	manager.drop(Vector2(30.0, 0.0), 1.0)
	manager.drop(Vector2(-25.0, 10.0), 2.0)
	assert_eq(manager.attract_all(), 2, "兩顆被吸住")
	manager.drop(Vector2(0.0, 40.0), 4.0)
	var collected: float = 0.0
	for k: int in 200:
		manager.step(0.05, Vector2.ZERO)
		collected += manager.collected_xp
	assert_almost_eq(collected, 3.0, 1e-6, "先前的兩顆都飛回來")
	assert_eq(manager.count, 1, "磁鐵之後才掉的不受影響")


func test_magnet_pulls_shards_and_silver() -> void:
	var battle: Battle = _battle()
	battle.pickups.drop(Vector2(30.0, 0.0), 1.0)
	battle.silver_pickups.drop(Vector2(-30.0, 5.0), 3.0)
	battle.magnets.drop(battle.motor.position + Vector2(0.3, 0.0), 1.0)
	battle.step(0.05, VIEW)
	assert_true(battle.step_magnet, "撿到磁鐵")
	assert_eq(battle.magnets_collected, 1, "磁鐵數 1")
	var magnet_step: bool = false
	for k: int in 200:
		battle.step(0.05, VIEW)
		magnet_step = magnet_step or battle.step_magnet
	assert_false(magnet_step, "橫幅事件只有撿到的那一步")
	assert_eq(battle.pickups.count, 0, "魂晶全部飛回來")
	assert_almost_eq(battle.silver, 3.0, 1e-6, "碎銀全部飛回來")
	assert_almost_eq(battle.run.xp, 1.0, 1e-6, "經驗 1")
