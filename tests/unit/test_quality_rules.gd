extends "res://tests/fixtures/baseline_test.gd"
## 品質與發現率（03-formulas.md 第 13、16 節，SX-27、S1.9-04）：指數發現率、強化倍率與傳說 dual、
## 頭目排除低品質、武器品質倍率。用明確參數測（新舊模型都測：exponential 與 shift、倍率、exclude 與 clamp）；
## 最後幾個測試讀現行資料，確認切換後的值。

const TOLERANCE: float = 0.0001
const SAMPLES: int = 1000
const SEED: int = 61
const TARGET_BASE: Array = [54.4, 24.7, 12.9, 6.5, 1.5]
const TARGET_MULTIPLIERS: Array = [1.0, 1.25, 1.5, 2.0, 3.0]
const WEAPON_POWER: Array = [1.0, 1.05, 1.1, 1.15, 1.2]
const LEGENDARY: int = 4


## respones 的目標設定（現行資料切換後的值）。
func _target_config(mode: String = QualityModel.LEGENDARY_DUAL) -> Dictionary:
	return {
		"quality_base": TARGET_BASE,
		"quality_shift_per_10pct": 5.0,
		"quality_shift_split": [2.0, 1.5, 1.0, 0.5],
		"discovery_model": QualityModel.MODEL_EXPONENTIAL,
		"upgrade_multipliers": TARGET_MULTIPLIERS,
		"integer_upgrades": [1, 1, 1, 1, 1],
		"legendary_upgrade_mode": mode,
	}


func _percentages(weights: PackedFloat32Array) -> PackedFloat32Array:
	var total: float = 0.0
	for weight: float in weights:
		total += weight
	var result: PackedFloat32Array = []
	for weight: float in weights:
		result.append(weight / total * 100.0)
	return result


# ==== 發現率 ====


## 錨點：發現率 +100% → 36.26／24.70／19.35／14.62／5.06%。
func test_exponential_anchor() -> void:
	var weights: PackedFloat32Array = QualityModel.weights(_target_config(), 1.0)
	var expected: Array = [36.26, 24.70, 19.35, 14.62, 5.06]
	var percent: PackedFloat32Array = _percentages(weights)
	for index: int in expected.size():
		assert_almost_eq(percent[index], float(expected[index]), 0.01, "第 %d 階" % index)
	var total: float = 0.0
	for weight: float in weights:
		total += weight
	assert_almost_eq(total, 100.0, 0.001, "正規化回基礎權重的總和（百分點）")


## 發現率 0、負值、NaN 都等於基礎權重；越高越偏向高品質，但傳說趨近上限（e → 1）。
func test_exponential_edges() -> void:
	var config: Dictionary = _target_config()
	for discovery: float in [0.0, -0.5, -1.0, NAN]:
		var weights: PackedFloat32Array = QualityModel.weights(config, discovery)
		for index: int in TARGET_BASE.size():
			assert_almost_eq(
				weights[index], float(TARGET_BASE[index]), TOLERANCE, "d = %s" % discovery
			)
	var previous: float = 0.0
	for discovery: float in [0.1, 0.5, 1.0, 3.0, 999999.0]:
		var legendary: float = _percentages(QualityModel.weights(config, discovery))[LEGENDARY]
		assert_gt(legendary, previous, "傳說機率隨發現率單調增加（d = %s）" % discovery)
		previous = legendary
	var limit: Array = []
	for index: int in TARGET_BASE.size():
		limit.append(float(TARGET_BASE[index]) * pow(2.0, float(index)))
	var limit_percent: PackedFloat32Array = _percentages(PackedFloat32Array(limit))
	assert_almost_eq(previous, limit_percent[LEGENDARY], 0.01, "上限是 (1 + e)^i 的 e = 1")


## discovery_model = shift（或缺少）時走舊的移轉模型：結果和 Formulas.quality_weights 一模一樣。
func test_shift_model_is_unchanged() -> void:
	var config: Dictionary = _target_config()
	config["discovery_model"] = QualityModel.MODEL_SHIFT
	var expected: PackedFloat32Array = Formulas.quality_weights(
		0.3, PackedFloat32Array(TARGET_BASE), 5.0, PackedFloat32Array([2.0, 1.5, 1.0, 0.5])
	)
	assert_eq(QualityModel.weights(config, 0.3), expected, "shift")
	config.erase("discovery_model")
	assert_eq(QualityModel.weights(config, 0.3), expected, "缺少時是 shift")


## 升級卡、寶箱卡、裝備共用同一個入口：卡池擲品質的分布跟著 discovery_model 走。
func test_draft_roll_uses_the_model() -> void:
	var context: DraftContext = DraftContext.new()
	context.config = _target_config()
	context.discovery = 1.0
	var rng: Rng = Rng.new(SEED)
	var legendary: int = 0
	for i: int in SAMPLES * 10:
		legendary += 1 if DraftPool.roll_quality(context, rng) == LEGENDARY else 0
	var share: float = float(legendary) / float(SAMPLES * 10)
	assert_almost_eq(share, 0.0506, 0.01, "+100% 的傳說約 5.1%（舊模型是 6%）")


# ==== 最低品質 ====


## 頭目（最低優良）1000 次 0 普通：exclude 與 clamp 兩種模式都成立。
func test_min_quality_never_common() -> void:
	for mode: String in [QualityModel.MIN_MODE_EXCLUDE, QualityModel.MIN_MODE_CLAMP]:
		var config: Dictionary = _target_config()
		config["min_quality_mode"] = mode
		var rng: Rng = Rng.new(SEED)
		var common: int = 0
		for i: int in SAMPLES:
			common += 1 if QualityModel.roll(config, 0.0, rng, 1) == 0 else 0
		assert_eq(common, 0, "%s：頭目不掉普通" % mode)


## exclude 和 clamp 的差別：最低優良時，exclude 的優良 = 24.7 / 45.6 ≈ 54.2%，clamp 是 (54.4 + 24.7)% = 79.1%。
func test_exclude_renormalizes_instead_of_clamping() -> void:
	var config: Dictionary = _target_config()
	var weights: PackedFloat32Array = QualityModel.without_below(
		QualityModel.weights(config, 0.0), 1
	)
	assert_eq(weights[0], 0.0, "普通的權重歸 0")
	assert_almost_eq(_percentages(weights)[1], 24.7 / 45.6 * 100.0, 0.01, "exclude 的優良")
	var counts: Dictionary = {}
	for mode: String in [QualityModel.MIN_MODE_EXCLUDE, QualityModel.MIN_MODE_CLAMP]:
		config["min_quality_mode"] = mode
		var rng: Rng = Rng.new(SEED)
		var uncommon: int = 0
		for i: int in SAMPLES * 10:
			uncommon += 1 if QualityModel.roll(config, 0.0, rng, 1) == 1 else 0
		counts[mode] = float(uncommon) / float(SAMPLES * 10)
	assert_almost_eq(float(counts[QualityModel.MIN_MODE_EXCLUDE]), 0.542, 0.02, "exclude")
	assert_almost_eq(float(counts[QualityModel.MIN_MODE_CLAMP]), 0.791, 0.02, "clamp")


## 排除後沒有權重（基礎權重只有普通）時退回 clamp：拉到最低品質，不會擲出 −1。
func test_exclude_falls_back_when_nothing_remains() -> void:
	var config: Dictionary = _target_config()
	config["quality_base"] = [100.0, 0.0, 0.0, 0.0, 0.0]
	config["min_quality_mode"] = QualityModel.MIN_MODE_EXCLUDE
	var rng: Rng = Rng.new(SEED)
	for i: int in 50:
		assert_eq(QualityModel.roll(config, 0.0, rng, 2), 2, "拉到最低品質")


## GearDrops 的裝備擲品質走同一套：exclude 時災主（最低稀有）的品質分布和 without_below 一致。
func test_gear_drops_use_min_quality_mode() -> void:
	var config: Dictionary = GameData.get_balance_section("loot").merged(_target_config())
	config["min_quality_mode"] = QualityModel.MIN_MODE_EXCLUDE
	var gear_rolls: GearDrops = GearDrops.new(
		config,
		GearGenerator.new(GearCatalog.from_game_data()),
		"swordsman",
		Vector2i(1, 2),
		0.0,
		Rng.new(SEED)
	)
	var rare: int = 0
	for i: int in SAMPLES * 5:
		var quality: int = gear_rolls.roll_quality(0.0, 2)
		assert_true(quality >= 2, "災主最低稀有")
		rare += 1 if quality == 2 else 0
	var expected: float = 12.9 / (12.9 + 6.5 + 1.5)
	assert_almost_eq(float(rare) / float(SAMPLES * 5), expected, 0.03, "稀有 ≈ 61.7%")


# ==== 強化倍率與傳說 dual ====


func _context(mode: String) -> DraftContext:
	var context: DraftContext = DraftContext.new()
	context.config = _target_config(mode)
	context.affix_table = {
		"damage": {"id": "damage", "base": 0.1, "scale": "multiplier"},
		"cooldown": {"id": "cooldown", "base": 6.0, "scale": "multiplier"},
		"duration": {"id": "duration", "base": 0.15, "scale": "multiplier"},
		"pierce": {"id": "pierce", "min": 0.02, "max": 0.1, "scale": "linear"},
	}
	return context


## 規劃書「會變的數字」：傷害 10／12.5／15／20／35%、冷卻 6／7.5／9／12／21 點、
## 持續時間 15／18.75／22.5／30／52.5%；貫穿（linear）維持 2%～10%。
func test_multiplier_values_with_dual() -> void:
	var context: DraftContext = _context(QualityModel.LEGENDARY_DUAL)
	var expected: Dictionary = {
		"damage": [0.1, 0.125, 0.15, 0.2, 0.35],
		"cooldown": [6.0, 7.5, 9.0, 12.0, 21.0],
		"duration": [0.15, 0.1875, 0.225, 0.3, 0.525],
		"pierce": [0.02, 0.04, 0.06, 0.08, 0.1],
	}
	for affix: String in expected:
		for quality: int in 5:
			assert_almost_eq(
				DraftPool.affix_value(context, affix, quality),
				float(expected[affix][quality]),
				TOLERANCE,
				"%s 品質 %d" % [affix, quality]
			)


## dual 的組成是「史詩值 + 稀有值」（同一個詞條）；multiplier_3x 與 none 的傳說是 base × 3。
func test_legendary_modes() -> void:
	var dual: DraftContext = _context(QualityModel.LEGENDARY_DUAL)
	assert_eq(
		DraftPool.legendary_parts(dual, "damage", LEGENDARY),
		PackedFloat32Array([0.2, 0.15]),
		"傷害：史詩 20% + 稀有 15%"
	)
	assert_eq(DraftPool.legendary_parts(dual, "damage", 3), PackedFloat32Array(), "史詩不拆")
	assert_eq(
		DraftPool.legendary_parts(dual, "pierce", LEGENDARY), PackedFloat32Array(), "linear 不拆"
	)
	for mode: String in [QualityModel.LEGENDARY_MULTIPLIER_3X, QualityModel.LEGENDARY_NONE]:
		var context: DraftContext = _context(mode)
		assert_almost_eq(DraftPool.affix_value(context, "damage", LEGENDARY), 0.3, TOLERANCE, mode)
		assert_eq(
			DraftPool.legendary_parts(context, "damage", LEGENDARY), PackedFloat32Array(), mode
		)


# ==== 武器品質倍率 ====


func _weapon_catalog(power: Array) -> GearCatalog:
	var catalog: GearCatalog = GearCatalog.from_game_data()
	var config: Dictionary = catalog.config.duplicate(true)
	config["weapon_power_by_quality"] = power
	catalog.config = config
	return catalog


## 武器的基礎 ATK／MATK × 1／1.05／1.1／1.15／1.2（含精煉）；防具不乘；角色數值（修正值）與裝備頁的
## 文字都讀同一個值。
func test_weapon_power_by_quality() -> void:
	var catalog: GearCatalog = _weapon_catalog(WEAPON_POWER)
	var generator: GearGenerator = GearGenerator.new(catalog)
	var weapon_id: String = catalog.bases_for(GearSlots.WEAPON, "swordsman")[0]
	var head_id: String = catalog.bases_for(GearSlots.HEAD, "swordsman")[0]
	var bonus: float = float(catalog.config.get("refine_base_bonus", 0.0))
	for quality: int in 5:
		var weapon: Dictionary = generator.generate(
			weapon_id, 1, quality, "swordsman", Rng.new(SEED)
		)
		weapon[GearItem.KEY_REFINE] = 3
		var raw: float = float(weapon[GearItem.KEY_VALUE])
		var expected: float = raw * (1.0 + bonus * 3.0) * float(WEAPON_POWER[quality])
		assert_almost_eq(
			GearItem.base_value(weapon, catalog), expected, TOLERANCE, "品質 %d" % quality
		)
		var stat: StringName = StringName(str(catalog.base(weapon_id).get("stat", "")))
		assert_almost_eq(
			GearItem.stat_values(weapon, catalog).get(stat, 0.0), expected, TOLERANCE, "角色數值"
		)
		var line: String = GearText.detail_lines(weapon, catalog)[0]
		assert_true(line.contains(str(roundi(expected))), "裝備頁的文字：%s" % line)
		var head: Dictionary = generator.generate(head_id, 1, quality, "swordsman", Rng.new(SEED))
		assert_almost_eq(
			GearItem.base_value(head, catalog),
			float(head[GearItem.KEY_VALUE]),
			TOLERANCE,
			"防具不乘品質倍率"
		)


## 倍率全 1（快照）或欄位缺少時，武器數值和以前一樣。
func test_weapon_power_defaults_to_one() -> void:
	var catalog: GearCatalog = _weapon_catalog([])
	var generator: GearGenerator = GearGenerator.new(catalog)
	var weapon_id: String = catalog.bases_for(GearSlots.WEAPON, "mage")[0]
	var weapon: Dictionary = generator.generate(weapon_id, 1, LEGENDARY, "mage", Rng.new(SEED))
	assert_eq(GearItem.quality_power(weapon, catalog), 1.0, "沒有欄位時是 1")


# ==== 現行資料 ====


## 現行資料已經切換：指數發現率、強化倍率與 dual、武器品質倍率、頭目排除低品質。
func test_live_data_is_switched() -> void:
	use_live_data()
	var quality: Dictionary = GameData.get_balance_section("quality")
	assert_eq(str(quality.get("discovery_model")), QualityModel.MODEL_EXPONENTIAL, "發現率模型")
	assert_eq(str(quality.get("legendary_upgrade_mode")), QualityModel.LEGENDARY_DUAL, "傳說 dual")
	var weights: PackedFloat32Array = QualityModel.weights(quality, 1.0)
	assert_almost_eq(_percentages(weights)[0], 36.26, 0.01, "現行資料的錨點")
	var loot: Dictionary = GameData.get_balance_section("loot")
	assert_true(QualityModel.excludes_below_min(loot), "頭目排除低品質")
	var context: DraftContext = DraftContext.new()
	context.config = GameData.get_balance_section("draft").merged(quality)
	context.affix_table = GameData.affixes
	assert_almost_eq(DraftPool.affix_value(context, "damage", LEGENDARY), 0.35, TOLERANCE, "傳說傷害卡")
	assert_almost_eq(DraftPool.affix_value(context, "cooldown", 1), 7.5, TOLERANCE, "優良冷卻卡")
	var power: Array = GameData.get_balance_section("gear").get("weapon_power_by_quality", [])
	assert_eq(power, WEAPON_POWER, "武器品質倍率")
