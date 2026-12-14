extends GutTest
## 遠征的永久裝備與卡片掉落（S1.8-04～05、S1.1-03；03-formulas.md 第 15 節）：
## 沒有每局上限（強制必掉時每隻都掉）、每隻災主掉 1 件、戰利品加成乘在機率上、預設機率的整局模擬、
## 只出這個職業能穿的、階級範圍與最低品質、戰利品加成提高品質、同種子重現、
## 地上的拾取與磁鐵、通關時全部撿起、寫進帳號檔（發 uid、卡片張數、存檔往返）、
## 在 Battle 裡菁英死亡掉原本那種一般怪的卡、不打亂其他亂數。

const SEED: int = 52
const SAVE_ROOT: String = "user://test_saves/gear_drops"
const VIEW: Rect2 = Rect2(-10.0, -10.0, 20.0, 20.0)
const STEP: float = 0.05
const ASHEN_TIERS: Vector2i = Vector2i(1, 2)
const RANKS: PackedStringArray = ["normal", "elite", "miniboss", "boss"]
## 整局的擊殺組成（活到災主戰並打倒災主的 bot 在預設難度的量級：一般怪、菁英、頭目 4、災主 1）。
const RUN_NORMAL_KILLS: int = 3700
const RUN_ELITE_KILLS: int = 70
const RUN_MINIBOSS_KILLS: int = 4
const SIMULATED_RUNS: int = 200

var _generator: GearGenerator


func before_all() -> void:
	_generator = GearGenerator.new(GearCatalog.from_game_data())


func after_all() -> void:
	SaveStore.remove_tree(SAVE_ROOT)


## 平衡區段 loot；forced 時每一階都必掉裝備與卡片。
func _config(forced: bool = false) -> Dictionary:
	var config: Dictionary = GameData.get_balance_section("loot").merged(
		GameData.get_balance_section("quality")
	)
	if forced:
		var always: Dictionary = {}
		for rank: String in RANKS:
			always[rank] = 1.0
		config["gear_chance"] = always
		config["card_chance"] = always.duplicate()
	return config


func _drops(
	bonus: float, forced: bool = false, class_id: String = "swordsman", seed_value: int = SEED
) -> GearDrops:
	return GearDrops.new(
		_config(forced), _generator, class_id, ASHEN_TIERS, bonus, Rng.new(seed_value)
	)


func _gear_count(drop_list: Array[Dictionary]) -> int:
	var total: int = 0
	for drop: Dictionary in drop_list:
		if drop[GearDrops.KEY_KIND] == GearDrops.KIND_GEAR:
			total += 1
	return total


func _kill_many(drop_list: GearDrops, rank: String, count: int) -> int:
	var gear: int = 0
	for k: int in count:
		gear += _gear_count(drop_list.roll_kill(rank, "mob_cinder_hound"))
	return gear


# ---- 機率（S1.8-04～05、第 15 節） ----


func test_no_cap_every_forced_kill_drops() -> void:
	for bonus: float in [0.0, 1.0]:
		var drop_list: GearDrops = _drops(bonus, true)
		var gear: int = (
			_kill_many(drop_list, "normal", 300)
			+ _kill_many(drop_list, "elite", 30)
			+ _kill_many(drop_list, "miniboss", 4)
		)
		assert_eq(gear, 334, "加成 %.1f：每一隻都掉，沒有上限" % bonus)
		assert_eq(drop_list.regular_dropped, 334)


func test_every_calamity_kill_drops_one() -> void:
	var drop_list: GearDrops = _drops(0.0, true)
	assert_eq(_kill_many(drop_list, "boss", 3), 3, "每隻災主都掉 1 件")
	assert_eq(drop_list.calamity_dropped, 3)
	assert_eq(drop_list.regular_dropped, 0, "災主另外計數")


func test_loot_bonus_multiplies_chances() -> void:
	var config: Dictionary = _config()
	config["gear_chance"] = {"normal": 0.1, "elite": 0.6}
	config["card_chance"] = {"normal": 0.05}
	for bonus: float in [0.0, 0.5, 1.0]:
		var drop_list: GearDrops = GearDrops.new(
			config, _generator, "swordsman", ASHEN_TIERS, bonus, Rng.new(SEED)
		)
		assert_almost_eq(drop_list.gear_chance("normal"), 0.1 * (1.0 + bonus), 1e-6)
		assert_almost_eq(drop_list.card_chance("normal"), 0.05 * (1.0 + bonus), 1e-6)
		assert_almost_eq(drop_list.gear_chance("miniboss"), 0.0, 1e-6, "沒列的階級不掉")
		var kills: int = 4000
		var expected: float = kills * 0.1 * (1.0 + bonus)
		var gear: int = _kill_many(drop_list, "normal", kills)
		assert_between(float(gear), expected * 0.9, expected * 1.1, "加成 %.1f：掉落數接近機率 × 擊殺數" % bonus)
	var full: GearDrops = GearDrops.new(
		config, _generator, "swordsman", ASHEN_TIERS, 1.0, Rng.new(SEED)
	)
	assert_eq(_kill_many(full, "elite", 50), 50, "乘上加成超過 1 時每隻都掉")


func test_default_rates_over_simulated_runs() -> void:
	var total: int = 0
	for run: int in SIMULATED_RUNS:
		var drop_list: GearDrops = _drops(0.0, false, "swordsman", SEED * 1000 + run)
		total += (
			_kill_many(drop_list, "normal", RUN_NORMAL_KILLS)
			+ _kill_many(drop_list, "elite", RUN_ELITE_KILLS)
			+ _kill_many(drop_list, "miniboss", RUN_MINIBOSS_KILLS)
			+ _kill_many(drop_list, "boss", 1)
		)
	var average: float = float(total) / SIMULATED_RUNS
	gut.p("現行掉落機率、整局 %d 次模擬：平均 %.2f 件（含災主）" % [SIMULATED_RUNS, average])
	assert_gte(average, 1.0, "災主必掉，平均至少 1 件")


# ---- 內容 ----


func test_items_are_wearable_and_within_map_tiers() -> void:
	var catalog: GearCatalog = _generator.catalog
	for class_id: String in ["swordsman", "mage"]:
		var drop_list: GearDrops = _drops(0.5, true, class_id)
		var slots: Dictionary = {}
		for k: int in 400:
			var item: Dictionary = drop_list.roll_item(0, false)
			var base_id: String = GearItem.base_id(item)
			assert_true(catalog.is_wearable(base_id, class_id), "%s 能穿 %s" % [class_id, base_id])
			assert_between(GearItem.tier(item), ASHEN_TIERS.x, ASHEN_TIERS.y, "階級在地圖範圍")
			assert_eq(int(item[GearItem.KEY_UID]), 0, "生成時不發 uid")
			slots[catalog.slot_of(base_id)] = true
		assert_eq(slots.size(), GearSlots.SLOT_TYPES.size(), "%s：每個能穿的部位都會出現" % class_id)


func test_calamity_and_miniboss_quality_floor_and_top_tier() -> void:
	var drop_list: GearDrops = _drops(0.0, true, "mage")
	var min_quality: Dictionary = _config()["gear_min_quality"]
	for k: int in 200:
		var calamity: Dictionary = drop_list.roll_item(int(min_quality["boss"]), true)
		assert_eq(GearItem.tier(calamity), ASHEN_TIERS.y, "災主一律最高階")
		assert_gte(GearItem.quality(calamity), int(min_quality["boss"]), "災主的最低品質")
		var miniboss: Dictionary = drop_list.roll_item(int(min_quality["miniboss"]), false)
		assert_gte(GearItem.quality(miniboss), int(min_quality["miniboss"]), "頭目的最低品質")


func test_loot_bonus_raises_quality() -> void:
	var low: GearDrops = _drops(0.0)
	var high: GearDrops = _drops(1.0)
	var low_common: int = 0
	var high_common: int = 0
	for k: int in 1000:
		low_common += 1 if low.roll_quality() == GearItem.QUALITY_COMMON else 0
		high_common += 1 if high.roll_quality() == GearItem.QUALITY_COMMON else 0
	var expected_low: float = _common_share(0.0)
	var expected_high: float = _common_share(1.0)
	assert_lt(expected_high, expected_low, "加成提高時普通的權重下降")
	assert_almost_eq(low_common / 1000.0, expected_low, 0.05, "加成 0：普通（%d／1000）" % low_common)
	assert_almost_eq(
		high_common / 1000.0, expected_high, 0.05, "加成 100%%：普通（%d／1000）" % high_common
	)


## 發現率 discovery 時普通的比例（QualityModel，依資料的發現率模型）。
func _common_share(discovery: float) -> float:
	var weights: PackedFloat32Array = QualityModel.weights(_config(), discovery)
	var total: float = 0.0
	for weight: float in weights:
		total += weight
	return weights[0] / total


func test_same_seed_same_drops() -> void:
	var a: GearDrops = _drops(0.4, true)
	var b: GearDrops = _drops(0.4, true)
	for k: int in 6:
		assert_eq(
			a.roll_kill("elite", "mob_mud_crawler"),
			b.roll_kill("elite", "mob_mud_crawler"),
			"第 %d 隻" % k
		)


func test_card_id_maps_back_to_monster() -> void:
	assert_eq(GearDrops.card_id("mob_cinder_hound"), "card_mob_cinder_hound")
	assert_eq(GearDrops.card_monster("card_mob_cinder_hound"), "mob_cinder_hound")
	assert_eq(GearDrops.card_monster("mob_cinder_hound"), "", "不是卡片 ID")
	var drop_list: Array[Dictionary] = _drops(0.0, true).roll_kill("normal", "mob_raven")
	assert_eq(drop_list.size(), 2, "強制時一件裝備、一張卡")
	assert_eq(drop_list[1][GearDrops.KEY_CARD], "card_mob_raven")


# ---- 地上的掉落物 ----


func test_field_pickup_magnet_and_collect_all() -> void:
	var field: GearDropField = GearDropField.new(_config())
	var rng: Rng = Rng.new(SEED)
	var near: Dictionary = {GearDrops.KEY_KIND: GearDrops.KIND_CARD, GearDrops.KEY_CARD: "card_a"}
	var far: Dictionary = {GearDrops.KEY_KIND: GearDrops.KIND_CARD, GearDrops.KEY_CARD: "card_b"}
	field.drop(Vector2(1.0, 0.0), near, null, rng)
	field.drop(Vector2(30.0, 0.0), far, null, rng)
	for k: int in 40:
		field.step(STEP, Vector2.ZERO)
	assert_eq(field.collected, [near] as Array[Dictionary], "附近的飛過來撿起，遠的留在地上")
	assert_eq(field.count(), 1)
	field.attract_all()
	var picked_step: bool = false
	for k: int in 200:
		field.step(STEP, Vector2.ZERO)
		picked_step = picked_step or not field.step_collected.is_empty()
	assert_eq(field.count(), 0, "磁鐵把遠的也吸過來")
	assert_true(picked_step, "撿起的那一步有 step_collected（HUD 提示用）")
	field.drop(Vector2(50.0, 50.0), near, null, rng)
	field.collect_all()
	assert_eq(field.collected.size(), 3, "通關時地上剩下的全部撿起")


func test_field_overflow_goes_straight_to_collected() -> void:
	var config: Dictionary = _config()
	config["field_capacity"] = 2
	var field: GearDropField = GearDropField.new(config)
	for k: int in 3:
		field.drop(
			Vector2(40.0 + k, 0.0), {GearDrops.KEY_KIND: GearDrops.KIND_CARD}, null, Rng.new()
		)
	assert_eq(field.count(), 2)
	assert_eq(field.collected.size(), 1, "地上滿了直接收進收穫（不會遺失）")
	assert_eq(field.overflowed, 1)


# ---- 寫進帳號檔（S1.1-03、S1.1-05） ----


func test_deposit_assigns_uids_and_counts_cards() -> void:
	var account: Dictionary = SaveSchema.new_account({})
	account["next_gear_uid"] = 7
	account["cards"] = {"card_mob_cinder_hound": 2}
	var drop_list: GearDrops = _drops(0.0, true)
	var haul: Array[Dictionary] = []
	haul.append_array(drop_list.roll_kill("normal", "mob_cinder_hound"))
	haul.append_array(drop_list.roll_kill("elite", "mob_cinder_hound"))
	haul.append_array(drop_list.roll_kill("normal", "mob_mud_crawler"))
	var result: Dictionary = GearDrops.deposit(account, haul)
	var stored: Array[Dictionary] = result[GearDrops.KEY_GEAR_LIST]
	assert_eq(stored.size(), 3)
	assert_eq(
		[int(stored[0]["uid"]), int(stored[1]["uid"]), int(stored[2]["uid"])], [7, 8, 9], "依序發號"
	)
	assert_eq(int(account["next_gear_uid"]), 10)
	assert_eq((account["gear_storage"] as Array).size(), 3, "加進倉庫")
	assert_eq(account["cards"], {"card_mob_cinder_hound": 4, "card_mob_mud_crawler": 1}, "卡片累加張數")
	assert_eq(
		result[GearDrops.KEY_CARD_COUNTS], {"card_mob_cinder_hound": 2, "card_mob_mud_crawler": 1}
	)
	assert_eq(int(haul[0][GearDrops.KEY_ITEM]["uid"]), 0, "不改到掉落物本身")
	_check_deposit_adds_ores()


## 礦石掉落（火盆菁英）：加到帳號的 ores，回傳這次的個數；不影響裝備與卡片。
func _check_deposit_adds_ores() -> void:
	var account: Dictionary = SaveSchema.new_account({})
	account["ores"] = {"ore_star_iron": 1}
	var haul: Array[Dictionary] = [
		GearDrops.ore_drop("ore_star_iron"),
		GearDrops.ore_drop("ore_star_iron"),
		GearDrops.ore_drop("ore_bog_iron"),
	]
	var result: Dictionary = GearDrops.deposit(account, haul)
	assert_eq(account["ores"], {"ore_star_iron": 3, "ore_bog_iron": 1}, "累加個數")
	assert_eq(result[GearDrops.KEY_ORE_COUNTS], {"ore_star_iron": 2, "ore_bog_iron": 1}, "這次的個數")
	assert_eq((result[GearDrops.KEY_GEAR_LIST] as Array).size(), 0, "沒有裝備")
	assert_eq(result[GearDrops.KEY_CARD_COUNTS], {}, "沒有卡片")


func test_deposit_round_trips_through_save() -> void:
	SaveStore.remove_tree(SAVE_ROOT)
	var repo: SaveRepository = SaveRepository.new(SAVE_ROOT, GameData.get_balance_section("save"))
	repo.load_account()
	GearDrops.deposit(repo.account, _drops(1.0, true).roll_kill("boss", "boss_esk"))
	assert_true(repo.save_account())
	var again: SaveRepository = SaveRepository.new(SAVE_ROOT, GameData.get_balance_section("save"))
	var account: Dictionary = again.load_account()
	var storage: Array = account["gear_storage"]
	assert_eq(storage.size(), 1)
	var item: Dictionary = storage[0]
	assert_eq(GearItem.tier(item), ASHEN_TIERS.y)
	assert_gte(GearItem.quality(item), GearItem.QUALITY_RARE)
	assert_eq(int(item["uid"]), 1)
	assert_true(bool(item[GearItem.KEY_NEW]), "新取得標記")
	assert_eq(account["cards"], {"card_boss_esk": 1}, "卡片張數讀回來是整數")


# ---- 在 Battle 裡 ----


func _battle(gear: bool) -> Battle:
	var map: ArenaMap = ArenaMap.from_layout(GameData.get_map("map_test_arena").get("layout", {}))
	var battle: Battle = Battle.new(
		map,
		GameData.get_class_data("swordsman"),
		GameData.map_monsters("map_test_arena"),
		GameData.balance,
		Rng.new(SEED),
		GameData.skills
	)
	battle.affix_table = GameData.affixes
	battle.set_item_table(GameData.run_items)
	battle.spawner.enabled = false
	battle.loot_enabled = true
	battle.player_damage_enabled = false
	if gear:
		battle.gear_drops = GearDrops.new(
			_config(true), _generator, battle.class_id, ASHEN_TIERS, 0.0, battle.gear_rng
		)
	return battle


func _kill_beside(battle: Battle, type_index: int) -> void:
	var index: int = battle.enemies.spawn(type_index, battle.motor.position + Vector2(1.6, 0.0))
	battle.enemies.hp[index] = 1.0
	var kills: int = battle.run.kills
	for k: int in 200:
		battle.step(STEP, ViewFrame.from_rect(VIEW))
		if battle.run.kills > kills:
			break
	for k: int in 20:
		battle.step(STEP, ViewFrame.from_rect(VIEW))


func test_battle_elite_kill_drops_gear_and_base_monster_card() -> void:
	var battle: Battle = _battle(true)
	var grunt: int = battle.enemies.type_ids.find("mob_test_grunt")
	_kill_beside(battle, battle.enemies.type_elite[grunt])
	var collected: Array[Dictionary] = battle.drop_field.collected
	assert_eq(collected.size(), 2, "強制時一件裝備 + 一張卡，就在腳邊所以撿起來了")
	var cards: Array[String] = []
	for drop: Dictionary in collected:
		if drop[GearDrops.KEY_KIND] == GearDrops.KIND_CARD:
			cards.append(str(drop[GearDrops.KEY_CARD]))
	assert_eq(cards, ["card_mob_test_grunt"] as Array[String], "菁英掉原本那種一般怪的卡")


func test_gear_drops_do_not_disturb_other_rng_or_run_without_table() -> void:
	var with_gear: Battle = _battle(true)
	var without: Battle = _battle(false)
	var grunt: int = with_gear.enemies.type_ids.find("mob_test_grunt")
	for battle: Battle in [with_gear, without]:
		for k: int in 3:
			_kill_beside(battle, grunt)
	assert_eq(with_gear.loot_rng.state, without.loot_rng.state, "碎銀、寶箱的亂數不受影響")
	assert_eq(with_gear.combat_rng.state, without.combat_rng.state, "戰鬥亂數不受影響")
	assert_eq(with_gear.drop_field.collected.size(), 6, "有掉落表：每隻一件 + 一張")
	assert_eq(without.drop_field.collected.size(), 0, "沒有掉落表（headless 預設）不掉")
	var disabled: Battle = _battle(true)
	disabled.loot_enabled = false
	_kill_beside(disabled, grunt)
	assert_eq(disabled.drop_field.collected.size(), 0, "戰利品關閉時不掉")


func test_calamity_killed_in_combat_drops_one_extra_top_tier_item() -> void:
	var map_data: Dictionary = GameData.get_map("map_ashen_marches")
	var battle: Battle = Battle.new(
		ArenaMap.from_layout(map_data.get("layout", {})),
		GameData.get_class_data("swordsman"),
		GameData.map_monsters("map_ashen_marches"),
		GameData.balance,
		Rng.new(SEED),
		GameData.skills
	)
	battle.director = SpawnDirector.new(battle, map_data, GameData.balance, null)
	battle.director.spawning_enabled = false
	battle.loot_enabled = true
	battle.player_damage_enabled = false
	battle.gear_drops = GearDrops.new(
		_config(), _generator, battle.class_id, ASHEN_TIERS, 0.0, battle.gear_rng
	)
	var offset: Vector2 = Vector2(
		float(battle.roster[battle.enemies.type_index_of("boss_esk")]["radius"]) + 0.8, 0.0
	)
	var boss: BossController = battle.director.place_boss(
		battle, "boss_esk", battle.motor.position + offset
	)
	assert_not_null(boss, "放下災主")
	battle.enemies.hp[boss.index_in(battle.enemies)] = 1.0
	for k: int in 400:
		battle.step(STEP, ViewFrame.from_rect(VIEW))
		if battle.run.cleared:
			break
	assert_true(battle.run.cleared, "普攻打死災主 = 通關")
	assert_eq(battle.gear_drops.calamity_dropped, 1, "災主的那一件（機率 100%）")
	assert_eq(battle.gear_drops.regular_dropped, 0, "災主另外計數")
	battle.drop_field.collect_all()
	var gear: Array[Dictionary] = []
	for drop: Dictionary in battle.drop_field.collected:
		if drop[GearDrops.KEY_KIND] == GearDrops.KIND_GEAR:
			gear.append(drop[GearDrops.KEY_ITEM])
	assert_eq(gear.size(), 1, "通關時自動撿起災主的掉落")
	assert_eq(GearItem.tier(gear[0]), ASHEN_TIERS.y, "最高階")
	assert_gte(GearItem.quality(gear[0]), GearItem.QUALITY_RARE, "最低稀有")


func test_arena_builds_drop_table_only_for_expedition_maps() -> void:
	assert_null(Arena.make_gear_drops("map_test_arena", "swordsman", 0.0, Rng.new()), "測試地圖不掉")
	var drop_list: GearDrops = Arena.make_gear_drops("map_ashen_marches", "mage", 0.6, Rng.new())
	assert_not_null(drop_list)
	assert_almost_eq(drop_list.loot_bonus, 0.6, 1e-6, "三項全滿的戰利品加成")
	var item: Dictionary = drop_list.roll_item(0, true)
	assert_eq(GearItem.tier(item), 1, "灰燼邊疆只掉 Tier 1（M-24）")
	var deeps: GearDrops = Arena.make_gear_drops("map_nidavellir_deeps", "mage", 0.0, Rng.new())
	assert_eq(GearItem.tier(deeps.roll_item(0, false)), 2, "礦坑只掉 Tier 2")


func test_summary_rows_sort_gear_and_merge_cards() -> void:
	var drop_list: GearDrops = _drops(0.0, true)
	var common: Dictionary = {
		GearDrops.KEY_KIND: GearDrops.KIND_GEAR, GearDrops.KEY_ITEM: drop_list.roll_item(0, false)
	}
	common[GearDrops.KEY_ITEM][GearItem.KEY_QUALITY] = GearItem.QUALITY_COMMON
	var legendary: Dictionary = {
		GearDrops.KEY_KIND: GearDrops.KIND_GEAR,
		GearDrops.KEY_ITEM: drop_list.roll_item(GearItem.QUALITY_LEGENDARY, false),
	}
	var card: Dictionary = {
		GearDrops.KEY_KIND: GearDrops.KIND_CARD, GearDrops.KEY_CARD: "card_mob_cinder_hound"
	}
	var haul: Array[Dictionary] = [card, common, card, legendary]
	var rows: Array[Dictionary] = LootText.summary_rows(haul)
	assert_eq(rows.size(), 3, "兩件裝備 + 一列卡片")
	assert_eq(rows[0]["color"], LootText.quality_color(GearItem.QUALITY_LEGENDARY), "傳說排最前")
	assert_eq(rows[1]["color"], LootText.quality_color(GearItem.QUALITY_COMMON))
	assert_eq(rows[2]["text"], "焦骨獵犬卡片 ×2", "卡片合併張數")
