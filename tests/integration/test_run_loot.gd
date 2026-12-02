extends "res://tests/fixtures/baseline_test.gd"
## 整合測試：開啟戰利品（碎銀、磁鐵、菁英與寶箱）與三選一，KiteBot 操作、
## 每次選第一張卡。量：
## - 第一個寶箱買得起的時間（碎銀第一次 ≥ 30）：規劃書的起點是預設難度 0:50～1:10
##   （phase-03a-review-fixes.md 第 1.1 節）。
## - 第一隻菁英出現、被打死（寶箱掉出來）、第一個寶箱被打開的時間（D-13）：菁英 0:35 出現，
##   第一個寶箱要在 FIRST_OPEN_LIMIT 之前打開。
## KiteBot 不會特地走向寶箱，所以這裡替它補一條規則：地上有寶箱而且買得起時，用點地移動（會繞障礙物）
## 走過去；其他時候照 KiteBot。門檻放寬（bot 的走位與撿碎銀的效率和玩家不同），數字寫進報告。

const SEEDS: Array[int] = [20261112, 1]
const DELTA: float = 1.0 / 60.0
const TIME_LIMIT: float = 120.0
const FIRST_CHEST_RANGE: Vector2 = Vector2(40.0, 90.0)
## 第一個寶箱最晚幾秒打開（規劃書：1:10 前）。
const FIRST_OPEN_LIMIT: float = 70.0


func _run(class_id: String, seed_value: int) -> Dictionary:
	var map: ArenaMap = ArenaMap.from_layout(GameData.get_map("map_test_arena").get("layout", {}))
	var battle: Battle = Battle.new(
		map,
		GameData.get_class_data(class_id),
		GameData.map_monsters("map_test_arena"),
		GameData.balance,
		Rng.new(seed_value),
		GameData.skills
	)
	battle.affix_table = GameData.affixes
	battle.set_item_table(GameData.run_items)
	battle.draft_enabled = true
	battle.loot_enabled = true
	var bot: KiteBot = KiteBot.new()
	var result: Dictionary = {
		"affordable_at": -1.0, "elite_at": -1.0, "drop_at": -1.0, "open_at": -1.0
	}
	var first_price: float = float(battle.chests.price())
	var view_half: Vector2 = ViewFrame.half_from(GameData.get_balance_section("camera"))
	while battle.run.elapsed < TIME_LIMIT and not battle.is_over():
		if battle.awaiting_draft():
			battle.current_draft()
			battle.choose_card(0)
			continue
		battle.move_player(_decide(battle, bot), DELTA)
		var view: Rect2 = ViewFrame.around(battle.motor.position, view_half).aabb()
		battle.step(DELTA, view)
		var now: float = battle.run.elapsed
		if float(result["affordable_at"]) < 0.0 and battle.silver_earned >= first_price:
			result["affordable_at"] = now
		if float(result["elite_at"]) < 0.0 and battle.spawner.elites_spawned > 0:
			result["elite_at"] = now
		if float(result["drop_at"]) < 0.0 and battle.chests.dropped_total > 0:
			result["drop_at"] = now
		if float(result["open_at"]) < 0.0 and battle.chests.opened > 0:
			result["open_at"] = now
	result["kills"] = battle.run.kills
	result["silver_earned"] = battle.silver_earned
	result["opened"] = battle.chests.opened
	result["elites"] = battle.spawner.elites_spawned
	result["dropped"] = battle.chests.dropped_total
	result["on_field"] = battle.chests.count()
	result["items"] = battle.inventory.order
	result["blessings"] = battle.blessings.order
	result["magnets"] = battle.magnets_collected
	result["alive"] = not battle.is_over()
	result["level"] = battle.run.level
	return result


## 買得起而且地上有寶箱時走向最近的一個（點地移動），否則照 KiteBot。
func _decide(battle: Battle, bot: KiteBot) -> Vector2:
	var chests: ChestField = battle.chests
	if chests.count() == 0 or battle.silver < float(chests.price()):
		battle.motor.clear_destination()
		return bot.decide(battle, DELTA)
	var nearest: Vector2 = chests.positions[0]
	for chest: Vector2 in chests.positions:
		if (
			chest.distance_squared_to(battle.motor.position)
			< nearest.distance_squared_to(battle.motor.position)
		):
			nearest = chest
	if not battle.motor.has_destination() or battle.motor.get_destination() != nearest:
		battle.motor.set_destination(nearest)
	return Vector2.ZERO


func test_first_elite_and_chest_times() -> void:
	var first_time: float = float(GameData.get_balance_section("elites")["first_time"])
	for class_id: String in ["swordsman", "mage"]:
		for seed_value: int in SEEDS:
			var result: Dictionary = _run(class_id, seed_value)
			var line: String = (
				"%s（種子 %d）：買得起 %.1f 秒、菁英出現 %.1f、寶箱掉落 %.1f、打開 %.1f 秒；"
				+ "120 秒內擊殺 %d、碎銀收入 %.0f、菁英 %d、掉寶箱 %d、開箱 %d、場上剩 %d、道具 %s、一般神祇 %s、磁鐵 %d、Lv.%d"
			)
			var values: Array = [
				class_id,
				seed_value,
				result["affordable_at"],
				result["elite_at"],
				result["drop_at"],
				result["open_at"],
				result["kills"],
				result["silver_earned"],
				result["elites"],
				result["dropped"],
				result["opened"],
				result["on_field"],
				result["items"],
				result["blessings"],
				result["magnets"],
				result["level"],
			]
			gut.p(line % values)
			var label: String = "%s 種子 %d " % [class_id, seed_value]
			assert_between(
				float(result["affordable_at"]),
				FIRST_CHEST_RANGE.x,
				FIRST_CHEST_RANGE.y,
				label + "第一個寶箱買得起的時間"
			)
			assert_almost_eq(float(result["elite_at"]), first_time, 1.0, label + "第一隻菁英出現的時間")
			assert_gt(float(result["drop_at"]), 0.0, label + "打死了第一隻菁英、寶箱掉出來")
			assert_between(
				float(result["open_at"]), first_time, FIRST_OPEN_LIMIT, label + "第一個寶箱打開的時間"
			)
			assert_true(result["alive"], label + "活過 120 秒")
