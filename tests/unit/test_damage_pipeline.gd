extends "res://tests/fixtures/baseline_test.gd"
## 傷害管線：玩家承傷（迴避 → 護甲 → 減傷 → DEF%）、爆擊、吸血（持續傷害不吸血）、自然回復、
## 易傷、Miss 數字。用實際的平衡區段，但職業資料是這裡自訂的，數值可以精確計算。

const GearFixture: GDScript = preload("res://tests/unit/gear_fixture.gd")

const EPSILON: float = 0.001
const BASE_CLASS: Dictionary = {
	"id": "swordsman",
	"attack_type": "melee",
	"base_hp": 100.0,
	"hp_per_base_level": 0.0,
	"base_armor": 5.0,
	"default_attributes": {"str": 0, "agi": 0, "vit": 0, "int": 0, "dex": 0, "luk": 0},
	"test_weapon": {"equipment_atk": 40.0},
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


func _make_battle(overrides: Dictionary = {}) -> Battle:
	var class_data: Dictionary = BASE_CLASS.duplicate(true)
	class_data.merge(overrides, true)
	var map: ArenaMap = ArenaMap.from_layout(GameData.get_map("map_test_arena").get("layout", {}))
	var battle: Battle = Battle.new(
		map, class_data, GameData.map_monsters("map_test_arena"), GameData.balance, Rng.new(5)
	)
	GearFixture.equip(battle.stats, class_data)
	return battle


## 快照的平衡區段，caps 換成 overrides（承傷取整、吸血額度等新規則用明確參數測）。
func _make_battle_with_caps(overrides: Dictionary) -> Battle:
	var balance: Dictionary = GameData.balance.duplicate(true)
	(balance["caps"] as Dictionary).merge(overrides, true)
	var class_data: Dictionary = BASE_CLASS.duplicate(true)
	var map: ArenaMap = ArenaMap.from_layout(GameData.get_map("map_test_arena").get("layout", {}))
	var battle: Battle = Battle.new(
		map, class_data, GameData.map_monsters("map_test_arena"), balance, Rng.new(5)
	)
	GearFixture.equip(battle.stats, class_data)
	return battle


func _contact(battle: Battle, raws: Array[float]) -> void:
	battle.enemies.step_hits = PackedFloat32Array(raws)
	battle._take_hits(battle.enemies.step_hits)


func test_armor_reduction_and_def_apply_in_order() -> void:
	var battle: Battle = _make_battle()
	var stats: CharacterStats = battle.stats
	# 迴避率壓到 0（加成 −1）；減傷 20%；DEF 80 → 80 / (80 + 80) = 50%。
	stats.block.add_modifier(Modifier.flat(StatIds.EVASION_BONUS, -1.0, "test"))
	stats.block.add_modifier(Modifier.flat(StatIds.DAMAGE_REDUCTION, 0.2, "test"))
	stats.block.add_modifier(Modifier.flat(StatIds.DEF, 80.0, "test"))
	var before: float = battle.run.hp
	_contact(battle, [50.0, 3.0])
	# (50 − 5) × 0.8 × 0.5 = 18；(3 − 5) → 最低 1。
	assert_almost_eq(before - battle.run.hp, 19.0, EPSILON, "18 + 1")
	assert_eq(battle.step_hits_taken, 2, "兩下都命中")
	assert_eq(battle.step_misses, 0, "沒有迴避")
	# 玩家頭上的紅色受傷數字：同一步的兩下合併成一個 19。
	var shown: PackedFloat32Array = _player_hit_numbers(battle)
	assert_eq(shown, PackedFloat32Array([19.0]), "受傷數字合併成一個")


## 目前顯示中的玩家受傷數字。
func _player_hit_numbers(battle: Battle) -> PackedFloat32Array:
	var numbers: DamageNumberManager = battle.damage_numbers
	var shown: PackedFloat32Array = []
	for slot: int in numbers.capacity:
		if numbers.is_active(slot) and numbers.kinds[slot] == DamageNumberManager.KIND_PLAYER_HIT:
			shown.append(numbers.values[slot])
	return shown


func test_player_hit_number_shows_damage_actually_taken() -> void:
	var battle: Battle = _make_battle({"base_armor": 0.0})
	battle.stats.block.add_modifier(Modifier.flat(StatIds.EVASION_BONUS, -1.0, "test"))
	battle.run.hp = 6.0
	_contact(battle, [10.0])
	assert_eq(_player_hit_numbers(battle), PackedFloat32Array([6.0]), "最後一下只顯示扣掉的 HP")


func test_reduction_cap_sixty_percent() -> void:
	var battle: Battle = _make_battle({"base_armor": 0.0})
	battle.stats.block.add_modifier(Modifier.flat(StatIds.EVASION_BONUS, -1.0, "test"))
	battle.stats.block.add_modifier(Modifier.flat(StatIds.DAMAGE_REDUCTION, 0.9, "test"))
	var before: float = battle.run.hp
	_contact(battle, [50.0])
	assert_almost_eq(before - battle.run.hp, 20.0, EPSILON, "減傷 90% 以 60% 計：50 × 0.4")


func test_evasion_produces_miss_and_no_damage() -> void:
	var battle: Battle = _make_battle()
	battle.stats.block.add_modifier(Modifier.flat(StatIds.EVASION_BONUS, 1.0, "test"))
	assert_almost_eq(battle.stats.evasion_rate(), 0.5, EPSILON, "迴避上限 50%")
	var raws: Array[float] = []
	for k: int in 400:
		raws.append(10.0)
	var before: float = battle.run.hp
	battle.run.max_hp = 100000.0
	battle.run.hp = 100000.0
	before = battle.run.hp
	_contact(battle, raws)
	var misses: int = battle.step_misses
	assert_eq(misses + battle.step_hits_taken, 400, "每一下不是 Miss 就是命中")
	assert_between(misses, 170, 230, "約 50%% 迴避（%d／400）" % misses)
	assert_almost_eq(
		before - battle.run.hp, battle.step_hits_taken * 5.0, EPSILON, "Miss 不扣血；命中 10 − 5"
	)
	var miss_numbers: int = 0
	for slot: int in battle.damage_numbers.capacity:
		if (
			battle.damage_numbers.is_active(slot)
			and battle.damage_numbers.kinds[slot] == DamageNumberManager.KIND_MISS
		):
			miss_numbers += 1
	assert_gt(miss_numbers, 0, "顯示 Miss")


func test_crit_multiplies_damage() -> void:
	var battle: Battle = _make_battle({"default_attributes": {"luk": 400}})
	assert_almost_eq(battle.stats.crit_rate(), 1.0, EPSILON, "爆擊率上限 100%")
	var amount: float = battle.calculator.roll("atk", 1.0)
	assert_true(battle.calculator.last_crit, "爆擊")
	assert_almost_eq(amount, 40.0 * 1.8, EPSILON, "ATK 40 × 爆擊 1.5（面板 120% 的溢位另加 0.3）")
	var plain: Battle = _make_battle()
	assert_almost_eq(plain.calculator.roll("atk", 1.0), 40.0, EPSILON, "LUK 0 不爆擊")
	assert_false(plain.calculator.last_crit, "沒有爆擊")


## 溢位爆傷（M-51.1）：面板爆擊率不封頂地加上這一下的爆擊加成，超過 100% 的部分 × 1.5 加進爆傷。
func test_crit_overflow_adds_crit_damage() -> void:
	var battle: Battle = _make_battle({"default_attributes": {"luk": 400}})
	assert_almost_eq(battle.stats.raw_crit_rate(), 1.2, EPSILON, "LUK 400 → 面板 120%")
	assert_almost_eq(battle.stats.crit_rate(), 1.0, EPSILON, "生效的仍是 100%")
	assert_almost_eq(battle.stats.crit_overflow_ratio, 1.5, EPSILON, "比例來自平衡區段")
	var amount: float = battle.calculator.roll("atk", 1.0)
	assert_almost_eq(amount, 40.0 * (1.5 + 0.2 * 1.5), EPSILON, "爆傷 1.5 + 溢位 20% × 1.5")
	# 必爆（破陣）＋提爾 +25%：加成相加，再加 1.0 → 總 245%。
	amount = battle.calculator.roll("atk", 1.0, 1.25)
	assert_almost_eq(amount, 40.0 * (1.5 + 1.45 * 1.5), EPSILON, "必爆與提爾相加後溢位")


## 沒有 crit_overflow_ratio 的平衡區段照舊（不轉換）。
func test_crit_overflow_missing_ratio_keeps_old_rule() -> void:
	var balance: Dictionary = GameData.balance.duplicate(true)
	(balance["combat_stats"] as Dictionary).erase("crit_overflow_ratio")
	var class_data: Dictionary = BASE_CLASS.duplicate(true)
	class_data["default_attributes"] = {"luk": 400}
	var map: ArenaMap = ArenaMap.from_layout(GameData.get_map("map_test_arena").get("layout", {}))
	var battle: Battle = Battle.new(
		map, class_data, GameData.map_monsters("map_test_arena"), balance, Rng.new(5)
	)
	GearFixture.equip(battle.stats, class_data)
	assert_almost_eq(battle.calculator.roll("atk", 1.0), 40.0 * 1.5, EPSILON, "不轉換")


## 破陣（forced_crit）與神祇的爆擊加成相加，不是取代。
func test_forced_crit_adds_to_skill_crit_bonus() -> void:
	var battle: Battle = _make_battle()
	var skill: SkillInstance = battle.learn_skill(GameData.get_skill("sw_bash"))
	skill.god = GodModifier.create(GameData.gods["god_tyr"])
	assert_almost_eq(skill.crit_bonus(), 0.25, EPSILON, "提爾 +25%")
	skill.forced_crit = true
	assert_almost_eq(skill.crit_bonus(), 1.25, EPSILON, "必爆再多算 1.0")


## 吸血額度設成 0（不設上限），只看吸血本身的規則；額度另有 test_lifesteal_limited_by_budget。
func test_lifesteal_counts_direct_hits_only() -> void:
	var battle: Battle = _make_battle_with_caps({"lifesteal_per_second": 0.0})
	battle.stats.block.add_modifier(Modifier.flat(StatIds.LIFESTEAL, 0.5, "test"))
	battle.run.hp = 50.0
	var enemies: EnemyManager = battle.enemies
	enemies.spawn(enemies.type_index_of("mob_test_brute"), Vector2(30.0, 30.0))
	enemies.spawn(enemies.type_index_of("mob_test_brute"), Vector2(-30.0, 30.0))
	battle.hits.clear()
	battle.hits.strike(enemies, 0, 20.0, "sw_basic")
	battle.hits.strike(enemies, 1, 30.0, "mg_fire", false, HitLog.TYPE_DOT)
	battle._resolve_hits()
	assert_almost_eq(battle.run.hp, 60.0, EPSILON, "直接命中 20 × 50% = 10；持續傷害不吸血")
	assert_almost_eq(battle.run.damage_by_source["mg_fire"], 30.0, EPSILON, "持續傷害仍記在來源底下")


## 溢出的傷害不吸血：怪物只剩 8 HP 時打 20，只回 8 × 50%；傷害數字與累計仍是 20。
func test_lifesteal_ignores_overkill() -> void:
	var battle: Battle = _make_battle_with_caps({"lifesteal_per_second": 0.0})
	battle.stats.block.add_modifier(Modifier.flat(StatIds.LIFESTEAL, 0.5, "test"))
	battle.run.hp = 50.0
	var enemies: EnemyManager = battle.enemies
	enemies.spawn(enemies.type_index_of("mob_test_brute"), Vector2(30.0, 30.0))
	enemies.hp[0] = 8.0
	battle.hits.clear()
	battle.hits.strike(enemies, 0, 20.0, "sw_basic")
	assert_almost_eq(battle.hits.amounts[0], 20.0, EPSILON, "記下的傷害是整下")
	assert_almost_eq(battle.hits.dealt[0], 8.0, EPSILON, "實際打掉 8")
	battle._resolve_hits()
	assert_almost_eq(battle.run.hp, 54.0, EPSILON, "8 × 50% = 4")
	assert_almost_eq(battle.run.damage_by_source["sw_basic"], 20.0, EPSILON, "累計傷害仍是 20")
	assert_false(battle.hits.strike(enemies, 0, 20.0, "sw_basic"), "死掉的怪不再記")


## 吸血受每秒額度限制（caps.lifesteal_per_second 3%）；擊殺回復不受限制。
func test_lifesteal_limited_by_budget() -> void:
	var battle: Battle = _make_battle_with_caps({"lifesteal_per_second": 0.03})
	battle.stats.block.add_modifier(Modifier.flat(StatIds.LIFESTEAL, 1.0, "test"))
	battle.run.max_hp = 1000.0
	battle.run.hp = 500.0
	var enemies: EnemyManager = battle.enemies
	enemies.spawn(enemies.type_index_of("mob_test_brute"), Vector2(30.0, 30.0))
	battle.hits.clear()
	battle.hits.strike(enemies, 0, 20.0, "sw_basic")
	battle._resolve_hits()
	assert_almost_eq(battle.run.hp, 520.0, EPSILON, "額度內：20 全回")
	battle.hits.clear()
	battle.hits.strike(enemies, 0, 20.0, "sw_basic")
	battle._resolve_hits()
	assert_almost_eq(battle.run.hp, 530.0, EPSILON, "同一瞬間只剩 10（最大 HP 3% = 30）")
	battle.run.advance(0.5)
	battle.hits.clear()
	battle.hits.strike(enemies, 0, 20.0, "sw_basic")
	battle._resolve_hits()
	assert_almost_eq(battle.run.hp, 545.0, EPSILON, "半秒回補 15")


## 承傷依 caps.damage_rounding：round 四捨五入（現行），none 不取整（舊規則）。
func test_damage_rounding_from_caps() -> void:
	var battle: Battle = _make_battle_with_caps({"damage_rounding": "round"})
	battle.stats.block.add_modifier(Modifier.flat(StatIds.EVASION_BONUS, -1.0, "test"))
	battle.stats.block.add_modifier(Modifier.flat(StatIds.DAMAGE_REDUCTION, 0.1, "test"))
	var before: float = battle.run.hp
	_contact(battle, [12.0])
	assert_almost_eq(before - battle.run.hp, 6.0, EPSILON, "(12 − 5) × 0.9 = 6.3 → 6")
	var old: Battle = _make_battle_with_caps({"damage_rounding": "none"})
	old.stats.block.add_modifier(Modifier.flat(StatIds.EVASION_BONUS, -1.0, "test"))
	old.stats.block.add_modifier(Modifier.flat(StatIds.DAMAGE_REDUCTION, 0.1, "test"))
	before = old.run.hp
	_contact(old, [12.0])
	assert_almost_eq(before - old.run.hp, 6.3, EPSILON, "none：不取整")


func test_natural_regen() -> void:
	var battle: Battle = _make_battle({"default_attributes": {"vit": 10}})
	assert_almost_eq(battle.stats.regen(), 1.0, EPSILON, "VIT 10 每秒回 1")
	battle.spawner.enabled = false
	battle.run.hp = 50.0
	for k: int in 120:
		battle.step(1.0 / 60.0, ViewFrame.from_rect(Rect2(-24.0, -14.0, 48.0, 28.0)))
	assert_almost_eq(battle.run.hp, 52.0, 0.01, "2 秒回 2")


func test_heal_never_exceeds_max() -> void:
	var run: RunState = RunState.new(
		100.0,
		{
			"xp_base": 5.0,
			"xp_linear": 4.0,
			"xp_quadratic": 0.6,
			"damage_per_level": 0.03,
			"hp_per_level": 0.005,
			"heal_ratio": 0.3
		}
	)
	run.hp = 95.0
	assert_almost_eq(run.heal(20.0), 5.0, EPSILON, "只回到滿")
	assert_eq(run.hp, 100.0, "滿血")
	run.take_hit(1000.0)
	assert_eq(run.heal(10.0), 0.0, "死亡後不回復")


func test_stats_from_class_data() -> void:
	var swordsman: Dictionary = GameData.get_class_data("swordsman")
	var stats: CharacterStats = CharacterStats.new(
		swordsman, CharacterStats.default_attributes(swordsman), GameData.balance
	)
	_wear_starter_gear(stats, swordsman)
	# 預設劍士：STR 13、初始武器 35 → ATK 74；護甲 2。
	assert_almost_eq(stats.atk(), 74.0, EPSILON, "近戰 ATK = 35 + 3 × 13")
	assert_almost_eq(stats.armor(), 2.0, EPSILON, "職業基礎護甲")
	var mage: Dictionary = GameData.get_class_data("mage")
	var mage_stats: CharacterStats = CharacterStats.new(
		mage, CharacterStats.default_attributes(mage), GameData.balance
	)
	_wear_starter_gear(mage_stats, mage)
	assert_almost_eq(mage_stats.matk(), 74.0, EPSILON, "MATK = 35 + 3 × 13")
	assert_almost_eq(mage_stats.armor(), 0.0, EPSILON, "魔法師護甲 0")
	assert_almost_eq(
		mage_stats.base_power("hybrid"), mage_stats.atk() + 74.0, EPSILON, "混合 = ATK + MATK"
	)


## 遊戲資料的職業：穿上初始裝備（取代原本的暫用武器）。
static func _wear_starter_gear(stats: CharacterStats, class_data: Dictionary) -> void:
	var catalog: GearCatalog = GearCatalog.from_game_data()
	GearLoadout.apply(
		stats, GearGenerator.new(catalog).starter_gear(class_data), catalog, class_data
	)
