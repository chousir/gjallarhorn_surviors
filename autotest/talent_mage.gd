extends AutoTestScenario
## talent_mage（WP5.8；S1.3-01～10、SX-16；07-talents.md 第 7、9 節）：魔法師的天賦頁、武器限制「未生效」、
## 兩個奧術金框、選圖介面的起手技能、遠征套用。
## 1. 測試角色（魔法師、Job Lv.36、起手的橡木杖）進入主城 → C → 天賦頁：三條分支、53 個節點、剩餘 36 點。
## 2. 奧術分支：符文書之道（限符文書，穿法杖 →「未生效」）、魔力共鳴 5 → 貫穿魔彈 3、連鎖閃電、
##    疊詠 3 → 奧能過載、秘法洪流，共 36 點；說明區顯示符文書之道的「未生效」。確定 → 角色檔已存。
## 3. 選圖介面：起手技能列 = 3 個基礎技能 + 連鎖閃電（已學會的綠框）；預選火矢（職業預設）；點連鎖閃電。
## 4. 出發 → 遠征：技能欄第 1 格是連鎖閃電、卡池的綠框只有連鎖閃電、貫穿魔彈 50%、秘法洪流、
##    奧能過載生效；角色檔記住起手技能。
## 存檔放在 user://autotest_save/talent_mage，每次先清空。

const SAVE_ROOT: String = "user://autotest_save/talent_mage"
const SETTLE_FRAMES: int = 3
const ASHEN: String = "map_ashen_marches"
const NAME: String = "希爾德天賦"
const JOB_LEVEL: int = 36
const EPSILON: float = 0.0001
## 36 點：奧術第 1～6 列 34 點（含限符文書的 3 點，未生效但照算）+ 兩個金框。
const ALLOCATION: Array[Array] = [
	["tal_mg_focus", 5],
	["tal_mg_mana_echo", 5],
	["tal_mg_chain_lightning", 1],
	["tal_mg_bolts_study", 5],
	["tal_mg_rune_way", 3],
	["tal_mg_pierce", 3],
	["tal_mg_arc", 3],
	["tal_mg_quick_mind", 3],
	["tal_mg_chain_study", 3],
	["tal_mg_twin_chant", 3],
	["tal_mg_overload", 1],
	["tal_mg_arcane_torrent", 1],
]

var _hub: Hub
var _character_id: String = ""


func run() -> void:
	Arena.map_override = ""
	Arena.level_up_draft = false
	Arena.run_loot = false
	Arena.run_meat = false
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
	await _open_page()
	await _arcane_branch()
	await _start_skill()
	await _expedition()


func _setup_save() -> bool:
	var repo: SaveRepository = SaveManager.repository()
	var mage: Dictionary = GameData.get_class_data("mage")
	var created: Dictionary = (
		repo
		. create_character(
			{
				"name": NAME,
				"class_id": "mage",
				"gender": "female",
				"appearance": {"hair": 0, "hair_color": "c9a46a", "outfit_color": "5a2f6b"},
				"attributes": (mage.get("default_attributes", {}) as Dictionary).duplicate(),
			}
		)
	)
	if not check(not created.is_empty(), "建立測試角色"):
		return false
	_character_id = str(created["id"])
	created["job_level"] = JOB_LEVEL
	Session.select_character(created)
	check(repo.save_character(created), "存測試角色")
	check(SaveManager.save_account(), "存帳號檔")
	return true


func _page() -> TalentPage:
	return _hub.hud.character_panel.talent_page


func _open_page() -> void:
	await tap_action(&"open_character_panel")
	await wait_frames(SETTLE_FRAMES)
	var panel: CharacterPanel = _hub.hud.character_panel
	if not check(panel.visible, "C → 角色面板"):
		return
	await _click(panel.tab_buttons[CharacterPanel.TAB_JOB])
	var page: TalentPage = _page()
	check(page.visible and not panel.placeholder_page.visible, "魔法師的天賦頁已開放")
	check_equal(Array(page.tree.branches), ["mg_fire", "mg_frost", "mg_arcane"], "三條分支")
	check_equal(page.node_buttons.size(), 53, "53 個節點")
	check_equal(page.remaining(), JOB_LEVEL, "剩餘 = Job 等級")
	check_equal(page.weapon_class, "staff", "穿著橡木杖")
	await move_mouse(page.node_buttons["tal_mg_wildfire"].get_global_rect().get_center())
	await wait_frames(2)
	check(page.detail_label.text.contains(tr("TAL_MG_WILDFIRE_NAME")), "說明區：燎原")
	await wait_seconds(0.2)
	await screenshot("01_empty")


func _arcane_branch() -> void:
	var page: TalentPage = _page()
	await _click(page.node_buttons["tal_mg_pierce"])
	check_equal(page.message_label.text, tr(TalentTree.DENY_ROW), "第 2 列還沒開")
	for entry: Array in ALLOCATION:
		for k: int in int(entry[1]):
			var reason: String = page.raise_node(str(entry[0]))
			if not check(reason.is_empty(), "加點 %s：%s" % [entry[0], reason]):
				return
	check_equal(page.remaining(), 0, "36 點用完")
	check(page.tag_text("tal_mg_staff_way") == tr("UI_TALENT_WEAPON_STAFF"), "沒點的法杖之道：限法杖")
	check(page.tag_text("tal_mg_rune_way") == tr("UI_TALENT_INACTIVE"), "符文書之道：未生效（穿法杖）")
	await move_mouse(page.node_buttons["tal_mg_rune_way"].get_global_rect().get_center())
	await wait_frames(2)
	check(page.detail_label.text.contains(tr("UI_TALENT_WEAPON_RUNE_BOOK")), "說明區：限符文書")
	check(
		page.detail_label.text.contains(
			tr("UI_TALENT_WEAPON_INACTIVE") % tr("UI_TALENT_WEAPON_RUNE_BOOK")
		),
		"說明區：目前的裝備不符，未生效"
	)
	check(page.confirm(), "確定")
	var repo: SaveRepository = SaveRepository.new(SAVE_ROOT, GameData.get_balance_section("save"))
	var saved: Dictionary = repo.load_character(_character_id)
	check_equal(int(TalentTree.talents_of(saved).get("tal_mg_arcane_torrent", 0)), 1, "角色檔：秘法洪流")
	await wait_seconds(0.2)
	await screenshot("02_arcane")
	await tap_action(&"pause")
	await wait_frames(SETTLE_FRAMES)


func _start_skill() -> void:
	_hub.open_expedition()
	await wait_frames(SETTLE_FRAMES)
	var panel: ExpeditionPanel = _hub.hud.expedition
	if not check(panel.visible, "選圖介面"):
		return
	check_equal(
		Array(panel.start_options),
		["mg_einherjar_bolts", "mg_fire_bolt", "mg_frost_bolt", "mg_chain_lightning"],
		"起手技能 = 基礎技能 + 已學會的綠框"
	)
	check_equal(panel.start_skill, "mg_fire_bolt", "沒選過：預選職業預設（火矢）")
	await _click(panel.start_buttons[3])
	check_equal(panel.start_skill, "mg_chain_lightning", "點連鎖閃電")
	check(panel.start_label.text.contains(tr("SKILL_MG_CHAIN_LIGHTNING_NAME")), "標題顯示選中的技能")
	await wait_seconds(0.2)
	await screenshot("03_start_skill")


func _expedition() -> void:
	_hub.hud.expedition.depart()
	await wait_frames(10)
	var arena: Arena = get_tree().current_scene as Arena
	if not check(arena != null, "出發 → 遠征場景"):
		return
	var battle: Battle = arena.battle
	battle.director.spawning_enabled = false
	check_equal(battle.skills.skills.size(), 1, "開局技能欄有 1 個")
	if battle.skills.skills.size() > 0:
		check_equal(battle.skills.skills[0].id, "mg_chain_lightning", "第 1 格是起手技能")
		check_equal(battle.skills.skills[0].level, 1, "等級 1")
	check_equal(Array(battle.draft_context().unlocked), ["mg_chain_lightning"], "卡池的綠框只有連鎖閃電")
	check(absf(battle.attack.pierce_bonus - 0.5) < EPSILON, "貫穿魔彈 3 級（50%）")
	check(absf(battle.attack.pierce_ramp - 0.25) < EPSILON, "秘法洪流")
	check(battle.talents.has_keystone(TalentRuntime.KEYSTONE_OVERLOAD), "奧能過載")
	check(battle.talents.inactive.has("tal_mg_rune_way"), "遠征：符文書之道未生效")
	var repo: SaveRepository = SaveRepository.new(SAVE_ROOT, GameData.get_balance_section("save"))
	check_equal(
		StartSkill.saved_of(repo.load_character(_character_id)), "mg_chain_lightning", "角色檔記住起手技能"
	)
	await wait_seconds(0.5)
	await screenshot("04_expedition")


func _click(control: Control) -> void:
	await click(control.get_global_rect().get_center())
	await wait_frames(2)
