extends "res://tests/fixtures/baseline_test.gd"
## 劍士技能：每個技能至少一個測試，傷害落在公式預期值（ATK × 倍率），特殊規則各一個測試。
## 狂擊、劍氣斬、烈焰爆斬、霸體的基本行為在 test_skill_framework；這裡補上其他技能與武器限制。
## 職業數值自訂（ATK 40、素質全 0），怪物用 data/monsters/。

const GearFixture: GDScript = preload("res://tests/unit/gear_fixture.gd")

const EPSILON: float = 0.001
const DELTA: float = 1.0 / 60.0
const ATK: float = 40.0
const CLASS_DATA: Dictionary = {
	"id": "swordsman",
	"attack_type": "melee",
	"default_weapon": "one_hand_sword",
	"default_shield": false,
	"base_hp": 100.0,
	"hp_per_base_level": 0.0,
	"base_armor": 0.0,
	"default_attributes": {"str": 0, "agi": 0, "vit": 0, "int": 0, "dex": 0, "luk": 0},
	"test_weapon": {"equipment_atk": 40.0},
	"basic_attack": "sw_basic",
}
const OPEN_MAP: Dictionary = {
	"bounds": {"min": [-40.0, -40.0], "max": [40.0, 40.0]},
	"cell_size": 1.0,
	"spawn": [0.0, 0.0],
	"obstacles": [],
}

var _battle: Battle
var _brute: int = 0


func before_each() -> void:
	super()
	_battle = Battle.new(
		ArenaMap.from_layout(OPEN_MAP),
		CLASS_DATA,
		GameData.map_monsters("map_test_arena"),
		GameData.balance,
		Rng.new(4),
		GameData.skills
	)
	GearFixture.equip(_battle.stats, CLASS_DATA)
	_battle.spawner.enabled = false
	_battle.attack.multiplier = 0.0
	_battle.player_damage_enabled = false
	_brute = _battle.enemies.type_index_of("mob_test_brute")


func _learn(skill_id: String) -> SkillInstance:
	return _battle.learn_skill(GameData.get_skill(skill_id))


## 生成一隻暈眩很久的慢而硬（不會走動、不會死），回傳索引。
func _dummy(at: Vector2) -> int:
	var index: int = _battle.enemies.spawn(_brute, at)
	_battle.enemies.statuses.apply_stun(index, _brute, 999.0)
	return index


func _run(seconds: float) -> void:
	for k: int in roundi(seconds / DELTA):
		_battle.step(DELTA, ViewFrame.from_rect(Rect2(-24.0, -14.0, 48.0, 28.0)))


func _damage_of(skill_id: String) -> float:
	return float(_battle.run.damage_by_source.get(skill_id, 0.0))


func test_basic_attack_interval_follows_weapon() -> void:
	var swordsman: Dictionary = GameData.get_class_data("swordsman")
	var battle: Battle = Battle.new(
		ArenaMap.from_layout(OPEN_MAP),
		swordsman,
		GameData.map_monsters("map_test_arena"),
		GameData.balance,
		Rng.new(1),
		GameData.skills
	)
	assert_eq(battle.attack.id, "sw_basic", "揮砍來自 data/skills/swordsman/sw_basic.json")
	assert_true(battle.attack.use_weapon_interval, "揮砍的間隔依武器")
	# 預設劍士：AGI 4、DEX 3 → 普攻急速 = 0.67 × 4 + 0.17 × 3 = 3.19。
	var expected: float = 1.0 * 100.0 / 103.19
	assert_almost_eq(battle.basic_attack_interval(), expected, EPSILON, "單手劍 1.0 秒")
	battle.stats.weapon_class = "staff"
	assert_almost_eq(battle.basic_attack_interval(), 1.2 * 100.0 / 103.19, EPSILON, "法杖 1.2 秒")
	battle.step(DELTA, ViewFrame.from_rect(Rect2(-24.0, -14.0, 48.0, 28.0)))
	assert_almost_eq(battle.attack.interval, 1.2 * 100.0 / 103.19, EPSILON, "每一步更新普攻的間隔")
	battle.stats.weapon_class = "two_hand_sword"
	assert_almost_eq(battle.basic_attack_interval(), expected, EPSILON, "雙手劍 1.0 秒（M-28）")


## 直線（line）行為：資料裡已經沒有直線技能（長矛貫刺 M-01 刪了），用狂擊的資料改成直線來測。
## 武器限制照 requires_weapon：不符時不施放。
func test_line_behavior_requires_weapon_and_pierces() -> void:
	var data: Dictionary = GameData.get_skill("sw_bash").duplicate(true)
	(
		data
		. merge(
			{
				"id": "test_line",
				"behavior": "line",
				"target_rule": "line",
				"base_multiplier": 2.6,
				"base_cooldown": 4.0,
				"range": 6.0,
				"requires_weapon": ["two_hand_sword"],
				"params": {"width": 1.2},
				"on_hit": [{"status": "bleed", "multiplier": 0.2, "duration": 3.0}],
			},
			true
		)
	)
	var thrust: SkillInstance = _battle.learn_skill(data)
	var first: int = _dummy(Vector2(2.0, 0.0))
	var second: int = _dummy(Vector2(5.0, 0.3))
	var off_line: int = _dummy(Vector2(3.0, 3.0))
	_run(0.5)
	assert_eq(thrust.cast_count, 0, "武器不符時不施放")
	_battle.stats.weapon_class = "two_hand_sword"
	_run(DELTA * 2.0)
	assert_eq(thrust.cast_count, 1, "武器符合就施放")
	var max_hp: float = _battle.enemies.type_max_hp[_brute]
	assert_almost_eq(_battle.enemies.hp[first], max_hp - ATK * 2.6, EPSILON, "線上第一隻：ATK × 2.6")
	assert_almost_eq(_battle.enemies.hp[second], max_hp - ATK * 2.6, EPSILON, "線上第二隻也被貫穿")
	assert_almost_eq(_battle.enemies.hp[off_line], max_hp, EPSILON, "線外的沒事")
	assert_ne(_battle.enemies.statuses.flags[first] & EnemyStatuses.FLAG_BLEED, 0, "附加流血")


func test_whirlwind_ticks_and_follows_player() -> void:
	_learn("sw_whirlwind")
	var index: int = _dummy(Vector2(1.5, 0.0))
	_run(DELTA * 2.0)
	assert_eq(_battle.zones.count(), 1, "旋風斬開始")
	_battle.motor.position = Vector2(0.5, 0.5)
	_run(DELTA)
	assert_eq(_battle.zones.centers[0], _battle.motor.position, "跟著玩家移動")
	_run(1.6)
	# 1.5 秒內每 0.25 秒一跳：0、0.25 … 1.25（第一跳在建立時）共 6 跳。
	assert_almost_eq(_damage_of("sw_whirlwind"), 6.0 * ATK * 0.5, ATK * 0.5 + EPSILON, "約 6 跳")
	assert_lt(_battle.enemies.hp[index], _battle.enemies.type_max_hp[_brute], "貼身的怪受到傷害")


func test_berserk_roar_boosts_damage_and_haste() -> void:
	_learn("sw_berserk_roar")
	var bash: SkillInstance = _learn("sw_bash")
	_dummy(Vector2(2.0, 0.0))
	_run(DELTA * 3.0)
	assert_almost_eq(_battle.stats.damage_bonus(), 0.25, EPSILON, "傷害 +25%")
	assert_almost_eq(_battle.stats.haste(), 20.0, EPSILON, "急速 +20")
	assert_eq(bash.cast_count, 1, "狂擊同時施放")
	assert_almost_eq(_damage_of("sw_bash"), ATK * 2.2 * 1.25, EPSILON, "狂擊吃到怒吼的傷害加成")
	_run(6.1)
	assert_almost_eq(_battle.stats.damage_bonus(), 0.0, EPSILON, "時間到恢復")


func test_blood_flurry_hits_three_times_and_heals() -> void:
	_learn("sw_blood_flurry")
	var index: int = _dummy(Vector2(2.0, 0.0))
	# 吸血額度（每秒最大 HP 的 3%）另有 test_damage_pipeline；這裡不限，看回復比例本身。
	_battle.run.lifesteal_budget = HealBudget.new(0.0)
	_battle.run.hp = 50.0
	_run(DELTA * 2.0)
	var dealt: float = ATK * 0.9 * 3.0
	assert_almost_eq(_damage_of("sw_blood_flurry"), dealt, EPSILON, "連斬三下：3 × ATK × 0.9")
	assert_almost_eq(_battle.run.hp, 50.0 + dealt * 0.15, 0.05, "回復造成傷害的 15%（WP6A.9）")
	assert_ne(_battle.enemies.statuses.flags[index] & EnemyStatuses.FLAG_BLEED, 0, "附加流血")


func test_provoke_pulls_and_makes_vulnerable() -> void:
	var provoke: SkillInstance = _learn("sw_provoke")
	var far: int = _dummy(Vector2(5.0, 0.0))
	var near: int = _dummy(Vector2(0.0, 1.4))
	_run(DELTA * 2.0)
	assert_eq(provoke.cast_count, 1, "施放")
	_run(0.5)
	assert_almost_eq(_battle.enemies.positions[far].x, 2.5, 0.05, "被拉近 2.5")
	assert_true(_battle.enemies.positions[near].length() >= 1.4 - 0.05, "已經很近的不會被拉進玩家身體")
	assert_almost_eq(_battle.enemies.statuses.vulnerability(far), 0.25, EPSILON, "易傷 25%")
	assert_almost_eq(_damage_of("sw_provoke"), ATK * 1.2 * 2.0, EPSILON, "兩隻各受 ATK × 1.2（WP6.5）")


func test_shield_slam_requires_shield_and_stuns() -> void:
	var slam: SkillInstance = _learn("sw_shield_slam")
	var index: int = _battle.enemies.spawn(_brute, Vector2(2.0, 0.0))
	_run(0.3)
	assert_eq(slam.cast_count, 0, "沒持盾時不施放")
	_battle.stats.has_shield = true
	_run(DELTA * 2.0)
	assert_eq(slam.cast_count, 1, "持盾就施放")
	assert_almost_eq(_damage_of("sw_shield_slam"), ATK * 1.8, EPSILON, "ATK × 1.8")
	assert_false(_battle.enemies.statuses.can_act(index), "暈眩")
	assert_ne(_battle.enemies.statuses.flags[index] & EnemyStatuses.FLAG_KNOCKBACK, 0, "擊退")


func test_all_swordsman_skills_have_data() -> void:
	use_live_data()
	var expected: PackedStringArray = [
		"sw_basic",
		"sw_bash",
		"sw_flame_burst",
		"sw_sword_wave",
		"sw_whirlwind",
		"sw_berserk_roar",
		"sw_blood_flurry",
		"sw_provoke",
		"sw_endure",
		"sw_shield_slam",
	]
	for skill_id: String in expected:
		assert_true(GameData.skills.has(skill_id), "02-naming.md 的劍士技能 %s 有資料" % skill_id)
		assert_eq(
			str(GameData.get_skill(skill_id).get("class", "")), "swordsman", "%s 屬於劍士" % skill_id
		)
	var basics: PackedStringArray = []
	for skill_id: String in expected:
		if (
			bool(GameData.get_skill(skill_id).get("is_basic_skill", false))
			and skill_id != "sw_basic"
		):
			basics.append(skill_id)
	basics.sort()
	assert_eq(basics, PackedStringArray(["sw_bash", "sw_provoke", "sw_whirlwind"]), "SX-03 的三個基礎技能")
