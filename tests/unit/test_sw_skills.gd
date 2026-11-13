extends GutTest
## 劍士技能（WP2.4）：每個技能至少一個測試，傷害落在公式預期值（ATK × 倍率），特殊規則各一個測試。
## 狂擊、劍氣斬、烈焰爆斬、霸體的基本行為在 test_skill_framework；這裡補上其他技能與武器限制。
## 職業數值自訂（ATK 40、素質全 0），怪物用 data/monsters.json。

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
	"starter_weapon": {"equipment_atk": 40.0},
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
	_battle = Battle.new(
		ArenaMap.from_layout(OPEN_MAP),
		CLASS_DATA,
		GameData.monsters,
		GameData.balance,
		Rng.new(4),
		GameData.skills
	)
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
		_battle.step(DELTA, Rect2(-24.0, -14.0, 48.0, 28.0))


func _damage_of(skill_id: String) -> float:
	return float(_battle.run.damage_by_source.get(skill_id, 0.0))


func test_basic_attack_interval_follows_weapon() -> void:
	var swordsman: Dictionary = GameData.get_class_data("swordsman")
	var battle: Battle = Battle.new(
		ArenaMap.from_layout(OPEN_MAP),
		swordsman,
		GameData.monsters,
		GameData.balance,
		Rng.new(1),
		GameData.skills
	)
	assert_eq(battle.attack.id, "sw_basic", "揮砍來自 data/skills/sw_basic.json")
	assert_true(battle.attack.use_weapon_interval, "揮砍的間隔依武器")
	# 預設劍士：AGI 4、DEX 3 → 普攻急速 = 0.67 × 4 + 0.17 × 3 = 3.19。
	var expected: float = 1.0 * 100.0 / 103.19
	assert_almost_eq(battle.basic_attack_interval(), expected, EPSILON, "單手劍 1.0 秒")
	battle.stats.weapon_class = "two_hand_sword"
	assert_almost_eq(battle.basic_attack_interval(), 1.25 * 100.0 / 103.19, EPSILON, "雙手劍 1.25 秒")
	battle.step(DELTA, Rect2(-24.0, -14.0, 48.0, 28.0))
	assert_almost_eq(battle.attack.interval, 1.25 * 100.0 / 103.19, EPSILON, "每一步更新普攻的間隔")


func test_spear_thrust_requires_spear_and_pierces_line() -> void:
	var thrust: SkillInstance = _learn("sw_spear_thrust")
	var first: int = _dummy(Vector2(2.0, 0.0))
	var second: int = _dummy(Vector2(5.0, 0.3))
	var off_line: int = _dummy(Vector2(3.0, 3.0))
	_run(0.5)
	assert_eq(thrust.cast_count, 0, "沒拿長矛時不施放")
	_battle.stats.weapon_class = "spear"
	_run(DELTA * 2.0)
	assert_eq(thrust.cast_count, 1, "拿長矛就施放")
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
	_battle.run.hp = 50.0
	_run(DELTA * 2.0)
	var dealt: float = ATK * 0.9 * 3.0
	assert_almost_eq(_damage_of("sw_blood_flurry"), dealt, EPSILON, "連斬三下：3 × ATK × 0.9")
	assert_almost_eq(_battle.run.hp, 50.0 + dealt * 0.3, 0.05, "回復造成傷害的 30%")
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
	assert_eq(_damage_of("sw_provoke"), 0.0, "挑釁本身沒有傷害")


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


## 橫掃（WP3A.1、SX-14）：原本揮砍的扇形判定。扇形 150 度朝目標（右方），慢而硬半徑 0.75，
## 玩家半徑 0.45：中心距離 1.2 以內算貼身。
func test_cleave_hits_everything_in_the_arc_only() -> void:
	var cleave: SkillInstance = _learn("sw_cleave")
	var points: Array[Vector2] = [
		Vector2(1.6, 0.0),  # 0：目標
		Vector2(1.5, 2.0),  # 1：右下約 53 度，在扇形內
		Vector2(0.3, -2.4),  # 2：右上約 83 度，身體的一部分進入扇形（半角 75 + 身體約 18 度）
		Vector2(-3.0, 0.5),  # 3：正後方，不在扇形內
		Vector2(-1.2, 2.3),  # 4：左下約 118 度，不在扇形內
		Vector2(3.7, 0.0),  # 5：射程外（身體邊緣 2.95 > 2.8）
		Vector2(-1.15, 0.0),  # 6：貼在玩家身上（背後也打得到）
	]
	for point: Vector2 in points:
		_dummy(point)
	_battle.enemies.grid.rebuild(_battle.enemies.positions, _battle.enemies.count)
	var struck: PackedInt32Array = ArcBehavior.targets_in_arc(
		_battle.enemies,
		Vector2.ZERO,
		_battle.motor.radius,
		Vector2.RIGHT,
		cleave.area(),
		ArcBehavior.half_arc(cleave)
	)
	struck.sort()
	assert_eq(struck, PackedInt32Array([0, 1, 2, 6]), "扇形內、與貼身的怪")
	cleave.behavior.fire(_battle, cleave, 0, points[0])
	assert_eq(_battle.hits.size(), 4, "一次打中四隻")
	for k: int in _battle.hits.size():
		assert_almost_eq(_battle.hits.amounts[k], ATK * 1.3, EPSILON, "每隻 ATK × 1.3")
		assert_eq(_battle.hits.sources[k], "sw_cleave", "記在橫掃底下")
	assert_almost_eq(
		(cleave.behavior as ArcBehavior).last_aim, Vector2.RIGHT, Vector2(EPSILON, EPSILON), "朝目標揮"
	)


## 橫掃的觸發距離就是扇形半徑；範圍詞條同時放大兩者。
func test_cleave_area_affix_extends_reach() -> void:
	var cleave: SkillInstance = _learn("sw_cleave")
	# 身體邊緣 4.0 − 0.75 = 3.25：在 2.8 之外、2.8 × 1.3 = 3.64 之內。
	_dummy(Vector2(4.0, 0.0))
	_run(0.3)
	assert_eq(cleave.cast_count, 0, "半徑 2.8 時不出手")
	cleave.add_affix(SkillInstance.AFFIX_AREA, 0.3)
	_run(DELTA * 2.0)
	assert_eq(cleave.cast_count, 1, "範圍 +30% 後出手")
	assert_almost_eq(_damage_of("sw_cleave"), ATK * 1.3, EPSILON, "打中那一隻：ATK × 1.3")


func test_all_swordsman_skills_have_data() -> void:
	var expected: PackedStringArray = [
		"sw_basic",
		"sw_cleave",
		"sw_bash",
		"sw_flame_burst",
		"sw_sword_wave",
		"sw_spear_thrust",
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
