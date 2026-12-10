extends GutTest
## SaveRepository（S1.1-04～05、SX-01；04-architecture.md 第 10 節）：新建、讀寫往返、
## 角色獨立與帳號共用的欄位劃分、角色數上限、刪除、選角順序、主檔損毀時從備份還原、版本遷移。

const ROOT: String = "user://test_saves/repository"


func before_each() -> void:
	SaveStore.remove_tree(ROOT)


func after_all() -> void:
	SaveStore.remove_tree(ROOT)


func _open() -> SaveRepository:
	var repo: SaveRepository = SaveRepository.new(ROOT, GameData.get_balance_section("save"))
	repo.load_account()
	return repo


func _profile(name: String, class_id: String = "swordsman") -> Dictionary:
	var attributes: Dictionary = {}
	var initial: int = int(GameData.get_balance_section("attributes")["initial_value"])
	for stat: StringName in StatIds.ATTRIBUTES:
		attributes[str(stat)] = initial
	return {
		"name": name,
		"class_id": class_id,
		"gender": "female",
		"appearance": {"hair": 2, "hair_color": "c8a060", "outfit_color": "4a5a70"},
		"attributes": attributes,
		"unspent_points": 48,
	}


func _raw(relative: String) -> Dictionary:
	var path: String = ROOT.path_join(relative)
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return data if data is Dictionary else {}


func test_new_account() -> void:
	var repo: SaveRepository = _open()
	assert_true(FileAccess.file_exists(ROOT.path_join(SaveRepository.ACCOUNT_FILE)), "建立帳號檔")
	assert_eq(int(repo.account["version"]), SaveSchema.ACCOUNT_VERSION, "版本")
	assert_eq(repo.account["silver"], 0, "碎銀從 0 開始")
	var defaults: Dictionary = GameData.get_balance_section("save")["default_settings"]
	for key: String in defaults:
		assert_eq(repo.account["settings"][key], defaults[key], "設定 %s 用預設值" % key)
	assert_eq(repo.list_characters(), [] as Array[Dictionary], "沒有角色")
	assert_true(repo.notices.is_empty(), "新建時沒有提示")


func test_account_round_trip() -> void:
	var repo: SaveRepository = _open()
	repo.account["silver"] = 1234
	repo.account["marks"] = 5
	repo.account["cards"] = {"card_mob_wolf": 3}
	repo.account["cleared_maps"] = ["map_ashen_marches"]
	repo.account["settings"]["music_volume"] = 0.25
	assert_true(repo.save_account(), "存檔成功")
	var reopened: SaveRepository = _open()
	assert_eq(reopened.account, repo.account, "重新開啟後內容相同")
	assert_eq(typeof(reopened.account["silver"]), TYPE_INT, "JSON 讀回的整數仍是整數")
	assert_eq(typeof(reopened.account["cards"]["card_mob_wolf"]), TYPE_INT, "字典裡的整數也是")
	assert_eq(typeof(reopened.account["settings"]["master_volume"]), TYPE_FLOAT, "音量是浮點數")


func test_character_round_trip() -> void:
	var repo: SaveRepository = _open()
	var created: Dictionary = repo.create_character(_profile("Astrid"))
	assert_false(created.is_empty(), "建立成功")
	assert_eq(created["base_level"], 1, "Base Lv.1 開始（SX-02）")
	assert_eq(created["job_level"], 0, "Job Lv.0 開始（SX-02）")
	assert_eq(str(created["id"]).length(), 36, "ID 是 UUID")
	created["base_level"] = 12
	created["base_xp"] = 345
	created["job_level"] = 4
	created["attributes"]["str"] = 20
	created["unspent_points"] = 3
	created["talents"] = {"sw_t_fury_1": 2}
	assert_true(repo.save_character(created), "存檔成功")
	var loaded: Dictionary = _open().load_character(str(created["id"]))
	assert_eq(loaded, created, "重新讀取後內容相同")
	assert_eq(typeof(loaded["attributes"]["str"]), TYPE_INT, "素質是整數")


func test_characters_independent_and_account_shared() -> void:
	var repo: SaveRepository = _open()
	var first: Dictionary = repo.create_character(_profile("Astrid"))
	var second: Dictionary = repo.create_character(_profile("Bjorn", "mage"))
	first["base_level"] = 30
	first["attributes"]["str"] = 40
	first["talents"] = {"sw_t_fury_1": 3}
	repo.save_character(first)
	repo.account["silver"] = 900
	repo.save_account()
	var reopened: SaveRepository = _open()
	var a: Dictionary = reopened.load_character(str(first["id"]))
	var b: Dictionary = reopened.load_character(str(second["id"]))
	assert_eq(a["base_level"], 30, "第一個角色的等級")
	assert_eq(b["base_level"], 1, "第二個角色的等級不受影響（S1.1-04）")
	assert_eq(b["attributes"]["str"], 1, "素質各自獨立")
	assert_eq(b["talents"], {}, "天賦各自獨立")
	assert_eq(reopened.account["silver"], 900, "碎銀在帳號檔，兩個角色看到同一份（S1.1-05）")
	var character_file: Dictionary = _raw("characters/%s.json" % first["id"])
	for key: String in SaveSchema.ACCOUNT_FIELDS:
		assert_false(character_file.has(key), "角色檔沒有帳號欄位 %s" % key)
	var account_file: Dictionary = _raw(SaveRepository.ACCOUNT_FILE)
	for key: String in SaveSchema.CHARACTER_FIELDS:
		assert_false(account_file.has(key), "帳號檔沒有角色欄位 %s" % key)


func test_field_division_matches_spec() -> void:
	# S1.1-04：角色獨立；S1.1-05：跨角色共用。
	for key: String in ["base_level", "base_xp", "job_level", "job_xp", "attributes", "talents"]:
		assert_true(SaveSchema.CHARACTER_FIELDS.has(key), "角色檔有 %s" % key)
	for key: String in [
		"gear_storage",
		"cards",
		"silver",
		"marks",
		"saga_points",
		"privilege_levels",
		"pets",
		"pet_accessories",
		"dyes"
	]:
		assert_true(SaveSchema.ACCOUNT_FIELDS.has(key), "帳號檔有 %s" % key)
	for key: String in SaveSchema.ACCOUNT_FIELDS:
		assert_false(SaveSchema.CHARACTER_FIELDS.has(key), "%s 只在一邊" % key)


func test_character_limit() -> void:
	var repo: SaveRepository = _open()
	assert_eq(repo.max_characters, 10, "上限 10（SX-01）")
	for index: int in repo.max_characters:
		assert_false(repo.create_character(_profile("C%d" % index)).is_empty(), "第 %d 個" % index)
	assert_eq(repo.create_character(_profile("Extra")), {}, "滿了不能再建")
	assert_eq(repo.character_count(), 10, "仍是 10 個")


func test_invalid_profile_rejected() -> void:
	var repo: SaveRepository = _open()
	assert_eq(repo.create_character(_profile("")), {}, "沒有名稱不能建立")
	assert_eq(repo.character_count(), 0, "沒有寫檔")


func test_order_and_delete() -> void:
	var repo: SaveRepository = _open()
	var ids: Array[String] = []
	for name: String in ["Cara", "Arne", "Bera"]:
		ids.append(str(repo.create_character(_profile(name))["id"]))
	repo.account["last_character_id"] = ids[1]
	repo.save_account()
	var names: Array[String] = []
	for data: Dictionary in _open().list_characters():
		names.append(str(data["name"]))
	assert_eq(names, ["Cara", "Arne", "Bera"] as Array[String], "依建立順序，不是名稱或 ID")
	repo.delete_character(ids[1])
	var reopened: SaveRepository = _open()
	assert_eq(reopened.list_characters().size(), 2, "剩兩個")
	assert_eq(reopened.load_character(ids[1]), {}, "刪掉的讀不到")
	assert_eq(reopened.account["character_order"], [ids[0], ids[2]], "順序移除")
	assert_eq(reopened.account["last_character_id"], "", "上次的角色清空")


func test_character_without_order_entry_is_listed() -> void:
	var repo: SaveRepository = _open()
	var data: Dictionary = repo.create_character(_profile("Astrid"))
	DirAccess.remove_absolute(ROOT.path_join(SaveRepository.ACCOUNT_FILE))
	var reopened: SaveRepository = _open()
	assert_eq(reopened.list_characters().size(), 1, "帳號檔重建後角色仍列出")
	assert_eq(reopened.list_characters()[0]["id"], data["id"], "同一個角色")


func test_corrupt_character_restores_from_backup() -> void:
	var repo: SaveRepository = _open()
	var data: Dictionary = repo.create_character(_profile("Astrid"))
	data["base_level"] = 7
	repo.save_character(data)
	var path: String = ROOT.path_join("characters/%s.json" % data["id"])
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string("{ broken")
	file.close()
	var reopened: SaveRepository = _open()
	var loaded: Dictionary = reopened.load_character(str(data["id"]))
	assert_eq(loaded["name"], "Astrid", "從備份讀到角色")
	assert_eq(loaded["base_level"], 1, "備份是上一次存檔的內容")
	assert_eq(reopened.notices.size(), 1, "有一則提示")
	assert_eq(reopened.notices[0]["kind"], SaveRepository.NOTICE_RESTORED, "提示：已從備份還原")


func test_corrupt_account_restores_from_backup() -> void:
	var repo: SaveRepository = _open()
	repo.account["silver"] = 10
	repo.save_account()
	repo.account["silver"] = 20
	repo.save_account()
	var path: String = ROOT.path_join(SaveRepository.ACCOUNT_FILE)
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string("")
	file.close()
	var reopened: SaveRepository = _open()
	assert_eq(reopened.account["silver"], 10, "帳號從備份還原")
	assert_eq(reopened.notices[0]["kind"], SaveRepository.NOTICE_RESTORED, "提示：已從備份還原")


func test_unreadable_account_starts_fresh_and_keeps_file() -> void:
	DirAccess.make_dir_recursive_absolute(ROOT)
	var file: FileAccess = FileAccess.open(
		ROOT.path_join(SaveRepository.ACCOUNT_FILE), FileAccess.WRITE
	)
	file.store_string("garbage")
	file.close()
	var repo: SaveRepository = _open()
	assert_eq(repo.account["silver"], 0, "用新帳號")
	assert_eq(repo.notices[0]["kind"], SaveRepository.NOTICE_UNREADABLE, "提示：讀不到")
	var corrupt: String = ROOT.path_join(SaveRepository.ACCOUNT_FILE + SaveStore.CORRUPT_SUFFIX)
	assert_eq(FileAccess.get_file_as_string(corrupt), "garbage", "壞掉的檔案改名保留")


func test_migration_on_load() -> void:
	var repo: SaveRepository = _open()
	var data: Dictionary = repo.create_character(_profile("Astrid"))
	var migrator: SaveMigrator = SaveMigrator.new(SaveSchema.CHARACTER_VERSION + 1)
	var step: Callable = func(old: Dictionary) -> Dictionary:
		old["base_xp"] = int(old["base_xp"]) + 100
		return old
	migrator.add_step(SaveSchema.CHARACTER_VERSION, step)
	var reopened: SaveRepository = _open()
	reopened.set_migrator(SaveSchema.KIND_CHARACTER, migrator)
	var loaded: Dictionary = reopened.load_character(str(data["id"]))
	assert_eq(loaded["version"], SaveSchema.CHARACTER_VERSION + 1, "版本升級")
	assert_eq(loaded["base_xp"], 100, "套用了遷移步驟")
	var relative: String = "characters/%s.json" % data["id"]
	assert_eq(int(_raw(relative)["version"]), SaveSchema.CHARACTER_VERSION + 1, "遷移後立刻寫回")
	var backup: Dictionary = _raw(relative + SaveStore.BAK_SUFFIX)
	assert_eq(int(backup["version"]), SaveSchema.CHARACTER_VERSION, "遷移前的版本留在 .bak")
	assert_eq(reopened.load_character(str(data["id"]))["base_xp"], 100, "再讀一次不會重複遷移")


func test_too_new_account_is_never_overwritten() -> void:
	DirAccess.make_dir_recursive_absolute(ROOT)
	var text: String = JSON.stringify({"version": SaveSchema.ACCOUNT_VERSION + 5, "silver": 77})
	var path: String = ROOT.path_join(SaveRepository.ACCOUNT_FILE)
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()
	var repo: SaveRepository = _open()
	assert_true(repo.account_locked, "帳號鎖定")
	assert_eq(repo.notices[0]["kind"], SaveRepository.NOTICE_TOO_NEW, "提示：版本太新")
	repo.account["silver"] = 1
	assert_false(repo.save_account(), "不寫入")
	assert_eq(FileAccess.get_file_as_string(path), text, "原檔不變")


## 換血前（第 2 版）的帳號檔從磁碟讀進來：遷移到目前版本、寫回，舊版留在 .bak（tests/fixtures/legacy_roster）。
func test_legacy_roster_account_migrates_on_load() -> void:
	DirAccess.make_dir_recursive_absolute(ROOT)
	var text: String = FileAccess.get_file_as_string(
		"res://tests/fixtures/legacy_roster/account_v2.json"
	)
	var file: FileAccess = FileAccess.open(
		ROOT.path_join(SaveRepository.ACCOUNT_FILE), FileAccess.WRITE
	)
	file.store_string(text)
	file.close()
	var repo: SaveRepository = _open()
	assert_false(repo.account_locked, "可以讀")
	assert_eq(int(repo.account["version"]), SaveSchema.ACCOUNT_VERSION, "遷移到目前版本")
	assert_eq(int(repo.account["cards"].get("card_boss_dvalinn_shade", 0)), 1, "卡片改新 ID")
	for old_id: String in SaveMigrator.ROSTER_6J:
		assert_false(repo.account["cards"].has("card_" + old_id), "沒有舊卡 %s" % old_id)
	assert_eq(int(_raw(SaveRepository.ACCOUNT_FILE)["version"]), SaveSchema.ACCOUNT_VERSION, "寫回")
	assert_eq(
		int(_raw(SaveRepository.ACCOUNT_FILE + SaveStore.BAK_SUFFIX)["version"]), 2, ".bak 是第 2 版"
	)
	var owned: PackedStringArray = CardSockets.owned_ids(repo.account, CardCatalog.from_game_data())
	assert_true(owned.has("card_mob_draugr"), "卡片頁列得出合併後的屍鬼卡")


func _copy_fixture(source: String, relative: String) -> void:
	var path: String = ROOT.path_join(relative)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(FileAccess.get_file_as_string(source))
	file.close()


## 企劃重編前的存檔（tests/fixtures/legacy_rework）：帳號檔退款並通知、角色檔的天賦重置並通知、
## 寫回後再讀不重複；進入角色時改穿初始武器；法杖可以配鳶盾（M-03）。
func test_legacy_rework_migrates_on_load() -> void:
	var fixture: String = "res://tests/fixtures/legacy_rework/"
	_copy_fixture(fixture + "account_v3.json", SaveRepository.ACCOUNT_FILE)
	for id: String in ["hero_sw", "hero_mg"]:
		_copy_fixture(fixture + "characters/%s.json" % id, "characters/%s.json" % id)
	var repo: SaveRepository = SaveRepository.new(ROOT, GameData.get_balance_section("save"))
	repo.talent_layouts = TalentTree.layouts_of(GameData.talents)
	repo.load_account()
	assert_eq(repo.notices.size(), 3, "帳號檔三則通知：裝備退款、礦石換算、特權重置")
	var notice: Dictionary = repo.notices[0]
	assert_eq(notice["kind"], SaveMigrator.NOTICE_GEAR_RETIRED, "退款通知")
	assert_eq(notice["file"], SaveRepository.ACCOUNT_FILE, "記檔名")
	var text: String = SaveNotices.text(notice)
	assert_true(text.contains("808") and text.contains("46"), "通知文字有碎銀與印記：%s" % text)
	assert_eq(repo.notices[1]["kind"], SaveMigrator.NOTICE_ORES_CONVERTED, "礦石換算的通知")
	assert_true(SaveNotices.text(repo.notices[1]).contains("250"), "通知文字有退還的碎銀")
	assert_eq(int(repo.account["silver"]), 1308 + 250, "碎銀（含符文鋼錠 1 個退 250）")
	repo.notices.clear()
	var hero: Dictionary = repo.load_character("hero_sw")
	assert_true(TalentTree.talents_of(hero).is_empty(), "天賦重置")
	var layouts: Dictionary[String, int] = TalentTree.layouts_of(GameData.talents)
	assert_eq(int(hero[SaveSchema.KEY_TALENT_LAYOUT]), layouts["swordsman"], "記上現行版本")
	assert_eq(repo.notices.size(), 1, "天賦重置的通知")
	assert_eq(repo.notices[0]["kind"], SaveRepository.NOTICE_TALENT_RESET, "種類")
	assert_eq(repo.notices[0]["args"], ["Ragn"], "角色名")
	assert_true(SaveNotices.text(repo.notices[0]).contains("Ragn"), "文字有角色名")
	assert_eq(
		int(_raw("characters/hero_sw.json")[SaveSchema.KEY_TALENT_LAYOUT]),
		layouts["swordsman"],
		"寫回"
	)
	repo.notices.clear()
	repo.load_character("hero_sw")
	assert_true(repo.notices.is_empty(), "再讀一次不再通知")
	var catalog: GearCatalog = GearCatalog.from_game_data()
	var generator: GearGenerator = GearGenerator.new(catalog)
	assert_true(
		GearLoadout.prepare(repo.account, hero, GameData.get_class_data("swordsman"), generator),
		"穿戴有改"
	)
	assert_eq(GearLoadout.uid_in(hero, GearSlots.WEAPON), 1, "劍士改穿初始闊劍")
	var mage: Dictionary = repo.load_character("hero_mg")
	GearLoadout.prepare(repo.account, mage, GameData.get_class_data("mage"), generator)
	assert_eq(GearLoadout.uid_in(mage, GearSlots.WEAPON), 2, "魔法師改穿初始法杖")
	assert_eq(GearLoadout.equip(repo.account, mage, 3, catalog), GearLoadout.OK, "法杖可以配鳶盾")
	assert_almost_eq(
		GearItem.gear_score(GearLoadout.find(repo.account, 2), catalog), 10.0, 0.001, "法杖不再 ×2"
	)


## 新角色記上現行的天賦配置版本，讀檔不會被重置。
func test_new_character_has_current_talent_layout() -> void:
	var repo: SaveRepository = _open()
	repo.talent_layouts = TalentTree.layouts_of(GameData.talents)
	var data: Dictionary = repo.create_character(_profile("Astrid", "mage"))
	assert_eq(int(data[SaveSchema.KEY_TALENT_LAYOUT]), repo.talent_layouts["mage"], "記上版本")
	data["talents"] = {"tal_mg_ember_heart": 1}
	repo.save_character(data)
	var loaded: Dictionary = repo.load_character(str(data["id"]))
	assert_eq(loaded["talents"], {"tal_mg_ember_heart": 1}, "版本相同不重置")
	assert_true(repo.notices.is_empty(), "不通知")
