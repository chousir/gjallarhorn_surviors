extends AutoTestScenario
## ash_puddles：灰燼原野的水坑（SX-22）。時段固定正午・晴朗、不生怪、玩家無敵：
## 1. 每個水坑都有灰盒；玩家站在最大的水坑旁邊（移速 × 1），截圖 01_beside。
## 2. 玩家站進水坑：移速 × 地圖檔的 move_multiplier（0.8）；水坑裡放一隻不會動的屍鬼（怪物不受影響，
##    單元測試驗證），截圖 02_inside。
## 3. 按住方向鍵往東走出水坑：在水坑裡時變慢、走出去恢復。
## 機制的細節在 tests/unit/test_fog_patches.gd。

const ARENA_SCENE: String = "res://game/arena/arena.tscn"
const MAP_ID: String = "map_ashen_marches"
const SEED: int = 20261129
const MOB_ID: String = "mob_draugr"
const BESIDE: float = 6.0
const WALK_SECONDS: float = 2.0
const EPSILON: float = 0.001

var _arena: Arena
var _battle: Battle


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
	if not check(hazards != null and hazards.puddles != null, "有水坑"):
		return
	var puddles: Puddles = hazards.puddles
	check(_arena.puddle_view != null, "有水坑的灰盒")
	check_equal(_arena.puddle_view.get_child_count(), puddles.size(), "每個水坑都有灰盒")
	_arena.rng.seed = SEED
	_battle.reseed_combat()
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
	if hazards.fog != null:
		hazards.fog.next_at = INF
	_battle.enemies.clear()
	var biggest: int = 0
	for k: int in puddles.size():
		if puddles.radii[k] > puddles.radii[biggest]:
			biggest = k
	var center: Vector2 = puddles.centers[biggest]
	var radius: float = puddles.radii[biggest]
	_place_player(center + Vector2(-(radius + BESIDE), 0.0))
	await wait_seconds(0.3)
	check(absf(_battle.motor.speed_scale - 1.0) < EPSILON, "水坑旁邊：移速 × 1")
	await screenshot("01_beside")
	var enemies: EnemyManager = _battle.enemies
	var mob: int = enemies.type_index_of(MOB_ID)
	enemies.type_speed[mob] = 0.0
	enemies.spawn(mob, center + Vector2(radius * 0.5, -radius * 0.4))
	_place_player(center + Vector2(-radius * 0.4, 0.0))
	await wait_seconds(0.3)
	check(
		absf(_battle.motor.speed_scale - puddles.move_multiplier) < EPSILON,
		"水坑裡：移速 × %.2f（%.2f）" % [puddles.move_multiplier, _battle.motor.speed_scale]
	)
	await screenshot("02_inside")
	await _walk_out(puddles)


## 按住往東走出水坑：每一幀檢查移速倍率和「在不在水坑裡」一致。
func _walk_out(puddles: Puddles) -> void:
	var slowed: int = 0
	var normal: int = 0
	var mismatched: int = 0
	press_action(&"move_right")
	var until: float = Time.get_ticks_msec() + WALK_SECONDS * 1000.0
	while Time.get_ticks_msec() < until:
		await wait_frames(1)
		var inside: bool = puddles.contains(_battle.motor.position)
		var expected: float = puddles.move_multiplier if inside else 1.0
		if absf(_battle.motor.speed_scale - expected) > EPSILON:
			mismatched += 1
		elif inside:
			slowed += 1
		else:
			normal += 1
	release_action(&"move_right")
	check(slowed > 0, "走在水坑裡時變慢（%d 幀）" % slowed)
	check(normal > 0, "走出水坑恢復（%d 幀）" % normal)
	# 位置在移動之後才更新，進出水坑的那一幀倍率會差一幀，最多差 2 幀。
	check(mismatched <= 2, "移速倍率跟著位置（差 %d 幀）" % mismatched)


func _place_player(at: Vector2) -> void:
	_battle.motor.position = at
	_arena.camera.snap_to(at)
