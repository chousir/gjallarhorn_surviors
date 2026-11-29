extends AutoTestScenario
## deeps_layout：廢棄礦坑的版面、室內光照、小地圖，以及怪群在通道中流動的截圖序列。
## 1. 出生點（中央大廳）：固定的室內光照（不抽時段天氣，上方標示「地底・礦燈」）、礦燈與玩家光源、
##    小地圖畫出岩壁（截圖 01_hall）；小地圖縮到最小（看得到整張礦坑的輪廓，截圖 02_minimap）。
## 2. 流動：玩家移到北岩脊南邊的空地（開闊的大廳，岩柱之間），時間撥到 4:00，生成導演照礦坑的波次表
##    生怪；玩家無敵、不攻擊，怪會繞過岩柱一路走到玩家身邊。每 3 秒截一張（03_flow_1～4），檢查：
##    - 畫面內的怪越來越多；
##    - 沒有一隻怪的中心在岩壁或礦車裡；
##    - 最後一張時，從東西兩邊走過來的怪都有（玩家左右兩側各 ≥ 3 隻）。
## 3. 遮擋：玩家貼著一塊岩塊的北面站（鏡頭從南邊斜看，岩塊會擋住後面一小段地面），截圖 04_against_wall，
##    確認玩家與身邊的怪沒有被岩塊蓋住（灰盒岩壁高 1.2）。
## 4. 施法光源：回到流動的空地、打開戰鬥（魔法師的魔力彈普攻會點起動態光源），等到畫面上有施法光源時
##    截圖 05_cast_light，確認暗處的怪被照亮（室內光照「較暗，凸顯動態光源」）。
## 5. 全圖俯視：換一台正上方的正交鏡頭照整張礦坑（截圖 06_overview：大廳、岩脊、岩柱與軌道的配置）。
## 卡住比例與轉角的數字在 headless 的 tests/integration/test_deeps_flow.gd。

const ARENA_SCENE: String = "res://game/arena/arena.tscn"
const MAP_ID: String = "map_nidavellir_deeps"
const SEED: int = 20261122
const START_AT: float = 240.0
## 北岩脊南邊的空地（格子 36, 13）的世界座標：−72 + 36 × 2 + 1、−72 + 13 × 2 + 1。
const DRIFT_POINT: Vector2 = Vector2(1.0, -45.0)
const FLOW_SHOTS: int = 4
const FLOW_INTERVAL: float = 3.0
const SIDE_MIN: int = 3
## 北邊的一塊岩塊（格子 42～44 欄、7～10 列）：北面 z = −72 + 7 × 2，玩家站在 x = −72 + 43 × 2 + 1。
const WALL_NORTH_Z: float = -58.0
const WALL_X: float = 15.0
## 全圖俯視的鏡頭高度與畫面邊緣多留的寬度。
const OVERVIEW_HEIGHT: float = 120.0
const OVERVIEW_MARGIN: float = 4.0
## 等施法光源最多幾秒。
const LIGHT_WAIT: float = 6.0

var _arena: Arena
var _battle: Battle


func run() -> void:
	Arena.map_override = MAP_ID
	Arena.requested_class_id = "mage"
	Arena.level_up_draft = false
	Arena.run_loot = false
	Arena.run_meat = false
	get_tree().change_scene_to_file(ARENA_SCENE)
	await wait_frames(3)
	_arena = get_tree().current_scene as Arena
	if not check(_arena != null, "已載入廢棄礦坑"):
		return
	_battle = _arena.battle
	if not check(_battle.director != null, "有生成導演（暫用的波次表）"):
		return
	_arena.rng.seed = SEED
	_battle.reseed_combat()
	_battle.combat_enabled = false
	_arena.debug_panel.set_invincible(true)
	_battle.enemies.clear()
	_battle.director._backlog = -1.0e9
	# 地圖危險（礦車、落石）另有 deeps_hazards 情境；這裡只看版面與流動，關掉免得礦車撞死怪。
	_battle.map_hazards = null
	if _arena.cart_view != null:
		_arena.cart_view.visible = false
	await _check_hall()
	await _check_flow()
	await _check_against_wall()
	await _check_cast_light()
	await _check_overview()


## 正上方的正交鏡頭，照到整個地圖邊界。
func _check_overview() -> void:
	var bounds: Rect2 = _battle.map.bounds
	var center: Vector2 = bounds.get_center()
	var overview: Camera3D = Camera3D.new()
	overview.projection = Camera3D.PROJECTION_ORTHOGONAL
	overview.size = bounds.size.y + OVERVIEW_MARGIN
	overview.far = OVERVIEW_HEIGHT * 2.0
	_arena.add_child(overview)
	overview.global_position = Vector3(center.x, OVERVIEW_HEIGHT, center.y)
	overview.rotation = Vector3(-PI / 2.0, 0.0, 0.0)
	overview.make_current()
	await wait_seconds(0.5)
	check(overview.is_current(), "俯視鏡頭生效")
	await screenshot("06_overview")


func _check_cast_light() -> void:
	_battle.motor.position = DRIFT_POINT
	_arena.camera.snap_to(DRIFT_POINT)
	_battle.combat_enabled = true
	var view: SkillView = _arena.get_node("%SkillView") as SkillView
	var waited: float = 0.0
	while waited < LIGHT_WAIT and view.visible_counts()["lights"] == 0:
		await wait_frames(1)
		waited += get_process_delta_time()
	var lights: int = view.visible_counts()["lights"]
	print("[deeps_layout] 施法光源 %d 盞（等了 %.2f 秒）" % [lights, waited])
	check(lights > 0, "魔力彈點起施法光源（%d 盞）" % lights)
	await screenshot("05_cast_light")


func _check_against_wall() -> void:
	var spot: Vector2 = Vector2(WALL_X, WALL_NORTH_Z - _battle.motor.radius - 0.05)
	_battle.motor.position = spot
	_arena.camera.snap_to(spot)
	await wait_seconds(1.0)
	var resolved: Vector2 = _battle.map.resolve_circle(spot, _battle.motor.radius)
	check(resolved.distance_to(spot) < 0.01, "玩家站在牆邊、沒有被推開")
	await screenshot("04_against_wall")


func _check_hall() -> void:
	var map: ArenaMap = _battle.map
	check(map.tiles != null, "版面是格子描述")
	check_equal(_arena.ambience.label(), tr("AMBIENCE_UNDERGROUND"), "室內光照的標示")
	check_equal(_arena.hud.ambience_label.text, tr("AMBIENCE_UNDERGROUND"), "上方顯示「地底・礦燈」")
	var lighting: Dictionary = GameData.get_map(MAP_ID).get("lighting", {})
	var sun: DirectionalLight3D = _arena.get_node("Sun")
	check(
		is_equal_approx(sun.light_energy, float(lighting.get("sun_energy", -1.0))),
		"太陽照地圖檔的固定亮度（%.2f）" % sun.light_energy
	)
	check_equal(
		_arena.dressing.lamp_lights.size(), map.tiles.decor_points("lamp").size(), "每盞礦燈都有光源"
	)
	check(_arena.dressing.player_light != null, "玩家身上有光源")
	print(
		(
			"[deeps_layout] 方塊 %d 個、礦燈 %d 盞、軌道 %d 格"
			% [
				map.boxes.size(),
				_arena.dressing.lamp_lights.size(),
				map.tiles.decor_points("rail").size()
			]
		)
	)
	await wait_seconds(1.0)
	await screenshot("01_hall")
	var minimap: MinimapHud = _arena.hud.minimap
	while minimap.zoom_out():
		pass
	await wait_seconds(0.2)
	check(minimap.span() >= map.bounds.size.x * 0.5, "小地圖縮到看得到大半張礦坑")
	await screenshot("02_minimap")
	while minimap.zoom_in():
		pass


func _check_flow() -> void:
	_battle.motor.position = DRIFT_POINT
	_arena.camera.snap_to(DRIFT_POINT)
	_battle.enemies.flow.rebuild_now(DRIFT_POINT)
	var director: SpawnDirector = _battle.director
	director.elapsed = START_AT
	director._backlog = 0.0
	director._boss_spawned.fill(true)
	director.next_elite_at = INF
	director.events.next_squad_at = INF
	director.events.next_defense_at = INF
	director.events.next_siege_at = INF
	var previous: int = -1
	for shot: int in FLOW_SHOTS:
		await wait_seconds(FLOW_INTERVAL)
		var view: Rect2 = _arena.camera.view_bounds()
		var on_screen: int = 0
		var inside_wall: int = 0
		var left: int = 0
		var right: int = 0
		var player: Vector2 = _battle.motor.position
		for index: int in _battle.enemies.count:
			var position: Vector2 = _battle.enemies.positions[index]
			if _battle.map.overlaps_circle(position, 0.05):
				inside_wall += 1
			if view.has_point(position):
				on_screen += 1
				if position.x < player.x - 2.0:
					left += 1
				elif position.x > player.x + 2.0:
					right += 1
		print(
			(
				"[deeps_layout] 流動 %d：場上 %d、畫面內 %d（左 %d、右 %d）、卡在牆裡 %d、回收 %d、抽不到位置 %d"
				% [
					shot + 1,
					_battle.enemies.count,
					on_screen,
					left,
					right,
					inside_wall,
					_battle.spawner.recycled_total,
					_battle.spawner.pick_failures
				]
			)
		)
		check_equal(inside_wall, 0, "第 %d 張：沒有怪的中心在岩壁或礦車裡" % (shot + 1))
		check(on_screen >= previous, "第 %d 張：畫面內的怪越來越多（%d）" % [shot + 1, on_screen])
		previous = on_screen
		await screenshot("03_flow_%d" % (shot + 1))
		if shot == FLOW_SHOTS - 1:
			check(left >= SIDE_MIN and right >= SIDE_MIN, "東西兩側都有怪走過來（左 %d、右 %d）" % [left, right])
