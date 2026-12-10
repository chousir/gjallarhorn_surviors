extends AutoTestScenario
## trader_sell（S1.10-02～04、SX-11）：侏儒行商的販賣與購買。
## 1. 兩個測試角色：劍士「芙蕾雅行商」（進入時補發初始裝備）與魔法師「洛基」（穿著一件臂環）。倉庫放掉落：
##    T1 普通鐵盔、T1 優良鐵靴、T2 史詩護符（鑲一張食腐渡鴉卡）、T2 稀有長劍、洛基穿著的 T1 優良臂環。
##    收藏：食腐渡鴉 ×3、焚村戰鬼 ×1。帳號碎銀 30、盟約印記 0、已通關灰燼邊疆。
## 2. 站到行商前 Space → 販賣頁：8 類 + 全部；初始裝備（穿著中）與洛基的臂環鎖定；標題下是通關灰燼邊疆
##    後的台詞（SX-43）。
## 3. 標記：點鐵盔、點渡鴉卡三下（3 張）再右鍵一下（2 張）、點鎖定的初始長劍（不會標記）→ 截圖。
## 4. 一鍵標記低於稀有（鐵靴），再點護符 → 販賣 → 確認視窗列出會卸下放回收藏的渡鴉卡 → 截圖。
## 5. 確定 → 碎銀與印記加上、三件裝備從倉庫移除、渡鴉卡收藏 3 − 2 + 1 = 2、左上的碎銀更新 → 截圖。
## 6. 補 1000 碎銀 → 購買頁：只列 T1、T2（T3、T4 不賣）；粗鍛灰燼礦 ×1、×10；深淵赤鐵礦每天限購 1 個
##    （×10 停用，買 1 個之後停用、寫出今天還能買 0 個）→ 截圖。
## 7. Esc 關閉 → 帳號檔已存（碎銀、印記、礦石、當天的購買紀錄、倉庫、收藏）。
## 存檔放在 user://autotest_save/trader_sell，每次先清空。

## 購買頁之前補的碎銀（買得起 T1 ×11 與一個 T2）。
const BUY_SILVER: int = 1000
const SAVE_ROOT: String = "user://autotest_save/trader_sell"
const SETTLE_FRAMES: int = 3
const NAME: String = "芙蕾雅行商"
const OTHER_NAME: String = "洛基"
const RAVEN: String = "card_mob_raven"
const RAVAGER: String = "card_mini_pyre_ravager"
const START_SILVER: int = 30

var _hub: Hub
var _catalog: GearCatalog
var _uids: Dictionary[String, int] = {}
var _expected_silver: int = 0
var _expected_marks: int = 0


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
	await _open_trader()
	await _mark_items()
	await _confirm()
	await _sold()
	await _buy_ores()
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
	var account: Dictionary = SaveManager.account()
	var generator: GearGenerator = GearGenerator.new(_catalog)
	var drop_list: Array[Dictionary] = []
	var names: Array[String] = []
	for spec: Array in [
		["helm", "eq_iron_helm", 1, GearItem.QUALITY_COMMON, "swordsman", 31],
		["boots", "eq_iron_boots", 1, GearItem.QUALITY_UNCOMMON, "swordsman", 32],
		["amulet", "eq_amulet", 2, GearItem.QUALITY_EPIC, "swordsman", 33],
		["sword", "eq_broadsword", 2, GearItem.QUALITY_RARE, "swordsman", 34],
		["ring", "eq_arm_ring", 1, GearItem.QUALITY_UNCOMMON, "mage", 35],
	]:
		var item: Dictionary = generator.generate(
			str(spec[1]), int(spec[2]), int(spec[3]), str(spec[4]), Rng.new(int(spec[5]))
		)
		drop_list.append({GearDrops.KEY_KIND: GearDrops.KIND_GEAR, GearDrops.KEY_ITEM: item})
		names.append(str(spec[0]))
	for card: String in [RAVEN, RAVEN, RAVEN, RAVEN, RAVAGER]:
		drop_list.append({GearDrops.KEY_KIND: GearDrops.KIND_CARD, GearDrops.KEY_CARD: card})
	var stored: Array = GearDrops.deposit(account, drop_list)[GearDrops.KEY_GEAR_LIST]
	for i: int in names.size():
		_uids[names[i]] = int((stored[i] as Dictionary)[GearItem.KEY_UID])
	# 護符鑲一張渡鴉卡（收藏 4 → 3）。
	check_equal(
		CardSockets.insert(account, GearLoadout.find(account, _uids["amulet"]), 0, RAVEN, _catalog),
		CardSockets.OK,
		"護符鑲上渡鴉卡"
	)
	GearLoadout.grant_starter_gear(account, other, GameData.get_class_data("mage"), generator)
	check_equal(
		GearLoadout.equip(account, other, _uids["ring"], _catalog), GearLoadout.OK, "洛基穿上臂環"
	)
	check(repo.save_character(other), "存洛基的角色檔")
	check(repo.save_character(created), "存測試角色")
	account["silver"] = START_SILVER
	account["marks"] = 0
	account["cleared_maps"] = ["map_ashen_marches"]
	Session.select_character(created)
	_uids["starter_sword"] = GearLoadout.uid_in(created, "weapon")
	check(SaveManager.save_account(), "存帳號檔")
	check_equal(CardSockets.count(account, RAVEN), 3, "渡鴉卡收藏 3")
	return true


func _panel() -> TraderPanel:
	return _hub.hud.trader


func _open_trader() -> void:
	var trader: int = _hub.layout.npc_index("npc_trader")
	_hub.motor.position = _hub.layout.npc_front(trader, 1.4)
	await wait_frames(SETTLE_FRAMES)
	check_equal(_hub.reach_index, trader, "站到行商前面")
	await tap_action(&"interact")
	await wait_frames(SETTLE_FRAMES)
	var panel: TraderPanel = _panel()
	if not check(panel.visible, "Space → 行商視窗"):
		return
	check(_hub.hud.is_modal(), "行商視窗開著時是 modal")
	check_equal(panel.current_page, TraderPanel.PAGE_SELL, "預設在販賣頁")
	check_equal(panel.category_buttons.size(), 9, "全部 + 8 類（S1.10-02）")
	check(panel.category_buttons[Trader.CATEGORY_CARD].text.ends_with(" 4"), "卡片 4 張")
	check(panel.category_buttons[GearSlots.SHIELD].text.ends_with(" 0"), "盾牌 0（初始盾牌鎖定）")
	for key: String in ["helm", "boots", "amulet", "sword", "ring", "starter_sword"]:
		check(panel.gear_tiles.has(_uids[key]), "列出 %s" % key)
	check(
		panel.gear_tiles[_uids["starter_sword"]].text.contains(tr("UI_TRADER_LOCK_WORN")),
		"穿著中的初始長劍鎖定"
	)
	check(
		panel.gear_tiles[_uids["ring"]].text.contains(
			tr("UI_TRADER_LOCK_WORN_BY_OTHER") % OTHER_NAME
		),
		"洛基穿著的臂環鎖定"
	)
	check(
		panel.gear_tiles[_uids["amulet"]].text.contains(tr("UI_TRADER_TILE_SOCKETED") % 1),
		"護符的格子標示鑲著 1 張卡"
	)
	check(panel.sell_button.disabled, "沒有標記時販賣停用")
	check(panel.line_label.visible, "標題下有台詞")
	check_equal(panel.line_label.text, tr("NPC_TRADER_LINE_ASHEN"), "通關灰燼邊疆後：行商的台詞")
	await wait_seconds(0.2)
	await screenshot("01_trader_open")


func _mark_items() -> void:
	var panel: TraderPanel = _panel()
	await _click(panel.gear_tiles[_uids["helm"]])
	check(panel.selection.is_gear_marked(_uids["helm"]), "點鐵盔 → 標記")
	for i: int in 3:
		await _click(panel.card_tiles[RAVEN])
	check_equal(panel.selection.card_count(RAVEN), 3, "渡鴉卡點三下 = 3 張")
	await _click(panel.card_tiles[RAVEN], MOUSE_BUTTON_RIGHT)
	check_equal(panel.selection.card_count(RAVEN), 2, "右鍵減一張 = 2 張")
	await _click(panel.gear_tiles[_uids["starter_sword"]])
	check(not panel.selection.is_gear_marked(_uids["starter_sword"]), "鎖定的初始長劍不會標記")
	await _click(panel.gear_tiles[_uids["ring"]])
	check(not panel.selection.is_gear_marked(_uids["ring"]), "洛基的臂環不會標記")
	var trader: Trader = _hub.trader
	var account: Dictionary = SaveManager.account()
	var helm: Dictionary = GearLoadout.find(account, _uids["helm"])
	var silver: int = trader.gear_silver(helm) + trader.card_silver(RAVEN) * 2
	var marks: int = trader.gear_marks(helm) + trader.card_marks(RAVEN) * 2
	check_equal(panel.total_label.text, tr("UI_TRADER_TOTAL") % [1, 2, silver, marks], "預計取得的碎銀與印記")
	check(not panel.sell_button.disabled, "有標記時販賣可以按")
	check(panel.card_tiles[RAVEN].text.contains(tr("UI_TRADER_CARD_COUNT") % [3, 2]), "卡片格顯示 2／3")
	await wait_seconds(0.2)
	await screenshot("02_marked")


func _confirm() -> void:
	var panel: TraderPanel = _panel()
	panel.below_option.select(1)
	await _click(panel.mark_below_button)
	check(panel.selection.is_gear_marked(_uids["boots"]), "一鍵標記低於稀有：優良鐵靴")
	check(not panel.selection.is_gear_marked(_uids["sword"]), "稀有長劍不標記")
	await _click(panel.gear_tiles[_uids["amulet"]])
	check(panel.selection.is_gear_marked(_uids["amulet"]), "點護符 → 標記")
	var trader: Trader = _hub.trader
	var account: Dictionary = SaveManager.account()
	var summary: Dictionary = trader.totals(panel.selection, account, Session.character, {})
	_expected_silver = START_SILVER + int(summary[Trader.KEY_SILVER])
	_expected_marks = int(summary[Trader.KEY_MARKS])
	check_equal(summary[Trader.KEY_GEAR_COUNT], 3, "裝備 3 件")
	await _click(panel.sell_button)
	check(panel.confirm_layer.visible, "販賣 → 確認視窗")
	check(panel.confirm_label.text.contains(CardText.name_of(RAVEN) + " ×1"), "確認視窗列出會放回收藏的渡鴉卡")
	check(GearLoadout.find(account, _uids["amulet"]).size() > 0, "確認前還沒賣")
	await wait_seconds(0.2)
	await screenshot("03_confirm")


func _sold() -> void:
	var panel: TraderPanel = _panel()
	await _click(panel.confirm_button)
	check(not panel.confirm_layer.visible, "確定 → 確認視窗關閉")
	var account: Dictionary = SaveManager.account()
	check_equal(int(account["silver"]), _expected_silver, "碎銀加上")
	check_equal(int(account["marks"]), _expected_marks, "盟約印記加上")
	for key: String in ["helm", "boots", "amulet"]:
		check(GearLoadout.find(account, _uids[key]).is_empty(), "%s 從倉庫移除" % key)
	check(not GearLoadout.find(account, _uids["sword"]).is_empty(), "長劍還在")
	check_equal(CardSockets.count(account, RAVEN), 2, "渡鴉卡：3 − 2 + 卸下的 1 = 2")
	check_equal(CardSockets.count(account, RAVAGER), 1, "焚村戰鬼卡沒賣")
	check(_hub.hud.currency_label.text.contains(str(_expected_silver)), "左上的碎銀更新")
	check(panel.selection.is_empty(), "成交後清空標記")
	await wait_seconds(0.2)
	await screenshot("04_sold")


func _buy_ores() -> void:
	var panel: TraderPanel = _panel()
	var account: Dictionary = SaveManager.account()
	# 賣完的碎銀買不起 T2，先補一些（購買頁切過去時會重新整理）。
	account["silver"] = int(account["silver"]) + BUY_SILVER
	await _click(panel.page_buttons[TraderPanel.PAGE_BUY])
	check(panel.buy_page.visible and not panel.sell_page.visible, "購買頁")
	var trader: Trader = _hub.trader
	check_equal(panel.buy_buttons.size(), trader.ore_ids(true).size() * 2, "只列行商有賣的礦石")
	for ore_id: String in trader.ore_ids():
		check_equal(
			panel.buy_buttons.has(ore_id + ":1"),
			OreSale.is_for_sale(trader.ore(ore_id)),
			"%s 列不列" % ore_id
		)
	var ore_id: String = trader.ore_ids(true)[0]
	await _click(panel.buy_buttons[ore_id + ":1"])
	check_equal(Trader.ore_count(account, ore_id), 1, "買 1 個")
	await _click(panel.buy_buttons[ore_id + ":bulk"])
	check_equal(Trader.ore_count(account, ore_id), 1 + trader.bulk_count(), "買 10 個")
	var limited: String = "ore_star_iron"
	check_equal(OreSale.daily_limit(trader.ore(limited)), 1, "深淵赤鐵礦每天 1 個")
	check(panel.buy_buttons[limited + ":bulk"].disabled, "限購的 ×10 停用")
	check(
		panel.ore_desc_labels[limited].text.contains(tr("UI_TRADER_ORE_DAILY") % [1, 1]),
		"寫出今天還能買 1 個"
	)
	await _click(panel.buy_buttons[limited + ":1"])
	check_equal(Trader.ore_count(account, limited), 1, "買到深淵赤鐵礦")
	check(panel.buy_buttons[limited + ":1"].disabled, "今天買完了：停用")
	check(
		panel.ore_desc_labels[limited].text.contains(tr("UI_TRADER_ORE_DAILY") % [1, 0]),
		"寫出今天還能買 0 個"
	)
	check_equal(trader.buy(account, limited, 1), Trader.DENY_DAILY, "同一天再買被擋")
	_expected_silver = int(account["silver"])
	await wait_seconds(0.2)
	await screenshot("05_buy")


func _saved() -> void:
	var panel: TraderPanel = _panel()
	await tap_action(&"pause")
	await wait_frames(SETTLE_FRAMES)
	check(not panel.visible, "Esc 關閉行商視窗")
	check(not _hub.hud.menu.visible, "Esc 只關視窗")
	var repo: SaveRepository = SaveRepository.new(SAVE_ROOT, GameData.get_balance_section("save"))
	var account: Dictionary = repo.load_account()
	var trader: Trader = _hub.trader
	check_equal(int(account["silver"]), _expected_silver, "帳號檔：碎銀")
	check_equal(int(account["marks"]), _expected_marks, "帳號檔：盟約印記")
	check_equal(Trader.ore_count(account, trader.ore_ids(true)[0]), 11, "帳號檔：T1 礦石")
	check_equal(OreSale.bought_on(account, "ore_star_iron", OreSale.today()), 1, "帳號檔：今天買了 1 個 T2")
	check(GearLoadout.find(account, _uids["amulet"]).is_empty(), "帳號檔：護符已賣")
	check_equal(int(account["cards"].get(RAVEN, 0)), 2, "帳號檔：渡鴉卡 2")


func _click(control: Control, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	await click(control.get_global_rect().get_center(), button)
	await wait_frames(2)
