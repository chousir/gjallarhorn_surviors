extends "res://tests/fixtures/boss_test.gd"
## 怪物輕量機制（SX-41）：火痕（line_charge 留池）、放霧（fog）、加開礦車（carts）、放不了
## 就不選（連續技的步直接算出完）、地圖的霧停用後頭目的霧照常、追擊礦車（追玩家、到期、全場上限、
## 撞到記在施放者的招式名下、不動地圖礦車的亂數）、地圖危險的暫停與恢復（頭目對戰用）、被動特性
## puddle_haste 與 fog_veil。
## 新招與參數只在現行的技能庫（快照在 6J.4 重凍之前沒有），所以每個測試改讀現行資料；
## 招式、霧、礦車的數值都寫在測試裡。

const LIVE_BODY: String = "mini_pyre_ravager"
const TICK: float = 0.5
const PLAYER_RADIUS: float = 0.45
## 地圖的霧：不會自己出現（first_time 很大），淡入淡出 2 秒，玩家身邊 3 公尺看得清。
const FOG_CONFIG: Dictionary = {
	"first_time": 10000.0,
	"interval": [30.0, 40.0],
	"count": [1, 1],
	"radius": [6.0, 6.0],
	"distance": [3.0, 3.0],
	"duration": [20.0, 20.0],
	"fade": 2.0,
	"reveal_radius": 3.0,
}
const MAP_CARTS: Dictionary = {
	"count": 0,
	"speed": 6.0,
	"radius": 0.9,
	"hit_ratio": 0.2,
	"mob_hit_ratio": 0.0,
	"hit_cooldown": 1.0,
	"warn_length": 4.0,
}
const ROCK_CONFIG: Dictionary = {
	"interval": [12.0, 18.0],
	"count": [1, 3],
	"radius": 2.0,
	"windup": 1.5,
	"scatter": 6.0,
	"hit_ratio": 0.2,
	"mob_hit_ratio": 0.0,
}
## 軌道：東西向 x = −39～39（z = 0），x = 1 往 +z 接一條到 z = 8 的支線；格寬 2。
const RAIL_ORIGIN: Vector2 = Vector2(-40.0, -1.0)
const RAIL_TILE: float = 2.0
const JUNCTION: Vector2i = Vector2i(20, 0)
const BRANCH_TOP: Vector2 = Vector2(1.0, 8.0)


## 現行資料的灰燼頭目（快照的 BODY 在現行資料裡沒有）。
func _body() -> String:
	return LIVE_BODY


func before_each() -> void:
	super()
	use_live_data()
	_battle = _open_battle()
	_battle.player_statuses = PlayerStatuses.new({"tick": TICK, "root_max": 0.6})


func _hazards() -> MapHazards:
	if _battle.map_hazards == null:
		var hazards: MapHazards = MapHazards.new()
		hazards.rng = Rng.new(5)
		_battle.map_hazards = hazards
	return _battle.map_hazards


func _with_fog(config: Dictionary = FOG_CONFIG) -> FogPatches:
	var hazards: MapHazards = _hazards()
	hazards.fog = FogPatches.new(config, hazards.rng, _battle.map.bounds)
	_battle.enemies.fog = hazards.fog
	return hazards.fog


func _with_carts() -> GhostCarts:
	var hazards: MapHazards = _hazards()
	hazards.carts = GhostCarts.new(_rails(), MAP_CARTS, hazards.rng)
	hazards.cart_ratio = float(MAP_CARTS["hit_ratio"])
	return hazards.carts


static func _rails() -> RailNetwork:
	var points: PackedVector2Array = []
	for x: int in range(-39, 40, 2):
		points.append(Vector2(x, 0.0))
	for z: int in [2, 4, 6, 8]:
		points.append(Vector2(1.0, z))
	return RailNetwork.from_points(points, RAIL_ORIGIN, RAIL_TILE)


func _fog_cast(extra: Dictionary = {}) -> Dictionary:
	var entry: Dictionary = {
		"id": "fog", "count": 2.0, "radius": 6.0, "spread": 7.0, "duration": 12.0, "cooldown": 30.0
	}
	entry.merge(extra, true)
	return entry


func _carts_cast(extra: Dictionary = {}) -> Dictionary:
	var entry: Dictionary = {
		"id": "carts",
		"count": 1.0,
		"min_distance": 9.5,
		"speed": 7.0,
		"radius": 0.9,
		"lifetime": 100.0,
		"max_extra": 3.0,
		"hit_ratio": 0.25,
		"hit_cooldown": 1.0,
		"cooldown": 0.0,
	}
	entry.merge(extra, true)
	return entry


func _until_state(boss: BossController, state: int, seconds: float = 5.0) -> bool:
	for k: int in roundi(seconds / DELTA):
		_battle.step(DELTA, ViewFrame.from_rect(VIEW))
		if boss.state == state:
			return true
	return false


## 傷害為 0、半徑 radius 的預告圈。
func _marks(radius: float) -> Array[HazardField.Hazard]:
	var found: Array[HazardField.Hazard] = []
	for hazard: HazardField.Hazard in _battle.hazards.hazards:
		if (
			hazard.damage <= 0.0
			and hazard.shape == HazardField.SHAPE_CIRCLE
			and absf(hazard.size.x - radius) < EPSILON
		):
			found.append(hazard)
	return found


# --- 技能庫 ---


func test_library_has_the_new_mechanics() -> void:
	var library: MonsterAbilities = MonsterAbilities.new(GameData.monster_abilities)
	assert_eq(library.problems, PackedStringArray(), "技能庫沒有問題")
	var line: Dictionary = library.find("line_charge").get("params", {})
	assert_eq(float(line.get("pool_duration", -1.0)), 0.0, "火痕預設不留")
	assert_eq(float(line.get("pool_damage", -1.0)), 0.0, "火痕預設 0 傷害")
	for skill_id: String in MonsterAbilities.BOSS_ONLY_SKILLS:
		assert_true(MonsterAbilities.CAST_SKILLS.has(skill_id), "%s 是預警招式" % skill_id)
		assert_eq(str(library.find(skill_id).get("kind", "")), "skill", "%s 是技能" % skill_id)
	var resolved: Dictionary = library.resolve(
		{"id": "mob_test_terrain", "traits": ["puddle_haste", "fog_veil"]}, {}
	)
	assert_eq(library.problems, PackedStringArray(), "兩個被動特性展開沒有問題")
	assert_almost_eq(
		float(resolved[MonsterAbilities.KEY_PUDDLE_HASTE]),
		float(library.find("puddle_haste")["params"]["speed_multiplier"]),
		EPSILON,
		"水坑提速的倍率"
	)
	assert_almost_eq(
		float(resolved[MonsterAbilities.KEY_FOG_VEIL]),
		float(library.find("fog_veil")["params"]["speed_multiplier"]),
		EPSILON,
		"霧隱的倍率"
	)
	assert_false(
		library.resolve({"id": "mob_test_plain"}, {}).has(MonsterAbilities.KEY_FOG_VEIL),
		"沒有特性的怪沒有這個欄位"
	)
	for skill_id: String in MonsterAbilities.BOSS_ONLY_SKILLS:
		var normal: MonsterAbilities = MonsterAbilities.new(GameData.monster_abilities)
		normal.resolve({"id": "mob_test_bad", "skills": [skill_id]}, {})
		assert_false(normal.problems.is_empty(), "一般怪不能用 %s" % skill_id)
		var boss: MonsterAbilities = MonsterAbilities.new(GameData.monster_abilities)
		boss.resolve({"id": "mini_test_ok", "rank": "miniboss", "skills": [skill_id]}, {})
		assert_eq(boss.problems, PackedStringArray(), "頭目可以用 %s" % skill_id)


# --- 火痕 ---


func test_line_charge_leaves_a_fire_trail() -> void:
	var line: Dictionary = {
		"id": "line_charge",
		"length": 8.0,
		"width": 1.6,
		"damage": 10.0,
		"pool_duration": 3.0,
		"pool_damage": 6.0,
		"element": "fire",
		"cooldown": 60.0,
	}
	var boss: BossController = _boss([line], Vector2.ZERO)
	_battle.motor.position = Vector2(5.0, 0.0)
	assert_true(_until_state(boss, BossController.STATE_WINDUP), "開始預備")
	var trail: HazardField.Hazard = _battle.hazards.hazards[0]
	assert_eq(trail.shape, HazardField.SHAPE_LINE, "長條")
	assert_almost_eq(trail.persist, 3.0, EPSILON, "結算後留 pool_duration 秒")
	assert_almost_eq(trail.tick_damage, 6.0 * TICK, EPSILON, "每 tick 扣 pool_damage × tick")
	assert_eq(trail.element, "fire", "火痕帶招式的屬性")
	_battle.motor.position = Vector2(5.0, 3.0)
	var before: int = _battle.hazards.total_hits
	_run(1.2)
	assert_true(trail.resolved, "長條已結算")
	assert_eq(_battle.hazards.total_hits - before, 0, "結算時不在長條裡")
	_battle.motor.position = Vector2(3.0, 0.0)
	before = _battle.hazards.total_hits
	_run(1.05)
	assert_eq(_battle.hazards.total_hits - before, 2, "站進火痕：每 0.5 秒一下")
	_run(2.5)
	assert_false(_battle.hazards.hazards.has(trail), "pool_duration 秒後消失")
	var plain: Dictionary = line.duplicate()
	plain.erase("pool_duration")
	plain.erase("pool_damage")
	_battle.hazards.clear()
	var other: BossController = _boss([plain], Vector2(0.0, 20.0))
	_battle.motor.position = Vector2(5.0, 20.0)
	assert_true(_until_state(other, BossController.STATE_WINDUP), "沒寫火痕的也開始預備")
	var lines: int = 0
	for hazard: HazardField.Hazard in _battle.hazards.hazards:
		if hazard.shape == HazardField.SHAPE_LINE and hazard.origin.y > 10.0:
			lines += 1
			assert_eq(hazard.persist, 0.0, "沒寫 pool_duration 不留池")
	assert_eq(lines, 1, "找到第二隻的長條")


# --- 放霧 ---


func test_fog_marks_then_adds_patches() -> void:
	var fog: FogPatches = _with_fog()
	var boss: BossController = _boss([_fog_cast()], Vector2(8.0, 0.0))
	_battle.motor.position = Vector2.ZERO
	assert_true(_until_state(boss, BossController.STATE_WINDUP), "開始預備")
	var marks: Array[HazardField.Hazard] = _marks(6.0)
	assert_eq(marks.size(), 2, "標 count 個無傷害記號（霧的大小）")
	assert_eq(marks[0].origin, Vector2.ZERO, "第一個在玩家腳下")
	assert_almost_eq(
		marks[1].origin.distance_to(Vector2(7.0, 0.0)), 0.0, EPSILON, "其餘在施放者那一側 spread 遠"
	)
	assert_eq(fog.centers.size(), 0, "預備中還沒有霧")
	_run(1.2)
	assert_eq(fog.centers.size(), 2, "出招放 count 個霧區")
	for k: int in fog.centers.size():
		assert_eq(fog.by_monster[k], 1, "記成招式放的")
		assert_almost_eq(fog.ends[k] - fog.starts[k], 12.0, EPSILON, "持續 duration 秒")
		assert_almost_eq(fog.radii[k], 6.0, EPSILON, "半徑 radius")
		assert_eq(fog.centers[k], marks[k].origin, "放在記號的位置")


func test_boss_fog_works_after_the_map_fog_halts() -> void:
	var fog: FogPatches = _with_fog()
	fog.halt(0.0)
	var boss: BossController = _boss([_fog_cast()], Vector2(8.0, 0.0))
	_battle.motor.position = Vector2.ZERO
	for k: int in roundi(5.0 / DELTA):
		_battle.step(DELTA, ViewFrame.from_rect(VIEW))
		if boss.attacks_done >= 1:
			break
	assert_true(fog.halted, "地圖的霧停用了")
	assert_eq(fog.centers.size(), 2, "頭目放的霧照常出現")
	_run(1.5)
	assert_true(fog.conceals(Vector2(-5.0, 0.0)), "淡入過半後藏住霧裡的怪")
	assert_false(fog.conceals(Vector2(-2.0, 0.0)), "玩家身邊照樣看得見")
	assert_true(fog.covers(Vector2(-2.0, 0.0)), "covers 不扣掉玩家身邊")
	var spawned: int = fog.spawn_times.size()
	_run(1.0)
	assert_eq(fog.spawn_times.size(), spawned, "停用後地圖自己不再出霧")


# --- 放不了就不選 ---


func test_boss_skips_fog_and_carts_it_cannot_cast() -> void:
	var boss: BossController = _boss(
		[_fog_cast(), _carts_cast(), _slam_self(2.0)], Vector2(3.0, 0.0)
	)
	_battle.motor.position = Vector2.ZERO
	var index: int = boss.index_in(_battle.enemies)
	assert_false(boss.can_use(_battle, _battle.enemies, index, 0), "沒有霧的地圖不放 fog")
	assert_false(boss.can_use(_battle, _battle.enemies, index, 1), "沒有軌道的地圖不放 carts")
	assert_eq(_picks(boss, 3, 20.0), PackedInt32Array([2, 2, 2]), "只放重擊，不空放")
	_with_fog()
	assert_true(boss.can_use(_battle, _battle.enemies, index, 0), "有霧就能放 fog")
	assert_false(boss.can_use(_battle, _battle.enemies, index, 1), "還是沒有軌道")
	var carts: GhostCarts = _with_carts()
	assert_true(boss.can_use(_battle, _battle.enemies, index, 1), "有軌道就能放 carts")
	for k: int in 3:
		carts.add_chaser(Vector2i(2, 0), Vector2.ZERO, 1.0, 0.9, 100.0, 0.2, 1.0, 0)
	assert_false(boss.can_use(_battle, _battle.enemies, index, 1), "加開的滿了（max_extra 3）不放")
	carts.clear_chasers()
	_battle.motor.position = Vector2(0.0, 200.0)
	assert_false(MonsterCast.available(_battle, _carts_cast({"min_distance": 500.0})), "沒有夠遠的軌道格不放")


func test_sequence_step_that_cannot_cast_is_skipped() -> void:
	var extra: Dictionary = {
		"sequences":
		[
			{
				"id": "seq_fog",
				"steps":
				[
					{"skill": "slam"},
					{"skill": "fog", "delay": 0.4},
					{"skill": "slam", "delay": 0.4},
				]
			}
		]
	}
	var boss: BossController = _boss(
		[_slam_self(2.0, {"cooldown": 100.0}), _fog_cast()], Vector2(3.0, 0.0), extra
	)
	_battle.motor.position = Vector2.ZERO
	var fog_marks: int = 0
	for k: int in roundi(20.0 / DELTA):
		_battle.step(DELTA, ViewFrame.from_rect(VIEW))
		fog_marks = maxi(fog_marks, _marks(6.0).size())
		if boss.sequences_done >= 1:
			break
	assert_eq(fog_marks, 0, "沒有霧的地圖不會標霧的記號")
	assert_eq(boss.sequences_done, 1, "連續技放完")
	assert_eq(boss.attacks_done, 2, "單放一次重擊 + 一串連續技")
	assert_eq(boss.casts_done, 3, "連續技裡放了兩次重擊（霧那一步算出完）")


## 放霧、加開礦車不移動頭目，連續技下一步的 at end 是頭目當下的位置（和召喚一樣）。
func test_end_anchor_after_fog_is_the_boss() -> void:
	_with_fog()
	var sequence: Dictionary = {
		"id": "fog_slam",
		"weight": 10.0,
		"steps": [{"skill": "fog"}, {"skill": "slam", "at": "end", "delay": 0.3}],
	}
	var at: Vector2 = Vector2(6.0, 0.0)
	var boss: BossController = _boss(
		[_fog_cast(), _slam_self(2.0, {"target": "player"})], at, {"sequences": [sequence]}
	)
	_battle.motor.position = Vector2.ZERO
	var slam: HazardField.Hazard = null
	for k: int in roundi(10.0 / DELTA):
		_battle.step(DELTA, ViewFrame.from_rect(VIEW))
		if boss.state == BossController.STATE_WINDUP and boss.step_index == 1:
			slam = _battle.hazards.hazards[_battle.hazards.hazards.size() - 1]
			break
	assert_not_null(slam, "放完霧接著重擊")
	assert_eq(_battle.map_hazards.fog.centers.size(), 2, "霧放出來了")
	assert_almost_eq(slam.origin.distance_to(at), 0.0, EPSILON, "重擊在頭目的位置")
	assert_gt(slam.origin.length(), 5.0, "不是玩家的位置（target 寫的是 player）")


# --- 加開礦車 ---


func test_cart_cells_are_far_enough_and_on_both_sides() -> void:
	var carts: GhostCarts = _with_carts()
	var player: Vector2 = Vector2.ZERO
	var two: Array[Vector2i] = carts.plan_cells(2, player, 10.0)
	assert_eq(two.size(), 2, "兩台")
	var first: Vector2 = carts.network.point_of(two[0])
	var second: Vector2 = carts.network.point_of(two[1])
	assert_eq(first, Vector2(-11.0, 0.0), "最近、夠遠的格子（同樣近照格子座標）")
	assert_eq(second, Vector2(11.0, 0.0), "第二台在另一側")
	assert_lt((first - player).dot(second - player), 0.0, "從兩頭開過來")
	var crowded: Array[Vector2i] = carts.plan_cells(2, Vector2(30.0, 0.0), 10.0)
	assert_eq(crowded.size(), 2, "另一側沒有格子時照最近的放")
	for cell: Vector2i in crowded:
		assert_gte(carts.network.point_of(cell).distance_to(Vector2(30.0, 0.0)), 10.0, "都夠遠")
	assert_true(carts.has_cell_beyond(player, 39.0), "有夠遠的格子")
	assert_false(carts.has_cell_beyond(player, 50.0), "沒有")


func test_chasers_turn_toward_the_player_and_expire() -> void:
	var carts: GhostCarts = _with_carts()
	var cart: int = carts.add_chaser(Vector2i(14, 0), BRANCH_TOP, 7.0, 0.9, 2.5, 0.25, 1.0, 0)
	assert_eq(cart, 0, "第一台")
	assert_eq(carts.headings[cart], Vector2i.RIGHT, "出發時朝玩家那一側")
	assert_eq(carts.chaser_count(), 1, "一台追擊礦車")
	for k: int in roundi(2.0 / DELTA):
		carts.step(DELTA, BRANCH_TOP, PLAYER_RADIUS, null)
	assert_almost_eq(carts.positions[cart].x, 1.0, EPSILON, "岔路轉進玩家那條支線")
	assert_gt(carts.positions[cart].y, 0.0, "往玩家開")
	for k: int in roundi(0.6 / DELTA):
		carts.step(DELTA, BRANCH_TOP, PLAYER_RADIUS, null)
	assert_eq(carts.count(), 0, "lifetime 秒後消失")


func test_chasers_leave_the_map_carts_alone() -> void:
	var rng_a: Rng = Rng.new(9)
	var rng_b: Rng = Rng.new(9)
	var plain: GhostCarts = GhostCarts.new(_rails(), MAP_CARTS, rng_a)
	var mixed: GhostCarts = GhostCarts.new(_rails(), MAP_CARTS, rng_b)
	plain.place(0, Vector2i(10, 0), Vector2i.RIGHT)
	mixed.place(0, Vector2i(10, 0), Vector2i.RIGHT)
	mixed.add_chaser(Vector2i(30, 0), BRANCH_TOP, 7.0, 0.9, 100.0, 0.2, 1.0, 0)
	var player: Vector2 = Vector2(0.0, -20.0)
	for k: int in 1200:
		plain.step(DELTA, player, PLAYER_RADIUS, null)
		mixed.step(DELTA, player, PLAYER_RADIUS, null)
	assert_eq(mixed.positions[0], plain.positions[0], "地圖礦車的路線不變")
	assert_eq(mixed.headings[0], plain.headings[0], "方向不變")
	assert_eq(rng_b.randf(), rng_a.randf(), "追擊礦車不抽地圖危險的亂數")


func test_carts_cast_respects_the_cap_and_records_hits() -> void:
	var carts: GhostCarts = _with_carts()
	var boss: BossController = _boss(
		[_carts_cast({"count": 2.0}), _slam_self(2.0)], Vector2(6.0, 8.0)
	)
	_battle.motor.position = BRANCH_TOP
	assert_true(_until_state(boss, BossController.STATE_WINDUP), "開始預備")
	assert_eq(boss.attack_index, 0, "先放加開礦車")
	assert_eq(carts.count(), 0, "預備中還沒加開")
	_run(1.1)
	assert_eq(carts.chaser_count(), 2, "出招加開 count 台")
	for cart: int in carts.count():
		assert_gte(carts.positions[cart].distance_to(BRANCH_TOP), 9.5, "離玩家至少 min_distance")
	var picks: PackedInt32Array = _picks(boss, 6, 30.0)
	assert_eq(carts.chaser_count(), 3, "全場最多 max_extra 台")
	assert_eq(picks[picks.size() - 1], 1, "滿了以後只放重擊")
	var source: int = _battle.damage_taken.source_id(_body(), "carts")
	assert_gt(_battle.damage_taken.hit_counts[source], 0, "撞到玩家記在施放者的招式名下")
	assert_gt(_battle.damage_taken.totals[source], 0.0, "扣了最大 HP 的比例")
	assert_gt(_battle.map_hazards.total_chaser_hits, 0, "追擊礦車撞到幾下")


# --- 暫停與恢復 ---


func test_pause_freezes_the_map_and_resumes_in_sequence() -> void:
	var paused: Array = _paused_run(true)
	var straight: Array = _paused_run(false)
	assert_eq(paused[0], straight[0], "恢復後地圖礦車照原本的路線")
	assert_eq(paused[1], straight[1], "落石的倒數暫停時不動")
	assert_eq(paused[2], straight[2], "亂數序列不變")


## 地圖礦車與落石照常 2 秒，pause 時暫停 3 秒（期間礦車不動、不倒數），再照常 4 秒。
## 回傳 [礦車位置, 落石倒數, 下一個亂數]。
func _paused_run(pause: bool) -> Array:
	_battle = _open_battle()
	var hazards: MapHazards = _hazards()
	hazards.carts = GhostCarts.new(_rails(), MAP_CARTS, hazards.rng)
	hazards.carts.place(0, Vector2i(10, 0), Vector2i.RIGHT)
	hazards.rockfall = Rockfall.new(ROCK_CONFIG, hazards.rng)
	_battle.motor.position = Vector2(0.0, -20.0)
	_run(2.0)
	if pause:
		hazards.set_paused(_battle, true)
		var frozen: Vector2 = hazards.carts.positions[0]
		var countdown: float = hazards.rockfall.next_in
		_run(3.0)
		assert_eq(hazards.carts.positions[0], frozen, "暫停中地圖礦車不動")
		assert_eq(hazards.rockfall.next_in, countdown, "暫停中落石不倒數")
		hazards.set_paused(_battle, false)
	_run(4.0)
	return [hazards.carts.positions[0], hazards.rockfall.next_in, hazards.rng.randf()]


func test_pause_hides_map_fog_and_puddles_but_not_monster_effects() -> void:
	var config: Dictionary = FOG_CONFIG.duplicate()
	config["first_time"] = 1.0
	var fog: FogPatches = _with_fog(config)
	var hazards: MapHazards = _hazards()
	hazards.puddles = Puddles.new({"move_multiplier": 0.5, "circles": [[0.0, 30.0, 3.0]]})
	_battle.enemies.puddles = hazards.puddles
	var carts: GhostCarts = _with_carts()
	carts.place(0, Vector2i(10, 0), Vector2i.RIGHT)
	_battle.motor.position = Vector2(0.0, 30.0)
	fog.add_patch(Vector2(10.0, 0.0), 5.0, -10.0, INF)
	_run(0.1)
	assert_true(fog.conceals(Vector2(10.0, 0.0)), "地圖的霧藏怪")
	hazards.set_paused(_battle, true)
	assert_true(hazards.paused, "暫停中")
	assert_null(_battle.enemies.puddles, "怪看不到水坑")
	assert_eq(hazards.speed_multiplier(Vector2(0.0, 30.0)), 1.0, "水坑不減速")
	assert_false(fog.conceals(Vector2(10.0, 0.0)), "地圖的霧當作不存在")
	var chaser: int = carts.add_chaser(
		Vector2i(30, 0), Vector2(0.0, 30.0), 7.0, 0.9, 100.0, 0.2, 1.0, 0
	)
	var start: Vector2 = carts.positions[chaser]
	var frozen: Vector2 = carts.positions[0]
	_run(2.0)
	assert_eq(fog.spawn_times.size(), 0, "暫停中不出霧（時間已過 first_time）")
	assert_eq(carts.positions[0], frozen, "地圖礦車停住")
	assert_ne(carts.positions[chaser], start, "追擊礦車照常跑")
	var now: float = FogPatches.clock(_battle)
	fog.add_patch(Vector2(-10.0, 0.0), 5.0, now - 10.0, INF, true)
	_run(0.1)
	assert_true(fog.conceals(Vector2(-10.0, 0.0)), "招式放的霧照常藏怪")
	hazards.clear_monster_effects()
	assert_eq(carts.chaser_count(), 0, "對戰收尾拿掉追擊礦車")
	assert_false(fog.by_monster.has(1), "拿掉招式放的霧")
	hazards.set_paused(_battle, false)
	assert_eq(_battle.enemies.puddles, hazards.puddles, "恢復後怪看得到水坑")
	assert_almost_eq(hazards.speed_multiplier(Vector2(0.0, 30.0)), 0.5, EPSILON, "水坑照常減速")
	assert_true(fog.conceals(Vector2(10.0, 0.0)), "地圖的霧照常藏怪")
	_run(0.1)
	assert_eq(fog.spawn_times.size(), 1, "恢復後照時間出霧")
	assert_ne(carts.positions[0], frozen, "地圖礦車繼續跑")


# --- 被動特性 ---


func _terrain_monsters() -> Array[Dictionary]:
	var library: MonsterAbilities = MonsterAbilities.new(GameData.monster_abilities)
	var result: Array[Dictionary] = []
	var traits: Dictionary = {
		"mob_test_plain": [], "mob_test_puddle": ["puddle_haste"], "mob_test_veil": ["fog_veil"]
	}
	for monster_id: String in traits:
		var raw: Dictionary = {
			"id": monster_id,
			"rank": "normal",
			"max_hp": 100.0,
			"move_speed": 3.0,
			"radius": 0.4,
			"height": 1.0,
			"contact_damage": 1.0,
			"greybox_color": "808080",
			"traits": traits[monster_id],
		}
		result.append(library.resolve(raw, {}))
	assert_eq(library.problems, PackedStringArray(), "測試怪展開沒有問題")
	return result


func _terrain_manager(monsters: Array[Dictionary]) -> EnemyManager:
	return EnemyManager.new(
		_battle.map,
		monsters,
		GameData.get_balance_section("enemies"),
		GameData.get_balance_section("statuses")
	)


func _speed(enemies: EnemyManager, index: int) -> float:
	return enemies.velocities[index].length()


func test_puddle_haste_speeds_up_chasing_in_puddles() -> void:
	var monsters: Array[Dictionary] = _terrain_monsters()
	var enemies: EnemyManager = _terrain_manager(monsters)
	var haste: float = float(monsters[1][MonsterAbilities.KEY_PUDDLE_HASTE])
	enemies.puddles = Puddles.new({"move_multiplier": 0.5, "circles": [[0.0, 0.0, 5.0]]})
	var plain: int = enemies.spawn(enemies.type_index_of("mob_test_plain"), Vector2(-2.0, 0.0))
	var wet: int = enemies.spawn(enemies.type_index_of("mob_test_puddle"), Vector2(2.0, 0.0))
	var dry: int = enemies.spawn(enemies.type_index_of("mob_test_puddle"), Vector2(30.0, 0.0))
	var player: Vector2 = Vector2(0.0, 40.0)
	for k: int in 2:
		enemies.step(DELTA, player, PLAYER_RADIUS)
	assert_almost_eq(_speed(enemies, plain), 3.0, EPSILON, "沒有特性的怪照常")
	assert_almost_eq(_speed(enemies, wet), 3.0 * haste, EPSILON, "在水坑裡 × speed_multiplier")
	assert_almost_eq(_speed(enemies, dry), 3.0, EPSILON, "水坑外照常")
	assert_eq(enemies.veiled[wet], 0, "水坑不會半透明")
	enemies.puddles = null
	for k: int in 2:
		enemies.step(DELTA, player, PLAYER_RADIUS)
	assert_almost_eq(_speed(enemies, wet), 3.0, EPSILON, "沒有水坑（對戰暫停）時照常")


func test_fog_veil_speeds_up_and_shows_half_transparent_in_fog() -> void:
	var monsters: Array[Dictionary] = _terrain_monsters()
	var enemies: EnemyManager = _terrain_manager(monsters)
	var veil: float = float(monsters[2][MonsterAbilities.KEY_FOG_VEIL])
	var fog: FogPatches = FogPatches.new(FOG_CONFIG, Rng.new(1))
	fog.add_patch(Vector2.ZERO, 6.0, -10.0, INF)
	var player: Vector2 = Vector2(0.0, 40.0)
	fog.refresh(0.0, player)
	enemies.fog = fog
	var plain: int = enemies.spawn(enemies.type_index_of("mob_test_plain"), Vector2(-2.0, 0.0))
	var veiled: int = enemies.spawn(enemies.type_index_of("mob_test_veil"), Vector2(2.0, 0.0))
	var clear: int = enemies.spawn(enemies.type_index_of("mob_test_veil"), Vector2(30.0, 0.0))
	for k: int in 2:
		enemies.step(DELTA, player, PLAYER_RADIUS)
	assert_almost_eq(_speed(enemies, plain), 3.0, EPSILON, "沒有特性的怪照常")
	assert_almost_eq(_speed(enemies, veiled), 3.0 * veil, EPSILON, "在霧裡 × speed_multiplier")
	assert_almost_eq(_speed(enemies, clear), 3.0, EPSILON, "霧外照常")
	assert_eq(enemies.veiled[veiled], 1, "在霧裡記成半透明")
	assert_eq(enemies.veiled[clear], 0, "霧外不是")
	assert_eq(enemies.veiled[plain], 0, "沒有特性的怪不是")
	assert_eq(enemies.abilities.hidden[veiled], 0, "不算隱形：照樣打得到、照樣放招")
	fog.refresh(0.0, enemies.positions[veiled])
	enemies.step(DELTA, enemies.positions[veiled], PLAYER_RADIUS)
	assert_false(fog.conceals(enemies.positions[veiled]), "玩家身邊看得清")
	assert_eq(enemies.veiled[veiled], 1, "在玩家身邊也照霧的範圍算（不扣看清圈）")


func test_enemy_view_draws_veiled_mobs_half_transparent() -> void:
	var monsters: Array[Dictionary] = _terrain_monsters()
	var enemies: EnemyManager = _terrain_manager(monsters)
	var fog: FogPatches = FogPatches.new(FOG_CONFIG, Rng.new(1))
	fog.add_patch(Vector2.ZERO, 6.0, -10.0, INF)
	var player: Vector2 = Vector2(0.0, 1.0)
	fog.refresh(0.0, player)
	enemies.fog = fog
	var veil_type: int = enemies.type_index_of("mob_test_veil")
	enemies.spawn(veil_type, Vector2(2.0, 0.0))
	enemies.step(DELTA, player, PLAYER_RADIUS)
	var view: EnemyView = EnemyView.new()
	add_child_autofree(view)
	view.setup(enemies, monsters, _battle.map.bounds, {"ranks": {}})
	view.sync()
	assert_eq(view.visible_count(veil_type), 1, "在玩家身邊、沒被霧藏住")
	assert_eq(view.instance_conceal(veil_type, 0), EnemyView.CONCEAL_VEIL, "畫成半透明")
	enemies.positions[0] = Vector2(30.0, 0.0)
	enemies.step(DELTA, player, PLAYER_RADIUS)
	view.sync()
	assert_eq(view.instance_conceal(veil_type, 0), 0.0, "霧外照常")
