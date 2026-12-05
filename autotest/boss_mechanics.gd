extends AutoTestScenario
## boss_mechanics：怪物的輕量機制（SX-41）。測試招式表套在地圖原有的頭目身體上（boss_ai 的做法），
## 不自動生怪、玩家無敵且不攻擊，截四張：
## 1. 灰燼原野：頭目在玩家東邊衝過來（line_charge，留火痕 4 秒）；鎖定方向後玩家往旁邊閃，結算後長條留在地上
##    （火屬性的顏色），截圖 01_fire_trail。玩家走進火痕，每 tick 扣一下。
## 2. 換一招表：先放霧、再對玩家重擊。身體在載入場景前加上特性 fog_veil，而且不會動（站在玩家東邊 8 公尺）。
##    放霧先標紫色記號，再冒出兩個霧區（玩家腳下一個、頭目那一側一個）；淡入完頭目在霧裡畫成半透明，
##    截圖 02_fog_veil。
## 3. 接著的重擊（半徑 5，比玩家身邊的看清圈大）外圈在霧裡，截圖 03_fog_telegraph：預警畫在霧上面、看得清楚。
## 4. 廢棄礦坑：地圖礦車移到南邊遠處，頭目放加開礦車：兩台從玩家兩側、至少 min_distance 遠的軌道開過來，
##    截圖 04_extra_carts；撞到玩家記在施放者的招式名下。
## 機制與數值的細節在 tests/unit/test_monster_mechanics.gd。

const ARENA_SCENE: String = "res://game/arena/arena.tscn"
const ASHEN: String = "map_ashen_marches"
const DEEPS: String = "map_nidavellir_deeps"
const SEED: int = 20261205
const ASHEN_BODY: String = "mini_draugr_captain"
const DEEPS_BODY: String = "mini_forge_warden"
const WAIT_LIMIT: float = 15.0
const SHOT_PROGRESS: float = 0.55
const EPSILON: float = 0.01

const TRAIL_OFFSET: Vector2 = Vector2(8.0, 0.0)
## 鎖定方向後玩家往旁邊閃的距離。
const SIDESTEP: Vector2 = Vector2(0.0, 5.0)
const TRAIL_SECONDS: float = 4.0
const TRAIL_TABLE: Dictionary = {
	"id": ASHEN_BODY,
	"rank": "miniboss",
	"skills":
	[
		{
			"id": "line_charge",
			"element": "fire",
			"windup": 1.2,
			"length": 12.0,
			"width": 2.4,
			"dash_time": 0.5,
			"pool_duration": TRAIL_SECONDS,
			"pool_damage": 5.0,
			"cooldown": 60.0,
		}
	],
}

const FOG_OFFSET: Vector2 = Vector2(8.0, 0.0)
const SLAM_RADIUS: float = 5.0
## 先放霧（權重大、之後冷卻），再一直對玩家重擊。
const FOG_TABLE: Dictionary = {
	"id": ASHEN_BODY,
	"rank": "miniboss",
	"skills":
	[
		{"id": "fog", "weight": 5.0, "cooldown": 60.0},
		{"id": "slam", "target": "player", "radius": SLAM_RADIUS, "windup": 1.6},
	],
}

## 北邊東西向的軌道（第 17 列）：玩家站第 30 欄；頭目在南邊 3 格的空地。
const PLAYER_CELL: Vector2i = Vector2i(30, 17)
const CART_BOSS_OFFSET: Vector2 = Vector2(0.0, 6.0)
## 地圖礦車移到南邊東西向的軌道（第 54 列，離玩家 70 公尺以上）。
const FAR_CELLS: Array[Vector2i] = [
	Vector2i(66, 54), Vector2i(56, 54), Vector2i(46, 54), Vector2i(36, 54), Vector2i(26, 54)
]
## 一次加開兩台（招式表的 count）。
const CART_COUNT: int = 2
const CART_TABLE: Dictionary = {
	"id": DEEPS_BODY,
	"rank": "miniboss",
	"skills": [{"id": "carts", "count": 2.0, "cooldown": 60.0}],
}
## 加開後多久截圖（兩台還在半路上）。
const CART_SHOT_AFTER: float = 0.5

var _arena: Arena
var _battle: Battle
var _player: Vector2


func run() -> void:
	if not check(_add_fog_veil(), "頭目身體加上特性 fog_veil"):
		return
	if not await _load(ASHEN):
		return
	_arena.set_ambience("noon", "clear")
	_battle.map_hazards.fog.next_at = INF
	_player = _battle.motor.position
	await _fire_trail()
	await _fog_veil()
	if not await _load(DEEPS):
		return
	await _extra_carts()


## 載入場景前把 fog_veil 寫進頭目身體（EnemyManager 與 EnemyView 建立時讀特性）。
func _add_fog_veil() -> bool:
	var library: MonsterAbilities = MonsterAbilities.new(GameData.monster_abilities)
	var veiled: Dictionary = library.resolve({"id": ASHEN_BODY, "traits": ["fog_veil"]}, {})
	if not library.problems.is_empty() or not veiled.has(MonsterAbilities.KEY_FOG_VEIL):
		return false
	for monster: Dictionary in GameData.monsters:
		if str(monster.get("id", "")) == ASHEN_BODY:
			monster[MonsterAbilities.KEY_FOG_VEIL] = veiled[MonsterAbilities.KEY_FOG_VEIL]
			return true
	return false


func _load(map_id: String) -> bool:
	Arena.map_override = map_id
	Arena.requested_class_id = "swordsman"
	Arena.level_up_draft = false
	Arena.run_loot = false
	Arena.run_meat = false
	get_tree().change_scene_to_file(ARENA_SCENE)
	await wait_frames(3)
	_arena = get_tree().current_scene as Arena
	if not check(_arena != null and _arena.map_id == map_id, "已載入 %s" % map_id):
		return false
	_battle = _arena.battle
	if not check(_battle.map_hazards != null, "%s 有地圖危險" % map_id):
		return false
	_arena.rng.seed = SEED
	_battle.reseed_combat()
	_battle.combat_enabled = false
	_battle.test_invincible = true
	_battle.enemies.clear()
	var director: SpawnDirector = _battle.director
	director.spawning_enabled = false
	director._backlog = -1.0e9
	director._boss_spawned.fill(true)
	director.next_elite_at = INF
	director.events.next_squad_at = INF
	director.events.next_defense_at = INF
	director.events.next_siege_at = INF
	return true


func _fire_trail() -> void:
	var boss: BossController = _place_boss(TRAIL_TABLE, ASHEN_BODY, _player + TRAIL_OFFSET)
	if not check(boss != null, "火痕的頭目登場"):
		return
	await _wait_until(func() -> bool: return _main_hazard(HazardField.SHAPE_LINE) != null)
	var trail: HazardField.Hazard = _main_hazard(HazardField.SHAPE_LINE)
	if not check(trail != null, "衝撞的預警"):
		return
	check(absf(trail.persist - TRAIL_SECONDS) < EPSILON, "結算後留火痕 %.1f 秒" % trail.persist)
	check(trail.tick_damage > 0.0, "火痕每 tick 扣 %.2f" % trail.tick_damage)
	check_equal(trail.element, "fire", "火痕是火屬性")
	_battle.motor.position = _player + SIDESTEP
	await _wait_until(
		func() -> bool:
			return trail.resolved and trail.elapsed > trail.windup + HazardField.LINGER + 0.3
	)
	check(trail.persisting() and _battle.hazards.hazards.has(trail), "結算後長條留在地上")
	await screenshot("01_fire_trail")
	var before: int = _battle.hazards.total_hits
	_battle.motor.position = trail.origin + trail.direction * trail.size.x * 0.5
	await wait_seconds(1.2)
	var ticks: int = _battle.hazards.total_hits - before
	check(ticks >= 1, "站進火痕：每 tick 扣一下（%d 下）" % ticks)
	await _wait_until(func() -> bool: return not _battle.hazards.hazards.has(trail))
	print("[boss_mechanics] 火痕：留 %.1f 秒、站進去 1.2 秒扣 %d 下" % [trail.persist, ticks])


func _fog_veil() -> void:
	_battle.enemies.clear()
	_battle.hazards.clear()
	_battle.motor.position = _player
	_arena.camera.snap_to(_player)
	var fog: FogPatches = _battle.map_hazards.fog
	var boss: BossController = _place_boss(FOG_TABLE, ASHEN_BODY, _player + FOG_OFFSET)
	if not check(boss != null, "放霧的頭目登場"):
		return
	var enemies: EnemyManager = _battle.enemies
	var type: int = enemies.type_index_of(ASHEN_BODY)
	enemies.type_speed[type] = 0.0
	check(
		enemies.type_fog_veil[type] > 1.0, "身體有 fog_veil（霧裡 × %.2f）" % enemies.type_fog_veil[type]
	)
	await _wait_until(func() -> bool: return _marks() >= 2)
	check_equal(_marks(), 2, "放霧先標兩個紫色記號")
	await _wait_until(func() -> bool: return fog.centers.size() >= 2)
	check_equal(fog.centers.size(), 2, "冒出兩個霧區")
	for k: int in fog.centers.size():
		check_equal(fog.by_monster[k], 1, "第 %d 個霧區記成招式放的" % k)
	check(fog.centers[0].distance_to(_player) < EPSILON, "第一個在玩家腳下")
	await wait_seconds(fog.fade + 0.2)
	var index: int = boss.index_in(enemies)
	check(fog.covers(enemies.positions[index]), "頭目在霧裡")
	check_equal(enemies.veiled[index], 1, "在霧裡記成半透明")
	check_equal(_arena._enemy_view.instance_conceal(type, 0), EnemyView.CONCEAL_VEIL, "畫成半透明")
	check_equal(enemies.abilities.hidden[index], 0, "不算隱形")
	await screenshot("02_fog_veil")
	await _wait_until(
		func() -> bool:
			var slam: HazardField.Hazard = _main_hazard(HazardField.SHAPE_CIRCLE)
			return slam != null and slam.progress() >= SHOT_PROGRESS and _fog_full(fog)
	)
	var slam: HazardField.Hazard = _main_hazard(HazardField.SHAPE_CIRCLE)
	if not check(slam != null, "霧裡的重擊預警"):
		return
	check(slam.size.x > fog.reveal_radius, "預警比看清圈大（外圈在霧裡）")
	var rim: Vector2 = slam.origin + Vector2(0.0, slam.size.x - 0.5)
	check(fog.covers(rim) and fog.conceals(rim), "預警的外圈在藏怪的霧裡")
	check(FogPatchView.RENDER_PRIORITY < 0, "霧比預警先畫（預警畫在霧上面）")
	await screenshot("03_fog_telegraph")


func _extra_carts() -> void:
	var hazards: MapHazards = _battle.map_hazards
	var carts: GhostCarts = hazards.carts
	if not check(carts != null and hazards.rockfall != null, "有礦車與落石"):
		return
	var player: Vector2 = carts.network.point_of(PLAYER_CELL)
	_battle.motor.position = player
	_arena.camera.snap_to(player)
	for k: int in carts.count():
		carts.place(k, FAR_CELLS[k % FAR_CELLS.size()], Vector2i.LEFT)
	hazards.rockfall.next_in = INF
	var map_carts: int = carts.count()
	var boss: BossController = _place_boss(CART_TABLE, DEEPS_BODY, player + CART_BOSS_OFFSET)
	if not check(boss != null, "加開礦車的頭目登場"):
		return
	var type: int = _battle.enemies.type_index_of(DEEPS_BODY)
	_battle.enemies.type_speed[type] = 0.0
	var skill: Dictionary = (_battle.roster[type]["skills"] as Array)[0]
	await _wait_until(func() -> bool: return carts.chaser_count() >= CART_COUNT)
	check_equal(carts.chaser_count(), CART_COUNT, "加開兩台")
	check_equal(carts.count(), map_carts + CART_COUNT, "地圖礦車照舊")
	var min_distance: float = float(skill.get("min_distance", 0.0))
	var sides: Array[Vector2] = []
	for cart: int in range(map_carts, carts.count()):
		# 出招的那一步礦車已經開了一小段：看出發的格子。
		var offset: Vector2 = carts.network.point_of(carts.cells[cart]) - player
		check(
			offset.length() >= min_distance - EPSILON,
			"第 %d 台從離玩家 %.1f 公尺的格子出發（至少 %.1f）" % [cart, offset.length(), min_distance]
		)
		sides.append(offset)
	check(sides.size() == 2 and sides[0].dot(sides[1]) < 0.0, "從玩家兩側開過來")
	await wait_seconds(CART_SHOT_AFTER)
	check_equal(_arena.cart_view.shown_count(), carts.count(), "加開的礦車也畫出來")
	await screenshot("04_extra_carts")
	var log: DamageTakenLog = _battle.damage_taken
	var source: int = log.source_id(DEEPS_BODY, "carts")
	await _wait_until(func() -> bool: return log.hit_counts[source] > 0)
	check(log.hit_counts[source] > 0, "撞到玩家記在施放者的招式名下")
	check(
		(
			absf(log.maxima[source] - _battle.run.max_hp * float(skill.get("hit_ratio", 0.0)))
			< EPSILON
		),
		"扣最大 HP 的 hit_ratio"
	)
	var label: String = DamageStatsPanel.source_label(DEEPS_BODY, "carts")
	check(tr("MOB_ABILITY_CARTS_NAME") != "MOB_ABILITY_CARTS_NAME", "加開礦車有顯示名稱")
	print("[boss_mechanics] 加開礦車：%d 台、撞到玩家 %d 下（%s）" % [CART_COUNT, log.hit_counts[source], label])


## 用測試的招式表在 at 放一隻頭目（地圖原有的身體、一般頭目的身分，打不死也不通關）。
func _place_boss(table: Dictionary, body: String, at: Vector2) -> BossController:
	var type_index: int = _battle.enemies.type_index_of(body)
	var resolver: MonsterAbilities = MonsterAbilities.new(GameData.monster_abilities)
	var resolved: Dictionary = resolver.resolve(table.duplicate(true), {})
	if not check(resolver.problems.is_empty(), "測試招式沒有問題：%s" % [resolver.problems]):
		return null
	var data: Dictionary = (_battle.roster[type_index] as Dictionary).duplicate(true)
	data["rank"] = "miniboss"
	data["skills"] = resolved["skills"]
	data["phases"] = []
	data[MonsterAbilities.SEQUENCES] = []
	_battle.roster[type_index] = data
	return _battle.director.place_boss(_battle, body, at)


## 還沒結算、有傷害的這種形狀的預警（最新的那個）。
func _main_hazard(shape: int) -> HazardField.Hazard:
	var found: HazardField.Hazard = null
	for hazard: HazardField.Hazard in _battle.hazards.hazards:
		if hazard.shape == shape and hazard.damage > 0.0 and not hazard.resolved:
			found = hazard
	return found


## 還沒結算的紫色預告（傷害為 0 的圓）。
func _marks() -> int:
	var found: int = 0
	for hazard: HazardField.Hazard in _battle.hazards.hazards:
		if (
			hazard.shape == HazardField.SHAPE_CIRCLE
			and hazard.damage <= 0.0
			and hazard.tick_damage <= 0.0
			and hazard.percent <= 0.0
			and not hazard.resolved
		):
			found += 1
	return found


## 招式放的霧區都淡入完了。
func _fog_full(fog: FogPatches) -> bool:
	var now: float = FogPatches.clock(_battle)
	for k: int in fog.centers.size():
		if fog.by_monster[k] != 0 and fog.strength(k, now) < 1.0:
			return false
	return true


func _wait_until(done: Callable) -> void:
	var waited: float = 0.0
	while waited < WAIT_LIMIT and not done.call():
		await wait_frames(1)
		waited += get_process_delta_time()
	check(done.call(), "等到條件成立")
