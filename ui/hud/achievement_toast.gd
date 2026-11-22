class_name AchievementToast
extends VBoxContainer
## 成就達成的通知（WP6.1，S1.10-06）：畫面上方中央，一個成就一塊金框的牌子「成就達成：名稱　+n 傳頌點數」，
## 停留 HOLD 秒後淡出。主城（精煉成功）與遠征的結算畫面都用這個。點數要到吟遊史官領取，
## 所以第二行提示去領取。不攔滑鼠。

const HOLD: float = 4.0
const FADE: float = 0.6
const MAX_SHOWN: int = 4
## notify_compact 最多列幾個名稱。
const COMPACT_NAMES: int = 3
const TOP: float = 120.0
const WIDTH: float = 640.0
const TITLE_FONT_SIZE: int = 28
const NOTE_FONT_SIZE: int = 20
const PANEL_COLOR: Color = Color(0.1, 0.09, 0.06, 0.92)
const NOTE_COLOR: Color = Color(0.8, 0.78, 0.7)

## 目前顯示中的牌子（情境讀）。
var plates: Array[PanelContainer] = []
## 離畫面上緣的距離（加進場景樹之前設定；遠征的結算畫面放在結算面板下方）。
var top: float = TOP


func _ready() -> void:
	set_anchors_preset(Control.PRESET_CENTER_TOP)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	offset_top = top
	offset_left = -WIDTH * 0.5
	offset_right = WIDTH * 0.5
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 10)


## 顯示剛達成的成就（Achievements.newly_reached 的結果）；一次最多 MAX_SHOWN 塊，多的併成最後一塊。
func notify(ids: PackedStringArray, achievements: Achievements = null) -> void:
	if ids.is_empty():
		return
	var table: Achievements = (
		achievements if achievements != null else Achievements.from_game_data()
	)
	for k: int in mini(ids.size(), MAX_SHOWN):
		var title: String
		if k == MAX_SHOWN - 1 and ids.size() > MAX_SHOWN:
			title = tr("UI_ACH_TOAST_MORE") % (ids.size() - k)
		else:
			var index: int = table.find(ids[k])
			if index < 0:
				continue
			title = (
				tr("UI_ACH_TOAST") % [tr(Achievements.name_key(ids[k])), table.points_of(index)]
			)
		_add_plate(title)


## 一塊牌子列出全部（遠征的結算畫面下方只放得下一塊）：「成就達成：A、B、C 等 n 項　+m 傳頌點數」。
func notify_compact(ids: PackedStringArray, achievements: Achievements = null) -> void:
	var table: Achievements = (
		achievements if achievements != null else Achievements.from_game_data()
	)
	var names: PackedStringArray = []
	var points: int = 0
	for id: String in ids:
		var index: int = table.find(id)
		if index < 0:
			continue
		points += table.points_of(index)
		if names.size() < COMPACT_NAMES:
			names.append(tr(Achievements.name_key(id)))
	if names.is_empty():
		return
	var listed: String = "、".join(names)
	if ids.size() > COMPACT_NAMES:
		listed = tr("UI_ACH_TOAST_LIST_MORE") % [listed, ids.size()]
	_add_plate(tr("UI_ACH_TOAST") % [listed, points])


func _add_plate(title: String) -> void:
	var panel: PanelContainer = PanelContainer.new()
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = PANEL_COLOR
	style.border_color = FrontTheme.GOLD_COLOR
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(12)
	panel.add_theme_stylebox_override("panel", style)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(column)
	var head: Label = Label.new()
	head.text = title
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_theme_font_size_override("font_size", TITLE_FONT_SIZE)
	head.add_theme_color_override("font_color", FrontTheme.GOLD_COLOR)
	column.add_child(head)
	var note: Label = Label.new()
	note.text = tr("UI_ACH_TOAST_NOTE")
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.add_theme_font_size_override("font_size", NOTE_FONT_SIZE)
	note.add_theme_color_override("font_color", NOTE_COLOR)
	column.add_child(note)
	plates.append(panel)
	var tween: Tween = panel.create_tween()
	tween.tween_interval(HOLD)
	tween.tween_property(panel, "modulate:a", 0.0, FADE)
	tween.tween_callback(_remove.bind(panel))


func _remove(panel: PanelContainer) -> void:
	plates.erase(panel)
	panel.queue_free()
