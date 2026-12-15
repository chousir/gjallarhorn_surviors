extends AutoTestScenario
## job2_ui_preview（M-21、M-44.2、SX-51）：只在這個情境把存檔強制成 2 轉（遊戲裡沒有辦法轉職），確認介面能用。
## 1. 測試角色（魔法師、Base 50／Job 50、job_tier 2、1 轉投滿 50 點）→ 天賦頁：標題是 2 轉職業；2 轉分頁可以
##    加點、開下一列、前置、拿回、確定，寫進 talents_t2，1 轉的配點不變（截圖 01）。
## 2. 出發 → 遠征：技能列普攻 + 5 格，學滿 5 招、第 6 招學不進去，閃避格不重疊（截圖 02）；
##    升級畫面的技能欄也是 5 格、滿格只出強化卡（截圖 03）。
## --scale=canvas_items：1600×900 的正常縮放。存檔放在 user://autotest_save/job2_ui_preview，每次先清空。

const SAVE_ROOT: String = "user://autotest_save/job2_ui_preview"
const SETTLE_FRAMES: int = 3
const ASHEN: String = "map_ashen_marches"
const JOB_LEVEL: int = 50
const ACTIVE_SLOTS: int = 5
const PRIMORDIAL: String = "tal_am_primordial"
const SPIKE_STUDY: String = "tal_am_spike_study"
const SPIKE_STUN: String = "tal_am_spike_stun"
const LEARN: Array[String] = [
	"mg_fire_bolt",
	"mg_frost_bolt",
	"mg_einherjar_bolts",
	"mg_chain_lightning",
	"mg_fire_wall",
	"mg_frost_nova"
]

var _hub: Hub
var _character_id: String = ""


func run() -> void:
	Arena.map_override = ""
	Arena.level_up_draft = true
	SaveStore.remove_tree(SAVE_ROOT)
	SaveManager.open(SAVE_ROOT)
	if not _setup_save():
		return
	Session.enter_hub()
	await wait_frames(10)
	_hub = get_tree().current_scene as Hub
	if not check(_hub != null, "進入主城"):
		return
	await wait_frames(SETTLE_FRAMES)
	await _talent_page()
	await _expedition()


func _setup_save() -> bool:
	var mage: Dictionary = GameData.get_class_data("mage")
	var created: Dictionary = (
		SaveManager
		. repository()
		. create_character(
			{
				"name": "希爾德預覽",
				"class_id": "mage",
				"gender": "female",
				"appearance": {"hair": 0, "hair_color": "6b4a2f", "outfit_color": "2f4a6b"},
				"attributes": (mage["default_attributes"] as Dictionary).duplicate(),
			}
		)
	)
	if not check(not created.is_empty(), "建立測試角色"):
		return false
	_character_id = str(created["id"])
	created["base_level"] = 50
	created["job_level"] = JOB_LEVEL
	created[JobTier.KEY] = JobTier.SECOND
	created["talents"] = _full_first_tier()
	Session.select_character(created)
	return check(SaveManager.repository().save_character(created), "存測試角色")


## 1 轉投滿 50 點：第一條分支（每條剛好 50 點）。
func _full_first_tier() -> Dictionary:
	var tree: TalentTree = TalentTree.from_game_data("mage")
	var allocation: Dictionary = {}
	var changed: bool = true
	while changed:
		changed = false
		for node_id: String in tree.branch_nodes(tree.branches[0]):
			while tree.raise(allocation, node_id, JOB_LEVEL) == TalentTree.OK:
				changed = true
	check_equal(tree.total(allocation), JOB_LEVEL, "1 轉投滿 50 點")
	return allocation


func _talent_page() -> void:
	await tap_action(&"open_character_panel")
	await wait_frames(SETTLE_FRAMES)
	var panel: CharacterPanel = _hub.hud.character_panel
	await _click(panel.tab_buttons[CharacterPanel.TAB_JOB])
	var title: String = tr("UI_CHARPANEL_CLASS_TIER") % [tr("CLASS_ARCHMAGE_NAME"), 2]
	check(panel.title_label.text.contains(title), "標題是 2 轉職業（%s）" % panel.title_label.text)
	var page: TalentPage = panel.talent_page
	check_equal(page.remaining(), 0, "1 轉沒有剩餘點數")
	await _click(page.tier_buttons[JobTier.SECOND])
	check(not page.tier_locked(), "2 轉分頁開放")
	check_equal(page.remaining(), JOB_LEVEL, "2 轉 50 點")
	await _click(page.node_buttons[SPIKE_STUN])
	check_equal(page.message_label.text, tr(TalentTree.DENY_ROW), "第 2 列還沒開")
	for node_id: String in [SPIKE_STUDY, PRIMORDIAL]:
		for k: int in 5:
			await _click(page.node_buttons[node_id])
	await _click(page.node_buttons[SPIKE_STUN])
	await _click(page.node_buttons["tal_am_meteor_storm"])
	var picks: Dictionary = {SPIKE_STUDY: 5, PRIMORDIAL: 5, SPIKE_STUN: 1, "tal_am_meteor_storm": 1}
	check_equal(page.pending, picks, "跨欄的前置（崩岩鑽研點滿 → 地裂震懾）、綠框都可以加點")
	await click(page.node_buttons[SPIKE_STUN].get_global_rect().get_center(), MOUSE_BUTTON_RIGHT)
	await wait_frames(2)
	check(not page.pending.has(SPIKE_STUN), "右鍵拿回")
	await _click(page.node_buttons[SPIKE_STUN])
	await _click(page.confirm_button)
	var saved: Dictionary = (
		SaveRepository
		. new(SAVE_ROOT, GameData.get_balance_section("save"))
		. load_character(_character_id)
	)
	check_equal(saved[TalentTree.KEY_TALENTS_T2], picks, "角色檔：talents_t2")
	check_equal(
		saved[TalentTree.KEY_TALENTS].size(),
		page.trees[1].branch_nodes("mg_fire").size(),
		"1 轉的配點不變"
	)
	await wait_seconds(0.2)
	await screenshot("01_second_tier_open")
	await tap_action(&"pause")
	await wait_frames(SETTLE_FRAMES)


func _expedition() -> void:
	Session.start_expedition(ASHEN)
	await wait_frames(10)
	var arena: Arena = get_tree().current_scene as Arena
	if not check(arena != null, "出發 → 遠征場景"):
		return
	var battle: Battle = arena.battle
	battle.director.spawning_enabled = false
	check_equal(battle.skills.max_slots, ACTIVE_SLOTS, "2 轉 5 格")
	for skill_id: String in LEARN:
		if not battle.skills.has_skill(skill_id):
			battle.learn_skill(GameData.get_skill(skill_id))
	check_equal(battle.skills.skills.size(), ACTIVE_SLOTS, "學滿 5 招，第 6 招學不進去")
	await wait_frames(SETTLE_FRAMES)
	var bar: SkillBarHud = arena.hud.skill_bar
	check_equal(bar.slots.size(), 1 + ACTIVE_SLOTS, "技能列：普攻 + 5 格")
	for index: int in bar.slots.size():
		check(bar.slot_text(index).contains("Lv"), "第 %d 格有技能（%s）" % [index, bar.slot_text(index)])
	var last: Rect2 = bar.slots.back().get_global_rect()
	check(last.end.x < arena.hud.dodge_slot.get_global_rect().position.x, "閃避格在技能列右邊，不重疊")
	await wait_seconds(0.2)
	await screenshot("02_five_slots")
	var missing: float = battle.run.xp_to_next - battle.run.xp
	battle.pickups.drop(battle.motor.position, missing + 0.01)
	await wait_frames(6)
	var panel: LevelUpPanel = arena.hud.level_up
	if not check(panel.visible, "升級畫面"):
		return
	check_equal(panel.skill_bar.slots.size(), 1 + ACTIVE_SLOTS, "升級畫面的技能欄也是 5 格")
	for card: DraftCard in battle.draft_cards:
		check(card.kind == DraftCard.Kind.AFFIX, "滿 5 格只出強化卡（%s）" % card.skill_id)
	await wait_seconds(0.2)
	await screenshot("03_level_up")


func _click(control: Control) -> void:
	await click(control.get_global_rect().get_center())
	await wait_frames(2)
