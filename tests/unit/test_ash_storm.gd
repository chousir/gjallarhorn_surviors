extends "res://tests/fixtures/baseline_test.gd"
## 灰燼風暴（SX-22）：開始、預告、順延與結束的時間點（頭目時間照快照的灰燼原野：2:30、5:00、7:30、
## 10:00，災主 12:00），災主登場後停下，移速倍率只套在玩家身上、不扣血，畫面強度的漸變。
## 風暴的設定寫在測試裡（不跟著地圖檔的數值改）。

const MAP_ID: String = "map_ashen_marches"
const DELTA: float = 1.0 / 60.0
const TICK: float = 0.25
const VIEW: Rect2 = Rect2(-24.0, -14.0, 48.0, 28.0)
const EPSILON: float = 0.001
const CONFIG: Dictionary = {
	"first_time": 180.0,
	"interval": 120.0,
	"duration": 20.0,
	"warning_time": 3.0,
	"move_multiplier": 0.8,
	"fade": 2.0,
	"fog_density": 0.03,
	"fog_color": "5e534c",
	"ambient_scale": 0.55,
	"sun_scale": 0.45,
}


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
		Rng.new(31),
		GameData.skills
	)
	battle.combat_enabled = false
	battle.director = SpawnDirector.new(battle, GameData.get_map(MAP_ID), GameData.balance)
	battle.director.spawning_enabled = false
	battle.director.events.next_siege_at = INF
	battle.director.events.next_squad_at = INF
	battle.director.events.next_defense_at = INF
	battle.director.next_elite_at = INF
	battle.director._boss_spawned.fill(true)
	battle.director._backlog = -1.0e9
	return battle


func _with_storm(battle: Battle) -> AshStorm:
	var hazards: MapHazards = MapHazards.new()
	hazards.rng = Rng.new(1)
	hazards.storm = AshStorm.new(CONFIG)
	battle.map_hazards = hazards
	return hazards.storm


func test_schedule_postpones_around_bosses_and_stops_at_calamity() -> void:
	var battle: Battle = _open_battle()
	var director: SpawnDirector = battle.director
	var storm: AshStorm = AshStorm.new(CONFIG)
	var warnings: Array[float] = []
	var ends: Array[float] = []
	var was_active: bool = false
	var read: int = 0
	var placed: bool = false
	var t: float = 0.0
	while t < 900.0:
		t += TICK
		director.elapsed = t
		if t >= 720.0 and not placed:
			placed = director.place_boss(battle, "boss_frostmane", Vector2(20.0, 0.0)) != null
		storm.step(battle)
		while read < director.history.size():
			if str(director.history[read].get("kind", "")) == AshStorm.ANNOUNCE_WARNING:
				warnings.append(t)
			read += 1
		if was_active and not storm.active:
			ends.append(t)
		was_active = storm.active
	assert_true(placed, "災主登場")
	assert_eq(
		storm.start_times,
		PackedFloat32Array([180.0, 320.0, 470.0, 620.0]),
		"3:00、5:20、7:50、10:20（頭目前後 20 秒順延）"
	)
	assert_eq(warnings, [177.0, 317.0, 467.0, 617.0] as Array[float], "開始前 3 秒預告")
	assert_eq(ends, [200.0, 340.0, 490.0, 640.0] as Array[float], "每次 20 秒")
	assert_true(storm.halted, "災主登場後停用")
	gut.p("風暴：開始 %s、預告 %s" % [storm.start_times, warnings])


func test_calamity_stops_an_active_storm() -> void:
	var battle: Battle = _open_battle()
	var storm: AshStorm = _with_storm(battle)
	battle.director.elapsed = 700.0
	storm.start(700.0)
	assert_almost_eq(battle.map_hazards.speed_multiplier(), 0.8, EPSILON)
	battle.director.place_boss(battle, "boss_frostmane", Vector2(20.0, 0.0))
	storm.step(battle)
	assert_false(storm.active, "正在颳的也停下")
	assert_almost_eq(battle.map_hazards.speed_multiplier(), 1.0, EPSILON)


func test_only_the_player_slows_and_no_damage() -> void:
	var plain: Battle = _open_battle()
	var stormy: Battle = _open_battle()
	var storm: AshStorm = _with_storm(stormy)
	storm.start(stormy.director.elapsed)
	var mobs: Array[int] = []
	for battle: Battle in [plain, stormy]:
		var enemies: EnemyManager = battle.enemies
		mobs.append(enemies.spawn(enemies.type_index_of("mob_draugr"), Vector2(15.0, 5.0)))
	var hp_before: float = stormy.run.hp
	# 玩家站著不動：怪往玩家走，兩局的怪位置應該完全一樣。
	for k: int in 60:
		for battle: Battle in [plain, stormy]:
			battle.move_player(Vector2.ZERO, DELTA)
			battle.step(DELTA, VIEW)
	assert_eq(stormy.enemies.positions[mobs[1]], plain.enemies.positions[mobs[0]], "怪物的移動不受風暴影響")
	assert_ne(plain.enemies.positions[mobs[0]], Vector2(15.0, 5.0), "怪真的有在走")
	# 玩家往左走 1 秒（遠離怪）：有風暴的只走 80%。
	var starts: Array[Vector2] = [plain.motor.position, stormy.motor.position]
	for k: int in 60:
		for battle: Battle in [plain, stormy]:
			battle.move_player(Vector2.LEFT, DELTA)
	var plain_moved: float = plain.motor.position.distance_to(starts[0])
	var stormy_moved: float = stormy.motor.position.distance_to(starts[1])
	assert_gt(plain_moved, 1.0, "沒有風暴的玩家有在走")
	assert_almost_eq(stormy_moved / plain_moved, 0.8, 0.01, "玩家移速 × 0.8")
	assert_eq(stormy.run.hp, hp_before, "風暴不扣血")
	assert_eq(stormy.damage_taken.total(), 0.0, "受傷統計沒有風暴")


func test_intensity_fades_in_and_out() -> void:
	var storm: AshStorm = AshStorm.new(CONFIG)
	assert_eq(storm.intensity(100.0), 0.0, "沒颳的時候是 0")
	storm.start(100.0)
	assert_almost_eq(storm.intensity(101.0), 0.5, EPSILON, "開始後 1 秒：一半")
	assert_almost_eq(storm.intensity(110.0), 1.0, EPSILON, "中間：全開")
	assert_almost_eq(storm.intensity(119.0), 0.5, EPSILON, "結束前 1 秒：一半")
	assert_almost_eq(storm.speed_multiplier(), 0.8, EPSILON)


func test_warning_banner_text() -> void:
	assert_eq(EventHud.TEXT_KEYS.get(AshStorm.ANNOUNCE_WARNING, ""), "UI_ASH_STORM_WARNING")
	assert_ne(tr("UI_ASH_STORM_WARNING"), "UI_ASH_STORM_WARNING", "預告有文字")
	assert_ne(tr(AshStormView.LABEL_KEY), AshStormView.LABEL_KEY, "上方標示有文字")
