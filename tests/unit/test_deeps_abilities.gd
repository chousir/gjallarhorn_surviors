extends "res://tests/fixtures/baseline_test.gd"
## 廢棄礦坑的新怪物技能（SX-24）：堅甲（受到的傷害打折）、鑽地（地下打不到、加速，靠近才鑽出來）、
## 隱形（打不到，靠近或時間到現身）、餘燼（死後留火）。
## 技能庫與怪物寫在測試裡（不跟著資料檔的數值改），用空曠的地圖與單隻怪。

const DELTA: float = 1.0 / 60.0
const PLAYER_RADIUS: float = 0.45
const EPSILON: float = 0.001
const LIBRARY: Array = [
	{"id": "chase", "name": "追擊", "kind": "move", "params": {}},
	{
		"id": "burrow",
		"name": "鑽地",
		"kind": "move",
		"params": {"surface_distance": 4.0, "speed_multiplier": 2.0, "surface_time": 3.0}
	},
	{"id": "armored", "name": "堅甲", "kind": "trait", "params": {"reduction": 0.5}},
	{
		"id": "burning_remains",
		"name": "餘燼",
		"kind": "trait",
		"params":
		{
			"radius": 1.5,
			"windup": 0.5,
			"duration": 4.0,
			"damage": 6.0,
			"element": "fire",
			"status": "burn"
		}
	},
	{
		"id": "stealth",
		"name": "隱形",
		"kind": "trait",
		"params": {"reveal_distance": 5.0, "max_time": 6.0}
	},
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


func _monsters() -> Array[Dictionary]:
	var raw: Array[Dictionary] = [
		BASE.merged({"id": "mob_t_plain"}),
		BASE.merged({"id": "mob_t_beetle", "traits": ["armored"]}),
		BASE.merged({"id": "mob_t_worm", "move": "burrow"}),
		BASE.merged({"id": "mob_t_shade", "traits": ["stealth"]}),
		BASE.merged({"id": "mob_t_slag", "traits": ["burning_remains"]}),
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


func _open_map() -> ArenaMap:
	return (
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


func _manager() -> EnemyManager:
	return EnemyManager.new(
		_open_map(),
		_monsters(),
		GameData.get_balance_section("enemies"),
		GameData.get_balance_section("statuses")
	)


func _visible(manager: EnemyManager, index: int) -> bool:
	return manager.query_circle(manager.positions[index], 0.1).has(index)


func test_traits_expand_to_fields() -> void:
	var monsters: Array[Dictionary] = _monsters()
	assert_almost_eq(float(monsters[0]["damage_taken"]), 1.0, EPSILON, "沒有堅甲 = 1")
	assert_almost_eq(float(monsters[1]["damage_taken"]), 0.5, EPSILON, "堅甲 0.5 → 受到一半")
	assert_almost_eq(float(monsters[3]["stealth_reveal"]), 5.0, EPSILON)
	assert_almost_eq(float(monsters[3]["stealth_time"]), 6.0, EPSILON)
	var pool: Dictionary = monsters[4]["death_pool"]
	assert_almost_eq(float(pool["damage"]), 6.0, EPSILON)
	assert_eq(str(pool["element"]), "fire")
	assert_eq(str(pool["status"]), "burn")
	assert_false(pool.has("id"))


func test_armored_takes_reduced_damage() -> void:
	var manager: EnemyManager = _manager()
	var plain: int = manager.spawn(manager.type_index_of("mob_t_plain"), Vector2(10.0, 0.0))
	var beetle: int = manager.spawn(manager.type_index_of("mob_t_beetle"), Vector2(-10.0, 0.0))
	var log: HitLog = HitLog.new()
	log.strike(manager, plain, 40.0, "test")
	log.strike(manager, beetle, 40.0, "test")
	assert_almost_eq(manager.hp[plain], 60.0, EPSILON, "一般怪扣 40")
	assert_almost_eq(manager.hp[beetle], 80.0, EPSILON, "堅甲扣 20")
	assert_almost_eq(log.amounts[1], 20.0, EPSILON, "記錄的是實際傷害")


func test_burrow_hides_far_away_and_surfaces_near_the_player() -> void:
	var manager: EnemyManager = _manager()
	var abilities: EnemyAbilities = manager.abilities
	var worm: int = manager.spawn(manager.type_index_of("mob_t_worm"), Vector2(20.0, 0.0))
	var player: Vector2 = Vector2.ZERO
	manager.step(DELTA, player, PLAYER_RADIUS)
	manager.step(DELTA, player, PLAYER_RADIUS)
	assert_eq(abilities.hidden[worm], 1, "離玩家遠：鑽進地下")
	assert_false(_visible(manager, worm), "地下：範圍查詢找不到")
	var before: Vector2 = manager.positions[worm]
	manager.step(DELTA, player, PLAYER_RADIUS)
	var speed: float = manager.positions[worm].distance_to(before) / DELTA
	assert_almost_eq(speed, 4.0, 0.05, "地下 2 倍速")
	var surfaced_at: float = -1.0
	for k: int in 600:
		manager.step(DELTA, player, PLAYER_RADIUS)
		if abilities.hidden[worm] == 0:
			surfaced_at = manager.positions[worm].distance_to(player)
			break
	assert_between(surfaced_at, 3.5, 4.0, "到 4 以內鑽出來（%.2f）" % surfaced_at)
	manager.step(DELTA, player, PLAYER_RADIUS)
	assert_true(_visible(manager, worm), "鑽出來後打得到")
	# 玩家跑遠：鑽出來後至少待 3 秒才再鑽下去。
	var far: Vector2 = Vector2(-40.0, 0.0)
	var stayed: float = 0.0
	while abilities.hidden[worm] == 0 and stayed < 10.0:
		manager.step(DELTA, far, PLAYER_RADIUS)
		stayed += DELTA
	assert_between(stayed, 2.9, 3.2, "待滿 3 秒才再鑽下去（%.2f）" % stayed)


func test_hidden_mobs_do_not_attack() -> void:
	# 現身距離比貼身還近的隱形怪：貼在玩家身邊仍然隱形，不攻擊；現身後才打。
	var manager: EnemyManager = _manager()
	var abilities: EnemyAbilities = manager.abilities
	var type_index: int = manager.type_index_of("mob_t_shade")
	abilities.type_stealth_reveal[type_index] = 0.01
	var shade: int = manager.spawn(type_index, Vector2(0.9, 0.0))
	for k: int in 60:
		manager.step(DELTA, Vector2.ZERO, PLAYER_RADIUS)
	assert_eq(abilities.hidden[shade], 1, "還在隱形")
	assert_eq(manager.total_hits, 0, "隱形中不攻擊")
	abilities.hidden[shade] = 0
	abilities.conceal_timers[shade] = 0.0
	for k: int in 60:
		manager.step(DELTA, Vector2.ZERO, PLAYER_RADIUS)
	assert_gt(manager.total_hits, 0, "現身後會攻擊")


func test_stealth_reveals_near_the_player_or_after_time() -> void:
	var manager: EnemyManager = _manager()
	var abilities: EnemyAbilities = manager.abilities
	var type_index: int = manager.type_index_of("mob_t_shade")
	var near: int = manager.spawn(type_index, Vector2(12.0, 0.0))
	var player: Vector2 = Vector2.ZERO
	manager.step(DELTA, player, PLAYER_RADIUS)
	assert_eq(abilities.hidden[near], 1, "生成後隱形")
	assert_false(_visible(manager, near), "隱形：範圍查詢找不到")
	var revealed_at: float = -1.0
	for k: int in 600:
		manager.step(DELTA, player, PLAYER_RADIUS)
		if abilities.hidden[near] == 0:
			revealed_at = manager.positions[near].distance_to(player)
			break
	assert_between(revealed_at, 4.5, 5.0, "到 5 以內現身（%.2f）" % revealed_at)
	for k: int in 120:
		manager.step(DELTA, Vector2(-40.0, 0.0), PLAYER_RADIUS)
	assert_eq(abilities.hidden[near], 0, "現身後不再隱形")
	# 站著不動的（移速 0）：6 秒後現身。
	manager.clear()
	manager.type_speed[type_index] = 0.0
	var still: int = manager.spawn(type_index, Vector2(30.0, 0.0))
	var waited: float = 0.0
	manager.step(DELTA, player, PLAYER_RADIUS)
	while abilities.hidden[still] != 0 and waited < 10.0:
		manager.step(DELTA, player, PLAYER_RADIUS)
		waited += DELTA
	assert_between(waited, 5.9, 6.1, "最多隱形 6 秒（%.2f）" % waited)


func test_burning_remains_leaves_fire_on_death() -> void:
	# 持續傷害的間隔（player_statuses.tick）在快照之後才加，用現行資料。
	use_live_data()
	var battle: Battle = Battle.new(
		_open_map(),
		GameData.get_class_data("swordsman"),
		_monsters(),
		GameData.balance,
		Rng.new(5),
		GameData.skills
	)
	battle.combat_enabled = false
	assert_not_null(battle.death_fire, "有餘燼的怪：建立 DeathFire")
	var enemies: EnemyManager = battle.enemies
	var plain: int = enemies.spawn(enemies.type_index_of("mob_t_plain"), Vector2(8.0, 0.0))
	enemies.damage_scale = 2.0
	var slag: int = enemies.spawn(enemies.type_index_of("mob_t_slag"), Vector2(0.5, 0.0))
	enemies.damage_scale = 1.0
	enemies.type_speed.fill(0.0)
	battle.hits.strike(enemies, plain, 1000.0, "test")
	battle.hits.strike(enemies, slag, 1000.0, "test")
	battle._resolve_hits()
	assert_eq(battle.death_fire.total_dropped, 1, "只有餘燼的怪留下火")
	var fire: HazardField.Hazard = battle.hazards.hazards[battle.hazards.hazards.size() - 1]
	var tick: float = battle.player_statuses.tick
	assert_almost_eq(fire.persist, 4.0, EPSILON, "持續 4 秒")
	assert_almost_eq(fire.tick_damage, 6.0 * 2.0 * tick, EPSILON, "每秒 6 × 生成時的傷害倍率 2")
	assert_eq(fire.element, "fire")
	assert_eq(fire.status, "burn")
	assert_eq(fire.damage, 0.0, "落下的那一下不扣血（預警後才開始燒）")
	var source: int = battle.damage_taken.source_id("mob_t_slag", DeathFire.ABILITY_ID)
	assert_eq(fire.source, source, "受傷統計記在那種怪・餘燼")
	# 玩家站在火裡 2 秒：有受傷紀錄。
	var hp_before: float = battle.run.hp
	for k: int in 120:
		battle.step(DELTA, ViewFrame.from_rect(Rect2(-24.0, -14.0, 48.0, 28.0)))
	assert_gt(battle.damage_taken.hit_counts[source], 0, "站在火裡會被燒")
	assert_lt(battle.run.hp, hp_before)
