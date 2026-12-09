extends "res://tests/fixtures/baseline_test.gd"
## 寶箱道具（S1.6-02～04、SV-10）：資料表、每件道具的效果、升級與道具欄上限。
## 效果測試：每件道具以傳說品質（最大值）取得，檢查「讀這項數值的地方」真的變了（不只是 StatBlock 有值）。

const SEED: int = 11
const LEGENDARY: int = 4
const SPEC_COUNTS: Dictionary = {"elixir": 10, "blessing": 10, "dish": 6}


func _battle(class_id: String = "swordsman") -> Battle:
	var map: ArenaMap = ArenaMap.from_layout(GameData.get_map("map_test_arena").get("layout", {}))
	var battle: Battle = Battle.new(
		map,
		GameData.get_class_data(class_id),
		GameData.map_monsters("map_test_arena"),
		GameData.balance,
		Rng.new(SEED),
		GameData.skills
	)
	battle.affix_table = GameData.affixes
	battle.set_item_table(GameData.run_items)
	battle.spawner.enabled = false
	return battle


func _max_of(item_id: String) -> float:
	return float(GameData.run_items[item_id].get("max", 0.0))


# ---- 資料 ----


func test_data_counts_and_fields() -> void:
	use_live_data()
	var counts: Dictionary = {}
	var known: Array[StringName] = []
	var constants: Dictionary = (
		(load("res://core/stats/stat_ids.gd") as GDScript).get_script_constant_map()
	)
	for name: String in constants:
		if constants[name] is StringName:
			known.append(constants[name])
	for item_id: String in GameData.run_items:
		var data: Dictionary = GameData.run_items[item_id]
		var category: String = str(data.get("category", ""))
		counts[category] = int(counts.get(category, 0)) + 1
		assert_true(
			known.has(StringName(str(data.get("stat", "")))), "%s 的數值是已知的 StatIds" % item_id
		)
		assert_lt(
			float(data.get("min", 0.0)), float(data.get("max", 0.0)), "%s min < max" % item_id
		)
		assert_gt(float(data.get("min", 0.0)), 0.0, "%s min > 0" % item_id)
		var prefix: String = {"elixir": "elx_", "blessing": "bls_", "dish": "dish_"}.get(
			category, "?"
		)
		assert_true(item_id.begins_with(prefix), "%s 的前綴符合類別 %s" % [item_id, category])
		for key: String in ["ITEM_%s_NAME" % item_id.to_upper()]:
			assert_ne(TranslationServer.translate(key), key, "%s 有翻譯" % key)


func test_spec_ranges() -> void:
	# S1.6-03 的表與 S1.6-04（料理 +1～+5）。
	var expected: Dictionary = {
		"elx_crit": [0.01, 0.05],
		"elx_damage": [0.1, 0.2],
		"elx_hp": [15.0, 30.0],
		"elx_crit_damage": [0.18, 0.4],
		"elx_discovery": [0.1, 0.2],
		"elx_dot": [0.1, 0.2],
		"elx_evasion": [0.01, 0.05],
		"elx_cast": [6.0, 15.0],
		"elx_area": [0.1, 0.2],
		"elx_armor": [0.01, 0.05],
		"bls_damage": [0.18, 0.4],
		"bls_regen": [0.01, 0.05],
		"bls_haste": [4.0, 10.0],
		"bls_lifesteal": [0.001, 0.005],
		"bls_double_cast": [0.01, 0.05],
		"bls_cast": [4.0, 10.0],
		"bls_area": [0.1, 0.2],
		"bls_range": [0.1, 0.2],
		"bls_wisdom": [0.1, 0.2],
		"dish_str": [1.0, 5.0],
		"dish_luk": [1.0, 5.0],
	}
	for item_id: String in expected:
		var data: Dictionary = GameData.run_items[item_id]
		assert_almost_eq(float(data["min"]), float(expected[item_id][0]), 1e-6, "%s 最小值" % item_id)
		assert_almost_eq(float(data["max"]), float(expected[item_id][1]), 1e-6, "%s 最大值" % item_id)
	assert_eq(GameData.run_items["bls_range"].get("classes"), ["swordsman"], "射程祝福只給劍士")
	for quality: int in 5:
		assert_eq(Formulas.quality_value(1.0, 5.0, quality), 1.0 + quality, "料理品質 %d" % quality)
	var counts: Dictionary = {}
	for item_id: String in GameData.run_items:
		var category: String = str(GameData.run_items[item_id].get("category", ""))
		counts[category] = int(counts.get(category, 0)) + 1
	assert_eq(counts, SPEC_COUNTS, "十種靈藥、十種祝福、六種料理")


# ---- 每件道具的效果（傳說品質） ----


func test_every_item_changes_its_consumer() -> void:
	use_live_data()
	for item_id: String in GameData.run_items:
		var battle: Battle = _battle()
		var before: Dictionary = _snapshot(battle)
		var value: float = _max_of(item_id)
		assert_true(battle.add_item(item_id, value, LEGENDARY), "%s 取得成功" % item_id)
		var after: Dictionary = _snapshot(battle)
		var stat: String = str(GameData.run_items[item_id].get("stat", ""))
		var changed: PackedStringArray = []
		for key: String in before:
			if not is_equal_approx(float(before[key]), float(after[key])):
				changed.append(key)
		assert_true(changed.has(stat), "%s：讀 %s 的地方有變（變了 %s）" % [item_id, stat, ", ".join(changed)])


## 每項數值「讀它的地方」的快照（key = 數值 ID）。
func _snapshot(battle: Battle) -> Dictionary:
	var stats: CharacterStats = battle.stats
	var result: Dictionary = {}
	result["crit_bonus"] = stats.crit_rate()
	result["damage_bonus"] = stats.damage_bonus()
	result["hp_flat"] = battle.run.max_hp
	result["crit_damage_bonus"] = stats.crit_damage()
	result["discovery"] = battle.draft_context().discovery
	result["dot_bonus"] = _burn_tick(battle)
	result["evasion_bonus"] = stats.evasion_rate()
	result["cast_speed"] = _cast_time(battle)
	result["area_bonus"] = _flame_burst_area(battle)
	result["damage_reduction"] = Formulas.damage_taken(
		100.0,
		stats.armor(),
		stats.damage_reduction(),
		stats.def_percent(),
		stats.damage_reduction_cap,
		stats.min_damage_taken,
		stats.damage_rounding
	)
	result["periodic_heal"] = _heal_after(battle, 5.5)
	result["haste"] = battle.basic_attack_interval()
	result["lifesteal"] = stats.bonus(StatIds.LIFESTEAL)
	result["double_cast_bonus"] = stats.double_cast_rate()
	result["silver_gain"] = _silver_from(battle, 10.0)
	result["melee_range_bonus"] = battle.attack.reach
	result["xp_gain"] = _xp_from(battle, 2.0)
	result["str"] = stats.atk()
	result["agi"] = stats.haste()
	result["vit"] = battle.run.max_hp
	result["int"] = stats.matk()
	result["dex"] = battle.basic_attack_interval()
	result["luk"] = stats.crit_rate()
	return result


## 一次燃燒（烈焰爆斬，命中 100）在怪物身上的每跳傷害。用暫時的怪物，不留痕跡。
func _burn_tick(battle: Battle) -> float:
	var skill: SkillInstance = SkillInstance.new(GameData.get_skill("sw_flame_burst"), null)
	var index: int = battle.enemies.spawn(0, Vector2(30.0, 30.0))
	var kind: int = EnemyStatuses.Dot.BURN
	battle.skills.apply_statuses(battle, skill, index, 100.0)
	var tick: float = battle.enemies.statuses.dot_damage[index * EnemyStatuses.DOT_KINDS + kind]
	battle.enemies.clear()
	return tick


## 魔法師的第一個要詠唱的技能在這個角色數值下的詠唱時間（劍士沒有詠唱技能時用烈焰爆斬）。
func _cast_time(battle: Battle) -> float:
	return SkillInstance.new(GameData.get_skill("sw_flame_burst"), null).cast_time(battle.stats)


## 學會烈焰爆斬後的半徑（範圍加成）。
func _flame_burst_area(battle: Battle) -> float:
	var skill: SkillInstance = battle.skills.get_skill("sw_flame_burst")
	if skill == null:
		skill = battle.learn_skill(GameData.get_skill("sw_flame_burst"))
	return skill.area()


## 把 HP 設成 1、經過 seconds 秒（沒有怪）之後回復了多少（含自然回復）。
func _heal_after(battle: Battle, seconds: float) -> float:
	var copy: Battle = _battle()
	for item_id: String in battle.inventory.order:
		copy.add_item(item_id, battle.inventory.totals[item_id], LEGENDARY)
	copy.run.hp = 1.0
	var steps: int = roundi(seconds / 0.1)
	for k: int in steps:
		copy.step(0.1, ViewFrame.from_rect(Rect2(-10.0, -10.0, 20.0, 20.0)))
	return copy.run.hp - 1.0


## 玩家腳下掉 amount 碎銀，撿起來後增加多少。
func _silver_from(battle: Battle, amount: float) -> float:
	var copy: Battle = _battle()
	for item_id: String in battle.inventory.order:
		copy.add_item(item_id, battle.inventory.totals[item_id], LEGENDARY)
	copy.loot_enabled = true
	copy.silver_pickups.drop(copy.motor.position, amount)
	copy.step(0.1, ViewFrame.from_rect(Rect2(-10.0, -10.0, 20.0, 20.0)))
	return copy.silver


func _xp_from(battle: Battle, amount: float) -> float:
	var copy: Battle = _battle()
	for item_id: String in battle.inventory.order:
		copy.add_item(item_id, battle.inventory.totals[item_id], LEGENDARY)
	copy.pickups.drop(copy.motor.position, amount)
	copy.step(0.1, ViewFrame.from_rect(Rect2(-10.0, -10.0, 20.0, 20.0)))
	return copy.run.xp


# ---- 精確數值（每項數值至少一件） ----


func test_exact_values() -> void:
	var battle: Battle = _battle()
	var base_reach: float = battle.attack.reach
	var base_area: float = _flame_burst_area(battle)
	var crit_battle: Battle = _battle()
	var base_crit: float = crit_battle.stats.crit_rate()
	crit_battle.add_item("elx_crit", 0.05, LEGENDARY)
	assert_almost_eq(crit_battle.stats.crit_rate(), base_crit + 0.05, 1e-6, "爆擊率 +5%")
	battle.add_item("bls_range", 0.2, LEGENDARY)
	# 射程加成過雙曲曲線 x / (1 + x / 2)（SX-25）：+20% → +18.18%。
	assert_almost_eq(battle.attack.reach, base_reach * (1.0 + 0.2 / 1.1), 1e-5, "劍士普攻射程 +20% 過曲線")
	battle.add_item("elx_area", 0.2, LEGENDARY)
	battle.add_item("bls_area", 0.1, 0)
	assert_almost_eq(_flame_burst_area(battle), base_area * 1.3, 1e-5, "範圍靈藥 + 範圍祝福相加 = +30%")
	var later: SkillInstance = battle.learn_skill(GameData.get_skill("sw_whirlwind"))
	assert_almost_eq(later.area_bonus, 0.3, 1e-6, "之後學的技能也有範圍加成")
	var damage_battle: Battle = _battle()
	damage_battle.add_item("elx_damage", 0.2, LEGENDARY)
	damage_battle.add_item("bls_damage", 0.4, LEGENDARY)
	assert_almost_eq(damage_battle.stats.damage_bonus(), 0.6, 1e-6, "傷害靈藥 + 傷害祝福 = +60%")
	battle.add_item("elx_damage", 0.2, LEGENDARY)
	assert_eq(battle.inventory.count(), 4, "四件（道具欄 4 格，WP6A）")
	assert_false(battle.add_item("bls_haste", 10.0, LEGENDARY), "第五件取得失敗")
	assert_almost_eq(battle.draft_context().discovery, 0.0, 1e-6, "沒有發現率道具時 0")


func test_area_bonus_adds_to_affix() -> void:
	var battle: Battle = _battle()
	var skill: SkillInstance = battle.learn_skill(GameData.get_skill("sw_flame_burst"))
	var radius: float = skill.param("radius")
	skill.add_affix(SkillInstance.AFFIX_AREA, 0.15)
	battle.add_item("elx_area", 0.2, LEGENDARY)
	assert_almost_eq(skill.area(), radius * (1.0 + 0.15 + 0.2), 1e-5, "半徑 × (1 + 詞條 + 道具)")
	assert_almost_eq(skill.area_multiplier(), 1.35, 1e-6, "倍率")


func test_hp_elixir_raises_current_hp() -> void:
	var battle: Battle = _battle()
	var max_before: float = battle.run.max_hp
	var hp_before: float = battle.run.hp
	battle.add_item("elx_hp", 30.0, LEGENDARY)
	assert_gt(battle.run.max_hp, max_before + 29.0, "最大 HP 至少 +30（再乘 VIT 與等級倍率）")
	assert_almost_eq(battle.run.hp - hp_before, battle.run.max_hp - max_before, 1e-4, "目前 HP 同步增加")
	var vit_before: float = battle.run.max_hp
	battle.add_item("dish_vit", 5.0, LEGENDARY)
	assert_gt(battle.run.max_hp, vit_before, "VIT 料理也提高最大 HP")


func test_periodic_heal_exact() -> void:
	var battle: Battle = _battle()
	battle.add_item("bls_regen", 0.05, LEGENDARY)
	battle.run.hp = 1.0
	var regen: float = battle.stats.regen()
	for k: int in 49:
		battle.step(0.1, ViewFrame.from_rect(Rect2(-10.0, -10.0, 20.0, 20.0)))
	assert_almost_eq(battle.run.hp, 1.0 + regen * 4.9, 1e-3, "4.9 秒：還沒觸發")
	battle.step(0.1001, ViewFrame.from_rect(Rect2(-10.0, -10.0, 20.0, 20.0)))
	assert_almost_eq(
		battle.run.hp, 1.0 + regen * 5.0001 + battle.run.max_hp * 0.05, 1e-2, "5 秒：回復最大 HP 5%"
	)


func test_dot_bonus_exact() -> void:
	var battle: Battle = _battle()
	var base: float = _burn_tick(battle)
	assert_almost_eq(base, 18.0, 1e-4, "烈焰爆斬燃燒每跳 = 命中 100 × 0.18")
	battle.add_item("elx_dot", 0.2, LEGENDARY)
	assert_almost_eq(_burn_tick(battle), 21.6, 1e-4, "持續傷害 +20% → 21.6")


func test_silver_and_xp_gain_exact() -> void:
	var battle: Battle = _battle()
	battle.add_item("bls_harvest", 0.3, LEGENDARY)
	battle.add_item("bls_wisdom", 0.2, LEGENDARY)
	assert_almost_eq(_silver_from(battle, 10.0), 13.0, 1e-4, "碎銀 +30%")
	assert_almost_eq(_xp_from(battle, 2.0), 2.4, 1e-4, "經驗 +20%")
	assert_almost_eq(battle.draft_context().discovery, 0.1, 1e-6, "豐收祝福傳說品質另加發現率 10%")
	var common: Battle = _battle()
	common.add_item("bls_harvest", 0.1, 0)
	assert_almost_eq(common.draft_context().discovery, 0.0, 1e-6, "普通品質沒有發現率")


func test_xp_gain_applies_to_shards_already_on_ground() -> void:
	var battle: Battle = _battle()
	battle.pickups.drop(battle.motor.position + Vector2(3.0, 0.0), 2.0)
	battle.add_item("bls_wisdom", 0.2, LEGENDARY)
	for k: int in 20:
		battle.step(0.1, ViewFrame.from_rect(Rect2(-10.0, -10.0, 20.0, 20.0)))
	assert_almost_eq(battle.run.xp, 2.4, 1e-4, "撿起時才乘，所以先掉的魂晶也算")


func test_range_blessing_ignored_for_mage_attack() -> void:
	var battle: Battle = _battle("mage")
	var reach: float = battle.attack.reach
	battle.add_item("bls_range", 0.2, LEGENDARY)
	assert_almost_eq(battle.attack.reach, reach, 1e-6, "魔法師普攻不是近戰，射程不變")


# ---- 升級與道具欄 ----


func test_upgrade_does_not_take_slot() -> void:
	var battle: Battle = _battle()
	battle.add_item("elx_damage", 0.1, 0)
	battle.add_item("elx_damage", 0.15, 2)
	assert_eq(battle.inventory.count(), 1, "同一件道具只佔一格")
	assert_eq(battle.inventory.level_of("elx_damage"), 2, "等級 2")
	assert_almost_eq(battle.stats.damage_bonus(), 0.25, 1e-6, "數值相加，不重複疊加修飾器")


func test_full_slots_reject_new_item() -> void:
	var battle: Battle = _battle()
	for item_id: String in ["elx_crit", "elx_damage", "elx_hp", "dish_str"]:
		assert_true(battle.add_item(item_id, _max_of(item_id), 0), "取得 %s" % item_id)
	assert_false(battle.add_item("bls_haste", 4.0, 0), "第五件新道具取得失敗")
	assert_true(battle.add_item("dish_str", 1.0, 0), "已持有的仍可升級")
	assert_eq(battle.inventory.count(), 4, "仍是四件")


# ---- 文字 ----


func test_every_item_text_renders() -> void:
	use_live_data()
	for item_id: String in GameData.run_items:
		var data: Dictionary = GameData.run_items[item_id]
		for quality: int in [0, LEGENDARY]:
			var value: float = Formulas.quality_value(
				float(data["min"]), float(data["max"]), quality
			)
			var lines: PackedStringArray = [
				ItemText.name_of(item_id),
				ItemText.category_of(data),
				ItemText.effect_line(data, value),
				ItemText.extra_line(data, quality),
			]
			for line: String in lines:
				assert_false(line.contains("ITEM_"), "%s 沒有未翻譯的鍵：%s" % [item_id, line])
				assert_false(
					line.contains("%s") or line.contains("%d"), "%s 沒有殘留的格式：%s" % [item_id, line]
				)
			assert_true(
				(
					ItemText.effect_line(data, value).contains(
						ItemText.number(
							value * 100.0 if str(data["display"]).begins_with("percent") else value
						)
					)
					or str(data["display"]) == "periodic_heal"
				),
				"%s 的效果行有數值（%s）" % [item_id, ItemText.effect_line(data, value)]
			)


func test_item_text_examples() -> void:
	var table: Dictionary = GameData.run_items
	assert_eq(ItemText.effect_line(table["elx_damage"], 0.125), "傷害 +12.5%", "百分比")
	assert_eq(ItemText.effect_line(table["elx_armor"], 0.05), "受到傷害 −5%", "減傷")
	assert_eq(ItemText.effect_line(table["elx_cast"], 8.25), "詠唱速度 +8.25", "固定值")
	assert_eq(ItemText.effect_line(table["dish_str"], 5.0), "STR +5", "料理")
	assert_eq(ItemText.effect_line(table["bls_regen"], 0.03), "每 5 秒回復最大 HP 3%", "定時回復")
	assert_eq(ItemText.effect_line(table["bls_lifesteal"], 0.002), "吸血 +0.2%", "吸血")
	assert_eq(ItemText.extra_line(table["bls_harvest"], LEGENDARY), "發現率 +10%", "豐收祝福傳說的額外效果")
	assert_eq(ItemText.extra_line(table["bls_harvest"], 3), "", "史詩沒有額外效果")
	assert_eq(ItemText.number(10.0), "10", "整數")
	assert_eq(ItemText.number(0.0), "0", "零")
