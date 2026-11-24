extends AutoTestScenario
## pet_follow（WP6.2；SX-12）：出戰的寵物在遠征中跟隨玩家、做動作，寵物蛋掉在地上、撿起、結算孵化。
## 1. 測試角色（劍士）帶小山羊（摯愛、穿著雷紋鞍袋）出征：最大 HP +6%、寵物灰盒出現在玩家旁邊。
## 2. 玩家往右走 3 秒：寵物跟在後面（距離約 follow_distance）（截圖 01）。
## 3. 身邊放三隻怪：8 秒內雷擊一次、傷害記在「寵物雷擊」名下（截圖 02）。
## 4. 寵物蛋：把蛋的機率換成 100%（真正的擲蛋與掉落路徑），擊殺巨牙野豬王 → 地上一顆「幼狼之蛋」
##    （這張表把幼狼的來源換成豬王）→ 走過去撿起、中央提示（截圖 03）。
## 5. 陣亡 → 結算：孵化幼狼、小山羊親密度 +25（截圖 04）。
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
				"name": "山羊同行",
				"class_id": "swordsman",
				"gender": "male",
				"appearance": {"hair": 0, "hair_color": "3b2a20", "outfit_color": "5a4a3a"},
			}
		)
	)
	if not check(not created.is_empty(), "建立測試角色"):
		return
	var account: Dictionary = SaveManager.account()
	_keeper.hatch(account, GOAT)
	var goat: Dictionary = PetKeeper.entry(account, GOAT)
	goat[PetKeeper.KEY_INTIMACY] = 950
	goat[PetKeeper.KEY_ACCESSORY] = true
	goat[PetKeeper.KEY_EQUIPPED] = true
	PetKeeper.set_active(created, GOAT)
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
	await _thunder()
	await _egg()
	await _settle()


func _start() -> void:
	var battle: Battle = _arena.battle
	if not check(battle.pet != null and battle.pet.id == GOAT, "小山羊出戰"):
		return
	check(_arena.pet_view != null and _arena.pet_view.visible, "寵物的灰盒")
	check(battle.stats.bonus(StatIds.HP_PCT) >= 0.06 - 1e-6, "最大 HP +6%")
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


func _thunder() -> void:
	var battle: Battle = _arena.battle
	var whelp: int = battle.enemies.type_index_of("mob_troll_whelp")
	for offset: Vector2 in [Vector2(1.0, 1.0), Vector2(-1.2, 0.8), Vector2(0.5, -1.5)]:
		var index: int = battle.enemies.spawn(whelp, battle.pet.position + offset)
		battle.enemies.hp[index] = 1.0e7
	var before: int = battle.pet.thunders
	for k: int in STEP_LIMIT:
		await wait_frames(1)
		if battle.pet.thunders > before:
			break
	check(battle.pet.thunders > before, "雷紋鞍袋：雷擊")
	check(float(battle.run.damage_by_source.get(GOAT, 0.0)) > 0.0, "傷害記在小山羊名下")
	await wait_frames(2)
	await screenshot("02_thunder")
	battle.enemies.clear()


func _egg() -> void:
	var battle: Battle = _arena.battle
	# 只看寵物蛋：關掉裝備與卡片的掉落（豬王 50% 掉裝備，撿起的順序會蓋掉提示）。
	battle.gear_drops = null
	battle.pet_eggs = PetEggs.new(
		PetKeeper.new({"pets": [{"id": WOLF, "egg_sources": {"mini_boar_king": 1.0}}]}),
		PetKeeper.owned_ids(SaveManager.account()),
		Rng.new(11)
	)
	var king: int = battle.enemies.type_index_of("mini_boar_king")
	var index: int = battle.enemies.spawn(king, battle.motor.position + Vector2(4.0, 0.0))
	battle.enemies.hp[index] = 1.0
	var kills: int = battle.run.kills
	for k: int in STEP_LIMIT:
		await wait_frames(1)
		if battle.run.kills > kills:
			break
	check(battle.run.kills > kills, "打死巨牙野豬王")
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
		_arena.hud.toast_label.text.contains(LootText.egg_name(WOLF)),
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
	check(text.contains(tr("UI_RESULT_PET_HATCHED") % tr("PET_WOLF_NAME")), "結算：孵化幼狼")
	check(text.contains(tr("PET_GOAT_NAME")) and text.contains("+25"), "結算：小山羊 +25")
	var saved: Dictionary = (
		SaveRepository.new(SAVE_ROOT, GameData.get_balance_section("save")).load_account()
	)
	check(PetKeeper.owns(saved, WOLF), "帳號檔：多了幼狼")
	check_equal(int(PetKeeper.entry(saved, GOAT)[PetKeeper.KEY_INTIMACY]), 975, "帳號檔：950 + 25")
	await wait_seconds(0.5)
	await screenshot("04_result")
