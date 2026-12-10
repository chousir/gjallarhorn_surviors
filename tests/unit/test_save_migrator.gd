extends GutTest
## SaveMigrator（04-architecture.md 第 10 節）：依序套用遷移步驟、版本欄位、失敗的三種原因。


func _add_field(data: Dictionary, key: String, value: Variant) -> Dictionary:
	data[key] = value
	return data


func _rename_gold(data: Dictionary) -> Dictionary:
	data["silver"] = data.get("gold", 0)
	data.erase("gold")
	return data


func _chain() -> SaveMigrator:
	var migrator: SaveMigrator = SaveMigrator.new(3)
	migrator.add_step(1, _rename_gold)
	migrator.add_step(2, _add_field.bind("marks", 7))
	return migrator


func test_applies_steps_in_order() -> void:
	var migrator: SaveMigrator = _chain()
	var source: Dictionary = {"version": 1, "gold": 40}
	var result: Dictionary = migrator.migrate(source)
	assert_eq(migrator.last_result, SaveMigrator.Result.OK, "成功")
	assert_eq(int(result["version"]), 3, "版本升到目前")
	assert_eq(result.get("silver"), 40, "第 1 步")
	assert_false(result.has("gold"), "第 1 步移除舊欄位")
	assert_eq(result.get("marks"), 7, "第 2 步")
	assert_eq(source, {"version": 1, "gold": 40}, "不改傳進來的資料")


func test_starts_from_file_version() -> void:
	var result: Dictionary = _chain().migrate({"version": 2.0, "silver": 5})
	assert_eq(int(result["version"]), 3, "JSON 讀回的浮點數版本也可以")
	assert_eq(result.get("silver"), 5, "跳過第 1 步")
	assert_eq(result.get("marks"), 7, "只套第 2 步")


func test_current_version_passes_through() -> void:
	var migrator: SaveMigrator = _chain()
	assert_false(migrator.needs_migration({"version": 3}), "目前版本不需要遷移")
	assert_true(migrator.needs_migration({"version": 1}), "舊版本需要遷移")
	assert_eq(migrator.migrate({"version": 3, "silver": 1}), {"version": 3, "silver": 1}, "原樣回傳")


func test_failures() -> void:
	var migrator: SaveMigrator = _chain()
	assert_eq(migrator.migrate({"silver": 1}), {}, "沒有版本")
	assert_eq(migrator.last_result, SaveMigrator.Result.MISSING_VERSION, "原因：沒有版本")
	assert_eq(migrator.migrate({"version": 4}), {}, "比遊戲新")
	assert_eq(migrator.last_result, SaveMigrator.Result.TOO_NEW, "原因：版本太新")
	var gap: SaveMigrator = SaveMigrator.new(3)
	gap.add_step(1, _rename_gold)
	assert_eq(gap.migrate({"version": 1}), {}, "中間缺一步")
	assert_eq(gap.last_result, SaveMigrator.Result.MISSING_STEP, "原因：缺少步驟")


func test_real_migrators_match_schema_versions() -> void:
	for kind: String in [SaveSchema.KIND_ACCOUNT, SaveSchema.KIND_CHARACTER]:
		var migrator: SaveMigrator = SaveMigrator.for_kind(kind)
		assert_eq(migrator.current_version, SaveSchema.current_version(kind), "%s 的版本" % kind)
		for version: int in range(1, migrator.current_version):
			var data: Dictionary = migrator.migrate({"version": version})
			assert_eq(
				migrator.last_result, SaveMigrator.Result.OK, "%s 第 %d 版可以遷移" % [kind, version]
			)
			assert_eq(int(data.get("version", 0)), migrator.current_version, "遷移到目前版本")


## 帳號檔 1 → 2：鑲在不允許部位的卡退回收藏，其他欄位不動。
func test_account_v1_to_v2_returns_misplaced_cards() -> void:
	var catalog: GearCatalog = GearCatalog.from_game_data()
	catalog.cards = CardCatalog.new(
		{"cards": [{"id": "card_mob_dvergr_miner", "slots": ["weapon"], "effects": []}]}
	)
	var migrator: SaveMigrator = SaveMigrator.new(2)
	migrator.add_step(
		1, func(data: Dictionary) -> Dictionary: return SaveMigrator.account_v1_to_v2(data, catalog)
	)
	var source: Dictionary = {
		"version": 1,
		"silver": 9,
		"cards": {"card_mob_dvergr_miner": 1},
		"gear_storage":
		[
			{"uid": 1, "base": "eq_iron_helm", "cards": ["card_mob_dvergr_miner", ""]},
			{"uid": 2, "base": "eq_broadsword", "cards": ["card_mob_dvergr_miner"]},
		],
	}
	var result: Dictionary = migrator.migrate(source)
	assert_eq(migrator.last_result, SaveMigrator.Result.OK, "成功")
	assert_eq(int(result["version"]), 2, "升到第 2 版")
	assert_eq(int(result["cards"]["card_mob_dvergr_miner"]), 2, "頭盔上的礦工卡退回收藏")
	assert_eq(result["gear_storage"][0]["cards"], ["", ""], "頭盔的插槽清空")
	assert_eq(result["gear_storage"][1]["cards"], ["card_mob_dvergr_miner"], "武器上的不動")
	assert_eq(int(result["silver"]), 9, "其他欄位不動")


## 真正的遷移器讀現行資料：找一張卡和一個它不能進的部位，第 1 版的帳號檔遷移後卡片回到收藏。
func test_real_account_migration_uses_live_card_slots() -> void:
	var catalog: GearCatalog = GearCatalog.from_game_data()
	var card_id: String = ""
	var base_id: String = ""
	for candidate: String in catalog.cards.ids():
		for slot_type: String in GearSlots.SLOT_TYPES:
			if catalog.cards.fits(candidate, slot_type):
				continue
			var bases: PackedStringArray = catalog.bases_for(slot_type)
			if not bases.is_empty():
				card_id = candidate
				base_id = bases[0]
				break
		if not card_id.is_empty():
			break
	assert_false(card_id.is_empty(), "現行資料有限制部位的卡")
	var source: Dictionary = {
		"version": 1, "cards": {}, "gear_storage": [{"uid": 1, "base": base_id, "cards": [card_id]}]
	}
	var migrator: SaveMigrator = SaveMigrator.for_kind(SaveSchema.KIND_ACCOUNT)
	var result: Dictionary = migrator.migrate(source)
	assert_eq(int(result["version"]), SaveSchema.ACCOUNT_VERSION, "遷移到目前版本")
	assert_eq(int(result["cards"].get(card_id, 0)), 1, "%s 退回收藏" % card_id)
	assert_eq(result["gear_storage"][0]["cards"], [""], "插槽清空")


## 舊詞綴裝備的帳號檔（tests/fixtures/legacy_gear）當成第 1 版遷移：裝備不變（遷移不碰詞綴；6 → 7 只補橘裝的空插槽）。
func test_legacy_gear_survives_migration() -> void:
	var fixture: Dictionary = JSON.parse_string(
		FileAccess.get_file_as_string("res://tests/fixtures/legacy_gear/legacy_save.json")
	)
	var source: Dictionary = (fixture["account"] as Dictionary).duplicate(true)
	source["version"] = 1
	var migrator: SaveMigrator = SaveMigrator.for_kind(SaveSchema.KIND_ACCOUNT)
	var result: Dictionary = migrator.migrate(source)
	assert_eq(migrator.last_result, SaveMigrator.Result.OK, "成功")
	var expected: Dictionary = SaveMigrator.account_v6_to_v7(
		{"gear_storage": (fixture["account"]["gear_storage"] as Array).duplicate(true)}
	)
	assert_eq(
		JSON.stringify(result["gear_storage"], "", true, true),
		JSON.stringify(expected["gear_storage"], "", true, true),
		"舊裝備不變（只有橘裝補成 3 槽）"
	)


## 帳號檔 2 → 3（怪物換血 D-25，tests/fixtures/legacy_roster）：卡片、鑲嵌、退卡、紀錄、首殺成就改新 ID。
func test_account_v2_to_v3_renames_roster() -> void:
	var source: Dictionary = JSON.parse_string(
		FileAccess.get_file_as_string("res://tests/fixtures/legacy_roster/account_v2.json")
	)
	var migrator: SaveMigrator = SaveMigrator.for_kind(SaveSchema.KIND_ACCOUNT)
	var result: Dictionary = migrator.migrate(source)
	assert_eq(migrator.last_result, SaveMigrator.Result.OK, "成功")
	assert_eq(int(result["version"]), SaveSchema.ACCOUNT_VERSION, "升到目前版本")
	var cards: Dictionary = result["cards"]
	# 收藏：野豬 2 + 樹精 1 + 屍鬼 1，再加上兩件鑲錯部位退回的（劍上的野豬、褲子上的樹精）。
	assert_eq(int(cards.get("card_mob_draugr", 0)), 6, "多對一的卡相加，鑲錯部位的退回")
	assert_eq(int(cards.get("card_mob_mud_crawler", 0)), 1, "蟾蜍 → 灰泥爬行者")
	assert_eq(int(cards.get("card_mob_dvergr_miner", 0)), 3, "蝙蝠 → 狂化侏儒礦工")
	assert_eq(int(cards.get("card_boss_dvalinn_shade", 0)), 1, "災主卡")
	assert_eq(int(cards.get("card_mini_forge_warden", 0)), 1, "沿用 ID 的卡不動")
	var gear: Array = result["gear_storage"]
	assert_eq(gear[0]["cards"], [""], "劍上的卡換成屍鬼卡（只能鑲盔甲）後退回")
	assert_eq(gear[1]["cards"], ["card_mob_ember_thrower", ""], "頭盔上的卡改 ID、留在原位")
	assert_eq(gear[2]["cards"], [""], "褲子上的卡換成屍鬼卡後退回")
	assert_eq(gear[3]["cards"], ["card_mob_slag_beetle"], "盾上的卡改 ID、留在原位")
	var records: Dictionary = result["records"]
	assert_eq(int(records.get("slain:mini_pyre_ravager", 0)), 3, "首殺次數相加")
	assert_eq(int(records.get("slain:boss_dvalinn_shade", 0)), 1, "災主首殺")
	assert_eq(int(records.get("slain:mini_forge_warden", 0)), 3, "沿用 ID 的不動")
	assert_eq(int(records.get("card:card_mob_draugr", 0)), 1, "卡片種類合併成一種")
	assert_eq(int(records.get("card:card_mini_pyre_ravager", 0)), 1, "卡片種類取較大值")
	assert_eq(int(records.get("kills", 0)), 5400, "其他紀錄不動")
	# 首殺成就的改名只看 2 → 3 這一步（7 → 8 會照新成就表重建已領清單，test_save_migrator_v8）。
	var renamed: Dictionary = SaveMigrator.account_v2_to_v3(
		JSON.parse_string(
			FileAccess.get_file_as_string("res://tests/fixtures/legacy_roster/account_v2.json")
		),
		GearCatalog.from_game_data()
	)
	var claimed: Dictionary = renamed["achievements"]
	assert_eq(int(claimed.get("ach_slay_mini_pyre_ravager", 0)), 1, "新舊都領過只留一筆")
	assert_eq(int(claimed.get("ach_slay_boss_dvalinn_shade", 0)), 1, "已領的災主成就改 ID")
	assert_eq(int(claimed.get("ach_kills_1000", 0)), 1, "其他成就不動")
	assert_eq(int(renamed["saga_points"]), 7, "點數不退")
	for key: Variant in cards.keys() + records.keys() + claimed.keys():
		for old_id: String in SaveMigrator.ROSTER_6J:
			assert_false(str(key).ends_with(old_id), "%s 沒有舊 ID" % key)
	var final_claimed: Dictionary = result["achievements"]
	assert_eq(int(final_claimed.get("ach_kills_1000", 0)), 1, "升到目前版本：擊殺 5400 的成就已領")
	assert_eq(Achievements.from_game_data().claimable_ids(result).size(), 0, "重建後沒有可以再領的")


## 帳號檔 3 → 4（D-27，tests/fixtures/legacy_rework）：長矛、符文書刪除，照刪除當時的賣價退款。
## 期望值是刪除前用 Trader.gear_silver／gear_marks 在當時的資料上算的（5 號 212／6、6 號 40／0、
## 7 號 556／40）。
func test_account_v3_to_v4_refunds_retired_gear() -> void:
	var source: Dictionary = JSON.parse_string(
		FileAccess.get_file_as_string("res://tests/fixtures/legacy_rework/account_v3.json")
	)
	var migrator: SaveMigrator = SaveMigrator.for_kind(SaveSchema.KIND_ACCOUNT)
	var result: Dictionary = migrator.migrate(source)
	assert_eq(migrator.last_result, SaveMigrator.Result.OK, "成功")
	var uids: Array[int] = []
	for item: Dictionary in result["gear_storage"]:
		uids.append(int(item["uid"]))
		assert_false(SaveMigrator.RETIRED_GEAR_6L.has(str(item["base"])), "倉庫沒有已刪的武器")
	assert_eq(uids, [1, 2, 3, 8], "其他裝備留著")
	assert_eq(int(result["silver"]), 500 + 808 + 250, "退碎銀 212 + 40 + 556，再加 5 → 6 的礦石 250")
	assert_eq(int(result["marks"]), 10 + 46, "退印記 6 + 0 + 40")
	var cards: Dictionary = result["cards"]
	assert_eq(int(cards.get("card_mob_dvergr_miner", 0)), 2, "收藏 1 + 退回 1")
	assert_eq(int(cards.get("card_mini_pyre_ravager", 0)), 1, "長矛上的卡退回")
	assert_eq(int(cards.get("card_mob_keg_puppet", 0)), 1, "符文書上的卡退回")
	assert_false(cards.has("card_mini_cartmaster"), "沒刪的劍上的卡不動")
	assert_eq(migrator.notices.size(), 3, "三則通知：裝備退款、礦石換算、特權重置")
	assert_eq(migrator.notices[0]["kind"], SaveMigrator.NOTICE_GEAR_RETIRED, "通知種類")
	assert_eq(migrator.notices[0]["args"], [3, 808, 46, 3], "件數、碎銀、印記、卡片")
	assert_eq(migrator.notices[1]["kind"], SaveMigrator.NOTICE_ORES_CONVERTED, "礦石的通知")
	assert_eq(migrator.notices[2]["kind"], SaveMigrator.NOTICE_PRIVILEGES_RESET, "特權的通知")
	var ores: Dictionary = result["ores"]
	assert_eq(ores.size(), 2, "停用的收回")
	assert_eq(int(ores["ore_bog_iron"]), 4, "T1 個數不變")
	assert_eq(int(ores["ore_star_iron"]), 2, "T2 個數不變")
	assert_false((source["privilege_levels"] as Dictionary).is_empty(), "夾具升過特權")
	assert_eq(result["privilege_levels"], {}, "7 → 8 特權歸零（M-42）")
	var again: Dictionary = migrator.migrate(result)
	assert_eq(int(again["silver"]), int(result["silver"]), "目前版本不再退款")
	assert_true(migrator.notices.is_empty(), "也不再通知")


## 第 4 版的帳號檔：熔爐監工卡鑲在護甲上（改到飾品之前合法）→ 退回收藏，飾品上的不動。
func test_account_v4_to_v5_returns_moved_card() -> void:
	var catalog: GearCatalog = GearCatalog.from_game_data()
	var card: String = "card_mini_forge_warden"
	var armor: String = catalog.bases_for(GearSlots.ARMOR)[0]
	var ring: String = catalog.bases_for(GearSlots.ACCESSORY)[0]
	var source: Dictionary = {
		"version": 4,
		"cards": {},
		"gear_storage":
		[
			{"uid": 1, "base": armor, "cards": [card]},
			{"uid": 2, "base": ring, "cards": [card]},
		],
	}
	var result: Dictionary = SaveMigrator.for_kind(SaveSchema.KIND_ACCOUNT).migrate(source)
	assert_eq(int(result["version"]), SaveSchema.ACCOUNT_VERSION)
	assert_eq(int(result["cards"].get(card, 0)), 1, "護甲上的退回收藏")
	assert_eq(result["gear_storage"][0]["cards"], [""], "護甲的插槽清空")
	assert_eq(result["gear_storage"][1]["cards"], [card], "飾品上的不動")


## 帳號檔 5 → 6（M-25）：沼鐵、星隕鐵沿用 ID、個數不變；停用的礦石照 250 退碎銀並移除；有礦石就通知。
func test_account_v5_to_v6_converts_ores() -> void:
	var retired: String = SaveMigrator.RETIRED_ORES_6N.keys()[0]
	assert_eq(SaveMigrator.RETIRED_ORES_6N[retired], 250, "停用時的售價")
	var migrator: SaveMigrator = SaveMigrator.for_kind(SaveSchema.KIND_ACCOUNT)
	var source: Dictionary = {
		"version": 5,
		"silver": 100,
		"ores": {"ore_bog_iron": 3, "ore_star_iron": 2, retired: 4},
	}
	var result: Dictionary = migrator.migrate(source)
	assert_eq(int(result["version"]), SaveSchema.ACCOUNT_VERSION)
	assert_eq(int(result["silver"]), 100 + 4 * 250, "退 4 × 250")
	assert_eq(result["ores"], {"ore_bog_iron": 3, "ore_star_iron": 2}, "T1、T2 不變，停用的移除")
	assert_eq(migrator.notices.size(), 1, "一則通知")
	assert_eq(migrator.notices[0]["kind"], SaveMigrator.NOTICE_ORES_CONVERTED, "通知種類")
	assert_eq(migrator.notices[0]["args"], [4, 1000], "個數、碎銀")
	assert_ne(SaveNotices.text(migrator.notices[0]), "UI_SAVE_NOTICE_ORES_CONVERTED", "有翻譯")
	var only_t1: Dictionary = migrator.migrate({"version": 5, "ores": {"ore_bog_iron": 1}})
	assert_eq(int(only_t1.get("silver", 0)), 0, "沒有停用的礦石：不退款")
	assert_eq(migrator.notices[0]["args"], [0, 0], "仍通知改名")
	migrator.migrate({"version": 5, "ores": {}})
	assert_true(migrator.notices.is_empty(), "沒有礦石：不通知")


## 帳號檔 6 → 7（M-30）：橘裝 2 槽補成 3 槽，已鑲的卡不動；其他品質已經夠的不變，不會減少。
func test_account_v6_to_v7_pads_legendary_slots() -> void:
	var card: String = "card_mob_raven"
	var source: Dictionary = {
		"version": 6,
		"gear_storage":
		[
			{"uid": 1, "base": "eq_amulet", "quality": 4, "cards": [card, ""]},
			{"uid": 2, "base": "eq_amulet", "quality": 3, "cards": ["", ""]},
			{"uid": 3, "base": "eq_amulet", "quality": 0, "cards": []},
			{"uid": 4, "base": "eq_amulet", "quality": 4},
		],
	}
	var result: Dictionary = SaveMigrator.for_kind(SaveSchema.KIND_ACCOUNT).migrate(source)
	assert_eq(int(result["version"]), SaveSchema.ACCOUNT_VERSION, "升版")
	var storage: Array = result["gear_storage"]
	assert_eq(storage[0]["cards"], [card, "", ""], "橘裝補成 3 槽，卡片不動")
	assert_eq(storage[1]["cards"], ["", ""], "紫裝 2 槽不變")
	assert_eq(storage[2]["cards"], [], "白裝 0 槽")
	assert_eq(storage[3]["cards"], ["", "", ""], "沒有 cards 的橘裝也補上")
	assert_eq(SaveMigrator.CARD_SLOTS_6N, [0, 1, 1, 2, 3], "凍結的插槽數")


## 只有 {"version": 3} 的帳號檔：沒有東西可退，不通知。
func test_account_v3_to_v4_minimal() -> void:
	var migrator: SaveMigrator = SaveMigrator.for_kind(SaveSchema.KIND_ACCOUNT)
	var result: Dictionary = migrator.migrate({"version": 3})
	assert_eq(int(result["version"]), SaveSchema.ACCOUNT_VERSION, "升版")
	assert_eq(int(result.get("silver", 0)), 0, "沒有退款")
	assert_true(migrator.notices.is_empty(), "不通知")


## 凍結的退款價和刪除前的賣價規則一致（品質超出表時係數 1、印記 0）。
func test_retired_gear_price() -> void:
	var retired: String = SaveMigrator.RETIRED_GEAR_6L.keys()[0]
	var item: Dictionary = {"base": retired, "tier": 3, "quality": 2, "refine": 4}
	assert_almost_eq(SaveMigrator.retired_gear_score(item), 106.0, 0.001, "(30 × 1.5 + 8) × 2")
	assert_eq(SaveMigrator.retired_gear_silver(item), 212, "2 碎銀／點")
	assert_eq(SaveMigrator.retired_gear_marks(item), 6, "品質 2：每階 2")
	var odd: Dictionary = {"base": retired, "tier": 2, "quality": 9}
	assert_almost_eq(SaveMigrator.retired_gear_score(odd), 40.0, 0.001, "係數 1")
	assert_eq(SaveMigrator.retired_gear_marks(odd), 0, "印記 0")


## 角色檔 1 → 2：補上天賦配置版本 0；只有 {"version": 1} 也可以。
func test_character_v1_to_v2() -> void:
	var migrator: SaveMigrator = SaveMigrator.for_kind(SaveSchema.KIND_CHARACTER)
	var result: Dictionary = migrator.migrate({"version": 1})
	assert_eq(int(result["version"]), 2, "升到第 2 版")
	assert_eq(int(result[SaveSchema.KEY_TALENT_LAYOUT]), 0, "配置版本 0")


## 每個舊 ID 都對到現行資料裡的怪物，而且對照表不含沿用的 ID。
func test_roster_6j_targets_exist() -> void:
	var monster_ids: PackedStringArray = []
	for path: String in [
		"res://data/monsters/ashen_marches.json", "res://data/monsters/nidavellir_deeps.json"
	]:
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		for key: String in data:
			if data[key] is Array:
				for entry: Variant in data[key]:
					if entry is Dictionary and (entry as Dictionary).has("id"):
						monster_ids.append(str(entry["id"]))
	assert_eq(SaveMigrator.ROSTER_6J.size(), 22, "22 個舊 ID")
	for old_id: String in SaveMigrator.ROSTER_6J:
		assert_false(monster_ids.has(old_id), "%s 不在現行資料" % old_id)
		assert_true(monster_ids.has(SaveMigrator.ROSTER_6J[old_id]), "%s 的新 ID 在現行資料" % old_id)
