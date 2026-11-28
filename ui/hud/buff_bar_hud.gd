class_name BuffBarHud
extends HBoxContainer
## 增益圖示列（SV-03）：左上角頭像框裡、經驗條下面，列出目前生效的增益，每格一個名稱與
## 一個角標（剩餘秒數、精煉層數、護盾量）。灰盒：文字格子；正式圖示在階段 8。
## 內容由 entries(battle) 產生（可在 headless 測試裡檢查），只有內容改變時才重建格子。
##
## 列出的增益：
## - 增益技能（BuffBehavior）生效中：技能名，角標 = 剩餘秒數（無條件進位）。
## - 本局的轉化神祇：神祇名（不含稱號），角標 = 精煉層數（「+n」，沒有精煉時不寫）；
##   芬里爾之血這類有觸發條件的，條件成立時框線變亮。
## - 護盾（神祇馬格尼等）：「護盾」，角標 = 目前護盾量。
## - 限時藥水（SX-31，RunPotions）：藥水名，角標 = 剩餘秒數，亮框；依取得順序。
## - 玩家的異常狀態（PlayerStatuses：緩速、定身、燃燒等）：狀態名，角標 = 剩餘秒數，紅框。

const SLOT_SIZE: Vector2 = Vector2(92.0, 46.0)
const NAME_FONT_SIZE: int = 15
const BADGE_FONT_SIZE: int = 15
const SLOT_COLOR: Color = Color(0.1, 0.12, 0.16, 0.88)
const BORDER: Color = Color(0.5, 0.6, 0.75)
const ACTIVE_BORDER: Color = Color(1.0, 0.85, 0.35)
const DEBUFF_BORDER: Color = Color(1.0, 0.35, 0.3)
## entries 每一筆的欄位。
const KEY_NAME: String = "name"
const KEY_BADGE: String = "badge"
const KEY_ACTIVE: String = "active"
const KEY_DEBUFF: String = "debuff"

var slots: Array[PanelContainer] = []
## 目前顯示的內容（情境用）。
var shown: Array[Dictionary] = []

var _signature: String = "?"


func _init() -> void:
	add_theme_constant_override("separation", 6)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## 每幀呼叫：內容改變時才重建格子。
func refresh(battle: Battle) -> void:
	var list: Array[Dictionary] = entries(battle)
	var signature: String = str(list)
	if signature == _signature:
		return
	_signature = signature
	shown = list
	for slot: PanelContainer in slots:
		remove_child(slot)
		slot.queue_free()
	slots.clear()
	for entry: Dictionary in list:
		var slot: PanelContainer = _slot(entry)
		add_child(slot)
		slots.append(slot)


## 目前生效的增益（順序：增益技能、神祇、護盾、藥水、異常狀態）。
static func entries(battle: Battle) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for skill: SkillInstance in battle.skills.skills:
		if skill.behavior is BuffBehavior and BuffBehavior.is_active(skill):
			(
				list
				. append(
					{
						KEY_NAME: SkillTooltip.tr_key("SKILL_%s_NAME" % skill.id.to_upper()),
						KEY_BADGE: str(ceili(skill.effect_remaining)),
						KEY_ACTIVE: true,
					}
				)
			)
	var god: GodModifier = battle.god
	if god != null:
		var triggered: bool = god is GodLowHpFrenzy and (god as GodLowHpFrenzy).frenzied()
		(
			list
			. append(
				{
					KEY_NAME: BlessingBarHud.short_name(god.id),
					KEY_BADGE: "+%d" % god.refine if god.refine > 0 else "",
					KEY_ACTIVE: triggered,
				}
			)
		)
	if battle.run.shield > 0.0:
		(
			list
			. append(
				{
					KEY_NAME: SkillTooltip.tr_key("UI_BUFF_SHIELD"),
					KEY_BADGE: str(ceili(battle.run.shield)),
					KEY_ACTIVE: true,
				}
			)
		)
	for potion_id: String in battle.potions.remaining:
		(
			list
			. append(
				{
					KEY_NAME: SkillTooltip.tr_key("POTION_%s_NAME" % potion_id.to_upper()),
					KEY_BADGE: str(ceili(battle.potions.remaining[potion_id])),
					KEY_ACTIVE: true,
				}
			)
		)
	for key: String in battle.player_statuses.active:
		(
			list
			. append(
				{
					KEY_NAME: SkillTooltip.tr_key("PLAYER_STATUS_%s" % key.to_upper()),
					KEY_BADGE: str(ceili(battle.player_statuses.remaining(key))),
					KEY_ACTIVE: false,
					KEY_DEBUFF: true,
				}
			)
		)
	return list


func _slot(entry: Dictionary) -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = SLOT_SIZE
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = SLOT_COLOR
	var debuff: bool = bool(entry.get(KEY_DEBUFF, false))
	style.border_color = (
		DEBUFF_BORDER if debuff else (ACTIVE_BORDER if bool(entry[KEY_ACTIVE]) else BORDER)
	)
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	panel.add_theme_stylebox_override("panel", style)
	var name_label: Label = _label(NAME_FONT_SIZE)
	name_label.text = str(entry[KEY_NAME])
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	panel.add_child(name_label)
	var badge: Label = _label(BADGE_FONT_SIZE)
	badge.text = str(entry[KEY_BADGE])
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	badge.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	badge.add_theme_color_override("font_color", DEBUFF_BORDER if debuff else ACTIVE_BORDER)
	panel.add_child(badge)
	return panel


static func _label(font_size: int) -> Label:
	var label: Label = Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 4)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
