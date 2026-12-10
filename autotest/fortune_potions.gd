extends AutoTestScenario
## fortune_potions：雙效神祇（SX-30）與限時藥水（SX-31）。
## 1. 現行資料的寶箱卡池抽得到雙效神祇；為了截圖把三張固定成尼約德（稀有）、芙拉（傳說）、摩迪：
##    雙效卡寫「雙效神祇」與兩行效果（截圖）。
## 2. 按 1 選尼約德：發現率與碎銀同時增加、神祇列出現「尼約德 ×1」，tooltip 列兩個詞條（截圖）。
## 3. 災主不掉藥水（M-32）；頭目死亡（50%，擲到掉為止）在 4 公尺外掉一瓶藥水（地上的菱形，截圖）；磁鐵吸過來撿到：增益列出現藥水名稱與
##    剩餘秒數、對應數值 +50%（截圖）。過 2 秒再撿同一種：重新計時、數值不疊加。

const ARENA_SCENE: String = "res://game/arena/arena.tscn"
const SEED: int = 20261128
const SETTLE_FRAMES: int = 3
const EPSILON: float = 0.001
const NATURAL_DRAWS: int = 200
const DROP_OFFSET: Vector2 = Vector2(4.0, 0.0)
const POTION_TRIES: int = 20

var _arena: Arena
var _battle: Battle
var _panel: LevelUpPanel


func run() -> void:
	Arena.requested_class_id = "swordsman"
	Arena.level_up_draft = true
	Arena.run_loot = true
	Arena.run_meat = false
	get_tree().change_scene_to_file(ARENA_SCENE)
	await wait_frames(3)
	_arena = get_tree().current_scene as Arena
	if not check(_arena != null, "已載入灰盒地圖"):
		return
	_battle = _arena.battle
	_panel = _arena.hud.level_up
	_arena.rng.seed = SEED
	_battle.reseed_combat()
	_battle.spawner.enabled = false
	_arena.debug_panel.set_invincible(true)
	await _fortune_chest()
	await _fortune_bar()
	await _potions()


func _fortune_card(god_id: String, quality: int) -> DraftCard:
	var card: DraftCard = DraftCard.fortune(god_id, _battle.blessings.has_god(god_id), 1.0)
	card.quality = quality
	for affix: Dictionary in RunBlessings.affixes_of(GameData.gods[god_id]):
		card.values.append(
			Formulas.quality_value(float(affix["min"]), float(affix["max"]), quality)
		)
	return card


func _blessing_card(god_id: String, quality: int) -> DraftCard:
	var card: DraftCard = DraftCard.blessing(god_id, false, 1.0)
	card.quality = quality
	for affix: Dictionary in RunBlessings.affixes_of(GameData.gods[god_id]):
		card.values.append(
			Formulas.quality_value(float(affix["min"]), float(affix["max"]), quality)
		)
	return card


func _fortune_chest() -> void:
	var context: DraftContext = _battle.draft_context()
	check(
		DraftPool.fortune_candidates(context).size() > 0,
		"現行資料的雙效神祇在卡池（神祇卡合計權重 %.1f）" % context.god_chest_total
	)
	var natural: int = 0
	for n: int in NATURAL_DRAWS:
		for card: DraftCard in DraftPool.draw_items(
			context, _battle.loot_rng, 3, context.item_weight
		):
			if card.kind == DraftCard.Kind.GOD_FORTUNE:
				natural += 1
	check(natural > 0, "%d 次寶箱抽到 %d 張雙效神祇卡" % [NATURAL_DRAWS, natural])
	_battle.silver = 500.0
	_battle.chests.place(_battle.motor.position + Vector2(0.6, 0.0))
	await wait_frames(4)
	check(_panel.visible and _battle.draft_mode() == Battle.DRAFT_CHEST, "打開寶箱")
	var cards: Array[DraftCard] = [
		_fortune_card("god_njord", 2),
		_fortune_card("god_fulla", 4),
		_blessing_card("god_modi", 1),
	]
	_battle.chest_cards = cards
	_panel.visible = false
	_panel.sync()
	await wait_frames(2)
	check_equal(_panel.cards.size(), 3, "三張卡")
	var njord: Dictionary = _panel.card_texts[0]
	check_equal(str(njord["kind"]), tr("UI_CARD_KIND_GOD"), "類型「神祇」")
	check_equal(str(njord["subtitle"]), tr("UI_GOD_FORTUNE"), "副標「雙效神祇」")
	check_equal(str(njord["body"]), "發現率 +15%\n碎銀獲取 +20%", "兩行效果（稀有）")
	var fulla: Dictionary = _panel.card_texts[1]
	check_equal(str(fulla["body"]), "發現率 +20%\n獲得經驗 +20%", "芙拉傳說：兩項都是上限")
	check_equal(str(fulla["quality"]), tr("QUALITY_LEGENDARY"), "傳說")
	await screenshot("01_chest_fortune")
	await wait_frames(SETTLE_FRAMES)


func _fortune_bar() -> void:
	var discovery: float = _battle.stats.bonus(StatIds.DISCOVERY)
	var silver_gain: float = _battle.stats.bonus(StatIds.SILVER_GAIN)
	await tap_action(&"pick_card_1")
	await wait_frames(3)
	check(not _panel.visible, "按 1 選尼約德，介面關閉")
	check(absf(_battle.stats.bonus(StatIds.DISCOVERY) - discovery - 0.15) < EPSILON, "發現率 +15%")
	check(absf(_battle.stats.bonus(StatIds.SILVER_GAIN) - silver_gain - 0.2) < EPSILON, "碎銀 +20%")
	check_equal(GodSlot.held(_battle), "god_njord", "佔住神祇的位置")
	var bar: BlessingBarHud = _arena.hud.blessing_bar
	await wait_frames(2)
	check(bar.visible and bar.slots.size() == 1, "神祇列一格")
	check_equal(
		BlessingBarHud.tooltip_lines(_battle.blessings, "god_njord").size(), 3, "tooltip：全名 + 兩個詞條"
	)
	await move_mouse(bar.slots[0].get_global_rect().get_center())
	await wait_frames(3)
	check(bar.tooltip.visible, "滑鼠停在圖示上顯示 tooltip")
	await screenshot("02_fortune_bar")
	await move_mouse(Vector2(960.0, 900.0))
	await wait_frames(SETTLE_FRAMES)


func _potions() -> void:
	check_equal(_battle.potions.table.size(), 3, "三種藥水")
	var at: Vector2 = _battle.motor.position + DROP_OFFSET
	check(_battle.potions.on_kill(at, EnemyManager.RANK_BOSS, false).is_empty(), "災主不掉（M-32）")
	# 頭目 50%：同一個種子下擲到掉為止（最多 POTION_TRIES 次）。
	var dropped: String = ""
	for i: int in POTION_TRIES:
		dropped = _battle.potions.on_kill(at, EnemyManager.RANK_MINIBOSS, false)
		if not dropped.is_empty():
			break
	check(not dropped.is_empty(), "頭目掉一瓶（%s）" % dropped)
	await wait_frames(SETTLE_FRAMES)
	await screenshot("03_potion_ground")
	var data: Dictionary = _battle.potions.data_of(dropped)
	var stat: StringName = StringName(str(data.get("stat", "")))
	var before: float = _battle.stats.bonus(stat)
	_battle.potions.attract_all()
	await wait_seconds(1.5)
	check(_battle.potions.is_active(dropped), "磁鐵吸過來，撿到生效")
	check(absf(_battle.stats.bonus(stat) - before - 0.5) < EPSILON, "%s +50%%" % stat)
	var buffs: BuffBarHud = _arena.hud.player_frame.buff_bar
	var names: PackedStringArray = []
	for entry: Dictionary in buffs.shown:
		names.append(str(entry[BuffBarHud.KEY_NAME]))
	var potion_name: String = tr("POTION_%s_NAME" % dropped.to_upper())
	check(names.has(potion_name), "增益列有 %s（%s）" % [potion_name, "、".join(names)])
	await screenshot("04_buff_bar_potion")
	await wait_seconds(2.0)
	var left: float = _battle.potions.remaining.get(dropped, 0.0)
	_battle.potions.apply(data, _battle.stats.block, _battle.stats.scales)
	check(
		_battle.potions.remaining[dropped] > left + 1.0,
		"再撿重新計時（%.1f → %.1f）" % [left, _battle.potions.remaining[dropped]]
	)
	check(absf(_battle.stats.bonus(stat) - before - 0.5) < EPSILON, "不疊加")
