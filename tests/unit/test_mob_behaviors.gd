extends "res://tests/fixtures/baseline_test.gd"
## 一般怪的行為（02-naming.md 的定位）：灰燼邊疆 6 種（成群、包抄、遠程、重型、水坑提速、飛行）與
## 礦坑熔渣甲蟲的衝撞；跳躍沒有正式怪在用，用測試裡寫的跳躍怪。用空曠的地圖與單隻怪，玩家站著不動。

const DELTA: float = 1.0 / 60.0
const PLAYER_RADIUS: float = 0.45

## 跳躍怪（技能庫的 hop；數值寫在測試裡）。
const HOPPER: Dictionary = {
	"id": "mob_t_hopper",
	"rank": "normal",
	"race": "animal",
	"element": "neutral",
	"move": "hop",
	"max_hp": 45.0,
	"move_speed": 2.4,
	"radius": 0.45,
	"height": 0.8,
	"contact_damage": 4.0,
	"attack_interval": 1.2,
	"attack_range": 0.9,
	"spawn_weight": 0.0,
	"greybox_color": "808080",
	"xp": 1.0,
}

var _monsters: Array[Dictionary] = []


func before_all() -> void:
	super()
	_monsters = GameData.map_monsters("map_ashen_marches")
	_monsters.append(GameData.get_monster("mob_slag_beetle"))
	var library: MonsterAbilities = MonsterAbilities.new(GameData.monster_abilities)
	_monsters.append(library.resolve(HOPPER, {HOPPER["id"]: true}))


func _open_map(obstacles: Array = []) -> ArenaMap:
	return (
		ArenaMap
		. from_layout(
			{
				"bounds": {"min": [-60.0, -60.0], "max": [60.0, 60.0]},
				"cell_size": 1.0,
				"spawn": [0.0, 0.0],
				"obstacles": obstacles,
			}
		)
	)


func _manager(map: ArenaMap = null) -> EnemyManager:
	return EnemyManager.new(
		map if map != null else _open_map(),
		_monsters,
		GameData.get_balance_section("enemies"),
		GameData.get_balance_section("statuses")
	)


func _data(monster_id: String) -> Dictionary:
	return GameData.get_monster(monster_id)


## 展開後的技能資料（第一個 id 相同的）。
func _skill(monster_id: String, skill_id: String) -> Dictionary:
	for entry: Dictionary in _data(monster_id).get("skills", []):
		if str(entry["id"]) == skill_id:
			return entry
	return {}


## 跑 seconds 秒，回傳每一步的移動距離。
func _speeds(
	manager: EnemyManager, index: int, seconds: float, player: Vector2
) -> PackedFloat32Array:
	var result: PackedFloat32Array = []
	for k: int in roundi(seconds / DELTA):
		var before: Vector2 = manager.positions[index]
		manager.step(DELTA, player, PLAYER_RADIUS)
		result.append(manager.positions[index].distance_to(before) / DELTA)
	return result


func test_behaviors_are_read_from_data() -> void:
	var manager: EnemyManager = _manager()
	var abilities: EnemyAbilities = manager.abilities
	# 移動方式、第一格技能、要不要呼叫 behave。
	var expected: Dictionary[String, Array] = {
		"mob_draugr": [EnemyAbilities.MOVE_CHASE, EnemyAbilities.NONE, 0],
		"mob_cinder_hound": [EnemyAbilities.MOVE_FLANK, EnemyAbilities.NONE, 1],
		"mob_ember_thrower": [EnemyAbilities.MOVE_CHASE, EnemyAbilities.SKILL_SHOOT, 1],
		"mob_charwood_walker": [EnemyAbilities.MOVE_CHASE, EnemyAbilities.SKILL_CAST, 1],
		"mob_mud_crawler": [EnemyAbilities.MOVE_CHASE, EnemyAbilities.NONE, 0],
		"mob_raven": [EnemyAbilities.MOVE_FLYING, EnemyAbilities.SKILL_CAST, 1],
		"mob_slag_beetle": [EnemyAbilities.MOVE_CHASE, EnemyAbilities.SKILL_CHARGE, 1],
		"mob_t_hopper": [EnemyAbilities.MOVE_HOP, EnemyAbilities.NONE, 1],
		"mini_pyre_ravager": [EnemyAbilities.MOVE_CHASE, EnemyAbilities.NONE, 1],
	}
	for monster_id: String in expected:
		var type_index: int = manager.type_index_of(monster_id)
		var row: Array = expected[monster_id]
		assert_eq(abilities.type_move[type_index], row[0], "%s 的移動方式" % monster_id)
		assert_eq(
			abilities.type_skills[type_index * EnemyAbilities.MAX_SKILLS],
			row[1],
			"%s 的第一個技能" % monster_id
		)
		assert_eq(abilities.type_active[type_index], row[2], "%s 要不要呼叫 behave" % monster_id)
	assert_eq(
		abilities.type_wall[manager.type_index_of("mini_pyre_ravager")],
		EnemyAbilities.WALL_BIG,
		"頭目用大隻的碰撞"
	)
	assert_almost_eq(
		abilities.type_move_params[
			manager.type_index_of("mob_cinder_hound") * EnemyAbilities.PARAM_STRIDE + 1
		],
		deg_to_rad(50.0),
		1e-5,
		"包抄角度換成弧度"
	)
	# 成群與重型是資料：灰燼屍鬼一次一群、低血量；焦木行者血多、傷害高、慢、不吃擊退。
	var draugr: Dictionary = _data("mob_draugr")
	assert_gte(int(draugr.get("group_size", 1)), 3, "灰燼屍鬼成群")
	var troll: Dictionary = _data("mob_charwood_walker")
	assert_gt(float(troll["max_hp"]), float(draugr["max_hp"]) * 3.0, "焦木行者血量高")
	assert_gt(float(troll["contact_damage"]), float(draugr["contact_damage"]) * 2.0, "傷害高")
	assert_lt(float(troll["move_speed"]), float(draugr["move_speed"]), "慢速")
	assert_true(bool(troll["knockback_immune"]), "不吃擊退")
	var hound: Dictionary = _data("mob_cinder_hound")
	assert_lt(float(_data("mob_raven")["max_hp"]), float(hound["max_hp"]) * 0.5, "渡鴉低血量")
	assert_gt(float(_data("mob_raven")["move_speed"]), float(draugr["move_speed"]) * 1.4, "渡鴉高速")


func test_beetle_stops_then_charges() -> void:
	var manager: EnemyManager = _manager()
	var boar: int = manager.type_index_of("mob_slag_beetle")
	var data: Dictionary = _data("mob_slag_beetle")
	var index: int = manager.spawn(boar, Vector2(9.0, 0.0))
	var speeds: PackedFloat32Array = _speeds(manager, index, 3.0, Vector2.ZERO)
	var walk: float = float(data["move_speed"])
	var charge: Dictionary = _skill("mob_slag_beetle", "charge")
	var dash: float = walk * float(charge["speed_multiplier"])
	var stopped: int = 0
	var dashing: int = 0
	for speed: float in speeds:
		if speed < 0.05:
			stopped += 1
		elif speed > walk * 2.0:
			dashing += 1
	gut.p(
		(
			"熔渣甲蟲：停頓 %d 步、衝刺 %d 步（最快 %.1f／衝刺 %.1f）"
			% [stopped, dashing, speeds[speeds.size() - 1], dash]
		)
	)
	assert_gte(stopped, roundi(float(charge["windup"]) / DELTA) - 2, "衝撞前停頓")
	assert_gt(dashing, 5, "然後衝刺（速度 > 走路的 2 倍）")
	var hit: bool = false
	for k: int in 120:
		manager.step(DELTA, Vector2.ZERO, PLAYER_RADIUS)
		hit = hit or not manager.step_hits.is_empty()
	assert_true(hit, "衝到玩家身邊會攻擊")


func test_hopper_hops_with_pauses() -> void:
	var manager: EnemyManager = _manager()
	var index: int = manager.spawn(manager.type_index_of("mob_t_hopper"), Vector2(30.0, 0.0))
	var speeds: PackedFloat32Array = _speeds(manager, index, 4.0, Vector2.ZERO)
	var paused: int = 0
	var fast: int = 0
	var total: float = 0.0
	for speed: float in speeds:
		total += speed * DELTA
		if speed < 0.05:
			paused += 1
		elif speed > float(HOPPER["move_speed"]) * 2.0:
			fast += 1
	gut.p("跳躍怪 4 秒：停 %d 步、跳 %d 步、走了 %.1f" % [paused, fast, total])
	assert_gt(paused, speeds.size() / 2, "大部分時間停著")
	assert_gt(fast, 20, "跳的時候很快")
	assert_between(total, 6.0, 12.0, "平均速度和一般怪接近")


func test_raven_flies_over_obstacles() -> void:
	var wall: Array = [{"shape": "box", "center": [10.0, 0.0], "size": [2.0, 30.0], "height": 3.0}]
	var manager: EnemyManager = _manager(_open_map(wall))
	var raven: int = manager.spawn(manager.type_index_of("mob_raven"), Vector2(20.0, 0.0))
	var draugr: int = manager.spawn(manager.type_index_of("mob_draugr"), Vector2(20.0, 3.0))
	var raven_uid: int = manager.uids[raven]
	var draugr_uid: int = manager.uids[draugr]
	var crossed_inside: bool = false
	for k: int in 180:
		manager.step(DELTA, Vector2.ZERO, PLAYER_RADIUS)
		var at: Vector2 = manager.positions[manager.index_of_uid(raven_uid)]
		crossed_inside = crossed_inside or absf(at.x - 10.0) < 1.0
	var raven_at: Vector2 = manager.positions[manager.index_of_uid(raven_uid)]
	var draugr_at: Vector2 = manager.positions[manager.index_of_uid(draugr_uid)]
	assert_true(crossed_inside, "渡鴉直接飛過牆")
	assert_lt(raven_at.x, 9.0, "3 秒後已在牆的這一邊")
	assert_gt(draugr_at.x, 10.0, "灰燼屍鬼還在繞牆")


func test_archer_keeps_distance_and_shoots() -> void:
	var manager: EnemyManager = _manager()
	var archer: int = manager.type_index_of("mob_ember_thrower")
	var index: int = manager.spawn(archer, Vector2(12.0, 0.0))
	var shots: int = 0
	for k: int in 600:
		manager.step(DELTA, Vector2.ZERO, PLAYER_RADIUS)
		shots += manager.step_shots.size()
		assert_eq(manager.step_hits.size(), 0, "遠程怪不近戰")
	var gap: float = manager.positions[index].length() - PLAYER_RADIUS - manager.radii[index]
	gut.p("投擲者停在距離 %.2f、10 秒射了 %d 箭" % [gap, shots])
	var shoot: Dictionary = _skill("mob_ember_thrower", "shoot")
	assert_between(gap, float(shoot["keep_distance"]) - 0.5, float(shoot["range"]), "停在保持距離")
	assert_between(shots, 3, 5, "每 2.5 秒一箭")
	# 玩家靠過去：太近就後退。
	var player: Vector2 = manager.positions[index] - Vector2(2.5, 0.0)
	var before: float = manager.positions[index].distance_to(player)
	for k: int in 30:
		manager.step(DELTA, player, PLAYER_RADIUS)
	assert_gt(manager.positions[index].distance_to(player), before + 0.5, "太近時後退")


func test_archer_arrows_hit_the_player_through_battle() -> void:
	var map: ArenaMap = _open_map()
	var battle: Battle = Battle.new(
		map,
		GameData.get_class_data("swordsman"),
		_monsters,
		GameData.balance,
		Rng.new(3),
		GameData.skills
	)
	battle.combat_enabled = false
	battle.spawner.enabled = false
	battle.enemies.spawn(battle.enemies.type_index_of("mob_ember_thrower"), Vector2(12.0, 0.0))
	var start: float = battle.run.hp
	var lowest: float = start
	for k: int in 360:
		battle.step(DELTA, ViewFrame.from_rect(Rect2(-30.0, -20.0, 60.0, 40.0)))
		lowest = minf(lowest, battle.run.hp)
	gut.p(
		(
			"6 秒：發射 %d、命中 %d、HP %.0f → %.0f"
			% [battle.hostile.total_fired, battle.hostile.total_hits, start, battle.run.hp]
		)
	)
	assert_gt(battle.hostile.total_fired, 1, "射出箭")
	assert_gt(battle.hostile.total_hits, 0, "站著不動會被射中")
	assert_lt(lowest, start, "扣血（之後會被自然回復補回來）")


func test_arrow_blocked_by_wall() -> void:
	var map: ArenaMap = _open_map(
		[{"shape": "box", "center": [5.0, 0.0], "size": [1.0, 6.0], "height": 3.0}]
	)
	var shots: HostileProjectiles = HostileProjectiles.new(map, 8)
	shots.fire(Vector2(10.0, 0.0), Vector2(-9.0, 0.0), 0.25, 3.0, 2.0)
	for k: int in 120:
		shots.step(DELTA, Vector2.ZERO, PLAYER_RADIUS)
	assert_eq(shots.total_hits, 0, "被牆擋住")
	assert_eq(shots.count, 0, "消失")


func test_wolves_flank_from_the_sides() -> void:
	var manager: EnemyManager = _manager()
	var wolf: int = manager.type_index_of("mob_cinder_hound")
	var a: int = manager.spawn(wolf, Vector2(30.0, 0.0))
	var b: int = manager.spawn(wolf, Vector2(30.0, 1.5))
	var uid_a: int = manager.uids[a]
	var uid_b: int = manager.uids[b]
	var max_side: PackedFloat32Array = [0.0, 0.0]
	for k: int in 60:
		manager.step(DELTA, Vector2.ZERO, PLAYER_RADIUS)
		max_side[0] = maxf(max_side[0], absf(manager.positions[manager.index_of_uid(uid_a)].y))
		max_side[1] = maxf(
			max_side[1], absf(manager.positions[manager.index_of_uid(uid_b)].y - 1.5)
		)
	var ya: float = manager.positions[manager.index_of_uid(uid_a)].y
	var yb: float = manager.positions[manager.index_of_uid(uid_b)].y
	gut.p("兩隻獵犬 1 秒後的 Z：%.2f、%.2f" % [ya, yb])
	assert_gt(max_side[0], 1.5, "偏離直線往側面繞")
	assert_true(signf(ya) != signf(yb - 1.5) or absf(ya - yb) > 2.0, "兩隻往不同邊（依識別碼奇偶）")
	for k: int in 600:
		manager.step(DELTA, Vector2.ZERO, PLAYER_RADIUS)
	var near: float = manager.positions[manager.index_of_uid(uid_a)].length()
	assert_lt(near, 2.0, "最後還是貼到玩家")


func test_charge_resets_on_relocate_and_moves_with_removal() -> void:
	var manager: EnemyManager = _manager()
	var boar: int = manager.type_index_of("mob_slag_beetle")
	var first: int = manager.spawn(manager.type_index_of("mob_draugr"), Vector2(-20.0, 0.0))
	var index: int = manager.spawn(boar, Vector2(6.0, 0.0))
	manager.step(DELTA, Vector2.ZERO, PLAYER_RADIUS)
	manager.step(DELTA, Vector2.ZERO, PLAYER_RADIUS)
	assert_eq(manager.abilities.phases[index], EnemyAbilities.PHASE_WINDUP, "進入衝撞預備")
	var uid: int = manager.uids[index]
	manager.damage(first, 9999.0)
	manager.step(DELTA, Vector2.ZERO, PLAYER_RADIUS)
	var moved: int = manager.index_of_uid(uid)
	assert_eq(moved, 0, "被搬到空位")
	assert_ne(manager.abilities.phases[moved], EnemyAbilities.PHASE_IDLE, "行為狀態跟著搬")
	manager.relocate(moved, Vector2(40.0, 0.0))
	assert_eq(manager.abilities.phases[moved], EnemyAbilities.PHASE_IDLE, "回收後重設")
