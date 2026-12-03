class_name PlayerResists
extends RefCounted
## 玩家的種族與屬性抗性（SX-38，03-formulas.md 第 9 節）：依怪物種類查攻擊方的種族抗性、依攻擊屬性查
## 屬性抗性，都已夾過上限（caps.resist_race、caps.resist_element）。數值鍵是 StatIds.resist_race／
## resist_element；Battle 在開局與 refresh_stats 時重算，承傷的熱路徑只查陣列。不依賴場景樹。

## 沒有攻擊方（測試直接塞進來的傷害）。
const NO_ATTACKER: int = -1

## 種類索引 → 那種怪的種族抗性、接觸傷害的屬性索引（怪物本身的屬性）。
var by_type: PackedFloat32Array = []
var contact_elements: PackedByteArray = []
## 屬性索引（ElementIds）→ 屬性抗性。
var by_element: PackedFloat32Array = []

var _type_races: PackedStringArray = []


func _init(type_races: PackedStringArray, type_elements: PackedStringArray) -> void:
	_type_races = type_races
	by_type.resize(type_races.size())
	contact_elements.resize(type_elements.size())
	for k: int in type_elements.size():
		contact_elements[k] = ElementIds.index_of(type_elements[k])
	by_element.resize(ElementIds.COUNT)


func refresh(stats: CharacterStats) -> void:
	for k: int in _type_races.size():
		by_type[k] = stats.caps.clamp_value(
			StatCaps.RESIST_RACE, stats.bonus(StatIds.resist_race(_type_races[k]))
		)
	for element: int in ElementIds.COUNT:
		by_element[element] = stats.caps.clamp_value(
			StatCaps.RESIST_ELEMENT, stats.bonus(StatIds.resist_element(ElementIds.IDS[element]))
		)


func race_resist(attacker: int) -> float:
	return by_type[attacker] if attacker >= 0 and attacker < by_type.size() else 0.0


func element_resist(element: int) -> float:
	return by_element[element] if element >= 0 and element < by_element.size() else 0.0


## 接觸傷害的屬性：怪物本身的屬性（沒有攻擊方是無屬性）。
func contact_element(attacker: int) -> int:
	if attacker >= 0 and attacker < contact_elements.size():
		return contact_elements[attacker]
	return ElementIds.NEUTRAL
