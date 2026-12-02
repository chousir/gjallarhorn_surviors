extends "res://tests/fixtures/baseline_test.gd"
## 數量卡（S1.5-05、S1.5-07、SX-29）：卡片給的投射物／目標／脈衝上限、+投射物永遠普通 +1、
## 整數依品質與傳說 dual、投射物技能的「目標」= 必定穿透、每發最多穿過 8 隻。
## 用明確參數測規則本身（資料改了不影響）；最後一個測試讀現行資料。

const EPSILON: float = 0.001
const DELTA: float = 1.0 / 60.0
const VIEW: Rect2 = Rect2(-24.0, -14.0, 48.0, 28.0)
const OPEN_MAP: Dictionary = {
	"bounds": {"min": [-40.0, -40.0], "max": [40.0, 40.0]},
	"cell_size": 1.0,
	"spawn": [0.0, 0.0],
	"obstacles": [],
}
## respones 的目標值（現行資料切換後的值）。
const CAPS: Dictionary = {
	"card_projectiles": 3, "card_targets": 4, "card_pulses": 4, "pierce_targets": 8
}
const AFFIXES: Dictionary = {
	"projectiles":
	{"id": "projectiles", "scale": "integer", "cap": "card_projectiles", "fixed_quality": 0},
	"targets": {"id": "targets", "scale": "integer", "cap": "card_targets"},
	"pulses": {"id": "pulses", "scale": "integer", "cap": "card_pulses"},
}
const LEGENDARY: int = 4

var _battle: Battle


func _quality(
	base: Array = [54.4, 24.7, 12.9, 6.5, 1.5],
	integers: Array = [1, 1, 1, 2, 3],
	mode: String = QualityModel.LEGENDARY_DUAL
) -> Dictionary:
	return {
		"quality_base": base,
		"discovery_model": QualityModel.MODEL_EXPONENTIAL,
		"upgrade_multipliers": [1.0, 1.25, 1.5, 2.0, 3.0],
		"integer_upgrades": integers,
		"legendary_upgrade_mode": mode,
	}


## 只有三個數量詞條的卡池：普攻（投射物）、環繞技（脈衝）、單體技（目標）。
func _context(config: Dictionary, caps: Dictionary = CAPS) -> DraftContext:
	var context: DraftContext = DraftContext.new()
	context.basic_skill = {"id": "x_basic", "affix_pool": ["projectiles"]}
	context.class_skills = [
		{"id": "x_orbit", "affix_pool": ["pulses"]},
		{"id": "x_single", "affix_pool": ["targets"]},
	]
	context.owned = ["x_orbit", "x_single"]
	context.slots_used = 4
	context.affix_table = AFFIXES
	context.config = config
	context.caps = StatCaps.new(caps)
	return context


# ==== 卡池 ====


## 大量抽樣：+投射物卡永遠普通 +1；卡片給的量不超過 3／4／4，到了就不再出那張卡。
func test_count_cards_respect_caps() -> void:
	var context: DraftContext = _context(_quality())
	context.discovery = 5.0
	var rng: Rng = Rng.new(7)
	for round_index: int in 200:
		for card: DraftCard in DraftPool.draw(context, rng, 3):
			if card.affix_id == SkillInstance.AFFIX_PROJECTILES:
				assert_eq(card.quality, 0, "+投射物永遠普通")
				assert_almost_eq(card.value, 1.0, EPSILON, "+投射物永遠 +1")
			var counts: Dictionary = context.card_counts.get(card.skill_id, {})
			counts[card.affix_id] = float(counts.get(card.affix_id, 0.0)) + card.value
			context.card_counts[card.skill_id] = counts
	var expected: Dictionary = {
		"x_basic": ["projectiles", 3.0], "x_orbit": ["pulses", 4.0], "x_single": ["targets", 4.0]
	}
	for skill_id: String in expected:
		var pair: Array = expected[skill_id]
		var total: float = float((context.card_counts[skill_id] as Dictionary)[pair[0]])
		assert_almost_eq(total, float(pair[1]), EPSILON, "%s 剛好到上限" % skill_id)
	assert_eq(DraftPool.candidates(context).size(), 0, "都到上限後沒有數量卡")


## 剩下的量不足卡面數值時夾成剩下的量（傳說 +3 只剩 1 → +1）；上限 0 = 不設上限。
func test_card_value_is_clamped_to_room() -> void:
	var context: DraftContext = _context(_quality([0.0, 0.0, 0.0, 0.0, 1.0]))
	context.card_counts = {"x_single": {"targets": 3.0}}
	var card: DraftCard = DraftCard.affix("x_single", "targets", 1.0)
	DraftPool.finish(context, Rng.new(1), card)
	assert_eq(card.quality, LEGENDARY, "擲到傳說")
	assert_almost_eq(card.value, 1.0, EPSILON, "只剩 1：夾成 +1")
	var open: DraftContext = _context(_quality([0.0, 0.0, 0.0, 0.0, 1.0]), {})
	open.card_counts = {"x_single": {"targets": 30.0}}
	var free: DraftCard = DraftCard.affix("x_single", "targets", 1.0)
	DraftPool.finish(open, Rng.new(1), free)
	assert_almost_eq(free.value, 3.0, EPSILON, "上限 0：不夾")
	assert_true(DraftPool.candidates(open).size() > 0, "上限 0：一直出")


## 沒有 cap 的詞條（舊資料）照舊：不設上限。
func test_count_affix_without_cap_is_unlimited() -> void:
	var context: DraftContext = DraftContext.new()
	context.basic_skill = GameData.get_skill("mg_basic")
	# 詞條沒有 cap 鍵時不設上限（舊資料的行為）：把所有詞條的 cap 拿掉。
	var table: Dictionary = GameData.affixes.duplicate(true)
	for affix_id: Variant in table:
		if table[affix_id] is Dictionary:
			(table[affix_id] as Dictionary).erase("cap")
	context.affix_table = table
	context.config = GameData.get_balance_section("draft").merged(
		GameData.get_balance_section("quality")
	)
	context.caps = StatCaps.from_balance(GameData.balance)
	context.card_counts = {"mg_basic": {"projectiles": 50.0}}
	var offered: bool = false
	for card: DraftCard in DraftPool.candidates(context):
		offered = offered or card.affix_id == SkillInstance.AFFIX_PROJECTILES
	assert_true(offered, "沒有 cap：50 發之後仍出投射物卡")


## 整數依品質 +1／+1／+1／+2／+3；傳說 dual = 史詩 + 稀有（同一個詞條），multiplier_3x 與 none = 傳說自己的值。
func test_integer_values_by_quality() -> void:
	var context: DraftContext = _context(_quality())
	var expected: Array = [1.0, 1.0, 1.0, 2.0, 3.0]
	for quality: int in expected.size():
		assert_almost_eq(
			DraftPool.affix_value(context, "targets", quality),
			float(expected[quality]),
			EPSILON,
			"品質 %d" % quality
		)
	var parts: PackedFloat32Array = DraftPool.legendary_parts(context, "targets", LEGENDARY)
	assert_eq(parts.size(), 2, "傳說 dual 有兩個組成")
	assert_almost_eq(parts[0], 2.0, EPSILON, "史詩 +2")
	assert_almost_eq(parts[1], 1.0, EPSILON, "稀有 +1")
	assert_eq(DraftPool.legendary_parts(context, "targets", 3).size(), 0, "史詩沒有組成")
	# 傳說自己的值和 dual 不同時，才分得出兩種模式。
	var wide: Array = [1, 1, 1, 2, 5]
	var dual: DraftContext = _context(_quality([1.0], wide))
	assert_almost_eq(
		DraftPool.affix_value(dual, "targets", LEGENDARY), 3.0, EPSILON, "dual = 2 + 1"
	)
	for mode: String in [QualityModel.LEGENDARY_MULTIPLIER_3X, QualityModel.LEGENDARY_NONE]:
		var other: DraftContext = _context(_quality([1.0], wide, mode))
		assert_almost_eq(
			DraftPool.affix_value(other, "targets", LEGENDARY), 5.0, EPSILON, "%s = [4]" % mode
		)
		assert_eq(
			DraftPool.legendary_parts(other, "targets", LEGENDARY).size(), 0, "%s 沒有組成" % mode
		)


## 卡面：傳說 dual 的整數卡寫「史詩 +2 + 稀有 +1」；被上限夾過的卡只寫品質（組成對不上數值）。
func test_card_face_shows_integer_parts_unless_clamped() -> void:
	_battle = _make("swordsman", CAPS, _quality())
	_battle.affix_table = AFFIXES
	var card: DraftCard = DraftCard.affix(_battle.attack.id, "targets", 1.0)
	card.quality = LEGENDARY
	card.value = 3.0
	var full: String = str(LevelUpPanel.describe(card, _battle).get("quality", ""))
	assert_string_contains(full, "史詩 +2 + 稀有 +1", "列出組成")
	assert_string_contains(
		str(LevelUpPanel.describe(card, _battle).get("body", "")), "+3", "效果行寫合計"
	)
	card.value = 1.0
	var clamped: String = str(LevelUpPanel.describe(card, _battle).get("quality", ""))
	assert_false(clamped.contains("史詩"), "夾過的卡不列組成")


## Battle 把卡片給的量（不含天賦）交給卡池：揮砍的目標拿滿 4 之後不再出現。
func test_battle_tracks_card_counts() -> void:
	_battle = _make("swordsman", CAPS, _quality())
	_battle.affix_table = AFFIXES
	_battle.attack.talent_affixes = {"targets": 2.0}
	for k: int in 2:
		var card: DraftCard = DraftCard.affix(_battle.attack.id, "targets", 1.0)
		card.quality = 3
		card.value = 2.0
		_battle.apply_card(card)
	var context: DraftContext = _battle.draft_context()
	assert_almost_eq(
		float((context.card_counts[_battle.attack.id] as Dictionary)["targets"]),
		4.0,
		EPSILON,
		"卡片給了 4（天賦的 2 不算）"
	)
	for card: DraftCard in DraftPool.candidates(context):
		assert_false(card.skill_id == _battle.attack.id and card.affix_id == "targets", "揮砍的目標不再出現")
	assert_eq(_battle.attack.target_count(), 5, "天賦另計：1 + 卡片 4（天賦不加在 count_bonus）")


# ==== 投射物：必定穿透與 8 隻上限 ====


func _line_of_dummies(battle: Battle, xs: Array, z: float = 0.0) -> Array[int]:
	var brute: int = battle.enemies.type_index_of("mob_test_brute")
	var result: Array[int] = []
	for x: Variant in xs:
		var index: int = battle.enemies.spawn(brute, Vector2(float(x), z))
		battle.enemies.statuses.apply_stun(index, brute, 999.0)
		result.append(index)
	return result


func _damaged(battle: Battle, indices: Array[int], full: float) -> int:
	var count: int = 0
	for index: int in indices:
		if battle.enemies.hp[index] < full:
			count += 1
	return count


func _shoot(battle: Battle, chance: float, sure: int) -> void:
	battle.combat_enabled = false
	battle.player_damage_enabled = false
	battle.projectiles.fire(Vector2(0.5, 0.0), Vector2.RIGHT, 8.0, 0.2, 1.0, 30.0, "test_bolt")
	battle.projectiles.set_last_pierce(chance, 0.0, sure)
	for k: int in 300:
		battle.step(DELTA, ViewFrame.from_rect(VIEW))


## 必定穿透不擲骰：貫穿 0%、目標 2 → 穿過 2 隻、打到第 3 隻後消失。
func test_sure_pierce_without_chance() -> void:
	_battle = _make("mage", CAPS)
	var line: Array[int] = _line_of_dummies(_battle, [3.0, 5.0, 7.0, 9.0])
	var full: float = _battle.enemies.hp[line[0]]
	_shoot(_battle, 0.0, 2)
	assert_eq(_damaged(_battle, line, full), 3, "穿 2 隻 + 停在第 3 隻")
	assert_eq(_battle.enemies.hp[line[3]], full, "第 4 隻沒受傷")
	assert_eq(_battle.projectiles.count, 0, "用完後命中就消失")


## 每發穿過的總數（必定 + 機率）最多 8 隻：貫穿 100% 打 12 隻的直線只打到 9 隻（穿 8、停在第 9）。
## 上限 0 不限（舊設定）。
func test_pierce_limit_per_projectile() -> void:
	var xs: Array = []
	for k: int in 12:
		xs.append(2.0 + 1.8 * float(k))
	for limit: int in [8, 0]:
		var caps: Dictionary = CAPS.duplicate()
		caps["pierce_targets"] = limit
		_battle = _make("mage", caps)
		assert_eq(_battle.projectiles.pierce_limit, limit, "Battle 同步上限")
		var line: Array[int] = _line_of_dummies(_battle, xs)
		var full: float = _battle.enemies.hp[line[0]]
		_shoot(_battle, 1.0, 1)
		assert_eq(_damaged(_battle, line, full), 9 if limit > 0 else 12, "上限 %d" % limit)


## 投射物技能的目標詞條不加發數（劍氣斬 3 發照舊），是每發的必定穿透；單體技、連鎖的目標照舊加數量。
func test_targets_affix_meaning_by_behavior() -> void:
	_battle = _make("swordsman", CAPS)
	var wave: SkillInstance = _battle.learn_skill(GameData.get_skill("sw_sword_wave"))
	var shots: int = wave.count()
	wave.add_affix(SkillInstance.AFFIX_TARGETS, 2.0)
	assert_eq(wave.count(), shots, "目標不加發數")
	assert_eq(ProjectileBehavior.sure_pierces(wave), 2, "每發必定穿 2")
	wave.add_affix(SkillInstance.AFFIX_PROJECTILES, 1.0)
	assert_eq(wave.count(), shots + 1, "投射物照舊加發數")
	var text: String = "\n".join(SkillTooltip.lines(_battle, wave))
	assert_string_contains(text, "必定穿透 2 隻", "tooltip 寫必定穿透")
	_battle.combat_enabled = false
	wave.behavior.fire(_battle, wave, EnemyManager.NONE, Vector2(5.0, 0.0))
	assert_eq(_battle.projectiles.count, shots + 1, "發射 4 發")
	assert_eq(_battle.projectiles.sure_pierces[0], 2, "每發帶 2 次必定穿透")
	var mage: Battle = _make("mage", CAPS)
	var chain: SkillInstance = mage.learn_skill(GameData.get_skill("mg_chain_lightning"))
	var jumps: int = chain.count()
	chain.add_affix(SkillInstance.AFFIX_TARGETS, 2.0)
	assert_eq(chain.count(), jumps + 2, "連鎖閃電的目標 = 跳數")
	var text_chain: String = "\n".join(SkillTooltip.lines(mage, chain))
	assert_false(text_chain.contains("必定穿透"), "不是投射物技能不寫必定穿透")


## 火球術每穿一隻都爆炸：直線上相隔 4.5 的三隻，第二隻旁邊（不在彈道上、在爆炸範圍內）的也受傷。
func test_fire_ball_explodes_at_each_pierced_target() -> void:
	for sure: float in [0.0, 2.0]:
		_battle = _make("mage", CAPS)
		_battle.combat_enabled = false
		_battle.player_damage_enabled = false
		var ball: SkillInstance = _battle.learn_skill(GameData.get_skill("mg_fire_ball"))
		ball.add_affix(SkillInstance.AFFIX_TARGETS, sure)
		var line: Array[int] = _line_of_dummies(_battle, [2.5, 7.0, 11.0])
		var beside: Array[int] = _line_of_dummies(_battle, [7.0], 1.6)
		var full: float = _battle.enemies.hp[line[0]]
		ball.behavior.fire(_battle, ball, line[0], _battle.enemies.positions[line[0]])
		for k: int in 120:
			_battle.step(DELTA, ViewFrame.from_rect(VIEW))
		if sure <= 0.0:
			assert_eq(_damaged(_battle, line, full), 1, "沒有目標：只打第一隻")
			assert_eq(_battle.enemies.hp[beside[0]], full, "第二隻沒被打到，旁邊的也沒事")
			continue
		assert_eq(_damaged(_battle, line, full), 3, "穿 2 隻、打 3 隻")
		assert_lt(_battle.enemies.hp[beside[0]], full, "第二隻的爆炸波及旁邊那隻")


## 英靈彈：必定穿過追蹤的那一隻之後直線往後飛（不再追蹤）。
func test_homing_bolt_flies_straight_after_piercing_target() -> void:
	_battle = _make("mage", CAPS)
	var line: Array[int] = _line_of_dummies(_battle, [4.0, 9.0])
	var full: float = _battle.enemies.hp[line[0]]
	_battle.combat_enabled = false
	_battle.player_damage_enabled = false
	_battle.projectiles.fire(Vector2(0.5, 0.0), Vector2.RIGHT, 8.0, 0.2, 1.0, 30.0, "test_bolt")
	_battle.projectiles.set_last_pierce(0.0, 0.0, 1)
	_battle.projectiles.set_last_homing(_battle.enemies.uids[line[0]], 6.0)
	for k: int in 45:
		_battle.step(DELTA, ViewFrame.from_rect(VIEW))
	assert_lt(_battle.enemies.hp[line[0]], full, "打到追蹤的那隻")
	assert_eq(_battle.projectiles.count, 1, "穿過去了")
	assert_eq(_battle.projectiles.homing_uids[0], 0, "不再追蹤")
	assert_almost_eq(
		_battle.projectiles.velocities[0].normalized(), Vector2.RIGHT, Vector2(0.01, 0.01), "直線往後"
	)
	for k: int in 120:
		_battle.step(DELTA, ViewFrame.from_rect(VIEW))
	assert_lt(_battle.enemies.hp[line[1]], full, "打到後面那隻")


# ==== 單體技能的直線貫穿 ====


## 火矢的直線貫穿也受 8 隻限制：貫穿 100%、直線上 12 隻 → 主目標 + 穿 8 = 9 隻；上限 0 時全打到。
func test_single_target_pierce_limit() -> void:
	var xs: Array = []
	for k: int in 12:
		xs.append(2.0 + 1.1 * float(k))
	for limit: int in [8, 0]:
		var caps: Dictionary = CAPS.duplicate()
		caps["pierce_targets"] = limit
		_battle = _make("mage", caps)
		_battle.combat_enabled = false
		_battle.player_damage_enabled = false
		var bolt: SkillInstance = _battle.learn_skill(GameData.get_skill("mg_fire_bolt"))
		(bolt.behavior as SingleTargetBehavior).forced_pierce = 1.0
		var line: Array[int] = _line_of_dummies(_battle, xs)
		_battle.enemies.grid.rebuild(_battle.enemies.positions, _battle.enemies.count)
		var full: float = _battle.enemies.hp[line[0]]
		bolt.behavior.fire(_battle, bolt, line[0], _battle.enemies.positions[line[0]])
		assert_eq(_damaged(_battle, line, full), 9 if limit > 0 else 12, "上限 %d" % limit)


# ==== 現行資料 ====


## 現行資料切換後：上限 3／4／4、每發 8 隻；三個數量詞條是整數、有上限，+投射物固定普通；
## 劍氣斬、火球術、英靈彈的卡池有目標；數量詞條不再帶品質傷害。
func test_live_data_switched() -> void:
	use_live_data()
	var caps: StatCaps = StatCaps.from_balance(GameData.balance)
	for key: String in CAPS:
		assert_eq(int(caps.limit(key)), int(CAPS[key]), key)
	for affix_id: String in SkillInstance.COUNT_AFFIXES:
		var spec: Dictionary = GameData.affixes[affix_id]
		assert_eq(str(spec.get("scale", "")), DraftPool.SCALE_INTEGER, "%s 是整數" % affix_id)
		assert_eq(str(spec.get("cap", "")), str((AFFIXES[affix_id] as Dictionary)["cap"]), affix_id)
		assert_false(spec.has("quality_damage"), "%s 不再另給傷害" % affix_id)
	assert_eq(int(GameData.affixes["projectiles"].get("fixed_quality", -1)), 0, "+投射物固定普通")
	var integers: Array = GameData.get_balance_section("quality").get("integer_upgrades", [])
	var expected: Array = [1, 1, 1, 2, 3]
	assert_eq(integers.size(), expected.size(), "整數依品質：五階")
	for index: int in mini(integers.size(), expected.size()):
		assert_eq(roundi(float(integers[index])), int(expected[index]), "整數第 %d 階" % index)
	for skill_id: String in ["sw_sword_wave", "mg_fire_ball", "mg_einherjar_bolts"]:
		assert_has(GameData.get_skill(skill_id).get("affix_pool", []), "targets", skill_id)
	assert_does_not_have(
		GameData.get_skill("mg_basic").get("affix_pool", []), "targets", "魔力彈沒有目標（D-09）"
	)


# ==== 工具 ====


## 快照的平衡區段複製一份，caps 換成 caps、quality 有給時整段換掉。
func _make(class_id: String, caps: Dictionary, quality: Dictionary = {}) -> Battle:
	var balance: Dictionary = GameData.balance.duplicate(true)
	var merged: Dictionary = balance.get("caps", {})
	for key: String in caps:
		merged[key] = caps[key]
	balance["caps"] = merged
	if not quality.is_empty():
		balance["quality"] = quality
	var battle: Battle = Battle.new(
		ArenaMap.from_layout(OPEN_MAP),
		GameData.get_class_data(class_id),
		GameData.map_monsters("map_test_arena"),
		balance,
		Rng.new(5),
		GameData.skills
	)
	battle.affix_table = GameData.affixes
	battle.spawner.enabled = false
	return battle
