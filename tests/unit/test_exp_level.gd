extends "res://tests/fixtures/baseline_test.gd"
## 經驗等級差與結算經驗（03-formulas.md 第 21 節、第 3 節第 17～18 項）：錨點、魂晶帶打折後的結算經驗、
## 魂晶合併時分別相加、RunState 的累計與比例、經驗加成要不要乘到結算經驗、擊殺時依怪物等級打折、
## 結算畫面那一行。關掉 exp_level 時是舊行為（結算經驗 = 局內經驗）；最後兩項讀現行資料。

const EPSILON: float = 1e-6
const HALVING: Dictionary = {"type": "halving", "base": 0.5, "floor": 0.01, "enabled": true}
const GRACE: Dictionary = {
	"type": "grace_linear", "grace": 4.0, "step": 0.2, "floor": 0.1, "enabled": true
}
const OPEN_MAP: Dictionary = {
	"bounds": {"min": [-40.0, -40.0], "max": [40.0, 40.0]},
	"cell_size": 1.0,
	"spawn": [0.0, 0.0],
	"obstacles": [],
}


func _battle(map_id: String = "map_ashen_marches") -> Battle:
	var battle: Battle = Battle.new(
		ArenaMap.from_layout(OPEN_MAP),
		GameData.get_class_data("swordsman"),
		GameData.map_monsters(map_id),
		GameData.balance,
		Rng.new(6),
		GameData.skills
	)
	battle.spawner.enabled = false
	return battle


func _kill(battle: Battle, monster_id: String) -> void:
	var index: int = battle.enemies.spawn(battle.enemies.type_index_of(monster_id), Vector2.ZERO)
	battle.hits.strike(battle.enemies, index, 1.0e9, "sw_basic")
	battle._resolve_hits()
	battle.hits.clear()


func test_anchors() -> void:
	assert_almost_eq(BattleLoot.level_factor(HALVING, 13, 10), 0.125, EPSILON, "+3 級 → 12.5%")
	assert_almost_eq(BattleLoot.level_factor(HALVING, 30, 10), 0.01, EPSILON, "+20 級 → 1%（下限）")
	assert_almost_eq(BattleLoot.level_factor(HALVING, 10, 10), 1.0, EPSILON, "同級 → 100%")
	assert_almost_eq(BattleLoot.level_factor(HALVING, 5, 10), 1.0, EPSILON, "怪物等級較高 → 100%")
	# 寬容線性（M-36）。
	assert_almost_eq(BattleLoot.level_factor(GRACE, 14, 10), 1.0, EPSILON, "+4 級 → 100%")
	assert_almost_eq(BattleLoot.level_factor(GRACE, 15, 10), 0.8, EPSILON, "+5 級 → 80%")
	assert_almost_eq(BattleLoot.level_factor(GRACE, 30, 10), 0.1, EPSILON, "+20 級 → 10%（下限）")
	var off: Dictionary = HALVING.duplicate()
	off["enabled"] = false
	assert_eq(BattleLoot.level_factor(off, 30, 1), 1.0, "關閉時不打折")
	assert_eq(BattleLoot.level_factor({}, 30, 1), 1.0, "缺少定義時不打折")


func test_shards_carry_and_merge_settlement() -> void:
	var shards: PickupManager = PickupManager.new(
		{"capacity": 1, "magnet_radius": 1.0, "collect_radius": 1.0, "attract_speed": 5.0}
	)
	shards.drop(Vector2.ZERO, 10.0, 5.0)
	shards.drop(Vector2.ZERO, 20.0, 2.5)
	assert_eq(shards.count, 1, "容量 1：第二顆併入")
	assert_almost_eq(shards.values[0], 30.0, EPSILON, "經驗相加")
	assert_almost_eq(shards.extras[0], 7.5, EPSILON, "結算經驗分別相加")
	shards.drop(Vector2(9.0, 0.0), 4.0)
	assert_almost_eq(shards.extras[0], 11.5, EPSILON, "沒指定時附帶值 = 經驗")
	shards.step(0.1, Vector2.ZERO)
	assert_almost_eq(shards.collected_xp, 34.0, EPSILON, "撿到的經驗")
	assert_almost_eq(shards.collected_extra, 11.5, EPSILON, "撿到的結算經驗")
	shards.step(0.1, Vector2.ZERO)
	assert_eq(shards.collected_extra, 0.0, "每一步歸零")


func test_run_state_settlement() -> void:
	var run: RunState = RunState.new(100.0, GameData.get_balance_section("run_level"))
	run.add_xp(10.0)
	assert_eq(run.settlement_xp, 10.0, "沒指定時 = 局內經驗")
	assert_eq(run.settlement_full_xp, 10.0, "未打折也是")
	run.add_xp(10.0, 2.5, 10.0)
	assert_almost_eq(run.settlement_xp, 12.5, EPSILON, "打折後")
	assert_almost_eq(run.settlement_full_xp, 20.0, EPSILON, "未打折")
	assert_almost_eq(run.settlement_ratio(), 0.625, EPSILON, "比例")
	run.take_hit(1000.0)
	run.add_xp(10.0, 10.0, 10.0)
	assert_almost_eq(run.settlement_xp, 12.5, EPSILON, "死亡後不再累計")
	assert_eq(RunState.new(100.0, {}).settlement_ratio(), 1.0, "沒有經驗時是 1")


## 撿到時：局內經驗乘經驗加成；結算經驗依 settlement_uses_xp_gain（true = 舊行為，也乘；資料是 false）。
## 魂晶的結算經驗直接給 2.5，和等級差無關。
func test_xp_gain_and_settlement() -> void:
	var battle: Battle = _battle()
	assert_false(battle.settlement_uses_xp_gain, "資料：結算不乘經驗加成")
	battle.settlement_uses_xp_gain = true
	battle.stats.block.add_modifier(Modifier.flat(StatIds.XP_GAIN, 0.5, "test"))
	battle.pickups.drop(Vector2.ZERO, 10.0, 2.5)
	battle.pickups.step(0.1, Vector2.ZERO)
	BattleLoot.collect_xp(battle)
	assert_almost_eq(battle.run.total_xp, 15.0, EPSILON, "局內 × 1.5")
	assert_almost_eq(battle.run.settlement_xp, 3.75, EPSILON, "結算也 × 1.5")
	assert_almost_eq(battle.run.settlement_full_xp, 15.0, EPSILON, "未打折 × 1.5")
	battle.settlement_uses_xp_gain = false
	battle.pickups.drop(Vector2.ZERO, 10.0, 2.5)
	battle.pickups.step(0.1, Vector2.ZERO)
	BattleLoot.collect_xp(battle)
	assert_almost_eq(battle.run.total_xp, 30.0, EPSILON, "局內照樣 × 1.5")
	assert_almost_eq(battle.run.settlement_xp, 6.25, EPSILON, "結算不乘")
	assert_almost_eq(battle.run.settlement_full_xp, 25.0, EPSILON, "未打折也不乘")


## 等級差關著（舊行為）：擊殺掉的魂晶結算經驗 = 經驗，整局 settlement_xp 和 total_xp 一位不差。
func test_disabled_settlement_equals_total() -> void:
	var battle: Battle = _battle()
	battle.exp_level = battle.exp_level.duplicate()
	battle.exp_level["enabled"] = false
	battle.base_level = 50
	for monster_id: String in ["mob_cinder_hound", "mob_charwood_walker", "mini_pyre_ravager"]:
		_kill(battle, monster_id)
	battle.pickups.step(0.1, battle.motor.position)
	BattleLoot.collect_xp(battle)
	assert_gt(battle.run.total_xp, 0.0, "撿到經驗")
	assert_eq(battle.run.settlement_xp, battle.run.total_xp, "結算 = 局內（一位不差）")


## 現行資料：每種怪依自己的等級打折；Base 等級低於怪物時不打折。
func test_live_kill_discount() -> void:
	use_live_data()
	assert_false(
		bool(GameData.get_balance_section("expedition")["settlement_uses_xp_gain"]), "結算不乘經驗加成"
	)
	var battle: Battle = _battle()
	assert_true(bool(battle.exp_level["enabled"]), "現行資料開啟")
	battle.base_level = 12
	_kill(battle, "mob_draugr")
	_kill(battle, "mob_mud_crawler")
	_kill(battle, "mini_pyre_ravager")
	var draugr: float = float(GameData.get_monster("mob_draugr")["xp"])
	var crawler: float = float(GameData.get_monster("mob_mud_crawler")["xp"])
	var ravager: float = float(GameData.get_monster("mini_pyre_ravager")["xp"])
	battle.pickups.step(0.1, battle.motor.position)
	BattleLoot.collect_xp(battle)
	assert_almost_eq(battle.run.total_xp, draugr + crawler + ravager, EPSILON, "局內經驗不打折")
	# 寬容線性（M-36）：灰燼屍鬼 Lv.6 差 6 級 → 60%；灰泥爬行者 Lv.7 差 5 級 → 80%；焚村戰鬼 Lv.8 差 4 級 → 100%。
	var expected: float = draugr * 0.6 + crawler * 0.8 + ravager
	assert_almost_eq(battle.run.settlement_xp, expected, EPSILON, "結算經驗依怪物等級打折")
	assert_almost_eq(battle.run.settlement_full_xp, draugr + crawler + ravager, EPSILON, "未打折")


func test_result_line_text() -> void:
	use_live_data()
	assert_eq(ResultPanel.level_ratio_text(1.0), "100", "100%")
	assert_eq(ResultPanel.level_ratio_text(0.125), "12.5", "12.5%")
	assert_eq(ResultPanel.level_ratio_text(0.5), "50", "50%")
	assert_eq(ResultPanel.level_ratio_text(0.99999), "100", "四捨五入到一位")
	assert_eq(tr("UI_RESULT_LEVEL_RATIO") % "12.5", "等級差　經驗 ×12.5%", "結算畫面那一行")
