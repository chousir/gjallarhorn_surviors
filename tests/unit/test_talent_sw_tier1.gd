extends "res://tests/fixtures/baseline_test.gd"
## 劍士 1 轉天賦的新機制（classes.md §4.1、M-44）：狂戰怒吼視同殘血（第 3 點⑥）、斷刃深創與熾刃共鳴的
## 跳傷倍率（on_hit 的 scale）、斬血重勢（對流血中的怪）、嗜血撕裂（爆擊上流血，crit_status）。
## 劍士用正式的職業資料與初始裝備，天賦直接給配點（加點規則在 test_talent_tree）。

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


## 狂戰怒吼（M-44 第 3 點⑥）：生效期間視同至少少了 50% HP——背水、飲血成立，血怒至少 5 份；
## HP 更低時照實際算；怒吼結束、HP 回滿就移除。
func test_roar_counts_as_low_hp() -> void:
	_apply({"tal_sw_back_to_wall": 3, "tal_sw_drink_blood": 3, "tal_sw_blood_rage": 1})
	var roar: SkillInstance = _battle.learn_skill(GameData.get_skill("sw_berserk_roar"))
	_battle.talent_runtime.step(_battle)
	assert_eq(_live(StatIds.HASTE), 0.0, "滿血、沒有怒吼")
	roar.behavior.fire(_battle, roar, EnemyManager.NONE, Vector2.ZERO)
	_battle.talent_runtime.step(_battle)
	assert_almost_eq(_battle.run.hp, _battle.run.max_hp, EPSILON, "實際上還是滿血")
	assert_almost_eq(_live(StatIds.HASTE), 18.0 + 15.0, EPSILON, "背水 18 + 血怒 5 份 15")
	assert_almost_eq(_live(StatIds.DAMAGE_BONUS), 0.15 + 0.15, EPSILON, "背水 15% + 血怒 15%")
	assert_almost_eq(_live(StatIds.LIFESTEAL), 0.03, EPSILON, "飲血")
	_battle.run.hp = _battle.run.max_hp * 0.25
	_battle.talent_runtime.step(_battle)
	assert_almost_eq(_live(StatIds.HASTE), 18.0 + 21.0, EPSILON, "少 75%：血怒照實際 7 份")
	roar.effect_remaining = 0.0
	_battle.run.hp = _battle.run.max_hp
	_battle.talent_runtime.step(_battle)
	assert_eq(_live(StatIds.HASTE), 0.0, "怒吼結束、滿血")


## 斷刃深創、熾刃共鳴：狂擊、劍氣斬的流血與烈焰爆斬的燃燒跳傷 × (1 + scale)；熾刃共鳴另給烈焰爆斬冷卻點數。
func test_dot_scale_talents() -> void:
	_apply({"tal_sw_blade_bleed": 3, "tal_sw_flame_edge": 2})
	var bash: SkillInstance = _battle.learn_skill(GameData.get_skill("sw_bash"))
	var bleed: Dictionary = _find_status(bash.on_hit(), "bleed")
	assert_almost_eq(float(bleed.get("scale", 0.0)), 0.36, EPSILON, "12% × 3")
	assert_eq(int(bleed.get("stacks", 0)), 2, "原本的 2 層不變")
	var wave: SkillInstance = _battle.learn_skill(GameData.get_skill("sw_sword_wave"))
	assert_almost_eq(float(_find_status(wave.on_hit(), "bleed").get("scale", 0.0)), 0.36, EPSILON)
	var burst: SkillInstance = _battle.learn_skill(GameData.get_skill("sw_flame_burst"))
	assert_almost_eq(float(_find_status(burst.on_hit(), "burn").get("scale", 0.0)), 0.2, EPSILON)
	assert_almost_eq(float(burst.talent_affixes.get("cooldown", 0.0)), 12.0, EPSILON, "6 × 2")
	assert_true(_find_status(bash.on_hit(), "burn").is_empty(), "狂擊不會因此上燃燒")
	var statuses: EnemyStatuses = _battle.enemies.statuses
	var enemy: int = _dummy(Vector2(3.0, 0.0))
	_battle.skills.apply_statuses(_battle, bash, enemy, 150.0, 100.0)
	var slot: int = enemy * EnemyStatuses.DOT_KINDS + EnemyStatuses.Dot.BLEED
	var dot_bonus: float = 1.0 + _battle.stats.bonus(StatIds.DOT_BONUS)
	assert_almost_eq(
		statuses.dot_damage[slot],
		100.0 * dot_bonus * statuses.dot_ratio(EnemyStatuses.Dot.BLEED) * 1.36,
		EPSILON,
		"單層跳傷 = 未爆擊傷害 × 流血倍率 × 1.36"
	)
	assert_eq(statuses.dot_stacks[slot], 2)


## 斬血重勢：對流血中的怪的直接命中 +12%（2 級）；沒流血的怪、持續傷害不加。
func test_heavy_impact_vs_bleeding() -> void:
	_apply({"tal_sw_heavy_impact": 2})
	var hits: HitLog = _battle.hits
	hits.refresh_status_bonuses(_battle.stats)
	assert_almost_eq(hits.bonus_vs_bleeding, 0.12, EPSILON)
	var bleeding: int = _dummy(Vector2(3.0, 0.0))
	var clean: int = _dummy(Vector2(-3.0, 0.0))
	_battle.enemies.statuses.apply_dot(bleeding, EnemyStatuses.Dot.BLEED, 1.0, 3.0, "test")
	hits.clear()
	hits.strike(_battle.enemies, bleeding, 100.0, "test")
	hits.strike(_battle.enemies, clean, 100.0, "test")
	hits.strike(_battle.enemies, bleeding, 100.0, "test", false, HitLog.TYPE_DOT)
	assert_almost_eq(hits.amounts[0], hits.amounts[1] * 1.12, EPSILON, "流血中 +12%")
	assert_almost_eq(hits.amounts[2], hits.amounts[1], EPSILON, "持續傷害不加")


## 嗜血撕裂：揮砍、旋風斬的爆擊依等級 35%／70%／100% 上 1 層流血（單層跳傷 = 未爆擊傷害 × 流血倍率）；
## 沒爆擊、別的技能、[first, end) 之外的命中不觸發。
func test_bleed_edge() -> void:
	var node: Dictionary = _tree.nodes["tal_sw_bleed_edge"]
	assert_eq(TalentText.values(node, 1, {})[0], "35%")
	assert_eq(TalentText.values(node, 2, {})[0], "70%")
	assert_eq(TalentText.values(node, 3, {})[0], "100%")
	_apply({"tal_sw_bleed_edge": 1})
	assert_almost_eq(float(_battle.talents.crit_statuses["sw_basic"][0]["chance"]), 0.35, EPSILON)
	_apply({"tal_sw_bleed_edge": 3})
	assert_almost_eq(
		float(_battle.talents.crit_statuses["sw_whirlwind"][0]["chance"]), 1.0, EPSILON
	)
	var statuses: EnemyStatuses = _battle.enemies.statuses
	var enemy: int = _dummy(Vector2(3.0, 0.0))
	var hits: HitLog = _battle.hits
	var physical: int = HitLog.TYPE_PHYSICAL
	var neutral: int = ElementIds.NEUTRAL
	hits.clear()
	hits.strike(_battle.enemies, enemy, 300.0, "sw_basic", true, physical, neutral, 1.5)
	hits.strike(_battle.enemies, enemy, 300.0, "sw_basic")
	hits.strike(_battle.enemies, enemy, 300.0, "sw_bash", true, physical, neutral, 1.5)
	_battle.talent_runtime.after_hits(_battle, 0, hits.size())
	assert_eq(_battle.talent_runtime.crit_procs, 1, "只有揮砍的爆擊")
	var slot: int = enemy * EnemyStatuses.DOT_KINDS + EnemyStatuses.Dot.BLEED
	assert_eq(statuses.dot_stacks[slot], 1)
	assert_eq(statuses.dot_source[slot], "sw_basic")
	var dot_bonus: float = 1.0 + _battle.stats.bonus(StatIds.DOT_BONUS)
	assert_almost_eq(
		statuses.dot_damage[slot],
		200.0 * dot_bonus * statuses.dot_ratio(EnemyStatuses.Dot.BLEED),
		EPSILON,
		"未爆擊的 200"
	)
	var first: int = hits.size()
	hits.strike(_battle.enemies, enemy, 300.0, "sw_whirlwind", true, physical, neutral, 1.5)
	_battle.talent_runtime.after_hits(_battle, first, hits.size())
	assert_eq(_battle.talent_runtime.crit_procs, 2, "旋風斬；之前的命中不再算")
	assert_eq(statuses.dot_stacks[slot], 2)


## 嗜血撕裂接在實際的戰鬥步驟上：揮砍與旋風斬的爆擊命中的來源 ID 對得上，流血記在它們名下。
func test_bleed_edge_in_battle() -> void:
	_apply({"tal_sw_bleed_edge": 3})
	_battle.stats.block.add_modifier(
		Modifier.flat(StatIds.CRIT_BONUS, 10.0, "test", Modifier.SourceKind.BUFF)
	)
	_battle.learn_skill(GameData.get_skill("sw_whirlwind"))
	var near: int = _dummy(Vector2(1.5, 0.0))
	var other: int = _dummy(Vector2(-1.5, 0.5))
	var sources: Dictionary = {}
	var statuses: EnemyStatuses = _battle.enemies.statuses
	for k: int in 120:
		_battle.step(1.0 / 60.0, ViewFrame.from_rect(Rect2(-24.0, -14.0, 48.0, 28.0)))
		for index: int in [near, other]:
			var slot: int = index * EnemyStatuses.DOT_KINDS + EnemyStatuses.Dot.BLEED
			if statuses.dot_remaining[slot] > 0.0:
				sources[statuses.dot_source[slot]] = true
	assert_gt(_battle.talent_runtime.crit_procs, 0)
	assert_true(sources.has(_battle.attack.id), "揮砍：%s" % [sources.keys()])
	assert_true(sources.has("sw_whirlwind"), "旋風斬：%s" % [sources.keys()])


## 這一步由 TalentRuntime 加上的修正（來源 talent_live）的總和。
func _live(stat: StringName) -> float:
	var sum: float = 0.0
	for modifier: Modifier in _battle.stats.block.modifiers_of(stat):
		if modifier.source_id == TalentRuntime.SOURCE:
			sum += modifier.value
	return sum


func _dummy(position: Vector2) -> int:
	var index: int = _battle.enemies.spawn(
		_battle.enemies.type_index_of("mob_test_brute"), position
	)
	_battle.enemies.hp[index] = 1.0e9
	_battle.enemies.grid.rebuild(_battle.enemies.positions, _battle.enemies.count)
	return index


static func _find_status(list: Variant, status: String) -> Dictionary:
	if list is Array:
		for entry: Variant in list:
			if entry is Dictionary and str((entry as Dictionary).get("status", "")) == status:
				return entry
	return {}
