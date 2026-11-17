extends AutoTestScenario
## wave_surround（WP3.5，D-11）：圍攻潮。把時間撥到 1:58，讓第一波在 2:00 發動：
## 1. 預告：橫幅「圍攻潮即將來襲！」、畫面邊緣閃紅（截圖 01_warning）。
## 2. 發動：1 秒內場上增加的怪 ≥ 該波數量的 80%，四個象限各 ≥ 15%，生成當下沒有一隻在畫面內；
##    等 2 秒讓怪走進畫面，截圖 02_surrounded（四面都有怪圍上來）。
## 玩家無敵、不攻擊；一般生成停止（只看事件）。

const ARENA_SCENE: String = "res://game/arena/arena.tscn"
const MAP_ID: String = "map_ashen_marches"
const SEED: int = 20261117
const START_AT: float = 117.5
const WAIT_LIMIT: float = 6.0
const WALK_IN_TIME: float = 2.0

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
	var director: SpawnDirector = _battle.director
	if not check(director != null, "有生成導演"):
		return
	_arena.rng.seed = SEED
	_battle.reseed_combat()
	_battle.combat_enabled = false
	_arena.debug_panel.set_invincible(true)
	_battle.enemies.clear()
	# 只留圍攻潮：一般生成的積欠清掉、頭目與其他事件延後。
	director.elapsed = START_AT
	director._backlog = -1.0e9
	director._boss_spawned.fill(true)
	director.next_elite_at = INF
	director.events.next_squad_at = INF
	director.events.next_defense_at = INF
	var events: EventDirector = director.events
	await _wait_until(func() -> bool: return events.warning_active)
	check(events.warning_active, "預告開始")
	check(_arena.hud.event_hud.edge_flash.visible, "畫面邊緣閃紅")
	check_equal(_arena.hud.event_hud.banner_text, tr("UI_SIEGE_WARNING"), "預告橫幅")
	await wait_seconds(0.35)
	await screenshot("01_warning")
	var before: int = _battle.enemies.count
	await _wait_until(func() -> bool: return events.sieges > 0)
	var wanted: int = events.siege_count(events.last_siege_at)
	var view: Rect2 = _arena.camera.view_bounds()
	var on_screen: int = 0
	for index: int in range(before, _battle.enemies.count):
		if view.has_point(_battle.enemies.positions[index]):
			on_screen += 1
	check_equal(on_screen, 0, "生成當下沒有一隻在畫面內")
	check(not events.warning_active, "預告結束")
	await wait_seconds(1.0)
	var added: int = _battle.enemies.count - before
	check(added >= ceili(wanted * 0.8), "1 秒內增加 %d 隻（這波 %d 隻）≥ 80%%" % [added, wanted])
	var quadrants: PackedInt32Array = [0, 0, 0, 0]
	var center: Vector2 = _battle.motor.position
	for index: int in range(before, _battle.enemies.count):
		var offset: Vector2 = _battle.enemies.positions[index] - center
		quadrants[(1 if offset.x >= 0.0 else 0) + (2 if offset.y >= 0.0 else 0)] += 1
	for quadrant: int in quadrants:
		check(quadrant >= added * 0.15, "四個象限各 ≥ 15%%：%s" % quadrants)
	print("[wave_surround] 這波 %d 隻、1 秒內增加 %d、象限 %s" % [wanted, added, quadrants])
	await wait_seconds(WALK_IN_TIME)
	await screenshot("02_surrounded")


func _wait_until(condition: Callable) -> void:
	var waited: float = 0.0
	while not condition.call() and waited < WAIT_LIMIT:
		await wait_frames(1)
		waited += get_process_delta_time()
