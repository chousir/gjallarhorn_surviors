extends GutTest
## 舊裝備的存檔相容（SX-39）：夾具 tests/fixtures/legacy_gear/legacy_save.json 是附加能力之前的程式
## （commit 7067483）用舊詞綴生成的帳號檔與兩個角色檔，expected 是當時算出的數值與說明文字。
## 寫進暫存目錄、經 SaveRepository（遷移、正規化）讀回後：每件的數值、戰備值、名稱、說明逐字相同，
## 角色的戰鬥數值相同；新舊混穿時數值 = 換下的舊裝備扣掉、換上的新裝備加上；存檔再讀不會改寫舊裝備。

const FIXTURE: String = "res://tests/fixtures/legacy_gear/legacy_save.json"
const ROOT: String = "user://test_saves/legacy_gear"
const TOLERANCE: float = 0.0001
const LEGACY_SWORDSMAN: String = "legacy_sw"
const OLD_BOOTS_UID: int = 7

var _fixture: Dictionary
var _catalog: GearCatalog


func before_all() -> void:
	_fixture = JSON.parse_string(FileAccess.get_file_as_string(FIXTURE))
	_catalog = GearCatalog.from_game_data()


func before_each() -> void:
	SaveStore.remove_tree(ROOT)
	DirAccess.make_dir_recursive_absolute(ROOT.path_join(SaveRepository.CHARACTERS_DIR))
	_write(SaveRepository.ACCOUNT_FILE, _fixture["account"])
	for character: Variant in _fixture["characters"]:
		var path: String = SaveRepository.CHARACTERS_DIR.path_join(
			"%s.json" % (character as Dictionary)["id"]
		)
		_write(path, character)


func after_all() -> void:
	SaveStore.remove_tree(ROOT)


func _write(relative: String, data: Variant) -> void:
	var file: FileAccess = FileAccess.open(ROOT.path_join(relative), FileAccess.WRITE)
	file.store_string(JSON.stringify(data, "\t", false, true))
	file.close()


func _open() -> SaveRepository:
	var repo: SaveRepository = SaveRepository.new(ROOT, GameData.get_balance_section("save"))
	repo.load_account()
	return repo


func _expected_character(id: String) -> Dictionary:
	for entry: Variant in _fixture["expected"]["characters"]:
		if str((entry as Dictionary)["id"]) == id:
			return entry
	return {}


func _stats(repo: SaveRepository, id: String) -> CharacterStats:
	var character: Dictionary = repo.load_character(id)
	return CharacterSheet.stats_of(
		character,
		GameData.get_class_data(str(character["class_id"])),
		GameData.balance,
		repo.account,
		_catalog
	)


func test_fixture_is_legacy() -> void:
	var items: Array = _fixture["account"]["gear_storage"]
	assert_eq(items.size(), 10, "十件舊裝備")
	var shield_lines: int = 0
	var legendary_skills: int = 0
	for item: Variant in items:
		assert_false(GearItem.has_lines(item as Dictionary), "舊裝備沒有 lines 標記")
		if GearItem.base_id(item as Dictionary) == "eq_kite_shield":
			shield_lines = GearItem.affixes(item as Dictionary).size()
		if not GearItem.legendary(item as Dictionary).is_empty():
			legendary_skills += 1
	assert_gt(shield_lines, 0, "舊的盾牌有詞綴（新的 0 行）")
	assert_gt(legendary_skills, 0, "有舊的傳說指定技能傷害")


func test_items_read_back_unchanged() -> void:
	var repo: SaveRepository = _open()
	for entry: Variant in _fixture["expected"]["items"]:
		var expected: Dictionary = entry
		var uid: int = int(expected["uid"])
		var item: Dictionary = GearLoadout.find(repo.account, uid)
		assert_false(item.is_empty(), "讀回第 %d 件" % uid)
		if item.is_empty():
			continue
		var values: Dictionary[StringName, float] = GearItem.stat_values(item, _catalog)
		var expected_values: Dictionary = expected["stat_values"]
		assert_eq(values.size(), expected_values.size(), "第 %d 件的數值種類" % uid)
		for key: String in expected_values:
			assert_almost_eq(
				values.get(StringName(key), INF),
				float(expected_values[key]),
				TOLERANCE,
				"第 %d 件的 %s" % [uid, key]
			)
		assert_almost_eq(
			GearItem.gear_score(item, _catalog),
			float(expected["gear_score"]),
			TOLERANCE,
			"第 %d 件的戰備值" % uid
		)
		assert_eq(GearText.name_of(item), str(expected["name"]), "第 %d 件的名稱" % uid)
		assert_eq(GearText.summary(item, _catalog), str(expected["summary"]), "第 %d 件的摘要" % uid)
		assert_eq(
			Array(GearText.detail_lines(item, _catalog)),
			expected["detail_lines"],
			"第 %d 件的說明" % uid
		)


func test_character_stats_unchanged() -> void:
	var repo: SaveRepository = _open()
	for entry: Variant in _fixture["expected"]["characters"]:
		var expected: Dictionary = entry
		var id: String = str(expected["id"])
		for result: Variant in expected["equip_results"]:
			assert_eq(str(result), GearLoadout.OK, "%s 夾具裡的裝備都穿上了" % id)
		var stats: CharacterStats = _stats(repo, id)
		var dump: Dictionary = expected["stats"]
		var level: int = int(repo.load_character(id)["base_level"])
		var actual: Dictionary = {
			"atk": stats.atk(),
			"matk": stats.matk(),
			"crit_rate": stats.crit_rate(),
			"crit_damage": stats.crit_damage(),
			"evasion_rate": stats.evasion_rate(),
			"max_hp": stats.max_hp(level, 1),
			"armor": stats.armor(),
			"def_percent": stats.def_percent(),
			"regen": stats.regen(),
			"haste": stats.haste(),
		}
		for key: String in actual:
			assert_almost_eq(float(actual[key]), float(dump[key]), TOLERANCE, "%s 的 %s" % [id, key])
		assert_eq(stats.weapon_class, str(dump["weapon_class"]), "%s 的武器類別" % id)
		assert_eq(stats.has_shield, bool(dump["has_shield"]), "%s 持盾" % id)
		var bonuses: Dictionary = dump["bonus"]
		for key: String in bonuses:
			assert_almost_eq(
				stats.bonus(StringName(key)),
				float(bonuses[key]),
				TOLERANCE,
				"%s 的加成 %s" % [id, key]
			)


## 舊鞋換成新的傳說鞋：每個數值 = 原本 - 舊鞋 + 新鞋；舊的其他部位照舊。
func test_mixed_old_and_new() -> void:
	var repo: SaveRepository = _open()
	var before: CharacterStats = _stats(repo, LEGACY_SWORDSMAN)
	var old_boots: Dictionary = GearLoadout.find(repo.account, OLD_BOOTS_UID)
	var new_boots: Dictionary = GearGenerator.new(_catalog).generate(
		"eq_iron_boots", 2, GearItem.QUALITY_LEGENDARY, "swordsman", Rng.new(7)
	)
	assert_true(GearItem.has_lines(new_boots), "新鞋是附加能力的裝備")
	new_boots[GearItem.KEY_UID] = int(repo.account["next_gear_uid"])
	repo.account["next_gear_uid"] = int(new_boots[GearItem.KEY_UID]) + 1
	GearLoadout.storage(repo.account).append(new_boots)
	var character: Dictionary = repo.load_character(LEGACY_SWORDSMAN)
	assert_eq(
		GearLoadout.equip(repo.account, character, int(new_boots[GearItem.KEY_UID]), _catalog),
		GearLoadout.OK,
		"穿上新鞋"
	)
	var after: CharacterStats = CharacterSheet.stats_of(
		character, GameData.get_class_data("swordsman"), GameData.balance, repo.account, _catalog
	)
	var old_values: Dictionary[StringName, float] = GearItem.stat_values(old_boots, _catalog)
	var new_values: Dictionary[StringName, float] = GearItem.stat_values(new_boots, _catalog)
	var keys: Dictionary[StringName, bool] = {}
	for key: StringName in old_values:
		keys[key] = true
	for key: StringName in new_values:
		keys[key] = true
	assert_gt(new_values.size(), 1, "新鞋有基礎數值以外的數值")
	for key: StringName in keys:
		assert_almost_eq(
			after.block.value_of(key),
			before.block.value_of(key) - old_values.get(key, 0.0) + new_values.get(key, 0.0),
			TOLERANCE,
			"%s：原本 - 舊鞋 + 新鞋" % key
		)
	var rows: Array[Dictionary] = GearText.detail_rows(new_boots, _catalog)
	assert_true(str(rows[rows.size() - 1]["text"]).begins_with("4. "), "新鞋的說明有行號")
	var old_rows: Array[Dictionary] = GearText.detail_rows(old_boots, _catalog)
	assert_false(str(old_rows[1]["text"]).begins_with("1. "), "舊鞋的說明沒有行號")


## 讀進來再存回去：舊裝備的內容一模一樣（不補 lines、不重擲；遷移 6 → 7 只補橘裝的空插槽）。
func test_save_keeps_legacy_items() -> void:
	var repo: SaveRepository = _open()
	assert_true(repo.save_account(), "存檔")
	var reopened: SaveRepository = _open()
	var original: Array = (
		SaveMigrator
		. account_v6_to_v7(
			{"gear_storage": (_fixture["account"]["gear_storage"] as Array).duplicate(true)}
		)["gear_storage"]
	)
	for item: Variant in original:
		var uid: int = int((item as Dictionary)["uid"])
		var saved: Dictionary = GearLoadout.find(reopened.account, uid)
		assert_eq(
			JSON.stringify(saved, "", true, true),
			JSON.stringify(item, "", true, true),
			"第 %d 件存回去不變" % uid
		)
