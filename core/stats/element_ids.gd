class_name ElementIds
extends RefCounted
## 七屬性的 ID 與索引（SX-38）。順序固定，索引用在傷害管線的陣列（HitLog、投射物、持續傷害）；
## 資料 data/combat/elements.json 的屬性必須正好是這七個（閘門 test_element_chart）。
## 索引 0 是無屬性：沒寫屬性、普攻與找不到的 ID 都當無屬性。

const NEUTRAL: int = 0
const IDS: PackedStringArray = ["neutral", "water", "earth", "fire", "wind", "holy", "dark"]
const COUNT: int = 7


## 屬性 ID → 索引；空字串或不認得的 ID 是無屬性。
static func index_of(element: String) -> int:
	var index: int = IDS.find(element)
	return index if index >= 0 else NEUTRAL


## 技能資料的屬性索引（element 欄位；沒寫是無屬性）。
static func of_skill(data: Dictionary) -> int:
	return index_of(str(data.get("element", "")))
