extends "res://tests/fixtures/baseline_test.gd"
## 寵物（S1.10-07、SX-12、docs/design/09-pets.md、03-formulas.md 第 22 節）：資料、親密度階段與花費、
## 配件與進化的條件、存檔、寵物蛋的掉落、遠征中的效果、結算的孵化與親密度。

const ROOT: String = "user://test_saves/pets"
const ASHEN: String = "map_ashen_marches"
const OPEN_MAP: Dictionary = {
	"bounds": {"min": [-40.0, -40.0], "max": [40.0, 40.0]},
	"cell_size": 1.0,
	"spawn": [0.0, 0.0],
	"obstacles": [],
}

var _keeper: PetKeeper


func before_all() -> void:
	super()
	_keeper = PetKeeper.from_game_data()


func after_all() -> void:
	super()
	SaveStore.remove_tree(ROOT)
	SaveManager.open(SaveManager.default_root())
	Session.clear_character()


func _pet(id: String, intimacy: int, accessory: bool = false, evolved: bool = false) -> Dictionary:
	return {
		"id": id,
		"intimacy": intimacy,
		"accessory": accessory,
		"equipped": accessory,
		"evolved": evolved,
	}


# ---- 資料 ----


func test_data() -> void:
	use_live_data()
	var keeper: PetKeeper = PetKeeper.from_game_data()
	assert_eq(Array(keeper.ids()), ["pet_raven", "pet_wolf", "pet_goat", "pet_squirrel"])
	assert_eq(Array(keeper.thresholds), [0, 200, 500, 900])
	var maps: PackedStringArray = PetText.expedition_maps()
	assert_eq(Array(maps), ["map_ashen_marches", "map_nidavellir_deeps"], "正式地圖：灰燼原野、廢棄礦坑")
	var monsters_of: Dictionary[String, PackedStringArray] = {}
	for map_id: String in maps:
		var ids: PackedStringArray = []
		for monster: Dictionary in GameData.map_monsters(map_id):
			ids.append(str(monster.get("id", "")))
		monsters_of[map_id] = ids
	for id: String in keeper.ids():
		for key: String in [
			keeper.name_key(id), keeper.name_key(id, true), keeper.accessory_key(id)
		]:
			assert_ne(tr(key), key, "%s 有翻譯 %s" % [id, key])
		var sources: Dictionary = keeper.egg_sources(id)
		assert_eq(sources.size(), 1, "%s 一個蛋的來源（WP6D.3）" % id)
		for monster_id: String in sources:
			assert_false(monster_id.begins_with("mob_"), "%s 的來源 %s 不是一般怪" % [id, monster_id])
			assert_almost_eq(float(sources[monster_id]), 0.1, 1e-9, "%s 的機率 10%%" % id)
			var found: bool = false
			for map_id: String in maps:
				found = found or monsters_of[map_id].has(monster_id)
			assert_true(found, "%s 的蛋來源 %s 在某張地圖裡" % [id, monster_id])
		var known: Array[StringName] = [
			StatIds.PICKUP_RADIUS,
			StatIds.HP_PCT,
			StatIds.SILVER_GAIN,
			StatIds.DISCOVERY,
			StatIds.CRIT_BONUS,
			StatIds.CRIT_DAMAGE_BONUS,
			StatIds.VIT,
		]
		for key: String in ["effect", "accessory_effect"]:
			var part: Dictionary = keeper.definition(id).get(key, {})
			if str(part.get("kind", "")) == PetKeeper.EFFECT_STAT:
				assert_has(known, StringName(str(part["stat"])), "%s 的 %s 有人讀" % [id, key])
		var effect: Dictionary = keeper.definition(id).get("effect", {})
		assert_eq((effect.get("values", []) as Array).size(), PetKeeper.STAGE_COUNT, "%s 四個階段" % id)


## 蛋的來源：帳號沒打倒過來源怪時寫「？？？」與說明、不洩漏名稱與地圖；有 slain: 紀錄後寫名稱與地圖。
## 只讀帳號檔，不建立 records。
func test_source_text_hidden_until_slain() -> void:
	use_live_data()
	var keeper: PetKeeper = PetKeeper.from_game_data()
	var account: Dictionary = {}
	var hidden: String = PetText.source_text(keeper, "pet_goat", account)
	assert_string_contains(hidden, tr("UI_PET_EGG_SOURCE_UNKNOWN"))
	assert_string_contains(hidden, tr("UI_PET_EGG_SOURCE_HINT"))
	assert_false(hidden.contains(tr("MONSTER_MINI_FALLEN_SMITH_NAME")), "沒打倒過：不寫名稱")
	assert_false(hidden.contains(tr("MAP_MAP_NIDAVELLIR_DEEPS_NAME")), "沒打倒過：不寫地圖")
	assert_false(account.has(Achievements.KEY_RECORDS), "不建立 records")
	Achievements.add_record(account, Achievements.SLAIN_PREFIX + "mini_raven_witch", 1)
	assert_false(PetKeeper.source_known(account, "mini_fallen_smith"), "打倒別隻不算")
	Achievements.add_record(account, Achievements.SLAIN_PREFIX + "mini_fallen_smith", 1)
	var shown: String = PetText.source_text(keeper, "pet_goat", account)
	assert_string_contains(shown, tr("MONSTER_MINI_FALLEN_SMITH_NAME"))
	assert_string_contains(shown, tr("MAP_MAP_NIDAVELLIR_DEEPS_NAME"))
	assert_false(shown.contains(tr("UI_PET_EGG_SOURCE_UNKNOWN")), "打倒過：不再是問號")
	gut.p(hidden)
	gut.p(shown)


## 多個來源時依地圖分組（遠征清單的順序）。
func test_source_text_groups_by_map() -> void:
	use_live_data()
	var keeper: PetKeeper = PetKeeper.new(
		{
			"pets":
			[
				{
					"id": "pet_goat",
					"egg_sources": {"mini_fallen_smith": 0.1, "mini_pyre_ravager": 0.1}
				}
			]
		}
	)
	var account: Dictionary = {}
	for monster_id: String in ["mini_fallen_smith", "mini_pyre_ravager"]:
		Achievements.add_record(account, Achievements.SLAIN_PREFIX + monster_id, 1)
	var text: String = PetText.source_text(keeper, "pet_goat", account)
	assert_string_contains(text, tr("MONSTER_MINI_PYRE_RAVAGER_NAME"))
	assert_lt(
		text.find(tr("MAP_MAP_ASHEN_MARCHES_NAME")),
		text.find(tr("MAP_MAP_NIDAVELLIR_DEEPS_NAME")),
		"灰燼原野在前"
	)


func test_formula_vectors() -> void:
	var thresholds: PackedInt32Array = [0, 200, 500, 900]
	for pair: Array in [
		[0, 0], [199, 0], [200, 1], [499, 1], [500, 2], [899, 2], [900, 3], [1000, 3]
	]:
		assert_eq(Formulas.pet_stage(pair[0], thresholds), pair[1], "親密度 %d" % pair[0])
	assert_eq(Formulas.pet_intimacy_after(950, 100, 1000), 1000, "上限")
	assert_eq(Formulas.pet_intimacy_after(100, -50, 1000), 100, "只升不降")
	assert_eq(Formulas.pet_intimacy_after(0, 25, 1000), 25)
	var values: PackedFloat32Array = [0.3, 0.4, 0.5, 0.6]
	assert_almost_eq(Formulas.pet_effect_value(values, 1, false, 1.5), 0.4, 1e-6)
	assert_almost_eq(Formulas.pet_effect_value(values, 3, true, 1.5), 0.9, 1e-6, "進化 × 1.5")
	assert_almost_eq(Formulas.pet_effect_value(values, 9, false, 1.5), 0.6, 1e-6, "超出用最後一個")
	assert_eq(Formulas.pet_effect_value(PackedFloat32Array(), 0, false, 1.5), 0.0)


# ---- 規則 ----


func test_hatch_and_normalize() -> void:
	var account: Dictionary = {"pets": [{"id": "pet_wolf", "intimacy": 250.0, "accessory": 0}]}
	var wolf: Dictionary = PetKeeper.entry(account, "pet_wolf")
	assert_typeof(wolf["intimacy"], TYPE_INT, "JSON 的浮點數轉回整數")
	assert_eq(wolf["intimacy"], 250)
	assert_false(wolf["equipped"])
	assert_eq(_keeper.stage_of(wolf), 1, "熟悉")
	assert_true(_keeper.hatch(account, "pet_raven"))
	assert_false(_keeper.hatch(account, "pet_raven"), "已經有")
	assert_false(_keeper.hatch(account, "pet_unknown"), "不認識")
	assert_eq(Array(PetKeeper.owned_ids(account)), ["pet_wolf", "pet_raven"])
	var drop_list: Array[Dictionary] = [
		PetEggs.drop_data("pet_goat"), {"kind": "card", "card": "card_mob_boar"}
	]
	assert_eq(Array(_keeper.hatch_drops(account, drop_list)), ["pet_goat"])
	var character: Dictionary = {}
	assert_eq(PetKeeper.active_of(character, account), "")
	PetKeeper.set_active(character, "pet_squirrel")
	assert_eq(PetKeeper.active_of(character, account), "", "沒有的寵物不算出戰")
	PetKeeper.set_active(character, "pet_goat")
	assert_eq(PetKeeper.active_of(character, account), "pet_goat")


func test_feed() -> void:
	var account: Dictionary = {"marks": 10, "pets": [_pet("pet_wolf", 850)]}
	assert_eq(_keeper.feed(account, "pet_raven"), PetKeeper.DENY_NOT_OWNED)
	assert_eq(_keeper.feed(account, "pet_wolf"), PetKeeper.OK)
	assert_eq(int(account["marks"]), 6, "餵食 4 枚")
	assert_eq(PetKeeper.entry(account, "pet_wolf")["intimacy"], 950)
	assert_eq(_keeper.stage_of(PetKeeper.entry(account, "pet_wolf")), 3, "摯愛")
	assert_eq(_keeper.feed(account, "pet_wolf"), PetKeeper.OK)
	assert_eq(PetKeeper.entry(account, "pet_wolf")["intimacy"], 1000, "夾在上限")
	assert_eq(_keeper.feed(account, "pet_wolf"), PetKeeper.DENY_MAX)
	account["pets"] = [_pet("pet_wolf", 0)]
	account["marks"] = 3
	assert_eq(_keeper.feed(account, "pet_wolf"), PetKeeper.DENY_MARKS)
	assert_eq(int(account["marks"]), 3, "失敗不扣")


func test_accessory() -> void:
	var account: Dictionary = {"marks": 100, "pets": [_pet("pet_goat", 499)]}
	assert_eq(_keeper.buy_accessory(account, "pet_goat"), PetKeeper.DENY_STAGE, "熟悉還不能買")
	assert_eq(PetKeeper.set_equipped(account, "pet_goat", true), PetKeeper.DENY_NO_ACCESSORY)
	PetKeeper.entry(account, "pet_goat")["intimacy"] = 500
	assert_eq(_keeper.buy_accessory(account, "pet_goat"), PetKeeper.OK, "親密可以買")
	assert_eq(int(account["marks"]), 80, "配件 20 枚")
	var goat: Dictionary = PetKeeper.entry(account, "pet_goat")
	assert_true(PetKeeper.accessory_active(goat), "買了直接穿上")
	assert_eq(_keeper.buy_accessory(account, "pet_goat"), PetKeeper.DENY_HAS_ACCESSORY)
	assert_eq(PetKeeper.set_equipped(account, "pet_goat", false), PetKeeper.OK)
	assert_false(PetKeeper.accessory_active(goat), "卸下")
	account["marks"] = 19
	account["pets"].append(_pet("pet_raven", 600))
	assert_eq(_keeper.buy_accessory(account, "pet_raven"), PetKeeper.DENY_MARKS)


func test_evolve() -> void:
	var account: Dictionary = {"marks": 200, "pets": [_pet("pet_wolf", 899, true)]}
	assert_eq(_keeper.evolve(account, "pet_wolf"), PetKeeper.DENY_STAGE, "親密還不能進化")
	var wolf: Dictionary = PetKeeper.entry(account, "pet_wolf")
	wolf["intimacy"] = 900
	PetKeeper.set_equipped(account, "pet_wolf", false)
	assert_eq(_keeper.evolve(account, "pet_wolf"), PetKeeper.DENY_NO_ACCESSORY, "要穿著配件")
	PetKeeper.set_equipped(account, "pet_wolf", true)
	account["marks"] = 59
	assert_eq(_keeper.evolve(account, "pet_wolf"), PetKeeper.DENY_MARKS)
	account["marks"] = 60
	assert_eq(_keeper.evolve(account, "pet_wolf"), PetKeeper.OK)
	assert_eq(int(account["marks"]), 0, "進化 60 枚")
	assert_true(wolf["evolved"])
	assert_eq(_keeper.evolve(account, "pet_wolf"), PetKeeper.DENY_EVOLVED, "不能再進化")
	assert_eq(_keeper.name_key("pet_wolf", true), "PET_FROST_FANG_NAME")
	assert_almost_eq(_keeper.effect_value(wolf), 0.075, 1e-6, "摯愛爆擊率 5% × 1.5")


func test_grant_expedition() -> void:
	var account: Dictionary = {"pets": [_pet("pet_raven", 980)]}
	assert_eq(_keeper.grant_expedition(account, "pet_raven", false), 20, "夾在上限，只加 20")
	account["pets"] = [_pet("pet_raven", 0)]
	assert_eq(_keeper.grant_expedition(account, "pet_raven", false), 25, "陣亡、放棄 +25")
	assert_eq(_keeper.grant_expedition(account, "pet_raven", true), 50, "通關 +50")
	assert_eq(_keeper.grant_expedition(account, "pet_wolf", true), 0, "沒有這隻")


func test_save_fields() -> void:
	var account: Dictionary = SaveSchema.normalize_account({"version": 1}, {})
	assert_eq(account["pets"], [])
	var character: Dictionary = SaveSchema.normalize_character({"version": 1, "id": "c"})
	assert_eq(character["pet"], "", "舊角色補上 pet")
	SaveStore.remove_tree(ROOT)
	var repo: SaveRepository = SaveManager.open(ROOT)
	var loaded: Dictionary = SaveManager.account()
	_keeper.hatch(loaded, "pet_squirrel")
	PetKeeper.entry(loaded, "pet_squirrel")["intimacy"] = 640
	SaveManager.save_account()
	var again: Dictionary = (
		SaveRepository.new(ROOT, GameData.get_balance_section("save")).load_account()
	)
	var squirrel: Dictionary = PetKeeper.entry(again, "pet_squirrel")
	assert_eq(squirrel["intimacy"], 640, "存檔來回")
	assert_eq(_keeper.stage_of(squirrel), 2)
	assert_not_null(repo)


# ---- 寵物蛋 ----


func test_eggs() -> void:
	var keeper: PetKeeper = (
		PetKeeper
		. new(
			{
				"rules": {},
				"pets":
				[
					{"id": "pet_a", "egg_sources": {"mob_x": 1.0}},
					{"id": "pet_b", "egg_sources": {"mob_x": 1.0, "mini_y": 0.0}},
					{"id": "pet_c", "egg_sources": {"mob_z": 1.0}},
				],
			}
		)
	)
	var eggs: PetEggs = PetEggs.new(keeper, PackedStringArray(["pet_c"]), Rng.new(1))
	assert_eq(eggs.roll("mob_q"), "", "不是來源")
	assert_eq(eggs.roll("mob_z"), "", "已經有的不掉")
	assert_eq(eggs.roll("mob_x"), "pet_a")
	assert_eq(eggs.roll("mob_x"), "pet_b", "同一局同一種只掉一顆，換下一種")
	assert_eq(eggs.roll("mob_x"), "")
	assert_eq(eggs.roll("mini_y"), "", "機率 0")
	var all_owned: PetEggs = PetEggs.new(
		keeper, PackedStringArray(["pet_a", "pet_b", "pet_c"]), Rng.new(1)
	)
	assert_false(all_owned.has_sources())


## 戰鬥：擊殺頭目來源時掉寵物蛋到地上；撿起後在 collected。沒有 pet_eggs（沒有角色）時不掉。
func test_battle_egg_drop() -> void:
	var battle: Battle = _battle("swordsman")
	battle.loot_enabled = true
	_kill(battle, "mini_boar_king")
	assert_eq(battle.drop_field.count(), 0, "沒有角色：不掉蛋")
	battle.pet_eggs = PetEggs.new(
		PetKeeper.new({"pets": [{"id": "pet_goat", "egg_sources": {"mini_boar_king": 1.0}}]}),
		PackedStringArray(),
		Rng.new(3)
	)
	_kill(battle, "mini_boar_king")
	var eggs: int = 0
	for drop: Dictionary in battle.drop_field.drop_list:
		if LootText.is_egg(drop):
			eggs += 1
			assert_eq(drop[PetKeeper.KEY_PET], "pet_goat")
	assert_eq(eggs, 1, "掉一顆蛋")
	battle.drop_field.collect_all()
	assert_eq(LootText.name_of(battle.drop_field.collected[0]).is_empty(), false)


# ---- 遠征中的效果 ----


func test_stat_effects() -> void:
	var battle: Battle = _battle("swordsman")
	var before_hp: float = battle.run.max_hp
	var account: Dictionary = {"pets": [_pet("pet_goat", 950), _pet("pet_squirrel", 500, true)]}
	var character: Dictionary = {"pet": "pet_goat"}
	Arena.apply_pet(battle, character, account)
	assert_not_null(battle.pet_eggs, "有角色：會掉蛋")
	assert_almost_eq(battle.stats.bonus(StatIds.HP_PCT), 0.06, 1e-6, "小山羊摯愛 +6%")
	assert_gt(battle.run.max_hp, before_hp, "最大 HP 變高")
	assert_eq(battle.run.hp, battle.run.max_hp, "HP 補滿")
	var squirrel_battle: Battle = _battle("mage")
	Arena.apply_pet(squirrel_battle, {"pet": "pet_squirrel"}, account)
	assert_almost_eq(squirrel_battle.stats.bonus(StatIds.SILVER_GAIN), 0.11, 1e-6, "親密 +11%")
	assert_almost_eq(squirrel_battle.stats.bonus(StatIds.DISCOVERY), 0.05, 1e-6, "橡實背包 +5%")
	var raven_battle: Battle = _battle("mage")
	Arena.apply_pet(raven_battle, {"pet": "pet_raven"}, {"pets": [_pet("pet_raven", 0)]})
	assert_almost_eq(raven_battle.pickups.radius_scale, 1.1, 1e-6, "幼渡鴉拾取範圍 +10%")
	assert_almost_eq(raven_battle.silver_pickups.radius_scale, 1.1, 1e-6)
	var none: Battle = _battle("mage")
	Arena.apply_pet(none, {}, account)
	assert_null(none.pet, "沒選出戰：沒有寵物")
	assert_eq(none.pickups.radius_scale, 1.0)


## 幼狼（輔助）：爆擊率 2／3／4／5%（進化 × 1.5）；獸骨項圈爆擊傷害 +5%（進化 +10%）。
## 寵物本身不造成傷害：身邊有敵人也沒有命中。
func test_wolf_crit() -> void:
	var none: Battle = _battle("swordsman")
	var young: Battle = _battle("swordsman")
	Arena.apply_pet(young, {"pet": "pet_wolf"}, {"pets": [_pet("pet_wolf", 0)]})
	assert_almost_eq(young.stats.bonus(StatIds.CRIT_BONUS), 0.02, 1e-6, "生疏 +2%")
	assert_eq(young.stats.bonus(StatIds.CRIT_DAMAGE_BONUS), 0.0, "沒有項圈")
	assert_gt(young.stats.crit_rate(), none.stats.crit_rate(), "爆擊率變高")
	var collar: Battle = _battle("swordsman")
	Arena.apply_pet(collar, {"pet": "pet_wolf"}, {"pets": [_pet("pet_wolf", 500, true)]})
	assert_almost_eq(collar.stats.bonus(StatIds.CRIT_BONUS), 0.04, 1e-6, "親密 +4%")
	assert_almost_eq(collar.stats.bonus(StatIds.CRIT_DAMAGE_BONUS), 0.05, 1e-6, "項圈 +5%")
	assert_gt(collar.stats.crit_damage(), none.stats.crit_damage(), "爆擊傷害變高")
	var evolved: Battle = _battle("swordsman")
	Arena.apply_pet(evolved, {"pet": "pet_wolf"}, {"pets": [_pet("pet_wolf", 950, true, true)]})
	assert_almost_eq(evolved.stats.bonus(StatIds.CRIT_BONUS), 0.075, 1e-6, "霜牙狼 5% × 1.5")
	assert_almost_eq(evolved.stats.bonus(StatIds.CRIT_DAMAGE_BONUS), 0.1, 1e-6, "進化項圈 +10%")
	var wolf: PetCompanion = evolved.pet
	var type_index: int = evolved.enemies.type_index_of("mob_troll_whelp")
	evolved.enemies.spawn(type_index, wolf.position + Vector2(1.0, 0.0))
	evolved.enemies.grid.rebuild(evolved.enemies.positions, evolved.enemies.count)
	evolved.hits.clear()
	for k: int in 100:
		wolf.step(evolved, 0.1)
	assert_eq(evolved.hits.size(), 0, "寵物不造成傷害")


## 小山羊：最大 HP +3～6%；雷紋鞍袋 VIT +3（進化 +5），最大 HP 跟著變高。寵物本身不造成傷害。
func test_goat_saddlebag() -> void:
	var bare: Battle = _battle("mage")
	Arena.apply_pet(bare, {"pet": "pet_goat"}, {"pets": [_pet("pet_goat", 500)]})
	var saddle: Battle = _battle("mage")
	Arena.apply_pet(saddle, {"pet": "pet_goat"}, {"pets": [_pet("pet_goat", 500, true)]})
	assert_almost_eq(saddle.stats.bonus(StatIds.HP_PCT), 0.05, 1e-6, "親密 +5%")
	assert_almost_eq(
		saddle.stats.bonus(StatIds.VIT) - bare.stats.bonus(StatIds.VIT), 3.0, 1e-6, "鞍袋 VIT +3"
	)
	assert_gt(saddle.run.max_hp, bare.run.max_hp, "VIT 讓最大 HP 變高")
	var evolved: Battle = _battle("mage")
	Arena.apply_pet(evolved, {"pet": "pet_goat"}, {"pets": [_pet("pet_goat", 950, true, true)]})
	assert_almost_eq(
		evolved.stats.bonus(StatIds.VIT) - bare.stats.bonus(StatIds.VIT), 5.0, 1e-6, "進化 VIT +5"
	)
	var goat: PetCompanion = saddle.pet
	var type_index: int = saddle.enemies.type_index_of("mob_troll_whelp")
	saddle.enemies.spawn(type_index, goat.position + Vector2(1.0, 0.0))
	saddle.enemies.grid.rebuild(saddle.enemies.positions, saddle.enemies.count)
	saddle.hits.clear()
	goat.step(saddle, 20.0)
	assert_eq(saddle.hits.size(), 0, "寵物不造成傷害")


func test_raven_sweep() -> void:
	var battle: Battle = _battle("mage")
	var raven: PetCompanion = PetCompanion.new(_keeper, _pet("pet_raven", 600, true), Vector2.ZERO)
	battle.pickups.drop(Vector2(30.0, 30.0), 1.0)
	raven.step(battle, 44.9)
	assert_eq(raven.sweeps, 0, "45 秒一次")
	raven.step(battle, 0.2)
	assert_eq(raven.sweeps, 1, "45 秒飛一圈")
	assert_gt(battle.pickups.speeds[0], 0.0, "全場魂晶開始飛向玩家")
	var no_accessory: PetCompanion = PetCompanion.new(_keeper, _pet("pet_raven", 600), Vector2.ZERO)
	no_accessory.step(battle, 100.0)
	assert_eq(no_accessory.sweeps, 0, "沒穿符文腳環不飛")


func test_follow() -> void:
	var battle: Battle = _battle("mage")
	var raven: PetCompanion = PetCompanion.new(_keeper, _pet("pet_raven", 0), Vector2.ZERO)
	battle.motor.position = Vector2(10.0, 0.0)
	for k: int in 60:
		raven.step(battle, 0.05)
	assert_almost_eq(
		raven.position.distance_to(battle.motor.position),
		_keeper.rule("follow_distance"),
		0.05,
		"跟在玩家身後"
	)


# ---- 結算 ----


func test_settlement() -> void:
	SaveStore.remove_tree(ROOT)
	var repo: SaveRepository = SaveManager.open(ROOT)
	var created: Dictionary = repo.create_character({"name": "馴獸測試", "class_id": "mage"})
	var account: Dictionary = SaveManager.account()
	_keeper.hatch(account, "pet_wolf")
	PetKeeper.set_active(created, "pet_wolf")
	Session.character = created
	var drop_list: Array[Dictionary] = [PetEggs.drop_data("pet_raven")]
	var summary: Dictionary = Session.settle_expedition(100.0, true, ASHEN, drop_list, 10)
	assert_eq(Array(summary[Session.KEY_PETS_HATCHED]), ["pet_raven"], "孵化")
	var gain: Dictionary = summary[Session.KEY_PET_GAIN]
	assert_eq(gain[PetKeeper.KEY_ID], "pet_wolf")
	assert_eq(int(gain["gain"]), 50, "通關 +50")
	var saved: Dictionary = (
		SaveRepository.new(ROOT, GameData.get_balance_section("save")).load_account()
	)
	assert_eq(Array(PetKeeper.owned_ids(saved)), ["pet_wolf", "pet_raven"], "存進帳號檔")
	assert_eq(PetKeeper.entry(saved, "pet_raven")["intimacy"], 0, "剛孵化的不加親密度")
	assert_eq(PetKeeper.entry(saved, "pet_wolf")["intimacy"], 50)
	var panel: ResultPanel = autofree(ResultPanel.new())
	var lines: PackedStringArray = panel.level_up_lines(summary)
	var text: String = "\n".join(lines)
	assert_true(text.contains(tr("PET_RAVEN_NAME")), "結算寫孵化")
	assert_true(text.contains("+50"), "結算寫親密度")
	Session.clear_character()


func _battle(class_id: String) -> Battle:
	var battle: Battle = Battle.new(
		ArenaMap.from_layout(OPEN_MAP),
		GameData.get_class_data(class_id),
		GameData.map_monsters(ASHEN),
		GameData.balance,
		Rng.new(5),
		GameData.skills
	)
	battle.spawner.enabled = false
	return battle


func _kill(battle: Battle, monster_id: String) -> void:
	var index: int = battle.enemies.spawn(
		battle.enemies.type_index_of(monster_id), Vector2(3.0, 3.0)
	)
	battle.hits.clear()
	battle.hits.strike(battle.enemies, index, 1.0e9, "sw_basic")
	battle._resolve_hits()
