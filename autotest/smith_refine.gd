extends AutoTestScenario
## smith_refine（S1.9-06、SX-11、S1.10-05、M-25、M-29）：符文鐵匠的精煉。
## 1. 兩個測試角色：劍士「芙蕾雅鐵匠」（進入時補發初始裝備）與魔法師「洛基」（穿著一件臂環）。倉庫放掉落：
##    T2 史詩雙手劍 +6（鑲一張焚村戰鬼卡，芙蕾雅穿著）、T1 史詩鐵盔 +0、T1 史詩護符 +10（已到上限）、
##    洛基穿著的 T1 優良臂環。礦石：粗鍛灰燼礦 2、雷紋巨人礦 2；碎銀 1000。
## 2. 站到鐵匠前 Space → 武器頁：只有雙手劍（初始長劍不列），+6 到上限、選不到；上限寫「+6（通關後 +10）」；
##    沒有選取時精煉停用；標題下是序章台詞（SX-43）→ 截圖。
## 3. 防具頁：鐵盔、護符（已達上限）、洛基的臂環（鎖定）；點鐵盔 → +0 → +1、100%、安全 +1～+6、+7 起的格子
##    變灰 → 精煉（不跳確認）→ 成功演出 → 截圖。
## 4. 帳號通關放寬上限的地圖，關掉再打開鐵匠：上限 +10。
## 5. 武器頁點雙手劍 → +6 → +7、40%：右欄的精煉需求、每一級的成功率、風險警告（列出焚村戰鬼卡會退回）、
##    精煉與關閉按鈕都在畫面內 → 截圖；精煉 → 二次確認列出雙手劍、穿著中的武器、焚村戰鬼卡會退回收藏 → 截圖。
## 6. 換成會失敗的種子 → 確定 → 失敗演出；雙手劍從倉庫消失、焚村戰鬼卡退回收藏、改穿初始長劍、礦石與碎銀照扣
##    → 截圖。
## 7. Esc 關閉 → 帳號檔與角色檔已存。
## 存檔放在 user://autotest_save/smith_refine，每次先清空。

const SAVE_ROOT: String = "user://autotest_save/smith_refine"
const SETTLE_FRAMES: int = 3
const NAME: String = "芙蕾雅鐵匠"
const OTHER_NAME: String = "洛基"
const RAVAGER: String = "card_mini_pyre_ravager"
const START_SILVER: int = 1000
const BOG_IRON: String = "ore_bog_iron"
const THUNDER_ORE: String = "ore_thunder_giant"

var _hub: Hub
var _catalog: GearCatalog
var _uids: Dictionary[String, int] = {}
var _character_id: String = ""
var _expected_silver: int = START_SILVER


func run() -> void:
	Arena.map_override = ""
	SaveStore.remove_tree(SAVE_ROOT)
	SaveManager.open(SAVE_ROOT)
	_catalog = GearCatalog.from_game_data()
	if not _setup_save():
		return
	Session.enter_hub()
	await wait_frames(10)
	_hub = get_tree().current_scene as Hub
	if not check(_hub != null, "進入主城"):
		return
	await wait_frames(SETTLE_FRAMES)
	_uids["starter_sword"] = GearLoadout.uid_in(Session.character, GearSlots.WEAPON)
	if not check(_uids["starter_sword"] != 0, "有初始長劍"):
		return
	_wear_greatsword()
	await _open_smith()
	await _refine_helm()
	await _unlock_cap()
	await _confirm_greatsword()
	await _destroy_greatsword()
	await _saved()


func _setup_save() -> bool:
	var repo: SaveRepository = SaveManager.repository()
	var swordsman: Dictionary = GameData.get_class_data("swordsman")
	var created: Dictionary = (
		repo
		. create_character(
			{
				"name": NAME,
				"class_id": "swordsman",
				"gender": "female",
				"appearance": {"hair": 1, "hair_color": "d9b26a", "outfit_color": "6b2f2f"},
				"attributes": (swordsman.get("default_attributes", {}) as Dictionary).duplicate(),
			}
		)
	)
	var other: Dictionary = repo.create_character(
		{"name": OTHER_NAME, "class_id": "mage", "gender": "male"}
	)
	if not check(not created.is_empty() and not other.is_empty(), "建立兩個測試角色"):
		return false
	_character_id = str(created.get(GearLoadout.KEY_CHARACTER_ID, ""))
	var account: Dictionary = SaveManager.account()
	var generator: GearGenerator = GearGenerator.new(_catalog)
	var drop_list: Array[Dictionary] = []
	var names: Array[String] = []
	for spec: Array in [
		["greatsword", "eq_greatsword", 2, GearItem.QUALITY_EPIC, "swordsman", 41, 6],
		["helm", "eq_iron_helm", 1, GearItem.QUALITY_EPIC, "swordsman", 42, 0],
		["amulet", "eq_amulet", 1, GearItem.QUALITY_EPIC, "swordsman", 43, 10],
		["ring", "eq_arm_ring", 1, GearItem.QUALITY_UNCOMMON, "mage", 44, 0],
	]:
		var item: Dictionary = generator.generate(
			str(spec[1]), int(spec[2]), int(spec[3]), str(spec[4]), Rng.new(int(spec[5]))
		)
		item[GearItem.KEY_REFINE] = int(spec[6])
		drop_list.append({GearDrops.KEY_KIND: GearDrops.KIND_GEAR, GearDrops.KEY_ITEM: item})
		names.append(str(spec[0]))
	drop_list.append({GearDrops.KEY_KIND: GearDrops.KIND_CARD, GearDrops.KEY_CARD: RAVAGER})
	var stored: Array = GearDrops.deposit(account, drop_list)[GearDrops.KEY_GEAR_LIST]
	for i: int in names.size():
		_uids[names[i]] = int((stored[i] as Dictionary)[GearItem.KEY_UID])
	check_equal(
		CardSockets.insert(
			account, GearLoadout.find(account, _uids["greatsword"]), 0, RAVAGER, _catalog
		),
		CardSockets.OK,
		"雙手劍鑲上焚村戰鬼卡"
	)
	GearLoadout.grant_starter_gear(account, other, GameData.get_class_data("mage"), generator)
	check_equal(
		GearLoadout.equip(account, other, _uids["ring"], _catalog), GearLoadout.OK, "洛基穿上臂環"
	)
	check(repo.save_character(other), "存洛基的角色檔")
	check(repo.save_character(created), "存測試角色")
	account["silver"] = START_SILVER
	Trader.ore_stock(account)[BOG_IRON] = 2
	Trader.ore_stock(account)[THUNDER_ORE] = 2
	Session.select_character(created)
	check(SaveManager.save_account(), "存帳號檔")
	return true


## 芙蕾雅穿上雙手劍（初始盾牌卸下），存檔。
func _wear_greatsword() -> void:
	var account: Dictionary = SaveManager.account()
	check_equal(
		GearLoadout.equip(account, Session.character, _uids["greatsword"], _catalog),
		GearLoadout.OK,
		"芙蕾雅穿上雙手劍"
	)
	SaveManager.save_character(Session.character)
	SaveManager.save_account()


func _panel() -> SmithPanel:
	return _hub.hud.smith


func _open_smith() -> void:
	var smith: int = _hub.layout.npc_index("npc_smith")
	_hub.motor.position = _hub.layout.npc_front(smith, 1.4)
	await wait_frames(SETTLE_FRAMES)
	check_equal(_hub.reach_index, smith, "站到鐵匠前面")
	await tap_action(&"interact")
	await wait_frames(SETTLE_FRAMES)
	var panel: SmithPanel = _panel()
	if not check(panel.visible, "Space → 鐵匠視窗"):
		return
	check(_hub.hud.is_modal(), "鐵匠視窗開著時是 modal")
	check_equal(panel.current_tab, Smith.CATEGORY_WEAPON, "預設在武器頁")
	check_equal(panel.tab_buttons.size(), 3, "武器、防具、全部三個分頁（S1.10-05）")
	check_equal(panel.gear_tiles.size(), 1, "武器頁只有雙手劍")
	check(panel.gear_tiles.has(_uids["greatsword"]), "列出雙手劍")
	check(not panel.gear_tiles.has(_uids["starter_sword"]), "初始長劍不列（不可精煉）")
	check(
		panel.gear_tiles[_uids["greatsword"]].text.contains(tr("UI_SMITH_LOCK_MAX")),
		"+6 的雙手劍到上限（M-25）"
	)
	check_equal(panel.cap_label.text, tr("UI_SMITH_CAP_LOCKED") % [6, 10], "上限 +6，寫出放寬的條件")
	await _click(panel.gear_tiles[_uids["greatsword"]])
	check_equal(panel.selected_uid, 0, "到上限的雙手劍選不到")
	check(panel.refine_button.disabled, "沒有選取時精煉停用（S1.10-05）")
	check_equal(panel.info.level_label.text, tr("UI_SMITH_SELECT_HINT"), "提示先選取")
	check(panel.line_label.visible, "標題下有台詞")
	check_equal(panel.line_label.text, tr("NPC_SMITH_LINE_PROLOGUE"), "新帳號：鐵匠的序章台詞")
	await wait_seconds(0.2)
	await screenshot("01_smith_open")


func _refine_helm() -> void:
	var panel: SmithPanel = _panel()
	await _click(panel.tab_buttons[Smith.CATEGORY_ARMOR])
	check_equal(panel.current_tab, Smith.CATEGORY_ARMOR, "防具頁")
	for key: String in ["helm", "amulet", "ring"]:
		check(panel.gear_tiles.has(_uids[key]), "防具頁列出 %s" % key)
	check(panel.gear_tiles[_uids["amulet"]].text.contains(tr("UI_SMITH_LOCK_MAX")), "護符已達上限")
	check(
		panel.gear_tiles[_uids["ring"]].text.contains(
			tr("UI_SMITH_LOCK_WORN_BY_OTHER") % OTHER_NAME
		),
		"洛基穿著的臂環鎖定"
	)
	await _click(panel.gear_tiles[_uids["ring"]])
	check_equal(panel.selected_uid, 0, "鎖定的臂環選不到")
	await _click(panel.gear_tiles[_uids["helm"]])
	check_equal(panel.selected_uid, _uids["helm"], "點鐵盔 → 選取")
	check_equal(panel.info.level_label.text, tr("UI_SMITH_LEVEL") % [0, 1], "+0 → +1")
	check_equal(panel.info.rate_label.text, tr("UI_SMITH_RATE") % "100", "成功率 100%")
	check(not panel.refine_button.disabled, "選取後精煉可以按")
	check(not panel.info.risk_block.visible, "+1 不會失敗：沒有風險警告")
	check_equal(panel.info.safe_label.text, tr("UI_SMITH_SAFE") % 6, "安全提示 +1～+6（M-29）")
	check_equal(panel.info.rate_cells[6].modulate, SmithInfo.CAPPED_MODULATE, "+7 超過上限：格子變灰")
	check_equal(panel.info.rate_cells[5].modulate, Color.WHITE, "+6 沒超過上限")
	check(panel.info.compare_deltas.has(GearBag.STAT_GEAR_SCORE), "成功後的戰備值")
	check(panel.info.compare_deltas.has("def"), "成功後的 DEF")
	check(panel.info.compare_deltas[GearBag.STAT_GEAR_SCORE].text.begins_with("▲"), "戰備值上升")
	var account: Dictionary = SaveManager.account()
	var silver_cost: int = _hub.smith.silver_cost(GearLoadout.find(account, _uids["helm"]))
	await _click(panel.refine_button)
	check(not panel.confirm_layer.visible, "+1 不跳確認")
	check(bool(panel.last_result.get(Smith.KEY_SUCCESS, false)), "精煉成功")
	check_equal(GearItem.refine(GearLoadout.find(account, _uids["helm"])), 1, "鐵盔 +1")
	_expected_silver -= silver_cost
	check_equal(int(account["silver"]), _expected_silver, "扣碎銀")
	check_equal(Trader.ore_count(account, BOG_IRON), 1, "扣沼鐵礦 1")
	check(panel.feedback_label.visible, "成功演出")
	check(_hub.hud.currency_label.text.contains(str(_expected_silver)), "左上的碎銀更新")
	await wait_seconds(0.25)
	await screenshot("02_refine_success")


## 帳號通關放寬上限的地圖 → 關掉再打開鐵匠：上限 +10，雙手劍可以選。
func _unlock_cap() -> void:
	await wait_seconds(1.8)
	await tap_action(&"pause")
	await wait_frames(SETTLE_FRAMES)
	var account: Dictionary = SaveManager.account()
	account[Achievements.KEY_CLEARED] = [str(_hub.smith.config["unlock_max_refine_map"])]
	await tap_action(&"interact")
	await wait_frames(SETTLE_FRAMES)
	var panel: SmithPanel = _panel()
	if not check(panel.visible, "再打開鐵匠"):
		return
	check_equal(panel.cap_label.text, tr("UI_SMITH_CAP") % 10, "通關後上限 +10")


func _confirm_greatsword() -> void:
	var panel: SmithPanel = _panel()
	await _click(panel.tab_buttons[Smith.CATEGORY_WEAPON])
	check_equal(panel.selected_uid, 0, "武器頁沒有選取")
	check(panel.gear_tiles[_uids["greatsword"]].text.contains(tr("UI_SMITH_WORN")), "標示穿著中")
	await _click(panel.gear_tiles[_uids["greatsword"]])
	check_equal(panel.info.level_label.text, tr("UI_SMITH_LEVEL") % [6, 7], "+6 → +7")
	check_equal(panel.info.rate_label.text, tr("UI_SMITH_RATE") % "40", "成功率 40%")
	check(panel.info.risk_block.visible, "+7 起有風險警告")
	check_equal(panel.info.risk_label.text, tr("UI_SMITH_RISK"), "警告：裝備毀損、卡片退回收藏")
	check(panel.info.risk_cards_label.text.contains(CardText.name_of(RAVAGER)), "風險警告列出焚村戰鬼卡")
	var cells: Array[PanelContainer] = panel.info.rate_cells
	check_equal(cells.size(), _hub.smith.top_level(), "每一級一格成功率")
	check(panel.info.rate_cell_labels[5].text.contains("100"), "+6 是 100%")
	check(panel.info.rate_cell_labels[6].text.contains("40"), "+7 是 40%")
	check_equal(cells[6].modulate, Color.WHITE, "放寬後 +7 不再變灰")
	check_equal(cells[0].modulate.a, SmithInfo.PASSED_MODULATE.a, "已經過的 +1 變暗")
	var screen: Rect2 = Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size)
	check(screen.encloses(panel.refine_button.get_global_rect()), "精煉按鈕在畫面內")
	check(screen.encloses(panel.close_button.get_global_rect()), "關閉按鈕在畫面內")
	check(screen.encloses(panel.info.risk_block.get_global_rect()), "風險警告在畫面內")
	# 等鐵盔的成功演出淡出，免得大字蓋住每一級的成功率。
	await wait_seconds(1.8)
	await screenshot("03a_risk_warning")
	await _click(panel.refine_button)
	check(panel.confirm_layer.visible, "+7 跳出二次確認（SX-11）")
	var text: String = panel.confirm_label.text
	var item: Dictionary = GearLoadout.find(SaveManager.account(), _uids["greatsword"])
	check(text.contains(GearText.name_of(item)), "確認視窗列出雙手劍")
	check(
		text.contains(tr("UI_SMITH_CONFIRM_CARDS_RETURN") % CardText.name_of(RAVAGER)),
		"確認視窗說明焚村戰鬼卡會退回收藏"
	)
	check(text.contains(tr("UI_SMITH_CONFIRM_LOSE_WEAPON")), "確認視窗說明會改穿初始武器")
	check_equal(item.get(GearItem.KEY_REFINE), 6, "確認前還沒精煉")
	await wait_seconds(0.2)
	await screenshot("03_confirm")


func _destroy_greatsword() -> void:
	var panel: SmithPanel = _panel()
	var account: Dictionary = SaveManager.account()
	var item: Dictionary = GearLoadout.find(account, _uids["greatsword"])
	var silver_cost: int = _hub.smith.silver_cost(item)
	panel.rng = Rng.new(_seed_for(_hub.smith.success_rate(item), false))
	await _click(panel.confirm_button)
	check(not panel.confirm_layer.visible, "確定 → 確認視窗關閉")
	check(bool(panel.last_result.get(Smith.KEY_DESTROYED, false)), "精煉失敗、碎裂")
	check(GearLoadout.find(account, _uids["greatsword"]).is_empty(), "雙手劍從倉庫消失")
	check_equal(CardSockets.socketed_count(account, RAVAGER), 0, "焚村戰鬼卡不再鑲著")
	check_equal(CardSockets.count(account, RAVAGER), 1, "焚村戰鬼卡退回收藏")
	check(
		panel.message_label.text.contains(tr("UI_SMITH_FAIL_CARDS") % CardText.name_of(RAVAGER)),
		"訊息說明卡片已退回收藏"
	)
	check_equal(
		GearLoadout.uid_in(Session.character, GearSlots.WEAPON), _uids["starter_sword"], "改穿初始長劍"
	)
	_expected_silver -= silver_cost
	check_equal(int(account["silver"]), _expected_silver, "失敗也扣碎銀")
	check_equal(Trader.ore_count(account, THUNDER_ORE), 1, "失敗也扣雷紋巨人礦")
	check_equal(panel.selected_uid, 0, "碎掉後沒有選取")
	check(panel.refine_button.disabled, "精煉停用")
	check(panel.feedback_label.visible, "失敗演出")
	check(panel.message_label.text.contains(tr("UI_SMITH_FAIL_REEQUIPPED")), "訊息說明改穿初始武器")
	check_equal(panel.gear_tiles.size(), 0, "武器頁沒有東西了")
	await wait_seconds(0.25)
	await screenshot("04_refine_failed")


func _saved() -> void:
	var panel: SmithPanel = _panel()
	await wait_seconds(1.8)
	await tap_action(&"pause")
	await wait_frames(SETTLE_FRAMES)
	check(not panel.visible, "Esc 關閉鐵匠視窗")
	check(not _hub.hud.menu.visible, "Esc 只關視窗")
	var repo: SaveRepository = SaveRepository.new(SAVE_ROOT, GameData.get_balance_section("save"))
	var account: Dictionary = repo.load_account()
	check(GearLoadout.find(account, _uids["greatsword"]).is_empty(), "帳號檔：雙手劍已消失")
	check_equal(GearItem.refine(GearLoadout.find(account, _uids["helm"])), 1, "帳號檔：鐵盔 +1")
	check_equal(CardSockets.socketed_count(account, RAVAGER), 0, "帳號檔：焚村戰鬼卡不再鑲著")
	check_equal(CardSockets.count(account, RAVAGER), 1, "帳號檔：焚村戰鬼卡在收藏裡")
	check_equal(int(account["silver"]), _expected_silver, "帳號檔：碎銀")
	check_equal(Trader.ore_count(account, THUNDER_ORE), 1, "帳號檔：雷紋巨人礦")
	var saved: Dictionary = repo.load_character(_character_id)
	check_equal(GearLoadout.uid_in(saved, GearSlots.WEAPON), _uids["starter_sword"], "角色檔：穿著初始長劍")


## 第一次擲 rate 的結果是 want 的種子。
static func _seed_for(rate: float, want: bool) -> int:
	for seed_value: int in range(1, 10000):
		if Rng.new(seed_value).chance(rate) == want:
			return seed_value
	return 1


func _click(control: Control, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	await click(control.get_global_rect().get_center(), button)
	await wait_frames(2)
