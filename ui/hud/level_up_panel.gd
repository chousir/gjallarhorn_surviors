class_name LevelUpPanel
extends Control
## 升級三選一的介面（SV-06、SV-07，WP3.1）。灰盒：程式建立、預設字型、品質用外框顏色與光暈。
## - 標題「升級！」、本級加成（傷害、最大 HP）、技能欄圖示列（普攻 + 4 格，和下方技能列同一個元件
##   SkillBarHud，滑鼠停留顯示 SkillTooltip；WP3A.5）、三張卡、提示「選一張卡片（1–3）」。
## - 新技能卡：「技能」標籤、「新！」、名稱、類型・詠唱・冷卻（瞬發不寫詠唱）、說明；強化卡：「強化」標籤、技能名、等級變化、
##   詞條與數值、品質名稱。品質色：普通白、優良綠、稀有藍、史詩紫、傳說橘（05-art-direction.md）。
## - 滑鼠點卡片或按 1／2／3（含數字鍵盤）選擇。顯示期間戰鬥停止（Battle.awaiting_draft）。
## 每幀由 BattleHud 呼叫 sync()：有待處理的升級就顯示（連續升多級時選完一張接著顯示下一組）。
## 寶箱（WP3.2）共用這個面板：標題「寶箱」、花費、道具列「道具 n／5」（取代技能欄圖示列）、三張道具卡
## （類別、「新！」或「+1」、名稱、等級變化、效果、品質）。同一步同時有升級與寶箱時先顯示升級
## （Battle.draft_mode），所以 1／2／3 只由這一個面板處理。

const CARD_SIZE: Vector2 = Vector2(380.0, 420.0)
## 欄位的下緣留給技能列與 HP 條。
const BOTTOM_RESERVED: float = 220.0
const ICON_SIZE: Vector2 = Vector2(96.0, 96.0)
const TITLE_FONT_SIZE: int = 64
const FONT_SIZE: int = 26
const NAME_FONT_SIZE: int = 34
const SMALL_FONT_SIZE: int = 22
const DIM_COLOR: Color = Color(0.0, 0.0, 0.0, 0.6)
const CARD_COLOR: Color = Color(0.12, 0.13, 0.17, 0.96)
const CARD_HOVER_COLOR: Color = Color(0.17, 0.18, 0.24, 0.98)
## 新技能卡（沒有品質）的外框色。
const NEW_SKILL_COLOR: Color = Color(0.55, 0.78, 1.0)
const NEW_BADGE_COLOR: Color = Color(1.0, 0.45, 0.5)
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
## 光暈大小：品質越高越大（新技能卡用 BASE）。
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
## 每張卡的文字（測試與情境用）：{kind, badge, name, subtitle, body, quality}。
var card_texts: Array[Dictionary] = []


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
	for k: int in drawn.size():
		var texts: Dictionary = describe(drawn[k], battle)
		card_texts.append(texts)
		var card: Button = _build_card(k, drawn[k], texts)
		card_row.add_child(card)
		cards.append(card)
	visible = true


func _show_level_bonus() -> void:
	var level: int = battle.run.level - battle.pending_levels + 1
	bonus_label.text = (
		tr("UI_LEVELUP_BONUS")
		% [
			level,
			_percent(
				(
					Formulas.run_level_damage_multiplier(level)
					- Formulas.run_level_damage_multiplier(level - 1)
				)
			),
			_percent(
				(
					(
						Formulas.run_level_hp_multiplier(level)
						/ Formulas.run_level_hp_multiplier(level - 1)
					)
					- 1.0
				)
			),
		]
	)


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
		return {
			"kind": _tr("UI_CARD_KIND_SKILL"),
			"badge": _tr("UI_CARD_NEW"),
			"name": name,
			"subtitle": "・".join(tags),
			"body": _tr("SKILL_%s_DESC" % card.skill_id.to_upper()),
			"quality": "",
		}
	var level: int = target.attack.level
	if card.skill_id != target.attack.id:
		var skill: SkillInstance = target.skills.get_skill(card.skill_id)
		level = skill.level if skill != null else 1
	return {
		"kind": _tr("UI_CARD_KIND_AFFIX"),
		"badge": "",
		"name": name,
		"subtitle": _tr("UI_CARD_UPGRADE") % [level, level + 1],
		"body": affix_line(card.affix_id, card.value),
		"quality": _tr(QUALITY_KEYS[clampi(card.quality, 0, QUALITY_KEYS.size() - 1)]),
	}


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


## 神祇卡（WP3.3）：「神祇」、新的寫「新！」、精煉寫「精煉」與層數變化；效果寫選了之後的數值。
static func describe_god(card: DraftCard, target: Battle) -> Dictionary:
	var god: GodModifier = GodModifier.create(target.god_table.get(card.item_id, {}))
	var subtitle: String = ""
	if god != null:
		var skill_id: String = god.skill_id
		subtitle = _tr("UI_GOD_TRANSFORMS") % _tr("SKILL_%s_NAME" % skill_id.to_upper())
		if card.upgrade and target.god != null:
			god.refine = target.god.refine + 1
			subtitle = _tr("UI_GOD_REFINE") % [target.god.refine, god.refine]
	return {
		"kind": _tr("UI_CARD_KIND_GOD"),
		"badge": _tr("UI_GOD_REFINE_BADGE") if card.upgrade else _tr("UI_CARD_NEW"),
		"name": GodModifier.name_of(card.item_id),
		"subtitle": subtitle,
		"body": god.description() if god != null else "",
		"quality": _tr(QUALITY_KEYS[clampi(card.quality, 0, QUALITY_KEYS.size() - 1)]),
	}


## 詞條與數值，例如「傷害 +18%」「冷卻縮減 +7.5」「數量 +1」。
static func affix_line(affix_id: String, value: float) -> String:
	var label: String = _tr(SkillTooltip.AFFIX_KEYS.get(affix_id, affix_id))
	if affix_id == SkillInstance.AFFIX_COUNT or affix_id == SkillInstance.AFFIX_TARGETS:
		return "%s +%d" % [label, roundi(value)]
	if affix_id == SkillInstance.AFFIX_COOLDOWN:
		return "%s +%s" % [label, SkillTooltip.points_text(value)]
	return "%s +%s%%" % [label, _percent(value)]


static func frame_color(card: DraftCard) -> Color:
	if card.kind == DraftCard.Kind.NEW_SKILL:
		return NEW_SKILL_COLOR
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
	var kind: Label = _label(SMALL_FONT_SIZE, str(texts["kind"]))
	kind.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(kind)
	var badge: Label = _label(SMALL_FONT_SIZE, str(texts["badge"]))
	badge.add_theme_color_override("font_color", NEW_BADGE_COLOR)
	top.add_child(badge)
	var icon: TextureRect = TextureRect.new()
	icon.texture = ICON
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.custom_minimum_size = ICON_SIZE
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(icon)
	content.add_child(_label(NAME_FONT_SIZE, str(texts["name"])))
	content.add_child(_label(SMALL_FONT_SIZE, str(texts["subtitle"])))
	content.add_child(HSeparator.new())
	var body: Label = _label(FONT_SIZE, str(texts["body"]))
	body.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	body.custom_minimum_size = Vector2(CARD_SIZE.x - 60.0, 0.0)
	content.add_child(body)
	var quality: Label = _label(FONT_SIZE, str(texts["quality"]))
	quality.add_theme_color_override("font_color", color)
	content.add_child(quality)
	return button


static func _card_style(background: Color, border: Color, glow: int) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(BORDER_WIDTH)
	style.set_corner_radius_all(14)
	style.shadow_color = Color(border, 0.55)
	style.shadow_size = glow
	return style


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
