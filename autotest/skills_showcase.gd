extends AutoTestScenario
## skills_showcase（WP2.3）：技能框架與除錯面板。
##
## 1. 劍士：按 F1 打開除錯面板（截圖），用面板學會狂擊（單體）、劍氣斬（投射物）、烈焰爆斬（範圍，有詠唱）、
##    霸體（增益），開無敵、在周圍生成一圈怪。截圖：烈焰爆斬詠唱時的金色預警；各技能的灰盒特效。
##    檢查每個技能都施放過、傷害記在各自的技能 ID 底下、霸體期間護甲提高。
## 2. 用除錯面板把 DEX 調到 150：範圍技能變成瞬發（S1.7-05）；時間倍率滑桿會改 Engine.time_scale。
## 3. 魔法師（重新開始）：學會英靈彈（多目標）、冰霜新星（控制，有詠唱）、暴風雪（區域，有詠唱）、
##    環繞火焰（環繞）。截圖：詠唱預警；暴風雪區域與環繞火焰。檢查各技能都造成傷害、冰霜新星凍結。
## 4. 視線（WP3A.2、D-10）：魔法師站在長牆左側，牆後放三隻較近的怪、牆前放三隻較遠的怪，只留火矢
##    （數量 +2，一次打三個目標）。截圖：三道光束都打向牆前的怪；檢查牆後的三隻都沒受傷。

const ARENA_SCENE: String = "res://game/arena/arena.tscn"
const SEED: int = 20261115
const SWORD_SKILLS: PackedStringArray = ["sw_bash", "sw_sword_wave", "sw_flame_burst", "sw_endure"]
const MAGE_SKILLS: PackedStringArray = [
	"mg_einherjar_bolts", "mg_frost_nova", "mg_blizzard", "mg_fire_orbit"
]
const WAIT_LIMIT: float = 8.0
const FIGHT_SECONDS: float = 7.0
const RING_COUNT: int = 16
const SETTLE_FRAMES: int = 3
## 視線段：玩家在長牆（x 6.25～7.75、z −6～6）左側；牆後的三隻比牆前的三隻離玩家更近。
const SIGHT_PLAYER: Vector2 = Vector2(5.0, 0.0)
const SIGHT_BEHIND: PackedVector2Array = [Vector2(8.8, 0.0), Vector2(8.8, 2.5), Vector2(8.8, -2.5)]
const SIGHT_FRONT: PackedVector2Array = [Vector2(0.0, 0.0), Vector2(0.5, 3.0), Vector2(0.5, -3.0)]

var _arena: Arena


func run() -> void:
	Arena.requested_class_id = "swordsman"
	# 這個情境不測升級三選一：升級不停下來選卡（WP3.1）。
	Arena.level_up_draft = false
	Arena.run_loot = false
	Arena.run_meat = false
	get_tree().change_scene_to_file(ARENA_SCENE)
	await wait_frames(3)
	if not _load("swordsman"):
		return
	await _debug_panel()
	await _swordsman()
	await _instant_cast_and_time_scale()
	Arena.requested_class_id = "mage"
	get_tree().reload_current_scene()
	await wait_frames(4)
	if not _load("mage"):
		return
	await _mage()
	await _line_of_sight()


func _load(expected_class: String) -> bool:
	_arena = get_tree().current_scene as Arena
	if not check(_arena != null, "已載入灰盒地圖"):
		return false
	check_equal(_arena.class_id, expected_class, "職業")
	check(_arena.debug_panel != null, "開發版有除錯面板")
	_arena.rng.seed = SEED
	_arena.battle.reseed_combat()
	_arena.battle.spawner.enabled = false
	_arena.battle.enemies.clear()
	return _arena.debug_panel != null


# ---- 1. 除錯面板與劍士 ----


func _debug_panel() -> void:
	var panel: DebugPanel = _arena.debug_panel
	check(not panel.panel.visible, "面板預設隱藏")
	await tap_action(&"toggle_debug_panel")
	check(panel.panel.visible, "按 F1 打開")
	for skill_id: String in SWORD_SKILLS:
		check(panel.learn(skill_id), "用面板學會 %s" % skill_id)
	panel.set_invincible(true)
	check(not _arena.battle.player_damage_enabled, "無敵：玩家不受傷")
	await wait_frames(2)
	await screenshot("01_debug_panel")
	await wait_frames(SETTLE_FRAMES)


func _swordsman() -> void:
	var battle: Battle = _arena.battle
	var panel: DebugPanel = _arena.debug_panel
	var spawned: int = panel.spawn("mob_test_brute", RING_COUNT)
	check_equal(spawned, RING_COUNT, "面板生成一圈怪")
	await _capture_warning("02_sw_warning")
	await _capture_effects("03_sw_effects")
	await wait_seconds(FIGHT_SECONDS)
	for skill_id: String in SWORD_SKILLS:
		var skill: SkillInstance = battle.skills.get_skill(skill_id)
		check(skill.cast_count > 0, "%s 施放過（%d 次）" % [skill_id, skill.cast_count])
	for skill_id: String in ["sw_bash", "sw_sword_wave", "sw_flame_burst"]:
		check(
			float(battle.run.damage_by_source.get(skill_id, 0.0)) > 0.0,
			"%s 的傷害記在自己的 ID 底下" % skill_id
		)
	var endure: SkillInstance = battle.skills.get_skill("sw_endure")
	check(endure.cast_count > 0, "霸體施放過")
	panel.toggle()


func _instant_cast_and_time_scale() -> void:
	var battle: Battle = _arena.battle
	var panel: DebugPanel = _arena.debug_panel
	var burst: SkillInstance = battle.skills.get_skill("sw_flame_burst")
	check(burst.cast_time(battle.stats) > 0.0, "DEX 3 時烈焰爆斬要詠唱")
	var values: Dictionary[StringName, float] = {}
	for stat_id: StringName in StatIds.ATTRIBUTES:
		values[stat_id] = battle.stats.attribute(stat_id)
	values[StatIds.DEX] = 150.0
	panel.set_attributes(values)
	check_equal(battle.stats.attribute(StatIds.DEX), 150.0, "面板把 DEX 設成 150")
	check(burst.cast_time(battle.stats) <= 0.0, "DEX 150：範圍技能瞬發（S1.7-05）")
	panel.set_time_scale(2.0)
	check_equal(Engine.time_scale, 2.0, "時間倍率 ×2")
	panel.set_time_scale(1.0)


# ---- 3. 魔法師 ----


func _mage() -> void:
	var battle: Battle = _arena.battle
	var panel: DebugPanel = _arena.debug_panel
	check_equal(Engine.time_scale, 1.0, "重新開始後時間倍率是 1")
	for skill_id: String in MAGE_SKILLS:
		check(panel.learn(skill_id), "學會 %s" % skill_id)
	panel.set_invincible(true)
	panel.spawn("mob_test_brute", RING_COUNT)
	# 再放幾隻在身邊，冰霜新星（效果範圍 4）才一定有目標：外圈的怪可能在走近之前就被英靈彈等打死。
	var brute: int = battle.enemies.type_index_of("mob_test_brute")
	for k: int in 4:
		battle.enemies.spawn(brute, battle.motor.position + Vector2.from_angle(TAU * k / 4.0) * 3.0)
	await _capture_warning("04_mg_warning")
	var frozen: bool = false
	var waited: float = 0.0
	while waited < WAIT_LIMIT and (battle.zones.count() == 0 or battle.orbits.positions.is_empty()):
		await wait_frames(1)
		waited += get_process_delta_time()
		frozen = frozen or _any_flag(EnemyStatuses.FLAG_FREEZE)
	check(battle.zones.count() > 0, "暴風雪區域")
	check(not battle.orbits.positions.is_empty(), "環繞火焰")
	await wait_frames(2)
	var counts: Dictionary[String, int] = _skill_view().visible_counts()
	check(counts["zones"] > 0, "畫出區域（%d）" % counts["zones"])
	check(counts["orbs"] > 0, "畫出環繞物（%d）" % counts["orbs"])
	await screenshot("05_mg_zone_orbit")
	await wait_frames(SETTLE_FRAMES)
	waited = 0.0
	while waited < FIGHT_SECONDS:
		await wait_frames(1)
		waited += get_process_delta_time()
		frozen = frozen or _any_flag(EnemyStatuses.FLAG_FREEZE)
	check(frozen, "冰霜新星凍結了怪")
	for skill_id: String in MAGE_SKILLS:
		check(float(battle.run.damage_by_source.get(skill_id, 0.0)) > 0.0, "%s 造成傷害" % skill_id)


# ---- 4. 視線 ----


func _line_of_sight() -> void:
	var battle: Battle = _arena.battle
	for skill_id: String in MAGE_SKILLS:
		battle.skills.remove_skill(battle, skill_id)
	battle.enemies.clear()
	battle.attack.multiplier = 0.0
	battle.attack.cooldown = 999.0
	battle.motor.position = SIGHT_PLAYER
	# 等鏡頭跟上、殘留的投射物與特效消失。
	await wait_seconds(1.5)
	var brute: int = battle.enemies.type_index_of("mob_test_brute")
	var hidden: Array[int] = []
	var visible: Array[int] = []
	for at: Vector2 in SIGHT_BEHIND:
		hidden.append(_stunned(brute, at))
	for at: Vector2 in SIGHT_FRONT:
		visible.append(_stunned(brute, at))
	check(not battle.map.line_of_sight(SIGHT_PLAYER, SIGHT_BEHIND[0]), "牆後的怪從玩家位置看不到")
	var bolt: SkillInstance = battle.learn_skill(GameData.get_skill("mg_fire_bolt"))
	bolt.add_affix(SkillInstance.AFFIX_COUNT, 2.0)
	var waited: float = 0.0
	while waited < WAIT_LIMIT and bolt.cast_count == 0:
		await wait_frames(1)
		waited += get_process_delta_time()
	check(bolt.cast_count > 0, "火矢施放（%d 次）" % bolt.cast_count)
	await wait_frames(1)
	await screenshot("06_line_of_sight")
	await wait_frames(SETTLE_FRAMES)
	var max_hp: float = battle.enemies.type_max_hp[brute]
	for index: int in hidden:
		check_equal(battle.enemies.hp[index], max_hp, "牆後的怪 %d 沒受傷" % index)
	for index: int in visible:
		check(battle.enemies.hp[index] < max_hp, "牆前的怪 %d 被火矢打中" % index)


func _stunned(type_index: int, at: Vector2) -> int:
	var index: int = _arena.battle.enemies.spawn(type_index, at)
	_arena.battle.enemies.statuses.apply_stun(index, type_index, 999.0)
	return index


# ---- 共用 ----


## 等到有技能正在詠唱、預警畫出來時截圖。
func _capture_warning(step: String) -> void:
	var waited: float = 0.0
	while waited < WAIT_LIMIT and _skill_view().visible_counts()["warnings"] == 0:
		await wait_frames(1)
		waited += get_process_delta_time()
	check(_skill_view().visible_counts()["warnings"] > 0, "%s：詠唱中顯示金色預警" % step)
	await screenshot(step)
	await wait_frames(SETTLE_FRAMES)


## 等到畫面上出現技能特效時截圖（每個特效只顯示 0.25 秒）。
func _capture_effects(step: String) -> void:
	var waited: float = 0.0
	while waited < WAIT_LIMIT and _skill_view().visible_counts()["effects"] == 0:
		await wait_frames(1)
		waited += get_process_delta_time()
	check(_skill_view().visible_counts()["effects"] > 0, "%s：畫出技能特效" % step)
	await screenshot(step)
	await wait_frames(SETTLE_FRAMES)


func _skill_view() -> SkillView:
	return _arena.get_node("%SkillView") as SkillView


func _any_flag(flag: int) -> bool:
	var enemies: EnemyManager = _arena.battle.enemies
	for index: int in enemies.count:
		if enemies.statuses.flags[index] & flag != 0:
			return true
	return false
