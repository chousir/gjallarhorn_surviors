extends "res://tests/fixtures/baseline_test.gd"
## 抽選特權（S1.6-08、SX-07）：次數與等級、重抽全部、重抽卡片、放逐（抽樣一萬次不再出現）、
## 專注（權重 × 3 的出現頻率）、變換神祇的完整流程。用正式的職業、技能、道具、神祇資料。

const SAMPLES: int = 10000
const OPEN_MAP: Dictionary = {
	"bounds": {"min": [-40.0, -40.0], "max": [40.0, 40.0]},
	"cell_size": 1.0,
	"spawn": [0.0, 0.0],
	"obstacles": [],
}

var _battle: Battle


## 特權的規則和新技能優先無關（另有 test_draft_priority）：這裡關掉，強化卡與新技能卡混著出。
func _setup(class_id: String = "swordsman") -> void:
	var balance: Dictionary = GameData.balance.duplicate(true)
	(balance["draft"] as Dictionary)[DraftPool.NEW_SKILL_PRIORITY] = false
	_battle = Battle.new(
		ArenaMap.from_layout(OPEN_MAP),
		GameData.get_class_data(class_id),
		GameData.map_monsters("map_test_arena"),
		balance,
		Rng.new(31),
		GameData.skills
	)
	_battle.spawner.enabled = false
	_battle.affix_table = GameData.affixes
	_battle.set_item_table(GameData.run_items)
	_battle.god_table = GameData.gods
	for id: String in DraftPrivileges.IDS:
		_battle.privileges.set_level(id, 99)


## 進入升級三選一（抽好三張）。
func _level_up() -> Array[DraftCard]:
	_battle.pending_levels = 1
	_battle.draft_cards = []
	return _battle.current_draft()


## 打開寶箱（抽好三張）。
func _open_chest() -> Array[DraftCard]:
	_battle.pending_levels = 0
	_battle.chest_cards = DraftPool.draw_items(
		_battle.draft_context(),
		_battle.loot_rng,
		3,
		GameData.get_balance_section("run_items")["item_weight"]
	)
	return _battle.chest_cards


func _keys(cards: Array[DraftCard]) -> PackedStringArray:
	var keys: PackedStringArray = []
	for card: DraftCard in cards:
		keys.append("%d:%s:%s:%s" % [card.kind, card.skill_id, card.affix_id, card.item_id])
	return keys


func _assert_no_duplicates(cards: Array[DraftCard], label: String) -> void:
	var keys: PackedStringArray = _keys(cards)
	for k: int in keys.size():
		assert_eq(keys.count(keys[k]), 1, "%s：沒有重複的卡（%s）" % [label, keys[k]])


# ---- 等級與次數 ----


func test_levels_from_balance() -> void:
	var config: Dictionary = GameData.get_balance_section("privileges")
	var privileges: DraftPrivileges = DraftPrivileges.new(config)
	var expected_max: Dictionary = {
		"reroll_all": 5, "reroll_card": 10, "banish": 4, "focus": 2, "swap_god": 1
	}
	var expected_initial: Dictionary = {
		"reroll_all": 1, "reroll_card": 2, "banish": 1, "focus": 0, "swap_god": 0
	}
	for id: String in DraftPrivileges.IDS:
		assert_true(config.has(id), "balance.privileges 有 %s" % id)
		assert_eq(privileges.max_levels[id], expected_max[id], "%s 的上限（S1.6-08）" % id)
		assert_eq(privileges.levels[id], expected_initial[id], "%s 的初始等級（第 18 節）" % id)
		assert_eq(privileges.uses(id), expected_initial[id], "本局次數 = 等級")
	privileges.set_level(DraftPrivileges.FOCUS, 9)
	assert_eq(privileges.uses(DraftPrivileges.FOCUS), 2, "等級夾在上限")
	assert_true(privileges.spend(DraftPrivileges.FOCUS), "用一次")
	assert_true(privileges.spend(DraftPrivileges.FOCUS), "再用一次")
	assert_false(privileges.spend(DraftPrivileges.FOCUS), "沒有次數了")
	assert_eq(privileges.uses(DraftPrivileges.FOCUS), 0, "不會變負數")


func test_battle_starts_with_initial_levels() -> void:
	var battle: Battle = Battle.new(
		ArenaMap.from_layout(OPEN_MAP),
		GameData.get_class_data("swordsman"),
		GameData.map_monsters("map_test_arena"),
		GameData.balance,
		Rng.new(1),
		GameData.skills
	)
	assert_eq(battle.privileges.uses(DraftPrivileges.REROLL_ALL), 1, "重抽全部 1 次")
	assert_eq(battle.privileges.uses(DraftPrivileges.SWAP_GOD), 0, "變換神祇 0 次")
	assert_false(battle.draft_context().god_swap, "沒有變換神祇時不出其他神祇（SX-07）")


## 沒有次數時每種操作都失敗：卡不變、次數不變、不用到亂數。不在選卡中時也失敗。
func test_no_uses_does_nothing() -> void:
	_setup()
	for id: String in DraftPrivileges.IDS:
		_battle.privileges.set_level(id, 0)
	assert_false(DraftActions.reroll_all(_battle), "不在選卡中")
	for chest: bool in [false, true]:
		var cards: Array[DraftCard] = _open_chest() if chest else _level_up()
		var before: PackedStringArray = _keys(cards)
		var draft_state: int = _battle.draft_rng.state
		var loot_state: int = _battle.loot_rng.state
		assert_false(DraftActions.reroll_all(_battle), "重抽全部")
		assert_false(DraftActions.reroll_card(_battle, 0), "重抽卡片")
		assert_false(DraftActions.banish(_battle, 0), "放逐")
		assert_false(DraftActions.focus(_battle, 0), "專注")
		assert_eq(_keys(DraftActions.shown(_battle)), before, "卡沒變")
		assert_eq(_battle.draft_rng.state, draft_state, "沒用到升級的亂數")
		assert_eq(_battle.loot_rng.state, loot_state, "沒用到寶箱的亂數")
		assert_eq(_battle.privileges.banished.size(), 0, "沒放逐")
		assert_eq(_battle.privileges.focused.size(), 0, "沒專注")
	_battle.privileges.set_level(DraftPrivileges.BANISH, 1)
	assert_false(DraftActions.banish(_battle, 3), "超出範圍的卡")
	assert_eq(_battle.privileges.uses(DraftPrivileges.BANISH), 1, "失敗不扣次數")


# ---- 重抽全部 ----


func test_reroll_all() -> void:
	_setup()
	for chest: bool in [false, true]:
		var label: String = "寶箱" if chest else "升級"
		var before: Array[DraftCard] = _open_chest() if chest else _level_up()
		var uses: int = _battle.privileges.uses(DraftPrivileges.REROLL_ALL)
		assert_true(DraftActions.reroll_all(_battle), label)
		var after: Array[DraftCard] = DraftActions.shown(_battle)
		assert_eq(after.size(), 3, "%s：還是三張" % label)
		for card: DraftCard in after:
			for old: DraftCard in before:
				assert_false(card.same_as(old), "%s：三張都換掉了" % label)
			if card.kind == DraftCard.Kind.AFFIX or card.kind == DraftCard.Kind.ITEM:
				assert_ne(card.quality, DraftCard.NO_QUALITY, "%s：換上的卡有品質" % label)
		_assert_no_duplicates(after, label)
		if not chest:
			var skills: PackedStringArray = []
			for card: DraftCard in after:
				assert_false(skills.has(card.skill_id), "升級：一個技能一張")
				skills.append(card.skill_id)
		assert_eq(_battle.privileges.uses(DraftPrivileges.REROLL_ALL), uses - 1, "%s：扣一次" % label)


## 卡池只剩畫面上的卡加一張時：換上那一張，其他用原本的卡補；連一張都換不了時不允許。
func test_reroll_all_small_pool() -> void:
	_setup()
	var cards: Array[DraftCard] = _level_up()
	var pool: Array[DraftCard] = DraftPool.candidates(_battle.draft_context())
	var extra: DraftCard = DraftPool.without(pool, cards)[0]
	for card: DraftCard in DraftPool.without(pool, cards):
		if not card.same_as(extra):
			_battle.privileges.banished.append(DraftPrivileges.target_of(card))
	# 放逐可能也拿掉了和 extra 同技能的卡，只留 extra 的技能沒被放逐。
	var keep: String = DraftPrivileges.target_of(extra)
	while _battle.privileges.banished.has(keep):
		_battle.privileges.banished.remove_at(_battle.privileges.banished.find(keep))
	var remaining: Array[DraftCard] = DraftPool.without(
		DraftPool.candidates(_battle.draft_context()), cards
	)
	assert_gt(remaining.size(), 0, "還有可換的卡")
	assert_true(DraftActions.reroll_all(_battle), "可以重抽")
	var after: Array[DraftCard] = DraftActions.shown(_battle)
	assert_eq(after.size(), 3, "不夠時用原本的卡補")
	_assert_no_duplicates(after, "補卡")
	var fresh: int = 0
	for card: DraftCard in after:
		var old: bool = false
		for previous: DraftCard in cards:
			old = old or card.same_as(previous)
		fresh += 0 if old else 1
	assert_eq(fresh, mini(remaining.size(), 3), "換上的是卡池裡其他的卡")
	# 全部放逐：沒有其他卡可換。
	for card: DraftCard in DraftPool.without(DraftPool.candidates(_battle.draft_context()), after):
		_battle.privileges.banished.append(DraftPrivileges.target_of(card))
	var uses: int = _battle.privileges.uses(DraftPrivileges.REROLL_ALL)
	assert_false(DraftActions.reroll_all(_battle), "沒有其他卡時不允許")
	assert_eq(_battle.privileges.uses(DraftPrivileges.REROLL_ALL), uses, "不扣次數")


# ---- 重抽卡片 ----


func test_reroll_card_keeps_kind_and_skill() -> void:
	_setup()
	_battle.learn_skill(GameData.get_skill("sw_bash"))
	# 升級：強化卡換成同技能的詞條（可能一樣）；新技能卡換成其他新技能。
	var checked: Dictionary = {}
	for attempt: int in 40:
		var cards: Array[DraftCard] = _level_up()
		for index: int in cards.size():
			var old: DraftCard = cards[index]
			if checked.has(old.kind) or not DraftActions.can_reroll_card(_battle, index):
				continue
			var others: PackedStringArray = _keys(cards)
			others.remove_at(index)
			assert_true(DraftActions.reroll_card(_battle, index), "重抽第 %d 張" % (index + 1))
			var after: Array[DraftCard] = DraftActions.shown(_battle)
			var fresh: DraftCard = after[index]
			assert_eq(fresh.kind, old.kind, "同一種卡")
			if old.kind == DraftCard.Kind.NEW_SKILL:
				assert_false(fresh.same_as(old), "新技能卡：換成其他新技能")
			if old.kind == DraftCard.Kind.AFFIX:
				assert_eq(fresh.skill_id, old.skill_id, "強化卡：同技能的詞條")
				assert_ne(fresh.quality, DraftCard.NO_QUALITY, "重新擲品質")
			var rest: PackedStringArray = _keys(after)
			rest.remove_at(index)
			assert_eq(rest, others, "其他卡不變")
			_assert_no_duplicates(after, "重抽卡片")
			checked[old.kind] = true
			break
		if checked.size() == 2:
			break
	assert_eq(checked.size(), 2, "強化卡與新技能卡都測到")
	# 寶箱：同一欄換成其他道具或神祇。
	var chest: Array[DraftCard] = _open_chest()
	var first: DraftCard = chest[0]
	assert_true(DraftActions.reroll_card(_battle, 0), "寶箱重抽")
	assert_false(DraftActions.shown(_battle)[0].same_as(first), "寶箱：換了")
	_assert_no_duplicates(DraftActions.shown(_battle), "寶箱重抽")


## 重抽強化卡（S1.6-08 補充）：從同技能可抽的全部詞條重抽，含原本那個。
## 2000 次：永遠是同一個技能；原詞條的比例在 1／詞條數 ± 5%；只有一種詞條時也能重抽並扣次數。
func test_reroll_affix_card_may_repeat() -> void:
	_setup()
	_battle.learn_skill(GameData.get_skill("sw_bash"))
	var affixes: PackedStringArray = []
	for card: DraftCard in DraftPool.candidates(_battle.draft_context()):
		if card.kind == DraftCard.Kind.AFFIX and card.skill_id == "sw_bash":
			affixes.append(card.affix_id)
	assert_gt(affixes.size(), 1, "狂擊有多種詞條可抽（%s）" % ",".join(affixes))
	var original: String = affixes[0]
	var same: int = 0
	var draws: int = 2000
	for k: int in draws:
		var card: DraftCard = DraftCard.affix("sw_bash", original, 1.0)
		DraftPool.finish(_battle.draft_context(), _battle.draft_rng, card)
		_battle.pending_levels = 1
		_battle.draft_cards = [card]
		_battle.privileges.set_level(DraftPrivileges.REROLL_CARD, 10)
		assert_true(DraftActions.can_reroll_card(_battle, 0), "強化卡有次數就能重抽")
		DraftActions.reroll_card(_battle, 0)
		var fresh: DraftCard = DraftActions.shown(_battle)[0]
		if fresh.kind != DraftCard.Kind.AFFIX or fresh.skill_id != "sw_bash":
			fail_test("重抽後換了技能或種類（%s）" % fresh.skill_id)
			return
		if fresh.affix_id == original:
			same += 1
	var expected: float = 1.0 / float(affixes.size())
	var ratio: float = float(same) / float(draws)
	gut.p("重抽強化卡：原詞條 %s 出現 %.3f（期望 %.3f，%d 種詞條）" % [original, ratio, expected, affixes.size()])
	assert_almost_eq(ratio, expected, 0.05, "原詞條的比例 = 1／詞條數")
	# 只剩一種詞條可抽：照樣可以重抽（品質重擲）並扣一次。
	_battle.affix_table = {original: GameData.affixes[original]}
	var only: DraftCard = DraftCard.affix("sw_bash", original, 1.0)
	DraftPool.finish(_battle.draft_context(), _battle.draft_rng, only)
	_battle.draft_cards = [only]
	_battle.privileges.set_level(DraftPrivileges.REROLL_CARD, 10)
	var uses: int = _battle.privileges.uses(DraftPrivileges.REROLL_CARD)
	var state: int = _battle.draft_rng.state
	assert_true(DraftActions.reroll_card(_battle, 0), "只有一種詞條也能重抽")
	assert_eq(DraftActions.shown(_battle)[0].affix_id, original, "還是同一個詞條")
	assert_eq(_battle.privileges.uses(DraftPrivileges.REROLL_CARD), uses - 1, "扣一次")
	assert_ne(_battle.draft_rng.state, state, "有擲品質（用到亂數）")


## 沒有同種的卡可換時不允許（不扣次數、不用亂數）。
func test_reroll_card_without_alternative() -> void:
	_setup()
	var cards: Array[DraftCard] = _level_up()
	var index: int = -1
	for k: int in cards.size():
		if cards[k].kind == DraftCard.Kind.NEW_SKILL:
			index = k
	if index < 0:
		cards[0] = DraftCard.new_skill("sw_bash", 1.0)
		index = 0
	for card: DraftCard in DraftPool.candidates(_battle.draft_context()):
		if card.kind == DraftCard.Kind.NEW_SKILL and card.skill_id != cards[index].skill_id:
			_battle.privileges.banished.append(card.skill_id)
	var state: int = _battle.draft_rng.state
	var uses: int = _battle.privileges.uses(DraftPrivileges.REROLL_CARD)
	assert_false(DraftActions.reroll_card(_battle, index), "其他新技能都被放逐：不能重抽這張")
	assert_eq(_battle.privileges.uses(DraftPrivileges.REROLL_CARD), uses, "不扣次數")
	assert_eq(_battle.draft_rng.state, state, "沒用到亂數")


# ---- 放逐 ----


## 放逐的卡被換成其他卡，其他卡不變；次數 −1。
func test_banish_replaces_card() -> void:
	_setup()
	for chest: bool in [false, true]:
		var cards: Array[DraftCard] = _open_chest() if chest else _level_up()
		var target: String = DraftPrivileges.target_of(cards[1])
		var uses: int = _battle.privileges.uses(DraftPrivileges.BANISH)
		assert_true(DraftActions.banish(_battle, 1), "放逐第 2 張")
		var after: Array[DraftCard] = DraftActions.shown(_battle)
		assert_eq(after.size(), 3, "補上一張")
		assert_true(after[0].same_as(cards[0]) and after[2].same_as(cards[2]), "其他卡不變")
		assert_ne(DraftPrivileges.target_of(after[1]), target, "換上的不是被放逐的對象")
		assert_true(_battle.privileges.banished.has(target), "記下放逐")
		assert_eq(_battle.privileges.uses(DraftPrivileges.BANISH), uses - 1, "扣一次")
		_assert_no_duplicates(after, "放逐")


## 放逐後抽樣一萬次不再出現（規劃書的完成條件）：未學的技能、已學的技能（強化卡）、普攻、
## 新道具、已持有的道具（升級卡）、目前的神祇（精煉卡）。都經過 Battle.draft_context()。
func test_banished_never_drawn_again() -> void:
	_setup()
	_battle.learn_skill(GameData.get_skill("sw_bash"))
	_battle.learn_skill(GameData.get_skill("sw_whirlwind"))
	_battle.add_item("elx_damage", 0.1, 0)
	_battle.add_item("elx_hp", 15.0, 0)
	_battle.add_god("god_tyr")
	var banished: PackedStringArray = [
		"sw_flame_burst", "sw_bash", "sw_basic", "elx_crit", "elx_damage", "god_tyr"
	]
	_battle.privileges.banished.append_array(banished)
	var context: DraftContext = _battle.draft_context()
	var seen: Dictionary = {}
	var rng: Rng = Rng.new(5)
	for sample: int in SAMPLES:
		for card: DraftCard in DraftPool.draw(context, rng, 3):
			seen[DraftPrivileges.target_of(card)] = true
		for card: DraftCard in DraftPool.draw_items(context, rng, 3):
			seen[DraftPrivileges.target_of(card)] = true
	for target: String in banished:
		assert_false(seen.has(target), "%s 抽樣 %d 次都沒出現" % [target, SAMPLES])
	assert_true(seen.has("sw_whirlwind"), "沒放逐的已學技能照常出強化卡")
	assert_true(seen.has("elx_hp"), "沒放逐的已持有道具照常出升級卡")
	assert_true(seen.has("sw_sword_wave"), "沒放逐的新技能照常出現")
	assert_true(_battle.inventory.order.has("elx_damage"), "放逐已持有的道具：道具還在")
	assert_eq(_battle.god.id, "god_tyr", "放逐目前的神祇：神祇還在，只是不再精煉")


## 畫面上同一個技能的卡（第二輪補上的）一起換掉；沒有可換的卡時拿掉那張；會一張都不剩時不允許。
func test_banish_edge_cases() -> void:
	_setup()
	_battle.pending_levels = 1
	var shown: Array[DraftCard] = [
		DraftCard.affix("sw_basic", "damage", 1.0),
		DraftCard.affix("sw_basic", "range", 1.0),
		DraftCard.new_skill("sw_bash", 1.0),
	]
	_battle.draft_cards = shown
	assert_true(DraftActions.banish(_battle, 0), "放逐普攻")
	var after: Array[DraftCard] = DraftActions.shown(_battle)
	for card: DraftCard in after:
		assert_ne(card.skill_id, "sw_basic", "普攻的兩張都換掉")
	_assert_no_duplicates(after, "同技能兩張")
	# 卡池只剩畫面上的卡：放逐後拿掉那張。
	for card: DraftCard in DraftPool.without(DraftPool.candidates(_battle.draft_context()), after):
		_battle.privileges.banished.append(DraftPrivileges.target_of(card))
	var count: int = after.size()
	assert_true(DraftActions.banish(_battle, 0), "沒有可換的卡也可以放逐")
	assert_eq(DraftActions.shown(_battle).size(), count - 1, "拿掉那張")
	while DraftActions.shown(_battle).size() > 1:
		assert_true(DraftActions.banish(_battle, 0), "再放逐")
	var uses: int = _battle.privileges.uses(DraftPrivileges.BANISH)
	assert_false(DraftActions.banish(_battle, 0), "最後一張不能放逐")
	assert_eq(_battle.privileges.uses(DraftPrivileges.BANISH), uses, "不扣次數")


# ---- 專注 ----


## 專注的對象權重 × 3：只抽一張時的出現頻率 = 3w ÷ (總權重 + 2w)。卡上標示 ×3；同一個對象只能專注一次。
func test_focus_frequency() -> void:
	_setup()
	_battle.learn_skill(GameData.get_skill("sw_bash"))
	for chest: bool in [false, true]:
		var label: String = "寶箱" if chest else "升級"
		var cards: Array[DraftCard] = _open_chest() if chest else _level_up()
		var target: String = DraftPrivileges.target_of(cards[0])
		var context: DraftContext = _battle.draft_context()
		var pool: Array[DraftCard] = (
			DraftPool.chest_candidates(context, context.item_weight)
			if chest
			else DraftPool.candidates(context)
		)
		var total: float = 0.0
		var own: float = 0.0
		for card: DraftCard in pool:
			total += card.weight
			if DraftPrivileges.target_of(card) == target:
				own += card.weight
		assert_false(DraftActions.is_focused(_battle, cards[0]), "%s：還沒專注" % label)
		assert_true(DraftActions.focus(_battle, 0), "%s：專注" % label)
		assert_true(DraftActions.is_focused(_battle, cards[0]), "%s：卡上標示 ×3" % label)
		assert_false(DraftActions.focus(_battle, 0), "%s：同一個對象不能再專注" % label)
		assert_eq(_keys(DraftActions.shown(_battle)), _keys(cards), "%s：畫面上的卡不換" % label)
		var expected: float = own * 3.0 / (total + own * 2.0)
		var focused_context: DraftContext = _battle.draft_context()
		var rng: Rng = Rng.new(77)
		var hits: int = 0
		for sample: int in SAMPLES:
			var drawn: Array[DraftCard] = (
				DraftPool.draw_items(focused_context, rng, 1, context.item_weight)
				if chest
				else DraftPool.draw(focused_context, rng, 1)
			)
			if DraftPrivileges.target_of(drawn[0]) == target:
				hits += 1
		var measured: float = float(hits) / SAMPLES
		assert_almost_eq(
			measured,
			expected,
			0.02,
			"%s：%s 的頻率 %.3f（預期 %.3f）" % [label, target, measured, expected]
		)
		_battle.privileges.focused.clear()


# ---- 變換神祇（SX-07） ----


func test_swap_god_sequence() -> void:
	_setup()
	_battle.privileges.set_level(DraftPrivileges.SWAP_GOD, 1)
	_battle.learn_skill(GameData.get_skill("sw_bash"))
	_battle.learn_skill(GameData.get_skill("sw_shield_slam"))
	var bash: SkillInstance = _battle.skills.get_skill("sw_bash")
	_battle.pending_levels = 0
	_battle.chest_cards = [DraftCard.god("god_tyr", false, 1.0)]
	assert_true(_battle.choose_card(0), "拿提爾")
	_battle.god.refine = 3
	assert_eq(_battle.privileges.uses(DraftPrivileges.SWAP_GOD), 1, "第一位神祇不扣變換")
	var ids: PackedStringArray = []
	for card: DraftCard in DraftPool.god_candidates(_battle.draft_context()):
		ids.append(card.item_id)
	assert_true(ids.has("god_vidar"), "有變換神祇：仍會出其他神祇（%s）" % ", ".join(ids))
	_battle.chest_cards = [DraftCard.god("god_vidar", false, 1.0)]
	assert_true(_battle.choose_card(0), "換成維達")
	assert_eq(_battle.god.id, "god_vidar", "目前是維達")
	assert_eq(_battle.god.refine, 0, "精煉歸零")
	assert_null(bash.god, "狂擊不再有提爾")
	assert_eq(_battle.privileges.uses(DraftPrivileges.SWAP_GOD), 0, "用掉變換神祇")
	ids.clear()
	for card: DraftCard in DraftPool.god_candidates(_battle.draft_context()):
		ids.append(card.item_id + ("+" if card.upgrade else ""))
	assert_eq(ids, PackedStringArray(["god_vidar+"]), "之後只出維達的精煉")
	# 精煉不扣變換神祇。
	_battle.privileges.set_level(DraftPrivileges.SWAP_GOD, 1)
	_battle.chest_cards = [DraftCard.god("god_vidar", true, 1.0)]
	assert_true(_battle.choose_card(0), "精煉維達")
	assert_eq(_battle.god.refine, 1, "精煉 1")
	assert_eq(_battle.privileges.uses(DraftPrivileges.SWAP_GOD), 1, "精煉不扣次數")
