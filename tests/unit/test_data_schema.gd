extends GutTest
## data/*.json 的欄位驗證（04-architecture.md 第 9 節）：必要欄位、ID 唯一、數值合理。
## 每新增一種資料檔，就在這裡補上它的驗證。

const MAP_ID_PREFIX: String = "map_"
## 怪物 ID 的前綴依階級（02-naming.md）：一般怪 mob_、頭目 mini_、災主 boss_。
const MONSTER_ID_PREFIX: Dictionary[String, String] = {
	"normal": "mob_", "miniboss": "mini_", "boss": "boss_"
}
## 技能參數裡不必是正數的（重擊的補圓間隔、內半徑、留下的毒池，頭目招式的最小距離與追蹤時間，
## 彈幕的波間隔與每波轉角可以是 0）。
const ZERO_OK_PARAMS: Array[String] = [
	"spacing",
	"min_range",
	"track",
	"inner_radius",
	"pool_duration",
	"pool_damage",
	"wave_interval",
	"rotate_deg"
]
## 空間雜湊格的格寬要比「兩隻最大的怪剛好相碰」的距離再多這麼多，
## 推擠才能只看相鄰的格子（含讓路的判定距離與一幀內的移動量）。
const HASH_CELL_SLACK: float = 0.1
## 地圖危險的種類 → 一定要有的欄位（新的種類加在這裡）。
const HAZARD_KEYS: Dictionary = {
	"ghost_carts":
	[
		"count",
		"speed",
		"radius",
		"hit_ratio",
		"mob_hit_ratio",
		"hit_cooldown",
		"warn_length",
		"color"
	],
	"rockfall": ["interval", "count", "radius", "windup", "scatter", "hit_ratio", "mob_hit_ratio"],
	"fog_patches":
	[
		"first_time",
		"interval",
		"count",
		"radius",
		"distance",
		"duration",
		"fade",
		"reveal_radius",
		"color",
		"opacity",
	],
	"puddles": ["move_multiplier", "color", "circles"],
}
const SHAPES: Array[String] = ["box", "cylinder"]
const CLASS_IDS: Array[String] = ["swordsman", "mage"]
## 普攻的技能 ID 前綴（02-naming.md）。
const CLASS_SKILL_PREFIX: Dictionary[String, String] = {"swordsman": "sw_", "mage": "mg_"}


func _assert_positive(section: Dictionary, key: String, label: String) -> void:
	assert_true(section.has(key), "%s 有欄位 %s" % [label, key])
	assert_gt(float(section.get(key, 0.0)), 0.0, "%s.%s 為正數" % [label, key])


func _is_pair(value: Variant) -> bool:
	if not value is Array or (value as Array).size() != 2:
		return false
	var pair: Array = value
	return (pair[0] is float or pair[0] is int) and (pair[1] is float or pair[1] is int)


func test_balance_player() -> void:
	var player: Dictionary = GameData.get_balance_section("player")
	for key: String in ["move_speed", "radius", "turn_rate"]:
		_assert_positive(player, key, "balance.player")


func test_balance_camera() -> void:
	var camera: Dictionary = GameData.get_balance_section("camera")
	for key: String in ["pitch_deg", "fov_deg", "distance", "follow_rate"]:
		_assert_positive(camera, key, "balance.camera")
	assert_lt(float(camera.get("pitch_deg", 0.0)), 90.0, "俯角小於 90 度")
	for pair: Array in [
		["pitch_min_deg", "pitch_deg", "pitch_max_deg"],
		["distance_min", "distance", "distance_max"]
	]:
		var low: float = float(camera.get(pair[0], INF))
		var high: float = float(camera.get(pair[2], -INF))
		assert_lte(low, float(camera.get(pair[1], -INF)), "預設 %s 不低於 %s" % [pair[1], pair[0]])
		assert_gte(high, float(camera.get(pair[1], INF)), "預設 %s 不高於 %s" % [pair[1], pair[2]])
	# 視角的一半要小於最低俯角，畫面上緣才照得到地面（距離上限的計算需要）。
	assert_lt(
		float(camera.get("fov_deg", 0.0)) * 0.5,
		float(camera.get("pitch_min_deg", 0.0)),
		"最低俯角時畫面上緣照得到地面"
	)


func test_balance_navigation() -> void:
	var navigation: Dictionary = GameData.get_balance_section("navigation")
	for key: String in ["grid_margin", "stuck_time", "stuck_progress_ratio"]:
		_assert_positive(navigation, key, "balance.navigation")
	assert_lt(float(navigation.get("stuck_progress_ratio", 1.0)), 1.0, "卡住判定比例小於 1")


func test_balance_enemies() -> void:
	var enemies: Dictionary = GameData.get_balance_section("enemies")
	var positive: Array[String] = [
		"capacity",
		"hash_cell_size",
		"separation_stiffness",
		"contact_range",
		"contact_interval",
		"hit_flash_time",
		"flow_radius",
		"flow_interval",
		"flow_cells_per_frame",
		"flow_margin",
	]
	for key: String in positive:
		_assert_positive(enemies, key, "balance.enemies")
	assert_true(enemies.has("yield_margin"), "balance.enemies 有欄位 yield_margin")
	assert_gte(float(enemies.get("yield_margin", -1.0)), 0.0, "yield_margin 不為負")
	assert_lte(float(enemies.get("separation_stiffness", 2.0)), 1.0, "推擠比例不超過 1")
	var wall_cost: int = int(enemies.get("flow_wall_cost", 0))
	assert_between(
		wall_cost, 0, FlowField.MAX_WALL_COST, "牆邊成本在 0～%d（單步成本小於分桶數）" % FlowField.MAX_WALL_COST
	)
	# 只看一般怪：頭目與災主比一格大，由 EnemyManager._push_from_big 另外推開。
	var max_radius: float = 0.0
	for monster: Dictionary in GameData.monsters:
		if str(monster.get("rank", "normal")) == "normal":
			max_radius = maxf(max_radius, float(monster.get("radius", 0.0)))
	# 兩隻怪會互相影響的最遠距離：身體半徑和（推擠）與核心距離 + 讓路距離（讓路）的較大者。
	var pair_reach: float = maxf(
		max_radius * 2.0,
		(
			max_radius * 2.0 * float(enemies.get("core_ratio", 1.0))
			+ float(enemies.get("yield_margin", 0.0))
		)
	)
	assert_gte(
		float(enemies.get("hash_cell_size", 0.0)),
		pair_reach + HASH_CELL_SLACK,
		"空間雜湊格的格寬放得下兩隻最大的怪會互相影響的距離"
	)
	# 菁英比較大：兩隻最大的菁英的「核心距離 + 讓路距離」（硬碰撞與讓路）仍要放得進一格；
	# 核心以外的身體重疊（只有弱推力）有一小段超出格寬、偶爾會漏掉，可以接受。
	var elite_radius: float = (
		max_radius * float(GameData.get_balance_section("elites").get("scale", 1.0))
	)
	assert_gte(
		float(enemies.get("hash_cell_size", 0.0)),
		(
			elite_radius * 2.0 * float(enemies.get("core_ratio", 1.0))
			+ float(enemies.get("yield_margin", 0.0))
		),
		"空間雜湊格的格寬放得下兩隻最大的菁英的核心距離 + 讓路距離"
	)
	for key: String in ["core_ratio", "soft_separation_rate", "default_attack_range"]:
		_assert_positive(enemies, key, "balance.enemies")
	assert_lte(float(enemies.get("core_ratio", 2.0)), 1.0, "核心比例不超過 1")


func test_balance_spawner() -> void:
	var spawner: Dictionary = GameData.get_balance_section("spawner")
	for key: String in [
		"max_alive", "base_rate", "view_margin", "band_width", "placement_attempts"
	]:
		_assert_positive(spawner, key, "balance.spawner")
	assert_true(spawner.has("rate_growth_per_minute"), "balance.spawner 有欄位 rate_growth_per_minute")
	assert_gte(float(spawner.get("rate_growth_per_minute", -1.0)), 0.0, "生成率成長不為負")
	var capacity: int = int(GameData.get_balance_section("enemies").get("capacity", 0))
	assert_lte(int(spawner.get("max_alive", 0)), capacity, "同時上限不超過怪物容量")
	# 生成點要在畫面外：畫面下緣（鏡頭這一側）照到的地面離生怪帶內緣的距離 g，要蓋得住怪的頭
	# 從下緣露出（下緣射線和地面的夾角是俯角 + 半視角，g ≥ 高度 ÷ tan(夾角) + 半徑）。
	# 每個允許的俯角都用拉到最遠時的距離檢查（前緣靠距離上限保證，見 test_camera_math_grid）。
	# 頭目與災主由生成導演生在更外面（spawn_director.boss_extra_margin），在 test_spawn_director 檢查。
	var camera: Dictionary = GameData.get_balance_section("camera")
	var margin: float = float(spawner.get("view_margin", 0.0))
	var half: Vector2 = ViewFrame.half_from(camera)
	var fov: float = float(camera.get("fov_deg", 0.0))
	var pitch: float = float(camera.get("pitch_min_deg", 0.0))
	var exposed: PackedStringArray = []
	while pitch <= float(camera.get("pitch_max_deg", 0.0)):
		var distance: float = minf(
			float(camera.get("distance_max", 0.0)),
			CameraMath.max_distance(pitch, fov, FollowCamera.REFERENCE_ASPECT, half, margin)
		)
		var hits: PackedVector2Array = CameraMath.footprint(
			pitch, distance, fov, FollowCamera.REFERENCE_ASPECT
		)
		var gap: float = half.y + margin - maxf(hits[2].y, hits[3].y)
		var slope: float = tan(deg_to_rad(pitch + fov * 0.5))
		for monster: Dictionary in GameData.monsters:
			if str(monster.get("rank", "normal")) != "normal":
				continue
			var needed: float = (
				float(monster.get("height", 0.0)) / slope + float(monster.get("radius", 0.0))
			)
			if gap < needed:
				exposed.append("%s（%.0f°）" % [monster.get("id"), pitch])
		pitch += 1.0
	assert_eq(exposed.size(), 0, "生成時整隻在畫面下緣外：%s" % ", ".join(exposed))


func test_balance_run_level() -> void:
	var run_level: Dictionary = GameData.get_balance_section("run_level")
	for key: String in ["xp_base", "xp_linear", "xp_quadratic"]:
		assert_true(run_level.has(key), "balance.run_level 有欄位 %s" % key)
		assert_gte(float(run_level.get(key, -1.0)), 0.0, "run_level.%s 不為負" % key)
	assert_gt(
		Formulas.run_level_xp_to_next(
			1,
			float(run_level.get("xp_base", 0.0)),
			float(run_level.get("xp_linear", 0.0)),
			float(run_level.get("xp_quadratic", 0.0))
		),
		0.0,
		"升到 Lv.2 需要正數的經驗"
	)


func test_balance_combat_sections() -> void:
	_assert_positive(GameData.get_balance_section("combat"), "swing_show_time", "balance.combat")
	var projectiles: Dictionary = GameData.get_balance_section("projectiles")
	for key: String in ["capacity", "lifetime_slack"]:
		_assert_positive(projectiles, key, "balance.projectiles")
	assert_gte(float(projectiles.get("lifetime_slack", 0.0)), 1.0, "投射物至少飛得到射程")
	var numbers: Dictionary = GameData.get_balance_section("damage_numbers")
	for key: String in ["capacity", "lifetime", "rise_speed", "start_height", "player_hit_merge"]:
		_assert_positive(numbers, key, "balance.damage_numbers")
	assert_lte(
		float(numbers.get("player_hit_merge", 0.0)),
		float(numbers.get("lifetime", 0.0)),
		"受傷數字的合併時間不超過數字的壽命"
	)


func test_balance_pickups() -> void:
	var pickups: Dictionary = GameData.get_balance_section("pickups")
	for key: String in [
		"capacity", "magnet_radius", "collect_radius", "attract_speed", "attract_acceleration"
	]:
		_assert_positive(pickups, key, "balance.pickups")
	assert_lt(
		float(pickups.get("collect_radius", 0.0)),
		float(pickups.get("magnet_radius", 0.0)),
		"拾取半徑小於磁吸半徑"
	)
	var tiers: Variant = pickups.get("shard_tiers", [])
	assert_true(tiers is Array and (tiers as Array).size() == 3, "魂晶有藍／綠／紅三階")
	if tiers is Array:
		var previous: float = 0.0
		for value: Variant in tiers as Array:
			assert_gt(float(value), previous, "各階門檻遞增")
			previous = float(value)


func test_balance_attributes_and_combat_stats() -> void:
	var attributes: Dictionary = GameData.get_balance_section("attributes")
	for key: String in ["initial_value", "max_value", "creation_points", "reset_silver"]:
		_assert_positive(attributes, key, "balance.attributes")
	assert_gt(
		int(attributes.get("max_value", 0)), int(attributes.get("initial_value", 0)), "素質上限高於初始值"
	)
	var combat_stats: Dictionary = GameData.get_balance_section("combat_stats")
	_assert_positive(combat_stats, "crit_damage_base", "balance.combat_stats")
	assert_gte(float(combat_stats.get("crit_damage_base", 0.0)), 1.0, "爆擊傷害倍率至少 1")
	# 冷卻縮減點數（第 4 節，D-14；curves.cooldown 的 separate_*）：上限 0 < cap < 1、半值點數 > 0。
	var curves: Dictionary = GameData.get_balance_section("curves")
	var cooldown: Dictionary = curves.get("cooldown", {})
	_assert_positive(cooldown, "separate_cap", "balance.curves.cooldown")
	_assert_positive(cooldown, "separate_half", "balance.curves.cooldown")
	assert_lt(float(cooldown.get("separate_cap", 1.0)), 1.0, "冷卻縮減上限小於 100%")
	_assert_positive(cooldown, "base", "balance.curves.cooldown")
	_assert_positive(curves.get("def", {}), "constant", "balance.curves.def")
	var weapons: Dictionary = GameData.get_balance_section("weapon_classes")
	assert_gt(weapons.size(), 0, "至少一種武器類別")
	for weapon_id: String in weapons:
		var weapon: Variant = weapons[weapon_id]
		assert_true(weapon is Dictionary, "武器類別 %s 是物件" % weapon_id)
		if weapon is Dictionary:
			_assert_positive(weapon, "attack_interval", "weapon_classes.%s" % weapon_id)


func test_balance_statuses() -> void:
	var statuses: Dictionary = GameData.get_balance_section("statuses")
	for key: String in ["dot_tick_interval", "knockback_duration", "max_knock_step_ratio"]:
		_assert_positive(statuses, key, "balance.statuses")
	# 擊退每一步的位移加上最快的怪一幀（0.1 秒）走的距離，要小於一格（障礙物索引與流場的前提）。
	# 免疫擊退的怪（金袋侏儒）不會被擊退，不算。
	var fastest: float = 0.0
	for monster: Dictionary in GameData.monsters:
		if not bool(monster.get("knockback_immune", false)):
			fastest = maxf(fastest, float(monster.get("move_speed", 0.0)))
	assert_lt(
		float(statuses.get("max_knock_step_ratio", 1.0)) + fastest * 0.1,
		1.0,
		"擊退每步上限 + 最快的怪一幀的移動 < 一格"
	)


func test_balance_chest_and_loot() -> void:
	_check_loot_sections()
	_check_brazier_reward_ore()
	var chest: Dictionary = GameData.get_balance_section("chest_price")
	for key: String in ["base", "linear", "quadratic"]:
		assert_true(chest.has(key), "balance.chest_price 有欄位 %s" % key)
		assert_gte(float(chest.get(key, -1.0)), 0.0, "chest_price.%s 不為負" % key)
	var loot: Dictionary = GameData.get_balance_section("loot")
	for key: String in ["gear_chance", "card_chance"]:
		var table: Dictionary = loot.get(key, {})
		for rank: String in ["normal", "elite", "miniboss", "boss"]:
			var chance: float = float(table.get(rank, -1.0))
			assert_between(chance, 0.0, 1.0, "balance.loot.%s.%s 在 0～1" % [key, rank])


## 火盆菁英的獎勵礦石是 refine.json 裡的礦（M-47.2）。
func _check_brazier_reward_ore() -> void:
	var brazier: Dictionary = GameData.get_balance_section("events").get("brazier", {})
	var ore: String = str(brazier.get("reward_ore", ""))
	assert_false(ore.is_empty(), "events.brazier.reward_ore 有寫")
	var ids: PackedStringArray = []
	for entry: Variant in GameData.ores.get("ores", []):
		ids.append(str((entry as Dictionary).get("id", "")))
	assert_has(ids, ore, "reward_ore 是 refine.json 的礦")


func test_classes() -> void:
	var ids: Array[String] = []
	for entry: Dictionary in GameData.classes:
		var class_id: String = str(entry.get("id", ""))
		assert_false(ids.has(class_id), "職業 ID 不重複：%s" % class_id)
		ids.append(class_id)
		for key: String in ["base_hp", "hp_per_base_level"]:
			_assert_positive(entry, key, class_id)
		assert_gte(float(entry.get("base_armor", -1.0)), 0.0, "%s 的基礎護甲不為負" % class_id)
		assert_has(["melee", "ranged"], str(entry.get("attack_type", "")), "%s 的攻擊類型合法" % class_id)
		assert_true(entry.get("cast_bars") is bool, "%s 的 cast_bars 是 true／false" % class_id)
		assert_true(
			GameData.get_balance_section("weapon_classes").has(
				str(entry.get("default_weapon", ""))
			),
			"%s 的預設武器類別存在於 balance.weapon_classes" % class_id
		)
		for key: String in ["greybox_body_color", "greybox_weapon_color"]:
			assert_true(
				str(entry.get(key, "")).is_valid_html_color(), "%s.%s 是合法色碼" % [class_id, key]
			)
		var size: Variant = entry.get("greybox_weapon_size")
		assert_true(size is Array and (size as Array).size() == 3, "%s 的武器尺寸有三個值" % class_id)
		assert_eq(GameData.get_class_data(class_id), entry, "可依 ID 查到 %s" % class_id)
		_check_default_character(class_id, entry)
		var basic_id: String = str(entry.get("basic_attack", ""))
		assert_true(GameData.skills.has(basic_id), "%s 的普攻技能存在：%s" % [class_id, basic_id])
		_check_basic_attack(class_id, GameData.skills.get(basic_id, {}))
		# 沒有天賦資料時的暫用被動：有這個欄位，列出的被動都存在而且是這個職業普攻的。
		var passives: Variant = entry.get("pre_talent_passives")
		assert_true(passives is Dictionary, "%s 有 pre_talent_passives" % class_id)
		if passives is Dictionary:
			for passive_id: Variant in passives as Dictionary:
				var passive: Dictionary = GameData.passives.get(str(passive_id), {})
				assert_eq(
					str(passive.get("skill", "")), basic_id, "%s 的暫用被動 %s" % [class_id, passive_id]
				)
	ids.sort()
	var expected: Array[String] = CLASS_IDS.duplicate()
	expected.sort()
	assert_eq(ids, expected, "v1.0 的兩個職業都有資料")


## 職業資料的暫用角色（沒有登入角色時用）必須是「剛創角的合法角色」：素質用 48 點按消耗公式買得起，
## 暫用武器在 Tier 1 的 25～45 之內（03-formulas.md 第 1、16 節）。
func _check_default_character(class_id: String, entry: Dictionary) -> void:
	var attributes: Dictionary = CharacterStats.default_attributes(entry)
	var config: Dictionary = GameData.get_balance_section("attributes")
	var initial: int = int(config.get("initial_value", 1))
	for stat_id: StringName in StatIds.ATTRIBUTES:
		var key: String = String(stat_id)
		assert_true(attributes.has(key), "%s 的預設素質有 %s" % [class_id, key])
		var value: int = int(attributes.get(key, 0))
		assert_gte(value, initial, "%s.%s 不低於初始值" % [class_id, key])
	var allocation: AttributeAllocation = AttributeAllocation.for_creation(config)
	assert_true(
		allocation.apply_target(attributes),
		"%s 的預設素質用創角點數買得起（花 %d 點）" % [class_id, allocation.spent()]
	)
	# 初始裝備（starter_gear 的第一件是武器，數值在 Tier 1 的 25～45 之內）。
	assert_false(entry.has("starter_weapon"), "%s 沒有暫用武器了" % class_id)
	var starter: Variant = entry.get("starter_gear", [])
	assert_true(starter is Array and not (starter as Array).is_empty(), "%s 有初始裝備" % class_id)
	if starter is Array and not (starter as Array).is_empty():
		var weapon: Dictionary = (starter as Array)[0]
		var catalog: GearCatalog = GearCatalog.from_game_data()
		assert_eq(
			catalog.slot_of(str(weapon.get("base", ""))), "weapon", "%s 的第一件初始裝備是武器" % class_id
		)
		assert_between(
			float(weapon.get("value", 0.0)), 25.0, 45.0, "%s 的初始武器在 Tier 1 的 25～45 之內" % class_id
		)


func _check_basic_attack(class_id: String, attack: Dictionary) -> void:
	var label: String = "%s 的普攻" % class_id
	var attack_id: String = str(attack.get("id", ""))
	assert_true(
		attack_id.begins_with(CLASS_SKILL_PREFIX.get(class_id, "?")),
		"%s 的 ID 前綴：%s" % [label, attack_id]
	)
	assert_eq(str(attack.get("behavior", "")), "basic_attack", "%s 的行為是 basic_attack" % label)
	for key: String in ["fixed_interval", "base_multiplier", "range"]:
		_assert_positive(attack, key, label)
	assert_true(attack.get("use_weapon_interval") is bool, "%s 的 use_weapon_interval 是布林值" % label)
	assert_has(
		[CharacterStats.SCALING_ATK, CharacterStats.SCALING_MATK, CharacterStats.SCALING_HYBRID],
		str(attack.get("scaling", "")),
		"%s 的攻擊力來源合法" % label
	)
	var kind: String = str(attack.get("kind", ""))
	assert_has(
		[BasicAttack.KIND_MELEE_SINGLE, BasicAttack.KIND_PROJECTILE], kind, "%s 的種類合法" % label
	)
	var params: Dictionary = attack.get("params", {})
	if kind == BasicAttack.KIND_PROJECTILE:
		for key: String in ["projectile_speed", "projectile_radius", "projectile_count"]:
			_assert_positive(params, key, label)
		# 魔力彈的散射與追蹤。
		if bool(params.get("homing", false)):
			for key: String in ["spread_deg", "max_spread_deg", "turn_rate_deg"]:
				_assert_positive(params, key, label)
			assert_gte(
				float(params.get("homing_gain", 0.0)), 1.25, "%s 的追蹤係數至少 1.25（> 1 才不會繞圈）" % label
			)
			assert_between(
				float(params.get("straight_fraction", -1.0)), 0.0, 0.8, "%s 的直飛比例在 0～0.8" % label
			)
			assert_lte(float(params.get("max_spread_deg", 0.0)), 120.0, "%s 的總張角不超過 120 度" % label)


## 新技能卡的品質加成與詞條的品質傷害（SX-17；有寫 quality_damage 的詞條）：每個品質一個值、不為負、不遞減。
func test_quality_bonus_tables() -> void:
	var tables: Dictionary = {
		"new_skill_quality_bonus":
		GameData.get_balance_section("draft").get("new_skill_quality_bonus", []),
	}
	# quality_damage 是可選的（數量卡在數量上限加回後拿掉了）；有寫的詞條才檢查。
	for affix_id: Variant in GameData.affixes:
		var spec: Dictionary = GameData.affixes[affix_id]
		if spec.has("quality_damage"):
			tables["%s.quality_damage" % affix_id] = spec["quality_damage"]
	for key: String in tables:
		var values: Array = tables[key]
		assert_eq(values.size(), 5, "%s 有五個品質的值" % key)
		for k: int in values.size():
			assert_gte(float(values[k]), 0.0, "%s 第 %d 個不為負" % [key, k])
			if k > 0:
				assert_gte(float(values[k]), float(values[k - 1]), "%s 不遞減" % key)
	for affix_id: String in GameData.affixes:
		assert_gte(
			int((GameData.affixes[affix_id] as Dictionary).get("max_stacks", -1)),
			0,
			"%s 的 max_stacks（0 = 不設上限）" % affix_id
		)


## 技能資料（data/skills/*.json）：必要欄位、ID 與檔名一致、前綴對應職業、行為基底存在、
## 詞條池只能用標籤允許的詞條（S1.5-04，對照 data/draft/level_up.json 的 tags）。
## god 只檢查前綴。
func test_skills() -> void:
	var tag_table: Dictionary = GameData.skill_tags.get("tags", {})
	var behaviors: Array = GameData.skill_tags.get("behaviors", [])
	assert_gt(tag_table.size(), 0, "draft/level_up.json 有標籤表")
	for tag: String in tag_table:
		for affix: String in tag_table[tag]:
			assert_true(GameData.affixes.has(affix), "標籤 %s 允許的詞條 %s 有定義" % [tag, affix])
	var files: PackedStringArray = GameData.list_json_files(GameData.SKILLS_DIR)
	assert_gt(files.size(), 0, "至少一個技能")
	for path: String in files:
		var skill: Dictionary = GameData.load_json_dictionary(path)
		var skill_id: String = str(skill.get("id", ""))
		assert_eq(skill_id, path.get_file().get_basename(), "技能 ID 與檔名一致：%s" % path)
		var class_id: String = str(skill.get("class", ""))
		assert_eq(path.get_base_dir().get_file(), class_id, "技能檔放在職業的目錄：%s" % path)
		assert_true(
			skill_id.begins_with(CLASS_SKILL_PREFIX.get(class_id, "?")),
			"%s 的前綴對應職業 %s" % [skill_id, class_id]
		)
		if str(skill.get("behavior", "")) == "basic_attack":
			# 普攻（揮砍、魔力彈）另有欄位，在 test_classes 檢查。
			continue
		assert_has(behaviors, str(skill.get("behavior", "")), "%s 的行為基底存在" % skill_id)
		assert_not_null(
			SkillCaster.create_behavior(str(skill.get("behavior", ""))), "%s 的行為有實作" % skill_id
		)
		assert_has(
			[
				CharacterStats.SCALING_ATK,
				CharacterStats.SCALING_MATK,
				CharacterStats.SCALING_HYBRID
			],
			str(skill.get("scaling", "")),
			"%s 的攻擊力來源合法" % skill_id
		)
		for key: String in ["base_cooldown", "range"]:
			_assert_positive(skill, key, skill_id)
		assert_gte(float(skill.get("base_multiplier", -1.0)), 0.0, "%s 的倍率不為負" % skill_id)
		assert_gte(float(skill.get("base_cast", -1.0)), 0.0, "%s 的詠唱不為負" % skill_id)
		assert_has(
			SkillInstance.QUALITY_STATS,
			str(skill.get("quality_stat", "")),
			"%s 的品質加成對象（quality_stat）" % skill_id
		)
		assert_has(
			["single", "area"], str(skill.get("cast_threshold", "")), "%s 的詠唱門檻種類" % skill_id
		)
		assert_true(skill.get("is_basic_skill") is bool, "%s 的 is_basic_skill 是布林值" % skill_id)
		var god: String = str(skill.get("god", ""))
		assert_true(god.is_empty() or god.begins_with("god_"), "%s 的神祇 ID 前綴（可以沒有）" % skill_id)
		assert_true(ResourceLoader.exists(str(skill.get("icon", ""))), "%s 的圖示存在" % skill_id)
		assert_true(
			str(skill.get("greybox_color", "")).is_valid_html_color(), "%s 的灰盒顏色" % skill_id
		)
		_check_affix_pool(skill_id, skill, tag_table)
		var weapons: Dictionary = GameData.get_balance_section("weapon_classes")
		for weapon: Variant in skill.get("requires_weapon", []):
			assert_true(weapons.has(str(weapon)), "%s 限定的武器類別存在：%s" % [skill_id, weapon])
		if skill.has("requires_shield"):
			assert_true(skill["requires_shield"] is bool, "%s 的 requires_shield 是布林值" % skill_id)
		for pattern: String in ["SKILL_%s_NAME", "SKILL_%s_DESC"]:
			var key: String = pattern % skill_id.to_upper()
			assert_ne(tr(key), key, "%s 有翻譯：%s" % [skill_id, key])


## 普攻的被動（data/classes/ 的 passives；SX-14、SX-16）：ID 前綴、職業、對應的是該職業的普攻、
## 每一級都有數值而且遞增、效果有實作、有翻譯。
func test_passives() -> void:
	assert_eq(GameData.passives.size(), 2, "兩個普攻被動")
	for passive_id: String in GameData.passives:
		var passive: Dictionary = GameData.passives[passive_id]
		assert_true(passive_id.begins_with("passive_"), "%s 的 ID 前綴" % passive_id)
		var class_id: String = str(passive.get("class", ""))
		assert_has(CLASS_IDS, class_id, "%s 的職業" % passive_id)
		assert_eq(
			str(passive.get("skill", "")),
			str(GameData.get_class_data(class_id).get("basic_attack", "")),
			"%s 掛在該職業的普攻上" % passive_id
		)
		var branch_ids: Array = GameData.talents.get("branches", []).map(
			func(branch: Dictionary) -> String: return str(branch["id"])
		)
		assert_has(branch_ids, str(passive.get("branch", "")), "%s 的天賦分支存在" % passive_id)
		var effect: String = str(passive.get("effect", ""))
		assert_has(
			[BasicAttack.PASSIVE_CLEAVE, BasicAttack.PASSIVE_PIERCE],
			effect,
			"%s 的效果有實作" % passive_id
		)
		var values: Array = passive.get("values", [])
		assert_eq(int(passive.get("max_level", 0)), 3, "%s 最多 3 級" % passive_id)
		assert_eq(values.size(), int(passive.get("max_level", 0)), "%s 每一級都有數值" % passive_id)
		var previous: float = 0.0
		for value: Variant in values:
			assert_gt(float(value), previous, "%s 的數值逐級增加" % passive_id)
			previous = float(value)
		if effect == BasicAttack.PASSIVE_CLEAVE:
			assert_between(float(passive.get("arc_deg", 0.0)), 1.0, 360.0, "%s 的張角" % passive_id)
		if effect == BasicAttack.PASSIVE_PIERCE:
			var cap: float = StatCaps.from_balance(GameData.balance).limit(StatCaps.PIERCE_CHANCE)
			assert_lte(previous, cap, "%s 不超過貫穿上限" % passive_id)
		for pattern: String in ["%s_NAME", "%s_DESC"]:
			var key: String = pattern % passive_id.to_upper()
			assert_ne(tr(key), key, "%s 有翻譯：%s" % [passive_id, key])


func _check_affix_pool(skill_id: String, skill: Dictionary, tag_table: Dictionary) -> void:
	var allowed: Array = []
	var tags: Array = skill.get("tags", [])
	assert_gt(tags.size(), 0, "%s 至少一個標籤" % skill_id)
	for tag: Variant in tags:
		assert_true(tag_table.has(str(tag)), "%s 的標籤 %s 存在" % [skill_id, tag])
		allowed.append_array(tag_table.get(str(tag), []))
	for affix: Variant in skill.get("affix_pool", []):
		assert_has(allowed, affix, "%s 的詞條 %s 是標籤允許的（S1.5-04）" % [skill_id, affix])


func test_monsters() -> void:
	assert_gt(GameData.monsters.size(), 0, "至少有一種怪")
	var seen: Dictionary[String, bool] = {}
	var total_weight: float = 0.0
	for monster: Dictionary in GameData.monsters:
		var monster_id: String = str(monster.get("id", ""))
		var rank: String = str(monster.get("rank", "normal"))
		if monster_id.begins_with(GameData.EVENT_MONSTER_PREFIX):
			_check_event_monster(monster)
			continue
		assert_true(MONSTER_ID_PREFIX.has(rank), "%s 的階級是 normal／miniboss／boss" % monster_id)
		assert_true(
			monster_id.begins_with(MONSTER_ID_PREFIX.get(rank, "?")),
			"怪物 ID 的前綴符合階級：%s" % monster_id
		)
		_check_abilities(monster)
		if rank != "normal":
			_assert_positive(monster, "attack_cooldown", monster_id)
		assert_false(seen.has(monster_id), "怪物 ID 不重複：%s" % monster_id)
		seen[monster_id] = true
		for key: String in ["max_hp", "move_speed", "radius", "height", "contact_damage", "xp"]:
			_assert_positive(monster, key, monster_id)
		# 可選欄位（D-12）：有寫就要是正數。
		for key: String in ["attack_range", "attack_interval"]:
			if monster.has(key):
				_assert_positive(monster, key, monster_id)
		assert_true(monster.has("spawn_weight"), "%s 有欄位 spawn_weight" % monster_id)
		assert_gte(float(monster.get("spawn_weight", -1.0)), 0.0, "%s 的生成權重不為負" % monster_id)
		total_weight += float(monster.get("spawn_weight", 0.0))
		assert_between(
			float(monster.get("cc_resistance", -1.0)), 0.0, 1.0, "%s 的控制抗性在 0～1" % monster_id
		)
		assert_true(
			monster.get("knockback_immune") is bool, "%s 的 knockback_immune 是布林值" % monster_id
		)
		var color: String = str(monster.get("greybox_color", ""))
		assert_true(color.is_valid_html_color(), "%s 的灰盒顏色是合法色碼：%s" % [monster_id, color])
		assert_eq(GameData.get_monster(monster_id), monster, "可依 ID 查到 %s" % monster_id)
	assert_gt(total_weight, 0.0, "至少有一種怪會被生成")


## 移動方式、技能、特性（展開過的，見 MonsterAbilities）：都在技能庫裡、數字參數是正數。
## 名稱與參數名寫錯、召喚目標不存在、頭目沒有招式：載入時就是錯誤（test_data_loader 讀真實資料）。
func _check_abilities(monster: Dictionary) -> void:
	var monster_id: String = str(monster.get("id", ""))
	var library: MonsterAbilities = MonsterAbilities.new(GameData.monster_abilities)
	var entries: Array = [monster.get("move", {})]
	entries.append_array(monster.get("skills", []))
	entries.append_array(monster.get("traits", []))
	for entry: Variant in entries:
		var data: Dictionary = entry if entry is Dictionary else {}
		var ability_id: String = str(data.get("id", ""))
		assert_false(library.find(ability_id).is_empty(), "%s 的 %s 在技能庫" % [monster_id, ability_id])
		for key: Variant in data:
			if data[key] is float and not ZERO_OK_PARAMS.has(str(key)):
				_assert_positive(data, str(key), "%s.%s" % [monster_id, ability_id])


## 事件怪（evt_，金袋侏儒）：階級是菁英（索敵比照菁英、不會被搬走），不生成、不攻擊、不給經驗，
## 由計次特性決定打幾下。
func _check_event_monster(monster: Dictionary) -> void:
	var monster_id: String = str(monster.get("id", ""))
	assert_eq(str(monster.get("rank", "")), "elite", "%s 的階級是 elite" % monster_id)
	for key: String in ["max_hp", "move_speed", "radius", "height"]:
		_assert_positive(monster, key, monster_id)
	for key: String in ["spawn_weight", "contact_damage", "xp"]:
		assert_eq(float(monster.get(key, -1.0)), 0.0, "%s.%s 是 0" % [monster_id, key])
	assert_gt(int(monster.get(MonsterAbilities.KEY_HIT_COUNT, 0)), 0, "%s 有計次" % monster_id)
	_check_abilities(monster)


## 頭目：每一張招式表（登場時與每一段）都有一招從距離 0 起、範圍蓋到貼身（身體半徑 + close_reach），
## 玩家貼著時不會一招都放不出來；招式的命中狀態在 hit_statuses 平衡區段裡；異常狀態都有顯示名稱。
func test_boss_skill_tables_cover_close_range() -> void:
	var reach: float = float(GameData.balance.get("boss_ai", {}).get("close_reach", 0.0))
	assert_gt(reach, 0.0, "boss_ai.close_reach 是正數")
	var statuses: Dictionary = GameData.balance.get("hit_statuses", {})
	assert_false(statuses.is_empty(), "有 hit_statuses 平衡區段")
	for monster: Dictionary in GameData.monsters:
		var monster_id: String = str(monster.get("id", ""))
		if str(monster.get("rank", "normal")) == "normal":
			continue
		if monster_id.begins_with(GameData.EVENT_MONSTER_PREFIX):
			continue
		var tables: Array = [monster.get("skills", [])]
		for phase: Variant in monster.get("phases", []):
			tables.append((phase as Dictionary).get("skills", []))
		for table: Variant in tables:
			var covered: bool = false
			for skill: Variant in table:
				var entry: Dictionary = skill
				var close_enough: bool = (
					not entry.has(MonsterAbilities.RANGE)
					or float(entry[MonsterAbilities.RANGE]) >= float(monster["radius"]) + reach
				)
				if float(entry.get(MonsterAbilities.MIN_RANGE, 0.0)) <= 0.0 and close_enough:
					covered = true
				var status: String = str(entry.get("status", ""))
				if not status.is_empty():
					assert_true(statuses.has(status), "%s 的狀態 %s 有定義" % [monster_id, status])
			assert_true(covered, "%s 的每張招式表都有貼身能放的招" % monster_id)
	for status_id: String in statuses:
		var data: Dictionary = statuses[status_id]
		assert_true(str(data.get("color", "")).is_valid_html_color(), "%s 的顏色" % status_id)
		var effect: Dictionary = data.get("effect", {})
		var key: String = str(effect.get("kind", effect.get("id", ""))).to_upper()
		assert_ne(tr("PLAYER_STATUS_%s" % key), "PLAYER_STATUS_%s" % key, "%s 的狀態有名稱" % status_id)
	for element: String in GameData.balance.get("elements", {}):
		var color: String = str(GameData.balance["elements"][element].get("color", ""))
		assert_true(color.is_valid_html_color(), "屬性 %s 的顏色" % element)
		assert_ne(tr("ELEMENT_" + element.to_upper()), "ELEMENT_" + element.to_upper(), "屬性名稱")
	for race: Variant in GameData.balance.get("races", []):
		var race_key: String = "RACE_" + str(race).to_upper()
		assert_ne(tr(race_key), race_key, "種族名稱")


func test_monster_ability_library() -> void:
	var library: MonsterAbilities = MonsterAbilities.new(GameData.monster_abilities)
	assert_eq(library.problems, PackedStringArray(), "技能庫沒有問題")
	for skill_id: String in MonsterAbilities.CAST_SKILLS:
		assert_eq(str(library.find(skill_id).get("kind", "")), "skill", "%s 是技能" % skill_id)
	for move_id: String in EnemyAbilities.MOVE_IDS:
		assert_eq(str(library.find(move_id).get("kind", "")), "move", "%s 是移動方式" % move_id)
	var entries: Array[Dictionary] = []
	for ability: Dictionary in GameData.monster_abilities:
		var params: Dictionary = (ability.get("params", {}) as Dictionary).duplicate()
		params["id"] = str(ability.get("id", ""))
		entries.append(params)
	for monster: Dictionary in GameData.monsters:
		for key: String in ["skills", "traits"]:
			for entry: Variant in monster.get(key, []):
				entries.append(entry)
		for phase: Variant in monster.get("phases", []):
			for entry: Variant in (phase as Dictionary).get("skills", []):
				entries.append(entry)
	for entry: Dictionary in entries:
		_check_mechanic_ranges(entry)


## 怪物輕量機制（SX-41）的參數範圍：火痕要嘛不留、要嘛有傷害；加開礦車撞人的比例 0～1、上限不少於一次
## 加開的台數、最近的距離大於車身；兩個被動特性是提速（倍率 ≥ 1）。
func _check_mechanic_ranges(entry: Dictionary) -> void:
	var skill_id: String = str(entry.get("id", ""))
	match skill_id:
		"slam", "line_charge":
			if float(entry.get("pool_duration", 0.0)) > 0.0:
				assert_gt(float(entry.get("pool_damage", 0.0)), 0.0, "%s 留池就要有傷害" % skill_id)
		"carts":
			var ratio: float = float(entry.get("hit_ratio", 0.0))
			assert_true(ratio > 0.0 and ratio <= 1.0, "carts.hit_ratio 在 (0, 1]：%s" % ratio)
			assert_gte(
				float(entry.get("max_extra", 0.0)),
				float(entry.get("count", 0.0)),
				"carts.max_extra 不少於 count"
			)
			assert_gt(
				float(entry.get("min_distance", 0.0)),
				float(entry.get("radius", 0.0)),
				"carts.min_distance 大於車身"
			)
		"fog":
			assert_gte(float(entry.get("count", 0.0)), 1.0, "fog.count 至少 1")
		"puddle_haste", "fog_veil":
			assert_gte(float(entry.get("speed_multiplier", 0.0)), 1.0, "%s 是提速" % skill_id)


func test_maps_have_ids_matching_file_names() -> void:
	var files: PackedStringArray = GameData.list_json_files(GameData.MAPS_DIR)
	assert_gt(files.size(), 0, "至少有一張地圖")
	var seen: Dictionary[String, bool] = {}
	for path: String in files:
		var data: Dictionary = GameData.load_json_dictionary(path)
		var map_id: String = str(data.get("id", ""))
		assert_eq(map_id, path.get_file().get_basename(), "地圖 ID 與檔名一致：%s" % path)
		assert_true(map_id.begins_with(MAP_ID_PREFIX), "地圖 ID 以 map_ 開頭：%s" % map_id)
		assert_false(seen.has(map_id), "地圖 ID 不重複：%s" % map_id)
		seen[map_id] = true


func test_map_layouts() -> void:
	for map_id: String in GameData.maps:
		_check_layout(map_id, GameData.get_map(map_id).get("layout", {}))
		_check_rules_and_hazards(map_id, GameData.get_map(map_id))


## 地圖的 rules（規則 2 的門檻）與 hazards（地圖危險；認得的種類才可以寫，數值要合理）。
func _check_rules_and_hazards(map_id: String, data: Dictionary) -> void:
	var rules: Dictionary = data.get("rules", {})
	for key: String in rules:
		assert_has(["max_detour_p95", "max_detour"], key, "%s 的 rules.%s 認得" % [map_id, key])
		assert_gt(float(rules[key]), 1.0, "%s 的 rules.%s > 1" % [map_id, key])
	var hazards: Dictionary = data.get("hazards", {})
	for kind: String in hazards:
		assert_has(HAZARD_KEYS, kind, "%s 的 hazards.%s 認得" % [map_id, kind])
		var config: Dictionary = hazards[kind]
		for key: String in HAZARD_KEYS.get(kind, []):
			assert_true(config.has(key), "%s 的 hazards.%s 有 %s" % [map_id, kind, key])
		for key: String in ["hit_ratio", "mob_hit_ratio", "move_multiplier"]:
			if not config.has(key):
				continue
			assert_between(
				float(config.get(key, -1.0)), 0.0, 1.0, "%s 的 %s.%s 在 0～1" % [map_id, kind, key]
			)
	if hazards.has(MapHazards.KEY_GHOST_CARTS):
		var tiles: TileLayout = ArenaMap.from_layout(data.get("layout", {})).tiles
		var network: RailNetwork = RailNetwork.from_tiles(tiles)
		assert_gt(network.size(), 0, "%s 有礦車就要有軌道" % map_id)
		assert_true(network.is_single_network(), "%s 的軌道是一張相連的網" % map_id)
		var carts: Dictionary = hazards[MapHazards.KEY_GHOST_CARTS]
		assert_gt(int(carts.get("count", 0)), 0, "%s 的礦車數量 > 0" % map_id)
		assert_gt(float(carts.get("speed", 0.0)), 0.0, "%s 的礦車速度 > 0" % map_id)
		assert_true(str(carts.get("color", "")).is_valid_html_color(), "%s 的礦車顏色" % map_id)
	if hazards.has(MapHazards.KEY_ROCKFALL):
		var rock: Dictionary = hazards[MapHazards.KEY_ROCKFALL]
		for key: String in ["interval", "count"]:
			var span: Variant = rock.get(key)
			assert_true(
				_is_pair(span) and float(span[0]) > 0.0 and float(span[1]) >= float(span[0]),
				"%s 的 rockfall.%s 是 [最小, 最大]" % [map_id, key]
			)
		for key: String in ["radius", "windup"]:
			_assert_positive(rock, key, "%s 的 rockfall" % map_id)
	if hazards.has(MapHazards.KEY_FOG_PATCHES):
		_check_fog(map_id, hazards[MapHazards.KEY_FOG_PATCHES])
	if hazards.has(MapHazards.KEY_PUDDLES):
		_check_puddles(map_id, data, hazards[MapHazards.KEY_PUDDLES])


## 局部濃霧：區間都是 [最小, 最大]（正數）；間隔的最小值比持續時間的最大值長（同時最多一批）。
func _check_fog(map_id: String, fog: Dictionary) -> void:
	for key: String in ["interval", "count", "radius", "distance", "duration"]:
		var span: Variant = fog.get(key)
		assert_true(
			_is_pair(span) and float(span[0]) > 0.0 and float(span[1]) >= float(span[0]),
			"%s 的 fog_patches.%s 是 [最小, 最大]" % [map_id, key]
		)
	for key: String in ["first_time", "fade", "reveal_radius", "opacity"]:
		_assert_positive(fog, key, "%s 的 fog_patches" % map_id)
	assert_between(float(fog.get("opacity", 0.0)), 0.0, 1.0, "%s 的霧不透明度在 0～1" % map_id)
	if _is_pair(fog.get("interval")) and _is_pair(fog.get("duration")):
		assert_gt(float(fog["interval"][0]), float(fog["duration"][1]), "%s 的霧區間隔比持續時間長" % map_id)
	assert_true(str(fog.get("color", "")).is_valid_html_color(), "%s 的霧色" % map_id)


## 水坑：8～12 個、半徑 2～4、在地圖內、離出生點 10 公尺以上、不壓在障礙物上。
func _check_puddles(map_id: String, data: Dictionary, puddles: Dictionary) -> void:
	assert_true(str(puddles.get("color", "")).is_valid_html_color(), "%s 的水坑顏色" % map_id)
	var circles: Array = puddles.get("circles", [])
	assert_between(circles.size(), 8, 12, "%s 有 8～12 個水坑" % map_id)
	var map: ArenaMap = ArenaMap.from_layout(data.get("layout", {}))
	for index: int in circles.size():
		var label: String = "%s 的水坑 #%d" % [map_id, index]
		var circle: Variant = circles[index]
		if not _check_circle(circle, label):
			continue
		var center: Vector2 = Vector2(float(circle[0]), float(circle[1]))
		var radius: float = float(circle[2])
		assert_between(radius, 2.0, 4.0, "%s 半徑 2～4" % label)
		assert_true(map.bounds.grow(-radius).has_point(center), "%s 在地圖內" % label)
		assert_gte(center.distance_to(map.spawn) - radius, 10.0, "%s 離出生點 10 公尺以上" % label)
		assert_false(map.overlaps_circle(center, radius), "%s 沒有壓在障礙物上" % label)


func _check_circle(circle: Variant, label: String) -> bool:
	var ok: bool = circle is Array and (circle as Array).size() == 3
	if ok:
		for value: Variant in circle:
			ok = ok and (value is float or value is int)
	assert_true(ok, "%s 是 [x, z, 半徑]" % label)
	return ok


func _check_layout(map_id: String, layout: Dictionary) -> void:
	var bounds: Dictionary = layout.get("bounds", {})
	assert_true(_is_pair(bounds.get("min")) and _is_pair(bounds.get("max")), "%s 有邊界" % map_id)
	_assert_positive(layout, "cell_size", map_id)
	assert_true(_is_pair(layout.get("spawn")), "%s 有出生點" % map_id)
	var obstacles: Array = layout.get("obstacles", [])
	for index: int in obstacles.size():
		_check_obstacle("%s 障礙物 #%d" % [map_id, index], obstacles[index])
	var map: ArenaMap = ArenaMap.from_layout(layout)
	assert_true(map.bounds.has_area(), "%s 邊界有面積" % map_id)
	var radius: float = float(GameData.get_balance_section("player").get("radius", 0.0))
	assert_false(map.overlaps_circle(map.spawn, radius), "%s 出生點沒有被擋住" % map_id)


func _check_obstacle(label: String, obstacle: Dictionary) -> void:
	var shape: String = str(obstacle.get("shape", ""))
	assert_has(SHAPES, shape, "%s 的形狀合法" % label)
	assert_true(_is_pair(obstacle.get("center")), "%s 有中心點" % label)
	_assert_positive(obstacle, "height", label)
	if shape == "box":
		var size: Variant = obstacle.get("size")
		assert_true(_is_pair(size), "%s 有尺寸" % label)
		if _is_pair(size):
			assert_gt(float(size[0]), 0.0, "%s 寬度為正" % label)
			assert_gt(float(size[1]), 0.0, "%s 深度為正" % label)
	elif shape == "cylinder":
		_assert_positive(obstacle, "radius", label)


## 寶箱、菁英、道具、碎銀、磁鐵的參數。缺欄位會讀成 0（例如 max_on_field 0 = 永遠不掉寶箱）。
func _check_loot_sections() -> void:
	var positive: Dictionary = {
		"chests": ["radius", "open_radius", "cards", "max_on_field", "overflow_silver"],
		"elites":
		["scale", "hp_multiplier", "damage_multiplier", "xp_multiplier", "first_time", "interval"],
		"run_items": ["slots", "item_weight", "periodic_heal_interval"],
		"gods": ["max_refine", "chest_weight_total", "max_per_chest"],
		"silver":
		[
			"drop_chance",
			"value",
			"capacity",
			"magnet_radius",
			"collect_radius",
			"attract_speed",
			"attract_acceleration",
		],
		"magnet":
		[
			"drop_chance",
			"capacity",
			"magnet_radius",
			"collect_radius",
			"attract_speed",
			"attract_acceleration",
			"banner_duration",
		],
	}
	for section: String in positive:
		var data: Dictionary = GameData.get_balance_section(section)
		for key: String in positive[section]:
			assert_gt(float(data.get(key, 0.0)), 0.0, "balance.%s.%s > 0" % [section, key])
	var chests: Dictionary = GameData.get_balance_section("chests")
	for obsolete: String in ["first_delay", "respawn_delay", "min_distance", "max_distance"]:
		assert_false(chests.has(obsolete), "balance.chests.%s 已作廢（寶箱改由菁英掉落）" % obsolete)
	assert_gt(
		float(chests.get("radius", 0.0)),
		float(GameData.get_balance_section("player").get("radius", 0.0)),
		"寶箱的半徑比玩家大（放得下寶箱的地方玩家一定站得進去）"
	)
	assert_gte(
		float(chests.get("open_radius", 0.0)), float(chests.get("radius", 0.0)), "開啟半徑不小於寶箱半徑"
	)
	var elites: Dictionary = GameData.get_balance_section("elites")
	assert_true(elites.has("interval_jitter"), "balance.elites 有欄位 interval_jitter")
	assert_between(
		float(elites.get("interval_jitter", -1.0)),
		0.0,
		float(elites.get("interval", 0.0)) - 1.0,
		"菁英間隔的浮動不為負、小於間隔"
	)
	assert_gte(float(elites.get("scale", 0.0)), 1.0, "菁英不比原本的怪小")
	assert_lte(
		float(GameData.get_balance_section("silver").get("drop_chance", 0.0)), 1.0, "碎銀機率 ≤ 1"
	)
	assert_lte(
		float(GameData.get_balance_section("magnet").get("drop_chance", 0.0)), 1.0, "磁鐵機率 ≤ 1"
	)
	assert_gte(int(GameData.get_balance_section("run_items").get("slots", 0)), 1, "道具欄至少 1 格")
