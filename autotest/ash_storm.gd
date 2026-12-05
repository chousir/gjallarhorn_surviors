extends AutoTestScenario
## ash_storm：灰燼原野的局部濃霧（SX-22；取代原本全畫面變暗的灰燼風暴，情境名稱沿用）。
## 時段固定正午・晴朗、不自動生怪；玩家在出生點不動（無敵、不攻擊），身邊擺一片不會動的怪
## （一般怪排成格子、幾隻菁英、一隻頭目），用固定的擺放讓畫面可重現：
## 1. 沒有霧：每隻怪都畫出來（截圖 01_clear）。
## 2. 玩家東邊放一個霧區、漸變完：霧裡的一般怪與菁英不畫、霧外照畫，頭目在霧裡照畫；霧裡放一個
##    紅色預警圈（截圖 02_fog：預警圈與頭目看得清楚）。不減速。
## 3. 玩家走進霧區中心：身邊 3 公尺內的怪畫出來、再遠的不畫（截圖 03_inside：玩家身邊的霧挖空）。
## 4. 照時間表冒出一批：1～2 個、中心在玩家 8～18 公尺內。
## 5. 霧散（災主登場的規則：停用並淡出）：每隻怪又都畫出來（截圖 04_after）。
## 時間表與判定的細節在 tests/unit/test_fog_patches.gd。

const ARENA_SCENE: String = "res://game/arena/arena.tscn"
const MAP_ID: String = "map_ashen_marches"
const SEED: int = 20261126
const START_AT: float = 240.0
## 一般怪的格子：x 從 GRID_MIN.x 每 GRID_STEP 一隻到 GRID_MAX.x，z 同理（相對玩家）。
const GRID_MIN: Vector2 = Vector2(-10.0, -6.0)
const GRID_MAX: Vector2 = Vector2(15.0, 6.0)
const GRID_STEP: float = 2.5
const NORMAL_ID: String = "mob_draugr"
const BOSS_ID: String = "mini_pyre_ravager"
## 菁英與頭目的位置（相對玩家；都在霧區裡）。
const ELITE_SPOTS: Array[Vector2] = [Vector2(6.0, -3.0), Vector2(9.0, 3.0), Vector2(-8.0, 3.0)]
const BOSS_SPOT: Vector2 = Vector2(10.0, -1.0)
## 霧區：玩家東邊。
const FOG_OFFSET: Vector2 = Vector2(8.0, 0.0)
const FOG_RADIUS: float = 6.5
const FOG_LENGTH: float = 60.0
const EPSILON: float = 0.001

var _arena: Arena
var _battle: Battle
var _fog: FogPatches
var _player: Vector2


func run() -> void:
	Arena.map_override = MAP_ID
	Arena.requested_class_id = "swordsman"
	Arena.level_up_draft = false
	Arena.run_loot = false
	Arena.run_meat = false
	get_tree().change_scene_to_file(ARENA_SCENE)
	await wait_frames(3)
	_arena = get_tree().current_scene as Arena
	if not check(_arena != null, "已載入灰燼原野"):
		return
	_battle = _arena.battle
	var hazards: MapHazards = _battle.map_hazards
	if not check(hazards != null and hazards.fog != null, "有局部濃霧"):
		return
	check(_arena.fog_view != null, "有霧的畫面")
	_fog = hazards.fog
	_arena.rng.seed = SEED
	_battle.reseed_combat()
	_battle.combat_enabled = false
	_battle.test_invincible = true
	_arena.set_ambience("noon", "clear")
	var director: SpawnDirector = _battle.director
	director.elapsed = START_AT
	director.spawning_enabled = false
	director._backlog = -1.0e9
	director._boss_spawned.fill(true)
	director.next_elite_at = INF
	director.events.next_squad_at = INF
	director.events.next_defense_at = INF
	director.events.next_siege_at = INF
	_fog.next_at = INF
	_player = _battle.motor.position
	_stage_crowd()
	await wait_seconds(0.5)
	check_equal(_drawn(), _battle.enemies.count, "沒有霧：每隻怪都畫出來（%d 隻）" % _drawn())
	await screenshot("01_clear")
	await _check_fog()
	await _check_inside()
	await _check_schedule()
	await _check_clear_up()


## 一般怪的格子、幾隻菁英、一隻頭目，全部不會動。
func _stage_crowd() -> void:
	var enemies: EnemyManager = _battle.enemies
	enemies.clear()
	var normal: int = enemies.type_index_of(NORMAL_ID)
	var boss: int = enemies.type_index_of(BOSS_ID)
	var elite: int = -1
	for type: int in enemies.type_rank.size():
		if enemies.type_rank[type] == EnemyManager.RANK_ELITE:
			elite = type
			break
	check(normal >= 0 and boss >= 0 and elite >= 0, "找得到一般怪、菁英、頭目")
	for type: int in [normal, boss, elite]:
		enemies.type_speed[type] = 0.0
	var x: float = GRID_MIN.x
	while x <= GRID_MAX.x + EPSILON:
		var z: float = GRID_MIN.y
		while z <= GRID_MAX.y + EPSILON:
			var offset: Vector2 = Vector2(x, z)
			if offset.length() > 2.0:
				enemies.spawn(normal, _player + offset)
			z += GRID_STEP
		x += GRID_STEP
	for spot: Vector2 in ELITE_SPOTS:
		enemies.spawn(elite, _player + spot)
	enemies.spawn(boss, _player + BOSS_SPOT)


func _check_fog() -> void:
	var now: float = _battle.director.elapsed
	var center: Vector2 = _player + FOG_OFFSET
	_fog.add_patch(center, FOG_RADIUS, now, now + FOG_LENGTH)
	await wait_seconds(_fog.fade + 0.3)
	check_equal(_arena.fog_view.shown_count(), 1, "畫出一個霧區")
	var expected: int = _expected_hidden()
	check(expected > 10, "霧裡有一般怪與菁英（%d 隻）" % expected)
	check_equal(_drawn(), _battle.enemies.count - expected, "霧裡的不畫、霧外的照畫")
	var enemies: EnemyManager = _battle.enemies
	var boss: int = enemies.type_index_of(BOSS_ID)
	check_equal(_arena._enemy_view.visible_count(boss), 1, "頭目在霧裡照畫")
	var elite_hidden: int = 0
	for index: int in enemies.count:
		if enemies.type_rank[enemies.types[index]] == EnemyManager.RANK_ELITE:
			if _fog.conceals_enemy(enemies, index):
				elite_hidden += 1
	check_equal(elite_hidden, 2, "霧裡的兩隻菁英藏住、霧外的一隻照畫")
	check(absf(_battle.motor.speed_scale - 1.0) < EPSILON, "霧不減速")
	_battle.hazards.add_circle(center + Vector2(-1.0, 2.0), 3.0, 5.0, 1.0)
	await wait_seconds(1.0)
	await screenshot("02_fog")


func _check_inside() -> void:
	var center: Vector2 = _fog.centers[0]
	_battle.motor.position = center
	_arena.camera.snap_to(center)
	await wait_seconds(0.5)
	var near_shown: int = 0
	var far_hidden: int = 0
	var enemies: EnemyManager = _battle.enemies
	for index: int in enemies.count:
		if enemies.type_rank[enemies.types[index]] >= EnemyManager.RANK_MINIBOSS:
			continue
		var position: Vector2 = enemies.positions[index]
		if position.distance_to(center) > FOG_RADIUS:
			continue
		var hidden: bool = _fog.conceals_enemy(enemies, index)
		if position.distance_to(center) <= _fog.reveal_radius:
			near_shown += 0 if hidden else 1
		elif hidden:
			far_hidden += 1
	check(near_shown > 0, "玩家身邊 3 公尺內的怪看得見（%d 隻）" % near_shown)
	check(far_hidden > 0, "霧裡再遠的看不見（%d 隻）" % far_hidden)
	check_equal(_drawn(), enemies.count - _expected_hidden(), "畫出來的照判定")
	await screenshot("03_inside")
	_battle.motor.position = _player
	_arena.camera.snap_to(_player)


func _check_schedule() -> void:
	var before: int = _fog.spawn_times.size()
	var patches_before: int = _fog.centers.size()
	_fog.next_at = _battle.director.elapsed + 0.3
	await wait_seconds(0.6)
	check_equal(_fog.spawn_times.size(), before + 1, "照時間表冒出一批")
	var added: int = _fog.centers.size() - patches_before
	check(added >= 1 and added <= 2, "一批 1～2 個（%d 個）" % added)
	for k: int in range(patches_before, _fog.centers.size()):
		var reach: float = _fog.centers[k].distance_to(_player)
		check(reach >= 8.0 - EPSILON and reach <= 18.0 + EPSILON, "中心離玩家 %.1f 公尺" % reach)
	print("[ash_storm] 時間表的霧區：%s" % [_fog.centers])


func _check_clear_up() -> void:
	_fog.halt(_battle.director.elapsed)
	await wait_seconds(_fog.fade + 0.3)
	check_equal(_fog.centers.size(), 0, "霧散了")
	check_equal(_arena.fog_view.shown_count(), 0, "霧的畫面收起來")
	check_equal(_drawn(), _battle.enemies.count, "每隻怪又都畫出來")
	await screenshot("04_after")


## 目前畫出幾隻怪（所有種類的實例數加總）。
func _drawn() -> int:
	var total: int = 0
	for type: int in _battle.enemies.type_rank.size():
		total += _arena._enemy_view.visible_count(type)
	return total


## 照判定應該藏住幾隻。
func _expected_hidden() -> int:
	var hidden: int = 0
	for index: int in _battle.enemies.count:
		if _fog.conceals_enemy(_battle.enemies, index):
			hidden += 1
	return hidden
