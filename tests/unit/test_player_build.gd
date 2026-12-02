extends "res://tests/fixtures/baseline_test.gd"
## 玩家構築：數量卡不設上限、新技能卡的品質加成（傷害、持續時間、增益）、數量卡的品質傷害、
## 卡面與 tooltip、吸血類技能不含溢出傷害。品質表與上限用這裡自訂的值（不依賴快照的數值）。
## 「只能一位神祇」在 test_god_pool、test_god_blessings；角色吸血的溢出在 test_damage_pipeline。

const GearFixture: GDScript = preload("res://tests/unit/gear_fixture.gd")

const EPSILON: float = 0.001
const DELTA: float = 1.0 / 60.0
const SAMPLES: int = 2000
const BONUS: Array = [0.0, 0.05, 0.1, 0.15, 0.2]
const COUNT_DAMAGE: Array = [0.0, 0.025, 0.05, 0.075, 0.1]
const CLASS_DATA: Dictionary = {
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
const OPEN_MAP: Dictionary = {
	"bounds": {"min": [-40.0, -40.0], "max": [40.0, 40.0]},
	"cell_size": 1.0,
	"spawn": [0.0, 0.0],
	"obstacles": [],
}

var _battle: Battle


func before_each() -> void:
	super()
	_battle = Battle.new(
		ArenaMap.from_layout(OPEN_MAP),
		CLASS_DATA,
		GameData.map_monsters("map_test_arena"),
		GameData.balance,
		Rng.new(4),
		GameData.skills
	)
	GearFixture.equip(_battle.stats, CLASS_DATA)
	_battle.spawner.enabled = false
	_battle.player_damage_enabled = false
	_battle.affix_table = _affix_table()


## 快照的詞條表，數量卡改成不設上限並加上品質傷害。
func _affix_table() -> Dictionary:
	var table: Dictionary = GameData.affixes.duplicate(true)
	for affix_id: String in SkillInstance.COUNT_AFFIXES:
		var count: Dictionary = table[affix_id]
		count["max_stacks"] = 0
		count["quality_damage"] = COUNT_DAMAGE
	return table


func _skill(skill_id: String, quality_stat: String) -> Dictionary:
	var data: Dictionary = GameData.get_skill(skill_id).duplicate(true)
	data["quality_stat"] = quality_stat
	return data


## 學一個技能（經過新技能卡），品質 quality、加成依 BONUS。
func _learn_card(data: Dictionary, quality: int) -> SkillInstance:
	var table: Dictionary = _battle._skill_table.duplicate()
	table[str(data["id"])] = data
	_battle._skill_table = table
	var card: DraftCard = DraftCard.new_skill(str(data["id"]), 1.0)
	card.quality = quality
	card.value = DraftPool.new_skill_bonus({"new_skill_quality_bonus": BONUS}, quality)
	_battle.apply_card(card)
	return _battle.skills.get_skill(str(data["id"]))


func _count_card(skill_id: String, quality: int) -> DraftCard:
	var affix_id: String = SkillInstance.AFFIX_TARGETS
	if skill_id == "sw_sword_wave":
		affix_id = SkillInstance.AFFIX_PROJECTILES
	var card: DraftCard = DraftCard.affix(skill_id, affix_id, 1.0)
	card.quality = quality
	card.value = 1.0
	return card


# ---- 數量卡 ----


## 數量卡疊了 20 張仍出現（max_stacks 0）；資料寫上限時照樣擋住。
func test_count_cards_have_no_cap() -> void:
	var context: DraftContext = _battle.draft_context()
	# 只看數量卡的上限：關掉新技能優先，不然技能欄未滿時三張都是新技能。
	context.config = context.config.duplicate()
	context.config[DraftPool.NEW_SKILL_PRIORITY] = false
	context.affix_stacks = {"sw_basic": {"targets": 20}}
	var offered: bool = false
	for card: DraftCard in DraftPool.candidates(context):
		if card.skill_id == "sw_basic" and card.affix_id == SkillInstance.AFFIX_TARGETS:
			offered = true
	assert_true(offered, "疊了 20 張仍出現數量卡")
	var rng: Rng = Rng.new(3)
	var drawn: int = 0
	for n: int in SAMPLES:
		for card: DraftCard in DraftPool.draw(context, rng, 3):
			if card.affix_id == SkillInstance.AFFIX_TARGETS:
				drawn += 1
	assert_gt(drawn, 0, "抽樣也抽得到（%d 次）" % drawn)
	(context.affix_table["targets"] as Dictionary)["max_stacks"] = 3
	for card: DraftCard in DraftPool.candidates(context):
		assert_ne(card.affix_id, SkillInstance.AFFIX_TARGETS, "資料寫上限 3 時就擋住")


## 數量卡固定 +1，品質另給技能傷害；普攻只升一級。
func test_count_card_quality_damage() -> void:
	var wave: SkillInstance = _battle.learn_skill(GameData.get_skill("sw_sword_wave"))
	var base: float = wave.multiplier()
	var count: int = wave.count()
	_battle.apply_card(_count_card("sw_sword_wave", 4))
	_battle.apply_card(_count_card("sw_sword_wave", 2))
	assert_eq(wave.count(), count + 2, "兩張各 +1 發")
	assert_almost_eq(wave.multiplier(), base * 1.15, EPSILON, "傳說 +10%、稀有 +5%")
	assert_eq(wave.level, 3, "兩張卡升兩級")
	_battle.apply_card(_count_card("sw_sword_wave", 0))
	assert_almost_eq(wave.multiplier(), base * 1.15, EPSILON, "普通不加傷害")
	var attack: BasicAttack = _battle.attack
	var attack_base: float = attack.multiplier
	_battle.apply_card(_count_card(attack.id, 3))
	assert_almost_eq(attack.multiplier, attack_base * 1.075, EPSILON, "普攻也吃品質傷害")
	assert_eq(attack.level, 2, "普攻只升一級")
	assert_eq(attack.count(), 2, "普攻多打一個目標")


## 魔力彈 11 發：間隔縮小，總張角仍是 90°。
func test_many_magic_missiles_stay_within_spread() -> void:
	var mage: Dictionary = GameData.get_class_data("mage")
	var battle: Battle = Battle.new(
		ArenaMap.from_layout(OPEN_MAP),
		mage,
		GameData.map_monsters("map_test_arena"),
		GameData.balance,
		Rng.new(4),
		GameData.skills
	)
	var attack: BasicAttack = battle.attack
	attack.add_affix(SkillInstance.AFFIX_PROJECTILES, 10.0)
	var amount: int = attack.count()
	assert_eq(amount, 11, "基礎 1 + 10")
	var spread: float = attack.shot_angle(amount - 1, amount) - attack.shot_angle(0, amount)
	assert_almost_eq(rad_to_deg(spread), 90.0, 0.01, "總張角 90°")
	assert_almost_eq(
		rad_to_deg(attack.shot_angle(1, amount) - attack.shot_angle(0, amount)), 9.0, 0.01, "間隔 9°"
	)


# ---- 新技能卡的品質 ----


## 新技能卡也擲品質（含各品質）、數值是品質加成表。
func test_new_skill_cards_roll_quality() -> void:
	var context: DraftContext = _battle.draft_context()
	context.config = context.config.duplicate()
	context.config["new_skill_quality_bonus"] = BONUS
	var rng: Rng = Rng.new(8)
	var seen: Dictionary = {}
	for n: int in SAMPLES:
		var card: DraftCard = DraftCard.new_skill("sw_bash", 1.0)
		DraftPool.finish(context, rng, card)
		assert_between(card.quality, 0, 4, "品質 0～4")
		assert_almost_eq(card.value, float(BONUS[card.quality]), EPSILON, "加成依品質")
		seen[card.quality] = true
	assert_eq(seen.size(), 5, "五種品質都出現（%s）" % [seen])
	assert_eq(DraftPool.new_skill_bonus({}, 3), 0.0, "沒有加成表時是 0")


func test_damage_quality_raises_multiplier() -> void:
	var bash: SkillInstance = _learn_card(_skill("sw_bash", "damage"), 4)
	var base: float = float(bash.data["base_multiplier"])
	assert_eq(bash.quality, 4, "記下品質")
	assert_almost_eq(bash.multiplier(), base * 1.2, EPSILON, "傳說 +20%")
	_battle.apply_card(_damage_card("sw_bash", 0.1))
	assert_almost_eq(bash.multiplier(), base * 1.3, EPSILON, "和傷害詞條相加")


func test_duration_quality_extends_statuses() -> void:
	var data: Dictionary = _skill("mg_frost_nova", "duration")
	var nova: SkillInstance = _learn_card(data, 2)
	var base: float = float(nova.data["base_multiplier"])
	assert_almost_eq(nova.multiplier(), base, EPSILON, "不加傷害")
	var index: int = _battle.enemies.spawn(
		_battle.enemies.type_index_of("mob_test_brute"), Vector2.ONE
	)
	_battle.skills.apply_statuses(_battle, nova, index, 10.0)
	var freeze: float = 0.0
	for entry: Variant in data["on_hit"]:
		if str((entry as Dictionary)["status"]) == "freeze":
			freeze = float((entry as Dictionary)["duration"])
	assert_gt(freeze, 0.0, "冰霜新星會凍結")
	var plain: SkillInstance = SkillInstance.new(data, null)
	var other: int = _battle.enemies.spawn(
		_battle.enemies.type_index_of("mob_test_brute"), Vector2.ONE
	)
	_battle.skills.apply_statuses(_battle, plain, other, 10.0)
	assert_almost_eq(
		_battle.enemies.statuses.freeze_remaining[index] / freeze,
		_battle.enemies.statuses.freeze_remaining[other] / freeze * 1.1,
		EPSILON,
		"比沒有品質的長 10%"
	)


func test_strength_quality_scales_buff_values() -> void:
	var data: Dictionary = _skill("sw_endure", "strength")
	var endure: SkillInstance = _learn_card(data, 3)
	var armor: float = 0.0
	for entry: Variant in data["params"]["modifiers"]:
		if str((entry as Dictionary)["stat"]) == "armor":
			armor = float((entry as Dictionary)["value"])
	var before: float = _battle.stats.block.value_of(&"armor")
	endure.behavior.fire(_battle, endure, EnemyManager.NONE, Vector2.ZERO)
	assert_almost_eq(
		_battle.stats.block.value_of(&"armor") - before, armor * 1.15, EPSILON, "史詩 +15%"
	)
	assert_almost_eq(endure.duration(), float(data["params"]["duration"]), EPSILON, "持續時間不變")


## 資料沒寫 quality_stat 時：有傷害的技能加在倍率上，沒有傷害的加在增益上。
func test_quality_stat_fallback() -> void:
	var bash: Dictionary = GameData.get_skill("sw_bash").duplicate(true)
	bash.erase("quality_stat")
	assert_eq(SkillQuality.stat(SkillInstance.new(bash, null)), "damage", "有傷害")
	var roar: Dictionary = GameData.get_skill("sw_berserk_roar").duplicate(true)
	roar.erase("quality_stat")
	assert_eq(SkillQuality.stat(SkillInstance.new(roar, null)), "strength", "沒有傷害")


func test_card_and_tooltip_texts() -> void:
	var card: DraftCard = DraftCard.new_skill("sw_bash", 1.0)
	card.quality = 2
	card.value = 0.1
	var texts: Dictionary = LevelUpPanel.describe(card, _battle)
	var rare: String = TranslationServer.translate("QUALITY_RARE")
	assert_eq(str(texts["quality"]), rare + "・傷害 +10%", "品質那一行寫加成（%s）" % texts["quality"])
	assert_false(str(texts["body"]).contains("傷害 +10%"), "說明不多一行")
	assert_eq(LevelUpPanel.frame_color(card), LevelUpPanel.QUALITY_COLORS[2], "外框依品質")
	card.quality = 0
	card.value = 0.0
	texts = LevelUpPanel.describe(card, _battle)
	assert_eq(str(texts["quality"]), TranslationServer.translate("QUALITY_COMMON"), "普通只寫品質")
	var bash: SkillInstance = _learn_card(_skill("sw_bash", "damage"), 2)
	_battle.apply_card(_count_card("sw_bash", 4))
	var affixes: String = SkillTooltip.affix_text(bash)
	assert_true(affixes.contains("品質（稀有）傷害 +10%"), "tooltip 列出品質加成（%s）" % affixes)
	assert_true(affixes.contains("數量卡品質 傷害 +10%"), "列出數量卡的品質傷害（%s）" % affixes)
	var count_texts: Dictionary = LevelUpPanel.describe(_count_card("sw_bash", 3), _battle)
	assert_eq(str(count_texts["body"]), "目標 +1\n傷害 +7.5%", "數量卡寫出品質給的傷害")


func _damage_card(skill_id: String, value: float) -> DraftCard:
	var card: DraftCard = DraftCard.affix(skill_id, SkillInstance.AFFIX_DAMAGE, 1.0)
	card.quality = 0
	card.value = value
	return card


# ---- 吸血 ----


## 嗜血連斬：怪物剩 5 HP 時，三下只算實際打掉的 5。
func test_blood_flurry_lifesteal_ignores_overkill() -> void:
	_battle.attack.multiplier = 0.0
	var flurry: SkillInstance = _battle.learn_skill(GameData.get_skill("sw_blood_flurry"))
	var index: int = _battle.enemies.spawn(
		_battle.enemies.type_index_of("mob_test_brute"), Vector2(2.0, 0.0)
	)
	_battle.enemies.statuses.apply_stun(index, _battle.enemies.types[index], 999.0)
	_battle.enemies.hp[index] = 5.0
	_battle.run.hp = 50.0
	for k: int in 2:
		_battle.step(DELTA, ViewFrame.from_rect(Rect2(-24.0, -14.0, 48.0, 28.0)))
	assert_eq(flurry.cast_count, 1, "施放")
	assert_gt(float(_battle.run.damage_by_source.get("sw_blood_flurry", 0.0)), 5.0, "傷害數字是整下")
	assert_almost_eq(_battle.run.hp, 50.0 + 5.0 * flurry.param("lifesteal"), 0.01, "只回 5 × 比例")
