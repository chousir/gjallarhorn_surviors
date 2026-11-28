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
		_battle.step(DELTA, VIEW)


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
	assert_eq(int(counts.get("swordsman", 0)), 7, "劍士 7 位")
	assert_eq(int(counts.get("mage", 0)), 8, "魔法師 8 位")
	for data: Dictionary in _transform_gods():
		assert_true(GodModifier.is_implemented(data), "%s 已實作" % data["id"])
	assert_eq(_transform_gods().size(), 15, "轉化神祇 15 位")
	assert_eq(GameData.gods.size(), 24, "加上 6 位一般神祇（另見 test_god_blessings）與 3 位雙效神祇")


## 雙效神祇（SX-30）：三位、各兩個詞條；寶箱權重 0 時卡池不出（效果尚未實作）。
func test_fortune_gods_are_recognized_but_never_drawn() -> void:
	use_live_data()
	var fortune: PackedStringArray = []
	for god_id: String in GameData.gods:
		var data: Dictionary = GameData.gods[god_id]
		if RunBlessings.is_fortune(data):
			fortune.append(god_id)
			assert_eq(RunBlessings.affixes_of(data).size(), 2, "%s 有兩個詞條" % god_id)
			assert_false(RunBlessings.is_blessing(data), "%s 不是一般神祇" % god_id)
			assert_false(RunBlessings.is_transform(data), "%s 不是轉化神祇" % god_id)
	assert_eq(fortune, PackedStringArray(["god_njord", "god_freyr", "god_fulla"]), "三位雙效神祇")
	_setup(SWORDSMAN)
	var context: DraftContext = _battle.draft_context()
	assert_eq(context.fortune_gods.size(), 3, "卡池的狀態快照認得雙效神祇")
	assert_eq(context.fortune_weight, 0.0, "權重 0")
	var rng: Rng = Rng.new(7)
	for n: int in 2000:
		for card: DraftCard in DraftPool.draw_items(context, rng, 3):
			assert_false(card.item_id in fortune, "寶箱不出雙效神祇：%s" % card.item_id)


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
		SkillTooltip.tr_key("UI_TOOLTIP_CRIT") % ((_battle.stats.crit_rate() + 0.25) * 100.0)
	)
	assert_true(lines.has(crit), "狂擊的爆擊率含提爾的 +25%%（%s）" % crit)
	assert_true(" ".join(lines).contains(GodModifier.name_of("god_tyr")), "寫著神祇")
	var basic: PackedStringArray = SkillTooltip.basic_lines(_battle)
	var plain: String = SkillTooltip.tr_key("UI_TOOLTIP_CRIT") % (_battle.stats.crit_rate() * 100.0)
	assert_true(basic.has(plain), "普攻的爆擊率不受影響")


func test_value_scales_with_refine() -> void:
	var tyr: GodModifier = GodModifier.create(GameData.gods["god_tyr"])
	assert_almost_eq(tyr.crit_bonus(), 0.25, EPSILON, "精煉 0：爆擊率 +25%")
	assert_almost_eq(tyr.crit_damage_bonus(), 0.5, EPSILON, "精煉 0：爆擊傷害 +50%")
	tyr.refine = 4
	assert_almost_eq(tyr.crit_bonus(), 0.35, EPSILON, "精煉 4：+25% + 4 × 2.5%")
	assert_almost_eq(tyr.crit_damage_bonus(), 0.7, EPSILON, "精煉 4：+50% + 4 × 5%")


# ---- 劍士 ----


func test_tyr_bash_crits() -> void:
	_setup(SWORDSMAN)
	_silence_basic()
	var bash: SkillInstance = _with_god("sw_bash")
	var index: int = _dummy(Vector2(2.0, 0.0))
	_battle.enemies.hp[index] = 1e12
	var samples: int = 2000
	var crits: int = 0
	var crit_amount: float = POWER * 2.2 * (_battle.stats.crit_damage() + 0.5)
	for n: int in samples:
		SkillBehavior.strike(_battle, bash, index)
		var k: int = _battle.hits.size() - 1
		if _battle.hits.crits[k] != 0:
			crits += 1
			assert_almost_eq(_battle.hits.amounts[k], crit_amount, 0.01, "爆擊傷害含 +50%")
	assert_between(float(crits) / samples, 0.22, 0.28, "爆擊率約 25%%（%d／%d）" % [crits, samples])
	# 其他技能（普攻）不受影響。
	_battle.calculator.roll(CharacterStats.SCALING_ATK, 1.0)
	assert_almost_eq(_battle.stats.crit_rate(), 0.0, EPSILON, "角色本身的爆擊率沒變")


func test_surtr_burning_ground() -> void:
	_setup(SWORDSMAN)
	_silence_basic()
	var burst: SkillInstance = _with_god("sw_flame_burst")
	var inside: int = _dummy(Vector2(2.0, 0.0))
	var outside: int = _dummy(Vector2(4.0, 0.0))
	var god: GodBurningGround = _battle.god
	god.on_cast(_battle, burst)
	assert_almost_eq(god.radii[0], 3.5 * 0.8, EPSILON, "半徑 = 爆斬範圍 × 0.8")
	for tick: int in 6:
		god.step(_battle, 0.5)
	var tick_damage: float = POWER * 1.6 * 0.25
	assert_almost_eq(
		_dealt(inside, "sw_flame_burst"), 6.0 * tick_damage, EPSILON, "3 秒每 0.5 秒一跳：6 跳"
	)
	assert_almost_eq(_dealt(outside, "sw_flame_burst"), 0.0, EPSILON, "範圍外沒事")
	assert_eq(god.centers.size(), 0, "時間到消失")
	god.refine = 2
	god.on_cast(_battle, burst)
	assert_almost_eq(god.remaining[0], 3.6, EPSILON, "精煉 2：持續 3 + 2 × 0.3 秒")
	# 實際戰鬥：詠唱 0.6 秒後發動並留下地面。
	_run(1.0)
	assert_eq(burst.cast_count, 1, "發動")
	assert_eq(god.centers.size(), 2, "發動時留下燃燒地面")


func test_vidar_every_fourth_hit_shocks() -> void:
	_setup(SWORDSMAN)
	assert_true(_battle.add_god("god_vidar"), "普攻的神祇不必學技能")
	var target: int = _dummy(Vector2(1.5, 0.0))
	var neighbor: int = _dummy(Vector2(1.5, 2.0))
	var shock: float = POWER * 1.0 * 1.0
	for n: int in 3:
		_hit(target, 10.0, "sw_basic")
	assert_almost_eq(_dealt(neighbor, "sw_basic"), 0.0, EPSILON, "前三下沒有震擊")
	_hit(target, 10.0, "sw_basic")
	assert_almost_eq(_dealt(neighbor, "sw_basic"), shock, EPSILON, "第四下震擊旁邊的怪：ATK × 1.0")
	assert_almost_eq(_dealt(target, "sw_basic"), 40.0, EPSILON, "震擊不再打原本的目標")
	_battle.god.refine = 5
	for n: int in 4:
		_hit(target, 10.0, "sw_basic")
	assert_almost_eq(
		_dealt(neighbor, "sw_basic"), shock + POWER * 1.5, EPSILON, "精煉 5：ATK × (1 + 5 × 0.1)"
	)
	# 實際戰鬥。
	var vidar: GodNthHitShock = _battle.god
	var before: int = vidar.shocks
	_run(8.0)
	assert_gt(vidar.shocks, before, "實戰中普攻會觸發震擊（%d 下）" % vidar.hit_count)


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
		_dealt(provoked, "sw_provoke"), POWER * 1.5 * 1.25, EPSILON, "反傷 ATK × 1.5（再吃易傷 25%）"
	)
	assert_almost_eq(_dealt(calm, "sw_provoke"), 0.0, EPSILON, "沒被挑釁的不反傷")
	_battle.god.refine = 4
	var since: int = _battle.hits.size()
	_battle.god.on_player_hit(_battle, provoked)
	assert_almost_eq(
		_dealt(provoked, "sw_provoke", since),
		POWER * 2.1 * 1.25,
		EPSILON,
		"精煉 4：ATK × (1.5 + 4 × 0.15)"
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
	assert_almost_eq(whirl.area(), 2.8 * 1.5, EPSILON, "HP 低於 50%：範圍 × 1.5")
	var index: int = _dummy(Vector2(1.0, 0.0))
	var before: float = _battle.run.hp
	_hit(index, 100.0, "sw_whirlwind")
	assert_almost_eq(_battle.run.hp - before, 1.5, EPSILON, "回復傷害的 1.5%（WP6A.9）")
	_battle.god.refine = 10
	assert_almost_eq(whirl.area(), 2.8 * 2.0, EPSILON, "精煉 10：範圍 × 2.0")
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
	assert_almost_eq(_battle.zones.radii[0], 4.2, EPSILON, "HP 掉下來後範圍變大")


# ---- 魔法師 ----


func test_loki_doubles_orbs_but_smaller() -> void:
	_setup(MAGE)
	_silence_basic()
	var orbit: SkillInstance = _with_god("mg_fire_orbit")
	assert_eq(orbit.count(), 6, "火球 3 → 6 顆")
	assert_almost_eq(orbit.area(), 0.55 * 0.6, EPSILON, "每顆半徑 × 0.6")
	_battle.god.refine = 5
	assert_almost_eq(orbit.area(), 0.55 * 0.8, EPSILON, "精煉 5：× 0.8")
	_dummy(Vector2(2.6, 0.0))
	_run(DELTA * 2.0)
	assert_eq(_battle.orbits.positions.size(), 6, "實際環繞 6 顆")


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
	since = _battle.hits.size()
	_hit(target, 10.0, "mg_fire_ball")
	_battle.god.step(_battle, 0.5)
	assert_almost_eq(
		_dealt(near, "mg_fire_ball", since + 1), POWER * 1.6 * 0.9, EPSILON, "精煉 5：× 0.9"
	)
	_run(2.0)
	assert_eq(ball.cast_count, 1, "發動一次")
	assert_eq((_battle.god as GodSecondBlast).blasts, 3, "實戰中再爆一次")


func test_skadi_shatters_slowed_kills() -> void:
	_setup(MAGE)
	_silence_basic()
	_with_god("mg_blizzard")
	var slowed: int = _dummy(Vector2(6.0, 0.0))
	var neighbor: int = _dummy(Vector2(7.5, 0.0))
	var plain: int = _dummy(Vector2(-6.0, 0.0))
	var plain_neighbor: int = _dummy(Vector2(-7.5, 0.0))
	_battle.enemies.statuses.apply_slow(slowed, _brute, 0.5, 5.0)
	_battle.enemies.hp[slowed] = 1.0
	_battle.enemies.hp[plain] = 1.0
	_hit(slowed, 10.0, "mg_blizzard")
	_hit(plain, 10.0, "mg_blizzard")
	assert_almost_eq(
		_dealt(neighbor, "mg_blizzard"), POWER * 0.45 * 0.8, EPSILON, "碎裂：MATK × 0.45 × 0.8"
	)
	assert_almost_eq(_dealt(plain_neighbor, "mg_blizzard"), 0.0, EPSILON, "沒被減速的怪死了不碎裂")
	assert_eq((_battle.god as GodShatter).shatters, 1, "只碎一次")
	_battle.god.refine = 5
	var refined: int = _dummy(Vector2(6.0, -6.0))
	var refined_neighbor: int = _dummy(Vector2(7.5, -6.0))
	_battle.enemies.statuses.apply_slow(refined, _brute, 0.5, 5.0)
	_battle.enemies.hp[refined] = 1.0
	_hit(refined, 10.0, "mg_blizzard")
	assert_almost_eq(
		_dealt(refined_neighbor, "mg_blizzard"), POWER * 0.45 * 1.2, EPSILON, "精煉 5：× 1.2"
	)
	_battle.god.refine = 0
	var frozen: int = _dummy(Vector2(0.0, 6.0))
	_battle.enemies.statuses.apply_freeze(frozen, _brute, 5.0)
	_battle.enemies.hp[frozen] = 1.0
	_hit(frozen, 10.0, "mg_blizzard")
	assert_eq((_battle.god as GodShatter).shatters, 3, "凍結的怪也會碎裂")


func test_ymir_frost_nova_pulses() -> void:
	_setup(MAGE)
	_silence_basic()
	var nova: SkillInstance = _with_god("mg_frost_nova")
	var index: int = _dummy(Vector2(2.0, 0.0))
	_battle.god.on_cast(_battle, nova)
	_battle.god.step(_battle, 0.6)
	assert_almost_eq(
		_dealt(index, "mg_frost_nova"), POWER * 0.6 * 0.6, EPSILON, "第一次脈動：MATK × 0.6 × 0.6"
	)
	assert_ne(_battle.enemies.statuses.flags[index] & EnemyStatuses.FLAG_FREEZE, 0, "脈動也凍結")
	_battle.god.step(_battle, 0.6)
	assert_almost_eq(_dealt(index, "mg_frost_nova"), 2.0 * POWER * 0.6 * 0.6, EPSILON, "共兩次")
	_battle.god.refine = 5
	var since: int = _battle.hits.size()
	_battle.god.on_cast(_battle, nova)
	_battle.god.step(_battle, 0.6)
	assert_almost_eq(
		_dealt(index, "mg_frost_nova", since), POWER * 0.6 * 0.9, EPSILON, "精煉 5：× 0.9"
	)
	_setup(MAGE)
	_silence_basic()
	_with_god("mg_frost_nova")
	_dummy(Vector2(2.0, 0.0))
	_run(2.0)
	assert_eq((_battle.god as GodPulse).pulses_done, 2, "實戰中脈動兩次")


func test_odin_more_bolts() -> void:
	_setup(MAGE)
	_silence_basic()
	var bolts: SkillInstance = _with_god("mg_einherjar_bolts")
	assert_eq(bolts.count(), 7, "英靈彈 4 + 3 發")
	assert_almost_eq(bolts.param("turn_rate"), 9.0, EPSILON, "轉向 × 1.5")
	_battle.god.refine = 5
	assert_almost_eq(bolts.multiplier(), 1.1 * 1.4, EPSILON, "精煉 5：傷害 × 1.4")
	_dummy(Vector2(2.0, 8.0))
	_run(DELTA * 2.0)
	assert_eq(_battle.projectiles.count, 7, "實際發射 7 發")


func test_thor_thunderstorm_chains() -> void:
	_setup(MAGE)
	_silence_basic()
	_with_god("mg_thunderstorm")
	var struck: int = _dummy(Vector2(6.0, 0.0))
	var first: int = _dummy(Vector2(7.6, 0.0))
	var second: int = _dummy(Vector2(6.0, 2.0))
	var third: int = _dummy(Vector2(9.0, 0.0))
	_hit(struck, 10.0, "mg_thunderstorm")
	var chain: float = POWER * 0.55 * 0.5
	assert_almost_eq(_dealt(first, "mg_thunderstorm"), chain, EPSILON, "連到最近的：MATK × 0.55 × 0.5")
	assert_almost_eq(_dealt(second, "mg_thunderstorm"), chain, EPSILON, "第二近")
	assert_almost_eq(_dealt(third, "mg_thunderstorm"), 0.0, EPSILON, "只連 2 隻")
	assert_almost_eq(_dealt(struck, "mg_thunderstorm"), 10.0, EPSILON, "不連回自己")
	_battle.god.refine = 5
	var since: int = _battle.hits.size()
	_hit(struck, 10.0, "mg_thunderstorm")
	assert_almost_eq(
		_dealt(first, "mg_thunderstorm", since), POWER * 0.55 * 0.75, EPSILON, "精煉 5：× 0.75"
	)
	_battle.god.refine = 0
	_run(4.0)
	assert_gt((_battle.god as GodChain).chains, 2, "實戰中連鎖")


func test_freyja_heals_on_chain_kill() -> void:
	_setup(MAGE)
	_silence_basic()
	_with_god("mg_chain_lightning")
	var index: int = _dummy(Vector2(6.0, 0.0))
	var alive: int = _dummy(Vector2(8.0, 0.0))
	_battle.run.hp = 10.0
	_battle.enemies.hp[index] = 1.0
	_hit(index, 10.0, "mg_chain_lightning")
	assert_almost_eq(_battle.run.hp, 10.0 + _battle.run.max_hp * 0.015, EPSILON, "擊殺回復最大 HP 1.5%")
	_hit(alive, 10.0, "mg_chain_lightning")
	assert_almost_eq(_battle.run.hp, 10.0 + _battle.run.max_hp * 0.015, EPSILON, "沒打死不回復")
	_battle.god.refine = 10
	var before: float = _battle.run.hp
	_battle.enemies.hp[alive] = 1.0
	_hit(alive, 10.0, "mg_chain_lightning")
	assert_almost_eq(_battle.run.hp - before, _battle.run.max_hp * 0.03, EPSILON, "精煉 10：3%")
