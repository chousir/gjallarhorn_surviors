extends AutoTestScenario
## gods_showcase：神祇（S1.6-05～07、SX-07）。
## 1. 劍士學會狂擊後開寶箱（道具表清空、神祇表只留轉化神祇；一般神祇在 blessings_ui）：兩張「神祇」卡（提爾、維達），傳說品質（截圖）；
##    選提爾後再開一個寶箱：只剩一張「精煉」卡（SX-07，截圖）；選了精煉 1。tooltip 有神祇那一行。
## 2. 每位已實作的神祇各一段：清掉技能與怪、學會對應技能、掛上神祇、在周圍放假人，等效果出現後截圖，
##    並檢查效果確實發生（各神祇的計數或傷害）。劍士 7 位，接著重新開始換魔法師 8 位。

const ARENA_SCENE: String = "res://game/arena/arena.tscn"
const SEED: int = 20261121
const WAIT_LIMIT: float = 10.0
const SETTLE_FRAMES: int = 3
const DUMMY_HP: float = 100000.0
## 劍氣、英靈彈發射後等它們飛開再截圖。
const FLIGHT_DELAY: float = 0.18
const PANEL_ACTIONS: Array[StringName] = [&"pick_card_1", &"pick_card_2", &"pick_card_3"]

var _arena: Arena
var _battle: Battle


func run() -> void:
	Arena.requested_class_id = "swordsman"
	# 打死怪會升級；這個情境不測三選一，升級不停下來（寶箱介面不受影響）。
	Arena.level_up_draft = false
	Arena.run_loot = true
	Arena.run_meat = false
	get_tree().change_scene_to_file(ARENA_SCENE)
	await wait_frames(3)
	if not _load("swordsman"):
		return
	await _chest_cards()
	await _swordsman_gods()
	Arena.requested_class_id = "mage"
	get_tree().reload_current_scene()
	await wait_frames(4)
	if not _load("mage"):
		return
	await _mage_gods()


func _load(expected_class: String) -> bool:
	_arena = get_tree().current_scene as Arena
	if not check(_arena != null, "已載入灰盒地圖"):
		return false
	check_equal(_arena.class_id, expected_class, "職業")
	_battle = _arena.battle
	_arena.rng.seed = SEED
	_battle.reseed_combat()
	_battle.spawner.enabled = false
	_battle.enemies.clear()
	_arena.debug_panel.set_invincible(true)
	check(not _battle.god_table.is_empty(), "正式遊玩載入神祇表")
	return true


func _player() -> Vector2:
	return _battle.motor.position


# ---- 1. 寶箱的神祇卡 ----


func _chest_cards() -> void:
	var panel: LevelUpPanel = _arena.hud.level_up
	var no_items: Dictionary[String, Dictionary] = {}
	_battle.set_item_table(no_items)
	_battle.god_table = _transform_gods()
	_battle.learn_skill(GameData.get_skill("sw_bash"))
	var ids: PackedStringArray = []
	for card: DraftCard in DraftPool.god_candidates(_battle.draft_context()):
		ids.append(card.item_id)
	ids.sort()
	check_equal(ids, PackedStringArray(["god_tyr", "god_vidar"]), "卡池只有已擁有技能（狂擊、揮砍）的神祇")
	# 每箱最多一張神祇卡（SX-07）：放逐維達，讓這個寶箱出的是提爾。
	_battle.privileges.banished = PackedStringArray(["god_vidar"])
	_battle.silver = 200.0
	_battle.chests.place(_player() + Vector2(0.6, 0.0))
	await wait_frames(3)
	check(panel.visible, "寶箱介面")
	check_equal(_battle.chest_cards.size(), 1, "沒有道具時寶箱只有一張神祇卡")
	for card: DraftCard in _battle.chest_cards:
		check_equal(card.item_id, "god_tyr", "提爾")
		check_equal(card.kind, DraftCard.Kind.GOD, "神祇卡")
		check_equal(card.quality, GodModifier.LEGENDARY_QUALITY, "傳說品質")
	_battle.privileges.banished = PackedStringArray()
	for texts: Dictionary in panel.card_texts:
		check_equal(str(texts["kind"]), tr("UI_CARD_KIND_GOD"), "類別「神祇」")
		check_equal(str(texts["badge"]), tr("UI_CARD_NEW"), "新的神祇寫「新！」")
		check(
			str(texts["subtitle"]).begins_with(tr("UI_GOD_TRANSFORMS").get_slice("%", 0)),
			"寫轉化的技能（%s）" % texts["subtitle"]
		)
		check(not str(texts["body"]).contains("%s"), "說明填好數值（%s）" % texts["body"])
		print("[gods_showcase] %s｜%s｜%s" % [texts["name"], texts["subtitle"], texts["body"]])
	await screenshot("01_chest_gods")
	await wait_frames(SETTLE_FRAMES)
	var tyr: int = _battle.chest_cards.find_custom(
		func(c: DraftCard) -> bool: return c.item_id == "god_tyr"
	)
	await tap_action(PANEL_ACTIONS[tyr])
	await wait_frames(3)
	check(_battle.god != null and _battle.god.id == "god_tyr", "取得提爾")
	_battle.chests.place(_player() + Vector2(0.6, 0.0))
	await wait_frames(3)
	check(panel.visible, "再開一個寶箱")
	check_equal(_battle.chest_cards.size(), 1, "已有神祇：只剩提爾的精煉（維達不再出現）")
	if not panel.card_texts.is_empty():
		var texts: Dictionary = panel.card_texts[0]
		check_equal(str(texts["badge"]), tr("UI_GOD_REFINE_BADGE"), "寫「精煉」")
		check_equal(str(texts["subtitle"]), tr("UI_GOD_REFINE") % [0, 1], "精煉 0 → 1")
		print("[gods_showcase] %s｜%s｜%s" % [texts["name"], texts["subtitle"], texts["body"]])
	await screenshot("02_chest_refine")
	await wait_frames(SETTLE_FRAMES)
	await tap_action(&"pick_card_1")
	await wait_frames(3)
	check_equal(_battle.god.refine, 1, "精煉 1")
	var lines: PackedStringArray = SkillTooltip.lines(_battle, _battle.skills.get_skill("sw_bash"))
	check(
		"\n".join(lines).contains(GodModifier.name_of("god_tyr")),
		"狂擊的 tooltip 寫著神祇（%s）" % lines[lines.size() - 2]
	)
	_battle.set_item_table(GameData.run_items)
	_battle.god_table = GameData.gods


func _transform_gods() -> Dictionary[String, Dictionary]:
	var table: Dictionary[String, Dictionary] = {}
	for god_id: String in GameData.gods:
		if RunBlessings.is_transform(GameData.gods[god_id]):
			table[god_id] = GameData.gods[god_id]
	return table


# ---- 2. 各神祇 ----


func _swordsman_gods() -> void:
	await _showcase(
		"sw_bash",
		"03_sw_tyr",
		_bash_crit,
		func() -> void: check(_skill("sw_bash").crit_bonus() >= 0.5, "提爾：精煉 10 時狂擊爆擊率 +50%")
	)
	await _showcase(
		"sw_flame_burst",
		"04_sw_surtr",
		func() -> bool: return _ground_ticks() > 0,
		func() -> void: check(_damage("sw_flame_burst") > 0.0, "蘇爾特：燃燒地面造成傷害")
	)
	await _showcase(
		"",
		"05_sw_vidar",
		func() -> bool: return (_battle.god as GodNthHitShock).shocks > 0,
		func() -> void: check((_battle.god as GodNthHitShock).shocks > 0, "維達：第四下普攻震擊")
	)
	await _showcase(
		"sw_sword_wave",
		"06_sw_ullr",
		func() -> bool: return _battle.projectiles.count >= 5,
		func() -> void: check_equal(_skill("sw_sword_wave").count(), 5, "烏勒爾：劍氣 5 道"),
		_outer_dummies,
		FLIGHT_DELAY
	)
	await _showcase(
		"sw_provoke",
		"07_sw_heimdall",
		func() -> bool: return (_battle.god as GodReflect).reflected > 0,
		func() -> void: check(_damage("sw_provoke") > 0.0, "海姆達爾：反傷記在挑釁名下"),
		_walkers
	)
	# 馬格尼要真的被打到才有護盾：這一段先關掉無敵。
	_arena.debug_panel.set_invincible(false)
	await _showcase(
		"sw_endure",
		"08_sw_magni",
		func() -> bool: return _battle.run.shield > 0.0,
		_verify_magni,
		_heavy_walkers
	)
	_arena.debug_panel.set_invincible(true)
	_battle.run.shield = 0.0
	_battle.run.hp = _battle.run.max_hp * 0.3
	await _showcase(
		"sw_whirlwind",
		"09_sw_fenrir_blood",
		func() -> bool: return _battle.zones.count() > 0,
		func() -> void:
			check(
				absf(_battle.zones.radii[0] - 2.8 * 1.5) < 0.01,
				"芬里爾之血：低 HP 時旋風斬範圍 × 1.5（%.2f）" % _battle.zones.radii[0]
			)
	)
	_battle.run.hp = _battle.run.max_hp


func _mage_gods() -> void:
	await _showcase(
		"mg_fire_orbit",
		"10_mg_loki",
		func() -> bool: return _battle.orbits.positions.size() >= 6,
		func() -> void: check(_battle.orbits.positions.size() == 6, "洛基：環繞火焰 6 顆"),
		_outer_dummies
	)
	await _showcase(
		"mg_fire_wall",
		"11_mg_muspel",
		func() -> bool: return _battle.walls.total_pushes > 0,
		_verify_muspel,
		_far_walkers,
		0.6
	)
	await _showcase(
		"mg_fire_ball",
		"12_mg_baldr",
		func() -> bool: return (_battle.god as GodSecondBlast).blasts > 0,
		func() -> void: check((_battle.god as GodSecondBlast).blasts > 0, "巴德爾：再爆炸一次")
	)
	await _showcase(
		"mg_blizzard",
		"13_mg_skadi",
		func() -> bool:
			_finish_slowed()
			return (_battle.god as GodShatter).shatters > 0,
		func() -> void: check((_battle.god as GodShatter).shatters > 0, "絲卡蒂：被減速的怪碎裂")
	)
	await _showcase(
		"mg_frost_nova",
		"14_mg_ymir",
		func() -> bool: return (_battle.god as GodPulse).pulses_done > 0,
		func() -> void: check((_battle.god as GodPulse).pulses_done > 0, "尤彌爾之息：新星脈動")
	)
	await _showcase(
		"mg_einherjar_bolts",
		"15_mg_odin",
		func() -> bool: return _battle.projectiles.count >= 7,
		func() -> void: check_equal(_skill("mg_einherjar_bolts").count(), 7, "奧丁：英靈彈 7 發"),
		_outer_dummies,
		FLIGHT_DELAY
	)
	await _showcase(
		"mg_thunderstorm",
		"16_mg_thor",
		func() -> bool: return (_battle.god as GodChain).chains > 0,
		func() -> void: check((_battle.god as GodChain).chains > 0, "索爾：落雷連鎖")
	)
	_battle.run.hp = _battle.run.max_hp * 0.5
	await _showcase(
		"mg_chain_lightning",
		"17_mg_freyja",
		func() -> bool: return (_battle.god as GodKillHeal).healed > 0.0,
		func() -> void: check((_battle.god as GodKillHeal).healed > 0.0, "芙蕾雅：連鎖擊殺回復 HP"),
		_fragile
	)


## 一段展示：skill_id 空字串 = 普攻的神祇。spawn 預設在周圍放兩圈打不死的假人；
## delay：效果出現後再等一下才截圖（投射物飛開）。
func _showcase(
	skill_id: String,
	shot: String,
	done: Callable,
	verify: Callable,
	spawn: Callable = _dummies,
	delay: float = 0.0
) -> void:
	for owned: SkillInstance in _battle.skills.skills.duplicate():
		_battle.skills.remove_skill(_battle, owned.id)
	_battle.enemies.clear()
	await wait_seconds(0.8)
	var basic: Dictionary = GameData.get_skill(_battle.attack.id)
	var data: Dictionary = basic if skill_id.is_empty() else GameData.get_skill(skill_id)
	var god_id: String = str(data.get("god", ""))
	if not skill_id.is_empty():
		_battle.learn_skill(data)
	if not check(_battle.add_god(god_id), "掛上 %s" % god_id):
		return
	# 提爾精煉到上限（爆擊率 +50%），截圖時比較快等到實際的爆擊。
	if god_id == "god_tyr":
		_battle.god.refine = int(GameData.get_balance_section("gods")["max_refine"])
	spawn.call()
	var waited: float = 0.0
	while waited < WAIT_LIMIT and not bool(done.call()):
		await wait_frames(1)
		waited += get_process_delta_time()
	check(bool(done.call()), "%s 的效果出現（%.1f 秒）" % [god_id, waited])
	if delay > 0.0:
		await wait_seconds(delay)
	await wait_frames(1)
	await screenshot(shot)
	await wait_frames(SETTLE_FRAMES)
	verify.call()


## 這一步有狂擊實際爆擊的一下（金色放大的數字）。
func _bash_crit() -> bool:
	var hits: HitLog = _battle.hits
	for k: int in hits.size():
		if hits.sources[k] == "sw_bash" and hits.crits[k] != 0:
			return true
	return false


func _skill(skill_id: String) -> SkillInstance:
	return _battle.skills.get_skill(skill_id)


func _damage(skill_id: String) -> float:
	return float(_battle.run.damage_by_source.get(skill_id, 0.0))


func _ground_ticks() -> int:
	return (_battle.god as GodBurningGround).ticks


func _dummies() -> void:
	var brute: int = _battle.enemies.type_index_of("mob_test_brute")
	for ring: int in 2:
		for k: int in 8:
			var at: Vector2 = (
				_player() + Vector2.from_angle(TAU * (k + 0.5 * ring) / 8.0) * (2.2 + ring * 2.6)
			)
			var index: int = _battle.enemies.spawn(brute, at)
			_battle.enemies.statuses.apply_stun(index, brute, 999.0)
			_battle.enemies.hp[index] = DUMMY_HP


## 只放外圈（洛基：內圈的假人會擋住環繞的小火球；劍氣、英靈彈：一出手就打到內圈而消失）。
func _outer_dummies() -> void:
	var brute: int = _battle.enemies.type_index_of("mob_test_brute")
	for k: int in 8:
		var index: int = _battle.enemies.spawn(
			brute, _player() + Vector2.from_angle(TAU * k / 8.0) * 4.6
		)
		_battle.enemies.statuses.apply_stun(index, brute, 999.0)
		_battle.enemies.hp[index] = DUMMY_HP


## 會走過來出手的怪（海姆達爾）。
func _walkers() -> void:
	var grunt: int = _battle.enemies.type_index_of("mob_test_grunt")
	for k: int in 6:
		var index: int = _battle.enemies.spawn(
			grunt, _player() + Vector2.from_angle(TAU * k / 6.0) * 3.5
		)
		_battle.enemies.hp[index] = DUMMY_HP


## 貼身、打得比較重的怪（馬格尼：霸體加了護甲之後，每一下仍然至少扣 1 HP，其中一半轉為護盾）。
func _heavy_walkers() -> void:
	var brute: int = _battle.enemies.type_index_of("mob_test_brute")
	for k: int in 6:
		var index: int = _battle.enemies.spawn(
			brute, _player() + Vector2.from_angle(TAU * k / 6.0) * 2.2
		)
		_battle.enemies.hp[index] = DUMMY_HP


## 從圈外走過來的怪（穆斯貝爾之子：半徑 3 的圈，從 7 走過來時火牆已經詠唱完）。
func _far_walkers() -> void:
	var grunt: int = _battle.enemies.type_index_of("mob_test_grunt")
	for k: int in 8:
		var index: int = _battle.enemies.spawn(
			grunt, _player() + Vector2.from_angle(TAU * (k + 0.5) / 8.0) * 7.0
		)
		_battle.enemies.hp[index] = DUMMY_HP


## 離玩家最近的活怪的距離。
func _nearest_enemy() -> float:
	var nearest: float = INF
	for index: int in _battle.enemies.count:
		if _battle.enemies.is_alive(index):
			nearest = minf(nearest, _battle.enemies.positions[index].distance_to(_player()))
	return nearest


func _verify_magni() -> void:
	check((_battle.god as GodShield).granted > 0.0, "馬格尼：霸體期間受到的傷害轉為護盾")
	check(
		_arena.hud.hp_label.text.contains(
			tr("UI_HUD_HP_SHIELD").get_slice("（", 1).get_slice(" ", 0)
		),
		"HP 文字顯示護盾（%s）" % _arena.hud.hp_label.text
	)


func _verify_muspel() -> void:
	check_equal(_battle.walls.count(), 8, "穆斯貝爾之子：八段火牆圍成一圈")
	check(_nearest_enemy() > 2.0, "走過來的怪被擋在圈外（最近 %.2f）" % _nearest_enemy())


## 一打就死的怪（芙蕾雅）。
func _fragile() -> void:
	var grunt: int = _battle.enemies.type_index_of("mob_test_grunt")
	for k: int in 10:
		var at: Vector2 = _player() + Vector2.from_angle(TAU * k / 10.0) * (3.0 + (k % 3) * 1.5)
		var index: int = _battle.enemies.spawn(grunt, at)
		_battle.enemies.statuses.apply_stun(index, grunt, 999.0)
		_battle.enemies.hp[index] = 1.0


## 絲卡蒂：被暴風雪減速的假人 HP 降到 1，下一跳就打死（碎裂）。
func _finish_slowed() -> void:
	var enemies: EnemyManager = _battle.enemies
	for index: int in enemies.count:
		if enemies.is_alive(index) and enemies.statuses.speed_factor(index) < 1.0:
			enemies.hp[index] = minf(enemies.hp[index], 1.0)
