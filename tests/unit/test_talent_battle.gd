extends "res://tests/fixtures/baseline_test.gd"
## 天賦在戰鬥中的效果（07-talents.md 第 3、4 節）：沒有天賦時照舊用暫用的解鎖與被動、數值修正、
## 綠框解鎖卡池、武器限制（M1）、橫掃、技能的天賦詞條（M3）、命中效果加成（M4）、
## 普攻的冷卻點數與傷害、殘血與霸體期間的條件式修正（M2）、血怒、堅城、破陣。
## TalentLoadout.build 不檢查加點規則（規則在 test_talent_tree），所以這裡直接給配點。
## 劍士用正式的職業資料與初始裝備（單手劍 + 鳶盾）。

const SWORDSMAN: String = "swordsman"
const EPSILON: float = 0.0001
const OPEN_MAP: Dictionary = {
	"bounds": {"min": [-40.0, -40.0], "max": [40.0, 40.0]},
	"cell_size": 1.0,
	"spawn": [0.0, 0.0],
	"obstacles": [],
}

var _tree: TalentTree
var _battle: Battle


func before_each() -> void:
	super()
	_tree = TalentTree.from_game_data(SWORDSMAN)
	_battle = Battle.new(
		ArenaMap.from_layout(OPEN_MAP),
		GameData.get_class_data(SWORDSMAN),
		GameData.map_monsters("map_test_arena"),
		GameData.balance,
		Rng.new(11),
		GameData.skills
	)
	_battle.spawner.enabled = false


func _apply(allocation: Dictionary) -> void:
	_battle.apply_talents(
		TalentLoadout.build(
			_tree, allocation, _battle.stats.weapon_class, _battle.stats.has_shield
		),
		GameData.passives,
		_tree.low_hp_threshold
	)


## 沒有登入角色（沒有套用天賦）時照舊：卡池用 pre_talent_unlocked_skills、沒有被動。
func test_without_talents_keeps_pre_talent_unlocks() -> void:
	var expected: Array = GameData.get_class_data(SWORDSMAN)["pre_talent_unlocked_skills"]
	assert_eq(Array(_battle.draft_context().unlocked), expected)
	assert_null(_battle.talent_runtime)
	assert_eq(_battle.attack.cleave_ratio, 0.0)


## 有角色、0 點：卡池只剩基礎技能（綠框都沒學）。
func test_empty_talents_lock_green_skills() -> void:
	_apply({})
	assert_eq(_battle.draft_context().unlocked.size(), 0)
	_apply({"tal_sw_sword_wave": 1, "tal_sw_endure": 1})
	assert_eq(Array(_battle.draft_context().unlocked), ["sw_sword_wave", "sw_endure"], "S1.3-06 綠框")


func test_stat_modifiers() -> void:
	var atk_before: float = _battle.stats.atk()
	var equipment: float = _battle.stats.block.value_of(StatIds.EQUIPMENT_ATK)
	var hp_before: float = _battle.run.max_hp
	_apply({"tal_sw_edge": 5, "tal_sw_sturdy": 5, "tal_sw_iron_skin": 4})
	assert_almost_eq(_battle.stats.atk(), atk_before + equipment * 0.2, EPSILON, "武器攻擊力 +20%")
	assert_gt(_battle.run.max_hp, hp_before, "最大 HP +15%")
	assert_almost_eq(
		_battle.stats.block.total_of(StatIds.ARMOR, Modifier.Kind.FLAT),
		2.0 + 2.0 + _gear_armor(),
		EPSILON,
		"職業 2 + 鐵膚 4 級 2"
	)
	_apply({})
	assert_almost_eq(_battle.stats.atk(), atk_before, EPSILON, "重新套用時換掉之前的天賦")


## M1：單手劍才生效的節點；換成雙手劍時不生效，列在 inactive。
func test_weapon_restriction() -> void:
	var loadout: TalentLoadout = TalentLoadout.build(
		_tree, {"tal_sw_light_blade": 3, "tal_sw_shield_wall": 3}, "one_hand_sword", true
	)
	assert_eq(loadout.inactive.size(), 0)
	assert_eq(loadout.modifiers.size(), 3, "物理傷害、急速、減傷")
	var two_hand: TalentLoadout = TalentLoadout.build(
		_tree,
		{"tal_sw_light_blade": 3, "tal_sw_shield_wall": 3, "tal_sw_great_blade": 1},
		"two_hand_sword",
		false
	)
	assert_eq(Array(two_hand.inactive), ["tal_sw_light_blade", "tal_sw_shield_wall"])
	assert_eq(two_hand.modifiers.size(), 2, "巨劍之道的兩項")
	var no_shield: TalentLoadout = TalentLoadout.build(
		_tree, {"tal_sw_shield_slam": 1}, "two_hand_sword", false
	)
	assert_eq(no_shield.unlocked_skills.size(), 0, "沒持盾時盾牌猛擊不進卡池（R6）")


## 橫掃（SX-14）由天賦給（扇形 40°）。
func test_cleave() -> void:
	_apply({"tal_sw_swift_cut": 5, "tal_sw_cleave": 2})
	assert_almost_eq(_battle.attack.cleave_ratio, 0.6, EPSILON)
	assert_almost_eq(_battle.attack.cleave_half_arc, deg_to_rad(20.0), EPSILON)
	_apply({})
	assert_eq(_battle.attack.cleave_ratio, 0.0, "拿掉天賦就沒有橫掃")


## 普攻：迅斬（冷卻點數 20，併入普攻急速）、沉刃（傷害 +30%）。
func test_basic_attack_talents() -> void:
	var interval: float = _battle.basic_attack_interval()
	var haste: float = 100.0 * _battle.basic_attack_base_interval() / interval - 100.0
	var multiplier: float = _battle.attack.multiplier
	_apply({"tal_sw_swift_cut": 5, "tal_sw_heavy_edge": 5})
	assert_almost_eq(
		_battle.basic_attack_interval(),
		_battle.basic_attack_base_interval() * 100.0 / (100.0 + haste + 20.0),
		EPSILON
	)
	assert_almost_eq(_battle.attack.multiplier, multiplier * 1.3, EPSILON)


## M3：天賦詞條和強化卡相加但不算張數；學會前就套用的天賦在學會時生效。
func test_skill_affixes() -> void:
	_apply({"tal_sw_thousand_edges": 1, "tal_sw_unmoving": 3, "tal_sw_daunt": 2})
	var wave: SkillInstance = _battle.learn_skill(GameData.get_skill("sw_sword_wave"))
	var base_count: int = int(GameData.get_skill("sw_sword_wave")["params"].get("count", 1))
	assert_eq(wave.count(), base_count + 1, "千刃：數量 +1")
	assert_false(_battle.affix_stacks.has("sw_sword_wave"), "不算升級卡的張數")
	var endure: SkillInstance = _battle.learn_skill(GameData.get_skill("sw_endure"))
	assert_almost_eq(endure.duration(), 6.0 * 1.45, EPSILON, "不動如山 3 級：+45%")
	var provoke: SkillInstance = _battle.learn_skill(GameData.get_skill("sw_provoke"))
	assert_almost_eq(provoke.area(), 6.0 * 1.3, EPSILON, "威懾 2 級：+30%")
	assert_true(SkillTooltip.talent_text(_battle.stats, provoke.talent_affixes).contains("30%"))


## M4：震骨給狂擊加上暈眩；挑釁號令提高挑釁的易傷。原本的技能資料不變。
func test_on_hit_bonuses() -> void:
	_apply({"tal_sw_bone_shaker": 3, "tal_sw_provoke_call": 3})
	var bash: SkillInstance = _battle.learn_skill(GameData.get_skill("sw_bash"))
	var stun: Dictionary = _find_status(bash.on_hit(), "stun")
	assert_almost_eq(float(stun.get("duration", 0.0)), 0.9, EPSILON)
	var provoke: SkillInstance = _battle.learn_skill(GameData.get_skill("sw_provoke"))
	var vulnerable: Dictionary = _find_status(provoke.on_hit(), "vulnerable")
	assert_almost_eq(float(vulnerable.get("amount", 0.0)), 0.4, EPSILON, "25% + 15%")
	assert_true(_find_status(GameData.get_skill("sw_bash").get("on_hit", []), "stun").is_empty())
	var original: Dictionary = _find_status(
		GameData.get_skill("sw_provoke")["on_hit"], "vulnerable"
	)
	assert_almost_eq(float(original["amount"]), 0.25, EPSILON, "原本的資料不變")


## M2：背水在 HP 低於 50% 時才加上。
func test_low_hp_condition() -> void:
	_apply({"tal_sw_back_to_wall": 3, "tal_sw_drink_blood": 3})
	var haste: float = _battle.stats.haste()
	_battle.run.hp = _battle.run.max_hp * 0.6
	_battle.talent_runtime.step(_battle)
	assert_almost_eq(_battle.stats.haste(), haste, EPSILON, "60% 沒有")
	_battle.run.hp = _battle.run.max_hp * 0.4
	_battle.talent_runtime.step(_battle)
	assert_almost_eq(_battle.stats.haste(), haste + 18.0, EPSILON, "40%：急速 +18")
	assert_almost_eq(_battle.stats.bonus(StatIds.LIFESTEAL), 0.03, EPSILON, "飲血 3 級（WP6A.9）")
	_battle.run.hp = _battle.run.max_hp
	_battle.talent_runtime.step(_battle)
	assert_almost_eq(_battle.stats.haste(), haste, EPSILON, "回血後移除")


## M2：堅壁只在霸體生效中加減傷。
func test_endure_condition() -> void:
	_apply({"tal_sw_stone_wall": 2})
	var endure: SkillInstance = _battle.learn_skill(GameData.get_skill("sw_endure"))
	var base: float = _battle.stats.damage_reduction()
	_battle.talent_runtime.step(_battle)
	assert_almost_eq(_battle.stats.damage_reduction(), base, EPSILON)
	endure.behavior.fire(_battle, endure, EnemyManager.NONE, Vector2.ZERO)
	_battle.talent_runtime.step(_battle)
	assert_almost_eq(
		_battle.stats.damage_reduction(), base + 0.15 + 0.10, EPSILON, "霸體 15% + 堅壁 10%"
	)


## 血怒（K2）：HP 每少 10% 一份，最多 9 份。
func test_blood_rage() -> void:
	var rage: Dictionary = {"step": 0.1, "max_steps": 9}
	assert_eq(TalentRuntime.rage_steps_for(rage, 1.0), 0)
	assert_eq(TalentRuntime.rage_steps_for(rage, 0.9), 1, "剛好少 10%")
	assert_eq(TalentRuntime.rage_steps_for(rage, 0.85), 1)
	assert_eq(TalentRuntime.rage_steps_for(rage, 0.05), 9, "最多 9 份")
	_apply({"tal_sw_blood_rage": 1})
	var haste: float = _battle.stats.haste()
	_battle.run.hp = _battle.run.max_hp * 0.25
	_battle.talent_runtime.step(_battle)
	assert_almost_eq(_battle.stats.haste(), haste + 21.0, EPSILON, "少 75% = 7 份")
	assert_almost_eq(
		_battle.stats.block.total_of(StatIds.DAMAGE_BONUS, Modifier.Kind.FLAT), 0.21, EPSILON
	)


## 堅城（K4）：傷害 + 護甲 × 3.5%。
func test_citadel() -> void:
	_apply({"tal_sw_citadel": 1})
	_battle.talent_runtime.step(_battle)
	assert_almost_eq(
		_battle.stats.block.total_of(StatIds.DAMAGE_BONUS, Modifier.Kind.FLAT),
		_battle.stats.armor() * 0.035,
		EPSILON
	)


## 堅城（K4，M-51.2）：揮砍主目標另加 護甲 × 18（第 3.2 節）；沒有堅城時 0。
func test_citadel_basic_armor_power() -> void:
	_battle.talent_runtime = null
	assert_eq(_battle.attack.armor_power, 0.0, "沒有堅城")
	_apply({"tal_sw_citadel": 1})
	_battle.stats.block.add_modifier(
		Modifier.flat(StatIds.ARMOR, 4.0, "test", Modifier.SourceKind.BUFF)
	)
	_battle.talent_runtime.step(_battle)
	var armor: float = _battle.stats.armor()
	assert_gt(armor, 0.0)
	assert_almost_eq(_battle.attack.armor_power, armor * 18.0, EPSILON, "護甲 × 18")
	var enemy: int = _battle.enemies.spawn(
		_battle.enemies.type_index_of("mob_test_brute"), Vector2(1.5, 0.0)
	)
	# 不爆擊：這一下的傷害 = (ATK × 倍率 + 護甲 × 18) × (1 + 傷害加成) × 本局等級倍率。
	_battle.stats.block.add_modifier(
		Modifier.flat(StatIds.CRIT_BONUS, -10.0, "test", Modifier.SourceKind.BUFF)
	)
	var attack: BasicAttack = _battle.attack
	var expected: float = (
		(_battle.stats.base_power(attack.scaling) * attack.multiplier + armor * 18.0)
		* (1.0 + _battle.stats.damage_bonus(attack.scaling))
		* _battle.run.damage_multiplier()
	)
	_battle.enemies.grid.rebuild(_battle.enemies.positions, _battle.enemies.count)
	attack.step(
		0.0,
		Vector2.ZERO,
		_battle.motor.radius,
		_battle.calculator,
		_battle.enemies,
		_battle.projectiles,
		_battle.hits
	)
	assert_gte(_battle.hits.size(), 1, "揮到了")
	assert_eq(_battle.hits.indices[0], enemy)
	assert_almost_eq(_battle.hits.base_amounts[0], expected, 0.01, "揮砍帶上護甲 × 18")


## 破陣（K1）：每施放 4 次，第 5 次必定爆擊、範圍 +50%；發動後清除。
func test_break_formation() -> void:
	_apply({"tal_sw_break_formation": 1})
	var burst: SkillInstance = _battle.learn_skill(GameData.get_skill("sw_flame_burst"))
	var area: float = burst.area_multiplier()
	for k: int in 4:
		_battle.talent_runtime.before_release(burst)
		assert_false(burst.forced_crit, "第 %d 次" % (k + 1))
	_battle.talent_runtime.before_release(burst)
	assert_true(burst.forced_crit, "第 5 次")
	assert_eq(burst.crit_bonus(), 1.0)
	assert_almost_eq(burst.area_multiplier(), area + 0.5, EPSILON)
	_battle.talent_runtime.before_release(burst)
	assert_eq(_battle.talent_runtime.casts_since_burst, 1, "重新計數")


## 整合：實際施放時（SkillCaster._release）旗標在發動後清除。
func test_break_formation_clears_after_release() -> void:
	_apply({"tal_sw_break_formation": 1})
	var burst: SkillInstance = _battle.learn_skill(GameData.get_skill("sw_flame_burst"))
	var enemy: int = _battle.enemies.spawn(
		_battle.enemies.type_index_of("mob_test_brute"), Vector2(1.5, 0.0)
	)
	_battle.enemies.statuses.apply_stun(enemy, _battle.enemies.types[enemy], 999.0)
	_battle.player_damage_enabled = false
	for k: int in 600:
		_battle.step(1.0 / 60.0, ViewFrame.from_rect(Rect2(-24.0, -14.0, 48.0, 28.0)))
	assert_gte(burst.cast_count, 1)
	assert_false(burst.forced_crit)
	assert_eq(burst.burst_area, 0.0)


func _gear_armor() -> float:
	var total: float = 0.0
	for modifier: Modifier in _battle.stats.block.modifiers_of(StatIds.ARMOR):
		if modifier.source_id.begins_with(GearItem.SOURCE_PREFIX):
			total += modifier.value
	return total


static func _find_status(list: Variant, status: String) -> Dictionary:
	if list is Array:
		for entry: Variant in list:
			if entry is Dictionary and str((entry as Dictionary).get("status", "")) == status:
				return entry
	return {}


## 遠征套用角色（Arena.apply_character）：天賦跟著角色檔；不合法的配點整個重置。
func test_character_applies_talents() -> void:
	var hero: Dictionary = _character(SWORDSMAN, 3, {"tal_sw_sword_wave": 1, "tal_sw_endure": 1})
	assert_true(Arena.apply_character(_battle, hero, {}))
	assert_eq(Array(_battle.draft_context().unlocked), ["sw_sword_wave", "sw_endure"])
	assert_not_null(_battle.talent_runtime)
	var broken: Dictionary = _character(SWORDSMAN, 1, {"tal_sw_sword_wave": 1, "tal_sw_endure": 1})
	assert_true(Arena.apply_character(_battle, broken, {}))
	assert_eq(TalentTree.talents_of(broken), {}, "Job Lv.1 只有 1 點：整個重置")
	assert_eq(_battle.draft_context().unlocked.size(), 0)


## 魔法師有天賦資料之後：有角色時卡池同樣由綠框決定，天賦頁不再是佔位。
func test_mage_uses_talents() -> void:
	var mage_data: Dictionary = GameData.get_class_data("mage")
	var mage: Battle = Battle.new(
		ArenaMap.from_layout(OPEN_MAP),
		mage_data,
		GameData.map_monsters("map_test_arena"),
		GameData.balance,
		Rng.new(11),
		GameData.skills
	)
	assert_true(Arena.apply_character(mage, _character("mage", 5, {}), {}))
	assert_eq(mage.draft_context().unlocked.size(), 0, "0 點：只剩基礎技能")
	assert_not_null(mage.talent_runtime)
	assert_true(Arena.apply_character(mage, _character("mage", 5, {"tal_mg_fire_ball": 1}), {}))
	assert_eq(Array(mage.draft_context().unlocked), ["mg_fire_ball"])
	var panel: CharacterPanel = CharacterPanel.new()
	add_child_autofree(panel)
	panel.open(_character("mage", 5, {}))
	panel.select_tab(CharacterPanel.TAB_JOB)
	assert_true(panel.talent_page.visible and not panel.placeholder_page.visible, "魔法師有天賦頁")


static func _character(class_id: String, job_level: int, talents: Dictionary) -> Dictionary:
	return {
		"name": "天賦測試",
		"class_id": class_id,
		"base_level": 1,
		"job_level": job_level,
		"attributes": {},
		"talents": talents.duplicate(),
	}
