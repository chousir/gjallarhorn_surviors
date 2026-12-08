extends AutoTestScenario
## deeps_pet_egg：尼達維勒深淵的寵物蛋來源（09-pets.md 第 2.1 節）：
## 1. 測試角色（劍士、沒有寵物）出發到尼達維勒深淵；不生怪、玩家不受傷、關掉裝備與卡片的掉落。
## 2. 現行的 data/pets.json：打死熔爐監工（不再是來源）不掉蛋。
## 3. 現行資料只把礦坑來源的機率換成 100%（真正的擲蛋與掉落路徑）：玩家旁邊放一隻德瓦林執念
##    （災主，HP 1；直接放進怪物陣列、沒有頭目控制，打死不會通關）→ 地上一顆「松鼠信使之蛋」。
##    截圖前暫時把掉落物的吸附與拾取半徑設成 0，蛋留在地上（截圖 01_egg），之後再恢復。
## 4. 走過去撿起：中央提示寫松鼠信使之蛋（截圖 02_pickup）。
## 存檔放在 user://autotest_save/deeps_pet_egg，每次先清空。

const SAVE_ROOT: String = "user://autotest_save/deeps_pet_egg"
const DEEPS: String = "map_nidavellir_deeps"
const OLD_SOURCE_ID: String = "mini_forge_warden"
const BOSS_ID: String = "boss_dvalinn_shade"
const PET_ID: String = "pet_squirrel"
const STEP_LIMIT: int = 600
## 找放頭目的空地：從玩家往外找，距離 BOSS_REACH、每次轉 1/16 圈。
const BOSS_REACH: float = 3.0
const SEARCH_STEPS: int = 16

var _arena: Arena


func run() -> void:
	Arena.map_override = ""
	Arena.level_up_draft = false
	Arena.run_loot = true
	Arena.run_meat = false
	SaveStore.remove_tree(SAVE_ROOT)
	SaveManager.open(SAVE_ROOT)
	var created: Dictionary = (
		SaveManager
		. repository()
		. create_character(
			{
				"name": "礦坑撿蛋",
				"class_id": "swordsman",
				"gender": "male",
				"appearance": {"hair": 0, "hair_color": "3b2a20", "outfit_color": "5a4a3a"},
			}
		)
	)
	if not check(not created.is_empty(), "建立測試角色"):
		return
	Session.select_character(created)
	Session.start_expedition(DEEPS, {})
	await wait_frames(10)
	_arena = get_tree().current_scene as Arena
	if not check(_arena != null, "出發 → 廢棄礦坑"):
		return
	var battle: Battle = _arena.battle
	check_equal(_arena.map_id, DEEPS, "地圖是廢棄礦坑")
	check(battle.pet_eggs != null, "有角色：會掉寵物蛋")
	battle.director.spawning_enabled = false
	battle.director._backlog = -1.0e9
	battle.director._boss_spawned.fill(true)
	battle.director.next_elite_at = INF
	battle.player_damage_enabled = false
	battle.gear_drops = null
	battle.pet_eggs = PetEggs.new(
		PetKeeper.from_game_data(), PetKeeper.owned_ids(SaveManager.account()), Rng.new(7)
	)
	await _kill(battle, OLD_SOURCE_ID)
	check(battle.pet_eggs.dropped.is_empty(), "熔爐監工不再掉蛋（%s）" % [battle.pet_eggs.dropped])
	check_equal(battle.drop_field.count(), 0, "地上沒有蛋")
	battle.pet_eggs = PetEggs.new(
		PetKeeper.new(_certain_deeps_eggs()), PetKeeper.owned_ids(SaveManager.account()), Rng.new(7)
	)
	await _kill_boss(battle)
	await _pick_up(battle)


## 現行的寵物資料，只把礦坑頭目與災主的機率換成 1（灰燼原野的來源不動）。
func _certain_deeps_eggs() -> Dictionary:
	var data: Dictionary = GameData.pets.duplicate(true)
	var deeps_bosses: PackedStringArray = []
	for boss: Dictionary in MapCatalog.bosses(GameData.get_map(DEEPS)):
		deeps_bosses.append(str(boss["id"]))
	for definition: Dictionary in data.get("pets", []):
		var sources: Dictionary = definition.get("egg_sources", {})
		for monster_id: String in sources:
			if deeps_bosses.has(monster_id):
				sources[monster_id] = 1.0
	return data


## 在玩家旁邊放一隻 monster_id（HP 1），等劍士打死牠。
func _kill(battle: Battle, monster_id: String) -> void:
	var spot: Vector2 = battle.motor.position
	for k: int in SEARCH_STEPS:
		var at: Vector2 = (
			battle.motor.position + Vector2.from_angle(TAU * k / SEARCH_STEPS) * BOSS_REACH
		)
		if not battle.map.overlaps_circle(at, 1.0):
			spot = at
			break
	var type_index: int = battle.enemies.type_index_of(monster_id)
	if not check(type_index >= 0, "礦坑有 %s" % monster_id):
		return
	var index: int = battle.enemies.spawn(type_index, spot)
	battle.enemies.hp[index] = 1.0
	var kills: int = battle.run.kills
	for k: int in STEP_LIMIT:
		await wait_frames(1)
		if battle.run.kills > kills:
			break
	check(battle.run.kills > kills, "打死 %s" % monster_id)
	check(not battle.run.cleared, "沒有通關")


func _kill_boss(battle: Battle) -> void:
	var field: GearDropField = battle.drop_field
	var magnet: float = field._magnet_radius
	var collect: float = field._collect_radius
	field._magnet_radius = 0.0
	field._collect_radius = 0.0
	await _kill(battle, BOSS_ID)
	check(battle.pet_eggs.dropped.has(PET_ID), "掉的是松鼠信使（%s）" % [battle.pet_eggs.dropped])
	var on_ground: bool = false
	for drop: Dictionary in battle.drop_field.drop_list:
		on_ground = on_ground or LootText.is_egg(drop)
	check(on_ground, "蛋掉在地上")
	await wait_seconds(0.5)
	check_equal(field.count(), 1, "蛋還在地上")
	await screenshot("01_egg")
	field._magnet_radius = magnet
	field._collect_radius = collect


func _pick_up(battle: Battle) -> void:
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
		_arena.hud.toast_label.text.contains(LootText.egg_name(PET_ID)),
		"中央提示：%s" % _arena.hud.toast_label.text
	)
	await screenshot("02_pickup")
