extends "res://tests/fixtures/baseline_test.gd"
## 怪物強度與災主戰（SX-19；03-formulas.md 第 19 節）：
## 傷害隨時間成長（接觸、射箭；頭目與災主不吃）、菁英一批幾隻、菁英經驗倍率、
## 災主戰的清場（頭目優先、不算擊殺）、同時上限與菁英比例、事件停止、菁英改掉碎銀。
## 參數在測試裡指定（不依賴快照的數值），只借用灰燼原野的地形與怪物。

const MAP_ID: String = "map_ashen_marches"
const SEED: int = 808
const DELTA: float = 1.0 / 30.0
## 灰燼原野 bosses 清單裡災主的位置。
const CALAMITY_SLOT: int = 4


## waves 與 balance 各給一份可以改的副本。
func _make(waves_patch: Dictionary, director_patch: Dictionary, loot: bool) -> Battle:
	var map_data: Dictionary = GameData.get_map(MAP_ID).duplicate(true)
	var waves: Dictionary = map_data.get("waves", {})
	waves.merge(waves_patch, true)
	map_data["waves"] = waves
	var balance: Dictionary = GameData.balance.duplicate(true)
	var director: Dictionary = balance.get("director", {})
	director.merge(director_patch, true)
	balance["director"] = director
	var map: ArenaMap = ArenaMap.from_layout(map_data.get("layout", {}))
	var battle: Battle = Battle.new(
		map,
		GameData.get_class_data("swordsman"),
		GameData.map_monsters(MAP_ID),
		balance,
		Rng.new(SEED),
		GameData.skills
	)
	battle.set_item_table(GameData.run_items)
	battle.combat_enabled = false
	battle.player_damage_enabled = false
	battle.loot_enabled = loot
	battle.director = SpawnDirector.new(battle, map_data, balance)
	return battle


func _view(battle: Battle) -> Rect2:
	return (
		ViewFrame
		. around(battle.motor.position, ViewFrame.half_from(GameData.get_balance_section("camera")))
		. aabb()
	)


func _step(battle: Battle) -> void:
	battle.step(DELTA, _view(battle))


func _non_boss_alive(enemies: EnemyManager) -> int:
	var alive: int = 0
	for index: int in enemies.count:
		if (
			enemies.is_alive(index)
			and enemies.type_rank[enemies.types[index]] < EnemyManager.RANK_BOSS
		):
			alive += 1
	return alive


# ---- 傷害隨時間成長 ----


func test_damage_scale_is_fixed_at_spawn_and_skips_bosses() -> void:
	var battle: Battle = _make({"damage_scale": [[0.0, 1.0], [100.0, 2.0]]}, {}, false)
	var director: SpawnDirector = battle.director
	director.spawning_enabled = false
	director.elapsed = 50.0 - DELTA
	_step(battle)
	assert_almost_eq(battle.enemies.damage_scale, 1.5, 1e-3, "50 秒在 ×1 與 ×2 中間")
	var enemies: EnemyManager = battle.enemies
	var draugr: int = enemies.type_index_of("mob_draugr")
	var early: int = enemies.spawn(draugr, Vector2(30.0, 0.0))
	var early_uid: int = enemies.uids[early]
	director.elapsed = 100.0 - DELTA
	_step(battle)
	var late: int = enemies.spawn(draugr, Vector2(-30.0, 0.0))
	assert_almost_eq(enemies.damage_scales[late], 2.0, 1e-3, "100 秒生成的 ×2")
	assert_almost_eq(
		enemies.damage_scales[enemies.index_of_uid(early_uid)], 1.5, 1e-3, "早生成的維持生成時的倍率"
	)
	var boss: int = director.spawn_boss(battle, 0, _view(battle))
	assert_ne(boss, EnemyManager.NONE, "頭目登場")
	assert_almost_eq(enemies.damage_scales[boss], 1.0, 1e-6, "頭目不吃成長")
	assert_almost_eq(enemies.damage_scale, 2.0, 1e-6, "生成頭目後倍率還原")


func test_contact_and_arrow_damage_use_spawn_scale() -> void:
	var battle: Battle = _make({}, {}, false)
	var enemies: EnemyManager = battle.enemies
	var player: Vector2 = battle.motor.position
	enemies.damage_scale = 2.0
	var draugr: int = enemies.type_index_of("mob_draugr")
	enemies.spawn(draugr, player + Vector2(battle.motor.radius + 0.6, 0.0))
	var archer: int = enemies.type_index_of("mob_draugr_archer")
	enemies.spawn(archer, player + Vector2(0.0, 6.0))
	var hit: float = -1.0
	var shot: float = -1.0
	for k: int in 30:
		enemies.step(DELTA, player, battle.motor.radius)
		if hit < 0.0 and not enemies.step_hits.is_empty():
			hit = enemies.step_hits[0]
		if shot < 0.0 and not enemies.step_shot_damage.is_empty():
			shot = enemies.step_shot_damage[0]
	assert_almost_eq(hit, enemies.type_damage[draugr] * 2.0, 1e-4, "接觸傷害 × 生成時的倍率")
	assert_almost_eq(shot, enemies.type_damage[archer] * 2.0, 1e-4, "箭的傷害 × 生成時的倍率")


# ---- 菁英 ----


func test_elite_batches_follow_segment_count() -> void:
	var segments: Array = GameData.get_map(MAP_ID)["waves"]["segments"].duplicate(true)
	for segment: Dictionary in segments:
		segment["elite_count"] = 3
	var battle: Battle = _make({"segments": segments}, {}, true)
	var director: SpawnDirector = battle.director
	director.elapsed = director.next_elite_at - DELTA * 0.5
	var before: float = director.next_elite_at
	_step(battle)
	assert_eq(director.elites_spawned, 3, "一批 3 隻")
	assert_gt(director.next_elite_at, before, "排好下一批")


func test_elite_xp_multiplier() -> void:
	var monsters: Array[Dictionary] = [
		{"id": "mob_a", "rank": "normal", "xp": 2.0, "max_hp": 10.0, "contact_damage": 1.0}
	]
	var roster: Array[Dictionary] = EliteRoster.extend(
		monsters, {"scale": 1.3, "xp_multiplier": 8.0}
	)
	assert_almost_eq(float(roster[1]["xp"]), 16.0, 1e-6, "菁英經驗 = 一般 × 8")
	var plain: Array[Dictionary] = EliteRoster.extend(monsters, {"scale": 1.3})
	assert_almost_eq(float(plain[1]["xp"]), 2.0, 1e-6, "沒寫倍率時照抄")


# ---- 災主戰 ----


func test_calamity_keeps_existing_and_refills_below_cap() -> void:
	var battle: Battle = _make({}, {"calamity": {"max_alive": 5, "elite_share": 0.7}}, true)
	var director: SpawnDirector = battle.director
	director.elapsed = 700.0
	director._boss_spawned.fill(true)
	var enemies: EnemyManager = battle.enemies
	var player: Vector2 = battle.motor.position
	var draugr: int = enemies.type_index_of("mob_draugr")
	var uids: PackedInt32Array = []
	for k: int in 12:
		var index: int = enemies.spawn(draugr, player + Vector2(4.0 + 2.0 * k, 3.0))
		uids.append(enemies.uids[index])
	var king: BossController = director.place_boss(
		battle, "mini_boar_king", player + Vector2(-40.0, 0.0)
	)
	assert_eq(director.spawn_boss(battle, CALAMITY_SLOT, _view(battle)) != EnemyManager.NONE, true)
	assert_true(director.calamity.active, "災主登場 = 進入災主戰")
	assert_eq(_non_boss_alive(enemies), 13, "登場前後隻數不減（12 隻一般怪 + 頭目）")
	for uid: int in uids:
		assert_ne(enemies.index_of_uid(uid), EnemyManager.NONE, "原本的怪都留著")
	assert_ne(king.index_in(enemies), EnemyManager.NONE, "頭目留著")
	assert_eq(battle.run.kills, 0, "沒有擊殺")
	var spawned_before: int = director.spawned_total
	var elites_before: int = director.elites_spawned
	for k: int in roundi(5.0 / DELTA):
		_step(battle)
	assert_lt(director.calamity.room(enemies), 0, "原本的怪還超過上限")
	assert_eq(director.spawned_total, spawned_before, "超過上限時不補一般怪")
	assert_eq(director.elites_spawned, elites_before, "超過上限時不補菁英")
	for k: int in 10:
		var index: int = enemies.index_of_uid(uids[k])
		enemies.damage(index, 1.0e9)
	_step(battle)
	assert_gt(director.calamity.room(enemies), 0, "打倒 10 隻後少於上限（災主的召喚物不算）")
	for k: int in roundi(10.0 / DELTA):
		_step(battle)
		assert_true(director.calamity.room(enemies) >= 0, "補的時候不超過上限")
	assert_gt(
		director.spawned_total + director.elites_spawned, spawned_before + elites_before, "少於上限才補"
	)
	assert_eq(director.calamity.room(enemies), 0, "補到上限")


func test_calamity_caps_spawns_mostly_elites_and_halts_events() -> void:
	var battle: Battle = _make({}, {"calamity": {"max_alive": 30, "elite_share": 0.7}}, true)
	var director: SpawnDirector = battle.director
	director.elapsed = 700.0
	director._boss_spawned.fill(true)
	director.events.warning_active = true
	director.events.defense_active = true
	assert_ne(director.spawn_boss(battle, CALAMITY_SLOT, _view(battle)), EnemyManager.NONE)
	assert_false(director.events.warning_active, "預告中的圍攻潮取消")
	assert_false(director.events.defense_active, "定點防守結束")
	assert_eq(director.events.next_siege_at, INF, "之後沒有圍攻潮")
	var elites_before: int = director.elites_spawned
	var spawned_before: int = director.spawned_total
	var sieges: int = director.events.sieges
	for k: int in roundi(30.0 / DELTA):
		_step(battle)
		assert_true(director.calamity.room(battle.enemies) >= 0, "不超過同時上限")
	var elites: int = director.elites_spawned - elites_before
	var normals: int = director.spawned_total - spawned_before
	gut.p("災主戰 30 秒：菁英 %d、一般 %d" % [elites, normals])
	assert_gte(elites + normals, 25, "補滿到接近上限")
	assert_between(float(elites) / float(elites + normals), 0.45, 0.95, "多為菁英")
	assert_eq(director.events.sieges, sieges, "事件停止")


func test_calamity_elites_drop_silver_instead_of_chests() -> void:
	var battle: Battle = _make({}, {"calamity": {"max_alive": 30, "elite_share": 0.7}}, true)
	var elite: int = battle.enemies.type_elite[battle.enemies.type_index_of("mob_draugr")]
	BattleLoot.drop(battle, Vector2(5.0, 0.0), elite)
	assert_eq(battle.chests.count(), 1, "平時菁英掉寶箱")
	battle.director.calamity.active = true
	var silver_before: int = battle.silver_pickups.total_dropped
	BattleLoot.drop(battle, Vector2(-5.0, 0.0), elite)
	assert_eq(battle.chests.count(), 1, "災主戰期間不掉寶箱")
	assert_gt(battle.silver_pickups.total_dropped, silver_before, "改掉碎銀")
