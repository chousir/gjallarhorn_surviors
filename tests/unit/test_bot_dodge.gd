extends GutTest
## RunBot 的閃避規則（BotDodge，SX-37）：逃不出預警範圍時閃避、走得出去時用走的；被包圍而且有出口時
## 朝出口閃避、沒有出口時不閃避；冷卻中、職業沒有閃避、沒有設定時不按，也不改變 bot 的走法。
## 讀現行資料（職業有 dodge）；門檻用手寫的設定（同 tools/balance_profiles.json）。

const SEED: int = 17
const DT: float = 1.0 / 30.0
const GRUNT: String = "mob_test_grunt"
## 測試地圖上一塊空地（最近的障礙物在 13 公尺外）。
const OPEN_SPOT: Vector2 = Vector2(45.0, 0.0)
const CONFIG: Dictionary = {
	"crowd_radius": 3.0,
	"crowd_count": 5,
	"clear_radius": 1.5,
	"min_landing_ratio": 0.75,
	"hazard_slack": 0.1,
}
const HAZARD_RADIUS: float = 3.0
const HAZARD_DAMAGE: float = 50.0
## 預警的中心偏右一點：離開的方向是左（−X）。
const HAZARD_OFFSET: Vector2 = Vector2(0.5, 0.0)
const SHORT_WINDUP: float = 0.3
const LONG_WINDUP: float = 3.0
const RING_RADIUS: float = 1.6


func _battle(class_id: String) -> Battle:
	var map: ArenaMap = ArenaMap.from_layout(GameData.get_map("map_test_arena").get("layout", {}))
	var battle: Battle = Battle.new(
		map,
		GameData.get_class_data(class_id),
		GameData.map_monsters("map_test_arena"),
		GameData.balance,
		Rng.new(SEED),
		GameData.skills
	)
	battle.spawner.enabled = false
	battle.player_damage_enabled = false
	battle.motor.position = OPEN_SPOT
	return battle


func _bot(config: Dictionary = CONFIG) -> RunBot:
	var bot: RunBot = RunBot.new()
	bot.configure_dodge(config)
	return bot


## 圍一圈怪：從 from_angle 到 to_angle（弧度，含兩端）平均放 count 隻。
func _ring(battle: Battle, count: int, from_angle: float, to_angle: float) -> void:
	var grunt: int = battle.enemies.type_index_of(GRUNT)
	for k: int in count:
		var angle: float = lerpf(from_angle, to_angle, float(k) / float(maxi(count - 1, 1)))
		battle.enemies.spawn(grunt, OPEN_SPOT + Vector2.RIGHT.rotated(angle) * RING_RADIUS)
	# 查詢用的格子平常在 EnemyManager.step 結尾重建；這裡不推進戰鬥，直接重建。
	battle.enemies.grid.rebuild(battle.enemies.positions, battle.enemies.count)


func _trap(battle: Battle, windup: float) -> void:
	battle.hazards.add_circle(OPEN_SPOT + HAZARD_OFFSET, HAZARD_RADIUS, windup, HAZARD_DAMAGE)


func test_dodges_out_of_a_telegraph_it_cannot_walk_out_of() -> void:
	for class_id: String in ["swordsman", "mage"]:
		var battle: Battle = _battle(class_id)
		_trap(battle, SHORT_WINDUP)
		var bot: RunBot = _bot()
		var direction: Vector2 = bot.decide(battle, DT)
		assert_true(bot.wants_dodge, "%s：走不出去就閃避" % class_id)
		assert_eq(bot.dodge.last_reason, BotDodge.Reason.HAZARD, "%s：理由是預警" % class_id)
		assert_gt(direction.dot(Vector2.LEFT), 0.9, "%s：朝離開的方向" % class_id)
		battle.move_player(direction, DT, bot.wants_dodge)
		assert_eq(battle.motor.dodge_count, 1, "%s：真的發動" % class_id)


func test_walks_when_there_is_time() -> void:
	var battle: Battle = _battle("swordsman")
	_trap(battle, LONG_WINDUP)
	var bot: RunBot = _bot()
	var direction: Vector2 = bot.decide(battle, DT)
	assert_false(bot.wants_dodge, "走得出去就用走的")
	assert_gt(direction.dot(Vector2.LEFT), 0.5, "往外走")


func test_no_safe_landing_means_no_dodge() -> void:
	var battle: Battle = _battle("swordsman")
	battle.hazards.add_circle(OPEN_SPOT, 12.0, SHORT_WINDUP, HAZARD_DAMAGE)
	var bot: RunBot = _bot()
	bot.decide(battle, DT)
	assert_false(bot.wants_dodge, "落點都還在範圍裡就不閃避")


func test_dodges_through_the_gap_when_surrounded() -> void:
	var battle: Battle = _battle("swordsman")
	# 左半圈 7 隻（90°～270°），右邊空著。
	_ring(battle, 7, PI * 0.5, PI * 1.5)
	var bot: RunBot = _bot()
	var direction: Vector2 = bot.decide(battle, DT)
	assert_true(bot.wants_dodge, "被包圍、右邊有出口")
	assert_eq(bot.dodge.last_reason, BotDodge.Reason.CROWD, "理由是被包圍")
	assert_gt(direction.x, 0.5, "朝右邊的出口")


func test_holds_when_fully_surrounded_or_few_enemies() -> void:
	var battle: Battle = _battle("swordsman")
	_ring(battle, 10, 0.0, TAU * 0.9)
	var bot: RunBot = _bot()
	bot.decide(battle, DT)
	assert_false(bot.wants_dodge, "整圈都是怪：沒有出口就不閃避")
	var few: Battle = _battle("swordsman")
	_ring(few, 5, PI * 0.5, PI * 1.5)
	bot.decide(few, DT)
	assert_false(bot.wants_dodge, "5 隻沒有超過門檻")


func test_never_requests_when_unavailable() -> void:
	var cooling: Battle = _battle("swordsman")
	_trap(cooling, SHORT_WINDUP)
	cooling.motor.dodge_cooldown_left = 1.0
	var bot: RunBot = _bot()
	bot.decide(cooling, DT)
	assert_false(bot.wants_dodge, "冷卻中不按")
	var rooted: Battle = _battle("swordsman")
	_trap(rooted, SHORT_WINDUP)
	rooted.player_statuses.active[PlayerStatuses.ROOT] = {PlayerStatuses.KEY_REMAINING: 1.0}
	bot.decide(rooted, DT)
	assert_false(bot.wants_dodge, "定身中不按")


## 沒有閃避（職業沒有 dodge，例如凍結快照）或 bot 沒有設定時，走法和沒有這套規則時完全相同。
func test_unchanged_without_dodge() -> void:
	for case: int in 2:
		var battle: Battle = _battle("swordsman")
		_trap(battle, SHORT_WINDUP)
		_ring(battle, 7, PI * 0.5, PI * 1.5)
		var bot: RunBot = _bot()
		if case == 0:
			battle.motor.configure_dodge({})
		else:
			bot = _bot({})
		var plain: RunBot = _bot({})
		var label: String = "職業沒有閃避" if case == 0 else "bot 沒有設定"
		assert_eq(bot.decide(battle, DT), plain.decide(battle, DT), "%s：方向相同" % label)
		assert_false(bot.wants_dodge, "%s：不按" % label)
