extends "res://tests/fixtures/baseline_test.gd"
## 試煉場（SX-18）：受傷統計、測試無敵永遠不結束遠征、災主被打倒不通關、不給經驗不掉落、
## 靜止木樁、單一技能與神祇、統領清單的最後一項、結算不改存檔。讀現行資料（快照沒有試煉場）。

const MAP_ID: String = "map_proving_grounds"
const ARENA_SCENE: String = "res://game/arena/arena.tscn"
const SAVE_ROOT: String = "user://test_saves/proving_grounds"
const DELTA: float = 1.0 / 60.0
const VIEW: Rect2 = Rect2(-24.0, -14.0, 48.0, 28.0)


func before_each() -> void:
	use_live_data()


func after_all() -> void:
	super()
	Session.clear_character()
	SaveStore.remove_tree(SAVE_ROOT)


func _open_battle(class_id: String = "swordsman") -> Battle:
	var map_data: Dictionary = GameData.get_map(MAP_ID)
	var battle: Battle = Battle.new(
		ArenaMap.from_layout(map_data["layout"]),
		GameData.get_class_data(class_id),
		GameData.map_monsters(MAP_ID),
		GameData.balance,
		Rng.new(5),
		GameData.skills
	)
	battle.god_table = GameData.gods
	battle.loot_enabled = true
	battle.meat_enabled = true
	ProvingGrounds.setup(battle, map_data, GameData.balance)
	return battle


func _run(battle: Battle, seconds: float) -> void:
	for k: int in roundi(seconds / DELTA):
		battle.move_player(Vector2.ZERO, DELTA)
		battle.step(DELTA, ViewFrame.from_rect(VIEW))


func test_map_is_flagged_and_has_every_monster() -> void:
	var map_data: Dictionary = GameData.get_map(MAP_ID)
	assert_true(ProvingGrounds.is_proving(map_data), "地圖檔標了試煉場")
	assert_false(ProvingGrounds.is_proving(GameData.get_map("map_ashen_marches")), "灰燼原野不是")
	assert_false(map_data.has("waves"), "沒有波次")
	var battle: Battle = _open_battle()
	for monster: Dictionary in GameData.monsters:
		var id: String = str(monster["id"])
		assert_gte(battle.enemies.type_index_of(id), 0, "怪物表有 %s" % id)
	var elites: int = 0
	for monster: Dictionary in battle.roster:
		elites += 1 if EliteRoster.is_elite(monster) else 0
	assert_gt(elites, 0, "含菁英版")


func test_setup_turns_off_rewards_and_spawning() -> void:
	var battle: Battle = _open_battle()
	assert_false(battle.draft_enabled, "不選卡")
	assert_false(battle.loot_enabled, "沒有寶箱與碎銀")
	assert_false(battle.meat_enabled, "沒有烤肉")
	assert_null(battle.gear_drops, "不掉裝備與卡片")
	assert_false(battle.xp_enabled, "不掉魂晶")
	assert_true(battle.test_invincible, "測試無敵預設開")
	assert_not_null(battle.director, "有生成導演（放頭目用）")
	assert_false(battle.director.spawning_enabled, "不自動生成")
	assert_false(battle.spawner.enabled, "不回收")
	_run(battle, 20.0)
	assert_eq(battle.enemies.count, 0, "20 秒後場上仍然沒有怪")
	assert_eq(battle.enemies.speed_scale, 1.0, "沒有緩和期的減速")


func test_damage_taken_log() -> void:
	var log: DamageTakenLog = DamageTakenLog.new(PackedStringArray(["mob_a", "mob_b"]))
	var contact_a: int = log.contact_source(0)
	var shot_b: int = log.shot_source(1)
	var slam: int = log.source_id("mob_a", "slam")
	assert_eq(log.source_id("mob_a", "slam"), slam, "同一組只登記一次")
	assert_ne(contact_a, shot_b, "不同來源不同 ID")
	assert_eq(
		log.contact_sources(PackedInt32Array([1, 0])),
		PackedInt32Array([log.contact_source(1), contact_a])
	)
	log.record(contact_a, 4.0)
	log.record(contact_a, 10.0)
	log.record(slam, 30.0)
	log.record(DamageTakenLog.NONE, 99.0)
	var rows: Array[Dictionary] = log.rows(4.0)
	assert_eq(rows.size(), 2, "只列有傷害的來源")
	assert_eq(rows[0][DamageTakenLog.KEY_ABILITY], "slam", "總傷害高的在前")
	assert_almost_eq(float(rows[1][DamageTakenLog.KEY_TOTAL]), 14.0, 1e-4, "總傷害")
	assert_almost_eq(float(rows[1][DamageTakenLog.KEY_MAX]), 10.0, 1e-4, "單次最大")
	assert_almost_eq(float(rows[1][DamageTakenLog.KEY_DPS]), 3.5, 1e-4, "每秒 = 總傷害 ÷ 時間")
	log.reset(10.0)
	assert_true(log.rows(12.0).is_empty(), "重設後清空")
	log.record(slam, 6.0)
	assert_almost_eq(float(log.rows(12.0)[0][DamageTakenLog.KEY_DPS]), 3.0, 1e-4, "每秒從重設時算起")


## 測試無敵：傷害照常結算、顯示、統計，HP 每一下後補滿；被頭目與怪群圍毆一分鐘也不會結束。
func test_test_invincible_never_ends_the_run() -> void:
	var battle: Battle = _open_battle()
	battle.basic_attack_enabled = false
	battle.combat_enabled = false
	battle._take_hits(PackedFloat32Array([1.0e6, 5.0]), PackedInt32Array([0, 0]))
	assert_false(battle.is_over(), "一下打超過最大 HP 也不死")
	assert_eq(battle.run.hp, battle.run.max_hp, "每一下後補滿")
	assert_eq(battle.step_hits_taken, 2, "照常算受擊")
	assert_gt(battle.damage_taken.total(), 1.0e5, "記的是 HP 不夠扣之前的量")
	for monster_id: String in ["boss_esk", "mini_ash_colossus", "mini_ember_priest"]:
		ProvingGrounds.spawn(battle, monster_id, 1, 4.0, false)
	ProvingGrounds.spawn(battle, "mob_draugr", 20, 3.0, false)
	ProvingGrounds.spawn(battle, "mob_ember_thrower", 6, 7.0, false)
	var lowest: float = INF
	for k: int in roundi(60.0 / DELTA):
		battle.move_player(Vector2.ZERO, DELTA)
		battle.step(DELTA, ViewFrame.from_rect(VIEW))
		lowest = minf(lowest, battle.run.hp)
	assert_false(battle.is_over(), "一分鐘後仍在進行")
	assert_gt(lowest, 0.0, "HP 從沒歸零")
	var abilities: Dictionary = {}
	for row: Dictionary in battle.damage_taken.rows(battle.run.elapsed):
		abilities[str(row[DamageTakenLog.KEY_ABILITY])] = true
	assert_true(abilities.has(DamageTakenLog.ABILITY_CONTACT), "有近身攻擊的紀錄")
	assert_gt(abilities.size(), 1, "頭目招式或射擊也有紀錄：%s" % [abilities.keys()])


## 關掉測試無敵就會死（確認不是傷害根本沒算）。
func test_without_test_invincible_player_can_die() -> void:
	var battle: Battle = _open_battle()
	battle.test_invincible = false
	battle._take_hits(PackedFloat32Array([1.0e6]), PackedInt32Array([0]))
	assert_true(battle.is_over(), "沒有測試無敵時會死")


func test_calamity_kill_does_not_clear() -> void:
	var battle: Battle = _open_battle()
	assert_eq(ProvingGrounds.spawn(battle, "boss_esk", 1, 6.0, false), 1, "災主登場")
	assert_eq(battle.director.bosses.size(), 1, "有招式控制器")
	assert_false(battle.director.bosses[0].calamity, "試煉場的災主不算通關")
	# 有階段門檻：一下打不死，每一步都打到它倒下（經過換階段演出）。
	var boss: BossController = battle.director.bosses[0]
	for k: int in roundi(5.0 / DELTA):
		var index: int = boss.index_in(battle.enemies)
		if index == EnemyManager.NONE:
			break
		battle.enemies.damage(index, 1.0e6)
		_run(battle, DELTA)
	_run(battle, 0.5)
	assert_eq(boss.index_in(battle.enemies), EnemyManager.NONE, "災主倒下")
	assert_false(battle.run.cleared, "沒有通關")
	assert_false(battle.is_over(), "還在試煉場")
	assert_true(battle.director.bosses.is_empty(), "控制器已移除")


func test_kills_give_no_xp_or_loot() -> void:
	var battle: Battle = _open_battle()
	battle.stats.block.add_modifier(Modifier.flat(StatIds.STR, 200.0, "test"))
	battle.refresh_stats()
	ProvingGrounds.spawn(battle, "mob_cinder_hound", 10, 2.0, true)
	ProvingGrounds.spawn(battle, "mob_cinder_hound_elite", 2, 2.0, true)
	_run(battle, 20.0)
	assert_gt(battle.run.kills, 0, "有打死怪")
	assert_eq(battle.pickups.count, 0, "地上沒有魂晶")
	assert_eq(battle.run.total_xp, 0.0, "沒有經驗")
	assert_eq(battle.run.level, 1, "沒有升級")
	assert_eq(battle.silver_pickups.count, 0, "沒有碎銀")
	assert_eq(battle.chests.count(), 0, "菁英不掉寶箱")
	assert_true(battle.drop_field.collected.is_empty(), "沒有裝備與卡片")


func test_anchored_dummies_do_not_move_or_attack() -> void:
	var battle: Battle = _open_battle()
	battle.combat_enabled = false
	ProvingGrounds.spawn(battle, "mob_draugr", 4, 2.0, true)
	ProvingGrounds.spawn(battle, "mini_pyre_ravager", 1, 5.0, true)
	var before: PackedVector2Array = battle.enemies.positions.slice(0, battle.enemies.count)
	_run(battle, 10.0)
	for k: int in battle.enemies.count:
		assert_lt(battle.enemies.positions[k].distance_to(before[k]), 0.3, "木樁 #%d 沒有走動" % k)
	assert_eq(battle.damage_taken.total(), 0.0, "木樁不攻擊")
	assert_eq(battle.director.bosses[0].attacks_done, 0, "頭目木樁不放招")
	var moving: Battle = _open_battle()
	moving.combat_enabled = false
	ProvingGrounds.spawn(moving, "mob_draugr", 1, 6.0, false)
	var start: Vector2 = moving.enemies.positions[0]
	_run(moving, 2.0)
	assert_gt(moving.enemies.positions[0].distance_to(start), 1.0, "不是木樁的會走過來")


func test_clear_removes_everything() -> void:
	var battle: Battle = _open_battle()
	ProvingGrounds.spawn(battle, "mini_ember_priest", 1, 4.0, false)
	ProvingGrounds.spawn(battle, "mob_raven", 8, 6.0, false)
	_run(battle, 3.0)
	var poison: Dictionary = battle.status_table["poison"]["effect"]
	battle.player_statuses.apply(poison, 20.0, 0)
	assert_false(battle.player_statuses.active.is_empty(), "清除前身上有中毒")
	ProvingGrounds.clear(battle)
	assert_true(battle.player_statuses.active.is_empty(), "異常狀態清空（清除後不再扣血）")
	assert_eq(battle.enemies.count, 0, "怪清空")
	assert_true(battle.director.bosses.is_empty(), "頭目控制器清空")
	assert_true(battle.hazards.hazards.is_empty(), "預警範圍清空")
	assert_eq(battle.hostile.count, 0, "敵方投射物清空")


func test_single_skill_and_basic_attack_toggle() -> void:
	var battle: Battle = _open_battle()
	battle.learn_skill(GameData.get_skill("sw_bash"))
	battle.learn_skill(GameData.get_skill("sw_whirlwind"))
	assert_true(ProvingGrounds.set_single_skill(battle, "sw_flame_burst", 5), "換成一個技能")
	assert_eq(battle.skills.skills.size(), 1, "技能列只有一個")
	assert_eq(battle.skills.skills[0].id, "sw_flame_burst")
	assert_eq(battle.skills.skills[0].level, 5, "等級")
	assert_false(ProvingGrounds.set_single_skill(battle, "", 1), "空字串 = 不帶技能")
	assert_true(battle.skills.skills.is_empty(), "技能列清空")
	battle.basic_attack_enabled = false
	ProvingGrounds.spawn(battle, "mob_cinder_hound", 3, 1.5, true)
	_run(battle, 3.0)
	assert_eq(battle.attack.attack_count, 0, "普攻關掉後不出手")
	assert_eq(battle.run.kills, 0, "沒有傷害來源")


func test_pick_any_god() -> void:
	var battle: Battle = _open_battle()
	ProvingGrounds.set_single_skill(battle, "sw_bash", 1)
	assert_true(ProvingGrounds.set_god(battle, "god_tyr", 3), "轉化神祇")
	assert_eq(battle.god.id, "god_tyr")
	assert_eq(battle.god.refine, 3, "精煉層數")
	assert_eq(battle.skills.get_skill("sw_bash").god, battle.god, "掛在對應的技能上")
	var str_before: float = battle.stats.attribute(StatIds.STR)
	var blessing_id: String = ""
	for god_id: String in GameData.gods:
		if RunBlessings.is_blessing(GameData.gods[god_id]):
			var affix: Dictionary = RunBlessings.affix_of(GameData.gods[god_id], "str")
			if not affix.is_empty():
				blessing_id = god_id
	assert_ne(blessing_id, "", "有加 STR 的一般神祇")
	assert_true(ProvingGrounds.set_god(battle, blessing_id, 2), "一般神祇")
	assert_null(battle.god, "換掉轉化神祇")
	assert_null(battle.skills.get_skill("sw_bash").god, "技能上的神祇拿掉")
	assert_eq(battle.blessings.order, PackedStringArray([blessing_id]), "只有這一位")
	var affix_max: float = float(RunBlessings.affix_of(GameData.gods[blessing_id], "str")["max"])
	assert_almost_eq(
		battle.stats.attribute(StatIds.STR), str_before + affix_max * 2.0, 1e-4, "兩層 × 最大值"
	)
	assert_false(ProvingGrounds.set_god(battle, "", 0), "空字串 = 沒有神祇")
	assert_true(battle.blessings.order.is_empty(), "一般神祇也拿掉")
	assert_almost_eq(battle.stats.attribute(StatIds.STR), str_before, 1e-4, "素質回到原本")


func test_levels() -> void:
	var battle: Battle = _open_battle()
	var hp_lv1: float = battle.run.max_hp
	ProvingGrounds.set_levels(battle, 30, 20)
	assert_eq(battle.base_level, 30)
	assert_eq(battle.run.level, 20)
	assert_gt(battle.run.max_hp, hp_lv1, "最大 HP 變高")
	assert_eq(battle.run.hp, battle.run.max_hp, "HP 補滿")
	assert_gt(battle.run.damage_multiplier(), 1.0, "本局等級的傷害倍率")


func test_expedition_list_ends_with_proving_grounds() -> void:
	var catalog: MapCatalog = MapCatalog.from_data(GameData.expeditions)
	assert_eq(catalog.proving_id, MAP_ID, "expeditions.json 指定試煉場")
	assert_eq(catalog.index_of(MAP_ID), -1, "不在一般地圖清單裡（不影響預設選擇與解鎖）")
	var panel: ExpeditionPanel = ExpeditionPanel.new()
	add_child_autofree(panel)
	panel.open(0, [], MapCatalog.built_maps(GameData.maps))
	assert_eq(panel.map_buttons.size(), catalog.count() + 1, "清單最後多一項")
	assert_ne(panel.selected, catalog.count(), "預設不選試煉場")
	panel.select(catalog.count())
	assert_true(panel.is_proving(panel.selected), "選中試煉場")
	assert_false(panel.depart_button.disabled, "一直都能出發")
	assert_true(panel.difficulty_button.disabled, "不能調難度")
	assert_true(panel.proving_label.visible, "右側是說明")
	watch_signals(panel)
	panel.depart()
	assert_signal_emitted_with_parameters(
		panel, "depart_requested", [MAP_ID, {}, panel.start_skill]
	)
	panel.select(0)
	assert_false(panel.difficulty_button.disabled, "回到一般地圖可以調難度")
	assert_false(panel.proving_label.visible)


## 有登入角色時：試煉場打怪後結算回傳空字典，角色檔與帳號檔都沒變。
func test_settle_does_not_touch_save() -> void:
	SaveStore.remove_tree(SAVE_ROOT)
	var repo: SaveRepository = SaveManager.open(SAVE_ROOT)
	var created: Dictionary = repo.create_character({"name": "試煉", "class_id": "swordsman"})
	Session.character = created
	SaveManager.save_account()
	var character_before: String = JSON.stringify(repo.load_character(str(created["id"])))
	var account_before: String = JSON.stringify(repo.load_account())
	Arena.requested_map_id = MAP_ID
	Arena.requested_class_id = "swordsman"
	var arena: Arena = (load(ARENA_SCENE) as PackedScene).instantiate()
	add_child_autofree(arena)
	assert_true(arena.proving, "載入的是試煉場")
	assert_not_null(arena.proving_panel, "有試煉場面板")
	assert_true(arena.hud.stats_panel.visible, "傷害統計預設打開")
	arena.proving_panel.spawn_selected()
	arena.battle.run.kills = 7
	arena.battle.run.slain.append("boss_esk")
	arena.battle.run.total_xp = 5000.0
	assert_eq(arena.settle(), {}, "不結算")
	var reload: SaveRepository = SaveRepository.new(SAVE_ROOT, GameData.get_balance_section("save"))
	assert_eq(JSON.stringify(reload.load_character(str(created["id"]))), character_before, "角色檔沒變")
	assert_eq(JSON.stringify(reload.load_account()), account_before, "帳號檔沒變")
	Session.clear_character()


## 有登入角色（劍士）時在面板換成魔法師：重新載入後是魔法師，用職業的初始裝備（apply_character
## 因職業不同不套用角色），攻擊力不是 0；結算仍不改存檔；陣亡後結算畫面有「返回號角堡」。
func test_switch_class_with_logged_in_character() -> void:
	SaveStore.remove_tree(SAVE_ROOT)
	var repo: SaveRepository = SaveManager.open(SAVE_ROOT)
	var created: Dictionary = repo.create_character({"name": "試煉", "class_id": "swordsman"})
	Session.character = created
	SaveManager.save_account()
	var character_before: String = JSON.stringify(repo.load_character(str(created["id"])))
	Arena.requested_map_id = MAP_ID
	Arena.requested_class_id = "mage"
	var arena: Arena = (load(ARENA_SCENE) as PackedScene).instantiate()
	add_child_autofree(arena)
	assert_true(arena.proving, "仍是試煉場")
	assert_eq(arena.battle.class_id, "mage", "換成魔法師")
	assert_gt(arena.battle.stats.matk(), 0.0, "魔法師有 MATK")
	assert_gt(arena.battle.stats.atk(), 0.0, "魔法師有 ATK")
	assert_false(arena.battle.is_over(), "沒有結束")
	assert_eq(arena.settle(), {}, "不結算")
	arena.battle.test_invincible = false
	arena.battle.run.hp = 0.0
	arena._process(0.016)
	var result: ResultPanel = arena.hud.result_panel
	assert_true(result.visible, "陣亡後顯示結算畫面")
	assert_true(result.hub_button.visible, "有角色時可以返回號角堡")
	assert_true(result.restart_buttons[0].visible, "也可以重新開始（仍是試煉場）")
	var reload: SaveRepository = SaveRepository.new(SAVE_ROOT, GameData.get_balance_section("save"))
	assert_eq(JSON.stringify(reload.load_character(str(created["id"]))), character_before, "角色檔沒變")
	Session.clear_character()
