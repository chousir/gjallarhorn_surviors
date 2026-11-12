class_name DamageStatsPanel
extends PanelContainer
## 傷害統計面板（S1.4-02）：K 鍵或按鈕開關，列出本局各技能的總傷害、DPS、佔比與合計。
## 開著的時候每 REFRESH_INTERVAL 秒更新一次（資料來自 DamageReport）。灰盒：預設主題，文字走翻譯表。

const REFRESH_INTERVAL: float = 0.25
const FONT_SIZE: int = 22
const WIDTH: float = 520.0

var battle: Battle
var title: Label
var body: Label

var _timer: float = 0.0


func setup(owner_battle: Battle) -> void:
	battle = owner_battle
	visible = false
	custom_minimum_size = Vector2(WIDTH, 0.0)
	var column: VBoxContainer = VBoxContainer.new()
	add_child(column)
	title = _label()
	title.text = tr("UI_STATS_TITLE")
	column.add_child(title)
	body = _label()
	column.add_child(body)


func toggle() -> void:
	visible = not visible
	if visible:
		refresh()


func tick(delta: float) -> void:
	if not visible:
		return
	_timer -= delta
	if _timer <= 0.0:
		_timer = REFRESH_INTERVAL
		refresh()


## 重算內容：每個技能一行，最後一行合計。
func refresh() -> void:
	var run: RunState = battle.run
	var rows: Array[Dictionary] = DamageReport.rows(run.damage_by_source, run.elapsed)
	var lines: PackedStringArray = []
	for row: Dictionary in rows:
		var name_key: String = "SKILL_%s_NAME" % str(row[DamageReport.KEY_ID]).to_upper()
		lines.append(
			(
				tr("UI_STATS_ROW")
				% [
					tr(name_key),
					float(row[DamageReport.KEY_TOTAL]),
					float(row[DamageReport.KEY_DPS]),
					float(row[DamageReport.KEY_SHARE]) * 100.0
				]
			)
		)
	if lines.is_empty():
		lines.append(tr("UI_STATS_EMPTY"))
	else:
		var sum: float = DamageReport.total(run.damage_by_source)
		lines.append(tr("UI_STATS_TOTAL") % [sum, sum / run.elapsed if run.elapsed > 0.0 else 0.0])
	body.text = "\n".join(lines)


func _label() -> Label:
	var label: Label = Label.new()
	label.add_theme_font_size_override("font_size", FONT_SIZE)
	return label
