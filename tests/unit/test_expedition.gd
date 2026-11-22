extends GutTest
## 遠征選圖與結算（WP4.4；SV-11、S1.8-01～03、SX-08、S1.1-03、SX-02；03-formulas.md 第 15、21 節）：
## Base／Job 經驗曲線與結算經驗的測試向量、角色連升與素質點、等級上限、地圖清單的解鎖條件、
## 難度滑桿的戰利品加成（每一項與合計）與存讀、Session 的結算存檔。

const ROOT: String = "user://test_saves/expedition"
const ASHEN: String = "map_ashen_marches"
const DEEPS: String = "map_nidavellir_deeps"

var _config: Dictionary
var _attributes: Dictionary


func before_all() -> void:
	_config = GameData.get_balance_section("character_level")
	_attributes = GameData.get_balance_section("attributes")


func after_all() -> void:
	Session.clear_character()
	SaveStore.remove_tree(ROOT)


func _difficulty() -> DifficultySettings:
	return DifficultySettings.new(GameData.get_balance_section("difficulty"))


func _character(base_level: int = 1, job_level: int = 0) -> Dictionary:
	return {"base_level": base_level, "base_xp": 0, "job_level": job_level, "job_xp": 0}


## 03-formulas.md 第 21 節的測試向量。
func test_formula_vectors() -> void:
	assert_eq(Formulas.character_xp_to_next(1, 60.0, 40.0, 4.0), 104, "Base Lv.1 → 2 要 104")
	assert_eq(Formulas.character_xp_to_next(10, 60.0, 40.0, 4.0), 860, "Base Lv.10 → 11 要 860")
	assert_eq(Formulas.character_xp_to_next(0, 100.0, 60.0, 4.0), 100, "Job Lv.0 → 1 要 100")
	assert_eq(Formulas.character_xp_to_next(10, 100.0, 60.0, 4.0), 1100, "Job Lv.10 → 11 要 1100")
	assert_eq(Formulas.expedition_base_xp(5136.0, 0.35, false, 0.25), 1797, "整局 Lv.30 陣亡")
	assert_eq(Formulas.expedition_base_xp(5136.0, 0.35, true, 0.25), 2247, "同樣經驗通關 ×1.25")
	assert_eq(Formulas.expedition_base_xp(20.0, 0.35, false, 0.25), 7, "0.35 × 20 不因浮點少給")
	assert_eq(Formulas.expedition_base_xp(0.0, 0.35, true, 0.25), 0, "沒撿到經驗")
	assert_eq(Formulas.expedition_base_xp(-5.0, 0.35, false, 0.25), 0, "負數當 0")
	assert_eq(Formulas.expedition_job_xp(2247, 0.5), 1123, "Job = Base × 0.5")
	# 用 balance.json 的值：讀到的係數就是第 21 節寫的。
	assert_eq(CharacterProgress.base_xp_to_next(1, _config), 104, "balance.json 的 Base 曲線")
	assert_eq(CharacterProgress.job_xp_to_next(0, _config), 100, "balance.json 的 Job 曲線")
	var gained: Dictionary = CharacterProgress.rewards(5136.0, true, _config)
	assert_eq(int(gained[CharacterProgress.KEY_BASE_XP]), 2247, "結算 Base 經驗")
	assert_eq(int(gained[CharacterProgress.KEY_JOB_XP]), 1123, "結算 Job 經驗")


## 一次結算可以連升好幾級，多的經驗留著；Base 每一級的素質點加到 unspent_points。
func test_apply_levels_up_several_times() -> void:
	var character: Dictionary = _character()
	character["unspent_points"] = 2
	# Base：104 + 156 + 216 = 476 → Lv.4，再多 10。Job：100 + 164 = 264 → Lv.2，再多 6。
	var summary: Dictionary = CharacterProgress.apply(character, 486, 270, _config, _attributes)
	assert_eq(int(character["base_level"]), 4, "Base 升到 Lv.4")
	assert_eq(int(character["base_xp"]), 10, "多出的 Base 經驗留著")
	assert_eq(int(character["job_level"]), 2, "Job 升到 Lv.2")
	assert_eq(int(character["job_xp"]), 6, "多出的 Job 經驗留著")
	# Lv.2、3、4 各 floor(L ÷ 5) + 3 = 3 點。
	assert_eq(int(summary[CharacterProgress.KEY_POINTS]), 9, "三級共 9 點")
	assert_eq(int(character["unspent_points"]), 11, "加到原本沒分配的 2 點上")
	assert_eq(int(summary[CharacterProgress.KEY_BASE_FROM]), 1, "摘要：Base 從 Lv.1")
	assert_eq(int(summary[CharacterProgress.KEY_BASE_TO]), 4, "摘要：Base 到 Lv.4")
	assert_eq(int(summary[CharacterProgress.KEY_JOB_FROM]), 0, "摘要：Job 從 Lv.0")
	assert_eq(int(summary[CharacterProgress.KEY_JOB_TO]), 2, "摘要：Job 到 Lv.2")
	# 不夠升級：只累積。
	var small: Dictionary = CharacterProgress.apply(character, 50, 0, _config, _attributes)
	assert_eq(int(character["base_level"]), 4, "不夠升級")
	assert_eq(int(character["base_xp"]), 60, "經驗累積")
	assert_eq(int(small[CharacterProgress.KEY_POINTS]), 0, "沒升級沒有點數")


## Lv.5、Lv.10 這種「整除」的等級點數比較多（floor(L ÷ 5) + 3）。
func test_points_follow_the_level_table() -> void:
	var character: Dictionary = _character(4)
	var needed: int = (
		CharacterProgress.base_xp_to_next(4, _config)
		+ CharacterProgress.base_xp_to_next(5, _config)
	)
	var summary: Dictionary = CharacterProgress.apply(character, needed, 0, _config, _attributes)
	assert_eq(int(character["base_level"]), 6, "Lv.4 → Lv.6")
	assert_eq(int(summary[CharacterProgress.KEY_POINTS]), 4 + 4, "Lv.5 與 Lv.6 各 4 點")


## 等級上限（SX-02：Base 99、Job 50）：到上限就停，經驗不再累積。
func test_level_caps() -> void:
	assert_eq(int(_config["base_max_level"]), 99, "Base 上限 99")
	assert_eq(int(_config["job_max_level"]), 50, "Job 上限 50")
	var character: Dictionary = _character(98, 49)
	var summary: Dictionary = CharacterProgress.apply(
		character, 100000000, 100000000, _config, _attributes
	)
	assert_eq(int(character["base_level"]), 99, "Base 停在 99")
	assert_eq(int(character["base_xp"]), 0, "上限後不留經驗")
	assert_eq(int(character["job_level"]), 50, "Job 停在 50")
	assert_eq(int(character["job_xp"]), 0, "Job 上限後不留經驗")
	assert_eq(int(summary[CharacterProgress.KEY_POINTS]), 22, "Lv.99 的點數 floor(99 ÷ 5) + 3")
	CharacterProgress.apply(character, 5000, 5000, _config, _attributes)
	assert_eq(int(character["base_level"]), 99, "已在上限時不變")
	assert_eq(int(character["base_xp"]), 0, "已在上限時經驗仍是 0")


## data/expeditions.json：順序、翻譯、災主和地圖本體一致、前置地圖在前面、等級區間遞增。
func test_catalog_data() -> void:
	var catalog: MapCatalog = MapCatalog.from_data(GameData.expeditions)
	assert_eq(catalog.count(), 2, "v1.0 兩張地圖（D-04）")
	assert_eq(catalog.map_id(0), ASHEN, "第一張是灰燼原野")
	assert_eq(catalog.map_id(1), DEEPS, "第二張是廢棄礦坑")
	assert_eq(catalog.unlock_gs(0), 0, "第一張不需要戰備值")
	assert_eq(catalog.requires(0), "", "第一張沒有前置")
	var previous_max: int = 0
	for i: int in catalog.count():
		var id: String = catalog.map_id(i)
		for key: String in ["MAP_%s_NAME" % id.to_upper(), "MAP_%s_REGION" % id.to_upper()]:
			assert_ne(tr(key), key, "有翻譯：%s" % key)
		var calamity_key: String = EventHud.monster_name_key(catalog.calamity(i))
		assert_ne(tr(calamity_key), calamity_key, "災主有翻譯：%s" % calamity_key)
		var levels: Vector2i = catalog.level_range(i)
		assert_true(levels.x >= 1 and levels.y >= levels.x, "%s 的等級區間" % id)
		assert_gte(levels.x, previous_max, "等級區間依序往上")
		previous_max = levels.y
		var tiers: Vector2i = catalog.gear_tiers(i)
		assert_true(tiers.x >= 1 and tiers.y >= tiers.x, "%s 的裝備階級" % id)
		if i > 0:
			assert_lt(catalog.index_of(catalog.requires(i)), i, "%s 的前置地圖排在前面" % id)
		# 還在製作中的地圖（work_in_progress）可以還沒有頭目（WP6.3 的礦坑）。
		if MapCatalog.built_maps(GameData.maps).has(id):
			var calamities: Array[String] = []
			for boss: Dictionary in MapCatalog.bosses(GameData.get_map(id)):
				if bool(boss["calamity"]):
					calamities.append(str(boss["id"]))
			assert_eq(calamities, [catalog.calamity(i)], "%s 的災主和地圖本體一致" % id)


## SX-08：戰備值門檻與前置通關都要滿足，地圖本體要存在。本階段 GS 為 0，第二張鎖定。
func test_unlock_rules() -> void:
	var catalog: MapCatalog = MapCatalog.from_data(GameData.expeditions)
	var built: Dictionary = {ASHEN: {}, DEEPS: {}}
	var gs: int = catalog.unlock_gs(1)
	assert_true(catalog.is_unlocked(0, 0, [], GameData.maps), "灰燼原野一開始就能去")
	var now: Dictionary = catalog.status(1, 0, [], GameData.maps)
	assert_false(now[MapCatalog.KEY_UNLOCKED], "本階段第二張鎖定")
	assert_false(now[MapCatalog.KEY_GS_OK], "GS 0 不夠")
	assert_false(now[MapCatalog.KEY_REQUIRES_OK], "還沒通關灰燼原野")
	assert_false(catalog.is_unlocked(1, gs, [], built), "只有 GS 不夠")
	assert_false(catalog.is_unlocked(1, gs - 1, [ASHEN], built), "只有通關不夠")
	assert_true(catalog.is_unlocked(1, gs, [ASHEN], built), "兩個都滿足就解鎖")
	var unbuilt: Dictionary = catalog.status(1, gs, [ASHEN], {ASHEN: {}})
	assert_true(unbuilt[MapCatalog.KEY_GS_OK] and unbuilt[MapCatalog.KEY_REQUIRES_OK], "條件滿足")
	assert_false(unbuilt[MapCatalog.KEY_UNLOCKED], "地圖本體還沒做就不能去")
	# 預設選擇：上次的地圖（仍解鎖時）→ 最後一張解鎖的 → 第一張。
	assert_eq(catalog.default_index(0, [], built, DEEPS), 0, "上次的地圖鎖住了就選解鎖的")
	assert_eq(catalog.default_index(gs, [ASHEN], built), 1, "沒有上次時選最後一張解鎖的")
	assert_eq(catalog.default_index(gs, [ASHEN], built, ASHEN), 0, "上次的地圖仍解鎖")
	assert_eq(catalog.default_index(0, [], {}), 0, "全部鎖住時選第一張")
	assert_eq(MapCatalog.from_data({}).default_index(0, [], {}), -1, "空清單")


## WP6.3：地圖檔標了 work_in_progress 的不算完成（礦坑的版面先做，怪物與頭目在 WP6.4）。
func test_work_in_progress_maps_are_not_built() -> void:
	var maps: Dictionary = {ASHEN: {"id": ASHEN}, DEEPS: {"id": DEEPS, "work_in_progress": true}}
	var built: Dictionary = MapCatalog.built_maps(maps)
	assert_eq(built.keys(), [ASHEN], "製作中的地圖被濾掉")
	var catalog: MapCatalog = MapCatalog.from_data(GameData.expeditions)
	var gs: int = catalog.unlock_gs(1)
	assert_false(catalog.is_unlocked(1, gs, [ASHEN], built), "條件都滿足也不能去製作中的地圖")
	assert_true(GameData.maps.has(DEEPS), "礦坑的地圖檔存在（直接開場景、情境用）")
	var deeps_built: bool = MapCatalog.built_maps(GameData.maps).has(DEEPS)
	var deeps_wip: bool = bool(GameData.get_map(DEEPS).get("work_in_progress", false))
	assert_ne(deeps_built, deeps_wip, "礦坑：標了製作中就不算完成")


func test_bosses_are_sorted_by_time() -> void:
	var data: Dictionary = {
		"bosses":
		[
			{"id": "b", "time": 300.0},
			{"id": "z", "time": 720.0, "calamity": true},
			{"id": "a", "time": 150.0},
		]
	}
	var bosses: Array[Dictionary] = MapCatalog.bosses(data)
	assert_eq(bosses.size(), 3, "三隻")
	assert_eq(str(bosses[0]["id"]), "a", "2:30 在最前面")
	assert_eq(str(bosses[2]["id"]), "z", "災主最後")
	assert_true(bool(bosses[2]["calamity"]), "災主標記")
	assert_false(bool(bosses[0]["calamity"]), "頭目沒有災主標記")
	assert_eq(ExpeditionPanel.format_minutes(150.0), "2:30", "登場時間的寫法")
	assert_eq(ExpeditionPanel.format_minutes(720.0), "12:00", "12:00")


## S1.8-03：單一滑桿拉滿 +20%、五項全滿 +100%；介面每一列顯示自己的加成，合計是五項相加。
func test_slider_loot_bonus() -> void:
	var settings: DifficultySettings = _difficulty()
	assert_almost_eq(settings.loot_bonus(), 0.0, 1e-6, "預設 0%")
	for key: String in DifficultySettings.KEYS:
		assert_almost_eq(settings.slider_loot_bonus(key), 0.0, 1e-6, "%s 預設 0%%" % key)
	settings.set_position(DifficultySettings.ENEMY_COUNT, 1.0)
	assert_almost_eq(
		settings.slider_loot_bonus(DifficultySettings.ENEMY_COUNT), 0.2, 1e-6, "數量全滿 +20%"
	)
	assert_almost_eq(settings.loot_bonus(), 0.2, 1e-6, "合計 +20%")
	settings.set_position(DifficultySettings.ENEMY_HP, 0.5)
	assert_almost_eq(settings.slider_loot_bonus(DifficultySettings.ENEMY_HP), 0.1, 1e-6, "一半 +10%")
	assert_almost_eq(settings.loot_bonus(), 0.3, 1e-6, "合計 +30%")
	assert_eq(DifficultyPanel.bonus_percent(settings.loot_bonus()), 30, "顯示 30")
	for key: String in DifficultySettings.KEYS:
		settings.set_position(key, 1.0)
	assert_almost_eq(settings.loot_bonus(), 1.0, 1e-6, "五項全滿 +100%")
	assert_eq(DifficultyPanel.bonus_percent(settings.loot_bonus()), 100, "顯示 100")
	settings.reset()
	assert_almost_eq(settings.loot_bonus(), 0.0, 1e-6, "重設回 0%")
	for key: String in DifficultySettings.KEYS:
		assert_almost_eq(settings.multiplier(key), 1.0, 1e-6, "%s 重設後 ×1" % key)


## 倍率的顯示：×1.0、×1.2、×1.25、×3.0。
func test_multiplier_text() -> void:
	assert_eq(DifficultyPanel.format_multiplier(1.0), "×1.0", "×1.0")
	assert_eq(DifficultyPanel.format_multiplier(1.2), "×1.2", "×1.2")
	assert_eq(DifficultyPanel.format_multiplier(1.25), "×1.25", "×1.25")
	assert_eq(DifficultyPanel.format_multiplier(3.0), "×3.0", "×3.0")
	var settings: DifficultySettings = _difficulty()
	settings.set_position(DifficultySettings.ENEMY_DAMAGE, 0.5)
	assert_eq(
		DifficultyPanel.format_multiplier(settings.multiplier(DifficultySettings.ENEMY_DAMAGE)),
		"×1.25",
		"傷害一半 ×1.25"
	)


## 滑桿位置的存讀（帳號檔的 last_expedition、場景之間傳遞）：往返相同，壞資料不出錯。
func test_difficulty_round_trip() -> void:
	var settings: DifficultySettings = _difficulty()
	settings.set_position(DifficultySettings.ENEMY_COUNT, 0.7)
	settings.set_position(DifficultySettings.EVENTS, 1.0)
	var saved: Dictionary = settings.to_dict()
	assert_eq(saved.size(), DifficultySettings.KEYS.size(), "五項都存")
	var loaded: DifficultySettings = _difficulty()
	loaded.load_positions(JSON.parse_string(JSON.stringify(saved)))
	for key: String in DifficultySettings.KEYS:
		assert_almost_eq(loaded.positions[key], settings.positions[key], 1e-6, "%s 往返相同" % key)
	loaded.load_positions({"enemy_count": 5.0, "enemy_hp": "x", "unknown": 1.0})
	assert_almost_eq(loaded.positions[DifficultySettings.ENEMY_COUNT], 1.0, 1e-6, "夾到 1")
	assert_almost_eq(loaded.positions[DifficultySettings.ENEMY_HP], 0.0, 1e-6, "型別不對當 0")
	assert_almost_eq(loaded.positions[DifficultySettings.EVENTS], 0.0, 1e-6, "沒寫的回到 0")
	assert_false(loaded.positions.has("unknown"), "不認得的鍵忽略")


## Session 的結算：經驗存進角色檔、第一次通關記進帳號檔（之後不再算首次）、沒有角色時不結算。
func test_session_settlement_saves() -> void:
	SaveStore.remove_tree(ROOT)
	var repo: SaveRepository = SaveManager.open(ROOT)
	Session.clear_character()
	assert_eq(Session.settle_expedition(500.0, true, ASHEN), {}, "沒有角色時不結算")
	var created: Dictionary = repo.create_character({"name": "測試", "class_id": "mage"})
	Session.character = created
	var first: Dictionary = Session.settle_expedition(5136.0, true, ASHEN)
	assert_eq(int(first[CharacterProgress.KEY_BASE_XP]), 2247, "Base 經驗")
	assert_true(bool(first[Session.KEY_FIRST_CLEAR]), "第一次通關")
	var reloaded: Dictionary = (
		SaveRepository
		. new(ROOT, GameData.get_balance_section("save"))
		. load_character(str(created["id"]))
	)
	assert_eq(int(reloaded["base_level"]), int(first[CharacterProgress.KEY_BASE_TO]), "等級已存檔")
	assert_gt(int(reloaded["base_level"]), 1, "有升級")
	assert_eq(int(reloaded["job_level"]), int(first[CharacterProgress.KEY_JOB_TO]), "Job 已存檔")
	assert_eq(int(reloaded["unspent_points"]), int(first[CharacterProgress.KEY_POINTS]), "點數已存")
	var account: Dictionary = (
		SaveRepository.new(ROOT, GameData.get_balance_section("save")).load_account()
	)
	assert_eq(account["cleared_maps"], [ASHEN], "通關記進帳號檔")
	var again: Dictionary = Session.settle_expedition(100.0, true, ASHEN)
	assert_false(bool(again[Session.KEY_FIRST_CLEAR]), "第二次不是首次")
	var died: Dictionary = Session.settle_expedition(100.0, false, DEEPS)
	assert_false(bool(died[Session.KEY_FIRST_CLEAR]), "陣亡不算通關")
	assert_eq(int(died[CharacterProgress.KEY_BASE_XP]), 35, "陣亡也有經驗（S1.1-03）")
	assert_eq(SaveManager.account()["cleared_maps"], [ASHEN], "陣亡不記通關")
	Session.clear_character()
