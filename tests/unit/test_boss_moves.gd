extends "res://tests/fixtures/baseline_test.gd"
## 頭目招式的形狀與機制：環（內圈安全、沒有貼身範圍）、落石（玩家腳下一個、其餘排在周圍）、
## 毒池（結算後每 tick 扣一下）、重擊留下毒池、閃離、多波旋轉彈幕、召喚物依種類算上限、
## 頭目的招式表不受一般怪的技能格數限制。
## 新招式在現行的技能庫裡（快照沒有），所以每個測試改讀現行資料；招式的數值都寫在測試裡。

const MAP_ID: String = "map_ashen_marches"
const BODY: String = "mini_pyre_ravager"
const DELTA: float = 1.0 / 60.0
const VIEW: Rect2 = Rect2(-24.0, -14.0, 48.0, 28.0)
const EPSILON: float = 0.001
const CLOSE_REACH: float = 1.2
const TICK: float = 0.5

var _battle: Battle


func before_each() -> void:
	super()
	use_live_data()
	_battle = _open_battle()


func _open_battle() -> Battle:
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
		GameData.map_monsters(MAP_ID),
		GameData.balance,
		Rng.new(11),
		GameData.skills
	)
	battle.combat_enabled = false
	battle.director = SpawnDirector.new(battle, GameData.get_map(MAP_ID), GameData.balance)
	battle.director.events.next_siege_at = INF
	battle.director.next_elite_at = INF
	battle.director._boss_spawned.fill(true)
	battle.director._backlog = -1.0e9
	battle.test_invincible = true
	battle.boss_close_reach = CLOSE_REACH
	battle.player_statuses = PlayerStatuses.new({"tick": TICK, "root_max": 0.6})
	battle.status_table = {}
	battle.stats.block.add_modifier(Modifier.flat(StatIds.EVASION_BONUS, -10.0, "test"))
	return battle


## 放一隻頭目（移速 0），招式照 MonsterAbilities 的寫法。
func _boss(skills: Array, at: Vector2) -> BossController:
	var data: Dictionary = {
		"id": "mini_test_moves", "rank": "miniboss", "attack_cooldown": 1.0, "skills": skills
	}
	var abilities: MonsterAbilities = MonsterAbilities.new(GameData.monster_abilities)
	var resolved: Dictionary = abilities.resolve(data, {"mob_draugr": true, "mob_raven": true})
	assert_eq(abilities.problems, PackedStringArray(), "資料沒有問題")
	var enemies: EnemyManager = _battle.enemies
	var type: int = enemies.type_index_of(BODY)
	enemies.type_speed[type] = 0.0
	var index: int = enemies.spawn(type, at)
	var boss: BossController = BossController.new(enemies, index, resolved, false)
	_battle.director.bosses.append(boss)
	return boss


func _run(seconds: float) -> void:
	for k: int in roundi(seconds / DELTA):
		_battle.step(DELTA, ViewFrame.from_rect(VIEW))


## 跑到頭目開始預備（回傳是否開始了）。
func _until_windup(boss: BossController) -> bool:
	for k: int in roundi(5.0 / DELTA):
		_battle.step(DELTA, ViewFrame.from_rect(VIEW))
		if boss.state == BossController.STATE_WINDUP:
			return true
	return false


func _hits() -> int:
	return _battle.hazards.total_hits + _battle.hostile.total_hits


func test_ring_spares_the_inside_and_has_no_guard() -> void:
	var ring: HazardField.Hazard = HazardField.new().add_ring(Vector2.ZERO, 7.0, 3.0, 1.0, 10.0)
	assert_false(ring.touches(Vector2(2.0, 0.0), 0.45), "內圈裡面安全")
	assert_true(ring.touches(Vector2(2.7, 0.0), 0.45), "身體擦到內緣也算")
	assert_true(ring.touches(Vector2(5.0, 0.0), 0.45), "環上")
	assert_false(ring.touches(Vector2(7.6, 0.0), 0.45), "外面")
	var slam: Dictionary = {
		"id": "slam", "target": "self", "radius": 7.0, "inner_radius": 3.0, "damage": 10.0
	}
	var boss: BossController = _boss([slam], Vector2.ZERO)
	_battle.motor.position = Vector2(1.5, 0.0)
	assert_true(_until_windup(boss), "開始預備")
	assert_eq(_battle.hazards.hazards[0].shape, HazardField.SHAPE_RING, "環形的預警")
	var before: int = _hits()
	_run(2.0)
	assert_eq(_hits() - before, 0, "貼身（在內圈）不會被環打到：環沒有貼身範圍")
	_battle.motor.position = Vector2(5.0, 0.0)
	before = _hits()
	_run(2.5)
	assert_gt(_hits() - before, 0, "站在環上會被打到")


func test_rockfall_one_under_the_player_rest_around() -> void:
	var rockfall: Dictionary = {
		"id": "rockfall", "count": 5.0, "radius": 1.0, "spread": 3.0, "damage": 10.0
	}
	var boss: BossController = _boss([rockfall], Vector2(6.0, 0.0))
	assert_true(_until_windup(boss), "開始預備")
	var hazards: Array[HazardField.Hazard] = _battle.hazards.hazards
	assert_eq(hazards.size(), 5, "5 個圓")
	assert_eq(hazards[0].origin, _battle.motor.position, "第一個在玩家腳下")
	for k: int in range(1, hazards.size()):
		assert_almost_eq(
			hazards[k].origin.distance_to(_battle.motor.position), 3.0, EPSILON, "其餘在周圍 3"
		)
	assert_almost_eq(
		hazards[1].origin.direction_to(_battle.motor.position).dot(Vector2.LEFT),
		1.0,
		EPSILON,
		"第二個在施放者那一側"
	)
	assert_gt(hazards[0].guard_reach, 0.0, "第一個有貼身範圍")
	assert_almost_eq(hazards[1].guard_reach, 0.0, EPSILON, "其他的沒有（貼身時不會一次挨 5 下）")
	var before: int = _hits()
	_run(2.0)
	assert_eq(_hits() - before, 1, "站著不動：挨腳下那一下")


func test_pool_ticks_while_standing_inside() -> void:
	var pool: Dictionary = {
		"id": "pool", "count": 3.0, "radius": 1.0, "spread": 4.0, "damage": 8.0, "duration": 3.0
	}
	var boss: BossController = _boss([pool], Vector2(6.0, 0.0))
	assert_true(_until_windup(boss), "開始預備")
	var pools: Array[HazardField.Hazard] = _battle.hazards.hazards.duplicate()
	var windup: float = pools[0].windup
	assert_almost_eq(pools[0].tick_damage, 8.0 * TICK, EPSILON, "每下 = 每秒傷害 × 間隔")
	var before: int = _hits()
	_run(windup + DELTA)
	assert_eq(_hits() - before, 0, "結算那一刻不扣（毒池沒有落地傷害）")
	_run(1.0)
	assert_eq(_hits() - before, 2, "每 0.5 秒一下")
	assert_true(pools[0].persisting(), "還在持續")
	_battle.motor.position = Vector2(-20.0, 0.0)
	_run(1.0)
	assert_eq(_hits() - before, 2, "離開毒池就不扣")
	_run(2.0)
	for pool_hazard: HazardField.Hazard in pools:
		assert_false(_battle.hazards.hazards.has(pool_hazard), "持續 3 秒後消失")


func test_slam_leaves_pools_and_pool_tick_damage() -> void:
	var slam: Dictionary = {
		"id": "slam",
		"target": "player",
		"radius": 1.5,
		"damage": 30.0,
		"pool_duration": 2.0,
		"pool_damage": 6.0,
	}
	var boss: BossController = _boss([slam], Vector2(8.0, 0.0))
	assert_true(_until_windup(boss), "開始預備")
	var hazard: HazardField.Hazard = _battle.hazards.hazards[0]
	assert_almost_eq(hazard.persist, 2.0, EPSILON, "留下毒池 2 秒")
	assert_almost_eq(hazard.tick_damage, 6.0 * TICK, EPSILON, "每下 = 每秒傷害 × 間隔")
	var before: int = _hits()
	_run(hazard.windup + 2.0 + DELTA * 2.0)
	assert_eq(_hits() - before, 1 + 4, "落地 1 下 + 毒池 4 下")


func test_blink_bursts_then_teleports_away() -> void:
	var blink: Dictionary = {"id": "blink", "radius": 2.5, "damage": 10.0, "distance": 6.0}
	var boss: BossController = _boss([blink], Vector2(2.0, 0.0))
	assert_true(_until_windup(boss), "開始預備")
	var index: int = boss.index_in(_battle.enemies)
	var start: Vector2 = _battle.enemies.positions[index]
	var before: int = _hits()
	for k: int in roundi(3.0 / DELTA):
		_battle.step(DELTA, ViewFrame.from_rect(VIEW))
		if boss.attacks_done >= 1:
			break
	index = boss.index_in(_battle.enemies)
	var end: Vector2 = _battle.enemies.positions[index]
	assert_almost_eq(start.distance_to(end), 6.0, 0.1, "瞬移 6")
	assert_gt(
		end.distance_to(_battle.motor.position), start.distance_to(_battle.motor.position), "離玩家更遠"
	)
	_run(0.5)
	assert_eq(_hits() - before, 1, "原地爆開打中一下")


func test_barrage_waves_rotate() -> void:
	var barrage: Dictionary = {
		"id": "barrage",
		"count": 4.0,
		"damage": 5.0,
		"projectile_speed": 6.0,
		"waves": 3.0,
		"wave_interval": 0.4,
		"rotate_deg": 15.0,
		"windup": 0.5,
	}
	var boss: BossController = _boss([barrage], Vector2(12.0, 12.0))
	assert_true(_until_windup(boss), "開始預備")
	var fired: int = _battle.hostile.total_fired
	_run(0.5 + DELTA * 2.0)
	assert_eq(_battle.hostile.total_fired - fired, 4, "第一波 4 發")
	var first: Vector2 = _battle.hostile.velocities[_battle.hostile.count - 4].normalized()
	_run(0.4)
	assert_eq(_battle.hostile.total_fired - fired, 8, "0.4 秒後第二波")
	var second: Vector2 = _battle.hostile.velocities[_battle.hostile.count - 4].normalized()
	assert_almost_eq(absf(rad_to_deg(first.angle_to(second))), 15.0, 0.1, "第二波轉 15°")
	_run(0.4)
	assert_eq(_battle.hostile.total_fired - fired, 12, "第三波")
	assert_eq(boss.attacks_done, 1, "三波算一招")


func test_summon_cap_is_per_monster() -> void:
	var draugr: Dictionary = {"id": "summon", "monster": "mob_draugr", "count": 2.0, "radius": 2.0}
	var raven: Dictionary = {"id": "summon", "monster": "mob_raven", "count": 2.0, "radius": 2.0}
	var boss: BossController = _boss([draugr, raven], Vector2(6.0, 0.0))
	for k: int in roundi(20.0 / DELTA):
		_battle.step(DELTA, ViewFrame.from_rect(VIEW))
		if boss.attacks_done >= 2:
			break
	assert_eq(boss.alive_summons(_battle.enemies, "mob_draugr"), 2, "屍鬼 2 隻")
	assert_eq(boss.alive_summons(_battle.enemies, "mob_raven"), 2, "屍鬼滿了也能召喚渡鴉")
	assert_eq(boss.alive_summons(_battle.enemies), 4, "合計")


func test_boss_tables_are_not_limited_to_mob_slots() -> void:
	var skills: Array = []
	for k: int in MonsterAbilities.MAX_SKILLS + 1:
		skills.append({"id": "cone"})
	var abilities: MonsterAbilities = MonsterAbilities.new(GameData.monster_abilities)
	abilities.resolve({"id": "mini_many", "rank": "miniboss", "skills": skills}, {})
	assert_eq(abilities.problems, PackedStringArray(), "頭目可以超過一般怪的技能格數")
	abilities.resolve({"id": "mob_many", "rank": "normal", "skills": skills}, {})
	assert_eq(abilities.problems.size(), 1, "一般怪不行")
	var bad: Dictionary = {"id": "slam", "radius": 2.0, "inner_radius": 3.0}
	abilities.resolve({"id": "mini_ring", "rank": "miniboss", "skills": [bad]}, {})
	assert_eq(abilities.problems.size(), 2, "環的內半徑要小於外半徑")
