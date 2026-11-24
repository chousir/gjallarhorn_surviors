extends "res://tests/fixtures/baseline_test.gd"
## 怪群會不會卡住（設計見 docs/plans/phase-03a-review-fixes.md 第 2.2 節）。
## 用正式資料與 map_test_arena，KiteBot 操作劍士（玩家不受傷，所以不會提早結束），headless、固定種子。
##
## 1. 卡住比例：生成器照正式設定跑 180 秒，每秒取樣一次。「卡住」= 連續 3 秒位移不到
##    應走距離（移動速度 × 3 秒）的 20%，而且不在攻擊距離內。每次取樣的卡住數 ÷ 場上數量，
##    平均不超過 5%（最大值另外印出）。
## 2. 場上滿了時離玩家太遠的怪：生成率調高到很快就達到 max_alive，跑 180 秒，每秒取樣；
##    場上達 max_alive 的取樣中，離玩家超過 recycle_distance 的怪不超過 10%。
## 數字都用 gut.p 印出，寫進 docs/reports/phase-03a-crowd.md。

const DELTA: float = 1.0 / 60.0
const SEED: int = 20261112
const RUN_SECONDS: float = 180.0
const STALL_SECONDS: int = 3
## 位移不到應走距離的這個比例就算沒在前進。
const STALL_RATIO: float = 0.2
const MAX_STUCK_SHARE: float = 0.05
const MAX_FAR_SHARE: float = 0.1
## 第 2 項用的生成率（隻／秒），讓場上很快達到 max_alive。
const FLOOD_RATE: float = 6.0
## 沒有 recycle_distance 時（改動前）用的距離。
const FALLBACK_FAR: float = 45.0
## 與 test_battle_level_up 相同：約等於 1920×1080 鏡頭照到的地面。
const VIEW_HALF: Vector2 = Vector2(24.0, 14.0)

var _map: ArenaMap


func before_all() -> void:
	super()
	_map = ArenaMap.from_layout(GameData.get_map("map_test_arena").get("layout", {}))


## balance 的深拷貝，section 區段的欄位以 overrides 覆寫。
func _balance(section: String, overrides: Dictionary) -> Dictionary:
	var balance: Dictionary = GameData.balance.duplicate(true)
	var target: Dictionary = balance.get(section, {})
	target.merge(overrides, true)
	return balance


func _make_battle(balance: Dictionary) -> Battle:
	var battle: Battle = Battle.new(
		_map,
		GameData.get_class_data("swordsman"),
		GameData.map_monsters("map_test_arena"),
		balance,
		Rng.new(SEED),
		GameData.skills
	)
	battle.player_damage_enabled = false
	return battle


## 跑 RUN_SECONDS 秒，每秒取樣。回傳 {stuck_mean, stuck_max, far_max, full_samples, alive_mean}。
func _run(balance: Dictionary) -> Dictionary:
	var battle: Battle = _make_battle(balance)
	var enemies: EnemyManager = battle.enemies
	var bot: KiteBot = KiteBot.new()
	var far: float = float(balance.get("spawner", {}).get("recycle_distance", FALLBACK_FAR))
	var max_alive: int = int(balance.get("spawner", {}).get("max_alive", 0))
	var player_radius: float = battle.motor.radius
	# 每隻怪（唯一識別碼）最近幾次取樣的位置。
	var history: Dictionary[int, PackedVector2Array] = {}
	var steps_per_sample: int = roundi(1.0 / DELTA)
	var shares: PackedFloat32Array = []
	var far_shares: PackedFloat32Array = []
	var alive_total: int = 0
	var spawn_usec: int = 0
	var steps: int = roundi(RUN_SECONDS / DELTA)
	for step: int in steps:
		battle.move_player(bot.decide(battle, DELTA), DELTA)
		battle.step(DELTA, Rect2(battle.motor.position - VIEW_HALF, VIEW_HALF * 2.0))
		spawn_usec += battle.timings[Battle.TIMING_SPAWN]
		if (step + 1) % steps_per_sample != 0:
			continue
		var player: Vector2 = battle.motor.position
		var seen: Dictionary[int, PackedVector2Array] = {}
		var stuck: int = 0
		var far_count: int = 0
		for index: int in enemies.count:
			var uid: int = enemies.uids[index]
			var position: Vector2 = enemies.positions[index]
			var trail: PackedVector2Array = history.get(uid, PackedVector2Array())
			trail.append(position)
			if trail.size() > STALL_SECONDS + 1:
				trail.remove_at(0)
			seen[uid] = trail
			var kind: int = enemies.types[index]
			var gap: float = position.distance_to(player) - enemies.radii[index] - player_radius
			var expected: float = enemies.type_speed[kind] * STALL_SECONDS
			if (
				trail.size() == STALL_SECONDS + 1
				and trail[0].distance_to(position) < expected * STALL_RATIO
				and gap > enemies.type_attack_range[kind]
			):
				stuck += 1
			if position.distance_to(player) > far:
				far_count += 1
		history = seen
		alive_total += enemies.count
		if enemies.count > 0:
			shares.append(float(stuck) / enemies.count)
		if enemies.count >= max_alive:
			far_shares.append(float(far_count) / enemies.count)
	return {
		"stuck_mean": _mean(shares),
		"stuck_max": _max(shares),
		"far_max": _max(far_shares),
		"far_mean": _mean(far_shares),
		"full_samples": far_shares.size(),
		"alive_mean": float(alive_total) / (RUN_SECONDS),
		"recycled": battle.spawner.recycled_total,
		"spawn_ms": spawn_usec / 1000.0 / steps,
	}


static func _mean(values: PackedFloat32Array) -> float:
	var total: float = 0.0
	for value: float in values:
		total += value
	return total / values.size() if values.size() > 0 else 0.0


static func _max(values: PackedFloat32Array) -> float:
	var result: float = 0.0
	for value: float in values:
		result = maxf(result, value)
	return result


func test_few_enemies_are_stuck() -> void:
	var result: Dictionary = _run(GameData.balance)
	gut.p(
		(
			"卡住比例（正式設定 180 秒）：平均 %.1f%%、最大 %.1f%%、場上平均 %.0f 隻、回收 %d 次"
			% [
				result["stuck_mean"] * 100.0,
				result["stuck_max"] * 100.0,
				result["alive_mean"],
				result["recycled"]
			]
		)
	)
	assert_lte(
		float(result["stuck_mean"]),
		MAX_STUCK_SHARE,
		"卡住的怪平均 %.1f%% ≤ 5%%" % (float(result["stuck_mean"]) * 100.0)
	)


func test_full_field_is_not_wasted_on_far_enemies() -> void:
	var result: Dictionary = _run(_balance("spawner", {"base_rate": FLOOD_RATE}))
	(
		gut
		. p(
			(
				(
					"場上滿了時（生成率 %.0f 隻／秒、180 秒）：離玩家太遠的怪 平均 %.1f%%、最大 %.1f%%（%d 次取樣）；"
					+ "卡住 平均 %.1f%%、最大 %.1f%%；回收 %d 次；生成與回收平均每步 %.3f ms"
				)
				% [
					FLOOD_RATE,
					result["far_mean"] * 100.0,
					result["far_max"] * 100.0,
					result["full_samples"],
					result["stuck_mean"] * 100.0,
					result["stuck_max"] * 100.0,
					result["recycled"],
					result["spawn_ms"],
				]
			)
		)
	)
	assert_gt(int(result["full_samples"]), 60, "場上達到 max_alive 的取樣夠多")
	assert_lte(
		float(result["far_max"]),
		MAX_FAR_SHARE,
		"離玩家太遠的怪最多 %.1f%% ≤ 10%%" % (float(result["far_max"]) * 100.0)
	)
