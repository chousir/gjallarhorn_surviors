extends "res://tests/fixtures/baseline_test.gd"
## respones 第十節的驗收測試：錨點、邊界、連續性、卡池規則。
## 錨點與輸入在 tests/fixtures/balance_anchors.json（瀏覽器調參工作台共用）。
## 每個錨點用明確參數測一次、用現行資料（data/）再測一次：現行資料這一半是規格鎖（同
## test_gate_formulas.test_spec_values_are_locked），資料偏離 respones 就會變紅。凍結快照會隨重定基準
## 改變，不拿來測錨點。其他測試已涵蓋的項目登記在 fixture 的 coverage。

const FIXTURE_PATH: String = "res://tests/fixtures/balance_anchors.json"
const EPSILON: float = 1e-6
const SEED: int = 20261128
## 卡池抽樣：每次 3 張，抽到投射物上限一定用得完。
const DRAFT_ROUNDS: int = 300
const ATTRIBUTE_KEYS: PackedStringArray = ["str", "agi", "vit", "int", "dex", "luk"]
## caps 裡不是「上界」的鍵。
const NOT_UPPER_BOUNDS: PackedStringArray = ["min_damage_taken", "damage_rounding"]

var _fixture: Dictionary = {}


func before_all() -> void:
	super()
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(FIXTURE_PATH))
	_fixture = parsed if parsed is Dictionary else {}


func _section(key: String) -> Dictionary:
	var value: Variant = _fixture.get(key, {})
	return value if value is Dictionary else {}


func _relative() -> float:
	return float(_fixture.get("relative_tolerance", 0.005))


## 相對誤差 ≤ relative_tolerance（第十節：≤ 0.5%）。
func _assert_close(actual: float, expected: float, message: String) -> void:
	var tolerance: float = maxf(absf(expected) * _relative(), EPSILON)
	assert_almost_eq(actual, expected, tolerance, "%s（實際 %.5f）" % [message, actual])


func _live_curves() -> Dictionary:
	return GameData.get_balance_section("curves")


func _percentages(weights: PackedFloat32Array) -> PackedFloat32Array:
	var total: float = 0.0
	for weight: float in weights:
		total += weight
	var result: PackedFloat32Array = []
	for weight: float in weights:
		result.append(weight / total * 100.0)
	return result


func _finite(value: float) -> bool:
	return not (is_nan(value) or is_inf(value))


# ==== 第 1 項：錨點 ====


func test_fixture_loaded() -> void:
	assert_gt((_fixture.get("curve_anchors", []) as Array).size(), 0, "讀得到 %s" % FIXTURE_PATH)


func test_curve_anchors_with_explicit_params() -> void:
	for anchor: Dictionary in _fixture.get("curve_anchors", []):
		var value: float = Curves.apply(anchor["params"], float(anchor["input"]))
		_assert_close(
			value, float(anchor["expected"]), "%s：%s" % [anchor["id"], anchor["respones"]]
		)


func test_curve_anchors_with_live_data() -> void:
	use_live_data()
	var curves: Dictionary = _live_curves()
	for anchor: Dictionary in _fixture.get("curve_anchors", []):
		var key: String = str(anchor["curve"])
		assert_true(curves.has(key), "現行資料有曲線 %s" % key)
		var definition: Dictionary = curves.get(key, {})
		var value: float = Curves.apply(definition, float(anchor["input"]))
		_assert_close(
			value, float(anchor["expected"]), "現行 %s：%s" % [anchor["id"], anchor["respones"]]
		)
	assert_true(bool(curves.get("exp_level", {}).get("enabled", false)), "經驗等級差開著")


## 99 AGI → 急速 66.33 → 冷卻剩 60.1%（約 −40%）：明確參數與現行資料（素質算式 + 冷卻曲線）。
func test_agi_cooldown_anchor() -> void:
	var anchor: Dictionary = _section("agi_cooldown")
	var explicit: float = Curves.inverse(float(anchor["haste"]), 100.0)
	_assert_close(explicit, float(anchor["remaining"]), "明確參數：急速 66.33 → 剩餘比例")
	use_live_data()
	var stats: CharacterStats = CharacterStats.new(
		GameData.get_class_data("mage"), {"agi": int(anchor["agi"])}, GameData.balance
	)
	_assert_close(stats.haste(), float(anchor["haste"]), "現行：99 AGI 的急速")
	var remaining: float = Curves.apply(_live_curves().get("cooldown", {}), stats.haste())
	_assert_close(remaining, float(anchor["remaining"]), "現行：%s" % anchor["respones"])
	_assert_close(1.0 - remaining, 0.4, "冷卻約 −40%")


func test_damage_taken_anchor() -> void:
	var anchor: Dictionary = _section("damage_taken")
	var tolerance: float = float(anchor["absolute_tolerance"])
	var def_params: Dictionary = {"type": "ratio", "constant": 80.0}
	var explicit_hit: float = Formulas.damage_taken(
		float(anchor["hit"]),
		float(anchor["armor"]),
		float(anchor["reduction"]),
		Curves.apply(def_params, float(anchor["def"])),
		0.6,
		1.0,
		str(anchor["rounding"])
	)
	assert_almost_eq(explicit_hit, float(anchor["expected_hit"]), tolerance, "明確參數：單擊 55")
	use_live_data()
	var caps: StatCaps = StatCaps.from_balance(GameData.balance)
	var live_hit: float = Formulas.damage_taken(
		float(anchor["hit"]),
		float(anchor["armor"]),
		float(anchor["reduction"]),
		Curves.apply(_live_curves().get("def", {}), float(anchor["def"])),
		caps.limit(StatCaps.DAMAGE_REDUCTION),
		caps.limit(StatCaps.MIN_DAMAGE_TAKEN),
		caps.text(StatCaps.DAMAGE_ROUNDING)
	)
	assert_almost_eq(live_hit, float(anchor["expected_hit"]), tolerance, "現行：單擊 55")
	var average: float = Formulas.average_damage_taken(live_hit, float(anchor["evasion"]))
	assert_almost_eq(
		average, float(anchor["expected_average"]), tolerance, "現行：%s" % anchor["respones"]
	)


func test_discovery_anchor() -> void:
	var anchor: Dictionary = _section("discovery")
	var expected: Array = anchor["expected_percent"]
	var respones: Array = anchor["respones"]
	var explicit: PackedFloat32Array = _percentages(
		QualityModel.weights(anchor["params"], float(anchor["discovery"]))
	)
	use_live_data()
	var live: PackedFloat32Array = _percentages(
		QualityModel.weights(GameData.get_balance_section("quality"), float(anchor["discovery"]))
	)
	assert_eq(live.size(), expected.size(), "五階")
	for index: int in mini(live.size(), expected.size()):
		_assert_close(explicit[index], float(expected[index]), "明確參數：第 %d 階" % index)
		_assert_close(live[index], float(expected[index]), "現行：第 %d 階" % index)
		# respones 寫的是四捨五入值：差距不超過 0.1 個百分點。
		assert_almost_eq(live[index], float(respones[index]), 0.1, "接近 respones 的第 %d 階" % index)


# ==== 第 2 項：邊界與防呆 ====


## 現行資料裡所有的曲線定義（含 by_source 底下的），連同路徑。
func _all_live_curves() -> Dictionary:
	var found: Dictionary = {}
	_collect_curves(_live_curves(), "curves", found)
	return found


func _collect_curves(node: Dictionary, path: String, found: Dictionary) -> void:
	if node.has("type") and Curves.TYPES.has(str(node["type"])):
		found[path] = node
		return
	for key: Variant in node:
		if node[key] is Dictionary:
			_collect_curves(node[key], "%s.%s" % [path, key], found)


func test_every_live_curve_is_finite_at_extremes() -> void:
	use_live_data()
	var inputs: Array = _section("boundaries")["inputs"]
	var curves: Dictionary = _all_live_curves()
	assert_gte(curves.size(), 7, "至少七條全域曲線（%d）" % curves.size())
	for path: String in curves:
		for x: Variant in inputs + [INF, -INF, NAN]:
			var y: float = Curves.apply(curves[path], float(x))
			assert_true(_finite(y), "%s(%s) = %s 是有限數字" % [path, x, y])


func test_cooldown_stays_positive() -> void:
	use_live_data()
	var inputs: Array = _section("boundaries")["inputs"]
	var curve: Dictionary = _live_curves().get("cooldown", {})
	for haste: Variant in inputs:
		for points: Variant in inputs:
			var cooldown: float = Formulas.pooled_cooldown(1.0, float(haste), float(points), curve)
			assert_true(
				_finite(cooldown) and cooldown > 0.0 and cooldown <= 1.0,
				"急速 %s、冷卻點數 %s → %s（0 < 冷卻 ≤ 基礎）" % [haste, points, cooldown]
			)


func test_damage_taken_never_below_minimum() -> void:
	use_live_data()
	var inputs: Array = _section("boundaries")["inputs"]
	var caps: StatCaps = StatCaps.from_balance(GameData.balance)
	var minimum: float = caps.limit(StatCaps.MIN_DAMAGE_TAKEN)
	assert_gte(minimum, 1.0, "最低承傷 ≥ 1")
	var def_curve: Dictionary = _live_curves().get("def", {})
	var failures: int = 0
	for raw: Variant in inputs:
		for armor: Variant in inputs:
			for reduction: Variant in inputs:
				for def_value: Variant in inputs:
					var damage: float = Formulas.damage_taken(
						float(raw),
						float(armor),
						float(reduction),
						Curves.apply(def_curve, float(def_value)),
						caps.limit(StatCaps.DAMAGE_REDUCTION),
						minimum,
						caps.text(StatCaps.DAMAGE_ROUNDING)
					)
					if not _finite(damage) or damage < minimum:
						failures += 1
						gut.p(
							(
								"傷害 %s、護甲 %s、減傷 %s、DEF %s → %s"
								% [raw, armor, reduction, def_value, damage]
							)
						)
	assert_eq(failures, 0, "256 種組合都 ≥ %s 且有限" % minimum)


## 上限表的每一個上界都夾得住；實際的計算路徑（角色數值、減傷、貫穿、吸血）也不超過。
func test_every_cap_holds() -> void:
	use_live_data()
	var caps_section: Dictionary = GameData.get_balance_section("caps")
	var caps: StatCaps = StatCaps.from_balance(GameData.balance)
	var checked: int = 0
	for key: String in caps_section:
		if key.begins_with("_") or NOT_UPPER_BOUNDS.has(key) or caps.limit(key) <= 0.0:
			continue
		assert_lte(caps.clamp_value(key, 999999.0), caps.limit(key), "%s 夾得住" % key)
		checked += 1
	assert_gte(checked, 10, "檢查了 %d 個上界" % checked)
	var huge: Dictionary = {}
	for key: String in ATTRIBUTE_KEYS:
		huge[key] = 999999
	var stats: CharacterStats = CharacterStats.new(
		GameData.get_class_data("mage"), huge, GameData.balance
	)
	stats.block.add_modifier(Modifier.flat(StatIds.EVASION_BONUS, 999999.0, "test"))
	stats.block.add_modifier(Modifier.flat(StatIds.CRIT_BONUS, 999999.0, "test"))
	stats.block.add_modifier(Modifier.flat(StatIds.DOUBLE_CAST_BONUS, 999999.0, "test"))
	assert_lte(stats.evasion_rate(), caps.limit(StatCaps.EVASION), "迴避")
	assert_lte(stats.crit_rate(), caps.limit(StatCaps.CRIT_RATE), "爆擊")
	assert_lte(stats.double_cast_rate(), caps.limit(StatCaps.DOUBLE_CAST_RATE), "二重詠唱")
	assert_true(_finite(stats.haste()), "極大素質的急速是有限數字")
	var reduction_cap: float = caps.limit(StatCaps.DAMAGE_REDUCTION)
	assert_almost_eq(
		Formulas.damage_taken(100.0, 0.0, 999999.0, 0.0, reduction_cap, 1.0),
		100.0 * (1.0 - reduction_cap),
		EPSILON,
		"百分比減傷夾在 %s" % reduction_cap
	)
	var pierce_cap: float = caps.limit(StatCaps.PIERCE_CHANCE)
	assert_lte(Formulas.pierce_chance(999999.0, pierce_cap), pierce_cap, "貫穿機率")
	var ratio: float = caps.limit(StatCaps.LIFESTEAL_PER_SECOND)
	var budget: HealBudget = HealBudget.new(ratio)
	assert_lte(budget.allowance(999999.0, 1000.0), 1000.0 * ratio + EPSILON, "吸血每秒額度")


## 頭目與災主掉的裝備，samples 次都沒有普通（現行的最低品質與 exclude 模式；發現率 0 與很高各一輪）。
func test_boss_gear_never_common() -> void:
	use_live_data()
	var samples: int = int(_section("boundaries")["boss_samples"])
	var config: Dictionary = GameData.get_balance_section("loot").merged(
		GameData.get_balance_section("quality")
	)
	var always: Dictionary = {"normal": 1.0, "elite": 1.0, "miniboss": 1.0, "boss": 1.0}
	config["gear_chance"] = always
	config["card_chance"] = {}
	var generator: GearGenerator = GearGenerator.new(GearCatalog.from_game_data())
	for rank: String in ["miniboss", "boss"]:
		for discovery: float in [0.0, 999999.0]:
			var drop_list: GearDrops = GearDrops.new(
				config, generator, "swordsman", Vector2i(1, 2), 0.0, Rng.new(SEED)
			)
			var common: int = 0
			var gear: int = 0
			for k: int in samples:
				for drop: Dictionary in drop_list.roll_kill(rank, "", discovery):
					if drop[GearDrops.KEY_KIND] == GearDrops.KIND_GEAR:
						gear += 1
						if GearItem.quality(drop[GearDrops.KEY_ITEM]) == 0:
							common += 1
			assert_eq(gear, samples, "%s：每次都掉（發現率 %s）" % [rank, discovery])
			assert_eq(common, 0, "%s：%d 次沒有普通（發現率 %s）" % [rank, samples, discovery])


# ==== 第 3 項：連續性與遞減性 ====


## 每個點的增量 f(x) − f(x − step)。
func _gains(curve: Dictionary, points: Array, step: float) -> Array[float]:
	var gains: Array[float] = []
	for x: Variant in points:
		gains.append(Curves.apply(curve, float(x)) - Curves.apply(curve, float(x) - step))
	return gains


## 門檻前（含門檻）增量 = step；門檻後增量嚴格遞減、仍大於 0。
func _assert_diminishing(curve: Dictionary, points: Array, step: float, label: String) -> void:
	var threshold: float = float(curve.get("threshold", INF))
	var gains: Array[float] = _gains(curve, points, step)
	var previous: float = INF
	for index: int in points.size():
		var x: float = float(points[index])
		if x <= threshold + EPSILON:
			assert_almost_eq(gains[index], step, EPSILON, "%s：%s 的增量是常數" % [label, x])
		else:
			assert_lt(gains[index], step, "%s：%s 過了門檻，增量變小" % [label, x])
			assert_lt(gains[index], previous, "%s：%s 的增量嚴格遞減" % [label, x])
			assert_gt(gains[index], 0.0, "%s：%s 仍然遞增" % [label, x])
		previous = gains[index] if x > threshold + EPSILON else INF


func test_attribute_continuity_with_test_params() -> void:
	var section: Dictionary = _section("continuity")
	var points: Array = section["attribute_points"]
	_assert_diminishing(section["attribute_params"], points, 1.0, "素質（門檻 50、上限 150）")
	var gains: Array[float] = _gains(section["attribute_params"], [51.0], 1.0)
	assert_gt(gains[0], 0.98, "門檻處沒有跳一階（斜率連續）")


## 現行的素質曲線：linear 時每點都 +1；改成 soft_cap 時同樣要門檻前常數、門檻後嚴格遞減。
func test_attribute_continuity_with_live_data() -> void:
	use_live_data()
	var curve: Dictionary = _live_curves().get("attribute", {})
	var points: Array = _section("continuity")["attribute_points"]
	if str(curve.get("type", "linear")) == Curves.TYPE_LINEAR:
		for gain: float in _gains(curve, points, 1.0):
			assert_almost_eq(gain, 1.0, EPSILON, "linear：每點 +1")
	else:
		_assert_diminishing(curve, points, 1.0, "現行素質")


func test_area_continuity_with_live_data() -> void:
	use_live_data()
	var section: Dictionary = _section("continuity")
	var curve: Dictionary = _live_curves().get("area", {})
	assert_eq(str(curve.get("type", "")), Curves.TYPE_SOFT_CAP, "範圍是 soft_cap")
	_assert_diminishing(curve, section["area_points"], float(section["area_step"]), "範圍")


# ==== 第 4 項：技能與卡池規則 ====


## 現行資料：魔力彈的 +投射物卡永遠普通 +1，卡片給的合計剛好到 card_projectiles（3）就不再出現。
## （8 類技能不出非法詞條在 test_draft_priority，明確參數的上限在 test_count_cards。）
func test_projectile_cards_live() -> void:
	use_live_data()
	var context: DraftContext = DraftContext.new()
	context.basic_skill = GameData.get_skill("mg_basic")
	context.slots_used = context.max_slots
	context.affix_table = GameData.affixes
	context.config = GameData.get_balance_section("draft").merged(
		GameData.get_balance_section("quality")
	)
	context.caps = StatCaps.from_balance(GameData.balance)
	context.discovery = 999999.0
	var cap: float = context.caps.limit("card_projectiles")
	assert_almost_eq(cap, 3.0, EPSILON, "卡片給的投射物上限 3")
	var rng: Rng = Rng.new(SEED)
	var projectile_cards: int = 0
	for round_index: int in DRAFT_ROUNDS:
		for card: DraftCard in DraftPool.draw(context, rng, 3):
			if card.affix_id != SkillInstance.AFFIX_PROJECTILES:
				continue
			projectile_cards += 1
			assert_eq(card.quality, 0, "+投射物永遠普通（發現率極高也一樣）")
			assert_almost_eq(card.value, 1.0, EPSILON, "+投射物永遠 +1")
			var counts: Dictionary = context.card_counts.get(card.skill_id, {})
			counts[card.affix_id] = float(counts.get(card.affix_id, 0.0)) + card.value
			context.card_counts[card.skill_id] = counts
	var total: float = float(context.card_counts.get("mg_basic", {}).get("projectiles", 0.0))
	assert_eq(projectile_cards, int(cap), "剛好出了 %d 張" % int(cap))
	assert_almost_eq(total, cap, EPSILON, "合計不超過上限")


## 現行資料：3 種藥水與 3 位雙效神祇。神祇兩張卡的兩個詞條各自累加；藥水和神祇的同一項數值相加；
## 不同種藥水各自生效；同種再喝一次不疊加。
func test_potions_and_fortune_gods_stack_live() -> void:
	use_live_data()
	var fortune: Array[Dictionary] = []
	for god_id: String in GameData.gods:
		if RunBlessings.is_fortune(GameData.gods[god_id]):
			fortune.append(GameData.gods[god_id])
	assert_eq(fortune.size(), 3, "3 位雙效神祇")
	assert_eq(GameData.potions.size(), 3, "3 種藥水")
	var scales: ScaleCurves = ScaleCurves.from_balance(GameData.balance)
	for god: Dictionary in fortune:
		var god_id: String = str(god["id"])
		var affixes: Array[Dictionary] = RunBlessings.affixes_of(god)
		assert_eq(affixes.size(), 2, "%s 有兩個詞條" % god_id)
		var low: Array[float] = []
		var high: Array[float] = []
		for affix: Dictionary in affixes:
			low.append(float(affix["min"]))
			high.append(float(affix["max"]))
		var blessings: RunBlessings = RunBlessings.new()
		assert_true(blessings.add_fortune(god, low), "%s 第一張" % god_id)
		assert_true(blessings.add_fortune(god, high), "%s 第二張" % god_id)
		var block: StatBlock = StatBlock.new()
		blessings.apply_to(block, god_id)
		var potions: RunPotions = RunPotions.new(
			GameData.get_balance_section("potion_drops"), Rng.new(SEED)
		)
		potions.setup(GameData.potions)
		var potion_values: Dictionary = {}
		for potion_id: String in GameData.potions:
			var data: Dictionary = GameData.potions[potion_id]
			potions.apply(data, block, scales)
			var value: float = float(data["value"])
			if bool(data.get("diminish", false)):
				value = scales.source_affix(RunPotions.CURVE_SOURCE, str(data["stat"]), value)
			potion_values[str(data["stat"])] = (
				float(potion_values.get(str(data["stat"]), 0.0)) + value
			)
		for potion_id: String in GameData.potions:
			potions.apply(GameData.potions[potion_id], block, scales)
		var stats: Dictionary = potion_values.duplicate()
		for k: int in affixes.size():
			var stat: String = str(affixes[k]["stat"])
			stats[stat] = float(stats.get(stat, 0.0))
		for stat: String in stats:
			var god_total: float = blessings.total_of(god_id, stat)
			var expected: float = god_total + float(potion_values.get(stat, 0.0))
			assert_almost_eq(
				block.value_of(StringName(stat)),
				expected,
				EPSILON,
				(
					"%s：%s = 神祇 %.3f + 藥水 %.3f（同種喝兩次不疊加）"
					% [god_id, stat, god_total, float(potion_values.get(stat, 0.0))]
				)
			)
		for k: int in affixes.size():
			assert_almost_eq(
				blessings.total_of(god_id, str(affixes[k]["stat"])),
				low[k] + high[k],
				EPSILON,
				"%s 的 %s 兩張相加" % [god_id, affixes[k]["stat"]]
			)
