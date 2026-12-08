extends GutTest
## 尼達維勒深淵的一整局（SV-12、D-04）：現行資料（凍結快照沒有礦坑的怪）、固定種子，玩家站在出生點、
## 不攻擊、不受傷，每 5 秒把一般怪全部打死（模擬清怪），headless 跑到 14:30。驗證：
## - 頭目在 2:30／5:00／7:30／10:00、災主德瓦林執念在 14:00 登場：室內的頭目生在畫面外更遠
##   （boss_extra_margin），抽不到位置時下一步再試，所以允許晚 ARRIVAL_TOLERANCE 秒（每次的實際延遲
##   印在測試輸出）。
## - 6 種一般怪都生過；鑽地真的發生過（有怪在地下）；有堅甲的怪生過（受到的傷害打折）。
## - 災主登場後場上的頭目與災主都在可走的地方（沒有卡進岩壁）。

const MAP_ID: String = "map_nidavellir_deeps"
const SEED: int = 20261126
const DELTA: float = 1.0 / 30.0
const RUN_SECONDS: float = 870.0
const CULL_INTERVAL: float = 5.0
const ARRIVAL_TOLERANCE: float = 0.5

var _map_data: Dictionary
var _battle: Battle
var _arrivals: Dictionary[String, float] = {}
var _spawned_types: Dictionary[String, bool] = {}
var _saw_burrowed: bool = false
var _saw_armored: bool = false


func before_all() -> void:
	_map_data = GameData.get_map(MAP_ID)
	var map: ArenaMap = ArenaMap.from_layout(_map_data.get("layout", {}))
	_battle = Battle.new(
		map,
		GameData.get_class_data("swordsman"),
		GameData.map_monsters(MAP_ID),
		GameData.balance,
		Rng.new(SEED),
		GameData.skills
	)
	_battle.combat_enabled = false
	_battle.player_damage_enabled = false
	_battle.director = SpawnDirector.new(_battle, _map_data, GameData.balance)
	_run()


func _run() -> void:
	var director: SpawnDirector = _battle.director
	var enemies: EnemyManager = _battle.enemies
	var burrow: int = EnemyAbilities.MOVE_BURROW
	var view_half: Vector2 = ViewFrame.half_from(GameData.get_balance_section("camera"))
	for step: int in roundi(RUN_SECONDS / DELTA):
		_battle.step(DELTA, ViewFrame.around(_battle.motor.position, view_half))
		for boss: BossController in director.bosses:
			if not _arrivals.has(boss.monster_id):
				_arrivals[boss.monster_id] = director.elapsed
		for index: int in enemies.count:
			var type_index: int = enemies.types[index]
			_spawned_types[enemies.type_ids[type_index]] = true
			if enemies.type_damage_taken[type_index] < 1.0:
				_saw_armored = true
			if enemies.abilities.hidden[index] != 0:
				assert_eq(enemies.abilities.type_move[type_index], burrow, "礦坑只有鑽地會藏起來")
				_saw_burrowed = true
		if step % roundi(CULL_INTERVAL / DELTA) == 0:
			for index: int in enemies.count:
				if enemies.type_rank[enemies.types[index]] == EnemyManager.RANK_NORMAL:
					enemies.damage(index, 1.0e9)


func test_bosses_arrive_on_time() -> void:
	for entry: Variant in _map_data.get("bosses", []):
		var boss: Dictionary = entry
		var boss_id: String = str(boss["id"])
		var scheduled: float = float(boss["time"])
		var arrived: float = float(_arrivals.get(boss_id, -1.0))
		gut.p("%s：表訂 %.0f 秒，登場 %.3f 秒（晚 %.3f）" % [boss_id, scheduled, arrived, arrived - scheduled])
		assert_true(_arrivals.has(boss_id), "%s 有登場" % boss_id)
		assert_between(arrived, scheduled, scheduled + ARRIVAL_TOLERANCE, "%s 準時登場" % boss_id)
	assert_between(float(_arrivals.get("boss_dvalinn_shade", -1.0)), 840.0, 840.5, "災主 14:00")


func test_all_mobs_spawn_and_special_moves_happen() -> void:
	for monster_id: Variant in _map_data.get("monsters", []):
		assert_true(_spawned_types.has(str(monster_id)), "%s 有生成" % monster_id)
	assert_true(_saw_burrowed, "有熔岩噴吐蟲鑽在地下")
	assert_true(_saw_armored, "有堅甲的怪（熔渣甲蟲、廢鐵盾衛）")


func test_bosses_stand_on_open_ground() -> void:
	var enemies: EnemyManager = _battle.enemies
	assert_gt(_battle.director.bosses.size(), 0, "場上有頭目或災主")
	for boss: BossController in _battle.director.bosses:
		var index: int = boss.index_in(enemies)
		if index < 0:
			continue
		var position: Vector2 = enemies.positions[index]
		var radius: float = minf(enemies.radii[index], enemies.boss_wall_radius)
		assert_false(
			_battle.map.overlaps_circle(position, radius * 0.9),
			"%s 不在岩壁裡（%s）" % [boss.monster_id, position]
		)
