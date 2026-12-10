extends "res://tests/fixtures/baseline_test.gd"
## 魔法師技能：每個技能至少一個測試，傷害落在公式預期值（MATK × 倍率），特殊規則各一個測試
## （火球爆炸、火牆阻擋、連鎖跳數與遞減、追蹤、施法光源）。冰霜新星、暴風雪、環繞火焰的基本行為在
## test_skill_framework。職業數值自訂（MATK 40、素質全 0），怪物用 data/monsters/。

const GearFixture: GDScript = preload("res://tests/unit/gear_fixture.gd")

const EPSILON: float = 0.001
const DELTA: float = 1.0 / 60.0
const MATK: float = 40.0
const CLASS_DATA: Dictionary = {
	"id": "mage",
	"attack_type": "ranged",
	"default_weapon": "staff",
	"default_shield": false,
	"cast_light": true,
	"cast_light_color": "ffcf7a",
	"base_hp": 60.0,
	"hp_per_base_level": 0.0,
	"base_armor": 0.0,
	"default_attributes": {"str": 0, "agi": 0, "vit": 0, "int": 0, "dex": 0, "luk": 0},
	"test_weapon": {"equipment_matk": 40.0},
	"basic_attack": "mg_basic",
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
		Rng.new(6),
		GameData.skills
	)
	GearFixture.equip(_battle.stats, CLASS_DATA)
	_battle.spawner.enabled = false
	_battle.player_damage_enabled = false
	_brute = _battle.enemies.type_index_of("mob_test_brute")
	_grunt = _battle.enemies.type_index_of("mob_test_grunt")


func _silence_basic() -> void:
	_battle.attack.multiplier = 0.0
	_battle.attack.cooldown = 999.0


func _learn(skill_id: String) -> SkillInstance:
	_silence_basic()
	return _battle.learn_skill(GameData.get_skill(skill_id))


func _dummy(at: Vector2, type_index: int = -1) -> int:
	var kind: int = _brute if type_index < 0 else type_index
	var index: int = _battle.enemies.spawn(kind, at)
	_battle.enemies.statuses.apply_stun(index, kind, 999.0)
	return index


func _run(seconds: float) -> void:
	for k: int in roundi(seconds / DELTA):
		_battle.step(DELTA, ViewFrame.from_rect(Rect2(-24.0, -14.0, 48.0, 28.0)))


func _damage_of(skill_id: String) -> float:
	return float(_battle.run.damage_by_source.get(skill_id, 0.0))


## 魔力彈（基礎 1 發、MATK × 1.6；散射與追蹤在 test_magic_missile）。
func test_magic_bolt_fires_one_with_staff_interval() -> void:
	assert_eq(_battle.attack.id, "mg_basic", "魔力彈來自 data/skills/mage/mg_basic.json")
	assert_almost_eq(_battle.basic_attack_interval(), 1.2, EPSILON, "法杖 1.2 秒（急速 0）")
	_dummy(Vector2(6.0, 0.0))
	_run(DELTA * 2.0)
	assert_eq(_battle.projectiles.count, 1, "基礎一次發射一發")
	assert_almost_eq(_battle.projectiles.damages[0], MATK * 1.6, EPSILON, "MATK × 1.6")
	assert_eq(_battle.projectiles.damage_types[0], HitLog.TYPE_MAGIC, "魔法傷害")


func test_fire_bolt_three_hits_and_burn() -> void:
	var bolt: SkillInstance = _learn("mg_fire_bolt")
	var index: int = _dummy(Vector2(6.0, 0.0))
	_run(1.7)
	assert_eq(bolt.cast_count, 0, "詠唱 1.8 秒（M-40）")
	_run(0.2)
	assert_eq(bolt.cast_count, 1, "詠唱完發動")
	assert_almost_eq(_damage_of("mg_fire_bolt"), 3.0 * MATK * 0.75, EPSILON, "三發 MATK × 0.75")
	assert_ne(_battle.enemies.statuses.flags[index] & EnemyStatuses.FLAG_BURN, 0, "燃燒")


func test_fire_ball_explodes_on_others() -> void:
	_learn("mg_fire_ball")
	var target: int = _dummy(Vector2(6.0, 0.0))
	var near: int = _dummy(Vector2(7.5, 1.0))
	var far: int = _dummy(Vector2(6.0, 6.0))
	# 詠唱 2.0 秒、飛 6 公尺要 6 ÷ 14 秒；燃燒的第一跳在命中 0.5 秒後。
	_run(2.8)
	var max_hp: float = _battle.enemies.type_max_hp[_brute]
	var hit: float = MATK * 1.6
	assert_almost_eq(_battle.enemies.hp[target], max_hp - hit, EPSILON, "命中目標：MATK × 1.6（爆炸不重複打它）")
	assert_almost_eq(_battle.enemies.hp[near], max_hp - hit * 0.6, EPSILON, "爆炸範圍內：命中傷害 × 0.6")
	assert_almost_eq(_battle.enemies.hp[far], max_hp, EPSILON, "範圍外沒事")
	# M-37 第 3 點：爆炸的波及也上 1 層燃燒，基準是爆炸的未爆擊傷害（直擊 × 0.6）。
	var statuses: EnemyStatuses = _battle.enemies.statuses
	var burn: int = EnemyStatuses.Dot.BURN
	var ratio: float = statuses.dot_ratio(burn)
	for case: Array in [[target, hit], [near, hit * 0.6]]:
		var slot: int = int(case[0]) * EnemyStatuses.DOT_KINDS + burn
		assert_eq(statuses.dot_stacks[slot], 1, "直擊與爆炸各上 1 層燃燒")
		assert_almost_eq(statuses.dot_damage[slot], float(case[1]) * ratio, EPSILON, "單層跳傷")
	assert_eq(statuses.dot_remaining[far * EnemyStatuses.DOT_KINDS + burn], 0.0, "範圍外不燒")


func test_fire_ball_explodes_even_when_target_dies() -> void:
	_learn("mg_fire_ball")
	_dummy(Vector2(6.0, 0.0), _grunt)
	_battle.enemies.hp[0] = 1.0
	var near: int = _dummy(Vector2(7.5, 1.0))
	_run(2.8)
	assert_lt(_battle.enemies.hp[near], _battle.enemies.type_max_hp[_brute], "目標被打死也照樣爆炸")
	var slot: int = near * EnemyStatuses.DOT_KINDS + EnemyStatuses.Dot.BURN
	assert_gt(_battle.enemies.statuses.dot_remaining[slot], 0.0, "目標被打死時，爆炸照樣上燃燒")


func test_fire_wall_blocks_non_boss() -> void:
	_learn("mg_fire_wall")
	# 一隻怪從 x = 12 朝玩家（原點）走來；火牆立在 x = 4 附近。
	var walker: int = _battle.enemies.spawn(_grunt, Vector2(9.0, 0.0))
	# 詠唱 2.8 秒（M-40）；這段時間先把怪定住，免得牠在火牆立起來之前就走過去。
	_battle.enemies.statuses.apply_stun(walker, _grunt, 3.0)
	_run(3.0)
	assert_eq(_battle.walls.count(), 1, "立起火牆")
	var crossed: bool = false
	for k: int in roundi(4.0 / DELTA):
		_battle.step(DELTA, ViewFrame.from_rect(Rect2(-24.0, -14.0, 48.0, 28.0)))
		if _battle.enemies.is_alive(walker) and _battle.enemies.positions[walker].x < 3.0:
			crossed = true
	assert_false(crossed, "火牆持續期間一般怪過不去")
	assert_gt(_battle.walls.total_pushes, 0, "有推回")
	assert_gt(_damage_of("mg_fire_wall"), 0.0, "碰到火牆受到傷害")


func test_fire_wall_lets_knockback_immune_pass() -> void:
	var monsters: Array[Dictionary] = GameData.map_monsters("map_test_arena").duplicate(true)
	var boss: Dictionary = monsters[_grunt].duplicate(true)
	boss["id"] = "mob_test_boss"
	boss["knockback_immune"] = true
	boss["max_hp"] = 100000.0
	monsters.append(boss)
	_battle = Battle.new(
		ArenaMap.from_layout(OPEN_MAP),
		CLASS_DATA,
		monsters,
		GameData.balance,
		Rng.new(6),
		GameData.skills
	)
	GearFixture.equip(_battle.stats, CLASS_DATA)
	_battle.spawner.enabled = false
	_battle.player_damage_enabled = false
	_learn("mg_fire_wall")
	var walker: int = _battle.enemies.spawn(monsters.size() - 1, Vector2(9.0, 0.0))
	_battle.enemies.statuses.apply_stun(walker, monsters.size() - 1, 3.0)
	_run(3.0)
	assert_eq(_battle.walls.count(), 1, "火牆立起來時災主還在牆外")
	_run(4.0)
	assert_lt(_battle.enemies.positions[walker].x, 3.0, "免疫擊退的怪（災主）穿過火牆")


func test_frost_bolt_slows() -> void:
	_learn("mg_frost_bolt")
	var index: int = _dummy(Vector2(6.0, 0.0))
	_run(1.9)
	assert_almost_eq(
		_damage_of("mg_frost_bolt"), 3.0 * MATK * 0.9, EPSILON, "三發 MATK × 0.9（M-51.4）"
	)
	assert_ne(_battle.enemies.statuses.flags[index] & EnemyStatuses.FLAG_SLOW, 0, "緩速")
	var slot: int = index * EnemyStatuses.DOT_KINDS + EnemyStatuses.Dot.FROSTBITE
	assert_eq(_battle.enemies.statuses.dot_stacks[slot], 3, "每擊 1 層凍傷（M-37 第 3 點）")


## 冰霜新星（M-51.4、M-37 第 3 點）：詠唱 2.4 秒、半徑 5 公尺、MATK × 1.4，凍結並上 2 層凍傷。
func test_frost_nova_radius_and_frostbite() -> void:
	var nova: SkillInstance = _learn("mg_frost_nova")
	var inside: int = _dummy(Vector2(4.6, 0.0))
	var outside: int = _dummy(Vector2(0.0, 6.5))
	_run(2.3)
	assert_eq(nova.cast_count, 0, "詠唱 2.4 秒（M-40）")
	_run(0.2)
	assert_eq(nova.cast_count, 1)
	var max_hp: float = _battle.enemies.type_max_hp[_brute]
	assert_almost_eq(_battle.enemies.hp[inside], max_hp - MATK * 1.4, EPSILON, "MATK × 1.4")
	assert_eq(_battle.enemies.hp[outside], max_hp, "半徑外沒事")
	var statuses: EnemyStatuses = _battle.enemies.statuses
	assert_gt(statuses.freeze_remaining[inside], 0.0, "凍結")
	var slot: int = inside * EnemyStatuses.DOT_KINDS + EnemyStatuses.Dot.FROSTBITE
	assert_eq(statuses.dot_stacks[slot], 2, "2 層凍傷")


func test_thunderstorm_ticks() -> void:
	_learn("mg_thunderstorm")
	_dummy(Vector2(6.0, 0.0))
	_run(4.9)
	assert_eq(_battle.zones.count(), 0, "詠唱 5.0 秒（M-40）")
	_run(0.2)
	assert_eq(_battle.zones.count(), 1, "詠唱完落雷")
	_run(2.6)
	# 2.4 秒內每 0.4 秒一跳：0、0.4 … 2.0，共 6 跳。
	assert_almost_eq(
		_damage_of("mg_thunderstorm"), 6.0 * MATK * 0.55, MATK * 0.55 + EPSILON, "約 6 跳"
	)


func test_chain_lightning_jumps_with_falloff() -> void:
	_learn("mg_chain_lightning")
	for k: int in 7:
		_dummy(Vector2(4.0 + k * 3.0, 0.0))
	_run(1.7)
	var max_hp: float = _battle.enemies.type_max_hp[_brute]
	var expected: float = MATK * 1.3
	for k: int in 5:
		assert_almost_eq(
			_battle.enemies.hp[k],
			max_hp - expected,
			0.01,
			"第 %d 跳：MATK × 1.3 × 0.85^%d" % [k + 1, k]
		)
		expected *= 0.85
	assert_almost_eq(_battle.enemies.hp[5], max_hp, EPSILON, "只跳 5 下")


func test_einherjar_bolts_home_in() -> void:
	_learn("mg_einherjar_bolts")
	var index: int = _dummy(Vector2(2.0, 8.0))
	_run(DELTA * 2.0)
	assert_eq(_battle.projectiles.count, 4, "四發英靈彈")
	assert_eq(_battle.projectiles.homing_uids[0], _battle.enemies.uids[index], "鎖定目標")
	_run(1.5)
	assert_almost_eq(_damage_of("mg_einherjar_bolts"), 4.0 * MATK * 0.85, EPSILON, "散開發射後全部追上目標")


func test_casting_creates_light() -> void:
	_learn("mg_frost_bolt")
	_dummy(Vector2(6.0, 0.0))
	_run(1.9)
	var lights: int = 0
	for slot: int in SkillEffects.CAPACITY:
		if (
			_battle.effects.is_active(slot)
			and _battle.effects.kinds[slot] == SkillEffects.KIND_LIGHT
		):
			lights += 1
	assert_gt(lights, 0, "魔法師施法時產生光源（S1.2-06）")


func test_all_mage_skills_have_data() -> void:
	use_live_data()
	var expected: PackedStringArray = [
		"mg_basic",
		"mg_fire_bolt",
		"mg_fire_ball",
		"mg_fire_wall",
		"mg_fire_orbit",
		"mg_frost_bolt",
		"mg_frost_nova",
		"mg_blizzard",
		"mg_einherjar_bolts",
		"mg_thunderstorm",
		"mg_chain_lightning",
	]
	for skill_id: String in expected:
		assert_true(GameData.skills.has(skill_id), "02-naming.md 的魔法師技能 %s 有資料" % skill_id)
	var basics: PackedStringArray = []
	for skill_id: String in expected:
		if (
			bool(GameData.get_skill(skill_id).get("is_basic_skill", false))
			and skill_id != "mg_basic"
		):
			basics.append(skill_id)
	basics.sort()
	assert_eq(
		basics,
		PackedStringArray(["mg_einherjar_bolts", "mg_fire_bolt", "mg_frost_bolt"]),
		"SX-03 的三個基礎技能"
	)


## 火矢的貫穿：貫穿 0 時只打主目標；強制 100% 時一直線上的三隻都受傷，
## 不在線上的、牆後的（從玩家看不到）不受傷；每隻受到同樣的三發。
func test_fire_bolt_pierce_along_line() -> void:
	var wall_map: Dictionary = OPEN_MAP.duplicate(true)
	wall_map["obstacles"] = [
		{"shape": "box", "center": [9.6, 0.0], "size": [0.4, 4.0], "height": 2.0}
	]
	for forced: float in [-1.0, 1.0]:
		_battle = Battle.new(
			ArenaMap.from_layout(wall_map),
			CLASS_DATA,
			GameData.map_monsters("map_test_arena"),
			GameData.balance,
			Rng.new(6),
			GameData.skills
		)
		GearFixture.equip(_battle.stats, CLASS_DATA)
		_battle.spawner.enabled = false
		_battle.player_damage_enabled = false
		var bolt: SkillInstance = _learn("mg_fire_bolt")
		(bolt.behavior as SingleTargetBehavior).forced_pierce = forced
		var line: Array[int] = [
			_dummy(Vector2(4.0, 0.0)), _dummy(Vector2(6.0, 0.0)), _dummy(Vector2(8.0, 0.0))
		]
		var off_line: int = _dummy(Vector2(6.0, 3.0))
		var behind_wall: int = _dummy(Vector2(11.0, 0.0))
		var full_hp: float = _battle.enemies.hp[off_line]
		_run(1.9)
		assert_eq(bolt.cast_count, 1, "發動一次")
		var per_target: float = 3.0 * MATK * 0.75
		if forced < 0.0:
			assert_almost_eq(_damage_of("mg_fire_bolt"), per_target, EPSILON, "貫穿 0：只打主目標")
			assert_eq(_battle.enemies.hp[line[1]], full_hp, "貫穿 0：後面的沒受傷")
			continue
		assert_almost_eq(_damage_of("mg_fire_bolt"), 3.0 * per_target, EPSILON, "直線上三隻各三發")
		for index: int in line:
			assert_almost_eq(_battle.enemies.hp[index], full_hp - per_target, EPSILON, "直線上的受傷")
		assert_eq(_battle.enemies.hp[off_line], full_hp, "不在線上的不受傷")
		assert_eq(_battle.enemies.hp[behind_wall], full_hp, "牆後的不受傷")
		assert_ne(_battle.enemies.statuses.flags[line[2]] & EnemyStatuses.FLAG_BURN, 0, "貫穿到的也燃燒")


## 貫穿詞條上限 75%（第 12 節）：火矢、冰矢的卡池有貫穿，tooltip 多一行貫穿機率。
func test_bolts_offer_pierce_and_tooltip() -> void:
	for skill_id: String in ["mg_fire_bolt", "mg_frost_bolt"]:
		assert_has(
			GameData.get_skill(skill_id).get("affix_pool", []), "pierce", "%s 可抽貫穿" % skill_id
		)
	var bolt: SkillInstance = _learn("mg_frost_bolt")
	assert_false("\n".join(SkillTooltip.lines(_battle, bolt)).contains("貫穿機率"), "沒有貫穿時不寫")
	for k: int in 20:
		bolt.add_affix(SkillInstance.AFFIX_PIERCE, 0.1)
	assert_almost_eq(bolt.pierce_chance(), 0.75, EPSILON, "上限 75%")
	assert_string_contains("\n".join(SkillTooltip.lines(_battle, bolt)), "貫穿機率 75%", "tooltip")
