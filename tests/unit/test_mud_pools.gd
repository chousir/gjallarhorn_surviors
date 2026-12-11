extends "res://tests/fixtures/baseline_test.gd"
## 死後的泥坑（特性 mud_death_pool，M-48、SX-50）：被打死才留（回收、清場不留）、玩家在裡面移速打折、
## 離開後 linger 秒才恢復、衝刺距離不變、同場上限蓋掉最舊的、算水坑讓 puddle_haste 的怪提速、
## 時間到消失、清場時拿掉。怪物移速的上限曲線（M-45、SX-50）：難度倍率乘完再過 curves.enemy_speed。
## 技能庫與怪物寫在測試裡（不跟著資料檔的數值改），用空曠的地圖。

const DELTA: float = 1.0 / 60.0
const EPSILON: float = 0.001
const RADIUS: float = 2.0
const DURATION: float = 3.0
const FACTOR: float = 0.65
const LINGER: float = 0.3
const MAX_POOLS: int = 4
const HASTE: float = 1.6
const LIBRARY: Array = [
	{"id": "chase", "name": "追擊", "kind": "move", "params": {}},
	{
		"id": "mud_death_pool",
		"name": "泥坑亡語",
		"kind": "trait",
		"params":
		{
			"radius": RADIUS,
			"duration": DURATION,
			"player_speed_factor": FACTOR,
			"linger": LINGER,
			"max_pools": MAX_POOLS,
			"counts_as_puddle": true
		}
	},
	{"id": "puddle_haste", "name": "水坑提速", "kind": "trait", "params": {"speed_multiplier": HASTE}},
]
const BASE: Dictionary = {
	"rank": "normal",
	"race": "animal",
	"element": "neutral",
	"max_hp": 100.0,
	"move_speed": 2.0,
	"radius": 0.5,
	"height": 1.0,
	"contact_damage": 5.0,
	"attack_interval": 1.0,
	"attack_range": 1.0,
	"spawn_weight": 0.0,
	"greybox_color": "808080",
	"xp": 1.0,
}
const FAR: Vector2 = Vector2(20.0, 20.0)


func _monsters() -> Array[Dictionary]:
	var raw: Array[Dictionary] = [
		BASE.merged({"id": "mob_t_plain"}),
		BASE.merged({"id": "mob_t_crawler", "traits": ["puddle_haste", "mud_death_pool"]}),
	]
	var library: MonsterAbilities = MonsterAbilities.new(LIBRARY)
	var ids: Dictionary = {}
	for monster: Dictionary in raw:
		ids[monster["id"]] = true
	var result: Array[Dictionary] = []
	for monster: Dictionary in raw:
		result.append(library.resolve(monster, ids))
	assert_eq(library.problems, PackedStringArray(), "技能庫與怪物沒有問題")
	return result


func _battle() -> Battle:
	var map: ArenaMap = (
		ArenaMap
		. from_layout(
			{
				"bounds": {"min": [-60.0, -60.0], "max": [60.0, 60.0]},
				"cell_size": 1.0,
				"spawn": [0.0, 0.0],
				"obstacles": [],
			}
		)
	)
	var battle: Battle = Battle.new(
		map,
		GameData.get_class_data("swordsman"),
		_monsters(),
		GameData.balance,
		Rng.new(11),
		GameData.skills
	)
	battle.combat_enabled = false
	battle.player_damage_enabled = false
	battle.spawner.enabled = false
	return battle


## 在 position 生一隻灰泥並打死（經過擊殺結算）。
func _kill_crawler(battle: Battle, position: Vector2) -> void:
	var enemies: EnemyManager = battle.enemies
	var index: int = enemies.spawn(enemies.type_index_of("mob_t_crawler"), position)
	battle.hits.strike(enemies, index, 1000.0, "test")
	battle._resolve_hits()
	battle.hits.clear()


func _mud(battle: Battle) -> MudPools:
	return battle.death_fire.mud


func test_trait_expands_to_slow_pool() -> void:
	var crawler: Dictionary = _monsters()[1]
	var pool: Dictionary = crawler[MonsterAbilities.KEY_SLOW_POOL]
	assert_almost_eq(float(pool["radius"]), RADIUS, EPSILON)
	assert_almost_eq(float(pool["player_speed_factor"]), FACTOR, EPSILON)
	assert_true(bool(pool["counts_as_puddle"]), "算水坑")
	assert_false(_monsters()[0].has(MonsterAbilities.KEY_SLOW_POOL), "沒有特性的怪沒有泥坑")


func test_only_kills_leave_pools() -> void:
	var battle: Battle = _battle()
	assert_not_null(battle.death_fire, "有泥坑的怪：建立 DeathFire")
	assert_not_null(_mud(battle), "有泥坑")
	assert_eq(battle.enemies.mud_pools, _mud(battle), "交給 EnemyManager")
	var enemies: EnemyManager = battle.enemies
	var plain: int = enemies.spawn(enemies.type_index_of("mob_t_plain"), Vector2(5.0, 0.0))
	battle.hits.strike(enemies, plain, 1000.0, "test")
	battle._resolve_hits()
	battle.hits.clear()
	assert_eq(_mud(battle).live_count(), 0, "沒有特性的怪不留")
	var gone: int = enemies.spawn(enemies.type_index_of("mob_t_crawler"), Vector2(6.0, 0.0))
	enemies.despawn(gone)
	enemies.step(DELTA, Vector2.ZERO, 0.45)
	assert_eq(_mud(battle).live_count(), 0, "回收（不是擊殺）不留")
	_kill_crawler(battle, Vector2(7.0, 1.0))
	assert_eq(_mud(battle).live_count(), 1, "打死灰泥留下一灘")
	assert_eq(_mud(battle).centers[0], Vector2(7.0, 1.0), "留在死亡位置")
	assert_almost_eq(_mud(battle).radii[0], RADIUS, EPSILON)


func test_no_trait_no_pools() -> void:
	var battle: Battle = Battle.new(
		ArenaMap.from_layout(
			{
				"bounds": {"min": [-20.0, -20.0], "max": [20.0, 20.0]},
				"cell_size": 1.0,
				"spawn": [0.0, 0.0],
				"obstacles": []
			}
		),
		GameData.get_class_data("swordsman"),
		[_monsters()[0]] as Array[Dictionary],
		GameData.balance,
		Rng.new(3),
		GameData.skills
	)
	assert_null(battle.death_fire, "沒有餘燼也沒有泥坑：不建立")
	assert_null(battle.enemies.mud_pools)


func test_player_is_slowed_and_recovers_after_linger() -> void:
	var battle: Battle = _battle()
	_kill_crawler(battle, battle.motor.position)
	battle.move_player(Vector2.ZERO, DELTA)
	assert_almost_eq(battle.motor.speed_scale, FACTOR, EPSILON, "站在泥坑裡 ×0.65")
	battle.motor.position = FAR
	battle.move_player(Vector2.ZERO, DELTA)
	assert_almost_eq(battle.motor.speed_scale, FACTOR, EPSILON, "剛離開：還在 linger 內")
	var waited: float = 0.0
	while battle.motor.speed_scale < 1.0 - EPSILON and waited < 2.0:
		battle.enemies.step(DELTA, FAR, 0.45)
		waited += DELTA
		battle.move_player(Vector2.ZERO, DELTA)
	assert_almost_eq(battle.motor.speed_scale, 1.0, EPSILON, "linger 後恢復")
	assert_between(waited, LINGER - 2.0 * DELTA, LINGER + 2.0 * DELTA, "約 0.3 秒（%.3f）" % waited)


func test_walking_speed_drops_but_dash_distance_does_not() -> void:
	var battle: Battle = _battle()
	var start: Vector2 = battle.motor.position
	_kill_crawler(battle, start)
	var speed: float = battle.motor.move_speed
	battle.move_player(Vector2(1.0, 0.0), 0.1)
	assert_almost_eq(battle.motor.position.x - start.x, speed * FACTOR * 0.1, 0.01, "走路的距離 × 0.65")
	if battle.motor.dodge_kind.is_empty():
		pending("這個職業沒有閃避")
		return
	var before: Vector2 = battle.motor.position
	assert_eq(battle.move_player(Vector2(-1.0, 0.0), 0.0, true), PlayerMotor.DodgeResult.OK)
	var steps: int = 0
	while battle.motor.is_dashing() and steps < 600:
		battle.move_player(Vector2.ZERO, DELTA)
		steps += 1
	var travelled: float = before.distance_to(battle.motor.position)
	assert_almost_eq(travelled, battle.motor.dodge_distance, 0.05, "閃避距離不打折")


func test_cap_reuses_the_oldest() -> void:
	var battle: Battle = _battle()
	for k: int in MAX_POOLS + 1:
		_kill_crawler(battle, Vector2(10.0 * k - 20.0, -30.0))
	var mud: MudPools = _mud(battle)
	assert_eq(mud.capacity(), MAX_POOLS, "格位數 = max_pools")
	assert_eq(mud.live_count(), MAX_POOLS, "最多 max_pools 灘")
	assert_eq(mud.total_dropped, MAX_POOLS + 1)
	assert_eq(mud.centers[0], Vector2(10.0 * MAX_POOLS - 20.0, -30.0), "第 5 灘蓋掉最舊的第 1 灘")
	assert_eq(mud.centers[1], Vector2(-10.0, -30.0), "第 2 灘還在")
	assert_false(mud.in_puddle(Vector2(-20.0, -30.0)), "被蓋掉的第 1 灘不再算水坑")
	assert_true(mud.in_puddle(Vector2(10.0 * MAX_POOLS - 20.0, -30.0)), "第 5 灘算水坑")


func test_grid_matches_brute_force() -> void:
	# 隨機丟泥坑（含蓋掉最舊的、跨格、負座標）並推進時間（含到期），格子查詢和逐灘比對要一致。
	var battle: Battle = _battle()
	var mud: MudPools = _mud(battle)
	var crawler: int = battle.enemies.type_index_of("mob_t_crawler")
	var rng: Rng = Rng.new(17)
	var mismatches: int = 0
	for round_index: int in 40:
		mud.drop(crawler, Vector2(rng.randf_range(-12.0, 12.0), rng.randf_range(-12.0, 12.0)))
		mud.step(rng.randf_range(0.0, 0.4))
		for k: int in 60:
			var point: Vector2 = Vector2(rng.randf_range(-15.0, 15.0), rng.randf_range(-15.0, 15.0))
			var brute: bool = false
			for slot: int in mud.capacity():
				if (
					mud.remaining[slot] > 0.0
					and point.distance_to(mud.centers[slot]) <= mud.radii[slot]
				):
					brute = true
			if mud.in_puddle(point) != brute:
				mismatches += 1
	assert_eq(mismatches, 0, "格子查詢和逐灘比對一致")


func test_pools_expire() -> void:
	var battle: Battle = _battle()
	_kill_crawler(battle, Vector2(10.0, 0.0))
	var mud: MudPools = _mud(battle)
	var elapsed: float = 0.0
	while mud.live_count() > 0 and elapsed < 10.0:
		battle.enemies.step(DELTA, Vector2.ZERO, 0.45)
		elapsed += DELTA
	assert_between(elapsed, DURATION - DELTA, DURATION + DELTA, "3 秒後消失（%.3f）" % elapsed)
	assert_false(mud.in_puddle(Vector2(10.0, 0.0)), "消失後不算水坑")


func test_pool_counts_as_puddle_for_haste() -> void:
	var battle: Battle = _battle()
	var enemies: EnemyManager = battle.enemies
	var spot: Vector2 = Vector2(10.0, 0.0)
	var crawler: int = enemies.spawn(enemies.type_index_of("mob_t_crawler"), spot)
	var type_index: int = enemies.types[crawler]
	assert_almost_eq(enemies._terrain_factor(crawler, type_index, spot), 1.0, EPSILON, "沒有泥坑")
	_kill_crawler(battle, spot)
	crawler = enemies.spawn(enemies.type_index_of("mob_t_crawler"), spot)
	assert_almost_eq(
		enemies._terrain_factor(crawler, type_index, spot), HASTE, EPSILON, "在泥坑裡 × 水坑提速"
	)
	assert_almost_eq(
		enemies._terrain_factor(crawler, type_index, spot + Vector2(5.0, 0.0)),
		1.0,
		EPSILON,
		"泥坑外不提速"
	)


func test_clearing_the_field_removes_pools() -> void:
	var battle: Battle = _battle()
	_kill_crawler(battle, battle.motor.position)
	battle.move_player(Vector2.ZERO, DELTA)
	VictoryLap.clear_field(battle)
	assert_eq(_mud(battle).live_count(), 0, "清場拿掉泥坑")
	battle.move_player(Vector2.ZERO, DELTA)
	assert_almost_eq(battle.motor.speed_scale, 1.0, EPSILON, "清場後不再減速（linger 也清掉）")


func test_enemy_speed_curve_caps_after_difficulty() -> void:
	var manager: EnemyManager = _battle().enemies
	var plain: int = manager.type_index_of("mob_t_plain")
	var crawler: int = manager.type_index_of("mob_t_crawler")
	manager.type_speed[plain] = 5.6
	manager.type_speed[crawler] = 2.4
	manager.scale_types(1.0, 1.0, 1.5, {"type": "soft_cap", "threshold": 6.2, "cap": 7.5})
	var over: float = 5.6 * 1.5 - 6.2
	var expected: float = 6.2 + 1.3 * over / (1.3 + over)
	assert_almost_eq(manager.type_speed[plain], expected, EPSILON, "超過門檻的部分遞減")
	assert_lt(manager.type_speed[plain], 7.5, "不超過上限")
	assert_almost_eq(manager.type_speed[crawler], 3.6, EPSILON, "門檻以下照乘")
	var linear: EnemyManager = _battle().enemies
	linear.type_speed[plain] = 5.6
	linear.scale_types(1.0, 1.0, 1.5)
	assert_almost_eq(linear.type_speed[plain], 8.4, EPSILON, "沒有曲線 = 不限")


func test_live_data_caps_fast_mobs_at_full_slider() -> void:
	use_live_data()
	var curve: Dictionary = GameData.get_balance_section("curves").get("enemy_speed", {})
	assert_false(curve.is_empty(), "curves.enemy_speed 有設定")
	var settings: DifficultySettings = DifficultySettings.new(
		GameData.get_balance_section("difficulty")
	)
	settings.set_position(DifficultySettings.ENEMY_SPEED, 1.0)
	var map_id: String = "map_ashen_marches"
	var map_data: Dictionary = GameData.get_map(map_id)
	var battle: Battle = Battle.new(
		ArenaMap.from_layout(map_data.get("layout", {})),
		GameData.get_class_data("swordsman"),
		GameData.map_monsters(map_id),
		GameData.balance,
		Rng.new(5),
		GameData.skills
	)
	battle.director = SpawnDirector.new(battle, map_data, GameData.balance, settings)
	var raven: int = battle.enemies.type_index_of("mob_raven")
	var crawler: int = battle.enemies.type_index_of("mob_mud_crawler")
	var cap: float = float(curve.get("cap", 0.0))
	assert_lt(battle.enemies.type_speed[raven], cap, "渡鴉滑桿全開也不超過上限")
	assert_gt(battle.enemies.type_speed[raven], 5.6, "仍比基礎速度快")
	var full: float = settings.multiplier(DifficultySettings.ENEMY_SPEED)
	assert_almost_eq(battle.enemies.type_speed[crawler], 2.4 * full, EPSILON, "慢的怪照滑桿倍率")
