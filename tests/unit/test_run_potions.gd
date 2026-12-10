extends "res://tests/fixtures/baseline_test.gd"
## 限時藥水（SX-31，RunPotions）：依階級的掉落機率、災主戰的菁英不掉、機率 0 不用亂數、拾取生效、
## 計時與到期、同種再撿重新計時不疊加、diminish 走 by_source.potion、磁鐵、增益列。
## 用明確的設定；最後一項讀現行資料。

const EPSILON: float = 1e-6
const DELTA: float = 0.1
const CONFIG: Dictionary = {
	"chance": {"elite": 1.0, "miniboss": 0.5, "boss": 0.0},
	"capacity": 4,
	"magnet_radius": 2.5,
	"collect_radius": 1.0,
	"attract_speed": 6.0,
	"attract_acceleration": 30.0,
}
const POTIONS: Dictionary = {
	"pot_a": {"id": "pot_a", "stat": "discovery", "value": 0.5, "duration": 2.0, "diminish": false},
	"pot_b": {"id": "pot_b", "stat": "xp_gain", "value": 0.5, "duration": 2.0, "diminish": true},
}
const OPEN_MAP: Dictionary = {
	"bounds": {"min": [-40.0, -40.0], "max": [40.0, 40.0]},
	"cell_size": 1.0,
	"spawn": [0.0, 0.0],
	"obstacles": [],
}


func _potions(seed_value: int = 3) -> RunPotions:
	var potions: RunPotions = RunPotions.new(CONFIG, Rng.new(seed_value))
	potions.setup(POTIONS)
	return potions


func test_drop_by_rank() -> void:
	var potions: RunPotions = _potions()
	assert_eq(potions.on_kill(Vector2.ZERO, EnemyManager.RANK_NORMAL, false), "", "一般怪不掉")
	assert_eq(potions.on_kill(Vector2.ZERO, EnemyManager.RANK_BOSS, false), "", "機率 0 不掉")
	var dropped: String = potions.on_kill(Vector2.ZERO, EnemyManager.RANK_ELITE, false)
	assert_true(POTIONS.has(dropped), "菁英 100%% 掉一瓶（%s）" % dropped)
	assert_eq(potions.on_kill(Vector2.ZERO, EnemyManager.RANK_ELITE, true), "", "災主戰期間的菁英不掉")
	assert_eq(potions.total_dropped, 1, "只掉了一瓶")
	var hits: int = 0
	var kinds: Dictionary = {}
	for n: int in 2000:
		var id: String = potions.on_kill(Vector2.ZERO, EnemyManager.RANK_MINIBOSS, false)
		if not id.is_empty():
			hits += 1
			kinds[id] = int(kinds.get(id, 0)) + 1
	assert_between(hits, 900, 1100, "頭目 50%%（%d／2000）" % hits)
	assert_eq(kinds.size(), 2, "兩種都會掉")
	for id: String in kinds:
		assert_between(int(kinds[id]), hits * 4 / 10, hits * 6 / 10, "%s 約一半" % id)


## 機率 0、沒有藥水表、一般怪：都不用到亂數（開關藥水不改變其他序列）。
func test_zero_chance_uses_no_rng() -> void:
	var rng: Rng = Rng.new(8)
	var potions: RunPotions = RunPotions.new(CONFIG, rng)
	var before: int = rng.state
	potions.on_kill(Vector2.ZERO, EnemyManager.RANK_ELITE, false)
	assert_eq(rng.state, before, "沒有藥水表時不擲")
	potions.setup(POTIONS)
	potions.on_kill(Vector2.ZERO, EnemyManager.RANK_NORMAL, false)
	potions.on_kill(Vector2.ZERO, EnemyManager.RANK_BOSS, false)
	potions.on_kill(Vector2.ZERO, EnemyManager.RANK_ELITE, true)
	assert_eq(rng.state, before, "一般怪、機率 0、災主戰的菁英都不擲")


func test_pickup_timer_and_refresh() -> void:
	var potions: RunPotions = _potions()
	var block: StatBlock = StatBlock.new()
	potions.pickups[0].drop(Vector2(0.5, 0.0), 1.0)
	assert_true(potions.step(DELTA, Vector2.ZERO, block, null), "撿到 → 修正改變")
	assert_true(potions.is_active("pot_a"), "生效")
	assert_almost_eq(block.value_of(&"discovery"), 0.5, EPSILON, "發現率 +50%")
	assert_almost_eq(potions.remaining["pot_a"], 2.0, EPSILON, "從 2 秒開始倒數")
	assert_false(potions.step(1.0, Vector2.ZERO, block, null), "沒撿到也沒到期 → 沒改變")
	assert_almost_eq(potions.remaining["pot_a"], 1.0, EPSILON, "剩 1 秒")
	potions.pickups[0].drop(Vector2(0.5, 0.0), 1.0)
	potions.step(DELTA, Vector2.ZERO, block, null)
	assert_almost_eq(potions.remaining["pot_a"], 2.0, EPSILON, "再撿一瓶重新計時")
	assert_almost_eq(block.value_of(&"discovery"), 0.5, EPSILON, "不疊加")
	assert_eq(potions.total_collected, 2, "撿了兩瓶")
	assert_true(potions.step(2.0, Vector2.ZERO, block, null), "到期 → 修正改變")
	assert_false(potions.is_active("pot_a"), "到期")
	assert_almost_eq(block.value_of(&"discovery"), 0.0, EPSILON, "修正移除")


## diminish：數值先過 curves.by_source.potion（這裡定義 xp_gain 的 soft_cap 門檻 0.2、上限 0.4）。
func test_diminish_uses_potion_curve() -> void:
	var scales: ScaleCurves = (
		ScaleCurves
		. from_curves(
			{
				"by_source":
				{"potion": {"xp_gain": {"type": "soft_cap", "threshold": 0.2, "cap": 0.4}}},
			}
		)
	)
	var potions: RunPotions = _potions()
	var block: StatBlock = StatBlock.new()
	potions.apply(POTIONS["pot_b"], block, scales)
	var expected: float = Curves.soft_cap(0.5, 0.2, 0.4)
	assert_almost_eq(block.value_of(&"xp_gain"), expected, EPSILON, "過曲線（%.4f）" % expected)
	potions.apply(POTIONS["pot_a"], block, scales)
	assert_almost_eq(block.value_of(&"discovery"), 0.5, EPSILON, "diminish 關的不過曲線")


func test_magnet_attracts_potions() -> void:
	var potions: RunPotions = _potions()
	potions.pickups[1].drop(Vector2(20.0, 0.0), 1.0)
	potions.attract_all()
	assert_gt(potions.pickups[1].speeds[0], 0.0, "磁鐵：開始飛向玩家")


## 現行資料：掉率、增益列、地上的藥水接到 Battle（loot_enabled 時由菁英掉落、磁鐵吸、撿到生效）。
func test_live_battle_wiring() -> void:
	use_live_data()
	var drop_config: Dictionary = GameData.get_balance_section("potion_drops")
	assert_almost_eq(float(drop_config["chance"]["elite"]), 0.1, EPSILON, "菁英 10%")
	assert_almost_eq(float(drop_config["chance"]["miniboss"]), 0.5, EPSILON, "頭目 50%")
	assert_almost_eq(float(drop_config["chance"]["boss"]), 0.0, EPSILON, "災主不掉（M-32）")
	var battle: Battle = Battle.new(
		ArenaMap.from_layout(OPEN_MAP),
		GameData.get_class_data("mage"),
		GameData.map_monsters("map_ashen_marches"),
		GameData.balance,
		Rng.new(4),
		GameData.skills
	)
	battle.spawner.enabled = false
	battle.potions.setup(GameData.potions)
	battle.loot_enabled = true
	assert_eq(battle.potions.table.size(), 3, "三種藥水")
	var boss: int = battle.enemies.type_index_of("mini_pyre_ravager")
	for n: int in 6:
		var index: int = battle.enemies.spawn(boss, Vector2(1.5, 0.0))
		battle.hits.strike(battle.enemies, index, 1.0e9, "mg_basic")
		battle._resolve_hits()
		battle.hits.clear()
	assert_gt(battle.potions.total_dropped, 0, "頭目掉了藥水（%d）" % battle.potions.total_dropped)
	var discovery: float = battle.stats.bonus(StatIds.DISCOVERY)
	battle.potions.apply(GameData.potions["pot_discovery"], battle.stats.block, battle.stats.scales)
	assert_almost_eq(battle.stats.bonus(StatIds.DISCOVERY) - discovery, 0.5, EPSILON, "發現率 +50%")
	var names: PackedStringArray = []
	for entry: Dictionary in BuffBarHud.entries(battle):
		names.append(str(entry[BuffBarHud.KEY_NAME]))
	assert_has(Array(names), "洞察藥水", "增益列有藥水（%s）" % "、".join(names))
