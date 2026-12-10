extends "res://tests/fixtures/baseline_test.gd"
## 技能框架：SkillInstance 的有效數值與詞條、索敵優先（S1.4-09）、唯一識別碼與鎖定、
## 施放流程（冷卻、自動施放、詠唱與預警、二重詠唱），以及八種行為基底各用一個範例技能驗證。
## 職業數值自訂（ATK／MATK 40、素質全 0：沒有爆擊、沒有二重詠唱），怪物用 data/monsters/。

const GearFixture: GDScript = preload("res://tests/unit/gear_fixture.gd")

const EPSILON: float = 0.001
const DELTA: float = 1.0 / 60.0
const CLASS_DATA: Dictionary = {
	"id": "swordsman",
	"attack_type": "melee",
	"base_hp": 100.0,
	"hp_per_base_level": 0.0,
	"base_armor": 0.0,
	"default_attributes": {"str": 0, "agi": 0, "vit": 0, "int": 0, "dex": 0, "luk": 0},
	"test_weapon": {"equipment_atk": 40.0, "equipment_matk": 40.0},
	"basic_attack":
	{
		"id": "sw_basic",
		"kind": "melee_single",
		"interval": 1.0,
		"scaling": "atk",
		"multiplier": 1.0,
		"range": 2.5
	},
}
const OPEN_MAP: Dictionary = {
	"bounds": {"min": [-40.0, -40.0], "max": [40.0, 40.0]},
	"cell_size": 1.0,
	"spawn": [0.0, 0.0],
	"obstacles": [],
}

var _battle: Battle
var _brute: int = 0
var _grunt: int = 0


func before_each() -> void:
	super()
	_battle = Battle.new(
		ArenaMap.from_layout(OPEN_MAP),
		CLASS_DATA,
		GameData.map_monsters("map_test_arena"),
		GameData.balance,
		Rng.new(3)
	)
	GearFixture.equip(_battle.stats, CLASS_DATA)
	_battle.spawner.enabled = false
	# 這些測試只看技能：普攻的攻擊力歸零，玩家不受傷。
	_battle.attack.multiplier = 0.0
	_battle.player_damage_enabled = false
	_brute = _battle.enemies.type_index_of("mob_test_brute")
	_grunt = _battle.enemies.type_index_of("mob_test_grunt")


func _learn(skill_id: String) -> SkillInstance:
	var skill: SkillInstance = _battle.learn_skill(GameData.get_skill(skill_id))
	assert_not_null(skill, "學會 %s" % skill_id)
	return skill


func _spawn(type_index: int, at: Vector2) -> int:
	return _battle.enemies.spawn(type_index, at)


## 推進 seconds 秒（每步都完整走 Battle.step）。
func _run(seconds: float) -> void:
	for k: int in roundi(seconds / DELTA):
		_battle.step(DELTA, ViewFrame.from_rect(Rect2(-24.0, -14.0, 48.0, 28.0)))


func _damage_of(skill_id: String) -> float:
	return float(_battle.run.damage_by_source.get(skill_id, 0.0))


# ---- SkillInstance ----


func test_effective_values_and_affixes() -> void:
	var skill: SkillInstance = _learn("sw_sword_wave")
	assert_almost_eq(skill.multiplier(), 1.4, EPSILON, "基礎倍率")
	assert_eq(skill.count(), 3, "基礎數量")
	skill.add_affix(SkillInstance.AFFIX_DAMAGE, 0.2)
	skill.add_affix(SkillInstance.AFFIX_DAMAGE, 0.1)
	assert_almost_eq(skill.multiplier(), 1.4 * 1.3, EPSILON, "傷害詞條相加")
	skill.add_affix(SkillInstance.AFFIX_PROJECTILES, 1.0)
	assert_eq(skill.count(), 4, "數量 +1")
	skill.add_affix(SkillInstance.AFFIX_COOLDOWN, 6.0)
	skill.add_affix(SkillInstance.AFFIX_COOLDOWN, 7.5)
	assert_almost_eq(
		skill.cooldown(_battle.stats),
		2.5 / (1.0 + 13.5 / 100.0),
		EPSILON,
		"冷卻點數相加後併入急速：6 + 7.5（SX-25）"
	)
	_battle.stats.block.add_modifier(Modifier.flat(StatIds.HASTE, 100.0, "test"))
	assert_almost_eq(
		skill.cooldown(_battle.stats), 2.5 / (1.0 + 113.5 / 100.0), EPSILON, "急速 100 和點數相加後走同一條曲線"
	)


func test_cast_time_threshold_from_data() -> void:
	var nova: SkillInstance = _learn("mg_frost_nova")
	var stats: CharacterStats = _battle.stats
	assert_almost_eq(nova.cast_time(stats), 2.4, EPSILON, "DEX 0：基礎詠唱（M-40）")
	stats.block.add_modifier(Modifier.flat(StatIds.DEX, 100.0, "test"))
	assert_almost_eq(nova.cast_time(stats), 2.4 / 3.0, EPSILON, "範圍技能 DEX 100 還沒瞬發")
	stats.block.add_modifier(Modifier.flat(StatIds.DEX, 50.0, "test"))
	assert_almost_eq(nova.cast_time(stats), 0.0, EPSILON, "範圍技能 DEX 150 瞬發（S1.7-05）")


func test_slots_are_limited_to_four() -> void:
	for skill_id: String in ["sw_bash", "sw_sword_wave", "sw_flame_burst", "sw_endure"]:
		_learn(skill_id)
	assert_null(_battle.learn_skill(GameData.get_skill("mg_frost_nova")), "第 5 個技能學不了（S1.5-03）")
	assert_null(_battle.learn_skill(GameData.get_skill("sw_bash")), "重複的技能學不了")
	_battle.skills.remove_skill(_battle, "sw_bash")
	assert_false(_battle.skills.has_skill("sw_bash"), "移除")
	assert_not_null(_battle.learn_skill(GameData.get_skill("mg_frost_nova")), "空出一格後可以學")


# ---- 索敵與鎖定 ----


func test_targeting_prefers_elite_rank() -> void:
	var monsters: Array[Dictionary] = [
		{"id": "mob_a", "max_hp": 10.0, "move_speed": 1.0, "radius": 0.5, "contact_damage": 1.0},
		{
			"id": "mob_b",
			"max_hp": 10.0,
			"move_speed": 1.0,
			"radius": 0.5,
			"contact_damage": 1.0,
			"rank": "elite"
		},
		{
			"id": "mob_c",
			"max_hp": 10.0,
			"move_speed": 1.0,
			"radius": 0.5,
			"contact_damage": 1.0,
			"rank": "boss"
		},
	]
	var config: Dictionary = GameData.get_balance_section("enemies")
	var enemies: EnemyManager = EnemyManager.new(ArenaMap.from_layout(OPEN_MAP), monsters, config)
	enemies.spawn(0, Vector2(1.0, 0.0))
	enemies.spawn(1, Vector2(5.0, 0.0))
	enemies.spawn(0, Vector2(2.0, 0.0))
	enemies.spawn(1, Vector2(4.0, 0.0))
	enemies.grid.rebuild(enemies.positions, enemies.count)
	assert_eq(Targeting.best_target(enemies, Vector2.ZERO, 10.0), 3, "菁英優先，菁英之間取最近")
	assert_eq(Targeting.best_target(enemies, Vector2.ZERO, 3.0), 0, "射程內沒有菁英時取最近的一般怪")
	assert_eq(
		Targeting.best_targets(enemies, Vector2.ZERO, 10.0, 3),
		PackedInt32Array([3, 1, 0]),
		"多目標：菁英在前，再依距離"
	)
	enemies.spawn(2, Vector2(9.0, 0.0))
	enemies.grid.rebuild(enemies.positions, enemies.count)
	assert_eq(Targeting.best_target(enemies, Vector2.ZERO, 10.0), 4, "災主優先於菁英")


func test_uid_survives_removal_and_resolves_after_death() -> void:
	var enemies: EnemyManager = _battle.enemies
	_spawn(_grunt, Vector2(10.0, 10.0))
	_spawn(_grunt, Vector2(-10.0, 10.0))
	var uid: int = enemies.uids[1]
	enemies.damage(0, 10000.0)
	enemies.step(DELTA, Vector2(30.0, 30.0), 0.45)
	assert_eq(enemies.index_of_uid(uid), 0, "第二隻搬到索引 0，識別碼跟著走")
	enemies.damage(0, 10000.0)
	assert_eq(enemies.index_of_uid(uid), EnemyManager.NONE, "死亡後解析為 NONE")
	_spawn(_grunt, Vector2(5.0, 5.0))
	assert_ne(enemies.uids[enemies.count - 1], uid, "新的怪拿到新的識別碼")


# ---- 施放流程 ----


func test_single_target_cooldown_and_auto_cast() -> void:
	var bash: SkillInstance = _learn("sw_bash")
	_run(0.5)
	assert_eq(bash.cast_count, 0, "射程內沒有怪時不施放")
	assert_eq(bash.cooldown_remaining, 0.0, "停在就緒")
	_spawn(_brute, Vector2(2.0, 0.0))
	_run(DELTA * 3.0)
	assert_eq(bash.cast_count, 1, "怪進入射程就施放")
	assert_almost_eq(_damage_of("sw_bash"), 40.0 * 2.2, EPSILON, "傷害 = ATK 40 × 2.2")
	_run(2.9)
	assert_eq(bash.cast_count, 1, "冷卻 3 秒內不再施放")
	_run(0.2)
	assert_eq(bash.cast_count, 2, "冷卻結束再施放")


func test_cast_locks_target_and_shows_warning() -> void:
	var burst: SkillInstance = _learn("sw_flame_burst")
	_spawn(_brute, Vector2(2.0, 0.0))
	_run(DELTA * 3.0)
	assert_true(burst.casting, "開始詠唱（2.0 秒，M-40）")
	var warnings: Array[Array] = _battle.skills.warnings(_battle)
	assert_eq(warnings.size(), 1, "詠唱中顯示預警")
	assert_almost_eq(float(warnings[0][1]), 3.5, EPSILON, "預警半徑 = 技能範圍")
	assert_eq(_damage_of("sw_flame_burst"), 0.0, "詠唱完之前沒有傷害")
	_run(burst.cast_time(_battle.stats))
	assert_false(burst.casting, "詠唱結束")
	assert_almost_eq(_damage_of("sw_flame_burst"), 40.0 * 1.6, EPSILON, "發動：ATK × 1.6")
	assert_eq(_battle.skills.warnings(_battle).size(), 0, "預警消失")


func test_locked_target_death_keeps_last_position() -> void:
	var blizzard: SkillInstance = _learn("mg_blizzard")
	var index: int = _spawn(_brute, Vector2(8.0, 0.0))
	_run(DELTA * 3.0)
	assert_true(blizzard.casting, "暴風雪詠唱 4.5 秒")
	var locked_at: Vector2 = blizzard.locked_position
	_battle.enemies.damage(index, 100000.0)
	_run(4.6)
	assert_false(blizzard.casting, "詠唱完成")
	assert_eq(_battle.zones.count(), 1, "仍然在鎖定的位置放下區域")
	assert_true(_battle.zones.centers[0].distance_to(locked_at) < 0.5, "區域在目標死前的位置")


func test_double_cast_fires_twice() -> void:
	_battle.stats.block.add_modifier(Modifier.flat(StatIds.DOUBLE_CAST_BONUS, 1.0, "test"))
	var bash: SkillInstance = _learn("sw_bash")
	_spawn(_brute, Vector2(2.0, 0.0))
	_run(DELTA * 3.0)
	assert_eq(bash.cast_count, 1, "施放一次")
	assert_eq(bash.double_cast_count, 1, "觸發二重詠唱")
	assert_almost_eq(_damage_of("sw_bash"), 40.0 * 2.2 * 2.0, EPSILON, "打兩下")


# ---- 八種行為基底 ----


## 多目標行為的範例（英靈彈是追蹤投射物，這裡用測試自訂的資料）。
func test_multi_target_hits_count_targets() -> void:
	var data: Dictionary = GameData.get_skill("mg_einherjar_bolts").duplicate(true)
	data["id"] = "test_multi"
	data["behavior"] = "multi"
	data["params"] = {"count": 4}
	assert_not_null(_battle.learn_skill(data), "學會測試用的多目標技能")
	for k: int in 6:
		_spawn(_brute, Vector2(3.0 + k, 2.0))
	_run(DELTA * 3.0)
	var struck: int = 0
	for index: int in _battle.enemies.count:
		if _battle.enemies.hp[index] < _battle.enemies.type_max_hp[_brute]:
			struck += 1
	assert_eq(struck, 4, "打中 4 個目標")
	assert_almost_eq(_damage_of("test_multi"), 4.0 * 40.0 * 0.85, EPSILON, "4 × MATK × 0.85")


func test_projectile_fires_spread() -> void:
	_learn("sw_sword_wave")
	_spawn(_brute, Vector2(8.0, 0.0))
	_run(DELTA * 2.0)
	assert_eq(_battle.projectiles.count, 3, "發射 3 顆")
	assert_eq(_battle.projectiles.sources[0], "sw_sword_wave", "記在技能底下")
	_run(1.0)
	assert_gt(_damage_of("sw_sword_wave"), 0.0, "命中")


func test_area_applies_on_hit_statuses() -> void:
	var burst: SkillInstance = _learn("sw_flame_burst")
	var near: int = _spawn(_brute, Vector2(1.5, 0.0))
	_spawn(_brute, Vector2(0.0, 2.5))
	_spawn(_brute, Vector2(9.0, 0.0))
	# 詠唱完再 0.1 秒（還沒到第一跳）；遠的那隻 2.1 秒走 3.8 公尺，仍在範圍外。
	_run(burst.cast_time(_battle.stats) + 0.1)
	var statuses: EnemyStatuses = _battle.enemies.statuses
	assert_ne(statuses.flags[near] & EnemyStatuses.FLAG_BURN, 0, "範圍內的怪燃燒")
	assert_almost_eq(
		statuses.dot_damage[near * EnemyStatuses.DOT_KINDS + EnemyStatuses.Dot.BURN],
		40.0 * 1.6 * 0.18,
		EPSILON,
		"燃燒每跳 = 未爆擊的命中傷害 × 0.18（statuses.dots）"
	)
	assert_eq(statuses.flags[2], 0, "範圍外的怪沒事")
	assert_almost_eq(_damage_of("sw_flame_burst"), 2.0 * 40.0 * 1.6, EPSILON, "打中範圍內的兩隻")


func test_control_freezes() -> void:
	_learn("mg_frost_nova")
	var index: int = _spawn(_brute, Vector2(2.0, 0.0))
	_battle.enemies.statuses.apply_stun(index, _brute, 3.0)
	_run(2.5)
	assert_ne(_battle.enemies.statuses.flags[index] & EnemyStatuses.FLAG_FREEZE, 0, "冰霜新星凍結")
	assert_almost_eq(_damage_of("mg_frost_nova"), 40.0 * 1.4, EPSILON, "MATK × 1.4（M-51.4）")


func test_zone_ticks_and_slows() -> void:
	# 只看區域的跳傷：拿掉凍傷（它的跳傷也記在暴風雪名下；凍傷在 test_mg_skills）。
	var data: Dictionary = GameData.get_skill("mg_blizzard").duplicate(true)
	data["on_hit"] = [{"status": "slow", "factor": 0.5, "duration": 1.0}]
	assert_not_null(_battle.learn_skill(data), "學會暴風雪")
	var index: int = _spawn(_brute, Vector2(6.0, 0.0))
	_battle.enemies.statuses.apply_stun(index, _brute, 30.0)
	_run(4.6)
	assert_eq(_battle.zones.count(), 1, "放下區域")
	_run(2.0)
	# 4.5 秒詠唱後，0、0.5、1.0、1.5、2.0 秒各一跳（第一跳在建立時）。
	assert_almost_eq(_damage_of("mg_blizzard"), 5.0 * 40.0 * 0.75, 0.5, "區域每 0.5 秒跳一次")
	assert_ne(_battle.enemies.statuses.flags[index] & EnemyStatuses.FLAG_SLOW, 0, "區域內緩速")


func test_orbit_hits_nearby_enemies() -> void:
	var orbit: SkillInstance = _learn("mg_fire_orbit")
	var index: int = _spawn(_brute, Vector2(2.6, 0.0))
	_battle.enemies.statuses.apply_stun(index, _brute, 30.0)
	_run(2.0)
	assert_eq(_battle.orbits.positions.size(), 3, "三顆環繞物")
	assert_true(orbit.effect_remaining > 0.0, "環繞中")
	assert_gt(_damage_of("mg_fire_orbit"), 0.0, "碰到的怪受到傷害")
	assert_ne(_battle.enemies.statuses.flags[index] & EnemyStatuses.FLAG_BURN, 0, "附加燃燒")
	_run(6.0)
	assert_eq(_battle.orbits.positions.size(), 0, "時間到消失")


func test_buff_applies_and_expires_exactly() -> void:
	var endure: SkillInstance = _learn("sw_endure")
	var stats: CharacterStats = _battle.stats
	assert_eq(stats.armor(), 0.0, "原本護甲 0")
	_spawn(_brute, Vector2(4.0, 0.0))
	_run(DELTA * 3.0)
	assert_almost_eq(stats.armor(), 6.0, EPSILON, "霸體：護甲 +6")
	assert_almost_eq(stats.damage_reduction(), 0.15, EPSILON, "減傷 +15%")
	assert_true(BuffBehavior.is_active(endure), "生效中")
	_run(6.1)
	assert_eq(stats.armor(), 0.0, "時間到回到原樣")
	assert_eq(stats.damage_reduction(), 0.0, "減傷回到原樣")
	assert_eq(stats.block.modifier_count(), 9, "只剩素質 6 筆、職業護甲、暫用武器 2 筆（無殘留）")


func test_refresh_max_hp_follows_stats() -> void:
	var before: float = _battle.run.max_hp
	_battle.stats.block.add_modifier(Modifier.flat(StatIds.VIT, 50.0, "test"))
	_battle.refresh_stats()
	assert_almost_eq(_battle.run.max_hp, before * 2.0, EPSILON, "VIT 50：最大 HP ×2")
	assert_almost_eq(_battle.run.hp, before, EPSILON, "目前 HP 不變")
	_battle.stats.block.remove_by_source("test")
	_battle.refresh_stats()
	assert_almost_eq(_battle.run.max_hp, before, EPSILON, "移除後回到原樣")
