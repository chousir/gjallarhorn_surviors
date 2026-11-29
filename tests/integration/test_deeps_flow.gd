extends "res://tests/fixtures/baseline_test.gd"
## 廢棄礦坑的怪群流動（流場尋路繞過岩柱與岩脊不卡牆、不堆在轉角）。headless、固定種子、正式資料。
##
## 1. 卡住比例與轉角：玩家沿固定路線繞一圈又一圈（ROUTE_TILES；用固定路線是為了結果可重現），
##    劍士照常普攻、不受傷，
##    生成導演照礦坑的波次表從 4:00 開始跑 180 秒，每秒取樣。
##    - 卡住 = 連續 3 秒位移不到應走距離的 20%，而且不在攻擊距離內（與 test_crowd_stuck 相同）。
##      卡住的怪平均 ≤ 5%（與 test_crowd_stuck 的門檻相同）。
##    - 堆在轉角 = 卡住而且離岩壁的凸角不到 CORNER_RADIUS。平均 ≤ 2.5%（卡住門檻的一半）。
##    同一條路線在灰燼原野也跑一次，回收次數印出來對照（不設門檻）。
## 2. 生成量：玩家站在出生點、不攻擊，從 4:00 跑 120 秒，每 5 秒把場上的怪清掉（模擬清怪，不讓場上
##    塞滿到上限而停止生成），比較礦坑與灰燼原野的生成數與抽不到位置的次數。
##    室內有外牆與岩柱，畫面外的環帶能生的點比較少；礦坑的生成數 ≥ 灰燼原野的 80%。
## 數字都用 gut.p 印出，寫進 docs/reports/phase-06-deeps.md。
## 礦坑的版面（layout）讀現行的地圖檔（版面改了要重驗流動）；怪物、波次與平衡數值照快照。
## 地圖危險（礦車、落石）不開：這裡只看流場。

const DEEPS: String = "map_nidavellir_deeps"
const LIVE_DEEPS_PATH: String = "res://data/world/maps/map_nidavellir_deeps.json"
const ASHEN: String = "map_ashen_marches"
const DELTA: float = 1.0 / 60.0
const SEED: int = 20261122
const START_AT: float = 240.0
const RUN_SECONDS: float = 180.0
const SPAWN_SECONDS: float = 120.0
const CULL_INTERVAL: float = 5.0
const STALL_SECONDS: int = 3
const STALL_RATIO: float = 0.2
const MAX_STUCK_SHARE: float = 0.05
const MAX_CORNER_SHARE: float = 0.025
## 離凸角多近算「在轉角」。
const CORNER_RADIUS: float = 2.0
const MIN_SPAWN_RATIO: float = 0.8
## 與 test_crowd_stuck 相同：約等於 1920×1080 鏡頭照到的地面。
const VIEW_HALF: Vector2 = Vector2(24.0, 14.0)
## 路線（格子座標，格寬 2、原點 −72；見 map_nidavellir_deeps.json 的 tiles）：中央大廳 → 北 → 西北大廳
## → 南 → 回中央，每一段直線兩側一格內都沒有岩壁。
const ROUTE_TILES: PackedVector2Array = [
	Vector2(36, 35),
	Vector2(36, 20),
	Vector2(13, 20),
	Vector2(13, 29),
	Vector2(27, 28),
]
## 到路線點這麼近就換下一個。
const WAYPOINT_REACH: float = 1.0


## waves_from：怪物與波次表用哪張地圖的（空 = 同 map_id；版面一定是 map_id 的）。
func _battle(map_id: String, combat: bool, waves_from: String = "") -> Battle:
	var source: String = map_id if waves_from.is_empty() else waves_from
	var map_data: Dictionary = GameData.get_map(source)
	var layout: Dictionary = GameData.get_map(map_id).get("layout", {})
	if map_id == DEEPS:
		layout = GameData.load_json_dictionary(LIVE_DEEPS_PATH).get("layout", {})
	var battle: Battle = Battle.new(
		ArenaMap.from_layout(layout),
		GameData.get_class_data("swordsman"),
		GameData.map_monsters(source),
		GameData.balance,
		Rng.new(SEED),
		GameData.skills
	)
	battle.combat_enabled = combat
	battle.player_damage_enabled = false
	battle.director = SpawnDirector.new(battle, map_data, GameData.balance, null)
	battle.director.elapsed = START_AT
	return battle


func _view(battle: Battle) -> Rect2:
	return Rect2(battle.motor.position - VIEW_HALF, VIEW_HALF * 2.0)


static func _tile_point(tile: Vector2) -> Vector2:
	return Vector2(-72.0, -72.0) + tile * 2.0 + Vector2.ONE


## 岩壁的凸角：方塊的角，往外斜一點的位置不在任何方塊裡、也不在地圖外。
static func _convex_corners(map: ArenaMap) -> PackedVector2Array:
	var corners: PackedVector2Array = []
	for rect: Rect2 in map.boxes:
		for corner: Vector2 in [
			rect.position,
			Vector2(rect.end.x, rect.position.y),
			rect.end,
			Vector2(rect.position.x, rect.end.y)
		]:
			var outward: Vector2 = corner + (corner - rect.get_center()).sign() * 0.25
			if map.bounds.has_point(outward) and not map.overlaps_circle(outward, 0.01):
				corners.append(corner)
	return corners


## 沿路線跑 RUN_SECONDS 秒。回傳 {stuck_mean, stuck_max, corner_mean, corner_max, laps, corners,
## alive_mean, recycled, failures}。
func _flow_run(map_id: String) -> Dictionary:
	var battle: Battle = _battle(map_id, true)
	var enemies: EnemyManager = battle.enemies
	var corners: PackedVector2Array = _convex_corners(battle.map)
	var route: PackedVector2Array = []
	for tile: Vector2 in ROUTE_TILES:
		route.append(_tile_point(tile))
	var next_point: int = 0
	var history: Dictionary[int, PackedVector2Array] = {}
	var stuck_shares: PackedFloat32Array = []
	var corner_shares: PackedFloat32Array = []
	var alive_total: int = 0
	var laps: int = 0
	var steps_per_sample: int = roundi(1.0 / DELTA)
	var player_radius: float = battle.motor.radius
	for step: int in roundi(RUN_SECONDS / DELTA):
		var to_point: Vector2 = route[next_point] - battle.motor.position
		if to_point.length() < WAYPOINT_REACH:
			next_point = (next_point + 1) % route.size()
			laps += 1 if next_point == 0 else 0
			to_point = route[next_point] - battle.motor.position
		battle.move_player(to_point.normalized(), DELTA)
		battle.step(DELTA, _view(battle))
		if (step + 1) % steps_per_sample != 0:
			continue
		var player: Vector2 = battle.motor.position
		var seen: Dictionary[int, PackedVector2Array] = {}
		var stuck: int = 0
		var at_corner: int = 0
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
			var expected: float = enemies.type_speed[kind] * enemies.speed_scale * STALL_SECONDS
			if (
				trail.size() == STALL_SECONDS + 1
				and trail[0].distance_to(position) < expected * STALL_RATIO
				and gap > enemies.type_attack_range[kind]
			):
				stuck += 1
				for corner: Vector2 in corners:
					if corner.distance_to(position) < CORNER_RADIUS + enemies.radii[index]:
						at_corner += 1
						break
		history = seen
		alive_total += enemies.count
		if enemies.count > 0:
			stuck_shares.append(float(stuck) / enemies.count)
			corner_shares.append(float(at_corner) / enemies.count)
	return {
		"stuck_mean": _mean(stuck_shares),
		"stuck_max": _max(stuck_shares),
		"corner_mean": _mean(corner_shares),
		"corner_max": _max(corner_shares),
		"laps": laps,
		"corners": corners.size(),
		"alive_mean": float(alive_total) / RUN_SECONDS,
		"recycled": battle.spawner.recycled_total,
		"failures": battle.spawner.pick_failures,
	}


func _print_flow(map_id: String, result: Dictionary) -> void:
	(
		gut
		. p(
			(
				(
					"%s 流動（4:00 起 180 秒、固定路線 %d 圈、凸角 %d 個）：卡住 平均 %.1f%%、最大 %.1f%%；"
					+ "堆在轉角 平均 %.1f%%、最大 %.1f%%；場上平均 %.0f 隻；回收 %d 次；抽不到位置 %d 次"
				)
				% [
					map_id,
					result["laps"],
					result["corners"],
					float(result["stuck_mean"]) * 100.0,
					float(result["stuck_max"]) * 100.0,
					float(result["corner_mean"]) * 100.0,
					float(result["corner_max"]) * 100.0,
					result["alive_mean"],
					result["recycled"],
					result["failures"],
				]
			)
		)
	)


func test_crowd_flows_through_corridors() -> void:
	var result: Dictionary = _flow_run(DEEPS)
	_print_flow(DEEPS, result)
	_print_flow(ASHEN, _flow_run(ASHEN))
	var stuck_mean: float = result["stuck_mean"]
	var corner_mean: float = result["corner_mean"]
	assert_gt(int(result["laps"]), 0, "玩家沿路線至少繞完一圈（沒有卡在牆上）")
	assert_gt(int(result["corners"]), 20, "找得到岩壁的凸角")
	assert_lte(stuck_mean, MAX_STUCK_SHARE, "卡住的怪平均 %.1f%% ≤ 5%%" % (stuck_mean * 100.0))
	assert_lte(corner_mean, MAX_CORNER_SHARE, "堆在轉角的怪平均 %.1f%% ≤ 2.5%%" % (corner_mean * 100.0))


## 兩張都用灰燼原野的怪與波次表（兩張地圖的生成率表不同），只比較版面抽不抽得到生成位置。
func test_spawns_keep_up_with_open_map() -> void:
	var counts: Dictionary[String, Vector2i] = {}
	for map_id: String in [ASHEN, DEEPS]:
		var battle: Battle = _battle(map_id, false, ASHEN)
		for step: int in roundi(SPAWN_SECONDS / DELTA):
			battle.step(DELTA, _view(battle))
			if (step + 1) % roundi(CULL_INTERVAL / DELTA) == 0:
				battle.enemies.clear()
		counts[map_id] = Vector2i(battle.director.spawned_total, battle.spawner.pick_failures)
		(
			gut
			. p(
				(
					"%s（站在出生點、4:00 起 %.0f 秒、每 %.0f 秒清怪）：生成 %d 隻、抽不到位置 %d 次"
					% [
						map_id,
						SPAWN_SECONDS,
						CULL_INTERVAL,
						battle.director.spawned_total,
						battle.spawner.pick_failures,
					]
				)
			)
		)
	var ratio: float = float(counts[DEEPS].x) / maxf(1.0, float(counts[ASHEN].x))
	assert_gte(ratio, MIN_SPAWN_RATIO, "礦坑的生成數是灰燼原野的 %.0f%% ≥ 80%%" % (ratio * 100.0))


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
