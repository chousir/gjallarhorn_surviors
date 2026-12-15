class_name CharacterPanel
extends Control
## 角色面板（SV-13）：主城按 C 開啟。上方是分頁（裝備、背包、卡片、寵物、狀態、職業）；
## 裝備、背包（EquipmentPage、BagPage）、卡片（CardsPage）、寵物（PetsPage）、
## 狀態頁與職業頁（天賦，TalentPage）都已開放。
##
## 裝備與背包：穿上、卸下、清掉「新取得」直接改帳號檔（倉庫）與角色檔（equipped），發 gear_changed
## （Hub 存檔）；卡片的鑲嵌與卸除改帳號檔（收藏與裝備實例），同樣發 gear_changed。狀態頁的衍生數值含
## 穿著的裝備與上面的卡片。
##
## 狀態頁：
## - 左欄：Base／Job 等級與經驗條、剩餘素質點、六項素質的配點（「＋ 消耗 n 點」、退回、取消配點、
##   確定配點）。素質點來自 Base 升級（角色檔的 unspent_points）；下限是已存檔的值（AttributeAllocation）。
##   「重置素質」（AttributeReset）：跳確認視窗（ConfirmDialog），確定後素質回到初始值、返還點數、
##   扣帳號的碎銀，發 attributes_reset；有沒確定的配點、沒有可重置的、碎銀不夠時停用，原因寫在按鈕旁。
## - 右欄：衍生數值總覽（CharacterSheet.derived），配點還沒確定時顯示「目前 → 配點後」。
## 「確定配點」把結果寫回角色檔並發 committed 訊號（存檔由 Hub 負責）；沒確定就關閉 = 取消。
## 蓋住整個畫面（半透明黑底擋住滑鼠）；Esc 由 Hub 轉交 close()。
## 面板固定 PANEL_SIZE，六個分頁一樣大；裝備、寵物、狀態、天賦頁包在 ScrollContainer 裡（滾輪與捲軸），
## 背包與卡片頁本身就有捲動的欄位，撐滿高度。

signal committed
## 穿脫裝備、清掉「新取得」、鑲嵌或卸除卡片之後：Hub 存帳號檔與角色檔。
signal gear_changed
## 天賦確定或重置（重置會扣帳號的碎銀）：Hub 存角色檔與帳號檔。
signal talents_changed
## 素質重置（扣帳號的碎銀）：Hub 存角色檔與帳號檔。
signal attributes_reset

const TAB_EQUIPMENT: String = "equipment"
const TAB_BAG: String = "bag"
const TAB_CARDS: String = "cards"
const TAB_PETS: String = "pets"
const TAB_STATUS: String = "status"
const TAB_JOB: String = "job"
## 分頁順序（SV-13）。
const TABS: Array[String] = [TAB_EQUIPMENT, TAB_BAG, TAB_CARDS, TAB_PETS, TAB_STATUS, TAB_JOB]
## 已開放的分頁（其他顯示 UI_CHARPANEL_<分頁>_SOON）。
const OPEN_TABS: Array[String] = [TAB_EQUIPMENT, TAB_BAG, TAB_CARDS, TAB_PETS, TAB_STATUS, TAB_JOB]
## 衍生數值中以百分比顯示的列（值是比例，顯示時 × 100）。
const PERCENT_IDS: Array[String] = [
	"cooldown", "cast_single", "cast_area", "crit_rate", "double_cast", "evasion", "def", "heal"
]
## 面板的大小（1920×1080 設計座標；六個分頁相同）。
const PANEL_SIZE: Vector2 = Vector2(1840.0, 1000.0)
const LEFT_WIDTH: float = 940.0
const TITLE_FONT_SIZE: int = 38
const TAB_FONT_SIZE: int = 26
const HEADER_FONT_SIZE: int = 28
const ROW_FONT_SIZE: int = 26
const DERIVED_FONT_SIZE: int = 24
const NOTE_FONT_SIZE: int = 20
const ATTRIBUTE_NAME_WIDTH: float = 80.0
const ATTRIBUTE_VALUE_WIDTH: float = 110.0
const MINUS_SIZE: Vector2 = Vector2(56.0, 48.0)
const PLUS_SIZE: Vector2 = Vector2(210.0, 48.0)
const DERIVED_NAME_WIDTH: float = 260.0
const DERIVED_VALUE_WIDTH: float = 170.0
const LEVEL_LABEL_WIDTH: float = 420.0
const XP_BAR_SIZE: Vector2 = Vector2(420.0, 18.0)
const DIM_COLOR: Color = Color(0.0, 0.0, 0.0, 0.55)
const NOTE_COLOR: Color = Color(0.65, 0.66, 0.7)
const PENDING_COLOR: Color = Color(0.45, 0.85, 0.45)
const XP_COLOR: Color = Color(0.95, 0.75, 0.3)
const XP_BACKGROUND: Color = Color(0.08, 0.08, 0.1)
const DENY_COLOR: Color = Color(0.9, 0.4, 0.35)
## 「重置素質」停用的原因：還有沒確定的配點（翻譯表的 ID）。
const DENY_ATTR_PENDING: String = "UI_ATTR_RESET_DENY_PENDING"

## 目前的角色（角色檔的內容；確定配點、穿脫裝備時直接修改）。
var character: Dictionary = {}
## 帳號檔（倉庫在這裡；穿脫裝備、清掉「新取得」時直接修改）與別的角色穿著中的 uid → 角色名。
var account: Dictionary = {}
var worn_by_others: Dictionary = {}
var catalog: GearCatalog
var equipment_page: EquipmentPage
var bag_page: BagPage
var cards_page: CardsPage
var pets_page: PetsPage
var talent_page: TalentPage
## 目前的分頁。
var current_tab: String = TAB_STATUS
## 配點中的狀態（下限 = 已存檔的值）。
var allocation: AttributeAllocation
## 分頁 ID → 按鈕。
var tab_buttons: Dictionary[String, Button] = {}
var title_label: Label
var status_page: Control
## 佔位頁（其他分頁共用）與它的文字。
var placeholder_page: Control
var placeholder_label: Label
var base_label: Label
var base_xp_bar: ProgressBar
var job_label: Label
var job_xp_bar: ProgressBar
var points_label: Label
## 素質 ID（字串）→ 元件。
var value_labels: Dictionary[String, Label] = {}
var plus_buttons: Dictionary[String, Button] = {}
var minus_buttons: Dictionary[String, Button] = {}
## 素質 ID（字串）→ 效果說明；素質曲線不是 linear 時前面加上「有效 n」（SX-26）。
var effect_labels: Dictionary[String, Label] = {}
## 衍生數值 ID → 目前值、配點後的值。
var derived_labels: Dictionary[String, Label] = {}
var pending_labels: Dictionary[String, Label] = {}
## 「種族與屬性」：非零的對種族／階級／屬性的傷害加成與抗性，一行一項（CharacterSheet.affinity_rows）。
var affinity_label: Label
var reset_button: Button
var confirm_button: Button
## 「重置素質」按鈕、停用的原因；確認視窗（素質與天賦的重置共用）。
var attr_reset_button: Button
var attr_reset_note: Label
var reset_dialog: ConfirmDialog
var close_button: Button
## 面板本體（固定大小；測試比較各分頁的尺寸用）。
var panel_box: PanelContainer
## 分頁的頁面 → 實際放進版面的容器（包了 ScrollContainer 的是捲動容器，否則是頁面本身）。
var page_holders: Dictionary[Control, Control] = {}

var _class_data: Dictionary = {}
var _attributes_config: Dictionary = {}
var _level_config: Dictionary = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_attributes_config = GameData.get_balance_section("attributes")
	_level_config = GameData.get_balance_section("character_level")
	var dim: ColorRect = ColorRect.new()
	dim.color = DIM_COLOR
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var panel: PanelContainer = PanelContainer.new()
	panel_box = panel
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.custom_minimum_size = PANEL_SIZE
	# 不透明：3D 名牌（不做深度測試）會透出來。
	panel.add_theme_stylebox_override("panel", FrontTheme.panel_box(true))
	add_child(panel)
	var margin: MarginContainer = MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 28)
	panel.add_child(margin)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 16)
	margin.add_child(column)
	var header: HBoxContainer = HBoxContainer.new()
	column.add_child(header)
	title_label = _label(header, TITLE_FONT_SIZE)
	title_label.add_theme_color_override("font_color", FrontTheme.GOLD_COLOR)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	close_button = _button(header, "UI_CHARPANEL_CLOSE", close)
	close_button.custom_minimum_size = Vector2(200.0, 54.0)
	_build_tabs(column)
	# 各頁放在同一個 VBox：隱藏的那一頁不佔空間，顯示的那一頁撐滿剩下的高度。
	var pages: VBoxContainer = VBoxContainer.new()
	pages.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(pages)
	status_page = _build_status_page()
	_add_scrolled(pages, status_page)
	catalog = GearCatalog.from_game_data()
	equipment_page = EquipmentPage.new()
	equipment_page.catalog = catalog
	equipment_page.unequip_requested.connect(_on_unequip_requested)
	equipment_page.equip_requested.connect(_on_equip_requested)
	equipment_page.candidate_seen.connect(_on_bag_item_selected)
	equipment_page.cards_changed.connect(_on_cards_changed)
	_add_scrolled(pages, equipment_page)
	bag_page = BagPage.new()
	bag_page.catalog = catalog
	bag_page.item_selected.connect(_on_bag_item_selected)
	_add_filled(pages, bag_page)
	cards_page = CardsPage.new()
	cards_page.catalog = catalog
	_add_filled(pages, cards_page)
	pets_page = PetsPage.new()
	pets_page.pet_changed.connect(_on_cards_changed)
	_add_scrolled(pages, pets_page)
	talent_page = TalentPage.new()
	talent_page.talents_changed.connect(_on_talents_changed)
	_add_scrolled(pages, talent_page)
	placeholder_page = _build_placeholder_page()
	_add_filled(pages, placeholder_page)
	reset_dialog = ConfirmDialog.new()
	add_child(reset_dialog)
	talent_page.confirm_dialog = reset_dialog


## 以 target（角色檔的內容）打開，預設在「狀態」頁。gear_account：帳號檔（倉庫）；worn：別的角色
## 穿著中的 uid → 角色名（Session.worn_by_others）。
func open(target: Dictionary, gear_account: Dictionary = {}, worn: Dictionary = {}) -> void:
	character = target
	account = gear_account
	worn_by_others = worn
	equipment_page.account = account
	equipment_page.character = character
	equipment_page.worn_by_others = worn_by_others
	equipment_page.selected_slot = GearSlots.WEAPON
	equipment_page.candidate_uid = 0
	bag_page.account = account
	bag_page.character = character
	bag_page.worn_by_others = worn_by_others
	bag_page.selected_uid = 0
	bag_page.filter_slot = GearBag.FILTER_ALL
	cards_page.account = account
	cards_page.character = character
	cards_page.worn_by_others = worn_by_others
	cards_page.selected_card = ""
	cards_page.filter_slot = CardsPage.FILTER_ALL
	pets_page.account = account
	pets_page.character = character
	_class_data = GameData.get_class_data(str(character.get(CharacterSheet.KEY_CLASS_ID, "")))
	equipment_page.class_data = _class_data
	allocation = CharacterSheet.allocation_of(character, _attributes_config)
	var gear_stats: CharacterStats = _worn_stats()
	talent_page.open(character, account, gear_stats.weapon_class, gear_stats.has_shield)
	var display_name: String = str(character.get("name", ""))
	title_label.text = (
		tr("UI_CHARPANEL_TITLE")
		% [
			display_name if not display_name.is_empty() else tr("UI_HUD_DEFAULT_NAME"),
			_class_title(),
		]
	)
	reset_dialog.close()
	select_tab(TAB_STATUS)
	refresh()
	visible = true


## 職業與階段，例如「劍士（1 轉）」；2 轉的角色用 2 轉職業的名稱。
func _class_title() -> String:
	var class_id: String = str(character.get(CharacterSheet.KEY_CLASS_ID, ""))
	var tier: int = JobTier.of(character)
	var promotion: Dictionary = GameData.get_promotion(class_id)
	if tier >= JobTier.SECOND and not promotion.is_empty():
		class_id = str(promotion["id"])
	return tr("UI_CHARPANEL_CLASS_TIER") % [tr(CharacterSelect.class_name_key(class_id)), tier]


## 目前穿著的裝備算出的數值（天賦頁的武器限制用：裝備頁換了武器之後切到天賦頁要跟著變）。
func _worn_stats() -> CharacterStats:
	return CharacterSheet.stats_of(character, _class_data, GameData.balance, account, catalog)


## 關閉（沒確定的配點取消）；確認視窗開著時只關確認視窗。
func close() -> void:
	if reset_dialog.visible:
		reset_dialog.close()
		return
	visible = false


## 切換分頁。
func select_tab(tab: String) -> void:
	if not TABS.has(tab):
		return
	current_tab = tab
	for id: String in tab_buttons:
		tab_buttons[id].set_pressed_no_signal(id == tab)
	status_page.visible = tab == TAB_STATUS
	equipment_page.visible = tab == TAB_EQUIPMENT
	bag_page.visible = tab == TAB_BAG
	cards_page.visible = tab == TAB_CARDS
	pets_page.visible = tab == TAB_PETS
	# 還沒有天賦資料的職業：天賦頁顯示佔位說明（兩個職業都有資料後只是保險）。
	var page_open: bool = OPEN_TABS.has(tab) and not (tab == TAB_JOB and not talent_page.has_tree())
	talent_page.visible = tab == TAB_JOB and page_open
	placeholder_page.visible = not page_open
	for page: Control in page_holders:
		page_holders[page].visible = page.visible
	if not page_open:
		placeholder_label.text = tr("UI_CHARPANEL_%s_SOON" % tab.to_upper())
	if tab == TAB_EQUIPMENT:
		equipment_page.refresh()
	elif tab == TAB_BAG:
		bag_page.refresh()
	elif tab == TAB_CARDS:
		cards_page.refresh()
	elif tab == TAB_PETS:
		pets_page.refresh()
	elif tab == TAB_JOB:
		var gear_stats: CharacterStats = _worn_stats()
		talent_page.set_weapon(gear_stats.weapon_class, gear_stats.has_shield)
	elif tab == TAB_STATUS:
		refresh()


## 穿上背包裡的裝備（equip_slot：指定的裝備欄，空字串 = 依規則）。回傳 GearLoadout.OK 或 DENY_*。
func equip_item(uid: int, equip_slot: String = "") -> String:
	var reason: String = GearLoadout.equip(
		account, character, uid, catalog, worn_by_others, equip_slot
	)
	if reason == GearLoadout.OK:
		_after_gear_change()
	return reason


## 卸下一欄（回到背包）；回傳是否有改變。
func unequip_slot(equip_slot: String) -> bool:
	if not GearLoadout.unequip(character, equip_slot):
		return false
	_after_gear_change()
	return true


func raise_attribute(attribute: String) -> void:
	allocation.raise(attribute)
	refresh()


func lower_attribute(attribute: String) -> void:
	allocation.lower(attribute)
	refresh()


## 退回這次還沒確定的配點。
func reset() -> void:
	allocation.reset()
	refresh()


## 確定配點：寫回角色檔並發 committed（Hub 存檔）。沒有任何變動時不做事、回傳 false。
func confirm() -> bool:
	if allocation.spent() == 0:
		return false
	CharacterSheet.commit(character, allocation)
	allocation = CharacterSheet.allocation_of(character, _attributes_config)
	refresh()
	committed.emit()
	return true


## 「重置素質」：可以重置時打開確認視窗。回傳 AttributeReset.OK 或停用的原因。
func request_attribute_reset() -> String:
	var reason: String = _attribute_reset_reason()
	if reason == AttributeReset.OK:
		var cost: int = AttributeReset.cost(character, _attributes_config)
		var silver: int = int(account.get(AttributeReset.KEY_SILVER, 0))
		(
			reset_dialog
			. open(
				tr("UI_ATTR_RESET_TITLE"),
				(
					tr("UI_ATTR_RESET_BODY")
					% [
						int(_attributes_config.get("initial_value", 1)),
						AttributeReset.refund(character, _attributes_config),
						cost,
						silver,
					]
				),
				tr("UI_ATTR_RESET_OK"),
				_on_attribute_reset_confirmed,
				silver >= cost
			)
		)
	return reason


## 確認視窗按下「確定重置」：重置並發 attributes_reset。回傳 AttributeReset.OK 或原因。
func confirm_attribute_reset() -> String:
	reset_dialog.close()
	if has_pending():
		return DENY_ATTR_PENDING
	var reason: String = AttributeReset.apply(character, account, _attributes_config)
	if reason == AttributeReset.OK:
		allocation = CharacterSheet.allocation_of(character, _attributes_config)
		attributes_reset.emit()
	refresh()
	return reason


## 「重置素質」停用的原因（OK = 可以按）。
func _attribute_reset_reason() -> String:
	if has_pending():
		return DENY_ATTR_PENDING
	return AttributeReset.check(character, account, _attributes_config)


## 是否有還沒確定的配點。
func has_pending() -> bool:
	return allocation != null and allocation.spent() > 0


## 衍生數值的顯示文字（UI_STAT_<ID>_VALUE 的格式；百分比類 × 100）。
static func format_derived(id: String, value: float) -> String:
	var shown: float = value * 100.0 if PERCENT_IDS.has(id) else value
	return TranslationServer.translate("UI_STAT_%s_VALUE" % id.to_upper()) % shown


## 把角色檔與配點狀態寫到畫面上。
func refresh() -> void:
	if allocation == null:
		return
	_refresh_levels()
	points_label.text = tr("UI_CHARPANEL_POINTS") % allocation.remaining
	var saved: Dictionary = CharacterSheet.attributes_of(character, _attributes_config)
	for attribute: String in plus_buttons:
		var value: int = allocation.values[attribute]
		var added: int = value - int(saved[attribute])
		value_labels[attribute].text = str(value) if added == 0 else "%d (+%d)" % [value, added]
		value_labels[attribute].add_theme_color_override(
			"font_color", PENDING_COLOR if added > 0 else FrontTheme.FONT_COLOR
		)
		plus_buttons[attribute].text = (
			tr("UI_CREATE_ATTR_MAXED")
			if allocation.is_maxed(attribute)
			else tr("UI_CREATE_ATTR_COST") % allocation.raise_cost(attribute)
		)
		plus_buttons[attribute].disabled = not allocation.can_raise(attribute)
		minus_buttons[attribute].disabled = not allocation.can_lower(attribute)
	reset_button.disabled = not has_pending()
	confirm_button.disabled = not has_pending()
	var reason: String = _attribute_reset_reason()
	attr_reset_button.text = (
		tr("UI_ATTR_RESET_BUTTON") % AttributeReset.cost(character, _attributes_config)
	)
	attr_reset_button.disabled = reason != AttributeReset.OK
	attr_reset_note.text = tr(reason) if reason != AttributeReset.OK else ""
	_refresh_derived()


func _refresh_levels() -> void:
	var base_level: int = int(character.get(CharacterSheet.KEY_BASE_LEVEL, 1))
	var job_level: int = int(character.get("job_level", 0))
	base_label.text = _level_text(
		"UI_CHARPANEL_BASE",
		base_level,
		int(character.get("base_xp", 0)),
		CharacterProgress.base_xp_to_next(base_level, _level_config),
		int(_level_config.get("base_max_level", 1))
	)
	_fill_bar(
		base_xp_bar,
		int(character.get("base_xp", 0)),
		CharacterProgress.base_xp_to_next(base_level, _level_config),
		base_level >= int(_level_config.get("base_max_level", 1))
	)
	job_label.text = _level_text(
		"UI_CHARPANEL_JOB",
		job_level,
		int(character.get("job_xp", 0)),
		CharacterProgress.job_xp_to_next(job_level, _level_config),
		int(_level_config.get("job_max_level", 0))
	)
	_fill_bar(
		job_xp_bar,
		int(character.get("job_xp", 0)),
		CharacterProgress.job_xp_to_next(job_level, _level_config),
		job_level >= int(_level_config.get("job_max_level", 0))
	)


## 「Base Lv.3　經驗 120／480」；到上限時「Base Lv.99　已達上限」。
func _level_text(key: String, level: int, xp: int, to_next: int, max_level: int) -> String:
	if level >= max_level:
		return tr(key) % level + "　" + tr("UI_CHARPANEL_MAX_LEVEL")
	return tr(key) % level + "　" + tr("UI_CHARPANEL_XP") % [xp, to_next]


static func _fill_bar(bar: ProgressBar, xp: int, to_next: int, maxed: bool) -> void:
	bar.value = 1.0 if maxed or to_next <= 0 else clampf(float(xp) / float(to_next), 0.0, 1.0)


func _refresh_derived() -> void:
	var balance: Dictionary = GameData.balance
	var base_level: int = int(character.get(CharacterSheet.KEY_BASE_LEVEL, 1))
	var now: Array[Dictionary] = CharacterSheet.derived(_derived_stats(), base_level, balance)
	var pending: CharacterStats = _derived_stats()
	CharacterSheet.set_attributes(pending.block, allocation.to_dictionary())
	var after: Array[Dictionary] = CharacterSheet.derived(pending, base_level, balance)
	for i: int in now.size():
		var id: String = str(now[i][CharacterSheet.KEY_ID])
		var current_text: String = format_derived(id, float(now[i][CharacterSheet.KEY_VALUE]))
		var after_text: String = format_derived(id, float(after[i][CharacterSheet.KEY_VALUE]))
		derived_labels[id].text = current_text
		pending_labels[id].text = "" if after_text == current_text else "→ " + after_text
	_refresh_effective(pending)
	_refresh_affinity()


func _refresh_affinity() -> void:
	var races: PackedStringArray = PackedStringArray(
		GameData.balance.get(CardCatalog.KEY_RACES, [])
	)
	var ranks: PackedStringArray = EnemyManager.RANK_IDS
	var lines: PackedStringArray = []
	for row: Dictionary in CharacterSheet.affinity_rows(_derived_stats(), races, ranks):
		var id: String = str(row[CharacterSheet.KEY_ID])
		lines.append(
			(
				"%s　%s"
				% [
					GearText.stat_name(id),
					GearText.stat_value(id, float(row[CharacterSheet.KEY_VALUE]))
				]
			)
		)
	affinity_label.text = (
		"\n".join(lines) if not lines.is_empty() else tr("UI_CHARPANEL_AFFINITY_NONE")
	)


## 狀態頁的衍生數值：穿著的裝備，加上出戰寵物的數值類效果（遠征開局由 Arena.apply_pet 加的那些）。
func _derived_stats() -> CharacterStats:
	var stats: CharacterStats = _worn_stats()
	var pet_id: String = PetKeeper.active_of(character, account)
	if not pet_id.is_empty():
		var keeper: PetKeeper = PetKeeper.from_game_data()
		for modifier: Modifier in keeper.stat_modifiers(PetKeeper.entry(account, pet_id)):
			stats.block.add_modifier(modifier)
	return stats


## 素質曲線有遞減時，在效果說明前面寫配點後的有效點數（含裝備等加成）；不遞減時只有效果說明。
func _refresh_effective(pending: CharacterStats) -> void:
	var curved: bool = not EffectiveAttributes.is_linear(pending.attribute_curve)
	for attribute: String in effect_labels:
		var effect: String = tr("UI_ATTR_%s_EFFECT" % attribute.to_upper())
		if curved:
			var shown: float = EffectiveAttributes.value(
				pending.block, StringName(attribute), pending.attribute_curve
			)
			effect = tr("UI_ATTR_EFFECTIVE") % shown + "　" + effect
		effect_labels[attribute].text = effect


func _build_tabs(parent: Control) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)
	for tab: String in TABS:
		var button: Button = _button(
			row, "UI_CHARPANEL_TAB_%s" % tab.to_upper(), select_tab.bind(tab)
		)
		button.toggle_mode = true
		button.custom_minimum_size = Vector2(170.0, 54.0)
		button.add_theme_font_size_override("font_size", TAB_FONT_SIZE)
		tab_buttons[tab] = button


func _build_status_page() -> Control:
	var page: HBoxContainer = HBoxContainer.new()
	page.add_theme_constant_override("separation", 40)
	var left: VBoxContainer = VBoxContainer.new()
	left.custom_minimum_size = Vector2(LEFT_WIDTH, 0.0)
	left.add_theme_constant_override("separation", 10)
	page.add_child(left)
	base_label = _level_row(left)
	base_xp_bar = _xp_bar(base_label.get_parent() as Control)
	job_label = _level_row(left)
	job_xp_bar = _xp_bar(job_label.get_parent() as Control)
	points_label = _label(left, HEADER_FONT_SIZE)
	points_label.add_theme_color_override("font_color", FrontTheme.GOLD_COLOR)
	for attribute: StringName in StatIds.ATTRIBUTES:
		_attribute_row(left, String(attribute))
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 20)
	left.add_child(buttons)
	reset_button = _button(buttons, "UI_CHARPANEL_RESET", reset)
	reset_button.custom_minimum_size = Vector2(200.0, 54.0)
	confirm_button = _button(buttons, "UI_CHARPANEL_CONFIRM", _on_confirm_pressed)
	confirm_button.custom_minimum_size = Vector2(240.0, 54.0)
	var reset_row: HBoxContainer = HBoxContainer.new()
	reset_row.add_theme_constant_override("separation", 20)
	left.add_child(reset_row)
	attr_reset_button = _button(reset_row, "", _on_attribute_reset_pressed)
	attr_reset_button.custom_minimum_size = Vector2(320.0, 54.0)
	attr_reset_note = _label(reset_row, NOTE_FONT_SIZE)
	attr_reset_note.add_theme_color_override("font_color", DENY_COLOR)
	attr_reset_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	attr_reset_note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	attr_reset_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var note: Label = _label(left, NOTE_FONT_SIZE)
	note.text = tr("UI_CHARPANEL_ATTR_NOTE")
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_color_override("font_color", NOTE_COLOR)
	page.add_child(_build_derived_column())
	return page


func _attribute_row(parent: Control, attribute: String) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)
	var name_label: Label = _label(row, ROW_FONT_SIZE)
	name_label.text = tr("ITEM_STAT_" + attribute.to_upper())
	name_label.custom_minimum_size = Vector2(ATTRIBUTE_NAME_WIDTH, 0.0)
	var value: Label = _label(row, ROW_FONT_SIZE)
	value.custom_minimum_size = Vector2(ATTRIBUTE_VALUE_WIDTH, 0.0)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var minus: Button = _button(row, "", lower_attribute.bind(attribute))
	minus.text = "−"
	minus.custom_minimum_size = MINUS_SIZE
	var plus: Button = _button(row, "", raise_attribute.bind(attribute))
	plus.custom_minimum_size = PLUS_SIZE
	var effect: Label = _label(row, NOTE_FONT_SIZE)
	effect.text = tr("UI_ATTR_%s_EFFECT" % attribute.to_upper())
	effect.add_theme_color_override("font_color", NOTE_COLOR)
	effect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	value_labels[attribute] = value
	minus_buttons[attribute] = minus
	plus_buttons[attribute] = plus
	effect_labels[attribute] = effect


func _build_derived_column() -> Control:
	var column: VBoxContainer = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 8)
	var header: Label = _label(column, HEADER_FONT_SIZE)
	header.text = tr("UI_CHARPANEL_DERIVED")
	header.add_theme_color_override("font_color", FrontTheme.GOLD_COLOR)
	var grid: GridContainer = GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 0)
	column.add_child(grid)
	for id: String in CharacterSheet.DERIVED_IDS:
		var name_label: Label = _label(grid, DERIVED_FONT_SIZE)
		name_label.text = tr("UI_STAT_%s" % id.to_upper())
		name_label.custom_minimum_size = Vector2(DERIVED_NAME_WIDTH, 0.0)
		var value: Label = _label(grid, DERIVED_FONT_SIZE)
		value.custom_minimum_size = Vector2(DERIVED_VALUE_WIDTH, 0.0)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var pending: Label = _label(grid, DERIVED_FONT_SIZE)
		pending.add_theme_color_override("font_color", PENDING_COLOR)
		derived_labels[id] = value
		pending_labels[id] = pending
	var note: Label = _label(column, NOTE_FONT_SIZE)
	note.text = tr("UI_CHARPANEL_DERIVED_NOTE")
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_color_override("font_color", NOTE_COLOR)
	var affinity_header: Label = _label(column, HEADER_FONT_SIZE)
	affinity_header.text = tr("UI_CHARPANEL_AFFINITY")
	affinity_header.add_theme_color_override("font_color", FrontTheme.GOLD_COLOR)
	affinity_label = _label(column, DERIVED_FONT_SIZE)
	affinity_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return column


## 頁面包進 ScrollContainer（只能上下捲）再放進版面。
func _add_scrolled(pages: Control, page: Control) -> void:
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(page)
	pages.add_child(scroll)
	page_holders[page] = scroll


## 頁面自己有捲動的欄位：直接放進版面、撐滿高度。
func _add_filled(pages: Control, page: Control) -> void:
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pages.add_child(page)
	page_holders[page] = page


func _build_placeholder_page() -> Control:
	var center: CenterContainer = CenterContainer.new()
	center.custom_minimum_size = Vector2(0.0, 600.0)
	placeholder_label = _label(center, HEADER_FONT_SIZE)
	placeholder_label.add_theme_color_override("font_color", NOTE_COLOR)
	return center


## 一列「Base Lv.6　經驗 300／444」＋ 經驗條；回傳文字的 Label（經驗條由呼叫端加在同一列）。
func _level_row(parent: Control) -> Label:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	parent.add_child(row)
	var label: Label = _label(row, HEADER_FONT_SIZE)
	label.custom_minimum_size = Vector2(LEVEL_LABEL_WIDTH, 0.0)
	return label


func _xp_bar(parent: Control) -> ProgressBar:
	var bar: ProgressBar = ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 1.0
	bar.step = 0.0
	bar.show_percentage = false
	bar.custom_minimum_size = XP_BAR_SIZE
	bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var fill: StyleBoxFlat = StyleBoxFlat.new()
	fill.bg_color = XP_COLOR
	var background: StyleBoxFlat = StyleBoxFlat.new()
	background.bg_color = XP_BACKGROUND
	bar.add_theme_stylebox_override("fill", fill)
	bar.add_theme_stylebox_override("background", background)
	parent.add_child(bar)
	return bar


func _on_confirm_pressed() -> void:
	confirm()


func _on_attribute_reset_pressed() -> void:
	request_attribute_reset()


func _on_attribute_reset_confirmed() -> void:
	confirm_attribute_reset()


func _after_gear_change() -> void:
	gear_changed.emit()
	if current_tab == TAB_EQUIPMENT:
		equipment_page.refresh()
	elif current_tab == TAB_BAG:
		bag_page.refresh()


## 天賦確定、重置、除錯加 Job 等級之後：存檔（狀態頁的 Job 等級跟著更新）。
func _on_talents_changed() -> void:
	_refresh_levels()
	talents_changed.emit()


## 卡片頁鑲嵌或卸除、寵物頁換出戰的寵物之後（頁面已自己重畫）：存檔。
func _on_cards_changed() -> void:
	gear_changed.emit()


func _on_unequip_requested(equip_slot: String) -> void:
	unequip_slot(equip_slot)


func _on_equip_requested(uid: int, equip_slot: String) -> void:
	equip_item(uid, equip_slot)


## 背包或裝備頁的候選選取一件：清掉「新取得」，有改變時存檔。
func _on_bag_item_selected(uid: int) -> void:
	if GearBag.mark_seen(GearLoadout.find(account, uid)):
		gear_changed.emit()


static func _label(parent: Control, font_size: int) -> Label:
	var label: Label = Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label


func _button(parent: Control, key: String, handler: Callable) -> Button:
	var button: Button = Button.new()
	button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	button.text = tr(key) if not key.is_empty() else ""
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", ROW_FONT_SIZE)
	button.pressed.connect(handler)
	parent.add_child(button)
	return button
