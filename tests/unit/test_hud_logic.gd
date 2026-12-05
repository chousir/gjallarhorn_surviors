extends GutTest
## HUD 邏輯（不建立畫面就能測的部分）：小地圖的座標換算、縮放、標記；時段與天氣；
## 放棄遠征與結算的結果種類；增益圖示的內容；腳下 HP 條的顏色。

const SEED: int = 77
const EPSILON: float = 0.0001
const MAP_SIZE: Vector2 = Vector2(260.0, 260.0)
const GRUNT: String = "mob_test_grunt"


func _battle() -> Battle:
	var map: ArenaMap = ArenaMap.from_layout(GameData.get_map("map_test_arena").get("layout", {}))
	var battle: Battle = Battle.new(
		map,
		GameData.get_class_data("swordsman"),
		GameData.map_monsters("map_test_arena"),
		GameData.balance,
		Rng.new(SEED),
		GameData.skills
	)
	battle.spawner.enabled = false
	return battle


func _minimap(battle: Battle) -> MinimapHud:
	var minimap: MinimapHud = MinimapHud.new()
	minimap.setup(battle, GameData.get_balance_section("minimap"))
	autofree(minimap)
	return minimap


# ---- 小地圖（S1.4-10） ----


func test_world_to_map() -> void:
	var center: Vector2 = Vector2(10.0, -5.0)
	assert_eq(MinimapHud.world_to_map(center, center, 60.0, MAP_SIZE), MAP_SIZE * 0.5, "玩家在正中央")
	assert_almost_eq(
		MinimapHud.world_to_map(center + Vector2(30.0, 0.0), center, 60.0, MAP_SIZE),
		Vector2(260.0, 130.0),
		Vector2.ONE * EPSILON,
		"右邊半個寬度 = 右緣"
	)
	assert_almost_eq(
		MinimapHud.world_to_map(center + Vector2(0.0, -15.0), center, 60.0, MAP_SIZE),
		Vector2(130.0, 65.0),
		Vector2.ONE * EPSILON,
		"−Z（北方）在上面"
	)


func test_coordinates_start_at_top_left() -> void:
	var bounds: Rect2 = Rect2(-90.0, -90.0, 180.0, 180.0)
	assert_eq(MinimapHud.coordinates(Vector2(-90.0, -90.0), bounds), Vector2i(0, 0), "左上角 (0, 0)")
	assert_eq(MinimapHud.coordinates(Vector2(8.6, 53.2), bounds), Vector2i(98, 143), "取整數")


func test_zoom_levels_clamp() -> void:
	var battle: Battle = _battle()
	var minimap: MinimapHud = _minimap(battle)
	var spans: Array = GameData.get_balance_section("minimap").get("spans", [])
	assert_gt(spans.size(), 1, "至少兩級縮放")
	assert_eq(
		minimap.zoom_index, int(GameData.get_balance_section("minimap")["default_zoom"]), "預設級數"
	)
	while minimap.zoom_in():
		pass
	assert_eq(minimap.zoom_index, 0, "放大到底")
	assert_false(minimap.can_zoom_in(), "不能再放大")
	assert_almost_eq(minimap.span(), float(spans[0]), EPSILON, "最小範圍")
	while minimap.zoom_out():
		pass
	assert_eq(minimap.zoom_index, spans.size() - 1, "縮小到底")
	assert_false(minimap.zoom_out(), "不能再縮小")
	assert_almost_eq(minimap.span(), float(spans[-1]), EPSILON, "最大範圍")


func test_markers_for_chests_elites_and_bosses() -> void:
	var battle: Battle = _battle()
	battle.loot_enabled = true
	var minimap: MinimapHud = _minimap(battle)
	battle.chests.drop_at(battle.motor.position + Vector2(20.0, 0.0), battle.map)
	battle.chests.drop_at(battle.motor.position + Vector2(-25.0, 4.0), battle.map)
	var grunt: int = battle.enemies.type_ids.find(GRUNT)
	battle.enemies.spawn(grunt, battle.motor.position + Vector2(3.0, 0.0))
	battle.enemies.spawn(
		battle.enemies.type_elite[grunt], battle.motor.position + Vector2(5.0, 0.0)
	)
	minimap.collect_markers()
	assert_eq(minimap.chest_points.size(), 2, "每一個寶箱都標出來")
	assert_eq(minimap.elite_points.size(), 1, "菁英一個（一般怪不標）")
	assert_eq(minimap.boss_points.size(), 0, "沒有頭目")
	assert_eq(minimap.center, battle.motor.position, "以玩家為中心")
	battle.loot_enabled = false
	minimap.collect_markers()
	assert_eq(minimap.chest_points.size(), 0, "戰利品關閉時不標寶箱")


func test_boss_marker() -> void:
	var map: ArenaMap = ArenaMap.from_layout(
		GameData.get_map("map_ashen_marches").get("layout", {})
	)
	var battle: Battle = Battle.new(
		map,
		GameData.get_class_data("swordsman"),
		GameData.map_monsters("map_ashen_marches"),
		GameData.balance,
		Rng.new(SEED),
		GameData.skills
	)
	battle.director = SpawnDirector.new(
		battle, GameData.get_map("map_ashen_marches"), GameData.balance
	)
	var minimap: MinimapHud = _minimap(battle)
	battle.director.place_boss(
		battle, "mini_pyre_ravager", battle.motor.position + Vector2(10.0, 0.0)
	)
	minimap.collect_markers()
	assert_eq(minimap.boss_points.size(), 1, "頭目標出來")


# ---- 時段與天氣（SV-02） ----


func test_ambience_pick_is_seeded_and_covers_all() -> void:
	var config: Dictionary = GameData.get_balance_section("ambience")
	var first: RunAmbience = RunAmbience.pick(config, Rng.new(5))
	var again: RunAmbience = RunAmbience.pick(config, Rng.new(5))
	assert_eq(first.time_id + first.weather_id, again.time_id + again.weather_id, "同種子同結果")
	var seen: Dictionary = {}
	for seed_value: int in 400:
		var ambience: RunAmbience = RunAmbience.pick(config, Rng.new(seed_value))
		seen[ambience.time_id + "/" + ambience.weather_id] = true
	var combos: int = (config["times"] as Array).size() * (config["weathers"] as Array).size()
	assert_eq(seen.size(), combos, "每種組合都抽得到（%d 種）" % combos)


func test_ambience_strings_and_apply() -> void:
	var config: Dictionary = GameData.get_balance_section("ambience")
	for key: String in ["times", "weathers"]:
		var prefix: String = "AMBIENCE_TIME_" if key == "times" else "AMBIENCE_WEATHER_"
		for entry: Dictionary in config[key]:
			var string_key: String = prefix + str(entry["id"]).to_upper()
			assert_ne(TranslationServer.translate(string_key), string_key, "有翻譯：%s" % string_key)
	var environment: Environment = Environment.new()
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	autofree(sun)
	var misty: RunAmbience = RunAmbience.make(config, "dusk", "mist")
	misty.apply(environment, sun)
	assert_true(environment.fog_enabled, "起霧有霧")
	assert_eq(misty.label(), "黃昏・起霧", "標示文字")
	RunAmbience.make(config, "noon", "clear").apply(environment, sun)
	assert_false(environment.fog_enabled, "晴朗沒有霧")
	assert_eq(RunAmbience.make(config, "nope", "clear").label(), "", "不存在的時段沒有文字")


# ---- 放棄遠征與結算 ----


func test_abandon_ends_run() -> void:
	var battle: Battle = _battle()
	battle.step(0.1, ViewFrame.from_rect(Rect2(-10.0, -10.0, 20.0, 20.0)))
	var elapsed: float = battle.run.elapsed
	assert_eq(ResultPanel.outcome_of(battle.run), ResultPanel.OUTCOME_DEFEAT, "還沒結束時當作陣亡")
	battle.run.abandoned = true
	assert_true(battle.is_over(), "放棄遠征 = 戰鬥結束")
	battle.step(0.1, ViewFrame.from_rect(Rect2(-10.0, -10.0, 20.0, 20.0)))
	assert_eq(battle.run.elapsed, elapsed, "之後不再推進")
	assert_eq(ResultPanel.outcome_of(battle.run), ResultPanel.OUTCOME_ABANDONED, "結果：放棄遠征")
	battle.run.cleared = true
	assert_eq(ResultPanel.outcome_of(battle.run), ResultPanel.OUTCOME_CLEARED, "通關優先")


# ---- 增益圖示（SV-03）與腳下 HP 條 ----


func test_buff_entries() -> void:
	var battle: Battle = _battle()
	assert_eq(BuffBarHud.entries(battle).size(), 0, "沒有增益")
	var buff_skill: SkillInstance = null
	for skill_id: String in GameData.skills:
		var data: Dictionary = GameData.skills[skill_id]
		if str(data.get("behavior", "")) == "buff" and str(data.get("class", "")) == "swordsman":
			buff_skill = battle.learn_skill(data)
			break
	assert_not_null(buff_skill, "劍士有增益技能")
	buff_skill.effect_remaining = 4.2
	battle.run.shield = 12.3
	var entries: Array[Dictionary] = BuffBarHud.entries(battle)
	assert_eq(entries.size(), 2, "增益技能 + 護盾")
	assert_eq(str(entries[0][BuffBarHud.KEY_BADGE]), "5", "剩餘秒數無條件進位")
	assert_eq(str(entries[1][BuffBarHud.KEY_BADGE]), "13", "護盾量")


func test_foot_bar_color() -> void:
	assert_true(FootHpBar.color_for(1.0).is_equal_approx(FootHpBar.HIGH_COLOR), "滿血綠色")
	assert_true(FootHpBar.color_for(0.5).is_equal_approx(FootHpBar.MID_COLOR), "一半黃色")
	assert_true(FootHpBar.color_for(0.1).is_equal_approx(FootHpBar.LOW_COLOR), "低血紅色")
