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
		{"cards": [{"id": "card_mob_boar", "slots": ["weapon"], "effects": []}]}
	)
	var migrator: SaveMigrator = SaveMigrator.new(2)
	migrator.add_step(
		1, func(data: Dictionary) -> Dictionary: return SaveMigrator.account_v1_to_v2(data, catalog)
	)
	var source: Dictionary = {
		"version": 1,
		"silver": 9,
		"cards": {"card_mob_boar": 1},
		"gear_storage":
		[
			{"uid": 1, "base": "eq_iron_helm", "cards": ["card_mob_boar", ""]},
			{"uid": 2, "base": "eq_broadsword", "cards": ["card_mob_boar"]},
		],
	}
	var result: Dictionary = migrator.migrate(source)
	assert_eq(migrator.last_result, SaveMigrator.Result.OK, "成功")
	assert_eq(int(result["version"]), 2, "升到第 2 版")
	assert_eq(int(result["cards"]["card_mob_boar"]), 2, "頭盔上的野豬卡退回收藏")
	assert_eq(result["gear_storage"][0]["cards"], ["", ""], "頭盔的插槽清空")
	assert_eq(result["gear_storage"][1]["cards"], ["card_mob_boar"], "武器上的不動")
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


## 舊詞綴裝備的帳號檔（tests/fixtures/legacy_gear）當成第 1 版遷移：裝備一件都不變（遷移不碰詞綴）。
func test_legacy_gear_survives_migration() -> void:
	var fixture: Dictionary = JSON.parse_string(
		FileAccess.get_file_as_string("res://tests/fixtures/legacy_gear/legacy_save.json")
	)
	var source: Dictionary = (fixture["account"] as Dictionary).duplicate(true)
	source["version"] = 1
	var migrator: SaveMigrator = SaveMigrator.for_kind(SaveSchema.KIND_ACCOUNT)
	var result: Dictionary = migrator.migrate(source)
	assert_eq(migrator.last_result, SaveMigrator.Result.OK, "成功")
	assert_eq(
		JSON.stringify(result["gear_storage"], "", true, true),
		JSON.stringify(fixture["account"]["gear_storage"], "", true, true),
		"舊裝備不變"
	)
