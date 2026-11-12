extends AutoTestScenario
## levelup_ui（WP3.1）：升級三選一的介面（SV-06～07、S1.5-03、SX-06）。
## 1. 一次撿到兩級的經驗：出現三張卡（截圖），選卡期間計時停止；按 2 選第二張，接著出現第二組，
##    用數字鍵盤的 1 選第一張，介面關閉。
## 2. 用除錯面板把技能欄裝滿 4 格，再升一級：只出強化卡（截圖，品質外框）；滑鼠點第一張。
## 3. 選完後戰鬥繼續（計時走動）。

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
	await _full_slots()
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
	check_equal(panel.slots_label.text, tr("UI_LEVELUP_SLOTS") % [0, 4], "技能欄 0／4")
	for texts: Dictionary in panel.card_texts:
		check(not str(texts["name"]).is_empty(), "卡片有名稱：%s" % texts["name"])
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


func _full_slots() -> void:
	var panel: LevelUpPanel = _arena.hud.level_up
	for skill_id: String in FILL_SKILLS:
		if _battle.skills.skills.size() < SkillCaster.MAX_SLOTS:
			_arena.debug_panel.learn(skill_id)
	check_equal(_battle.skills.skills.size(), 4, "技能欄裝滿 4 格")
	await _give_levels(1)
	check(panel.visible, "再升一級出現選卡介面")
	check_equal(panel.slots_label.text, tr("UI_LEVELUP_SLOTS") % [4, 4], "技能欄 4／4")
	for card: DraftCard in _battle.draft_cards:
		check(card.kind == DraftCard.Kind.AFFIX, "滿欄只出強化卡（%s %s）" % [card.skill_id, card.affix_id])
	for texts: Dictionary in panel.card_texts:
		check(not str(texts["quality"]).is_empty(), "強化卡標示品質：%s" % texts["quality"])
	await screenshot("02_upgrades")
	await wait_frames(SETTLE_FRAMES)
	var chosen: DraftCard = _battle.draft_cards[0]
	await click(panel.cards[0].get_global_rect().get_center())
	await wait_frames(3)
	check(_card_applied(chosen), "滑鼠點第一張")
	check(not panel.visible, "介面關閉")


func _resumes() -> void:
	var elapsed: float = _battle.run.elapsed
	await wait_frames(20)
	check(_battle.run.elapsed > elapsed, "選完後戰鬥繼續")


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
