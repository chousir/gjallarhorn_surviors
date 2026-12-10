extends "res://tests/fixtures/baseline_test.gd"
## 神祇（S1.6-05、S1.6-07）：資料的一致性、說明文字、每位神祇的行為（精煉 0 與較高精煉的精確數值）、
## tooltip。卡池（S1.6-06、SX-07）在 test_god_pool。
## 掛點直接呼叫（hits 只在 Battle.step 開頭清空，所以可以手動記一下再呼叫神祇），再各跑一段實際戰鬥
## 確認接線。職業數值自訂（ATK／MATK 40、素質全 0 → 爆擊率 0，傷害可精確比對）。

const GearFixture: GDScript = preload("res://tests/unit/gear_fixture.gd")

const EPSILON: float = 0.001
const DELTA: float = 1.0 / 60.0
const POWER: float = 40.0
const VIEW: Rect2 = Rect2(-24.0, -14.0, 48.0, 28.0)
const SWORDSMAN: Dictionary = {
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
const MAGE: Dictionary = {
	"id": "mage",
	"attack_type": "ranged",
	"default_weapon": "staff",
	"default_shield": false,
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


func _setup(class_data: Dictionary) -> void:
	_battle = Battle.new(
		ArenaMap.from_layout(OPEN_MAP),
		class_data,
		GameData.map_monsters("map_test_arena"),
		GameData.balance,
		Rng.new(9),
		GameData.skills
	)
	GearFixture.equip(_battle.stats, class_data)
	_battle.spawner.enabled = false
	_battle.player_damage_enabled = false
	_battle.affix_table = GameData.affixes
	_battle.set_item_table(GameData.run_items)
	_battle.god_table = GameData.gods
	_brute = _battle.enemies.type_index_of("mob_test_brute")
	_grunt = _battle.enemies.type_index_of("mob_test_grunt")


func _silence_basic() -> void:
	_battle.attack.multiplier = 0.0
	_battle.attack.cooldown = 999.0


## 學技能並掛上它的神祇（refine 層精煉）。
func _with_god(skill_id: String, refine: int = 0) -> SkillInstance:
	var skill: SkillInstance = _battle.learn_skill(GameData.get_skill(skill_id))
	var god_id: String = str(GameData.get_skill(skill_id).get("god", ""))
	assert_true(_battle.add_god(god_id), "取得 %s" % god_id)
	_battle.god.refine = refine
	_battle.god.on_attach(_battle)
	return skill


## 不會走動、HP 很多的假人。
func _dummy(at: Vector2, type_index: int = -1) -> int:
	var kind: int = _brute if type_index < 0 else type_index
	var index: int = _battle.enemies.spawn(kind, at)
	_battle.enemies.statuses.apply_stun(index, kind, 999.0)
	_battle.enemies.hp[index] = 100000.0
	# 範圍查詢用的空間格只在 EnemyManager.step 裡重建；手動呼叫神祇前先重建，新生成的怪才查得到。
	_battle.enemies.grid.rebuild(_battle.enemies.positions, _battle.enemies.count)
	return index


func _run(seconds: float) -> void:
	for k: int in roundi(seconds / DELTA):
		_battle.step(DELTA, ViewFrame.from_rect(VIEW))


## 手動記一下 source 的命中，再呼叫神祇的 on_hit。回傳 hits 的索引。
func _hit(index: int, amount: float, source: String) -> int:
	_battle.hits.strike(_battle.enemies, index, amount, source)
	var k: int = _battle.hits.size() - 1
	_battle.god.on_hit(_battle, k)
	return k


## hits 裡打在 index 身上、來源 source 的傷害合計（從 since 筆開始）。
func _dealt(index: int, source: String, since: int = 0) -> float:
	var total: float = 0.0
	for k: int in range(since, _battle.hits.size()):
		if _battle.hits.indices[k] == index and _battle.hits.sources[k] == source:
			total += _battle.hits.amounts[k]
	return total


func _damage_of(skill_id: String) -> float:
	return float(_battle.run.damage_by_source.get(skill_id, 0.0))


# ---- 資料 ----


## 轉化神祇（data/draft/gods.json 裡沒寫 kind 的；一般神祇在 test_god_blessings，雙效神祇另外檢查）。
func _transform_gods() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for god_id: String in GameData.gods:
		if RunBlessings.is_transform(GameData.gods[god_id]):
			result.append(GameData.gods[god_id])
	return result


func test_every_skill_god_points_back() -> void:
	use_live_data()
	var checked: int = 0
	for skill_id: String in GameData.skills:
		var skill: Dictionary = GameData.skills[skill_id]
		var god_id: String = str(skill.get("god", ""))
		if god_id.is_empty():
			continue
		checked += 1
		assert_true(GameData.gods.has(god_id), "%s 的神祇 %s 在 draft/gods.json" % [skill_id, god_id])
		var god: Dictionary = GameData.gods.get(god_id, {})
		assert_eq(str(god.get("skill", "")), skill_id, "%s 指回 %s" % [god_id, skill_id])
		assert_eq(str(god.get("class", "")), str(skill.get("class", "")), "%s 的職業" % god_id)
	assert_eq(checked, _transform_gods().size(), "每位轉化神祇都有技能指向它")
	for data: Dictionary in _transform_gods():
		assert_true(GodModifier.is_implemented(data), "%s 已實作" % data["id"])


func test_implemented_gods_per_class() -> void:
	var counts: Dictionary = {}
	for data: Dictionary in _transform_gods():
		if GodModifier.is_implemented(data):
			var class_id: String = str(data.get("class", ""))
			counts[class_id] = int(counts.get(class_id, 0)) + 1
	assert_eq(int(counts.get("swordsman", 0)), 6, "劍士 6 位")
	assert_eq(int(counts.get("mage", 0)), 6, "魔法師 6 位")
	for data: Dictionary in _transform_gods():
		assert_true(GodModifier.is_implemented(data), "%s 已實作" % data["id"])
	assert_eq(_transform_gods().size(), 12, "轉化神祇 12 位")
	assert_eq(GameData.gods.size(), 21, "加上 6 位一般神祇（另見 test_god_blessings）與 3 位雙效神祇")


## 雙效神祇（SX-30）：三位、各兩個詞條；卡池行為在 test_fortune_gods。
func test_fortune_gods_are_recognized() -> void:
	use_live_data()
	var fortune: PackedStringArray = []
	for god_id: String in GameData.gods:
		var data: Dictionary = GameData.gods[god_id]
		if RunBlessings.is_fortune(data):
			fortune.append(god_id)
			assert_eq(RunBlessings.affixes_of(data).size(), 2, "%s 有兩個詞條" % god_id)
			assert_false(RunBlessings.is_blessing(data), "%s 不是一般神祇" % god_id)
			assert_false(RunBlessings.is_transform(data), "%s 不是轉化神祇" % god_id)
			assert_false(GodModifier.is_implemented(data), "%s 不當成轉化神祇建立" % god_id)
	assert_eq(fortune, PackedStringArray(["god_njord", "god_freyr", "god_fulla"]), "三位雙效神祇")
	_setup(SWORDSMAN)
	var context: DraftContext = _battle.draft_context()
	assert_eq(context.fortune_gods.size(), 3, "卡池的狀態快照認得雙效神祇")


## 每位神祇的說明在精煉 0 與上限都填好數值（資料的 text 與 GOD_<ID>_DESC 的 %s 數量不合時會漏填）。
func test_every_description_fills_values() -> void:
	use_live_data()
	var max_refine: int = int(GameData.get_balance_section("gods")["max_refine"])
	for data: Dictionary in _transform_gods():
		var god_id: String = str(data["id"])
		var god: GodModifier = GodModifier.new()
		god.data = data
		god.id = god_id
		var template: String = TranslationServer.translate("GOD_%s_DESC" % god_id.to_upper())
		assert_ne(template, "GOD_%s_DESC" % god_id.to_upper(), "%s 有說明" % god_id)
		assert_eq(
			template.count("%s"), (data.get("text", []) as Array).size(), "%s 的 text 數量" % god_id
		)
		for refine: int in [0, max_refine]:
			god.refine = refine
			var text: String = god.description()
			assert_false(text.contains("%s"), "%s 精煉 %d：%s" % [god_id, refine, text])
		assert_ne(GodModifier.name_of(god_id), "GOD_%s_NAME" % god_id.to_upper(), "%s 有名稱" % god_id)


func test_tooltip_shows_god_and_skill_crit() -> void:
	_setup(SWORDSMAN)
	var bash: SkillInstance = _with_god("sw_bash")
	var lines: PackedStringArray = SkillTooltip.lines(_battle, bash)
	var crit: String = (
		SkillTooltip.tr_key("UI_TOOLTIP_CRIT") % ((_battle.stats.crit_rate() + 0.1) * 100.0)
	)
	assert_true(lines.has(crit), "狂擊的爆擊率含提爾的 +10%%（%s）" % crit)
	assert_true(" ".join(lines).contains(GodModifier.name_of("god_tyr")), "寫著神祇")
	var basic: PackedStringArray = SkillTooltip.basic_lines(_battle)
	var plain: String = SkillTooltip.tr_key("UI_TOOLTIP_CRIT") % (_battle.stats.crit_rate() * 100.0)
	assert_true(basic.has(plain), "普攻的爆擊率不受影響")


## M-13：Lv.1（精煉 0）是神祇的基礎效果，每精煉一層再加一次（03-formulas.md 第 14 節）。
func test_value_scales_with_refine() -> void:
	var tyr: GodModifier = GodModifier.create(GameData.gods["god_tyr"])
	assert_almost_eq(tyr.crit_bonus(), 0.1, EPSILON, "精煉 0：爆擊率 +10%")
	assert_almost_eq(tyr.crit_damage_bonus(), 0.3, EPSILON, "精煉 0：爆擊傷害 +30%")
	tyr.refine = 4
	assert_almost_eq(tyr.crit_bonus(), 0.3, EPSILON, "精煉 4：+10% + 4 × 5%")
	assert_almost_eq(tyr.crit_damage_bonus(), 0.7, EPSILON, "精煉 4：+30% + 4 × 10%")
	var ymir: GodModifier = GodModifier.create(GameData.gods["god_ymir"])
	ymir.refine = 9
	assert_almost_eq(ymir.value("pulses"), 10.0, EPSILON, "精煉 9：脈動 2 + 8 → 上限 10")
	ymir.refine = 10
	assert_almost_eq(ymir.value("pulses"), 10.0, EPSILON, "上限 10 次")


# ---- 劍士 ----


func test_tyr_bash_crits() -> void:
	_setup(SWORDSMAN)
	_silence_basic()
	var bash: SkillInstance = _with_god("sw_bash")
	var index: int = _dummy(Vector2(2.0, 0.0))
	_battle.enemies.hp[index] = 1e12
	var samples: int = 2000
	var crits: int = 0
	var crit_amount: float = POWER * 2.2 * (_battle.stats.crit_damage() + 0.3)
	for n: int in samples:
		SkillBehavior.strike(_battle, bash, index)
		var k: int = _battle.hits.size() - 1
		if _battle.hits.crits[k] != 0:
			crits += 1
			assert_almost_eq(_battle.hits.amounts[k], crit_amount, 0.01, "爆擊傷害含 +30%")
	assert_between(float(crits) / samples, 0.075, 0.125, "爆擊率約 10%%（%d／%d）" % [crits, samples])
	# 其他技能（普攻）不受影響。
	_battle.calculator.roll(CharacterStats.SCALING_ATK, 1.0)
	assert_almost_eq(_battle.stats.crit_rate(), 0.0, EPSILON, "角色本身的爆擊率沒變")


## M-14：蘇爾特改掛嗜血連斬：多斬 2 下，每層傷害 +20%。
func test_surtr_blood_flurry_more_hits() -> void:
	_setup(SWORDSMAN)
	_silence_basic()
	var flurry: SkillInstance = _with_god("sw_blood_flurry")
	assert_almost_eq(flurry.param("hits"), 5.0, EPSILON, "連斬 3 + 2 下")
	assert_almost_eq(flurry.multiplier(), 0.9, EPSILON, "精煉 0 不加傷害")
	_battle.god.refine = 5
	assert_almost_eq(flurry.param("hits"), 5.0, EPSILON, "精煉不再加下數")
	assert_almost_eq(flurry.multiplier(), 0.9 * 2.0, EPSILON, "精煉 5：傷害 × (1 + 5 × 0.2)")
	_battle.god.refine = 0
	_battle.run.lifesteal_budget = HealBudget.new(0.0)
	_dummy(Vector2(2.0, 0.0))
	_run(DELTA * 2.0)
	assert_eq(flurry.cast_count, 1, "發動")
	assert_almost_eq(_damage_of("sw_blood_flurry"), POWER * 0.9 * 5.0, EPSILON, "實戰中連斬 5 下")


## M-12、M-51.2：維達改掛盾牌猛擊：震擊半徑 +1.5 公尺（每層再 +0.4），每層傷害 +25%。
func test_vidar_shield_slam_wider_shock() -> void:
	_setup(SWORDSMAN)
	_silence_basic()
	var slam: SkillInstance = _with_god("sw_shield_slam")
	var base: float = slam.multiplier()
	assert_almost_eq(slam.param("shock_radius"), 4.0, EPSILON, "震擊半徑 2.5 + 1.5")
	_battle.god.refine = 4
	assert_almost_eq(slam.param("shock_radius"), 5.6, EPSILON, "精煉 4：2.5 + 1.5 + 4 × 0.4")
	assert_almost_eq(slam.multiplier(), base * 2.0, EPSILON, "精煉 4：傷害 × (1 + 4 × 0.25)")
	_battle.god.refine = 0
	_battle.stats.has_shield = true
	var target: int = _dummy(Vector2(2.0, 0.0))
	var near: int = _dummy(Vector2(2.0, 3.5))
	var far: int = _dummy(Vector2(2.0, -5.5))
	_run(DELTA * 2.0)
	assert_eq(slam.cast_count, 1, "持盾就施放")
	assert_lt(_battle.enemies.hp[near], 100000.0, "3.5 公尺處在加大的震擊範圍內")
	assert_almost_eq(_battle.enemies.hp[far], 100000.0, EPSILON, "5.5 公尺外沒震到")
	assert_lt(_battle.enemies.hp[target], 100000.0, "主目標")


func test_ullr_sword_wave_splits() -> void:
	_setup(SWORDSMAN)
	_silence_basic()
	var wave: SkillInstance = _with_god("sw_sword_wave")
	assert_eq(wave.count(), 5, "劍氣 3 + 2 道")
	assert_almost_eq(wave.param("spread_deg"), 60.0, EPSILON, "散開角度 × 3")
	assert_almost_eq(wave.multiplier(), 1.4, EPSILON, "精煉 0 不加傷害")
	_battle.god.refine = 5
	assert_almost_eq(wave.multiplier(), 1.4 * 1.4, EPSILON, "精煉 5：傷害 × 1.4")
	_dummy(Vector2(6.0, 0.0))
	_run(DELTA * 2.0)
	assert_eq(_battle.projectiles.count, 5, "實際發射 5 道")


func test_heimdall_reflects_provoked_attackers() -> void:
	_setup(SWORDSMAN)
	_silence_basic()
	_with_god("sw_provoke")
	var provoked: int = _dummy(Vector2(1.0, 0.0))
	var calm: int = _dummy(Vector2(-1.0, 0.0))
	_battle.enemies.statuses.apply_vulnerable(provoked, 0.25, 5.0)
	_battle.god.on_player_hit(_battle, provoked)
	_battle.god.on_player_hit(_battle, calm)
	assert_almost_eq(
		_dealt(provoked, "sw_provoke"), POWER * 0.3 * 1.25, EPSILON, "反傷 ATK × 0.3（再吃易傷 25%）"
	)
	assert_almost_eq(_dealt(calm, "sw_provoke"), 0.0, EPSILON, "沒被挑釁的不反傷")
	_battle.god.refine = 4
	var since: int = _battle.hits.size()
	_battle.god.on_player_hit(_battle, provoked)
	assert_almost_eq(
		_dealt(provoked, "sw_provoke", since),
		POWER * 1.5 * 1.25,
		EPSILON,
		"精煉 4：ATK × (0.3 + 4 × 0.3)"
	)
	# 實際戰鬥：會出手的怪走過來被挑釁，打玩家時受到反傷。
	_setup(SWORDSMAN)
	_silence_basic()
	_with_god("sw_provoke")
	var walker: int = _battle.enemies.spawn(_grunt, Vector2(3.0, 0.0))
	_battle.enemies.hp[walker] = 100000.0
	_run(5.0)
	assert_gt((_battle.god as GodReflect).reflected, 0, "實戰中反傷")
	assert_gt(_damage_of("sw_provoke"), 0.0, "反傷記在挑釁名下")


## 反傷記在挑釁名下，但不可以再觸發挑釁的易傷與拉近：挑釁一次之後 5 秒，易傷就該結束（冷卻 10 秒內不會再放）。
func test_heimdall_reflect_does_not_extend_provoke() -> void:
	_setup(SWORDSMAN)
	_silence_basic()
	var provoke: SkillInstance = _with_god("sw_provoke")
	var walker: int = _battle.enemies.spawn(_grunt, Vector2(3.0, 0.0))
	_battle.enemies.hp[walker] = 100000.0
	while provoke.cast_count == 0:
		_run(DELTA)
	_run(5.5)
	assert_eq(provoke.cast_count, 1, "冷卻中沒有再放")
	assert_gt((_battle.god as GodReflect).reflected, 1, "這段時間反傷了好幾次")
	assert_almost_eq(
		_battle.enemies.statuses.vulnerability(walker), 0.0, EPSILON, "易傷在 5 秒後結束（反傷沒有延長它）"
	)


func test_fenrir_blood_low_hp_whirlwind() -> void:
	_setup(SWORDSMAN)
	_silence_basic()
	var whirl: SkillInstance = _with_god("sw_whirlwind")
	assert_almost_eq(whirl.area(), 2.8, EPSILON, "HP 滿時範圍不變")
	_battle.run.hp = _battle.run.max_hp * 0.4
	assert_almost_eq(whirl.area(), 2.8 * 1.25, EPSILON, "HP 低於 50%：範圍 × 1.25")
	var index: int = _dummy(Vector2(1.0, 0.0))
	var before: float = _battle.run.hp
	_hit(index, 100.0, "sw_whirlwind")
	assert_almost_eq(_battle.run.hp - before, 1.5, EPSILON, "回復傷害的 1.5%（WP6A.9）")
	_battle.god.refine = 10
	assert_almost_eq(whirl.area(), 2.8 * 2.05, EPSILON, "精煉 10：範圍 × (1.25 + 10 × 0.08)")
	assert_almost_eq(_battle.god.value("lifesteal"), 0.045, EPSILON, "精煉 10：吸血 1.5% + 10 × 0.3%")
	_battle.god.refine = 0
	_battle.run.hp = _battle.run.max_hp
	before = _battle.run.hp
	_hit(index, 100.0, "sw_whirlwind")
	assert_almost_eq(_battle.run.hp, before, EPSILON, "HP 高時不吸血")
	# 實際戰鬥：區域半徑依當下的 HP 變化。
	_run(DELTA * 2.0)
	assert_eq(_battle.zones.count(), 1, "旋風斬開始")
	assert_almost_eq(_battle.zones.radii[0], 2.8, EPSILON, "HP 滿")
	_battle.run.hp = _battle.run.max_hp * 0.3
	_run(DELTA)
	assert_almost_eq(_battle.zones.radii[0], 3.5, EPSILON, "HP 掉下來後範圍變大")


# ---- 魔法師 ----


## M-15：洛基：環繞火焰多 2 顆，每層大小與傷害各 +10%。
func test_loki_more_orbs() -> void:
	_setup(MAGE)
	_silence_basic()
	var orbit: SkillInstance = _with_god("mg_fire_orbit")
	var base: float = orbit.multiplier()
	assert_eq(orbit.count(), 5, "火球 3 + 2 顆")
	assert_almost_eq(orbit.area(), 0.55, EPSILON, "精煉 0 大小不變")
	_battle.god.refine = 5
	assert_eq(orbit.count(), 5, "精煉不再加顆數")
	assert_almost_eq(orbit.area(), 0.55 * 1.5, EPSILON, "精煉 5：× 1.5")
	assert_almost_eq(orbit.multiplier(), base * 1.5, EPSILON, "精煉 5：傷害 × 1.5")
	_dummy(Vector2(2.6, 0.0))
	_run(DELTA * 2.0)
	assert_eq(_battle.orbits.positions.size(), 5, "實際環繞 5 顆")


## M-16：巴德爾：火球術每層傷害 +20%；命中 0.5 秒後再爆炸一次，倍率 60%（每層 +12%，是本體傷害的比例）。
func test_baldr_fire_ball_blasts_again() -> void:
	_setup(MAGE)
	_silence_basic()
	var ball: SkillInstance = _with_god("mg_fire_ball")
	var target: int = _dummy(Vector2(6.0, 0.0))
	var near: int = _dummy(Vector2(7.5, 1.0))
	var far: int = _dummy(Vector2(6.0, 6.0))
	_hit(target, 10.0, "mg_fire_ball")
	var since: int = _battle.hits.size()
	_battle.god.step(_battle, 0.4)
	assert_eq(_battle.hits.size(), since, "0.5 秒前不爆")
	_battle.god.step(_battle, 0.1)
	var blast: float = POWER * 1.6 * 0.6
	assert_almost_eq(
		_dealt(target, "mg_fire_ball", since), blast, EPSILON, "原目標也被炸：MATK × 1.6 × 0.6"
	)
	assert_almost_eq(_dealt(near, "mg_fire_ball", since), blast, EPSILON, "爆炸範圍內")
	assert_almost_eq(_dealt(far, "mg_fire_ball", since), 0.0, EPSILON, "範圍外沒事")
	_battle.god.refine = 5
	assert_almost_eq(ball.multiplier(), 1.6 * 2.0, EPSILON, "精煉 5：火球術 × (1 + 5 × 0.2)")
	since = _battle.hits.size()
	_hit(target, 10.0, "mg_fire_ball")
	_battle.god.step(_battle, 0.5)
	assert_almost_eq(
		_dealt(near, "mg_fire_ball", since + 1),
		POWER * 1.6 * 2.0 * 1.2,
		EPSILON,
		"精煉 5：本體 × 2.0，再爆 × (0.6 + 5 × 0.12)"
	)
	_run(3.0)
	assert_eq(ball.cast_count, 1, "發動一次")
	assert_eq((_battle.god as GodSecondBlast).blasts, 3, "實戰中再爆一次")


## M-17：絲卡蒂改成純加成：暴風雪範圍 × 1.1、傷害 × 1.15，每層各再 +10%、+15%。
func test_skadi_blizzard_bigger_and_stronger() -> void:
	_setup(MAGE)
	_silence_basic()
	var blizzard: SkillInstance = _battle.learn_skill(GameData.get_skill("mg_blizzard"))
	var area: float = blizzard.area()
	var base: float = blizzard.multiplier()
	assert_true(_battle.add_god("god_skadi"), "取得絲卡蒂")
	assert_almost_eq(blizzard.area(), area * 1.1, EPSILON, "Lv.1：範圍 × 1.1")
	assert_almost_eq(blizzard.multiplier(), base * 1.15, EPSILON, "Lv.1：傷害 × 1.15")
	_battle.god.refine = 9
	assert_almost_eq(blizzard.area(), area * 2.0, EPSILON, "精煉 9：範圍 × 2.0")
	assert_almost_eq(blizzard.multiplier(), base * 2.5, EPSILON, "精煉 9：傷害 × 2.5")


func test_ymir_frost_nova_pulses() -> void:
	_setup(MAGE)
	_silence_basic()
	var nova: SkillInstance = _with_god("mg_frost_nova")
	var index: int = _dummy(Vector2(2.0, 0.0))
	_battle.god.on_cast(_battle, nova)
	_battle.god.step(_battle, 0.6)
	assert_almost_eq(
		_dealt(index, "mg_frost_nova"), POWER * 1.4 * 0.6, EPSILON, "第一次脈動：MATK × 1.4 × 0.6"
	)
	assert_ne(_battle.enemies.statuses.flags[index] & EnemyStatuses.FLAG_FREEZE, 0, "脈動也凍結")
	_battle.god.step(_battle, 0.6)
	assert_almost_eq(_dealt(index, "mg_frost_nova"), 2.0 * POWER * 1.4 * 0.6, EPSILON, "共兩次")
	_battle.god.refine = 5
	var since: int = _battle.hits.size()
	_battle.god.on_cast(_battle, nova)
	_battle.god.step(_battle, 0.6)
	assert_almost_eq(
		_dealt(index, "mg_frost_nova", since), POWER * 1.4 * 1.2, EPSILON, "精煉 5：× (0.6 + 5 × 0.12)"
	)
	assert_almost_eq(_battle.god.value("pulses"), 7.0, EPSILON, "精煉 5：脈動 2 + 5 次")
	_setup(MAGE)
	_silence_basic()
	_with_god("mg_frost_nova")
	_dummy(Vector2(2.0, 0.0))
	_run(4.0)
	assert_eq((_battle.god as GodPulse).pulses_done, 2, "實戰中脈動兩次")


func test_odin_more_bolts() -> void:
	_setup(MAGE)
	_silence_basic()
	var bolts: SkillInstance = _with_god("mg_einherjar_bolts")
	var base: float = bolts.multiplier()
	assert_eq(bolts.count(), 6, "英靈彈 4 + 2 發（M-51.3）")
	assert_almost_eq(bolts.param("turn_rate"), 9.0, EPSILON, "轉向 × 1.5")
	_battle.god.refine = 5
	assert_almost_eq(bolts.multiplier(), base * 1.4, EPSILON, "精煉 5：傷害 × 1.4")
	_dummy(Vector2(2.0, 8.0))
	_run(DELTA * 2.0)
	assert_eq(_battle.projectiles.count, 6, "實際發射 6 發")


## M-20：索爾改成純加成：雷暴範圍 × 1.1、傷害 × 1.1，每層各再 +10%。
func test_thor_thunderstorm_bigger_and_stronger() -> void:
	_setup(MAGE)
	_silence_basic()
	var storm: SkillInstance = _battle.learn_skill(GameData.get_skill("mg_thunderstorm"))
	var area: float = storm.area()
	var base: float = storm.multiplier()
	assert_true(_battle.add_god("god_thor"), "取得索爾")
	assert_almost_eq(storm.area(), area * 1.1, EPSILON, "Lv.1：範圍 × 1.1")
	assert_almost_eq(storm.multiplier(), base * 1.1, EPSILON, "Lv.1：傷害 × 1.1")
	_battle.god.refine = 9
	assert_almost_eq(storm.area(), area * 2.0, EPSILON, "精煉 9：範圍 × 2.0")
	assert_almost_eq(storm.multiplier(), base * 2.0, EPSILON, "精煉 9：傷害 × 2.0")
	_battle.god.refine = 0
	_dummy(Vector2(4.0, 0.0))
	_run(storm.cast_time(_battle.stats) + 1.0)
	assert_gt(_damage_of("mg_thunderstorm"), 0.0, "實戰中雷暴照常打")
