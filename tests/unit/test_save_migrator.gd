extends GutTest
## SaveMigrator（WP4.1；04-architecture.md 第 10 節）：依序套用遷移步驟、版本欄位、失敗的三種原因。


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
