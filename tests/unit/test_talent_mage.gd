extends "res://tests/fixtures/baseline_test.gd"
## 魔法師天賦在戰鬥中的效果（07-talents.md 第 7 節）：數值修正、武器限制（法杖、符文書）、
## 命中效果加成（M4，含「原本沒有凍結的暴風雪追加一筆」與負的緩速倍率）、技能的天賦詞條（M3）、
## 貫穿魔彈、依目標狀態的增傷（M5）、碎冰（K6）、奧能過載（K7）、燎原（K5）。
## TalentLoadout.build 不檢查加點規則（規則在 test_talent_tree），所以這裡直接給配點。

const MAGE: String = "mage"
const EPSILON: float = 0.0001
const OPEN_MAP: Dictionary = {
	"bounds": {"min": [-40.0, -40.0], "max": [40.0, 40.0]},
	"cell_size": 1.0,
	"spawn": [0.0, 0.0],
	"obstacles": [],
}
const BRUTE: String = "mob_test_brute"

var _tree: TalentTree
var _battle: Battle


func before_each() -> void:
	super()
	_tree = TalentTree.from_game_data(MAGE)
	_battle = Battle.new(
		ArenaMap.from_layout(OPEN_MAP),
		GameData.get_class_data(MAGE),
		GameData.map_monsters("map_test_arena"),
		GameData.balance,
		Rng.new(11),
		GameData.skills
	)
	_battle.spawner.enabled = false


func _apply(allocation: Dictionary, weapon: String = "") -> TalentLoadout:
	var loadout: TalentLoadout = TalentLoadout.build(
		_tree,
		allocation,
		_battle.stats.weapon_class if weapon.is_empty() else weapon,
		_battle.stats.has_shield
	)
	_battle.apply_talents(loadout, GameData.passives, _tree.low_hp_threshold)
	return loadout


## 一隻不會死的怪（HP 很大），放在 position。
func _dummy(position: Vector2) -> int:
	var index: int = _battle.enemies.spawn(_battle.enemies.type_index_of(BRUTE), position)
	_battle.enemies.hp[index] = 1.0e9
	_battle.enemies.grid.rebuild(_battle.enemies.positions, _battle.enemies.count)
	return index


func _strike(index: int, amount: float, damage_type: int = HitLog.TYPE_MAGIC) -> float:
	_battle.hits.strike(_battle.enemies, index, amount, "test", false, damage_type)
	return _battle.hits.amounts[_battle.hits.size() - 1]


func test_stat_modifiers() -> void:
	var magic: float = _battle.stats.bonus(StatIds.MAGICAL_DAMAGE_BONUS)
	var cast: float = _battle.stats.bonus(StatIds.CAST_SPEED)
	var haste: float = _battle.stats.haste()
	var double_cast: float = _battle.stats.double_cast_rate()
	_apply(
		{
			"tal_mg_ember_heart": 5,
			"tal_mg_focus": 5,
			"tal_mg_quick_mind": 3,
			"tal_mg_twin_chant": 3,
			"tal_mg_arcane_sigil": 3,
		}
	)
	assert_almost_eq(
		_battle.stats.bonus(StatIds.MAGICAL_DAMAGE_BONUS), magic + 0.15 + 0.12, EPSILON
	)
	assert_almost_eq(_battle.stats.bonus(StatIds.CAST_SPEED), cast + 20.0, EPSILON)
	assert_almost_eq(_battle.stats.haste(), haste + 12.0, EPSILON)
	assert_almost_eq(_battle.stats.double_cast_rate(), double_cast + 0.09, EPSILON)


## M1：起手是橡木杖（法杖），法杖之道生效；武器類別不是法杖時「未生效」（魔法師只剩法杖，M-02，
## 這裡直接給別的類別來測限制本身）。
func test_weapon_restriction() -> void:
	assert_eq(_battle.stats.weapon_class, "staff")
	var area: float = _battle.stats.bonus(StatIds.AREA_BONUS)
	var with_staff: TalentLoadout = _apply({"tal_mg_staff_way": 3})
	assert_eq(Array(with_staff.inactive), [])
	assert_almost_eq(_battle.stats.bonus(StatIds.AREA_BONUS), area + 0.09, EPSILON, "範圍 +9%")
	var other: TalentLoadout = _apply({"tal_mg_staff_way": 3}, "one_hand_sword")
	assert_eq(Array(other.inactive), ["tal_mg_staff_way"])
	assert_almost_eq(_battle.stats.bonus(StatIds.AREA_BONUS), area, EPSILON, "不生效")


## M4：命中效果加成。凍結機率只加在冰矢原本的 chance 上；冰霜新星原本必定凍結，不會多出 chance。
## 持續傷害的 multiplier、duration 是加在 statuses.dots 上的量（技能自己沒寫，只有天賦加的部分）。
func test_on_hit_bonuses() -> void:
	_apply(
		{
			"tal_mg_kindle": 3,
			"tal_mg_blast": 3,
			"tal_mg_lingering_fire": 3,
			"tal_mg_bone_freeze": 3,
			"tal_mg_deep_cold": 3,
			"tal_mg_biting_cold": 3,
			"tal_mg_bitter_frost": 3,
		}
	)
	var bolt: SkillInstance = _battle.learn_skill(GameData.get_skill("mg_fire_bolt"))
	var burn: Dictionary = _find(bolt.on_hit(), "burn")
	assert_almost_eq(float(burn["multiplier"]), 0.3, EPSILON, "引燃 +0.3")
	assert_almost_eq(float(burn["duration"]), 1.5, EPSILON, "餘火 +1.5")
	var ball: SkillInstance = _battle.learn_skill(GameData.get_skill("mg_fire_ball"))
	assert_almost_eq(float(_find(ball.on_hit(), "explode")["radius"]), 3.4, EPSILON, "爆裂")
	assert_almost_eq(float(_find(ball.on_hit(), "burn")["duration"]), 1.5, EPSILON)
	var wall: SkillInstance = _battle.learn_skill(GameData.get_skill("mg_fire_wall"))
	assert_almost_eq(float(_find(wall.on_hit(), "burn")["duration"]), 1.5, EPSILON)
	var orbit: SkillInstance = _battle.learn_skill(GameData.get_skill("mg_fire_orbit"))
	assert_almost_eq(float(_find(orbit.on_hit(), "burn")["duration"]), 1.5, EPSILON)
	# 技能欄只有 4 格：冰系換一場新的戰鬥（同樣的配點）。
	before_each()
	_apply(
		{
			"tal_mg_bone_freeze": 3,
			"tal_mg_deep_cold": 3,
			"tal_mg_biting_cold": 3,
			"tal_mg_bitter_frost": 3,
		}
	)
	var frost: SkillInstance = _battle.learn_skill(GameData.get_skill("mg_frost_bolt"))
	assert_almost_eq(float(_find(frost.on_hit(), "freeze")["chance"]), 0.3, EPSILON, "凍骨")
	assert_almost_eq(float(_find(frost.on_hit(), "slow")["duration"]), 3.5, EPSILON, "刺骨")
	assert_almost_eq(float(_find(frost.on_hit(), "slow")["factor"]), 0.45, EPSILON, "凜冽")
	var nova: SkillInstance = _battle.learn_skill(GameData.get_skill("mg_frost_nova"))
	var freeze: Dictionary = _find(nova.on_hit(), "freeze")
	assert_almost_eq(float(freeze["duration"]), 2.7, EPSILON, "極寒")
	assert_false(freeze.has("chance"), "冰霜新星仍然必定凍結")


## 冰封：暴風雪原本沒有凍結，追加一筆 {chance 0.08, duration 1.0}；凜冽讓緩速倍率 0.5 → 0.35。
func test_ice_lock_appends_freeze() -> void:
	_apply({"tal_mg_ice_lock": 1, "tal_mg_bitter_frost": 3})
	var blizzard: SkillInstance = _battle.learn_skill(GameData.get_skill("mg_blizzard"))
	var freeze: Dictionary = _find(blizzard.on_hit(), "freeze")
	assert_almost_eq(float(freeze.get("chance", 0.0)), 0.08, EPSILON)
	assert_almost_eq(float(freeze.get("duration", 0.0)), 1.0, EPSILON)
	assert_almost_eq(float(_find(blizzard.on_hit(), "slow")["factor"]), 0.35, EPSILON)
	assert_true(_find(GameData.get_skill("mg_blizzard")["on_hit"], "freeze").is_empty(), "原資料不變")


## M3：技能的天賦詞條（不算升級卡的張數）與魔力彈的冷卻點數。
func test_skill_affixes() -> void:
	_apply(
		{
			"tal_mg_twin_blast": 1,
			"tal_mg_host_array": 1,
			"tal_mg_arc": 3,
			"tal_mg_mana_echo": 5,
			"tal_mg_storm_field": 2,
		}
	)
	assert_eq(_battle.learn_skill(GameData.get_skill("mg_fire_ball")).count(), 2, "連爆")
	assert_eq(_battle.learn_skill(GameData.get_skill("mg_einherjar_bolts")).count(), 5)
	assert_eq(_battle.learn_skill(GameData.get_skill("mg_chain_lightning")).count(), 8, "電弧")
	var storm: SkillInstance = _battle.learn_skill(GameData.get_skill("mg_thunderstorm"))
	assert_almost_eq(storm.area_multiplier(), 1.2, EPSILON)
	assert_almost_eq(storm.duration(), storm.param("duration") * 1.2, EPSILON)
	assert_almost_eq(
		float(_battle.attack.talent_affixes.get(SkillInstance.AFFIX_COOLDOWN, 0.0)), 20.0, EPSILON
	)
	assert_false(_battle.affix_stacks.has("mg_fire_ball"), "不算升級卡的張數")


## 貫穿魔彈（SX-16）由奧術的一般框給，取代暫用的 pre_talent_passives。
func test_pierce_passive() -> void:
	_apply({})
	var base: float = _battle.attack.pierce_chance()
	_apply({"tal_mg_pierce": 2})
	assert_almost_eq(_battle.attack.pierce_chance(), base + 0.35, EPSILON)


## M5：依目標的狀態加傷害（直接命中），持續傷害不算。
func test_status_damage_bonus() -> void:
	_apply({"tal_mg_chill": 4, "tal_mg_crack_ice": 3, "tal_mg_molten_core": 3})
	var enemy: int = _dummy(Vector2(3.0, 0.0))
	var type_index: int = _battle.enemies.types[enemy]
	var statuses: EnemyStatuses = _battle.enemies.statuses
	assert_almost_eq(_strike(enemy, 100.0), 100.0, EPSILON, "沒有狀態")
	statuses.apply_slow(enemy, type_index, 0.5, 5.0)
	assert_almost_eq(_strike(enemy, 100.0), 116.0, EPSILON, "緩速：寒意 16%（上限 4）")
	statuses.apply_freeze(enemy, type_index, 5.0)
	assert_almost_eq(_strike(enemy, 100.0), 140.0, EPSILON, "凍結：寒意 16% + 裂冰 24%")
	statuses.apply_dot(enemy, EnemyStatuses.Dot.BURN, 1.0, 5.0, "test")
	assert_almost_eq(_strike(enemy, 100.0), 152.0, EPSILON, "再加燃燒：熔心 12%")
	assert_almost_eq(_strike(enemy, 100.0, HitLog.TYPE_DOT), 100.0, EPSILON, "持續傷害不算")


## 碎冰（K6）：對凍結中的怪，沒爆擊的直接命中改成爆擊（倍率含必爆的溢位爆傷）。
func test_shatter() -> void:
	_apply({"tal_mg_shatter": 1})
	# 必爆多算 1.0：面板爆擊率的部分溢位成爆傷（M-51.1）。
	var crit: float = Formulas.crit_damage_with_overflow(
		_battle.stats.crit_damage(),
		_battle.stats.raw_crit_rate() + 1.0,
		_battle.stats.crit_overflow_ratio
	)
	var enemy: int = _dummy(Vector2(3.0, 0.0))
	assert_almost_eq(_strike(enemy, 100.0), 100.0, EPSILON, "沒凍結")
	assert_eq(_battle.hits.crits[_battle.hits.size() - 1], 0)
	_battle.enemies.statuses.apply_freeze(enemy, _battle.enemies.types[enemy], 5.0)
	assert_almost_eq(_strike(enemy, 100.0), 100.0 * crit, EPSILON, "凍結中必定爆擊")
	assert_eq(_battle.hits.crits[_battle.hits.size() - 1], 1)
	assert_almost_eq(_strike(enemy, 100.0, HitLog.TYPE_DOT), 100.0, EPSILON, "持續傷害不算")
	_apply({})
	assert_almost_eq(_strike(enemy, 100.0), 100.0, EPSILON, "拿掉金框")


## 奧能過載（K7）：施放後其他技能的剩餘冷卻 −0.5 秒（不低於 0，自己不算）。
func test_overload() -> void:
	_apply({"tal_mg_overload": 1})
	var ball: SkillInstance = _battle.learn_skill(GameData.get_skill("mg_fire_ball"))
	var nova: SkillInstance = _battle.learn_skill(GameData.get_skill("mg_frost_nova"))
	var wall: SkillInstance = _battle.learn_skill(GameData.get_skill("mg_fire_wall"))
	ball.cooldown_remaining = 3.0
	nova.cooldown_remaining = 2.0
	wall.cooldown_remaining = 0.2
	_battle.talent_runtime.after_release(_battle, ball)
	assert_almost_eq(ball.cooldown_remaining, 3.0, EPSILON, "自己不算")
	assert_almost_eq(nova.cooldown_remaining, 1.5, EPSILON)
	assert_almost_eq(wall.cooldown_remaining, 0.0, EPSILON, "不低於 0")
	assert_eq(_battle.talent_runtime.overload_triggers, 1)


## 整合：實際施放時（SkillCaster._release）觸發奧能過載。
func test_overload_on_release() -> void:
	_apply({"tal_mg_overload": 1})
	var bolt: SkillInstance = _battle.learn_skill(GameData.get_skill("mg_fire_bolt"))
	var enemy: int = _dummy(Vector2(3.0, 0.0))
	_battle.enemies.statuses.apply_stun(enemy, _battle.enemies.types[enemy], 999.0)
	_battle.player_damage_enabled = false
	for k: int in 300:
		_battle.step(1.0 / 60.0, ViewFrame.from_rect(Rect2(-24.0, -14.0, 48.0, 28.0)))
	assert_gte(bolt.cast_count, 1)
	assert_gte(_battle.talent_runtime.overload_triggers, bolt.cast_count)


## 奧能過載的內置冷卻（M-51.3）：觸發後 0.8 秒內再施放不觸發，到了才再觸發（本局時間）。
func test_overload_internal_cooldown() -> void:
	_apply({"tal_mg_overload": 1})
	var ball: SkillInstance = _battle.learn_skill(GameData.get_skill("mg_fire_ball"))
	var nova: SkillInstance = _battle.learn_skill(GameData.get_skill("mg_frost_nova"))
	nova.cooldown_remaining = 5.0
	_battle.talent_runtime.after_release(_battle, ball)
	assert_almost_eq(nova.cooldown_remaining, 4.5, EPSILON, "第一次觸發")
	_battle.run.elapsed += 0.79
	_battle.talent_runtime.after_release(_battle, ball)
	assert_almost_eq(nova.cooldown_remaining, 4.5, EPSILON, "0.79 秒內不觸發")
	assert_eq(_battle.talent_runtime.overload_triggers, 1)
	_battle.run.elapsed += 0.01
	_battle.talent_runtime.after_release(_battle, ball)
	assert_almost_eq(nova.cooldown_remaining, 4.0, EPSILON, "滿 0.8 秒再觸發")
	assert_eq(_battle.talent_runtime.overload_triggers, 2)


## 碎冰、裂冰（M-44 第 3 點④）：凍傷 ≥ 5 層視同凍結（沒有真的凍住）；4 層不算，凍傷到期也不算。
func test_shatter_on_deep_frostbite() -> void:
	_apply({"tal_mg_shatter": 1, "tal_mg_crack_ice": 3})
	var crit: float = Formulas.crit_damage_with_overflow(
		_battle.stats.crit_damage(),
		_battle.stats.raw_crit_rate() + 1.0,
		_battle.stats.crit_overflow_ratio
	)
	var statuses: EnemyStatuses = _battle.enemies.statuses
	assert_eq(statuses.frostbite_frozen_stacks, 5, "資料：凍傷 5 層")
	var enemy: int = _dummy(Vector2(3.0, 0.0))
	statuses.apply_dot(enemy, EnemyStatuses.Dot.FROSTBITE, 1.0, 3.0, "test", 0, 4)
	assert_almost_eq(_strike(enemy, 100.0), 100.0, EPSILON, "4 層：不算")
	assert_eq(_battle.hits.crits[_battle.hits.size() - 1], 0)
	statuses.apply_dot(enemy, EnemyStatuses.Dot.FROSTBITE, 1.0, 3.0, "test")
	assert_eq(statuses.freeze_remaining[enemy], 0.0, "沒有真的凍住")
	assert_almost_eq(_strike(enemy, 100.0), 100.0 * crit * 1.24, EPSILON, "5 層：必爆 × 裂冰 24%")
	assert_eq(_battle.hits.crits[_battle.hits.size() - 1], 1)
	var slot: int = enemy * EnemyStatuses.DOT_KINDS + EnemyStatuses.Dot.FROSTBITE
	statuses.dot_remaining[slot] = 0.0
	assert_almost_eq(_strike(enemy, 100.0), 100.0, EPSILON, "凍傷到期：不算")


## 燎原（K5）：燃燒中的怪死亡時，燃燒傳給半徑 2.5 內最近的 3 隻（看得到的）。
func test_wildfire() -> void:
	_apply({"tal_mg_wildfire": 1})
	var statuses: EnemyStatuses = _battle.enemies.statuses
	var dead: int = _dummy(Vector2(0.0, 5.0))
	var near: int = _dummy(Vector2(0.8, 5.0))
	var middle: int = _dummy(Vector2(-1.5, 5.0))
	var third: int = _dummy(Vector2(0.0, 7.3))
	var far: int = _dummy(Vector2(6.0, 5.0))
	statuses.apply_dot(dead, EnemyStatuses.Dot.BURN, 12.0, 3.0, "mg_fire_bolt", 0, 4)
	_battle.enemies.hp[dead] = 1.0
	_battle.hits.clear()
	_strike(dead, 100.0)
	assert_eq(_battle.hits.killed[0], 1)
	_battle.talent_runtime.after_hits(_battle, 0, _battle.hits.size())
	assert_eq(_battle.talent_runtime.wildfire_spreads, 3, "最近的 3 隻（classes.md §4.2）")
	for index: int in [near, middle, third]:
		var stacks: int = statuses.dot_stacks[
			index * EnemyStatuses.DOT_KINDS + EnemyStatuses.Dot.BURN
		]
		assert_eq(stacks, 4, "層數也傳過去")
	for index: int in [near, middle, third]:
		var slot: int = index * EnemyStatuses.DOT_KINDS + EnemyStatuses.Dot.BURN
		assert_almost_eq(statuses.dot_damage[slot], 12.0, EPSILON)
		assert_almost_eq(statuses.dot_remaining[slot], 3.0, EPSILON)
		assert_eq(statuses.dot_source[slot], "mg_fire_bolt", "傷害仍記在原本的技能")
	var far_slot: int = far * EnemyStatuses.DOT_KINDS + EnemyStatuses.Dot.BURN
	assert_eq(statuses.dot_remaining[far_slot], 0.0, "範圍外的不燒")


## 沒有燃燒的怪死亡、或沒有金框時不傳。
func test_wildfire_needs_burn() -> void:
	_apply({"tal_mg_wildfire": 1})
	var dead: int = _dummy(Vector2(0.0, 5.0))
	_dummy(Vector2(0.8, 5.0))
	_battle.enemies.hp[dead] = 1.0
	_battle.hits.clear()
	_strike(dead, 100.0)
	_battle.talent_runtime.after_hits(_battle, 0, _battle.hits.size())
	assert_eq(_battle.talent_runtime.wildfire_spreads, 0)


static func _find(list: Variant, status: String) -> Dictionary:
	if list is Array:
		for entry: Variant in list:
			if entry is Dictionary and str((entry as Dictionary).get("status", "")) == status:
				return entry
	return {}


## 碎冰（K6）在命中時換成必爆的倍率，結果要和「擲骰時就多算 1.0 必爆」的 roll 相同：
## 沒擲中爆擊的、已經擲中爆擊的，面板爆擊率低於與高於 100% 各一次（M-51.1）。
func test_shatter_matches_forced_roll() -> void:
	for crit_bonus: float in [0.0, 0.3]:
		_battle.stats.block.remove_by_source("test_crit")
		_battle.stats.block.add_modifier(Modifier.flat(StatIds.CRIT_BONUS, crit_bonus, "test_crit"))
		_apply({"tal_mg_shatter": 1})
		var stats: CharacterStats = _battle.stats
		var raw: float = stats.raw_crit_rate()
		var ratio: float = stats.crit_overflow_ratio
		var forced: float = Formulas.crit_damage_with_overflow(
			stats.crit_damage(), raw + 1.0, ratio
		)
		var rolled: float = Formulas.crit_damage_with_overflow(stats.crit_damage(), raw, ratio)
		var enemy: int = _dummy(Vector2(3.0, float(_battle.enemies.count)))
		_battle.enemies.statuses.apply_freeze(enemy, _battle.enemies.types[enemy], 5.0)
		# 沒擲中爆擊：基礎 100 → 100 × 必爆倍率。
		assert_almost_eq(_strike(enemy, 100.0), 100.0 * forced, EPSILON, "沒擲中 %s" % crit_bonus)
		# 已經擲中爆擊：傳進來的是 100 × 擲中時的倍率 → 換成必爆倍率。
		_battle.hits.strike(_battle.enemies, enemy, 100.0 * rolled, "test", true, HitLog.TYPE_MAGIC)
		var amount: float = _battle.hits.amounts[_battle.hits.size() - 1]
		assert_almost_eq(amount, 100.0 * forced, EPSILON, "已擲中 %s" % crit_bonus)
		# 和真的帶必爆擲骰比（同樣的 MATK 與倍率）。
		var real: float = _battle.calculator.roll(CharacterStats.SCALING_MATK, 1.0, 1.0)
		var base: float = _battle.calculator.roll(CharacterStats.SCALING_MATK, 1.0, -9.0)
		assert_almost_eq(real / base, forced, EPSILON, "等於真的必爆 %s" % crit_bonus)
	_battle.stats.block.remove_by_source("test_crit")
