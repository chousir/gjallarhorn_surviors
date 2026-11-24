class_name AttributeAllocation
extends RefCounted
## 素質配點（S1.2-02～03；03-formulas.md 第 1 節）：創角與角色面板共用。
## 每項素質從「下限」開始（創角時是初始值 1，角色面板時是已經存檔的值），用 points 點往上加；
## 每加 1 點的消耗依目前值遞增（平衡區段 attributes 的算式 point_cost），退回 1 點時退回同樣的消耗。
## 不依賴場景樹；平衡區段 attributes 區段由呼叫端傳進來。

## 六項素質目前的值（StatIds.ATTRIBUTES 的字串 → 值）。
var values: Dictionary[String, int] = {}
## 還沒用掉的點數。
var remaining: int = 0

var _floors: Dictionary[String, int] = {}
var _total_points: int = 0
var _max_value: int = 99
var _formulas: FormulaSet


## floors：每項素質的下限（缺的用 config.initial_value）；points：可以分配的點數；
## config：平衡區段 attributes 區段（point_cost、max_value、initial_value）。
func _init(floors: Dictionary, points: int, config: Dictionary) -> void:
	_formulas = FormulaSet.for_allocation(config)
	_max_value = int(config.get("max_value", _max_value))
	var initial: int = int(config.get("initial_value", 1))
	for attribute: StringName in StatIds.ATTRIBUTES:
		var key: String = str(attribute)
		_floors[key] = int(floors.get(key, initial))
	_total_points = points
	reset()


## 創角用：六項素質都是初始值、creation_points 點（48，S1.2-02）。
static func for_creation(config: Dictionary) -> AttributeAllocation:
	return AttributeAllocation.new({}, creation_points(config), config)


static func creation_points(config: Dictionary) -> int:
	return int(config.get("creation_points", 0))


## 素質目前值為 value 時，升到 value + 1 的消耗（算式 point_cost）。
func point_cost(value: int) -> int:
	return floori(_formulas.evaluate("point_cost", [value]))


## 回到下限、點數全部退回。
func reset() -> void:
	values = _floors.duplicate()
	remaining = _total_points


## 這項素質再加 1 點的消耗（S1.2-03 的「本次消耗點數」）。已到上限時回傳 0。
func raise_cost(attribute: String) -> int:
	var value: int = values.get(attribute, 0)
	if value >= _max_value:
		return 0
	return point_cost(value)


## 是否到了上限。
func is_maxed(attribute: String) -> bool:
	return values.get(attribute, 0) >= _max_value


func can_raise(attribute: String) -> bool:
	if not values.has(attribute) or is_maxed(attribute):
		return false
	return remaining >= raise_cost(attribute)


## 加 1 點；點數不足或已到上限時不變並回傳 false。
func raise(attribute: String) -> bool:
	if not can_raise(attribute):
		return false
	remaining -= raise_cost(attribute)
	values[attribute] += 1
	return true


## 是否可以退回 1 點（高於下限）。
func can_lower(attribute: String) -> bool:
	return values.has(attribute) and values[attribute] > _floors[attribute]


## 退回 1 點，退回的點數 = 當初加這一點的消耗。
func lower(attribute: String) -> bool:
	if not can_lower(attribute):
		return false
	values[attribute] -= 1
	remaining += point_cost(values[attribute])
	return true


## 從下限重新加到 target 的值（推薦配點）。target 沒列出的素質留在下限。
## 點數不夠或超過上限時維持原狀並回傳 false。
func apply_target(target: Dictionary) -> bool:
	var cost: int = 0
	for key: String in _floors:
		var goal: int = int(target.get(key, _floors[key]))
		if goal < _floors[key] or goal > _max_value:
			return false
		for value: int in range(_floors[key], goal):
			cost += point_cost(value)
	if cost > _total_points:
		return false
	reset()
	for key: String in _floors:
		values[key] = maxi(_floors[key], int(target.get(key, _floors[key])))
	remaining = _total_points - cost
	return true


## 已用掉的點數。
func spent() -> int:
	return _total_points - remaining


## 存檔用：素質 → 值的一般字典。
func to_dictionary() -> Dictionary:
	var result: Dictionary = {}
	for key: String in values:
		result[key] = values[key]
	return result
