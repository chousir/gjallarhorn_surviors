class_name TalentPage
extends VBoxContainer
## 角色面板的「天賦」頁（S1.3-01～08、SX-04；07-talents.md 第 5 節）：
## - 上方：「1 轉」「2 轉」兩個分頁（M-44；兩棵樹各有自己的暫存，確定、取消、重置只管目前的分頁）、「取消」
##   「確定」「重置（花費 n 碎銀）」；下一行是剩餘點數與普攻（已習得，不耗點）。
## - 2 轉分頁在能投點之前（tier_locked）整棵變灰、不能加點，點數的位置改寫轉職條件與 1 轉的進度。
## - 每條分支的標題下面是初始已習得的基礎技能（「✓ 已習得」，職業資料的 innate_skills），停留時看說明。
## - 中間：三條分支並列。每條分支上方是名稱、說明、已投入點數；左側是各列的開列門檻（0／5／10…）與
##   橫線；節點是 7 列 × 4 欄的格子，框色分一般（灰）、綠框（綠）、金框（金），右下角「目前／上限」，
##   左上角武器限制；前置用直線箭頭（前置點滿時亮起）。節點依狀態（node_state）分樣式：可以加點正常、
##   沒開的列或前置沒滿變暗、只差點數時不變暗但等級字變橘、已滿級等級字變金；穿著的武器不符的節點寫
##   「未生效」。剩餘點數是 0 時頁首的點數變紅。
## - 分頁與按鈕之間：上一次被拒絕的原因。下方：滑鼠停在節點上（或剛點過的節點）的說明（沒有時是
##   操作說明）：目前效果、下一級效果、加點的各項條件
##   （TalentConditions.of：剩餘點數、列門檻、前置、未滿級，逐項 ✓／✗）、武器限制；
##   綠框另外列出技能說明。
## 左鍵加 1 點（暫存）、右鍵拿回暫存的點（TalentTree.can_lower 的規則）；「確定」寫回角色檔並發
## talents_changed（Hub 存檔），「取消」或關閉面板 = 放棄暫存。「重置」跳確認視窗（ConfirmDialog，
## 角色面板給的，和素質重置共用），確定後扣帳號的碎銀並清空天賦（TalentTree.reset）。除錯版另有「Job +5」按鈕（給沒有打很多局的試玩用）。

signal talents_changed

const COLUMN_WIDTH: float = 560.0
const CELL_SIZE: Vector2 = Vector2(118.0, 58.0)
const CELL_GAP: Vector2 = Vector2(12.0, 12.0)
## 左側門檻數字的寬度。
const GUTTER: float = 36.0
const HEADER_FONT_SIZE: int = 26
const BRANCH_FONT_SIZE: int = 26
const NAME_FONT_SIZE: int = 17
const SMALL_FONT_SIZE: int = 15
const NOTE_FONT_SIZE: int = 19
const DETAIL_FONT_SIZE: int = 21
const BUTTON_SIZE: Vector2 = Vector2(180.0, 50.0)
const NOTE_COLOR: Color = Color(0.65, 0.66, 0.7)
const NORMAL_BORDER: Color = Color(0.55, 0.56, 0.6)
const SKILL_BORDER: Color = Color(0.35, 0.8, 0.4)
const CORE_BORDER: Color = Color(0.95, 0.75, 0.3)
const CELL_COLOR: Color = Color(0.17, 0.18, 0.21)
const LEARNED_COLOR: Color = Color(0.26, 0.24, 0.17)
const PENDING_COLOR: Color = Color(0.45, 0.85, 0.45)
const INACTIVE_COLOR: Color = Color(0.9, 0.4, 0.35)
const NO_POINTS_COLOR: Color = Color(0.95, 0.55, 0.25)
const MAXED_COLOR: Color = Color(0.95, 0.75, 0.3)
const ARROW_DIM: Color = Color(0.4, 0.41, 0.45)
const ARROW_LIT: Color = Color(0.95, 0.75, 0.3)
const ROW_LINE_COLOR: Color = Color(0.3, 0.31, 0.35)
const LOCKED_MODULATE: Color = Color(1.0, 1.0, 1.0, 0.4)
const LOCKED_TIER_MODULATE: Color = Color(0.7, 0.72, 0.78, 0.72)
const INNATE_COLOR: Color = Color(0.45, 0.82, 0.95)
const TIERS: Array[int] = [JobTier.FIRST, JobTier.SECOND]
const TIER_BUTTON_SIZE: Vector2 = Vector2(250.0, 50.0)
## 除錯按鈕一次加的 Job 等級。
const DEBUG_JOB_STEP: int = 5
## 節點的狀態（node_state）：可以加點、已滿級、只差點數、沒開的列或前置沒滿。
const STATE_AVAILABLE: String = "available"
const STATE_MAXED: String = "maxed"
const STATE_NO_POINTS: String = "no_points"
const STATE_LOCKED: String = "locked"
## 2 轉分頁鎖住時點節點的拒絕原因。
const DENY_TIER: String = "UI_TALENT_DENY_TIER"

var character: Dictionary = {}
var account: Dictionary = {}
## 目前的分頁（JobTier.FIRST、SECOND）與它的樹。
var tier: int = JobTier.FIRST
var tree: TalentTree
## 已確定的配點與暫存中的配點（節點 ID → 等級）。
var saved: Dictionary = {}
var pending: Dictionary = {}
## 各分頁的樹（各自的暫存在 _pending_by_tier，切換分頁時留著）。
var trees: Dictionary[int, TalentTree] = {}
## 目前穿著的武器類別與是否持盾（武器限制的「未生效」）。
var weapon_class: String = ""
var has_shield: bool = false
## 說明區顯示的節點（滑鼠停留或剛點過的）。
var focused_node: String = ""
## 重置的確認視窗（角色面板指定；沒有時直接重置，給單獨測試這一頁用）。
var confirm_dialog: ConfirmDialog

var tier_buttons: Dictionary[int, Button] = {}
var points_label: Label
## 普攻（已習得）與各分支的基礎技能（技能 ID → 標籤；停留時看說明）。
var basic_label: Label
var innate_labels: Dictionary[String, Label] = {}
var detail_label: Label
## 上一次加點或拿回被拒絕的原因（沒有時空白）。
var message_label: Label
var cancel_button: Button
var confirm_button: Button
var reset_button: Button
var debug_button: Button
## 節點 ID → 格子按鈕與其中的文字（情境點選、截圖用）。
var node_buttons: Dictionary[String, Button] = {}
var _pending_by_tier: Dictionary[int, Dictionary] = {}
var _level_labels: Dictionary[String, Label] = {}
var _tag_labels: Dictionary[String, Label] = {}
## 分支 ID → 標題、畫箭頭的畫布。
var _branch_labels: Dictionary[String, Label] = {}
var _canvases: Dictionary[String, Control] = {}
var _branch_row: HBoxContainer


func _init() -> void:
	add_theme_constant_override("separation", 8)
	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override("separation", 16)
	add_child(header)
	for value: int in TIERS:
		var tab: Button = _button(header, "", select_tier.bind(value))
		tab.toggle_mode = true
		tab.custom_minimum_size = TIER_BUTTON_SIZE
		tier_buttons[value] = tab
	# 拒絕的原因寫在分頁與按鈕之間，有沒有字都不影響下面的版面。
	message_label = _label(header, NOTE_FONT_SIZE)
	message_label.add_theme_color_override("font_color", INACTIVE_COLOR)
	message_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	message_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	debug_button = _button(header, "UI_TALENT_DEBUG_JOB", _on_debug_job)
	debug_button.visible = OS.is_debug_build()
	cancel_button = _button(header, "UI_TALENT_CANCEL", cancel)
	confirm_button = _button(header, "UI_TALENT_CONFIRM", _on_confirm_pressed)
	reset_button = _button(header, "", _on_reset_pressed)
	reset_button.custom_minimum_size = Vector2(320.0, BUTTON_SIZE.y)
	var summary: HBoxContainer = HBoxContainer.new()
	summary.add_theme_constant_override("separation", 16)
	add_child(summary)
	points_label = _label(summary, HEADER_FONT_SIZE)
	points_label.add_theme_color_override("font_color", FrontTheme.GOLD_COLOR)
	points_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	basic_label = _innate_label(summary)
	_branch_row = HBoxContainer.new()
	_branch_row.add_theme_constant_override("separation", 18)
	add_child(_branch_row)
	detail_label = _label(self, DETAIL_FONT_SIZE)
	detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail_label.custom_minimum_size = Vector2(0.0, 112.0)


## 以 target（角色檔）打開。gear_account：帳號檔（重置扣碎銀）；weapon、shield：目前穿著的武器類別與盾。
## 不合法的配點先整個重置（TalentTree.sanitize；有改時發 talents_changed 存檔）。
func open(target: Dictionary, gear_account: Dictionary, weapon: String, shield: bool) -> void:
	character = target
	account = gear_account
	weapon_class = weapon
	has_shield = shield
	var class_id: String = str(character.get(CharacterSheet.KEY_CLASS_ID, ""))
	if not trees.has(JobTier.FIRST) or trees[JobTier.FIRST].class_id != class_id:
		trees.clear()
		trees[JobTier.FIRST] = TalentTree.from_game_data(class_id)
		var promotion: Dictionary = GameData.get_promotion(class_id)
		if not promotion.is_empty():
			trees[JobTier.SECOND] = TalentTiers.second_tree(
				GameData.talents, promotion, trees[JobTier.FIRST]
			)
	var changed: bool = false
	for value: int in trees:
		changed = trees[value].sanitize(character) or changed
	if changed:
		talents_changed.emit()
	_pending_by_tier.clear()
	tree = null
	select_tier(JobTier.FIRST)


## 切換分頁；各分頁的暫存留著。沒有 2 轉資料的職業不能切過去。
func select_tier(value: int) -> void:
	for id: int in tier_buttons:
		tier_buttons[id].set_pressed_no_signal(id == (value if trees.has(value) else tier))
	if not trees.has(value):
		return
	if tree != null:
		_pending_by_tier[tier] = pending
	tier = value
	if tree != trees[value]:
		tree = trees[value]
		_build_branches()
	saved = TalentTiers.stored(tree, character)
	pending = _pending_by_tier.get(tier, saved.duplicate())
	focused_node = ""
	message_label.text = ""
	refresh()


## 2 轉分頁還不能投點：沒轉職，或 1 轉還沒投滿。
func tier_locked() -> bool:
	return TalentTiers.locked(tree, character)


## 2 轉分頁鎖住時的說明：轉職條件（還沒開放）、1 轉的進度；1 轉沒投滿時加「需先點滿」。
func lock_text() -> String:
	var base: TalentTree = tree.base_tree
	var spent: int = base.total(TalentTiers.stored(base, character))
	var parts: PackedStringArray = []
	if JobTier.of(character) < JobTier.SECOND:
		parts.append(tr("UI_TALENT_LOCK_PROMOTION"))
	parts.append(tr("UI_TALENT_LOCK_PROGRESS") % [spent, base.max_points])
	if spent < base.max_points:
		parts.append(tr("UI_TALENT_LOCK_FILL") % [base.max_points, base.max_points])
	return "　".join(parts)


## 換了穿著的武器（角色面板切到這頁時呼叫）：更新「未生效」。
func set_weapon(weapon: String, shield: bool) -> void:
	weapon_class = weapon
	has_shield = shield
	refresh()


## 節點左上角的標示文字（武器限制或「未生效」；情境檢查用）。
func tag_text(node_id: String) -> String:
	return _tag_labels[node_id].text if _tag_labels.has(node_id) else ""


## 這個職業有沒有天賦資料（沒有時角色面板顯示佔位說明）。
func has_tree() -> bool:
	return tree != null and not tree.nodes.is_empty()


func _job_level() -> int:
	return int(character.get(TalentTree.KEY_JOB_LEVEL, 0))


## 剩餘可分配的點數（含暫存）。
func remaining() -> int:
	return points() - tree.total(pending)


## 這一頁的點數池（1 轉 = Job 等級；2 轉見 TalentTiers.points）。
func points() -> int:
	return TalentTiers.points(tree, character)


func has_pending() -> bool:
	return pending != saved


## 左鍵：加 1 點（暫存）。回傳 TalentTree.OK 或拒絕的原因。
func raise_node(node_id: String) -> String:
	focused_node = node_id
	if tier_locked():
		_show_reason(DENY_TIER)
		return DENY_TIER
	var reason: String = tree.raise(pending, node_id, points())
	_show_reason(reason)
	return reason


## 右鍵：拿回 1 點暫存的點。
func lower_node(node_id: String) -> String:
	focused_node = node_id
	var reason: String = tree.lower(pending, saved, node_id)
	_show_reason(reason)
	return reason


func _show_reason(reason: String) -> void:
	message_label.text = "" if reason == TalentTree.OK else tr(reason)
	refresh()


## 放棄暫存的點。
func cancel() -> void:
	pending = saved.duplicate()
	refresh()


## 確定：寫回角色檔並發 talents_changed。沒有暫存的點時不做事、回傳 false。
func confirm() -> bool:
	if not has_pending() or tree.commit(character, pending) != TalentTree.OK:
		return false
	saved = TalentTiers.stored(tree, character)
	pending = saved.duplicate()
	refresh()
	talents_changed.emit()
	return true


## 「重置」（SX-04）：可以重置時打開確認視窗，這時還不扣碎銀。回傳 TalentTree.OK 或原因。
func request_reset() -> String:
	var reason: String = tree.can_reset(character, account)
	if reason != TalentTree.OK:
		_show_reason(reason)
		return reason
	if confirm_dialog == null:
		return confirm_reset()
	var cost: int = tree.reset_cost(saved)
	var silver: int = int(account.get(TalentTree.KEY_SILVER, 0))
	confirm_dialog.open(
		tr("UI_TALENT_RESET_TITLE"),
		tr("UI_TALENT_RESET_BODY") % [tree.total(saved), cost, silver],
		tr("UI_TALENT_RESET_OK"),
		confirm_reset,
		silver >= cost
	)
	return reason


## 確認視窗按下「確定重置」：扣碎銀、清空天賦，發 talents_changed。回傳 TalentTree.OK 或原因。
func confirm_reset() -> String:
	var reason: String = tree.reset(character, account)
	if reason != TalentTree.OK:
		_show_reason(reason)
		return reason
	message_label.text = ""
	saved = {}
	pending = {}
	# 1 轉清空時 2 轉的配點也清空了，另一頁的暫存不再有意義。
	_pending_by_tier.clear()
	refresh()
	talents_changed.emit()
	return reason


## 畫面更新。
func refresh() -> void:
	if tree == null:
		return
	var locked: bool = tier_locked()
	if locked:
		points_label.text = lock_text()
	else:
		points_label.text = (
			tr("UI_TALENT_POINTS") % [remaining(), points(), _job_level(), tree.max_points]
		)
	points_label.add_theme_color_override(
		"font_color", FrontTheme.GOLD_COLOR if remaining() > 0 else INACTIVE_COLOR
	)
	for value: int in tier_buttons:
		tier_buttons[value].text = _tier_text(value)
		tier_buttons[value].disabled = not trees.has(value)
	_branch_row.modulate = LOCKED_TIER_MODULATE if locked else Color.WHITE
	cancel_button.disabled = not has_pending()
	confirm_button.disabled = not has_pending()
	var cost: int = tree.reset_cost(saved)
	reset_button.text = tr("UI_TALENT_RESET") % cost
	reset_button.disabled = tree.can_reset(character, account) != TalentTree.OK or has_pending()
	debug_button.disabled = (
		_job_level() >= int(GameData.get_balance_section("character_level").get("job_max_level", 0))
	)
	for branch: String in tree.branches:
		_branch_labels[branch].text = (
			tr("UI_TALENT_BRANCH")
			% [
				tr("TALENT_BRANCH_%s_NAME" % branch.to_upper()),
				tree.branch_points(pending, branch),
				tr("TALENT_BRANCH_%s_DESC" % branch.to_upper()),
			]
		)
		_canvases[branch].queue_redraw()
	for node_id: String in node_buttons:
		_refresh_node(node_id)
	detail_label.text = detail_text(focused_node)


## 說明區的文字（節點 ID 空字串時是提示）。
func detail_text(node_id: String) -> String:
	if node_id.is_empty() or not tree.nodes.has(node_id):
		return tr("UI_TALENT_DETAIL_HINT")
	var node: Dictionary = tree.nodes[node_id]
	var level: int = tree.level_of(pending, node_id)
	var maximum: int = tree.max_of(node_id)
	var frame: String = str(node.get("frame", TalentTree.FRAME_NORMAL))
	var lines: PackedStringArray = [
		(
			tr("UI_TALENT_DETAIL_TITLE")
			% [
				TalentText.node_name(node_id),
				tr("UI_TALENT_FRAME_" + frame.to_upper()),
				level,
				maximum
			]
		)
	]
	var passives: Dictionary = GameData.passives
	if (node.get("effects", []) as Array).is_empty():
		# 只供預覽的節點：說明直接寫每級的數值，沒有「目前／下一級」。
		lines.append(TalentText.describe(node_id, node, 1, passives))
		if tier_locked():
			lines.append(tr("UI_TALENT_LOCKED") % lock_text())
			return "\n".join(lines)
	elif level > 0:
		lines.append(tr("UI_TALENT_NOW") % TalentText.describe(node_id, node, level, passives))
	if level < maximum and not (node.get("effects", []) as Array).is_empty():
		lines.append(tr("UI_TALENT_NEXT") % TalentText.describe(node_id, node, level + 1, passives))
	lines.append(tr("UI_TALENT_CONDITIONS") % "　".join(condition_texts(node_id)))
	var weapon: String = str(node.get("weapon", ""))
	if not weapon.is_empty():
		var key: String = (
			"UI_TALENT_WEAPON_ACTIVE"
			if TalentLoadout.node_active(node, weapon_class, has_shield)
			else "UI_TALENT_WEAPON_INACTIVE"
		)
		lines.append(tr(key) % tr("UI_TALENT_WEAPON_" + weapon.to_upper()))
	if frame == TalentTree.FRAME_SKILL:
		for effect: Variant in node.get("effects", []):
			if effect is Dictionary and str((effect as Dictionary).get("type", "")) == "skill":
				var skill_id: String = str((effect as Dictionary).get("skill", ""))
				lines.append(tr("SKILL_%s_DESC" % skill_id.to_upper()))
	return "\n".join(lines)


## 基礎技能的說明（停在「✓ 已習得」上）。
func _innate_text(skill_id: String) -> String:
	var key: String = "SKILL_%s" % skill_id.to_upper()
	return "%s　%s\n%s" % [tr(key + "_NAME"), tr("UI_TALENT_INNATE_NOTE"), tr(key + "_DESC")]


func _tier_text(value: int) -> String:
	if not trees.has(value):
		return ""
	return (
		tr("UI_TALENT_TIER_TAB")
		% [value, tr(CharacterSelect.class_name_key(trees[value].class_id))]
	)


## 加點的各項條件，每項「✓ 文字」或「✗ 文字」（TalentConditions.of 的順序）。
func condition_texts(node_id: String) -> PackedStringArray:
	var result: PackedStringArray = []
	for condition: Dictionary in TalentConditions.of(tree, pending, node_id, points()):
		var ok: bool = bool(condition[TalentConditions.KEY_OK])
		var text: String = ""
		match str(condition[TalentConditions.KEY_KIND]):
			TalentConditions.COND_POINTS:
				text = tr("UI_TALENT_COND_POINTS") % int(condition["remaining"])
			TalentConditions.COND_ROW:
				text = tr("UI_TALENT_COND_ROW") % [int(condition["have"]), int(condition["need"])]
			TalentConditions.COND_PREREQ:
				text = (
					tr("UI_TALENT_COND_PREREQ")
					% [
						TalentText.node_name(str(condition["node"])),
						int(condition["level"]),
						int(condition["max"])
					]
				)
			TalentConditions.COND_MAXED:
				text = (
					tr("UI_TALENT_COND_NOT_MAXED" if ok else "UI_TALENT_COND_MAXED")
					% [int(condition["level"]), int(condition["max"])]
				)
		result.append(tr("UI_TALENT_COND_OK" if ok else "UI_TALENT_COND_NG") % text)
	return result


## 節點的狀態（STATE_*）：滿級優先，其次列或前置沒滿，最後只差點數。
func node_state(node_id: String) -> String:
	if tree.is_maxed(pending, node_id):
		return STATE_MAXED
	var no_points: bool = false
	for condition: Dictionary in TalentConditions.of(tree, pending, node_id, points()):
		if bool(condition[TalentConditions.KEY_OK]):
			continue
		var kind: String = str(condition[TalentConditions.KEY_KIND])
		if kind == TalentConditions.COND_ROW or kind == TalentConditions.COND_PREREQ:
			return STATE_LOCKED
		if kind == TalentConditions.COND_POINTS:
			no_points = true
	return STATE_NO_POINTS if no_points else STATE_AVAILABLE


func _refresh_node(node_id: String) -> void:
	var node: Dictionary = tree.nodes[node_id]
	var button: Button = node_buttons[node_id]
	var level: int = tree.level_of(pending, node_id)
	var saved_level: int = tree.level_of(saved, node_id)
	var label: Label = _level_labels[node_id]
	label.text = "%d/%d" % [level, tree.max_of(node_id)]
	var state: String = node_state(node_id)
	var level_color: Color = FrontTheme.FONT_COLOR
	if level > saved_level:
		level_color = PENDING_COLOR
	elif state == STATE_MAXED:
		level_color = MAXED_COLOR
	elif state == STATE_NO_POINTS and not tier_locked():
		level_color = NO_POINTS_COLOR
	label.add_theme_color_override("font_color", level_color)
	# 2 轉鎖住時整棵已經變灰，不再疊「列沒開」的變暗，名稱才看得清楚。
	var dimmed: bool = state == STATE_LOCKED and level == 0 and not tier_locked()
	button.modulate = LOCKED_MODULATE if dimmed else Color.WHITE
	var inactive: bool = level > 0 and not TalentLoadout.node_active(node, weapon_class, has_shield)
	var tag: Label = _tag_labels[node_id]
	var weapon: String = str(node.get("weapon", ""))
	if inactive:
		tag.text = tr("UI_TALENT_INACTIVE")
		tag.add_theme_color_override("font_color", INACTIVE_COLOR)
	elif not weapon.is_empty():
		tag.text = tr("UI_TALENT_WEAPON_" + weapon.to_upper())
		tag.add_theme_color_override("font_color", NOTE_COLOR)
	else:
		tag.text = ""
	_style(button, str(node.get("frame", "")), level > 0)


func _build_branches() -> void:
	for child: Node in _branch_row.get_children():
		child.queue_free()
	node_buttons.clear()
	_level_labels.clear()
	_tag_labels.clear()
	_branch_labels.clear()
	_canvases.clear()
	innate_labels.clear()
	var class_data: Dictionary = GameData.get_class_data(
		str(character[CharacterSheet.KEY_CLASS_ID])
	)
	var basic_id: String = str(class_data.get("basic_attack", ""))
	_set_innate(basic_label, basic_id)
	if tier == JobTier.SECOND:
		class_data = GameData.get_promotion(str(class_data.get("id", "")))
	var innate: Dictionary[String, String] = {}
	for entry: Dictionary in class_data.get("innate_skills", []):
		innate[str(entry["branch"])] = str(entry["id"])
	for branch: String in tree.branches:
		var column: VBoxContainer = VBoxContainer.new()
		column.custom_minimum_size = Vector2(COLUMN_WIDTH, 0.0)
		column.add_theme_constant_override("separation", 6)
		_branch_row.add_child(column)
		var title: Label = _label(column, BRANCH_FONT_SIZE)
		title.add_theme_color_override("font_color", FrontTheme.GOLD_COLOR)
		_branch_labels[branch] = title
		if innate.has(branch):
			_set_innate(_innate_label(column), innate[branch])
		var canvas: Control = Control.new()
		canvas.custom_minimum_size = Vector2(
			COLUMN_WIDTH, tree.rows * (CELL_SIZE.y + CELL_GAP.y) - CELL_GAP.y
		)
		canvas.draw.connect(_draw_branch.bind(branch, canvas))
		column.add_child(canvas)
		_canvases[branch] = canvas
		for row: int in range(1, tree.rows + 1):
			var threshold: Label = _label(canvas, SMALL_FONT_SIZE)
			threshold.text = str(tree.row_threshold(row))
			threshold.add_theme_color_override("font_color", NOTE_COLOR)
			threshold.position = Vector2(0.0, _cell_origin(row, 1).y + CELL_SIZE.y * 0.3)
		for node_id: String in tree.branch_nodes(branch):
			_build_cell(canvas, node_id)


## 「✓ 已習得」的標籤：滑鼠停留時說明區換成這個技能。
func _innate_label(parent: Control) -> Label:
	var label: Label = _label(parent, NOTE_FONT_SIZE)
	label.add_theme_color_override("font_color", INNATE_COLOR)
	label.mouse_filter = Control.MOUSE_FILTER_STOP
	return label


func _set_innate(label: Label, skill_id: String) -> void:
	label.text = tr("UI_TALENT_INNATE") % tr("SKILL_%s_NAME" % skill_id.to_upper())
	for connection: Dictionary in label.mouse_entered.get_connections():
		label.mouse_entered.disconnect(connection["callable"])
	label.mouse_entered.connect(_on_innate_hover.bind(skill_id))
	innate_labels[skill_id] = label


func _on_innate_hover(skill_id: String) -> void:
	focused_node = ""
	detail_label.text = _innate_text(skill_id)


func _build_cell(canvas: Control, node_id: String) -> void:
	var node: Dictionary = tree.nodes[node_id]
	var button: Button = Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	button.position = _cell_origin(int(node.get("row", 1)), int(node.get("col", 1)))
	button.size = CELL_SIZE
	button.custom_minimum_size = CELL_SIZE
	button.gui_input.connect(_on_cell_input.bind(node_id))
	button.mouse_entered.connect(_on_cell_hover.bind(node_id))
	canvas.add_child(button)
	var name_label: Label = _label(button, NAME_FONT_SIZE)
	name_label.text = TalentText.node_name(node_id)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.position = Vector2(0.0, 18.0)
	name_label.size = Vector2(CELL_SIZE.x, 24.0)
	var tag: Label = _label(button, SMALL_FONT_SIZE)
	tag.position = Vector2(6.0, -2.0)
	var level: Label = _label(button, SMALL_FONT_SIZE)
	level.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	level.position = Vector2(0.0, CELL_SIZE.y - 21.0)
	level.size = Vector2(CELL_SIZE.x - 6.0, 20.0)
	for child: Label in [name_label, tag, level]:
		child.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node_buttons[node_id] = button
	_level_labels[node_id] = level
	_tag_labels[node_id] = tag


## 第 row 列、第 column 欄的格子左上角（畫布座標）。
func _cell_origin(row: int, column: int) -> Vector2:
	return Vector2(
		GUTTER + (column - 1) * (CELL_SIZE.x + CELL_GAP.x), (row - 1) * (CELL_SIZE.y + CELL_GAP.y)
	)


## 每列的橫線與前置箭頭（畫在格子下面）。
func _draw_branch(branch: String, canvas: Control) -> void:
	for row: int in range(2, tree.rows + 1):
		var y: float = _cell_origin(row, 1).y - CELL_GAP.y * 0.5
		var lit: bool = tree.row_open(pending, branch, row)
		canvas.draw_line(
			Vector2(0.0, y), Vector2(COLUMN_WIDTH, y), ARROW_LIT if lit else ROW_LINE_COLOR, 2.0
		)
	for node_id: String in tree.branch_nodes(branch):
		var node: Dictionary = tree.nodes[node_id]
		var requires: String = str(node.get("requires", ""))
		if requires.is_empty():
			continue
		var before: Dictionary = tree.nodes[requires]
		var from: Vector2 = (
			_cell_origin(int(before.get("row", 1)), int(before.get("col", 1)))
			+ Vector2(CELL_SIZE.x * 0.5, CELL_SIZE.y)
		)
		var to: Vector2 = (
			_cell_origin(int(node.get("row", 1)), int(node.get("col", 1)))
			+ Vector2(CELL_SIZE.x * 0.5, 0.0)
		)
		var color: Color = ARROW_LIT if tree.is_maxed(pending, requires) else ARROW_DIM
		canvas.draw_polyline(_arrow_path(branch, before, node, from, to), color, 4.0)
		canvas.draw_colored_polygon(
			PackedVector2Array([to, to + Vector2(-8.0, -10.0), to + Vector2(8.0, -10.0)]), color
		)


## 前置箭頭的路徑：同一欄而且中間的格子都空著時是直線；有節點擋著（冰系的霜徑在裂冰 → 碎冰之間）或
## 跨欄（2 轉）時，從前置下方轉到目標那一欄旁邊的空隙往下，到目標上方再轉回來（跨欄走靠近前置的那一側）。
func _arrow_path(
	branch: String, before: Dictionary, node: Dictionary, from: Vector2, to: Vector2
) -> PackedVector2Array:
	var column: int = int(node.get("col", 1))
	var from_column: int = int(before.get("col", 1))
	var blocked: bool = from_column != column
	for row: int in range(int(before.get("row", 1)) + 1, int(node.get("row", 1))):
		if not tree.node_at(branch, row, column).is_empty():
			blocked = true
	if not blocked:
		return PackedVector2Array([from, to])
	var side: float = _cell_origin(1, column).x + CELL_SIZE.x + CELL_GAP.x * 0.5
	if from_column < column:
		side = _cell_origin(1, column).x - CELL_GAP.x * 0.5
	var top: float = from.y + CELL_GAP.y * 0.5
	var bottom: float = to.y - CELL_GAP.y * 0.5
	return PackedVector2Array(
		[
			from,
			Vector2(from.x, top),
			Vector2(side, top),
			Vector2(side, bottom),
			Vector2(to.x, bottom),
			to,
		]
	)


func _style(button: Button, frame: String, learned: bool) -> void:
	var border: Color = NORMAL_BORDER
	if frame == TalentTree.FRAME_SKILL:
		border = SKILL_BORDER
	elif frame == TalentTree.FRAME_CORE:
		border = CORE_BORDER
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = LEARNED_COLOR if learned else CELL_COLOR
	box.border_color = border
	box.set_border_width_all(3)
	box.set_corner_radius_all(6)
	var hover: StyleBoxFlat = box.duplicate() as StyleBoxFlat
	hover.bg_color = box.bg_color.lightened(0.12)
	for state: String in ["normal", "pressed", "disabled", "focus"]:
		button.add_theme_stylebox_override(state, box)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("hover_pressed", hover)


func _on_cell_input(event: InputEvent, node_id: String) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click == null or not click.pressed:
		return
	if click.button_index == MOUSE_BUTTON_LEFT:
		raise_node(node_id)
	elif click.button_index == MOUSE_BUTTON_RIGHT:
		lower_node(node_id)
	else:
		return
	node_buttons[node_id].accept_event()


func _on_cell_hover(node_id: String) -> void:
	focused_node = node_id
	detail_label.text = detail_text(node_id)


func _on_confirm_pressed() -> void:
	confirm()


func _on_reset_pressed() -> void:
	request_reset()


## 除錯：Job 等級 +5（上限 job_max_level），存檔。只在除錯版顯示。
func _on_debug_job() -> void:
	var maximum: int = int(GameData.get_balance_section("character_level").get("job_max_level", 0))
	character[TalentTree.KEY_JOB_LEVEL] = mini(maximum, _job_level() + DEBUG_JOB_STEP)
	refresh()
	talents_changed.emit()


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
	button.custom_minimum_size = BUTTON_SIZE
	button.add_theme_font_size_override("font_size", 22)
	button.pressed.connect(handler)
	parent.add_child(button)
	return button
