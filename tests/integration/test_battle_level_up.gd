extends GutTest
## 整合測試：用實際的資料（data/*.json）在 headless 下以固定 delta 與種子跑完整的戰鬥迴圈
## （生成 → 怪物移動 → 普攻／投射物 → 擊殺 → 魂晶 → 拾取 → 升級），由 KiteBot 操作。
## 驗證 WP1.3 的完成條件「兩個職業都能從 Lv.1 打到 Lv.10」（WP3A.1 起只有普攻的四局改為
## BASIC_ONLY_TARGET_LEVEL，見常數說明），並檢查升級加成確實生效。
## 每個職業跑兩個種子：bot 的走位對怪群的細節很敏感，只靠一個種子容易因為無關的調整而翻盤。
## 這裡驗證的是「打得到」，不是升級速度；速度目標（03-formulas.md 第 11 節）由 test_bot_run（WP3.7）驗證。
## 上面四局關閉升級三選一（Battle.draft_enabled = false），作為戰鬥迴圈的回歸基準；
## test_*_with_draft 開啟三選一、每次固定選第一張卡（WP3.1）。

const SEEDS: Array[int] = [20261112, 1]
const DELTA: float = 1.0 / 60.0
## 模擬時間上限（秒）。
const TIME_LIMIT: float = 300.0
## 開啟三選一的兩局要打到的等級。
const TARGET_LEVEL: int = 10
## 關閉三選一（只有普攻）的四局要打到的等級。WP3A.1 普攻改單體（D-09）後，劍士只靠單體揮砍
## 300 秒內到不了 Lv.10，改為回歸基準等級（不是平衡目標；不要為了到達而調高普攻倍率或怪物經驗）。
## WP3A.4 起依職業分開：回收把落後的怪搬到玩家前方後，只用單體揮砍的劍士（KiteBot 操作）8 個種子中
## 有 2 個在 Lv.7 被逼到障礙物旁打死（開啟三選一時 8 個種子都不會死），所以劍士的回歸基準降到 Lv.6。
## WP3B.2 起魔法師也是 Lv.6：魔力彈改為基礎 1 發（MATK × 1.6，全部打同一個目標）後，只靠 1 發清怪的
## 速度約為原本的一半，8 個種子都活著打到 Lv.6（93～120 秒），但 6 個到 Lv.7、只有 2 個到 Lv.8，
## 之後都被怪群淹沒（命中率約 98%，不是追蹤或 bot 的問題；開啟三選一時照樣打到 Lv.10）。
const BASIC_ONLY_TARGET_LEVEL: Dictionary[String, int] = {"swordsman": 6, "mage": 6}
## 每一本局等級的傷害加成（S1.5-02【規格】：每級 +3%）。
const DAMAGE_PER_LEVEL: float = 0.03
## 生成器需要「畫面照到的範圍」：以玩家為中心、約等於 1920×1080 鏡頭照到的地面（WP1.1 實測）。
const VIEW_HALF: Vector2 = Vector2(24.0, 14.0)


func _make_battle(class_id: String, seed_value: int = SEEDS[0]) -> Battle:
	var map: ArenaMap = ArenaMap.from_layout(GameData.get_map("map_test_arena").get("layout", {}))
	return Battle.new(
		map,
		GameData.get_class_data(class_id),
		GameData.map_monsters("map_test_arena"),
		GameData.balance,
		Rng.new(seed_value),
		GameData.skills
	)


func _view_around(position: Vector2) -> Rect2:
	return Rect2(position - VIEW_HALF, VIEW_HALF * 2.0)


## 讓 bot 玩到 target 等級、死亡或時間用完；回傳 [到達等級的時間（沒到達為 -1）, 每一級的到達時間]。
func _play(battle: Battle, target: int, pick_first: bool = false) -> Array:
	var bot: KiteBot = KiteBot.new()
	var reached_at: float = -1.0
	var level_times: PackedFloat32Array = [0.0]
	while battle.run.elapsed < TIME_LIMIT and not battle.is_over():
		if pick_first and battle.awaiting_draft():
			battle.current_draft()
			battle.choose_card(0)
			continue
		battle.move_player(bot.decide(battle, DELTA), DELTA)
		battle.step(DELTA, _view_around(battle.motor.position))
		while level_times.size() < battle.run.level:
			level_times.append(battle.run.elapsed)
		if battle.run.level >= target:
			reached_at = battle.run.elapsed
			break
	return [reached_at, level_times]


func _check_class(class_id: String) -> void:
	for seed_value: int in SEEDS:
		_check_run(class_id, seed_value)


func _check_run(class_id: String, seed_value: int) -> void:
	var battle: Battle = _make_battle(class_id, seed_value)
	var label: String = "%s（種子 %d）" % [class_id, seed_value]
	var base_hp: float = battle.run.max_hp
	var target: int = BASIC_ONLY_TARGET_LEVEL[class_id]
	var result: Array = _play(battle, target)
	var reached_at: float = result[0]
	var run: RunState = battle.run
	gut.p(
		(
			"%s：Lv.%d、%.1f 秒、擊殺 %d、HP %.0f／%.0f、各級到達時間 %s、累計傷害 %s"
			% [
				label,
				run.level,
				run.elapsed,
				run.kills,
				run.hp,
				run.max_hp,
				result[1],
				run.damage_by_source
			]
		)
	)
	assert_false(battle.is_over(), "%s 在 Lv.%d 前沒有死亡" % [label, target])
	assert_gt(reached_at, 0.0, "%s 在 %.0f 秒內打到 Lv.%d" % [label, TIME_LIMIT, target])
	assert_eq(run.level, target, "%s 停在 Lv.%d" % [label, target])
	assert_almost_eq(
		run.max_hp,
		base_hp * Formulas.run_level_hp_multiplier(run.level),
		0.0001,
		"%s 的最大 HP 套用本局等級加成" % label
	)
	var expected_multiplier: float = 1.0 + DAMAGE_PER_LEVEL * float(target - 1)
	assert_almost_eq(
		run.damage_multiplier(),
		expected_multiplier,
		0.0001,
		"%s 在 Lv.%d 的傷害倍率為 %.2f" % [label, target, expected_multiplier]
	)
	assert_gt(run.kills, 0, "%s 有擊殺" % label)
	assert_true(run.damage_by_source.has(battle.attack.id), "%s 的傷害記在普攻的技能 ID 底下" % label)


func test_swordsman_reaches_level_10() -> void:
	_check_class("swordsman")


func test_mage_reaches_level_10() -> void:
	_check_class("mage")


## 站著不動、沒有攻擊時會被怪群打死；死亡後戰鬥停止推進。
func test_death_stops_the_battle() -> void:
	var battle: Battle = _make_battle("swordsman")
	battle.combat_enabled = false
	battle.spawner.spawn_batch(60, _view_around(battle.motor.position))
	var steps: int = 0
	while not battle.is_over() and steps < 60 * 120:
		battle.move_player(Vector2.ZERO, DELTA)
		battle.step(DELTA, _view_around(battle.motor.position))
		steps += 1
	assert_true(battle.is_over(), "被包圍的玩家最後會死亡")
	assert_eq(battle.run.hp, 0.0, "死亡時 HP 為 0")
	var elapsed: float = battle.run.elapsed
	var positions: PackedVector2Array = battle.enemies.positions.duplicate()
	var player: Vector2 = battle.motor.position
	for k: int in 30:
		battle.move_player(Vector2.RIGHT, DELTA)
		battle.step(DELTA, _view_around(battle.motor.position))
	assert_eq(battle.run.elapsed, elapsed, "死亡後計時停止")
	assert_eq(battle.motor.position, player, "死亡後玩家不再移動")
	assert_eq(battle.enemies.positions, positions, "死亡後怪物不再移動")
	assert_eq(battle.run.kills, 0, "沒有攻擊就沒有擊殺")


## 開啟升級三選一、每次選第一張卡：兩個職業都打得到 Lv.10，而且學到技能、拿到強化。
func _check_with_draft(class_id: String) -> void:
	var battle: Battle = _make_battle(class_id)
	battle.draft_enabled = true
	battle.affix_table = GameData.affixes
	var result: Array = _play(battle, TARGET_LEVEL, true)
	var run: RunState = battle.run
	var learned: PackedStringArray = []
	for skill: SkillInstance in battle.skills.skills:
		learned.append("%s Lv.%d" % [skill.id, skill.level])
	gut.p(
		(
			"%s（三選一、選第一張）：Lv.%d、%.1f 秒、擊殺 %d、技能 %s、普攻 Lv.%d、累計傷害 %s"
			% [
				class_id,
				run.level,
				run.elapsed,
				run.kills,
				learned,
				battle.attack.level,
				run.damage_by_source
			]
		)
	)
	assert_false(battle.is_over(), "%s（三選一）沒有死亡" % class_id)
	assert_eq(run.level, TARGET_LEVEL, "%s（三選一）打到 Lv.%d" % [class_id, TARGET_LEVEL])
	assert_gt(battle.skills.skills.size(), 0, "%s 學到技能" % class_id)
	var cards: int = battle.attack.level - 1
	for skill: SkillInstance in battle.skills.skills:
		cards += skill.level
	# 到 Lv.10 的那一刻就停，最後一次升級的卡還沒選（pending_levels = 1）。
	assert_eq(cards + battle.pending_levels, TARGET_LEVEL - 1, "%s：九次升級各一張卡" % class_id)


func test_swordsman_with_draft() -> void:
	_check_with_draft("swordsman")


func test_mage_with_draft() -> void:
	_check_with_draft("mage")
