extends "res://tests/fixtures/baseline_test.gd"
## 怪群壓力的量測（D-12；設計見 docs/plans/phase-03a-review-fixes.md 第 1.3、2.1 節）。
## 用正式資料（data/monsters/、平衡區段、map_test_arena），headless、固定種子、固定 delta。
##
## 1. 被包圍時每秒挨打幾下：玩家站在測試地圖右下的空地 (85, 85) 不動，在周圍 3～12 單位的環帶
##    均勻抽角度與距離放 N 隻怪，跑 30 秒，統計最後 12 秒。「同時攻擊的怪數」= 每秒被打的下數
##    × 該下的怪物攻擊間隔（各種怪的間隔不同時逐下加總）。
## 2. 站著不動的死亡時間：同樣的擺法放 200 隻混合怪，用 Battle（關閉普攻與生成）跑到死亡。
## 3. 只被 5 隻標準怪貼住時每秒損失的 HP。
## 4. 長牆通過：玩家在第一道長牆（中心 (7, 0)、1.5 × 12）左側的 (3, 0)，100 隻標準怪放在
##    牆右側 x 12～20、z −3～3。規劃書原本的指標「九成的怪進入玩家周圍 5 單位的時間」在改動前
##    60 秒內達不到（玩家離牆只有 3.25，5 單位內放不下 90 隻），改為記錄 30／60 秒時已經越過牆左側
##    表面的數量，另外印出各項到達時間（見 docs/reports/phase-03a-crowd.md）。
## 數字都用 gut.p 印出，報告 docs/reports/phase-03a-crowd.md 的前後對照就是從這裡來的。

const DELTA: float = 1.0 / 60.0
const SEED: int = 12345
const PLAYER_SPOT: Vector2 = Vector2(85.0, 85.0)
const RING_INNER: float = 3.0
const RING_OUTER: float = 12.0
const RUN_SECONDS: float = 30.0
## 量測區間取 1.0、1.5、2.0 秒間隔的公倍數，每隻怪在區間內打的下數不受相位影響。
const MEASURE_SECONDS: float = 12.0
## 混合怪群的種類；-1 = 依 spawn_weight 抽。
const MIXED: int = -1
const COUNTS: Array[int] = [10, 50, 200]
## 預設劍士的固定護甲（只用在「扣護甲後的 HP／秒」這一欄，與 data/classes/ 一致即可）。
const SWORDSMAN_ARMOR: float = 2.0

## 驗收門檻（phase-03a-review-fixes.md 的軟碰撞驗收表）。
const MIN_ATTACKERS: Dictionary[int, float] = {10: 8.0, 50: 14.0, 200: 16.0}
## 200 隻時同時攻擊的怪數不低於 50 隻時的這個比例。
const MIN_ATTACKERS_200_VS_50: float = 0.95
const MAX_OUTER_RADIUS_200: float = 7.5
const MIN_CORE_GAP_RATIO: float = 0.9
const SWORDSMAN_DEATH: Vector2 = Vector2(6.0, 10.0)
const MAGE_DEATH: Vector2 = Vector2(2.0, 4.0)
const DEATH_TIME_LIMIT: float = 60.0
## 只被 5 隻標準怪貼住時，劍士每秒損失的 HP 不超過最大 HP 的這個比例。
const MAX_FIVE_GRUNT_LOSS: float = 0.05
const GRUNT_ID: String = "mob_test_grunt"
## 長牆通過：加入軟碰撞之前的「已過牆的數量」，{秒數: 隻數}；之後不得變少。
const WALL_PASS_BASELINE: Dictionary[int, int] = {30: 32, 60: 40}
const WALL_PLAYER: Vector2 = Vector2(3.0, 0.0)
const WALL_SPAWN: Rect2 = Rect2(12.0, -3.0, 8.0, 6.0)
## 牆的左側表面（x = 7 − 0.75）：怪物中心越過這條線就算「過牆」。
const WALL_LEFT_FACE: float = 6.25
const WALL_ARRIVE_RATIO: float = 0.9
const WALL_TIME_LIMIT: float = 60.0
## 過牆 90% 的時間比沒有流場牆邊成本時（44.5 秒）短 25% 以上。
const WALL_PASS_90_BASELINE: float = 44.5
const WALL_PASS_90_SHORTER: float = 0.25
const WALL_PASS_90_KEY: String = "過牆 90%"
## 過牆 90% 的時間對擺放很敏感（單一種子在參數附近跳動 ±3 秒），門檻看這幾個種子的平均。
const WALL_PASS_SEEDS: Array[int] = [SEED, 1, 2]

var _map: ArenaMap
var _player_radius: float = 0.0
var _wall_pass_90: float = INF


func before_all() -> void:
	super()
	_map = ArenaMap.from_layout(GameData.get_map("map_test_arena").get("layout", {}))
	_player_radius = float(GameData.get_balance_section("player").get("radius", 0.0))


func _make_manager() -> EnemyManager:
	return EnemyManager.new(
		_map, GameData.map_monsters("map_test_arena"), GameData.get_balance_section("enemies")
	)


## 種類索引 → 怪物 ID 的權重陣列（依 data/monsters/ 的 spawn_weight）。
func _weights(manager: EnemyManager) -> PackedFloat32Array:
	var weights: PackedFloat32Array = []
	weights.resize(manager.type_ids.size())
	for monster: Dictionary in GameData.map_monsters("map_test_arena"):
		weights[manager.type_index_of(str(monster.get("id", "")))] = float(
			monster.get("spawn_weight", 0.0)
		)
	return weights


## 在 center 周圍的環帶放 total 隻 kind（MIXED = 依權重抽）。
func _place_ring(manager: EnemyManager, center: Vector2, total: int, kind: int) -> void:
	var rng: Rng = Rng.new(SEED)
	var weights: PackedFloat32Array = _weights(manager)
	var placed: int = 0
	while placed < total:
		var type_index: int = kind if kind != MIXED else rng.pick_weighted(weights)
		var angle: float = rng.randf() * TAU
		var distance: float = rng.randf_range(RING_INNER, RING_OUTER)
		var point: Vector2 = center + Vector2.RIGHT.rotated(angle) * distance
		if _map.overlaps_circle(point, manager.type_radius[type_index]):
			continue
		manager.spawn(type_index, point)
		placed += 1


## 回傳 {attackers, hits, hp_per_second, outer, outer_p90, min_core_ratio, max_overlap}。
func _measure(kind: int, total: int) -> Dictionary:
	var manager: EnemyManager = _make_manager()
	_place_ring(manager, PLAYER_SPOT, total, kind)
	var steps: int = roundi(RUN_SECONDS / DELTA)
	var measure_from: int = steps - roundi(MEASURE_SECONDS / DELTA)
	var hits: int = 0
	var attacker_seconds: float = 0.0
	var damage: float = 0.0
	for step: int in steps:
		manager.step(DELTA, PLAYER_SPOT, _player_radius)
		if step < measure_from:
			continue
		for k: int in manager.step_hits.size():
			hits += 1
			attacker_seconds += manager.type_attack_interval[manager.step_hit_types[k]]
			damage += Formulas.damage_taken(
				manager.step_hits[k], SWORDSMAN_ARMOR, 0.0, 0.0, 0.6, 1.0
			)
	var result: Dictionary = _shape(manager)
	result["attackers"] = attacker_seconds / MEASURE_SECONDS
	result["hits"] = float(hits) / MEASURE_SECONDS
	result["hp_per_second"] = damage / MEASURE_SECONDS
	return result


## 怪群的形狀：外緣半徑（怪物中心到玩家中心的最大值與第 90 百分位，與規劃書 1.3 相同）、
## 任兩隻中心距離 ÷ 核心距離的最小值、最深的身體重疊比例。
func _shape(manager: EnemyManager) -> Dictionary:
	var core_ratio: float = float(GameData.get_balance_section("enemies").get("core_ratio", 1.0))
	var reaches: Array[float] = []
	var min_core: float = INF
	var max_overlap: float = 0.0
	for a: int in manager.count:
		reaches.append(manager.positions[a].distance_to(PLAYER_SPOT))
		for b: int in range(a + 1, manager.count):
			var reach: float = manager.radii[a] + manager.radii[b]
			var gap: float = manager.positions[a].distance_to(manager.positions[b])
			min_core = minf(min_core, gap / (reach * core_ratio))
			max_overlap = maxf(max_overlap, (reach - gap) / reach)
	reaches.sort()
	return {
		"outer": reaches[-1],
		"outer_p90": reaches[int(reaches.size() * 0.9)],
		"min_core_ratio": min_core,
		"max_overlap": max_overlap,
	}


func _kind_label(manager: EnemyManager, kind: int) -> String:
	return "混合" if kind == MIXED else manager.type_ids[kind]


func test_attackers_grow_with_crowd() -> void:
	var manager: EnemyManager = _make_manager()
	var kinds: Array[int] = [MIXED]
	for kind: int in manager.type_ids.size():
		kinds.append(kind)
	var mixed: Dictionary[int, Dictionary] = {}
	for kind: int in kinds:
		for total: int in COUNTS:
			var result: Dictionary = _measure(kind, total)
			(
				gut
				. p(
					(
						(
							"%s %d 隻：%.1f 下／秒、同時攻擊 %.1f 隻、扣護甲 %.1f HP／秒、外緣 %.1f（P90 %.1f）、"
							+ "最近中心距離 ÷ 核心距離 %.2f、最深重疊 %.0f%%"
						)
						% [
							_kind_label(manager, kind),
							total,
							result["hits"],
							result["attackers"],
							result["hp_per_second"],
							result["outer"],
							result["outer_p90"],
							result["min_core_ratio"],
							float(result["max_overlap"]) * 100.0,
						]
					)
				)
			)
			if kind == MIXED:
				mixed[total] = result
	for total: int in COUNTS:
		var attackers: float = mixed[total]["attackers"]
		assert_gte(
			attackers,
			MIN_ATTACKERS[total],
			"混合 %d 隻：同時攻擊 %.1f 隻 ≥ %.0f" % [total, attackers, MIN_ATTACKERS[total]]
		)
		var core_ratio: float = mixed[total]["min_core_ratio"]
		assert_gte(
			core_ratio,
			MIN_CORE_GAP_RATIO,
			"混合 %d 隻：任兩隻中心距離 ≥ 核心距離的 %.1f 倍（%.2f）" % [total, MIN_CORE_GAP_RATIO, core_ratio]
		)
	var ratio: float = float(mixed[200]["attackers"]) / float(mixed[50]["attackers"])
	assert_gte(ratio, MIN_ATTACKERS_200_VS_50, "200 隻時不低於 50 隻時的 95%%（%.2f）" % ratio)
	var outer: float = mixed[200]["outer"]
	assert_lte(
		outer, MAX_OUTER_RADIUS_200, "200 隻時怪群外緣半徑 %.1f ≤ %.1f" % [outer, MAX_OUTER_RADIUS_200]
	)


func _make_battle(class_id: String) -> Battle:
	var battle: Battle = Battle.new(
		_map,
		GameData.get_class_data(class_id),
		GameData.map_monsters("map_test_arena"),
		GameData.balance,
		Rng.new(SEED),
		GameData.skills
	)
	battle.combat_enabled = false
	battle.spawner.enabled = false
	battle.motor.position = PLAYER_SPOT
	return battle


func _view() -> Rect2:
	return (
		ViewFrame
		. around(PLAYER_SPOT, ViewFrame.half_from(GameData.get_balance_section("camera")))
		. aabb()
	)


## 站著不動被 200 隻混合怪包圍時的死亡時間（秒）；DEATH_TIME_LIMIT 內沒死回傳 INF。
func _death_time(class_id: String) -> float:
	var battle: Battle = _make_battle(class_id)
	_place_ring(battle.enemies, PLAYER_SPOT, 200, MIXED)
	while battle.run.elapsed < DEATH_TIME_LIMIT:
		battle.move_player(Vector2.ZERO, DELTA)
		battle.step(DELTA, _view())
		if battle.is_over():
			return battle.run.elapsed
	return INF


func test_standing_still_in_a_crowd_is_deadly() -> void:
	var swordsman: float = _death_time("swordsman")
	var mage: float = _death_time("mage")
	gut.p("站著不動、200 隻混合怪：劍士 %.1f 秒死亡、魔法師 %.1f 秒死亡" % [swordsman, mage])
	assert_between(swordsman, SWORDSMAN_DEATH.x, SWORDSMAN_DEATH.y, "劍士 %.1f 秒死亡" % swordsman)
	assert_between(mage, MAGE_DEATH.x, MAGE_DEATH.y, "魔法師 %.1f 秒死亡" % mage)


## 只被 5 隻標準怪貼住：每秒損失的 HP（不計迴避與自然回復）不超過最大 HP 的 5%。
func test_few_grunts_are_survivable() -> void:
	var battle: Battle = _make_battle("swordsman")
	var grunt: int = battle.enemies.type_index_of(GRUNT_ID)
	var reach: float = battle.enemies.type_radius[grunt] + _player_radius + 0.05
	for k: int in 5:
		battle.enemies.spawn(grunt, PLAYER_SPOT + Vector2.RIGHT.rotated(TAU * k / 5.0) * reach)
	var stats: CharacterStats = battle.stats
	var damage: float = 0.0
	var steps: int = roundi(RUN_SECONDS / DELTA)
	for step: int in steps:
		battle.enemies.step(DELTA, PLAYER_SPOT, _player_radius)
		for raw: float in battle.enemies.step_hits:
			damage += Formulas.damage_taken(
				raw,
				stats.armor(),
				stats.damage_reduction(),
				stats.def_percent(),
				stats.damage_reduction_cap,
				stats.min_damage_taken,
				stats.damage_rounding
			)
	var loss: float = damage / RUN_SECONDS / battle.run.max_hp
	gut.p("5 隻標準怪貼住劍士：每秒損失最大 HP 的 %.1f%%" % (loss * 100.0))
	assert_lte(loss, MAX_FIVE_GRUNT_LOSS, "每秒損失 %.1f%% ≤ 5%%" % (loss * 100.0))


## 長牆通過：回傳 {秒數: 已過牆的數量}（WALL_PASS_BASELINE 的秒數），並印出各項到達時間；
## 過牆 90% 的時間寫進 _wall_pass_90（沒達到時為 INF）。
func _wall_pass(seed_value: int = SEED) -> Dictionary[int, int]:
	var manager: EnemyManager = _make_manager()
	var grunt: int = manager.type_index_of(GRUNT_ID)
	var rng: Rng = Rng.new(seed_value)
	while manager.count < 100:
		var point: Vector2 = Vector2(
			rng.randf_range(WALL_SPAWN.position.x, WALL_SPAWN.end.x),
			rng.randf_range(WALL_SPAWN.position.y, WALL_SPAWN.end.y)
		)
		if not _map.overlaps_circle(point, manager.type_radius[grunt]):
			manager.spawn(grunt, point)
	var needed: int = ceili(manager.count * WALL_ARRIVE_RATIO)
	var passed_at: Dictionary[int, int] = {}
	var reached: Dictionary[String, float] = {}
	var steps: int = roundi(WALL_TIME_LIMIT / DELTA)
	for step: int in steps:
		manager.step(DELTA, WALL_PLAYER, _player_radius)
		var elapsed: float = (step + 1) * DELTA
		var within_5: int = 0
		var passed: int = 0
		for index: int in manager.count:
			var position: Vector2 = manager.positions[index]
			within_5 += 1 if position.distance_to(WALL_PLAYER) <= 5.0 else 0
			passed += 1 if position.x < WALL_LEFT_FACE else 0
		for pair: Array in [
			["過牆 50%", passed, 50],
			[WALL_PASS_90_KEY, passed, needed],
			["5 單位內 50%", within_5, 50],
			["5 單位內 90%", within_5, needed],
		]:
			if int(pair[1]) >= int(pair[2]) and not reached.has(str(pair[0])):
				reached[str(pair[0])] = elapsed
		if (step + 1) % roundi(10.0 / DELTA) == 0:
			gut.p("  %.0f 秒：過牆 %d、5 單位內 %d" % [elapsed, passed, within_5])
		for second: int in WALL_PASS_BASELINE:
			if step + 1 == roundi(second / DELTA):
				passed_at[second] = passed
	gut.p("長牆各項到達時間（秒；沒列出的 = %.0f 秒內未達到）：%s" % [WALL_TIME_LIMIT, reached])
	_wall_pass_90 = float(reached.get(WALL_PASS_90_KEY, INF))
	return passed_at


func test_crowd_passes_long_wall() -> void:
	var passed_at: Dictionary[int, int] = _wall_pass()
	for second: int in WALL_PASS_BASELINE:
		assert_gte(
			passed_at[second],
			WALL_PASS_BASELINE[second],
			"%d 秒時過牆 %d 隻，不少於第 0 步的 %d 隻" % [second, passed_at[second], WALL_PASS_BASELINE[second]]
		)
	var times: PackedFloat32Array = [_wall_pass_90]
	for seed_value: int in WALL_PASS_SEEDS.slice(1):
		_wall_pass(seed_value)
		times.append(_wall_pass_90)
	var mean: float = 0.0
	for value: float in times:
		mean += value / times.size()
	gut.p("過牆 90%%（種子 %s）：%s，平均 %.1f 秒" % [WALL_PASS_SEEDS, times, mean])
	var limit: float = WALL_PASS_90_BASELINE * (1.0 - WALL_PASS_90_SHORTER)
	assert_lte(
		mean,
		limit,
		(
			"過牆 90%% 的時間（%d 個種子平均）%.1f 秒 ≤ %.1f 秒（WP3A.3 的 %.1f 秒短 25%%）"
			% [times.size(), mean, limit, WALL_PASS_90_BASELINE]
		)
	)
