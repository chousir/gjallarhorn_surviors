extends GutTest
## 成就與吟遊史官（S1.10-06、S1.6-08 的局外升級、03-formulas.md 第 18 節）：資料、累積紀錄、
## 進度與領取、舊存檔補登、特權升級的花費與扣點、遠征開局套用帳號的特權等級、結算時的紀錄與剛達成的成就。

const ROOT: String = "user://test_saves/achievements"
const ASHEN: String = "map_ashen_marches"
const OPEN_MAP: Dictionary = {
	"bounds": {"min": [-40.0, -40.0], "max": [40.0, 40.0]},
	"cell_size": 1.0,
	"spawn": [0.0, 0.0],
	"obstacles": [],
}

var _table: Achievements
var _config: Dictionary


func before_all() -> void:
	_table = Achievements.from_game_data()
	_config = GameData.get_balance_section("privileges")


func after_all() -> void:
	SaveStore.remove_tree(ROOT)
	SaveManager.open(SaveManager.default_root())
	Session.clear_character()


func _index(id: String) -> int:
	var index: int = _table.find(id)
	assert_gte(index, 0, "有成就 %s" % id)
	return index


# ---- 資料 ----


func test_data() -> void:
	assert_gt(_table.size(), 0)
	var seen: Dictionary = {}
	var expedition_maps: Array = []
	for entry: Variant in GameData.expeditions.get("maps", []):
		expedition_maps.append(str((entry as Dictionary).get("id", "")))
	for i: int in _table.size():
		var id: String = _table.id_of(i)
		assert_true(id.begins_with("ach_"), "前綴：%s" % id)
		assert_false(seen.has(id), "不重複：%s" % id)
		seen[id] = true
		var kind: String = _table.kind_of(i)
		assert_has(Achievements.KINDS, kind, "%s 的種類" % id)
		assert_gt(_table.points_of(i), 0, "%s 有點數" % id)
		assert_gt(_table.goal_of(i), 0, "%s 有目標" % id)
		var name_key: String = Achievements.name_key(id)
		assert_ne(tr(name_key), name_key, "翻譯：%s" % name_key)
		var target: String = _table.target_of(i)
		if kind == Achievements.KIND_CLEAR_MAP:
			assert_has(expedition_maps, target, "%s：地圖存在" % id)
		elif kind == Achievements.KIND_SLAY:
			var rank: String = str(GameData.get_monster(target).get("rank", ""))
			assert_has(["miniboss", "boss"], rank, "%s：目標是頭目或災主" % id)
		else:
			assert_eq(target, "", "%s：數量型沒有目標" % id)
		var condition: String = SkaldPanel.condition_text(_table, i)
		assert_false(condition.contains("%"), "%s 的條件文字填好了：%s" % [id, condition])
	for kind: String in Achievements.KINDS:
		var key: String = Achievements.kind_key(kind)
		assert_ne(tr(key), key, "翻譯：%s" % key)
	assert_eq(_table.goal_of(_index("ach_cards_10")), 10, "收集 10 種卡片")


## 點數預算（M-42，equipment_cards_items.md 第 3.3E 節）：階段一升滿 29、階段二再 47、共 76；
## 里程碑 A 的成就表 13 項共 27 點，升不滿階段一（缺主線 3～5、分支 A、卡片 30 種，在里程碑 B）。
func test_point_budget() -> void:
	assert_eq(PrivilegeShop.stage_cost(_config, 1), 29, "階段一 29 點")
	assert_eq(PrivilegeShop.stage_cost(_config, 2), 47, "階段二 47 點")
	assert_eq(PrivilegeShop.total_cost(_config), 76, "全部 76 點")
	assert_eq(_table.size(), 13, "里程碑 A 的成就 13 項")
	assert_eq(_table.total_points(), 27, "里程碑 A 的成就共 27 點")
	assert_lt(_table.total_points(), PrivilegeShop.stage_cost(_config, 1), "里程碑 A 升不滿階段一")
	var caps: Array[int] = []
	var tops: Array[int] = []
	for id: String in DraftPrivileges.IDS:
		caps.append(PrivilegeShop.stage_one_max(_config, id))
		tops.append(PrivilegeShop.max_level(_config, id))
	assert_eq(caps, [3, 6, 3, 2, 1], "階段一上限：重抽全部、重抽卡片、放逐、專注、變換神祇")
	assert_eq(tops, [5, 10, 5, 3, 2], "階段二上限")


# ---- 公式 ----


## 03-formulas.md 第 18.1 節的測試向量。
func test_upgrade_cost_formula() -> void:
	assert_eq(Formulas.privilege_upgrade_cost(0, 2, 1.0), 2, "重抽全部第 1 次")
	assert_eq(Formulas.privilege_upgrade_cost(3, 2, 1.0), 5, "重抽全部第 4 次")
	var reroll_card: Array[int] = []
	for bought: int in 8:
		reroll_card.append(Formulas.privilege_upgrade_cost(bought, 1, 0.5))
	assert_eq(reroll_card, [1, 1, 2, 2, 3, 3, 4, 4], "重抽卡片")
	var banish: Array[int] = []
	for bought: int in 4:
		banish.append(Formulas.privilege_upgrade_cost(bought, 2, 1.0))
	assert_eq(banish, [2, 3, 4, 5], "放逐（M-42）")
	var focus: Array[int] = []
	for bought: int in 3:
		focus.append(Formulas.privilege_upgrade_cost(bought, 3, 2.0))
	assert_eq(focus, [3, 5, 7], "專注（M-42）")
	assert_eq(Formulas.privilege_upgrade_cost(0, 5, 3.0), 5, "變換神祇第 1 次")
	assert_eq(Formulas.privilege_upgrade_cost(1, 5, 3.0), 8, "變換神祇第 2 次")
	assert_eq(Formulas.privilege_upgrade_cost(-1, 2, 1.0), 2, "負數當 0")


# ---- 紀錄與進度 ----


func test_records_and_progress() -> void:
	var account: Dictionary = {}
	var kills: int = _index("ach_kills_1000")
	var job: int = _index("ach_job_15")
	var cards: int = _index("ach_cards_10")
	assert_eq(_table.progress(account, kills), 0)
	assert_eq(_table.state_of(account, kills), Achievements.STATE_LOCKED)
	Achievements.record_expedition(
		account, 600, ["mini_pyre_ravager"], 4, ["card_mob_a", "card_mob_b"]
	)
	Achievements.record_expedition(account, 700, [], 3, ["card_mob_a"])
	assert_eq(Achievements.record_of(account, Achievements.RECORD_KILLS), 1300, "擊殺累加")
	assert_eq(_table.progress(account, kills), 1000, "進度夾到目標")
	assert_eq(_table.state_of(account, kills), Achievements.STATE_CLAIMABLE)
	assert_eq(
		Achievements.record_of(account, Achievements.SLAIN_PREFIX + "mini_pyre_ravager"), 1, "首殺"
	)
	assert_eq(_table.progress(account, job), 4, "Job 記最高的，不會被 3 蓋掉")
	assert_eq(_table.progress(account, cards), 2, "兩種卡片（重複的不算）")
	account["cards"] = {}
	assert_eq(_table.progress(account, cards), 2, "賣掉、鑲嵌不會讓進度倒退")
	var clear: int = _index("ach_clear_ashen_marches")
	assert_eq(_table.progress(account, clear), 0)
	account["cleared_maps"] = [ASHEN]
	assert_eq(_table.progress(account, clear), 1, "通關看 cleared_maps")
	var refine: int = _index("ach_refines_10")
	for k: int in 10:
		Achievements.record_refine(account)
	assert_eq(_table.state_of(account, refine), Achievements.STATE_CLAIMABLE, "精煉 10 次")


## 舊存檔補登：各角色最高的 Job 等級、收藏與鑲嵌中的卡片。
func test_sync_old_save() -> void:
	var account: Dictionary = {
		"cards": {"card_mob_a": 2, "card_mob_b": 0},
		"gear_storage": [{"uid": 1, "cards": ["card_mob_c", ""]}],
	}
	Achievements.sync(account, [{"job_level": 12}, {"job_level": 31}, "壞資料"])
	assert_eq(Achievements.record_of(account, Achievements.RECORD_JOB_LEVEL), 31)
	assert_eq(Achievements.record_of(account, Achievements.CARD_PREFIX + "card_mob_a"), 1)
	assert_eq(Achievements.record_of(account, Achievements.CARD_PREFIX + "card_mob_b"), 0, "0 張不算")
	assert_eq(Achievements.record_of(account, Achievements.CARD_PREFIX + "card_mob_c"), 1, "鑲嵌中")
	Achievements.sync(account, [{"job_level": 5}])
	assert_eq(Achievements.record_of(account, Achievements.RECORD_JOB_LEVEL), 31, "可以重複呼叫")
	var job: int = _index("ach_job_30")
	assert_eq(_table.state_of(account, job), Achievements.STATE_CLAIMABLE, "補登後可以領")


func test_claim() -> void:
	var account: Dictionary = {"saga_points": 2}
	assert_eq(_table.claim(account, "ach_kills_1000"), 0, "還沒達成")
	assert_eq(int(account["saga_points"]), 2, "不改點數")
	assert_eq(_table.claim(account, "ach_nope"), 0, "沒有這個成就")
	Achievements.add_record(account, Achievements.RECORD_KILLS, 12000)
	var before: PackedStringArray = []
	var reached: PackedStringArray = _table.reached_ids(account)
	assert_eq(Array(reached), ["ach_kills_1000", "ach_kills_10000"])
	assert_eq(Array(Achievements.newly_reached(before, reached)), Array(reached), "剛達成的")
	assert_eq(_table.claim(account, "ach_kills_1000"), 2)
	assert_eq(int(account["saga_points"]), 4)
	assert_eq(_table.claim(account, "ach_kills_1000"), 0, "只能領一次")
	assert_eq(_table.state_of(account, _index("ach_kills_1000")), Achievements.STATE_CLAIMED, "已領取")
	assert_eq(Array(_table.reached_ids(account)), Array(reached), "已領取仍算達成（不會再通知）")
	assert_eq(_table.claim_all(account), 2, "全部領取：剩萬人的 2 點")
	assert_eq(int(account["saga_points"]), 6)
	assert_eq(_table.claim_all(account), 0)


## 帳號檔的新欄位：讀檔時補上、數字轉回整數、版本不變（不需要遷移）。
func test_save_fields() -> void:
	var old: Dictionary = SaveSchema.normalize_account({"version": 1, "silver": 3}, {})
	assert_eq(old[Achievements.KEY_RECORDS], {}, "舊帳號補空的紀錄")
	assert_eq(SaveSchema.version_of(old), 1)
	var loaded: Dictionary = (
		SaveSchema
		. normalize_account(
			(
				JSON
				. parse_string(
					(
						JSON
						. stringify(
							{
								"version": 1,
								"records": {"kills": 5, "slain:mini_pyre_ravager": 1},
								"achievements": {"ach_kills_1000": 1},
							}
						)
					)
				)
			),
			{}
		)
	)
	assert_typeof(loaded["records"]["kills"], TYPE_INT, "JSON 的浮點數轉回整數")
	assert_eq(loaded["records"]["slain:mini_pyre_ravager"], 1)
	assert_true(_table.is_claimed(loaded, _index("ach_kills_1000")))


# ---- 特權 ----


func test_privilege_upgrade() -> void:
	var account: Dictionary = {"saga_points": 4}
	var id: String = DraftPrivileges.REROLL_ALL
	assert_eq(PrivilegeShop.level(account, _config, id), 1, "沒升過 = 初始")
	assert_eq(PrivilegeShop.upgrade_cost(account, _config, id), 2)
	assert_eq(PrivilegeShop.upgrade(account, _config, id), PrivilegeShop.OK)
	assert_eq(PrivilegeShop.level(account, _config, id), 2)
	assert_eq(int(account["saga_points"]), 2, "扣 2 點")
	assert_eq(PrivilegeShop.upgrade_cost(account, _config, id), 3, "下一級 3 點")
	assert_eq(PrivilegeShop.upgrade(account, _config, id), PrivilegeShop.DENY_POINTS)
	assert_eq(PrivilegeShop.level(account, _config, id), 2, "失敗不改")
	assert_eq(int(account["saga_points"]), 2)
	assert_eq(PrivilegeShop.upgrade(account, _config, "nope"), PrivilegeShop.DENY_UNKNOWN)
	account["saga_points"] = 100
	var swap: String = DraftPrivileges.SWAP_GOD
	assert_eq(PrivilegeShop.upgrade(account, _config, swap), PrivilegeShop.OK)
	assert_eq(PrivilegeShop.upgrade(account, _config, swap), PrivilegeShop.DENY_STAGE, "階段一上限 1")
	assert_eq(PrivilegeShop.upgrade_cost(account, _config, swap), 0, "階段二鎖定時沒有花費")
	assert_false(PrivilegeShop.stage_two_open(account, _config), "還沒通關主線 5")
	account["cleared_maps"] = [str(_config["stage_two_requires"])]
	assert_true(PrivilegeShop.stage_two_open(account, _config), "通關主線 5")
	assert_eq(PrivilegeShop.upgrade_cost(account, _config, swap), 8, "階段二第 1 級 8 點")
	assert_eq(PrivilegeShop.upgrade(account, _config, swap), PrivilegeShop.OK)
	assert_eq(PrivilegeShop.upgrade(account, _config, swap), PrivilegeShop.DENY_MAX, "上限 2")
	assert_eq(PrivilegeShop.upgrade_cost(account, _config, swap), 0)
	account["privilege_levels"][DraftPrivileges.BANISH] = 99
	assert_eq(PrivilegeShop.level(account, _config, DraftPrivileges.BANISH), 5, "壞資料夾到上限")


## 完成條件：升級特權後進遠征次數正確（Arena 在有角色時呼叫 PrivilegeShop.apply）。
func test_apply_to_battle() -> void:
	var battle: Battle = _battle("mage", "map_test_arena")
	assert_eq(battle.privileges.levels[DraftPrivileges.FOCUS], 0, "沒有角色：初始值")
	var account: Dictionary = {"saga_points": 100}
	for k: int in 2:
		PrivilegeShop.upgrade(account, _config, DraftPrivileges.FOCUS)
	PrivilegeShop.upgrade(account, _config, DraftPrivileges.REROLL_CARD)
	PrivilegeShop.apply(battle.privileges, account, _config)
	assert_eq(battle.privileges.levels[DraftPrivileges.FOCUS], 2)
	assert_eq(battle.privileges.uses(DraftPrivileges.FOCUS), 2, "本局次數 = 等級")
	assert_eq(battle.privileges.uses(DraftPrivileges.REROLL_CARD), 3)
	assert_eq(battle.privileges.uses(DraftPrivileges.REROLL_ALL), 1, "沒升的照初始")
	battle.privileges.set_level(DraftPrivileges.FOCUS, 1)
	assert_eq(battle.privileges.uses(DraftPrivileges.FOCUS), 1, "除錯面板仍可以改")


# ---- 遠征 ----


## 戰鬥：擊敗頭目與災主時記在 RunState.slain（一般怪不記）。
func test_battle_records_slain() -> void:
	var battle: Battle = _battle("swordsman", ASHEN)
	for monster_id: String in ["mini_pyre_ravager", "boss_esk", "mob_draugr"]:
		var type_index: int = battle.enemies.type_index_of(monster_id)
		if type_index < 0:
			continue
		var index: int = battle.enemies.spawn(type_index, Vector2(3.0, 3.0))
		battle.hits.strike(battle.enemies, index, 1.0e9, "sw_basic")
	battle._resolve_hits()
	assert_eq(Array(battle.run.slain), ["mini_pyre_ravager", "boss_esk"])


## 結算：記下擊殺、首殺、Job 等級、拿到的卡片，回傳剛達成的成就；存進帳號檔。
func test_settlement_records() -> void:
	SaveStore.remove_tree(ROOT)
	var repo: SaveRepository = SaveManager.open(ROOT)
	var created: Dictionary = repo.create_character({"name": "史官測試", "class_id": "mage"})
	Session.character = created
	var drop_list: Array[Dictionary] = [{"kind": "card", "card": "card_mob_draugr"}]
	var slain: PackedStringArray = ["mini_pyre_ravager", "boss_esk"]
	var summary: Dictionary = Session.settle_expedition(5136.0, true, ASHEN, drop_list, 1200, slain)
	var reached: PackedStringArray = summary[Session.KEY_ACHIEVEMENTS]
	for id: String in ["ach_clear_ashen_marches", "ach_kills_1000"]:
		assert_has(Array(reached), id, "剛達成：%s" % id)
	assert_false(Array(reached).has("ach_clear_nidavellir_deeps"), "沒打的不算")
	var account: Dictionary = (
		SaveRepository.new(ROOT, GameData.get_balance_section("save")).load_account()
	)
	assert_eq(int(account["records"]["kills"]), 1200, "存進帳號檔")
	assert_eq(int(account["records"]["slain:boss_esk"]), 1, "首殺照樣記")
	assert_eq(int(account["records"]["card:card_mob_draugr"]), 1)
	assert_eq(
		int(account["records"][Achievements.RECORD_JOB_LEVEL]),
		int(summary[CharacterProgress.KEY_JOB_TO])
	)
	var again: Dictionary = Session.settle_expedition(100.0, true, ASHEN, [], 10, slain)
	assert_eq(Array(again[Session.KEY_ACHIEVEMENTS]), [], "第二次沒有新的")
	Session.clear_character()


func _battle(class_id: String, map_id: String) -> Battle:
	var battle: Battle = Battle.new(
		ArenaMap.from_layout(OPEN_MAP),
		GameData.get_class_data(class_id),
		GameData.map_monsters(map_id),
		GameData.balance,
		Rng.new(5),
		GameData.skills
	)
	battle.spawner.enabled = false
	return battle
