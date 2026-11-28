class_name LevelUpPanel
extends Control
## 升級三選一的介面（SV-06、SV-07）。灰盒：程式建立、預設字型、品質用外框顏色與光暈。
## - 標題「升級！」、本級加成（傷害、最大 HP）、技能欄圖示列（普攻 + 4 格，和下方技能列同一個元件
##   SkillBarHud，滑鼠停留顯示 SkillTooltip）、三張卡、提示「選一張卡片（1–3）」。
## - 技能標示（SX-28，SkillLabels.card_text）：新技能卡與強化卡的副標下面兩行「物理／吃 ATK・近戰」「無屬性・單一目標」。
## - 圖示在名稱左邊。
## - 新技能卡：「技能」標籤、「新！」、名稱、類型・詠唱・冷卻（瞬發不寫詠唱）、說明、
##   品質（SX-17：有加成時寫成「優良・傷害 +5%」，普通只寫品質）；
##   強化卡：「強化」標籤、技能名、類型・等級變化、詞條與數值（數量卡另加品質給的傷害）、品質名稱。品質色：普通白、優良綠、稀有藍、史詩紫、傳說橘（05-art-direction.md）。
## - 滑鼠點卡片或按 1／2／3（含數字鍵盤）選擇。顯示期間戰鬥停止（Battle.awaiting_draft）。
## 每幀由 BattleHud 呼叫 sync()：有待處理的升級就顯示（連續升多級時選完一張接著顯示下一組）。
## 寶箱共用這個面板：標題「寶箱」、花費、道具列「道具 n／格數」（取代技能欄圖示列）、三張道具卡
## （類別、「新！」或「+1」、名稱、等級變化、效果、品質）。同一步同時有升級與寶箱時先顯示升級
## （Battle.draft_mode），所以 1／2／3 只由這一個面板處理。
## 抽選特權（SV-08）：每張卡下方「重抽 n」「專注 n」「放逐 n」，卡片組下方「重抽全部 n」（n = 本局剩下的
## 次數；不能用時變灰）。按鈕在卡片外面，按了不會選到卡。用了之後依新的卡重建整個面板。專注中的對象在卡上標示 ×3；
## 換成其他神祇的卡（變換神祇；轉化與一般神祇都算，SX-07）標示「變換」，品質那一行改成紅字「取代提爾：精煉 n 歸零」
## 或「取代摩迪：n 張的效果移除」（神祇卡一律傳說，
## 外框已經是傳說的橘色；說明兩行再加一行會把卡片撐出去）。
## 一般神祇卡（SX-15）：「神祇」、新的寫「新！」、拿過的寫「+1」、副標「司掌 STR」、這張卡的詞條與數值
## （這個詞條已經有累計時附上合計）、品質（外框顏色依品質，不是固定傳說）。

const CARD_SIZE: Vector2 = Vector2(380.0, 420.0)
## 欄位的下緣留給技能列與 HP 條。
const BOTTOM_RESERVED: float = 220.0
## 圖示在名稱左邊（卡片高度固定，標示要兩行）。
const ICON_SIZE: Vector2 = Vector2(52.0, 52.0)
const TITLE_FONT_SIZE: int = 64
const FONT_SIZE: int = 26
const NAME_FONT_SIZE: int = 34
## 名稱放不下時縮到的最小字級、卡片左右留白合計、圖示與名稱的間距。
const NAME_MIN_FONT_SIZE: int = 22
const CARD_TEXT_MARGIN: float = 60.0
const NAME_ROW_GAP: float = 12.0
const SMALL_FONT_SIZE: int = 22
## 技能標示（SX-28：「物理／吃 ATK・近戰・無屬性・單一目標」）的字級與顏色。
const TRAITS_FONT_SIZE: int = 20
const TRAITS_COLOR: Color = Color(0.68, 0.76, 0.88)
const DIM_COLOR: Color = Color(0.0, 0.0, 0.0, 0.6)
const CARD_COLOR: Color = Color(0.12, 0.13, 0.17, 0.96)
const CARD_HOVER_COLOR: Color = Color(0.17, 0.18, 0.24, 0.98)
const NEW_BADGE_COLOR: Color = Color(1.0, 0.45, 0.5)
const FOCUS_COLOR: Color = Color(1.0, 0.82, 0.3)
const PRIVILEGE_FONT_SIZE: int = 20
const PRIVILEGE_BUTTON_HEIGHT: float = 40.0
const QUALITY_COLORS: Array[Color] = [
	Color(0.92, 0.92, 0.92),
	Color(0.35, 0.85, 0.4),
	Color(0.3, 0.6, 1.0),
	Color(0.72, 0.4, 1.0),
	Color(1.0, 0.6, 0.15),
]
const QUALITY_KEYS: Array[String] = [
	"QUALITY_COMMON", "QUALITY_UNCOMMON", "QUALITY_RARE", "QUALITY_EPIC", "QUALITY_LEGENDARY"
]
## 光暈大小：品質越高越大。
const GLOW_BASE: int = 6
const GLOW_PER_QUALITY: int = 4
const BORDER_WIDTH: int = 4
const PICK_ACTIONS: Array[StringName] = [&"pick_card_1", &"pick_card_2", &"pick_card_3"]
const ICON: Texture2D = preload("res://assets/icons/skill_placeholder.png")

var battle: Battle
var title: Label
var bonus_label: Label
## 技能欄圖示列。
var skill_bar: SkillBarHud
## 道具列（寶箱模式）。
var item_bar: ItemBarHud
var footer: Label
var card_row: HBoxContainer
## 目前顯示的卡片按鈕（順序 = 卡片順序）。
var cards: Array[Button] = []
## 每張卡的文字（測試與情境用）：{kind, badge, name, subtitle, traits, body, quality, focus, warning}。
var card_texts: Array[Dictionary] = []
## 每張卡下方的特權按鈕：{特權 ID: Button}（重抽卡片、專注、放逐）。
var privilege_buttons: Array[Dictionary] = []
var reroll_all_button: Button


func setup(target: Battle) -> void:
	battle = target
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var dim: ColorRect = ColorRect.new()
	dim.color = DIM_COLOR
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var column: VBoxContainer = VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.offset_bottom = -BOTTOM_RESERVED
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 14)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(column)
	title = _label(TITLE_FONT_SIZE, tr("UI_LEVELUP_TITLE"))
	column.add_child(title)
	bonus_label = _label(FONT_SIZE, "")
	column.add_child(bonus_label)
	skill_bar = SkillBarHud.new()
	skill_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	skill_bar.tooltip_below = true
	column.add_child(skill_bar)
	skill_bar.setup(battle, self)
	item_bar = ItemBarHud.new()
	item_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(item_bar)
	item_bar.setup(battle)
	card_row = HBoxContainer.new()
	card_row.alignment = BoxContainer.ALIGNMENT_CENTER
	card_row.add_theme_constant_override("separation", 36)
	card_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(card_row)
	reroll_all_button = _privilege_button(DraftPrivileges.REROLL_ALL, -1)
	reroll_all_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	reroll_all_button.custom_minimum_size = Vector2(240.0, PRIVILEGE_BUTTON_HEIGHT)
	column.add_child(reroll_all_button)
	footer = _label(SMALL_FONT_SIZE, tr("UI_LEVELUP_FOOTER"))
	column.add_child(footer)


## 每幀呼叫：有待處理的升級而且還沒顯示時，抽卡並顯示。
func sync() -> void:
	if battle == null:
		return
	if not battle.awaiting_draft():
		visible = false
		return
	if not visible:
		_show()
	skill_bar.refresh()


func _show() -> void:
	var drawn: Array[DraftCard] = battle.current_draft()
	if drawn.is_empty():
		visible = false
		return
	var chest: bool = battle.draft_mode() == Battle.DRAFT_CHEST
	skill_bar.visible = not chest
	item_bar.visible = chest
	if chest:
		title.text = tr("UI_CHEST_TITLE")
		bonus_label.text = tr("UI_CHEST_COST") % battle.last_chest_price
		item_bar.refresh()
	else:
		title.text = tr("UI_LEVELUP_TITLE")
		_show_level_bonus()
	for child: Node in card_row.get_children():
		card_row.remove_child(child)
		child.queue_free()
	cards.clear()
	card_texts.clear()
	privilege_buttons.clear()
	for k: int in drawn.size():
		var texts: Dictionary = describe(drawn[k], battle)
		texts["focus"] = tr("UI_CARD_FOCUSED") if DraftActions.is_focused(battle, drawn[k]) else ""
		card_texts.append(texts)
		var slot: VBoxContainer = VBoxContainer.new()
		slot.add_theme_constant_override("separation", 8)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var card: Button = _build_card(k, drawn[k], texts)
		slot.add_child(card)
		slot.add_child(_build_privilege_row(k))
		card_row.add_child(slot)
		cards.append(card)
	_refresh_privileges()
	visible = true


func _show_level_bonus() -> void:
	var level: int = battle.run.level - battle.pending_levels + 1
	bonus_label.text = (
		tr("UI_LEVELUP_BONUS")
		% [
			level,
			_percent(
				battle.run.damage_multiplier_at(level) - battle.run.damage_multiplier_at(level - 1)
			),
			_percent(
				(battle.run.hp_multiplier_at(level) / battle.run.hp_multiplier_at(level - 1)) - 1.0
			),
		]
	)


## 使用一種抽選特權（index：第幾張卡；重抽全部不用）。成功時依新的卡重建面板。
func use_privilege(id: String, index: int = -1) -> bool:
	if battle == null or not visible:
		return false
	var used: bool = false
	match id:
		DraftPrivileges.REROLL_ALL:
			used = DraftActions.reroll_all(battle)
		DraftPrivileges.REROLL_CARD:
			used = DraftActions.reroll_card(battle, index)
		DraftPrivileges.BANISH:
			used = DraftActions.banish(battle, index)
		DraftPrivileges.FOCUS:
			used = DraftActions.focus(battle, index)
	if used:
		skill_bar.hide_tooltip()
		_show()
	return used


## 選第 index 張；還有待處理的升級時接著顯示下一組。
func choose(index: int) -> void:
	if battle == null or not battle.choose_card(index):
		return
	skill_bar.hide_tooltip()
	visible = false
	sync()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	for k: int in PICK_ACTIONS.size():
		if event.is_action_pressed(PICK_ACTIONS[k]):
			get_viewport().set_input_as_handled()
			choose(k)
			return


## 一張卡要顯示的文字。
static func describe(card: DraftCard, target: Battle) -> Dictionary:
	if card.kind == DraftCard.Kind.ITEM:
		return describe_item(card, target)
	if card.kind == DraftCard.Kind.GOD:
		return describe_god(card, target)
	if card.kind == DraftCard.Kind.GOD_BLESSING:
		return describe_blessing(card, target)
	if card.kind == DraftCard.Kind.GOD_FORTUNE:
		return describe_fortune(card, target)
	var data: Dictionary = GameData.get_skill(card.skill_id)
	var name: String = _tr("SKILL_%s_NAME" % card.skill_id.to_upper())
	if card.kind == DraftCard.Kind.NEW_SKILL:
		var tags: PackedStringArray = []
		for tag: Variant in data.get("tags", []):
			tags.append(_tr("TAG_%s" % str(tag).to_upper()))
		# 詠唱與冷卻以目前的角色數值計算（學會後的實際值）；瞬發的不寫詠唱。
		var preview: SkillInstance = SkillInstance.new(data, null)
		var cast: float = preview.cast_time(target.stats)
		if cast > 0.0:
			tags.append(_tr("UI_CARD_CAST") % _seconds(cast))
		tags.append(_tr("UI_CARD_COOLDOWN") % _seconds(preview.cooldown(target.stats)))
		# 品質加成併在品質那一行（「優良・傷害 +5%」）：說明常有兩行，再加一行會把卡片撐出去。
		var quality: String = _tr(QUALITY_KEYS[clampi(card.quality, 0, QUALITY_KEYS.size() - 1)])
		if card.value > 0.0:
			var bonus: String = affix_line(SkillQuality.stat(preview), card.value)
			quality = _tr("UI_CARD_QUALITY_BONUS") % [quality, bonus]
		return {
			"kind": _tr("UI_CARD_KIND_SKILL"),
			"badge": _tr("UI_CARD_NEW"),
			"name": name,
			"subtitle": "・".join(tags),
			"traits": SkillLabels.card_text(data),
			"body": _tr("SKILL_%s_DESC" % card.skill_id.to_upper()),
			"quality": quality,
		}
	var level: int = target.attack.level
	if card.skill_id != target.attack.id:
		var skill: SkillInstance = target.skills.get_skill(card.skill_id)
		level = skill.level if skill != null else 1
	return {
		"kind": _tr("UI_CARD_KIND_AFFIX"),
		"badge": "",
		"name": name,
		"subtitle":
		(
			"%s・%s"
			% [
				_tr("TAG_%s" % str(data.get("skill_type", "")).to_upper()),
				_tr("UI_CARD_UPGRADE") % [level, level + 1]
			]
		),
		"traits": SkillLabels.card_text(data),
		"body": _affix_body(card, target),
		"quality": _affix_quality(card, target),
	}


## 強化卡的品質那一行；傳說 dual 時下一行列出組成（「傳說」換行「史詩 +20% + 稀有 +15%」），效果行寫合計（SX-27）。
static func _affix_quality(card: DraftCard, target: Battle) -> String:
	var quality: String = _tr(QUALITY_KEYS[clampi(card.quality, 0, QUALITY_KEYS.size() - 1)])
	var parts: PackedFloat32Array = DraftPool.legendary_parts(
		target.draft_context(), card.affix_id, card.quality
	)
	# 被數量上限夾過的卡（S1.5-05）：組成對不上卡面的數值，只寫品質。
	if parts.is_empty() or not is_equal_approx(parts[0] + parts[1], card.value):
		return quality
	return (
		_tr("UI_CARD_QUALITY_DUAL")
		% [
			quality,
			_tr(QUALITY_KEYS[QualityModel.QUALITY_EPIC]),
			affix_amount(card.affix_id, parts[0]),
			_tr(QUALITY_KEYS[QualityModel.QUALITY_RARE]),
			affix_amount(card.affix_id, parts[1]),
		]
	)


## 強化卡的效果行；數量卡的品質另給傷害時多一行（例：「數量 +1」下面一行「傷害 +5%」）。
static func _affix_body(card: DraftCard, target: Battle) -> String:
	var body: String = affix_line(card.affix_id, card.value)
	var extra: float = DraftPool.affix_quality_damage(
		target.affix_table, card.affix_id, card.quality
	)
	if extra > 0.0:
		body += "\n" + affix_line(SkillInstance.AFFIX_DAMAGE, extra)
	return body


## 道具卡的文字：新的寫「新！」，已持有的寫「+1」與等級變化，效果行後面附上升級後的合計。
static func describe_item(card: DraftCard, target: Battle) -> Dictionary:
	var inventory: RunInventory = target.inventory
	var data: Dictionary = inventory.data_of(card.item_id)
	var body: String = ItemText.effect_line(data, card.value)
	var extra: String = ItemText.extra_line(data, card.quality)
	if not extra.is_empty():
		body += "\n" + extra
	var subtitle: String = ItemText.category_of(data)
	if card.upgrade:
		var level: int = inventory.level_of(card.item_id)
		subtitle = _tr("UI_CHEST_UPGRADE") % [level, level + 1]
		var total: float = inventory.totals.get(card.item_id, 0.0) + card.value
		body += "\n" + _tr("UI_CHEST_TOTAL") % ItemText.effect_line(data, total)
	return {
		"kind": ItemText.category_of(data),
		"badge": _tr("UI_CARD_UPGRADE_BADGE") if card.upgrade else _tr("UI_CARD_NEW"),
		"name": ItemText.name_of(card.item_id),
		"subtitle": subtitle,
		"body": body,
		"quality": _tr(QUALITY_KEYS[clampi(card.quality, 0, QUALITY_KEYS.size() - 1)]),
	}


## 神祇卡：「神祇」、新的寫「新！」、精煉寫「精煉」與層數變化；效果寫選了之後的數值。
static func describe_god(card: DraftCard, target: Battle) -> Dictionary:
	var god: GodModifier = GodModifier.create(target.god_table.get(card.item_id, {}))
	var subtitle: String = ""
	if god != null:
		var skill_id: String = god.skill_id
		subtitle = _tr("UI_GOD_TRANSFORMS") % _tr("SKILL_%s_NAME" % skill_id.to_upper())
		if card.upgrade and target.god != null:
			god.refine = target.god.refine + 1
			subtitle = _tr("UI_GOD_REFINE") % [target.god.refine, god.refine]
	var warning: String = swap_warning(target, card.item_id)
	var swap: bool = not warning.is_empty()
	var badge: String = _tr("UI_GOD_REFINE_BADGE") if card.upgrade else _tr("UI_CARD_NEW")
	return {
		"kind": _tr("UI_CARD_KIND_GOD"),
		"badge": _tr("UI_GOD_SWAP_BADGE") if swap else badge,
		"name": GodModifier.name_of(card.item_id),
		"subtitle": subtitle,
		"body": god.description() if god != null else "",
		"warning": warning,
		"quality": _tr(QUALITY_KEYS[clampi(card.quality, 0, QUALITY_KEYS.size() - 1)]),
	}


## 一般神祇卡：效果寫這張卡的詞條與數值；這個詞條已經拿過時附上選了之後的合計。
static func describe_blessing(card: DraftCard, target: Battle) -> Dictionary:
	var data: Dictionary = target.god_table.get(card.item_id, {})
	var affix: Dictionary = RunBlessings.affix_of(data, card.affix_id)
	var body: String = ItemText.effect_line(affix, card.value)
	var total: float = target.blessings.total_of(card.item_id, card.affix_id)
	if total > 0.0:
		body += "\n" + _tr("UI_CHEST_TOTAL") % ItemText.effect_line(affix, total + card.value)
	var attribute: String = str(data.get("attribute", ""))
	var warning: String = swap_warning(target, card.item_id)
	var badge: String = _tr("UI_CARD_UPGRADE_BADGE") if card.upgrade else _tr("UI_CARD_NEW")
	return {
		"kind": _tr("UI_CARD_KIND_GOD"),
		"badge": _tr("UI_GOD_SWAP_BADGE") if not warning.is_empty() else badge,
		"warning": warning,
		"name": GodModifier.name_of(card.item_id),
		"subtitle": _tr("UI_GOD_DOMAIN") % _tr("ITEM_STAT_%s" % attribute.to_upper()),
		"body": body,
		"quality": _tr(QUALITY_KEYS[clampi(card.quality, 0, QUALITY_KEYS.size() - 1)]),
	}


## 雙效神祇卡（SX-30）：效果每個詞條一行（兩個同時給）；拿過時每行後面附上選了之後的合計。
static func describe_fortune(card: DraftCard, target: Battle) -> Dictionary:
	var data: Dictionary = target.god_table.get(card.item_id, {})
	var lines: PackedStringArray = []
	var affixes: Array[Dictionary] = RunBlessings.affixes_of(data)
	for k: int in mini(affixes.size(), card.values.size()):
		var affix: Dictionary = affixes[k]
		var line: String = ItemText.effect_line(affix, card.values[k])
		var total: float = target.blessings.total_of(card.item_id, str(affix.get("stat", "")))
		if total > 0.0:
			line += _tr("UI_CHEST_TOTAL") % ItemText.amount_text(affix, total + card.values[k])
		lines.append(line)
	var warning: String = swap_warning(target, card.item_id)
	var badge: String = _tr("UI_CARD_UPGRADE_BADGE") if card.upgrade else _tr("UI_CARD_NEW")
	return {
		"kind": _tr("UI_CARD_KIND_GOD"),
		"badge": _tr("UI_GOD_SWAP_BADGE") if not warning.is_empty() else badge,
		"warning": warning,
		"name": GodModifier.name_of(card.item_id),
		"subtitle": _tr("UI_GOD_FORTUNE"),
		"body": "\n".join(lines),
		"quality": _tr(QUALITY_KEYS[clampi(card.quality, 0, QUALITY_KEYS.size() - 1)]),
	}


## 變換神祇（SX-07：一局只能一位）：已經有另一位神祇時，寫出被取代的神祇與失去的東西
## （轉化神祇：精煉歸零；一般神祇：拿過的張數全部移除）。沒有要取代的時回傳空字串。
static func swap_warning(target: Battle, god_id: String) -> String:
	var held: String = GodSlot.held(target)
	if held.is_empty() or held == god_id:
		return ""
	# 只寫名字，不寫稱號（「提爾（處刑之神）」→「提爾」）。
	var short_name: String = GodModifier.name_of(held).get_slice("（", 0)
	if target.god != null:
		return _tr("UI_GOD_SWAP") % [short_name, target.god.refine]
	return _tr("UI_GOD_SWAP_BLESSING") % [short_name, target.blessings.count_of(held)]


## 詞條與數值，例如「傷害 +18%」「冷卻縮減 +7.5」「投射物 +1」。
static func affix_line(affix_id: String, value: float) -> String:
	var label: String = _tr(SkillTooltip.AFFIX_KEYS.get(affix_id, affix_id))
	return "%s %s" % [label, affix_amount(affix_id, value)]


## 詞條數值的寫法（不含名稱）：數量「+1」、冷卻點數「+7.5」、其餘百分比「+12.5%」。
static func affix_amount(affix_id: String, value: float) -> String:
	if affix_id in SkillInstance.COUNT_AFFIXES:
		return "+%d" % roundi(value)
	if affix_id == SkillInstance.AFFIX_COOLDOWN:
		return "+%s" % SkillTooltip.points_text(value)
	return "+%s%%" % _percent(value)


static func frame_color(card: DraftCard) -> Color:
	return QUALITY_COLORS[clampi(card.quality, 0, QUALITY_COLORS.size() - 1)]


func _build_card(index: int, card: DraftCard, texts: Dictionary) -> Button:
	var color: Color = frame_color(card)
	var glow: int = GLOW_BASE + (maxi(card.quality, 0) * GLOW_PER_QUALITY)
	var button: Button = Button.new()
	button.custom_minimum_size = CARD_SIZE
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_stylebox_override("normal", _card_style(CARD_COLOR, color, glow))
	button.add_theme_stylebox_override("hover", _card_style(CARD_HOVER_COLOR, color, glow + 6))
	button.add_theme_stylebox_override("pressed", _card_style(CARD_HOVER_COLOR, color, glow))
	button.pressed.connect(choose.bind(index))
	var content: VBoxContainer = VBoxContainer.new()
	content.set_anchors_preset(Control.PRESET_FULL_RECT)
	content.offset_left = 22.0
	content.offset_right = -22.0
	content.offset_top = 18.0
	content.offset_bottom = -18.0
	content.add_theme_constant_override("separation", 10)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(content)
	var top: HBoxContainer = HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(top)
	top.add_child(_label(SMALL_FONT_SIZE, str(index + 1)))
	var focus: Label = _label(SMALL_FONT_SIZE, str(texts.get("focus", "")))
	focus.add_theme_color_override("font_color", FOCUS_COLOR)
	top.add_child(focus)
	var kind: Label = _label(SMALL_FONT_SIZE, str(texts["kind"]))
	kind.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(kind)
	var badge: Label = _label(SMALL_FONT_SIZE, str(texts["badge"]))
	badge.add_theme_color_override("font_color", NEW_BADGE_COLOR)
	top.add_child(badge)
	# 圖示放在名稱左邊（同一列），讓出高度給技能標示的兩行。
	var name_row: HBoxContainer = HBoxContainer.new()
	name_row.alignment = BoxContainer.ALIGNMENT_CENTER
	name_row.add_theme_constant_override("separation", int(NAME_ROW_GAP))
	name_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(name_row)
	var icon: TextureRect = TextureRect.new()
	icon.texture = ICON
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.custom_minimum_size = ICON_SIZE
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_row.add_child(icon)
	# 名稱太長（雙效神祇的全名）時縮小字級，不截斷。
	var name_label: Label = _label(NAME_FONT_SIZE, str(texts["name"]))
	_fit_font(name_label, CARD_SIZE.x - CARD_TEXT_MARGIN - ICON_SIZE.x - NAME_ROW_GAP)
	name_row.add_child(name_label)
	content.add_child(_label(SMALL_FONT_SIZE, str(texts["subtitle"])))
	var traits: String = str(texts.get("traits", ""))
	if not traits.is_empty():
		var traits_label: Label = _label(TRAITS_FONT_SIZE, traits)
		traits_label.add_theme_color_override("font_color", TRAITS_COLOR)
		content.add_child(traits_label)
	content.add_child(HSeparator.new())
	var body: Label = _label(FONT_SIZE, str(texts["body"]))
	body.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	body.custom_minimum_size = Vector2(CARD_SIZE.x - 60.0, 0.0)
	content.add_child(body)
	var warning: String = str(texts.get("warning", ""))
	var quality: Label = _label(
		FONT_SIZE, warning if not warning.is_empty() else str(texts["quality"])
	)
	quality.add_theme_color_override(
		"font_color", NEW_BADGE_COLOR if not warning.is_empty() else color
	)
	content.add_child(quality)
	return button


## 一張卡下方的「重抽」「專注」「放逐」。
func _build_privilege_row(index: int) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var buttons: Dictionary = {}
	for id: String in [DraftPrivileges.REROLL_CARD, DraftPrivileges.FOCUS, DraftPrivileges.BANISH]:
		var button: Button = _privilege_button(id, index)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(button)
		buttons[id] = button
	privilege_buttons.append(buttons)
	return row


func _privilege_button(id: String, index: int) -> Button:
	var button: Button = Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(0.0, PRIVILEGE_BUTTON_HEIGHT)
	button.add_theme_font_size_override("font_size", PRIVILEGE_FONT_SIZE)
	button.pressed.connect(func() -> void: use_privilege(id, index))
	return button


## 按鈕上的剩餘次數與能不能用。
func _refresh_privileges() -> void:
	var privileges: DraftPrivileges = battle.privileges
	reroll_all_button.text = (
		tr("UI_PRIVILEGE_REROLL_ALL") % privileges.uses(DraftPrivileges.REROLL_ALL)
	)
	reroll_all_button.disabled = not DraftActions.can_reroll_all(battle)
	for k: int in privilege_buttons.size():
		var buttons: Dictionary = privilege_buttons[k]
		var reroll: Button = buttons[DraftPrivileges.REROLL_CARD]
		reroll.text = tr("UI_PRIVILEGE_REROLL") % privileges.uses(DraftPrivileges.REROLL_CARD)
		reroll.disabled = not DraftActions.can_reroll_card(battle, k)
		var focus: Button = buttons[DraftPrivileges.FOCUS]
		focus.text = tr("UI_PRIVILEGE_FOCUS") % privileges.uses(DraftPrivileges.FOCUS)
		focus.disabled = not DraftActions.can_focus(battle, k)
		var banish: Button = buttons[DraftPrivileges.BANISH]
		banish.text = tr("UI_PRIVILEGE_BANISH") % privileges.uses(DraftPrivileges.BANISH)
		banish.disabled = not DraftActions.can_banish(battle, k)


static func _card_style(background: Color, border: Color, glow: int) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(BORDER_WIDTH)
	style.set_corner_radius_all(14)
	style.shadow_color = Color(border, 0.55)
	style.shadow_size = glow
	return style


## 單行文字放不下 max_width 時，字級從目前的值往下縮（最小 NAME_MIN_FONT_SIZE）。
static func _fit_font(label: Label, max_width: float) -> void:
	var font: Font = label.get_theme_default_font()
	var fitted: int = label.get_theme_font_size("font_size")
	while (
		fitted > NAME_MIN_FONT_SIZE
		and font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fitted).x > max_width
	):
		fitted -= 1
	label.add_theme_font_size_override("font_size", fitted)


func _label(font_size: int, text: String) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


static func _percent(value: float) -> String:
	var text: String = "%.1f" % (value * 100.0)
	return text.trim_suffix(".0")


## 秒數的寫法：最多一位小數（0.6、5）。
static func _seconds(value: float) -> String:
	return ("%.1f" % value).trim_suffix(".0")


static func _tr(key: String) -> String:
	return TranslationServer.translate(key)
