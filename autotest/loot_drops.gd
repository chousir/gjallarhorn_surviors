extends AutoTestScenario
## loot_drops（S1.8-04～05、S1.1-03）：遠征中的永久裝備與卡片掉落、拾取、結算帶回。
## 1. 地上放五種品質的裝備與一張卡片：品質色的光柱、小地圖的菱形。
## 2. 磁鐵把它們全部吸過來撿起：畫面中央「取得：…」提示。
## 3. 實際打死一隻菁英（強制必掉）：裝備與「焦骨獵犬卡片」掉在腳邊、撿起。
## 4. 地上留兩件 → 通關：剩下的自動撿起，結算列出全部、寫進倉庫（發 uid、卡片張數）。
## 5. 再次遠征：撿一件、地上留一件 → 陣亡：結算只列撿到的那件，倉庫只多那一件（死亡也保留）。
## 存檔放在 user://autotest_save/loot_drops，每次先清空。戰鬥用灰燼原野，生成先關掉。

const SAVE_ROOT: String = "user://autotest_save/loot_drops"
const ASHEN: String = "map_ashen_marches"
const SETTLE_FRAMES: int = 3
## 第一步放在玩家周圍的距離（磁吸半徑 2.5 之外，留在地上）。
const RING_RADIUS: float = 4.5
const FAR: Vector2 = Vector2(9.0, 6.0)
const STEP_LIMIT: int = 240

var _arena: Arena
var _rng: Rng = Rng.new(5202)
var _generator: GearGenerator = GearGenerator.new(GearCatalog.from_game_data())


func run() -> void:
	Arena.map_override = ""
	Arena.level_up_draft = false
	Arena.run_loot = true
	Arena.run_meat = false
	SaveStore.remove_tree(SAVE_ROOT)
	SaveManager.open(SAVE_ROOT)
	var profile: Dictionary = {
		"name": "掉寶測試",
		"class_id": "swordsman",
		"gender": "male",
		"appearance": {"hair": 0, "hair_color": "3b2a20", "outfit_color": "5a4a3a"},
	}
	var created: Dictionary = SaveManager.repository().create_character(profile)
	if not check(not created.is_empty(), "建立測試角色"):
		return
	Session.select_character(created)
	Session.start_expedition(ASHEN, {})
	await wait_frames(10)
	_arena = get_tree().current_scene as Arena
	if not check(_arena != null, "出發 → 遠征場景"):
		return
	check(_arena.battle.gear_drops != null, "灰燼原野有掉落表")
	check_equal(_arena.battle.gear_drops.loot_bonus, 0.0, "預設難度：戰利品加成 0")
	_quiet(_arena)
	await _ground_drops()
	await _magnet_pickup()
	await _elite_kill()
	await _clear_and_settle()
	await _death_keeps_collected()


func _quiet(arena: Arena) -> void:
	arena.battle.director.spawning_enabled = false
	arena.battle.player_damage_enabled = false
	arena.set_ambience("noon", "clear")


## 指定品質的一件裝備（部位依品質輪替，畫面上看得到不同部位）。
func _gear(quality: int) -> Dictionary:
	var slot: String = GearSlots.SLOT_TYPES[quality % GearSlots.SLOT_TYPES.size()]
	var base_id: String = _generator.catalog.bases_for(slot, "swordsman")[0]
	return {
		GearDrops.KEY_KIND: GearDrops.KIND_GEAR,
		GearDrops.KEY_ITEM: _generator.generate(base_id, 2, quality, "swordsman", _rng),
	}


func _card(monster_id: String) -> Dictionary:
	return {
		GearDrops.KEY_KIND: GearDrops.KIND_CARD, GearDrops.KEY_CARD: GearDrops.card_id(monster_id)
	}


func _drop_near(offset: Vector2, drop: Dictionary) -> void:
	var battle: Battle = _arena.battle
	battle.drop_field.drop(battle.motor.position + offset, drop, null, _rng)


func _ground_drops() -> void:
	for quality: int in 5:
		var angle: float = TAU * float(quality) / 6.0
		_drop_near(Vector2.from_angle(angle) * RING_RADIUS, _gear(quality))
	_drop_near(Vector2.from_angle(TAU * 5.0 / 6.0) * RING_RADIUS, _card("mob_raven"))
	await wait_seconds(0.4)
	var battle: Battle = _arena.battle
	check_equal(battle.drop_field.count(), 6, "地上 6 件（磁吸半徑外，不會自己飛過來）")
	check_equal(_arena.loot_view.visible_drops(), 6, "畫出 6 個掉落物")
	_arena.hud.minimap.collect_markers()
	check_equal(_arena.hud.minimap.drop_points.size(), 6, "小地圖 6 個菱形")
	check_equal(
		_arena.hud.minimap.drop_colors[4],
		LootText.quality_color(GearItem.QUALITY_LEGENDARY),
		"小地圖的顏色 = 品質色"
	)
	check(battle.drop_field.collected.is_empty(), "還沒撿起任何東西")
	await screenshot("01_ground_drops")


func _magnet_pickup() -> void:
	var battle: Battle = _arena.battle
	battle.drop_field.attract_all()
	for k: int in STEP_LIMIT:
		await wait_frames(1)
		if battle.drop_field.count() == 0:
			break
	check_equal(battle.drop_field.count(), 0, "磁鐵把 6 件都吸過來撿起")
	check_equal(battle.drop_field.collected.size(), 6, "收穫 6 件")
	check(_arena.hud.toast_label.visible, "撿起時中央有提示")
	check(_arena.hud.toast_label.text.begins_with(tr("UI_LOOT_PICKED") % ""), "提示：取得：…")
	await screenshot("02_pickup_toast")


func _elite_kill() -> void:
	var battle: Battle = _arena.battle
	var config: Dictionary = GameData.get_balance_section("loot").merged(
		GameData.get_balance_section("quality")
	)
	var always: Dictionary = {"normal": 1.0, "elite": 1.0, "miniboss": 1.0, "boss": 1.0}
	config["gear_chance"] = always
	config["card_chance"] = always.duplicate()
	battle.gear_drops = GearDrops.new(
		config, _generator, battle.class_id, Vector2i(1, 2), 0.0, battle.gear_rng
	)
	var hound: int = battle.enemies.type_ids.find("mob_cinder_hound")
	var index: int = battle.enemies.spawn(
		battle.enemies.type_elite[hound], battle.motor.position + Vector2(1.6, 0.0)
	)
	battle.enemies.hp[index] = 1.0
	var kills: int = battle.run.kills
	for k: int in STEP_LIMIT:
		await wait_frames(1)
		if battle.run.kills > kills:
			break
	check_equal(battle.run.kills, kills + 1, "打死菁英焦骨獵犬")
	for k: int in STEP_LIMIT:
		await wait_frames(1)
		if battle.drop_field.collected.size() >= 8:
			break
	var collected: Array[Dictionary] = battle.drop_field.collected
	check_equal(collected.size(), 8, "菁英掉一件裝備 + 一張卡，在腳邊撿起")
	var cards: Array = []
	for drop: Dictionary in collected:
		if drop[GearDrops.KEY_KIND] == GearDrops.KIND_CARD:
			cards.append(drop[GearDrops.KEY_CARD])
	check(cards.has("card_mob_cinder_hound"), "菁英焦骨獵犬掉「焦骨獵犬」的卡")


func _clear_and_settle() -> void:
	var battle: Battle = _arena.battle
	_drop_near(FAR, _gear(GearItem.QUALITY_EPIC))
	_drop_near(-FAR, _card("mob_mud_crawler"))
	await wait_frames(SETTLE_FRAMES)
	check_equal(battle.drop_field.count(), 2, "地上留兩件")
	var gear_total: int = 1
	var card_total: int = 1
	for drop: Dictionary in battle.drop_field.collected:
		if drop[GearDrops.KEY_KIND] == GearDrops.KIND_GEAR:
			gear_total += 1
		else:
			card_total += 1
	battle.run.cleared = true
	await wait_frames(10)
	var panel: ResultPanel = _arena.hud.result_panel
	check(panel.visible, "通關 → 結算")
	check_equal(battle.drop_field.count(), 0, "通關時地上剩下的自動撿起")
	check_equal(battle.drop_field.collected.size(), 10, "收穫 10 件")
	var account: Dictionary = SaveManager.account()
	var storage: Array = account.get("gear_storage", [])
	# 進遠征時角色先拿到初始裝備，也在倉庫裡、先發 uid。
	var starters: int = 0
	for item: Variant in storage:
		if GearItem.is_starter(item as Dictionary):
			starters += 1
	check(starters > 0, "倉庫有角色的初始裝備（%d 件）" % starters)
	var total: int = gear_total + starters
	check_equal(storage.size(), total, "倉庫：撿到 %d 件 + 初始 %d 件" % [gear_total, starters])
	check_equal(int(account.get("next_gear_uid", 0)), total + 1, "下一個 uid")
	var uids: Array = []
	for item: Variant in storage:
		uids.append(int((item as Dictionary).get("uid", 0)))
	check_equal(uids, range(1, total + 1), "uid 依序 1～%d" % total)
	# 附加能力（SX-39）：撿到的新裝備行數 = 品質（盾牌 0 行），逐行顯示。
	var wrong_lines: Array[String] = []
	for item: Variant in storage:
		var gear: Dictionary = item as Dictionary
		if GearItem.is_starter(gear):
			continue
		var shield: bool = _generator.catalog.slot_of(GearItem.base_id(gear)) == GearSlots.SHIELD
		var expected_lines: int = 0 if shield else GearItem.quality(gear)
		if GearItem.affixes(gear).size() != expected_lines or not GearItem.has_lines(gear):
			wrong_lines.append(GearItem.base_id(gear))
	check(wrong_lines.is_empty(), "新裝備的行數 = 品質、盾牌 0 行（%s）" % ", ".join(wrong_lines))
	var cards: Dictionary = account.get("cards", {})
	var counted: int = 0
	for card: String in cards:
		counted += int(cards[card])
	check_equal(counted, card_total, "卡片 %d 張" % card_total)
	check_equal(int(cards.get("card_mob_cinder_hound", 0)), 1, "焦骨獵犬卡片 1 張")
	var shown: int = 0
	for label: Label in panel.loot_labels:
		shown += 1 if label.visible else 0
	check_equal(shown, LootText.summary_rows(battle.drop_field.collected).size(), "結算列出每一列")
	check(not panel.loot_empty.visible, "有收穫時不顯示「沒有撿到」")
	check_equal(panel.rewards_note.text, tr("UI_RESULT_REWARDS_NOTE_EXPEDITION"), "說明：已存進倉庫")
	await wait_seconds(0.3)
	await screenshot("03_result_cleared")


func _death_keeps_collected() -> void:
	var before: int = (SaveManager.account().get("gear_storage", []) as Array).size()
	await _click(_arena.hud.result_panel.retry_button)
	await wait_frames(10)
	_arena = get_tree().current_scene as Arena
	if not check(_arena != null, "再次遠征"):
		return
	_quiet(_arena)
	var battle: Battle = _arena.battle
	check(battle.drop_field.collected.is_empty(), "新的一局從零開始")
	_drop_near(Vector2(1.0, 0.0), _gear(GearItem.QUALITY_RARE))
	_drop_near(FAR, _gear(GearItem.QUALITY_LEGENDARY))
	for k: int in STEP_LIMIT:
		await wait_frames(1)
		if not battle.drop_field.collected.is_empty():
			break
	check_equal(battle.drop_field.collected.size(), 1, "撿到腳邊那件")
	battle.player_damage_enabled = true
	battle.run.take_hit(battle.run.hp + 1000.0)
	await wait_frames(10)
	var panel: ResultPanel = _arena.hud.result_panel
	check_equal(panel.title.text, tr("UI_RESULT_TITLE"), "陣亡")
	check_equal(battle.drop_field.count(), 1, "陣亡時地上那件不算")
	var after: Array = SaveManager.account().get("gear_storage", [])
	check_equal(after.size(), before + 1, "倉庫只多撿到的那一件（死亡也保留）")
	var last: Dictionary = after.back()
	check_equal(GearItem.quality(last), GearItem.QUALITY_RARE, "存進去的是稀有那件，不是地上的傳說")
	var shown: int = 0
	for label: Label in panel.loot_labels:
		shown += 1 if label.visible else 0
	check_equal(shown, 1, "結算只列一件")
	await wait_seconds(0.3)
	await screenshot("04_result_defeat")
	await _worst_case_layout(panel)


## 最擠的結算：Base 與 Job 都升級、首次通關、裝備 9 件 + 卡片 3 種（超過 10 列）→ 面板仍在畫面內。
func _worst_case_layout(panel: ResultPanel) -> void:
	var loot: Array[Dictionary] = []
	for k: int in 9:
		loot.append(_gear(k % 5))
	for monster: String in ["mob_cinder_hound", "mob_mud_crawler", "mob_raven"]:
		loot.append(_card(monster))
	var settlement: Dictionary = {
		CharacterProgress.KEY_BASE_XP: 2247,
		CharacterProgress.KEY_JOB_XP: 1123,
		CharacterProgress.KEY_BASE_FROM: 1,
		CharacterProgress.KEY_BASE_TO: 8,
		CharacterProgress.KEY_POINTS: 26,
		CharacterProgress.KEY_JOB_FROM: 0,
		CharacterProgress.KEY_JOB_TO: 4,
		Session.KEY_FIRST_CLEAR: true,
		ResultPanel.KEY_MAP_ID: ASHEN,
		ResultPanel.KEY_LOOT_BONUS: 1.0,
	}
	_arena.battle.run.cleared = true
	panel.present(_arena.battle.run, "swordsman", "boss_esk", settlement, loot)
	await wait_frames(SETTLE_FRAMES)
	var rect: Rect2 = panel.get_global_rect()
	check(rect.position.y >= 0.0 and rect.end.y <= 1080.0, "最擠的結算仍在畫面內（%s）" % rect)
	check(panel.loot_labels[ResultPanel.MAX_LOOT_ROWS - 1].text.contains("3"), "最後一列：另外 3 項")
	await wait_seconds(0.2)
	await screenshot("05_result_worst_case")


func _click(button: Button) -> void:
	await click(button.get_global_rect().get_center())
	await wait_frames(SETTLE_FRAMES)
