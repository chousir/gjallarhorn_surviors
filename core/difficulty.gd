class_name DifficultySettings
extends RefCounted
## 五項難度滑桿（S1.8-02，03-formulas.md 第 15 節）。
## 每個滑桿的位置 t 在 0～1，倍率在平衡區段 difficulty 範圍內線性內插。
## 套用的地方：敵人數量 → 生成率與同時上限、事件的數量；敵人傷害 → 怪物的接觸傷害、投射物與頭目攻擊；
## 敵人血量 → 怪物 HP；敵人速度 → 怪物移速；事件 → 事件的數量與頻率、菁英的頻率。
## 不依賴場景樹。

const ENEMY_COUNT: String = "enemy_count"
const ENEMY_DAMAGE: String = "enemy_damage"
const ENEMY_HP: String = "enemy_hp"
const ENEMY_SPEED: String = "enemy_speed"
const EVENTS: String = "events"
## 每項全滿時的戰利品加成（20%【規格 S1.8-03】）在平衡區段 difficulty 的這個鍵。
const LOOT_PER_SLIDER_KEY: String = "loot_bonus_per_slider"
## 滑桿的順序（戰利品加成依這個順序把位置交給 Formulas.loot_bonus）。
const KEYS: PackedStringArray = [ENEMY_COUNT, ENEMY_DAMAGE, ENEMY_HP, ENEMY_SPEED, EVENTS]

## 滑桿 ID → 位置（0～1）。
var positions: Dictionary[String, float] = {}
## 每個滑桿全滿時的戰利品加成。
var loot_bonus_per_slider: float = 0.0
var _ranges: Dictionary[String, Vector2] = {}


## config：平衡區段 difficulty（滑桿 ID → [最小倍率, 最大倍率]，加上 loot_bonus_per_slider）。
## 所有滑桿從 0 開始（預設難度）。
func _init(config: Dictionary = {}) -> void:
	loot_bonus_per_slider = float(config.get(LOOT_PER_SLIDER_KEY, 0.0))
	for key: String in KEYS:
		var range_value: Variant = config.get(key, [1.0, 1.0])
		var values: Array = range_value if range_value is Array else [1.0, 1.0]
		var low: float = float(values[0]) if values.size() > 0 else 1.0
		var high: float = float(values[1]) if values.size() > 1 else low
		_ranges[key] = Vector2(low, high)
		positions[key] = 0.0


## 設定一個滑桿的位置（夾在 0～1）。
func set_position(key: String, value: float) -> void:
	if positions.has(key):
		positions[key] = clampf(value, 0.0, 1.0)


## 一個滑桿目前的倍率。
func multiplier(key: String) -> float:
	var span: Vector2 = _ranges.get(key, Vector2.ONE)
	return lerpf(span.x, span.y, positions.get(key, 0.0))


## 一個滑桿單獨帶來的戰利品加成（統領介面每一列旁邊的「+n% 戰利品」）。
func slider_loot_bonus(key: String) -> float:
	return Formulas.loot_bonus(PackedFloat32Array([positions.get(key, 0.0)]), loot_bonus_per_slider)


## 目前的位置（滑桿 ID → 0～1），存檔與場景之間傳遞用。
func to_dict() -> Dictionary:
	var result: Dictionary = {}
	for key: String in KEYS:
		result[key] = positions[key]
	return result


## 套用 to_dict 的結果；沒有的滑桿回到 0、不認得的鍵忽略、值夾在 0～1。
func load_positions(values: Dictionary) -> void:
	for key: String in KEYS:
		var value: Variant = values.get(key, 0.0)
		set_position(key, float(value) if (value is float or value is int) else 0.0)


## 全部回到 0（預設難度）。
func reset() -> void:
	for key: String in KEYS:
		positions[key] = 0.0


## 戰利品加成（03-formulas.md 第 15 節）。
func loot_bonus() -> float:
	var sliders: PackedFloat32Array = []
	for key: String in KEYS:
		sliders.append(positions[key])
	return Formulas.loot_bonus(sliders, loot_bonus_per_slider)
