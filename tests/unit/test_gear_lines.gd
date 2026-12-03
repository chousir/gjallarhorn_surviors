extends GutTest
## 裝備附加能力的生成（SX-39，phase-06g-gear-affixes.md 第 3 節）：讀現行資料（凍結快照還是舊詞綴）。
## 每個基底 × 職業 × 品質抽樣：行數、第 N 行來自第 N 行的池、重複規則、職業限制、目標合法、
## 盾牌 0 行、同種子重現；一條給兩個數值的詞條存檔再讀回仍然兩個都加；ATK%、MATK% 乘在總值上。

const SAMPLES: int = 40
const SEED: int = 61
const TOLERANCE: float = 0.0001
const CLASS_IDS: PackedStringArray = ["swordsman", "mage"]

var _catalog: GearCatalog
var _generator: GearGenerator


func before_all() -> void:
	_catalog = GearCatalog.from_game_data()
	_generator = GearGenerator.new(_catalog)


## 基底 × 能穿的職業（兩職業都能穿的基底兩個都抽）。
func _cases() -> Array[Array]:
	var result: Array[Array] = []
	for base_id: String in _catalog.bases:
		for class_id: String in CLASS_IDS:
			if _catalog.is_wearable(base_id, class_id):
				result.append([base_id, class_id])
	return result


func _group(base_id: String) -> String:
	if _catalog.slot_of(base_id) == GearSlots.WEAPON:
		return str(_catalog.base(base_id).get("series", ""))
	return str(_catalog.slot_groups.get(_catalog.slot_of(base_id), ""))


## 第 line 行（從 1 起算）池裡的詞條 ID。
func _pool_ids(base_id: String, line: int) -> Array[String]:
	var pool: Array = (
		_catalog.legendary_pool
		if line > GearCatalog.POOL_LINES
		else _catalog.pools.get(_group(base_id), [])[line - 1]
	)
	var result: Array[String] = []
	for entry: Variant in pool:
		result.append(str((entry as Dictionary).get("id", "")))
	return result


## 每個基底 × 職業 × 品質抽 SAMPLES 件，逐件交給 check（item, base_id, class_id, quality）。
func _sample_all(check: Callable) -> void:
	var rng: Rng = Rng.new(SEED)
	for case: Array in _cases():
		for quality: int in _catalog.quality_count():
			for i: int in SAMPLES:
				var item: Dictionary = _generator.generate(case[0], 5, quality, case[1], rng)
				check.call(item, case[0], case[1], quality)


func test_uses_pools() -> void:
	assert_true(_catalog.has_pools(), "現行資料有附加能力的池")
	assert_eq(_catalog.quality_count(), 5, "五種品質")


## 行數 = lines_by_quality[品質]（盾牌 0 行），新裝備沒有舊的傳說技能傷害。
func test_line_counts() -> void:
	var wrong: Array[String] = []
	_sample_all(
		func(item: Dictionary, base_id: String, class_id: String, quality: int) -> void:
			var expected: int = 0 if _catalog.slot_of(base_id) == GearSlots.SHIELD else quality
			if GearItem.affixes(item).size() != expected or not GearItem.legendary(item).is_empty():
				wrong.append("%s %s 品質 %d" % [base_id, class_id, quality])
	)
	assert_eq(wrong, [] as Array[String], "行數不對：%s" % ", ".join(wrong.slice(0, 5)))


## 第 N 行的詞條 ID 在第 N 行的池裡。
func test_lines_from_pools() -> void:
	var wrong: Array[String] = []
	_sample_all(
		func(item: Dictionary, base_id: String, _class_id: String, _quality: int) -> void:
			var rows: Array[Dictionary] = GearItem.affixes(item)
			for k: int in rows.size():
				var id: String = str(rows[k].get(GearItem.KEY_ID, ""))
				if not _pool_ids(base_id, k + 1).has(id):
					wrong.append("%s 第 %d 行 %s" % [base_id, k + 1, id])
	)
	assert_eq(wrong, [] as Array[String], ", ".join(wrong.slice(0, 5)))


## 同一個數值（有目標的以前綴算）最多 max_same_stat 次；第 4 行不和前三行重複。
func test_repeat_rule() -> void:
	var cap: int = int(_catalog.config.get("max_same_stat", 0))
	assert_eq(cap, 2, "資料：同一個數值最多兩次")
	var wrong: Array[String] = []
	var seen_twice: Array[bool] = [false]
	_sample_all(
		func(item: Dictionary, base_id: String, _class_id: String, _quality: int) -> void:
			var counts: Dictionary[String, int] = {}
			var rows: Array[Dictionary] = GearItem.affixes(item)
			for k: int in rows.size():
				for key: String in _repeat_keys(rows[k]):
					if k >= GearCatalog.POOL_LINES and counts.has(key):
						wrong.append("%s 第 4 行重複 %s" % [base_id, key])
					counts[key] = int(counts.get(key, 0)) + 1
			for key: String in counts:
				if counts[key] > cap:
					wrong.append("%s 的 %s 出現 %d 次" % [base_id, key, counts[key]])
				if counts[key] == cap:
					seen_twice[0] = true
	)
	assert_eq(wrong, [] as Array[String], ", ".join(wrong.slice(0, 5)))
	assert_true(seen_twice[0], "抽樣裡有出現兩次的數值（防具第 1、3 行的 HP）")


func _repeat_keys(row: Dictionary) -> PackedStringArray:
	var result: PackedStringArray = []
	for stat: String in GearItem.affix_stats(row):
		result.append(stat.get_slice(":", 0) if not row.has(GearItem.KEY_STATS) else stat)
	return result


## STR 只給劍士、INT 只給魔法師（兩職業都能穿的飾品依掉落時的職業）。
func test_class_limits() -> void:
	var wrong: Array[String] = []
	_sample_all(
		func(item: Dictionary, base_id: String, class_id: String, _quality: int) -> void:
			var owner: String = _catalog.effective_class(base_id, class_id)
			for row: Dictionary in GearItem.affixes(item):
				var stat: String = str(row.get(GearItem.KEY_STAT, ""))
				if (stat == "str" and owner != "swordsman") or (stat == "int" and owner != "mage"):
					wrong.append("%s（%s）擲到 %s" % [base_id, owner, stat])
	)
	assert_eq(wrong, [] as Array[String], ", ".join(wrong.slice(0, 5)))


## 擲到目標的鍵是合法的屬性或種族；抽樣裡兩種目標都出現過。
func test_targets() -> void:
	var races: PackedStringArray = PackedStringArray(GameData.balance.get("races", []))
	var wrong: Array[String] = []
	var seen: Dictionary[String, bool] = {}
	_sample_all(
		func(item: Dictionary, _base_id: String, _class_id: String, _quality: int) -> void:
			for row: Dictionary in GearItem.affixes(item):
				var stat: String = str(row.get(GearItem.KEY_STAT, ""))
				if not stat.contains(":") or row.has(GearItem.KEY_STATS):
					continue
				var prefix: String = stat.get_slice(":", 0)
				var target: String = stat.get_slice(":", 1)
				var element: bool = prefix in ["damage_vs_element", "resist_element"]
				var legal: PackedStringArray = ElementIds.IDS if element else races
				if not legal.has(target):
					wrong.append(stat)
				seen[prefix] = true
	)
	assert_eq(wrong, [] as Array[String], ", ".join(wrong.slice(0, 5)))
	for prefix: String in ["damage_vs_element", "damage_vs", "resist_element", "resist_race"]:
		assert_true(seen.has(prefix), "抽樣裡有 %s 的詞條" % prefix)


func test_same_seed_same_item() -> void:
	var first: Dictionary = _generator.generate("eq_war_spear", 7, 4, "swordsman", Rng.new(5))
	var second: Dictionary = _generator.generate("eq_war_spear", 7, 4, "swordsman", Rng.new(5))
	assert_eq(first, second, "同種子得到同一件")
	assert_eq(GearItem.affixes(first).size(), 4, "傳說 4 行")


## 對頭目與災主：一條給兩個數值；存檔（JSON）再讀回，兩個數值都還在。
func test_multi_stat_row_survives_save() -> void:
	var rng: Rng = Rng.new(SEED)
	var found: Dictionary = {}
	for i: int in 400:
		var item: Dictionary = _generator.generate("eq_oak_staff", 1, 3, "mage", rng)
		for row: Dictionary in GearItem.affixes(item):
			if str(row.get(GearItem.KEY_ID, "")) == "vs_boss":
				found = item
		if not found.is_empty():
			break
	assert_false(found.is_empty(), "抽到對頭目與災主")
	var loaded: Dictionary = JSON.parse_string(JSON.stringify(found))
	var values: Dictionary[StringName, float] = GearItem.stat_values(loaded, _catalog)
	assert_gt(values.get(&"damage_vs:miniboss", 0.0), 0.0, "對頭目")
	assert_almost_eq(
		values.get(&"damage_vs:miniboss", 0.0), values.get(&"damage_vs:boss", -1.0), TOLERANCE, "同值"
	)


func test_starter_gear_has_no_lines() -> void:
	for class_id: String in CLASS_IDS:
		for item: Dictionary in _generator.starter_gear(GameData.get_class_data(class_id)):
			assert_eq(GearItem.affixes(item).size(), 0, "%s 的初始裝備沒有附加能力" % class_id)


## ATK% 與 MATK% 乘在素質算式的結果上（03-formulas.md 第 2 節）。
func test_attack_pct_multiplies_total() -> void:
	for class_id: String in CLASS_IDS:
		var stats: CharacterStats = CharacterStats.new(
			GameData.get_class_data(class_id), {}, GameData.balance
		)
		stats.block.add_modifier(
			Modifier.flat(StatIds.EQUIPMENT_ATK, 30.0, "test", Modifier.SourceKind.EQUIPMENT)
		)
		stats.block.add_modifier(
			Modifier.flat(StatIds.EQUIPMENT_MATK, 40.0, "test", Modifier.SourceKind.EQUIPMENT)
		)
		var atk: float = stats.atk()
		var matk: float = stats.matk()
		stats.block.add_modifier(
			Modifier.flat(StatIds.ATK_PCT, 0.03, "test", Modifier.SourceKind.EQUIPMENT)
		)
		stats.block.add_modifier(
			Modifier.flat(StatIds.MATK_PCT, 0.1, "test", Modifier.SourceKind.EQUIPMENT)
		)
		assert_gt(atk, 0.0, "有 ATK")
		assert_almost_eq(stats.atk(), atk * 1.03, TOLERANCE, "%s ATK × 1.03" % class_id)
		assert_almost_eq(stats.matk(), matk * 1.1, TOLERANCE, "%s MATK × 1.1" % class_id)
