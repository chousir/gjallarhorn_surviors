extends GutTest
## 帳號檔 7 → 8（M-42）：特權改兩階段、成就表換成階段一的表。升過的特權歸零；已領清單重建成新表裡
## 已達成的；傳頌點數 = 這些成就的點數合計（不是加上去）；有東西被重置時才通知。


## 小成就表：通關灰燼 3、擊殺 1000 2 點、擊殺 10000 2 點、Job 15 2 點。
func _table() -> Achievements:
	return (
		Achievements
		. new(
			[
				{
					"id": "ach_clear_ashen_marches",
					"kind": "clear_map",
					"target": "map_ashen_marches",
					"goal": 1,
					"points": 3,
				},
				{"id": "ach_kills_1000", "kind": "kills", "goal": 1000, "points": 2},
				{"id": "ach_kills_10000", "kind": "kills", "goal": 10000, "points": 2},
				{"id": "ach_job_15", "kind": "job_level", "goal": 15, "points": 2},
			]
		)
	)


func test_resets_privileges_and_recounts_saga() -> void:
	var notices: Array[Dictionary] = []
	var data: Dictionary = {
		"version": 7,
		"cleared_maps": ["map_ashen_marches"],
		"records": {"kills": 2400, "job_level": 9, "slain:boss_esk": 1},
		"achievements": {"ach_slay_boss_esk": 1, "ach_kills_1000": 1, "ach_job_10": 1},
		"privilege_levels": {"focus": 2, "banish": 4},
		"saga_points": 6,
	}
	var result: Dictionary = SaveMigrator.account_v7_to_v8(data, notices, _table())
	assert_eq(result["privilege_levels"], {}, "特權全部回到初始")
	assert_eq(
		result["achievements"],
		{"ach_clear_ashen_marches": 1, "ach_kills_1000": 1},
		"已領清單 = 新表裡已達成的（舊的首殺、Job 10 不留）"
	)
	assert_eq(int(result["saga_points"]), 5, "通關 3 + 擊殺 1000 的 2 = 5（不是 6 + 5）")
	assert_eq(notices.size(), 1, "有重置就通知")
	assert_eq(notices[0]["kind"], SaveMigrator.NOTICE_PRIVILEGES_RESET)
	assert_eq(notices[0]["args"], [5], "通知寫重算後的點數")


func test_untouched_account_is_quiet() -> void:
	var notices: Array[Dictionary] = []
	var result: Dictionary = SaveMigrator.account_v7_to_v8({"version": 7}, notices, _table())
	assert_eq(int(result["saga_points"]), 0)
	assert_eq(result["achievements"], {})
	assert_eq(notices.size(), 0, "沒有升過特權、沒有領過成就：不通知")


## 帳號檔走完整的遷移：用現行的成就表，版本升到 8，通知經 migrator.notices 出來。
func test_full_migration_uses_live_table() -> void:
	var migrator: SaveMigrator = SaveMigrator.for_kind(SaveSchema.KIND_ACCOUNT)
	var result: Dictionary = (
		migrator
		. migrate(
			{
				"version": 7,
				"records": {"kills": 60000, "refines": 35},
				"achievements": {"ach_kills_1000": 1},
				"privilege_levels": {"reroll_all": 5},
				"saga_points": 1,
			}
		)
	)
	assert_eq(int(result["version"]), 8, "升到 8")
	assert_eq(SaveSchema.ACCOUNT_VERSION, 8)
	var expected: int = 0
	var table: Achievements = Achievements.from_game_data()
	for id: String in [
		"ach_kills_1000", "ach_kills_10000", "ach_kills_50000", "ach_refines_10", "ach_refines_30"
	]:
		expected += table.points_of(table.find(id))
		assert_true(table.is_claimed(result, table.find(id)), "%s 已領" % id)
	assert_eq(expected, 8, "擊殺 2 + 2 + 2、精煉 1 + 1")
	assert_eq(int(result["saga_points"]), expected, "傳頌點數照新表重算")
	assert_eq(result["privilege_levels"], {}, "特權歸零")
	assert_eq(migrator.notices.size(), 1, "通知一次")
	assert_eq(table.claimable_ids(result).size(), 0, "沒有可以再領的")
