extends AutoTestScenario
## ash_storm：灰燼原野的灰燼風暴（SX-22）。時段固定正午・晴朗，時間撥到 4:00 讓怪生出來（玩家無敵、
## 不攻擊），然後：
## 1. 風暴前截圖 01_clear（對照用），記下霧與光。
## 2. 把下一次風暴提前到 3.5 秒後：預告的橫幅（截圖 02_warning）。
## 3. 風暴全開（漸變完）：上方標示換成「灰燼風暴」、霧變濃、光變暗、玩家移速照地圖檔（現在 × 1，不減速）；
##    放一個紅色預警圈，
##    截圖 03_storm 看怪物與預警是否仍看得清楚。
## 4. 提前結束：標示、霧與光回到原本的天氣（截圖 04_after）。
## 時間點與順延的細節在 tests/unit/test_ash_storm.gd。

const ARENA_SCENE: String = "res://game/arena/arena.tscn"
const MAP_ID: String = "map_ashen_marches"
const SEED: int = 20261126
const START_AT: float = 240.0
const CROWD_WAIT: float = 5.0
const LEAD: float = 3.5
const EPSILON: float = 0.001

var _arena: Arena
var _battle: Battle
var _environment: Environment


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
	if not check(hazards != null and hazards.storm != null, "有灰燼風暴"):
		return
	check(_arena.storm_view != null, "有風暴的畫面")
	_environment = (_arena.get_node("WorldEnvironment") as WorldEnvironment).environment
	_arena.rng.seed = SEED
	_battle.reseed_combat()
	_battle.combat_enabled = false
	_battle.test_invincible = true
	_arena.set_ambience("noon", "clear")
	var director: SpawnDirector = _battle.director
	director.elapsed = START_AT
	director._boss_spawned.fill(true)
	director.next_elite_at = INF
	director.events.next_squad_at = INF
	director.events.next_defense_at = INF
	director.events.next_siege_at = INF
	hazards.storm.next_at = INF
	await wait_seconds(CROWD_WAIT)
	var base_fog: float = _environment.fog_density if _environment.fog_enabled else 0.0
	var base_ambient: float = _environment.ambient_light_energy
	var base_label: String = _arena.hud.ambience_label.text
	print("[ash_storm] 風暴前：霧 %.4f、環境光 %.2f、標示「%s」" % [base_fog, base_ambient, base_label])
	await screenshot("01_clear")
	await _check_storm(hazards.storm, base_fog, base_ambient, base_label)


func _check_storm(
	storm: AshStorm, base_fog: float, base_ambient: float, base_label: String
) -> void:
	var director: SpawnDirector = _battle.director
	storm.next_at = director.elapsed + LEAD
	await wait_seconds(LEAD - storm.warning_time + 0.5)
	check_equal(_arena.hud.event_hud.banner_text, tr("UI_ASH_STORM_WARNING"), "預告的橫幅")
	check(not storm.active, "預告時還沒開始")
	await screenshot("02_warning")
	await wait_seconds(storm.warning_time - 0.5 + storm.fade + 0.5)
	check(storm.active, "風暴開始了")
	check(
		is_equal_approx(_arena.storm_view.shown_intensity, 1.0),
		"漸變完（%.2f）" % _arena.storm_view.shown_intensity
	)
	check_equal(_arena.hud.ambience_label.text, tr(AshStormView.LABEL_KEY), "上方標示換成灰燼風暴")
	check(_environment.fog_enabled and _environment.fog_density > base_fog, "霧變濃")
	check(_environment.ambient_light_energy < base_ambient - EPSILON, "環境光變暗")
	var slow: float = _battle.map_hazards.storm.move_multiplier
	check(
		absf(_battle.motor.speed_scale - slow) < EPSILON,
		"玩家移速 × %.2f（%.2f）" % [slow, _battle.motor.speed_scale]
	)
	var on_screen: int = 0
	var view: Rect2 = _arena.camera.view_bounds()
	for index: int in _battle.enemies.count:
		if view.has_point(_battle.enemies.positions[index]):
			on_screen += 1
	print(
		(
			"[ash_storm] 風暴中：霧 %.4f、環境光 %.2f、畫面內的怪 %d 隻"
			% [_environment.fog_density, _environment.ambient_light_energy, on_screen]
		)
	)
	check(on_screen > 0, "畫面內有怪（%d 隻）" % on_screen)
	_battle.hazards.add_circle(_battle.motor.position + Vector2(4.0, 2.0), 3.0, 5.0, 1.0)
	await wait_seconds(1.0)
	await screenshot("03_storm")
	storm.ends_at = director.elapsed + 0.5
	await wait_seconds(1.0)
	check(not storm.active, "風暴結束")
	check_equal(_arena.storm_view.shown_intensity, 0.0, "畫面回到原本")
	check_equal(_arena.hud.ambience_label.text, base_label, "標示回到原本的時段天氣")
	var fog_now: float = _environment.fog_density if _environment.fog_enabled else 0.0
	check(absf(fog_now - base_fog) < EPSILON, "霧回到原本（%.4f）" % fog_now)
	check(absf(_environment.ambient_light_energy - base_ambient) < EPSILON, "環境光回到原本")
	check(absf(_battle.motor.speed_scale - 1.0) < EPSILON, "移速回到 1")
	await screenshot("04_after")
