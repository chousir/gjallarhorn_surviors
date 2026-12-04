class_name DamageNumberView
extends Node3D
## 把 DamageNumberManager 的傷害數字畫出來：固定數量的 Label3D（物件池），格位一對一，
## 執行中不建立也不刪除節點。格位被重新使用時才更新文字；位置逐幀上升、透明度逐漸淡出。

const FONT_SIZE: int = 56
const OUTLINE_SIZE: int = 14
const PIXEL_SIZE: float = 0.01
const COLOR: Color = Color(1.0, 0.95, 0.8)
const CRIT_COLOR: Color = Color(1.0, 0.75, 0.2)
const MISS_COLOR: Color = Color(0.75, 0.85, 1.0)
const DOT_COLOR: Color = Color(1.0, 0.55, 0.35)
## 玩家受傷：紅色、略大。
const PLAYER_HIT_COLOR: Color = Color(1.0, 0.2, 0.2)
const PLAYER_HIT_SCALE: float = 1.15
const DOT_SCALE: float = 0.8
const CRIT_SCALE: float = 1.4
## 「Miss」的翻譯鍵。
const MISS_TEXT_KEY: String = "UI_COMBAT_MISS"
const OUTLINE_COLOR: Color = Color(0.1, 0.05, 0.0)
## 剩下這個比例的時間才開始淡出。
const FADE_PORTION: float = 0.4
## 外觀設定（data/engine/appearance.json）裡屬性相剋的數字樣式。
const AFFINITY_KEY: String = "damage_number_affinity"
## 外觀設定裡被頭目的階段門檻擋掉的數字樣式。
const VOIDED_KEY: String = "damage_number_voided"

var _manager: DamageNumberManager
var _labels: Array[Label3D] = []
var _shown_serials: PackedInt32Array = []
var _weak_color: Color = COLOR
var _weak_scale: float = 1.0
var _resisted_color: Color = COLOR
var _resisted_scale: float = 1.0
var _voided_color: Color = COLOR
var _voided_scale: float = 1.0


func setup(manager: DamageNumberManager) -> void:
	_manager = manager
	var affinity: Dictionary = GameData.appearance.get(AFFINITY_KEY, {})
	_weak_color = Color(str(affinity.get("weak_color", COLOR.to_html(false))))
	_weak_scale = float(affinity.get("weak_scale", 1.0))
	_resisted_color = Color(str(affinity.get("resisted_color", COLOR.to_html(false))))
	_resisted_scale = float(affinity.get("resisted_scale", 1.0))
	var voided: Dictionary = GameData.appearance.get(VOIDED_KEY, {})
	_voided_color = Color(str(voided.get("color", COLOR.to_html(false))))
	_voided_scale = float(voided.get("scale", 1.0))
	_shown_serials.resize(manager.capacity)
	_shown_serials.fill(-1)
	for slot: int in manager.capacity:
		var label: Label3D = Label3D.new()
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = true
		label.font_size = FONT_SIZE
		label.outline_size = OUTLINE_SIZE
		label.pixel_size = PIXEL_SIZE
		label.modulate = COLOR
		label.outline_modulate = OUTLINE_COLOR
		label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		label.visible = false
		add_child(label)
		_labels.append(label)


func sync() -> void:
	var lifetime: float = _manager.lifetime
	var fade_time: float = lifetime * FADE_PORTION
	for slot: int in _manager.capacity:
		var label: Label3D = _labels[slot]
		if not _manager.is_active(slot):
			label.visible = false
			continue
		if _shown_serials[slot] != _manager.serials[slot]:
			_shown_serials[slot] = _manager.serials[slot]
			_style(label, _manager.kinds[slot], _manager.values[slot])
		var position: Vector2 = _manager.positions[slot]
		label.position = Vector3(position.x, _manager.height_of(slot), position.y)
		var remaining: float = lifetime - _manager.ages[slot]
		var alpha: float = clampf(remaining / fade_time, 0.0, 1.0) if fade_time > 0.0 else 1.0
		label.modulate.a = alpha
		label.outline_modulate.a = alpha
		label.visible = true


## 目前畫出來的數字數量（情境用）。
func visible_count() -> int:
	var shown: int = 0
	for label: Label3D in _labels:
		if label.visible:
			shown += 1
	return shown


## 目前畫出來的某一種數字的數量（情境用）。
func visible_count_of(kind: int) -> int:
	var shown: int = 0
	for slot: int in _manager.capacity:
		if _labels[slot].visible and _manager.kinds[slot] == kind:
			shown += 1
	return shown


## 依數字種類設定文字、顏色與大小（只在格位被重新使用時呼叫）。
func _style(label: Label3D, kind: int, value: float) -> void:
	match kind:
		DamageNumberManager.KIND_CRIT:
			label.text = str(roundi(value))
			label.modulate = CRIT_COLOR
			label.scale = Vector3.ONE * CRIT_SCALE
		DamageNumberManager.KIND_DOT:
			label.text = str(roundi(value))
			label.modulate = DOT_COLOR
			label.scale = Vector3.ONE * DOT_SCALE
		DamageNumberManager.KIND_WEAK:
			label.text = str(roundi(value))
			label.modulate = _weak_color
			label.scale = Vector3.ONE * _weak_scale
		DamageNumberManager.KIND_RESISTED:
			label.text = str(roundi(value))
			label.modulate = _resisted_color
			label.scale = Vector3.ONE * _resisted_scale
		DamageNumberManager.KIND_VOIDED:
			label.text = str(roundi(value))
			label.modulate = _voided_color
			label.scale = Vector3.ONE * _voided_scale
		DamageNumberManager.KIND_PLAYER_HIT:
			label.text = str(roundi(value))
			label.modulate = PLAYER_HIT_COLOR
			label.scale = Vector3.ONE * PLAYER_HIT_SCALE
		DamageNumberManager.KIND_MISS:
			label.text = tr(MISS_TEXT_KEY)
			label.modulate = MISS_COLOR
			label.scale = Vector3.ONE
		_:
			label.text = str(roundi(value))
			label.modulate = COLOR
			label.scale = Vector3.ONE
