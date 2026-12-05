extends AutoTestScenario
## pet_follow（SX-12）：出戰的寵物在遠征中跟隨玩家、只做輔助，寵物蛋掉在地上、撿起、結算孵化。
## 1. 測試角色（劍士）帶幼狼（摯愛、穿著獸骨項圈）出征：爆擊率 +5%、爆擊傷害 +5%、寵物灰盒出現在
##    玩家旁邊。
## 2. 玩家往右走 3 秒：寵物跟在後面（距離約 follow_distance）（截圖 01）。
## 3. 身邊放三隻怪、等 3 秒：寵物不造成傷害（傷害排行沒有幼狼）（截圖 02）。
## 4. 寵物蛋：把蛋的機率換成 100%（真正的擲蛋與掉落路徑），擊殺焚村戰鬼 → 地上一顆「小山羊之蛋」
##    （這張表把小山羊的來源換成焚村戰鬼）→ 走過去撿起、中央提示（截圖 03）。
## 5. 陣亡 → 結算：孵化小山羊、幼狼親密度 +25（截圖 04）。
## 存檔放在 user://autotest_save/pet_follow，每次先清空。

const SAVE_ROOT: String = "user://autotest_save/pet_follow"
const ASHEN: String = "map_ashen_marches"
const GOAT: String = "pet_goat"
const WOLF: String = "pet_wolf"
const STEP_LIMIT: int = 600

var _arena: Arena
var _keeper: PetKeeper


func run() -> void:
	Arena.map_override = ""
	Arena.level_up_draft = false
	Arena.run_loot = true
	Arena.run_meat = false
	SaveStore.remove_tree(SAVE_ROOT)
	SaveManager.open(SAVE_ROOT)
	_keeper = PetKeeper.from_game_data()
	var created: Dictionary = (
		SaveManager
		. repository()
		. create_character(
			{
				"name": "幼狼同行",
				"class_id": "swordsman",
				"gender": "male",
				"appearance": {"hair": 0, "hair_color": "3b2a20", "outfit_color": "5a4a3a"},
			}
		)
	)
	if not check(not created.is_empty(), "建立測試角色"):
		return
	var account: Dictionary = SaveManager.account()
	_keeper.hatch(account, WOLF)
	var wolf: Dictionary = PetKeeper.entry(account, WOLF)
	wolf[PetKeeper.KEY_INTIMACY] = 950
	wolf[PetKeeper.KEY_ACCESSORY] = true
	wolf[PetKeeper.KEY_EQUIPPED] = true
	PetKeeper.set_active(created, WOLF)
	SaveManager.repository().save_character(created)
	Session.select_character(created)
	Session.start_expedition(ASHEN, {})
	await wait_frames(10)
	_arena = get_tree().current_scene as Arena
	if not check(_arena != null, "出發 → 遠征場景"):
		return
	_arena.battle.director.spawning_enabled = false
	_arena.battle.player_damage_enabled = false
	_arena.set_ambience("noon", "clear")
	await _start()
	await _follow()
	await _no_damage()
	await _egg()
	await _settle()


func _start() -> void:
	var battle: Battle = _arena.battle
	if not check(battle.pet != null and battle.pet.id == WOLF, "幼狼出戰"):
		return
	check(_arena.pet_view != null and _arena.pet_view.visible, "寵物的灰盒")
	check(battle.stats.bonus(StatIds.CRIT_BONUS) >= 0.05 - 1e-6, "爆擊率 +5%")
	check(battle.stats.bonus(StatIds.CRIT_DAMAGE_BONUS) >= 0.05 - 1e-6, "獸骨項圈：爆擊傷害 +5%")
	check(battle.pet_eggs != null, "有角色：會掉寵物蛋")


func _follow() -> void:
	var battle: Battle = _arena.battle
	var start: Vector2 = battle.motor.position
	await press_action(&"move_right")
	await wait_seconds(3.0)
	await release_action(&"move_right")
	await wait_seconds(0.6)
	check(battle.motor.position.distance_to(start) > 3.0, "玩家走了一段")
	var gap: float = battle.pet.position.distance_to(battle.motor.position)
	check(gap <= _keeper.rule("follow_distance") + 0.3, "寵物跟在旁邊（距離 %.2f）" % gap)
	await screenshot("01_follow")


func _no_damage() -> void:
	var battle: Battle = _arena.battle
	var walker: int = battle.enemies.type_index_of("mob_charwood_walker")
	for offset: Vector2 in [Vector2(1.0, 1.0), Vector2(-1.2, 0.8), Vector2(0.5, -1.5)]:
		var index: int = battle.enemies.spawn(walker, battle.pet.position + offset)
		battle.enemies.hp[index] = 1.0e7
	await wait_seconds(3.0)
	check(not battle.run.damage_by_source.has(WOLF), "寵物不造成傷害")
	await screenshot("02_no_damage")
	battle.enemies.clear()


func _egg() -> void:
	var battle: Battle = _arena.battle
	# 只看寵物蛋：關掉裝備與卡片的掉落（頭目 50% 掉裝備，撿起的順序會蓋掉提示）。
	battle.gear_drops = null
	battle.pet_eggs = PetEggs.new(
		PetKeeper.new({"pets": [{"id": GOAT, "egg_sources": {"mini_pyre_ravager": 1.0}}]}),
		PetKeeper.owned_ids(SaveManager.account()),
		Rng.new(11)
	)
	var king: int = battle.enemies.type_index_of("mini_pyre_ravager")
	var index: int = battle.enemies.spawn(king, battle.motor.position + Vector2(4.0, 0.0))
	battle.enemies.hp[index] = 1.0
	var kills: int = battle.run.kills
	for k: int in STEP_LIMIT:
		await wait_frames(1)
		if battle.run.kills > kills:
			break
	check(battle.run.kills > kills, "打死焚村戰鬼")
	var on_ground: bool = false
	for drop: Dictionary in battle.drop_field.drop_list:
		on_ground = on_ground or LootText.is_egg(drop)
	for drop: Dictionary in battle.drop_field.collected:
		on_ground = on_ground or LootText.is_egg(drop)
	check(on_ground, "掉了寵物蛋")
	var picked: bool = false
	for k: int in STEP_LIMIT:
		if battle.drop_field.count() > 0:
			battle.motor.position = battle.motor.position.move_toward(
				battle.drop_field.positions[0], 0.08
			)
		await wait_frames(1)
		for drop: Dictionary in battle.drop_field.collected:
			picked = picked or LootText.is_egg(drop)
		if picked:
			break
	check(picked, "撿起寵物蛋")
	check(
		_arena.hud.toast_label.text.contains(LootText.egg_name(GOAT)),
		"中央提示：%s" % _arena.hud.toast_label.text
	)
	await screenshot("03_egg_pickup")


func _settle() -> void:
	var battle: Battle = _arena.battle
	battle.player_damage_enabled = true
	battle.run.take_hit(battle.run.hp + 1000.0)
	await wait_frames(10)
	var result: ResultPanel = _arena.hud.result_panel
	if not check(result.visible, "結算畫面"):
		return
	var text: String = result.level_up_label.text
	check(text.contains(tr("UI_RESULT_PET_HATCHED") % tr("PET_GOAT_NAME")), "結算：孵化小山羊")
	check(text.contains(tr("PET_WOLF_NAME")) and text.contains("+25"), "結算：幼狼 +25")
	var saved: Dictionary = (
		SaveRepository.new(SAVE_ROOT, GameData.get_balance_section("save")).load_account()
	)
	check(PetKeeper.owns(saved, GOAT), "帳號檔：多了小山羊")
	check_equal(int(PetKeeper.entry(saved, WOLF)[PetKeeper.KEY_INTIMACY]), 975, "帳號檔：950 + 25")
	await wait_seconds(0.5)
	await screenshot("04_result")
