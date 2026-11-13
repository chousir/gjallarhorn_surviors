extends GutTest
## 整合測試（WP3.2）：開啟戰利品（碎銀、磁鐵、寶箱）與三選一，KiteBot 操作、每次選第一張卡。
## 量「第一個寶箱買得起的時間」（碎銀第一次 ≥ 30）：規劃書的起點是預設難度約 0:50～1:10
## （phase-03a-review-fixes.md 第 1.1 節）。KiteBot 不會特地走向寶箱，所以只量買得起的時間；
## 開箱流程本身由 test_chest_flow 與情境 chest_ui 驗證。
## 門檻放寬為 FIRST_CHEST_RANGE（bot 的走位與撿碎銀的效率和玩家不同），數字寫進報告，WP3.7 再校正。

const SEEDS: Array[int] = [20261112, 1]
const DELTA: float = 1.0 / 60.0
const TIME_LIMIT: float = 120.0
const VIEW_HALF: Vector2 = Vector2(24.0, 14.0)
const FIRST_CHEST_RANGE: Vector2 = Vector2(40.0, 90.0)


func _run(class_id: String, seed_value: int) -> Dictionary:
	var map: ArenaMap = ArenaMap.from_layout(GameData.get_map("map_test_arena").get("layout", {}))
	var battle: Battle = Battle.new(
		map,
		GameData.get_class_data(class_id),
		GameData.monsters,
		GameData.balance,
		Rng.new(seed_value),
		GameData.skills
	)
	battle.affix_table = GameData.affixes
	battle.set_item_table(GameData.run_items)
	battle.draft_enabled = true
	battle.loot_enabled = true
	var bot: KiteBot = KiteBot.new()
	var affordable_at: float = -1.0
	var first_price: float = float(battle.chests.price())
	while battle.run.elapsed < TIME_LIMIT and not battle.is_over():
		if battle.awaiting_draft():
			battle.current_draft()
			battle.choose_card(0)
			continue
		battle.move_player(bot.decide(battle, DELTA), DELTA)
		var view: Rect2 = Rect2(battle.motor.position - VIEW_HALF, VIEW_HALF * 2.0)
		battle.step(DELTA, view)
		if (
			affordable_at < 0.0
			and battle.silver + battle.chests.opened * first_price >= first_price
		):
			affordable_at = battle.run.elapsed
	return {
		"affordable_at": affordable_at,
		"kills": battle.run.kills,
		"silver_earned": battle.silver_earned,
		"opened": battle.chests.opened,
		"items": battle.inventory.order,
		"magnets": battle.magnets_collected,
		"alive": not battle.is_over(),
		"level": battle.run.level,
	}


func test_first_chest_affordable_time() -> void:
	for class_id: String in ["swordsman", "mage"]:
		for seed_value: int in SEEDS:
			var result: Dictionary = _run(class_id, seed_value)
			var line: String = (
				"%s（種子 %d）：第一個寶箱買得起 %.1f 秒；" + "120 秒內擊殺 %d、碎銀收入 %.0f、開箱 %d、道具 %s、磁鐵 %d、Lv.%d"
			)
			var values: Array = [
				class_id,
				seed_value,
				result["affordable_at"],
				result["kills"],
				result["silver_earned"],
				result["opened"],
				result["items"],
				result["magnets"],
				result["level"],
			]
			gut.p(line % values)
			assert_between(
				float(result["affordable_at"]),
				FIRST_CHEST_RANGE.x,
				FIRST_CHEST_RANGE.y,
				"%s 種子 %d 第一個寶箱買得起的時間" % [class_id, seed_value]
			)
			assert_true(result["alive"], "%s 種子 %d 活過 120 秒" % [class_id, seed_value])
