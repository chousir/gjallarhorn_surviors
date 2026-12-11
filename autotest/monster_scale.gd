extends AutoTestScenario
## monster_scale（M-45、M-48、SX-50）：怪物體型、超速與灰泥的泥坑。不生怪、玩家無敵、正午晴朗。
## 1. 灰燼邊疆：地圖 1 的 11 種怪排成兩排（前排一般怪、後排頭目與災主，不會動），和玩家（1.75 公尺）
##    比高度；每種怪的灰盒高度 = 資料的 height，碰撞半徑沒變（截圖 01_ashen_lineup）。
## 2. 超速怪的移速：焦骨獵犬 5.4、焦翅渡鴉 5.6（預設難度不過上限曲線）。
## 3. 玩家腳下打死 3 隻灰泥爬行者 → 留下泥坑（灰盒畫出來）、玩家移速 × 0.65（截圖 02_mud）；
##    走出泥坑 0.3 秒後恢復；3 秒後泥坑消失。
## 4. 尼達維勒深淵：地圖 2 的 11 種怪一樣排兩排（截圖 03_deeps_lineup）；火藥桶傀儡 5.2。

const ARENA_SCENE: String = "res://game/arena/arena.tscn"
const ASHEN: String = "map_ashen_marches"
const DEEPS: String = "map_nidavellir_deeps"
const CRAWLER: String = "mob_mud_crawler"
const FRONT_GAP: float = 3.2
const BACK_GAP: float = 5.0
const BACK_DEPTH: float = 7.0
## 排列要的空地半徑（以前排與後排的中點為圓心）。
const CLEAR_RADIUS: float = 12.5
const EPSILON: float = 0.001
const MUD_OFFSETS: Array[Vector2] = [Vector2(0.0, 0.0), Vector2(1.6, 0.8), Vector2(-1.4, 1.0)]
const FAST: Dictionary = {"mob_cinder_hound": 5.4, "mob_raven": 5.6, "mob_keg_puppet": 5.2}

var _arena: Arena
var _battle: Battle


func run() -> void:
	if not await _open(ASHEN):
		return
	await _lineup("01_ashen_lineup")
	_check_fast()
	await _mud()
	if not await _open(DEEPS):
		return
	await _lineup("03_deeps_lineup")
	_check_fast()


func _open(map_id: String) -> bool:
	Arena.map_override = map_id
	Arena.requested_class_id = "swordsman"
	Arena.level_up_draft = false
	Arena.run_loot = false
	Arena.run_meat = false
	get_tree().change_scene_to_file(ARENA_SCENE)
	await wait_frames(3)
	_arena = get_tree().current_scene as Arena
	if not check(_arena != null, "已載入 %s" % map_id):
		return false
	_battle = _arena.battle
	_battle.combat_enabled = false
	_battle.test_invincible = true
	_arena.set_ambience("noon", "clear")
	var director: SpawnDirector = _battle.director
	director.spawning_enabled = false
	director._backlog = -1.0e9
	director._boss_spawned.fill(true)
	director.next_elite_at = INF
	director.events.next_squad_at = INF
	director.events.next_defense_at = INF
	director.events.next_siege_at = INF
	if _battle.map_hazards != null:
		_battle.map_hazards.set_paused(_battle, true)
	_battle.enemies.clear()
	return true


## 這張地圖的怪（不含菁英版）排成兩排：前排一般怪、後排頭目與災主，都停住不動。
func _lineup(shot: String) -> void:
	var enemies: EnemyManager = _battle.enemies
	var front: Array[int] = []
	var back: Array[int] = []
	for type_index: int in enemies.type_ids.size():
		var monster: Dictionary = _battle.roster[type_index]
		if EliteRoster.is_elite(monster):
			continue
		if enemies.type_rank[type_index] >= EnemyManager.RANK_MINIBOSS:
			back.append(type_index)
		else:
			front.append(type_index)
		check(
			absf(enemies.type_radius[type_index] - float(monster.get("radius", 0.0))) < EPSILON,
			"%s 碰撞半徑照資料" % monster["id"]
		)
	enemies.type_speed.fill(0.0)
	var origin: Vector2 = _clear_spot()
	# 玩家站在前排正中間（鏡頭跟著玩家），一般怪分在左右；頭目與災主在後排。
	var half: int = ceili(front.size() / 2.0)
	_place_row(
		front.slice(0, half), origin + Vector2(-FRONT_GAP * (half + 1) * 0.5, 0.0), FRONT_GAP
	)
	_place_row(
		front.slice(half),
		origin + Vector2(FRONT_GAP * (front.size() - half + 1) * 0.5, 0.0),
		FRONT_GAP
	)
	_place_row(back, origin + Vector2(0.0, -BACK_DEPTH), BACK_GAP)
	_battle.motor.position = origin
	_arena.camera.snap_to(origin)
	await wait_seconds(0.5)
	for type_index: int in front + back:
		check_equal(
			_arena._enemy_view.visible_count(type_index), 1, "%s 畫出來" % enemies.type_ids[type_index]
		)
	await screenshot(shot)


## 出生點附近一塊沒有障礙物的空地（前排的中心）；找不到就用出生點。
func _clear_spot() -> Vector2:
	var spawn: Vector2 = _battle.map.spawn
	for ring: int in 8:
		for k: int in maxi(1, ring * 8):
			var at: Vector2 = spawn + Vector2.from_angle(TAU * k / maxi(1, ring * 8)) * ring * 4.0
			var middle: Vector2 = at + Vector2(0.0, -BACK_DEPTH * 0.5)
			if not _battle.map.obstacle_within(middle, CLEAR_RADIUS):
				return at
	return spawn


func _place_row(types: Array[int], center: Vector2, gap: float) -> void:
	var start: float = center.x - gap * (types.size() - 1) * 0.5
	for k: int in types.size():
		_battle.enemies.spawn(types[k], Vector2(start + gap * k, center.y))


func _check_fast() -> void:
	for monster_id: String in FAST:
		var type_index: int = _battle.enemies.type_index_of(monster_id)
		if type_index < 0:
			continue
		var base: float = float(_battle.roster[type_index].get("move_speed", 0.0))
		check(absf(base - float(FAST[monster_id])) < EPSILON, "%s 移速 %.1f" % [monster_id, base])
		check(base > _battle.motor.base_move_speed, "%s 比玩家快" % monster_id)


func _mud() -> void:
	_battle.enemies.clear()
	var mud: MudPools = _battle.death_fire.mud if _battle.death_fire != null else null
	if not check(mud != null and _arena.mud_view != null, "灰燼邊疆有泥坑與灰盒"):
		return
	var here: Vector2 = _battle.map.spawn
	_battle.motor.position = here
	_arena.camera.snap_to(here)
	var enemies: EnemyManager = _battle.enemies
	var crawler: int = enemies.type_index_of(CRAWLER)
	for offset: Vector2 in MUD_OFFSETS:
		var index: int = enemies.spawn(crawler, here + offset * 2.0)
		_battle.hits.strike(enemies, index, 1.0e6, "test")
	# Battle.step 開頭會清掉 hits，所以在這裡直接結算擊殺（同單元測試）。
	_battle._resolve_hits()
	_battle.hits.clear()
	await wait_seconds(0.4)
	check_equal(mud.live_count(), MUD_OFFSETS.size(), "打死 3 隻灰泥 → 3 灘泥坑")
	check_equal(_arena.mud_view.visible_count(), MUD_OFFSETS.size(), "灰盒畫出 3 灘")
	check(
		absf(_battle.motor.speed_scale - 0.65) < EPSILON,
		"泥坑裡移速 × 0.65（%.2f）" % _battle.motor.speed_scale
	)
	await screenshot("02_mud")
	_battle.motor.position = here + Vector2(12.0, 0.0)
	await wait_seconds(0.15)
	check(absf(_battle.motor.speed_scale - 0.65) < EPSILON, "剛離開：還慢（0.3 秒內）")
	await wait_seconds(0.4)
	check(absf(_battle.motor.speed_scale - 1.0) < EPSILON, "離開 0.3 秒後恢復")
	await wait_seconds(3.0)
	check_equal(mud.live_count(), 0, "3 秒後泥坑消失")
	check_equal(_arena.mud_view.visible_count(), 0, "灰盒也消失")
