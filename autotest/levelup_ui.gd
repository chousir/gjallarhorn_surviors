extends AutoTestScenario
## levelup_ui：升級三選一的介面（SV-06～07、S1.5-03、SX-06）。
## 1. 一次撿到兩級的經驗：出現三張卡，技能欄是空的所以三張都是新技能（SX-06 新技能優先）；每張有技能標示
##    （SX-28「物理／吃 ATK・近戰…」）（截圖；新技能卡寫詠唱與冷卻），技能欄圖示列只有普攻；選卡期間計時停止；按 2 選第二張，接著出現第二組，
##    用數字鍵盤的 1 選第一張，介面關閉。
## 2. 用除錯面板把技能欄裝滿 4 格，再升一級：只出強化卡（品質外框、技能標示）；滑鼠停在圖示列的第一個技能上
##    顯示 tooltip，第二、三行是技能標示（截圖）；滑鼠點第一張。
## 3. 選完後戰鬥繼續（計時走動）。
## 第 1 與第 2 步之間：指定一組含有烈焰爆斬（詠唱 2 秒，M-40）的新技能卡，確認卡片寫詠唱與冷卻（截圖），選它。
## 第 2 與第 3 步之間：指定三張傳說強化卡（SX-27）：品質行寫「傳說・史詩 +x + 稀有 +y」、效果行寫合計
## （傷害 +35%、冷卻 +21）（截圖），選第一張後技能的詞條加上合計值。
## 接著指定三張數量卡（S1.5-05）：揮砍 +目標傳說（+3，品質行寫「史詩 +2 + 稀有 +1」）、單體技 +目標傳說
## （卡片已給 3、上限 4：夾成 +1，品質行只寫「傳說」）、揮砍 +目標史詩（+2）（截圖），選第一張。

const ARENA_SCENE: String = "res://game/arena/arena.tscn"
const SEED: int = 20261119
const FILL_SKILLS: PackedStringArray = [
	"sw_whirlwind", "sw_provoke", "sw_endure", "sw_bash", "sw_flame_burst"
]
const SETTLE_FRAMES: int = 3

var _arena: Arena
var _battle: Battle


func run() -> void:
	Arena.requested_class_id = "swordsman"
	Arena.level_up_draft = true
	Arena.run_loot = false
	Arena.run_meat = false
	get_tree().change_scene_to_file(ARENA_SCENE)
	await wait_frames(3)
	_arena = get_tree().current_scene as Arena
	if not check(_arena != null, "已載入灰盒地圖"):
		return
	_battle = _arena.battle
	_arena.rng.seed = SEED
	_battle.reseed_combat()
	_battle.spawner.enabled = false
	_arena.debug_panel.set_invincible(true)
	check(_battle.draft_enabled, "正式遊玩開啟升級三選一")
	await _two_levels()
	await _cast_card()
	await _full_slots()
	await _legendary_cards()
	await _count_cards()
	await _resumes()


func _give_levels(levels: int) -> void:
	var config: Dictionary = GameData.get_balance_section("run_level")
	var run: RunState = _battle.run
	var xp: float = run.xp_to_next - run.xp
	for k: int in range(1, levels):
		xp += Formulas.run_level_xp_to_next(
			run.level + k,
			float(config.get("xp_base", 0.0)),
			float(config.get("xp_linear", 0.0)),
			float(config.get("xp_quadratic", 0.0))
		)
	_battle.pickups.drop(_battle.motor.position, xp + 0.01)
	await wait_frames(6)


func _two_levels() -> void:
	var panel: LevelUpPanel = _arena.hud.level_up
	check(not panel.visible, "一開始沒有選卡介面")
	await _give_levels(2)
	check_equal(_battle.run.level, 3, "一次升兩級")
	check(panel.visible, "升級後出現選卡介面")
	check_equal(panel.cards.size(), 3, "三張卡")
	check_equal(panel.title.text, tr("UI_LEVELUP_TITLE"), "標題「升級！」")
	check(panel.bonus_label.text.contains("Lv 2"), "先處理 Lv 2 的加成（%s）" % panel.bonus_label.text)
	_check_icon_bar(panel, 0)
	for k: int in panel.card_texts.size():
		var texts: Dictionary = panel.card_texts[k]
		check(not str(texts["name"]).is_empty(), "卡片有名稱：%s" % texts["name"])
		# 新技能優先（SX-06 2026-11-27 修訂）：技能欄是空的，三張都是新技能。
		check(
			_battle.draft_cards[k].kind == DraftCard.Kind.NEW_SKILL,
			"技能欄未滿：第 %d 張是新技能（%s）" % [k + 1, _battle.draft_cards[k].skill_id]
		)
		# 技能標示（SX-28）。
		var data: Dictionary = GameData.get_skill(_battle.draft_cards[k].skill_id)
		check_equal(str(texts["traits"]), SkillLabels.card_text(data), "第 %d 張的技能標示" % [k + 1])
		if _battle.draft_cards[k].kind == DraftCard.Kind.NEW_SKILL:
			check(
				str(texts["subtitle"]).contains(tr("UI_CARD_COOLDOWN").split(" ")[0]),
				"新技能卡寫冷卻：%s" % texts["subtitle"]
			)
		else:
			print("[levelup_ui] 強化卡：%s" % texts["body"])
	var elapsed: float = _battle.run.elapsed
	await wait_frames(20)
	check_equal(_battle.run.elapsed, elapsed, "選卡期間計時停止")
	await screenshot("01_first_draft")
	await wait_frames(SETTLE_FRAMES)
	var second: DraftCard = _battle.draft_cards[1]
	await tap_action(&"pick_card_2")
	await wait_frames(3)
	check(_card_applied(second), "按 2 選了第二張（%s %s）" % [second.skill_id, second.affix_id])
	check(panel.visible, "還有一級：接著顯示第二組")
	check(panel.bonus_label.text.contains("Lv 3"), "第二組是 Lv 3（%s）" % panel.bonus_label.text)
	var first: DraftCard = _battle.draft_cards[0]
	await _press_key(KEY_KP_1)
	check(_card_applied(first), "數字鍵盤 1 選了第一張（%s %s）" % [first.skill_id, first.affix_id])
	check(not panel.visible, "兩級都選完，介面關閉")


## 劍士唯一要詠唱的技能是烈焰爆斬；三選一是隨機的，所以直接指定這一組卡（不經過卡池）。
func _cast_card() -> void:
	var panel: LevelUpPanel = _arena.hud.level_up
	var cards: Array[DraftCard] = []
	for skill_id: String in [
		"sw_flame_burst", "sw_sword_wave", "sw_blood_flurry", "sw_berserk_roar"
	]:
		if cards.size() < 3 and not _battle.skills.has_skill(skill_id):
			var card: DraftCard = DraftCard.new()
			card.kind = DraftCard.Kind.NEW_SKILL
			card.skill_id = skill_id
			cards.append(card)
	if not check(not cards.is_empty() and cards[0].skill_id == "sw_flame_burst", "烈焰爆斬還沒學會"):
		return
	_battle.draft_cards = cards
	await _give_levels(1)
	check(panel.visible, "出現指定的那一組卡")
	var subtitle: String = str(panel.card_texts[0]["subtitle"])
	check(subtitle.contains(tr("UI_CARD_CAST") % "2"), "烈焰爆斬的卡片寫詠唱 2 秒（%s）" % subtitle)
	check(subtitle.contains(tr("UI_CARD_COOLDOWN").split(" ")[0]), "也寫冷卻（%s）" % subtitle)
	await screenshot("01b_cast_card")
	await wait_frames(SETTLE_FRAMES)
	await tap_action(&"pick_card_1")
	await wait_frames(3)
	check(_battle.skills.has_skill("sw_flame_burst"), "選了烈焰爆斬")


func _full_slots() -> void:
	var panel: LevelUpPanel = _arena.hud.level_up
	for skill_id: String in FILL_SKILLS:
		if _battle.skills.skills.size() < _battle.skills.max_slots:
			_arena.debug_panel.learn(skill_id)
	check_equal(_battle.skills.max_slots, 4, "1 轉 4 格")
	check_equal(_battle.skills.skills.size(), _battle.skills.max_slots, "技能欄裝滿")
	await _give_levels(1)
	check(panel.visible, "再升一級出現選卡介面")
	_check_icon_bar(panel, _battle.skills.max_slots)
	for card: DraftCard in _battle.draft_cards:
		check(card.kind == DraftCard.Kind.AFFIX, "滿欄只出強化卡（%s %s）" % [card.skill_id, card.affix_id])
	for texts: Dictionary in panel.card_texts:
		check(not str(texts["quality"]).is_empty(), "強化卡標示品質：%s" % texts["quality"])
		check(str(texts["traits"]).contains("／吃 "), "強化卡有技能標示：%s" % texts["traits"])
	var slot: Control = panel.skill_bar.slots[1]
	await move_mouse(slot.get_global_rect().get_center())
	await wait_frames(3)
	check(panel.skill_bar.tooltip.visible, "滑鼠停在圖示上顯示 tooltip")
	var first_name: String = tr("SKILL_%s_NAME" % _battle.skills.skills[0].id.to_upper())
	var first_line: String = panel.skill_bar.tooltip_label.text.get_slice("\n", 0)
	check(first_line.contains(first_name), "tooltip 是第一個技能（%s）" % first_line)
	var label_lines: PackedStringArray = SkillLabels.tooltip_lines(_battle.skills.skills[0].data)
	var tooltip_text: String = panel.skill_bar.tooltip_label.text
	check_equal(tooltip_text.get_slice("\n", 1), label_lines[0], "tooltip 第二行是技能標示")
	check_equal(tooltip_text.get_slice("\n", 2), label_lines[1], "tooltip 第三行是技能標示")
	await screenshot("02_upgrades")
	await wait_frames(SETTLE_FRAMES)
	var chosen: DraftCard = _battle.draft_cards[0]
	await click(panel.cards[0].get_global_rect().get_center())
	await wait_frames(3)
	check(_card_applied(chosen), "滑鼠點第一張")
	check(not panel.visible, "介面關閉")


## 指定三張傳說強化卡（第一個技能的卡池裡 multiplier 尺度的詞條；不經過卡池）。
func _legendary_cards() -> void:
	var panel: LevelUpPanel = _arena.hud.level_up
	var skill: SkillInstance = _battle.skills.skills[0]
	var context: DraftContext = _battle.draft_context()
	var cards: Array[DraftCard] = []
	for affix: Variant in skill.data.get("affix_pool", []):
		var spec: Dictionary = context.affix_table.get(str(affix), {})
		if cards.size() < 3 and str(spec.get("scale", "")) == DraftPool.SCALE_MULTIPLIER:
			var card: DraftCard = DraftCard.new()
			card.kind = DraftCard.Kind.AFFIX
			card.skill_id = skill.id
			card.affix_id = str(affix)
			card.quality = QualityModel.QUALITY_LEGENDARY
			card.value = DraftPool.affix_value(context, card.affix_id, card.quality)
			cards.append(card)
	if not check(cards.size() >= 2, "%s 有兩個以上 multiplier 詞條" % skill.id):
		return
	_battle.draft_cards = cards
	await _give_levels(1)
	check(panel.visible, "出現指定的傳說強化卡")
	for k: int in cards.size():
		var texts: Dictionary = panel.card_texts[k]
		var parts: PackedFloat32Array = DraftPool.legendary_parts(
			context, cards[k].affix_id, cards[k].quality
		)
		check_equal(parts.size(), 2, "%s 是 dual" % cards[k].affix_id)
		var quality: String = str(texts["quality"])
		check(
			quality.contains(tr("QUALITY_EPIC")) and quality.contains(tr("QUALITY_RARE")),
			"品質行列出史詩與稀有：%s" % quality
		)
		var total: String = LevelUpPanel.affix_amount(cards[k].affix_id, cards[k].value)
		check(str(texts["body"]).contains(total), "效果行是合計 %s：%s" % [total, texts["body"]])
		print("[levelup_ui] 傳說卡：%s／%s" % [texts["body"], quality])
	var damage: DraftCard = null
	for card: DraftCard in cards:
		if card.affix_id == SkillInstance.AFFIX_DAMAGE:
			damage = card
	if damage != null:
		check(is_equal_approx(damage.value, 0.35), "傳說傷害卡 +35%%（%s）" % damage.value)
	await screenshot("02b_legendary")
	await wait_frames(SETTLE_FRAMES)
	var before: float = float(skill.affixes.get(cards[0].affix_id, 0.0))
	await tap_action(&"pick_card_1")
	await wait_frames(3)
	check(
		is_equal_approx(float(skill.affixes.get(cards[0].affix_id, 0.0)), before + cards[0].value),
		"選了第一張：%s +%s" % [cards[0].affix_id, cards[0].value]
	)
	check(not panel.visible, "介面關閉")


## 指定三張數量卡（不經過卡池；數值與夾值走 DraftPool 的同一套函式）。
func _count_cards() -> void:
	var panel: LevelUpPanel = _arena.hud.level_up
	var single: SkillInstance = null
	for skill: SkillInstance in _battle.skills.skills:
		if single == null and (skill.data.get("affix_pool", []) as Array).has("targets"):
			single = skill
	if not check(single != null, "技能欄有卡池含目標的技能"):
		return
	# 前面隨機選的卡可能已經給過目標：固定成揮砍 0、另一個技能 3。
	_battle.attack.affixes[SkillInstance.AFFIX_TARGETS] = 0.0
	single.affixes[SkillInstance.AFFIX_TARGETS] = 3.0
	var context: DraftContext = _battle.draft_context()
	var specs: Array = [
		[_battle.attack.id, QualityModel.QUALITY_LEGENDARY],
		[single.id, QualityModel.QUALITY_LEGENDARY],
		[_battle.attack.id, QualityModel.QUALITY_EPIC],
	]
	var cards: Array[DraftCard] = []
	for spec: Array in specs:
		var card: DraftCard = DraftCard.affix(str(spec[0]), SkillInstance.AFFIX_TARGETS, 1.0)
		card.quality = int(spec[1])
		card.value = DraftPool.affix_value(context, card.affix_id, card.quality)
		var room: float = DraftPool.count_room(context, card.skill_id, card.affix_id)
		if room >= 0.0:
			card.value = minf(card.value, room)
		cards.append(card)
	check(is_equal_approx(cards[0].value, 3.0), "揮砍傳說目標 +3（%s）" % cards[0].value)
	check(is_equal_approx(cards[1].value, 1.0), "%s 只剩 1：夾成 +1（%s）" % [single.id, cards[1].value])
	check(is_equal_approx(cards[2].value, 2.0), "史詩目標 +2（%s）" % cards[2].value)
	_battle.draft_cards = cards
	await _give_levels(1)
	check(panel.visible, "出現指定的數量卡")
	var first: String = str(panel.card_texts[0]["quality"])
	check(first.contains(tr("QUALITY_EPIC")) and first.contains("+2"), "傳說 dual 列出組成：%s" % first)
	check(str(panel.card_texts[0]["body"]).contains("+3"), "效果行 +3")
	var clamped: String = str(panel.card_texts[1]["quality"])
	check(not clamped.contains(tr("QUALITY_EPIC")), "夾過的卡只寫品質：%s" % clamped)
	check(str(panel.card_texts[1]["body"]).contains("+1"), "夾過的卡效果行 +1")
	await screenshot("02c_count_cards")
	await wait_frames(SETTLE_FRAMES)
	await tap_action(&"pick_card_1")
	await wait_frames(3)
	check_equal(_battle.attack.target_count(), 4, "選了揮砍 +3：一次打 4 個目標")
	check(not panel.visible, "介面關閉")


func _resumes() -> void:
	var elapsed: float = _battle.run.elapsed
	await wait_frames(20)
	check(_battle.run.elapsed > elapsed, "選完後戰鬥繼續")


## 技能欄圖示列：普攻 + 4 格，前 skills 格有技能名稱與等級，其餘是空格。
func _check_icon_bar(panel: LevelUpPanel, skills: int) -> void:
	var bar: SkillBarHud = panel.skill_bar
	check_equal(bar.slots.size(), 1 + _battle.skills.max_slots, "圖示列：普攻 + 主動技能欄")
	check(
		bar.slot_text(0).contains(tr("SKILL_SW_BASIC_NAME")) and bar.slot_text(0).contains("Lv"),
		"第一格是普攻並顯示等級（%s）" % bar.slot_text(0)
	)
	for k: int in _battle.skills.max_slots:
		var text: String = bar.slot_text(k + 1)
		if k < skills:
			check(text.contains("Lv"), "第 %d 格有技能與等級（%s）" % [k + 1, text])
		else:
			check(text.contains(tr("UI_SKILLBAR_EMPTY")), "第 %d 格是空格" % [k + 1])


## 卡片的效果已經生效（新技能已學會；強化卡的詞條張數 ≥ 1）。
func _card_applied(card: DraftCard) -> bool:
	if card.kind == DraftCard.Kind.NEW_SKILL:
		return _battle.skills.has_skill(card.skill_id)
	var stacks: Dictionary = _battle.affix_stacks.get(card.skill_id, {})
	return int(stacks.get(card.affix_id, 0)) >= 1


## 送出實體按鍵（輸入對應表的第二個按鍵，例如數字鍵盤）。
func _press_key(keycode: Key) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.physical_keycode = keycode
		event.keycode = keycode
		event.pressed = pressed
		Input.parse_input_event(event)
		await wait_frames(2)
