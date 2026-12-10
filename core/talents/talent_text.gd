class_name TalentText
extends RefCounted
## 天賦節點的說明文字（角色面板的 tooltip：目前效果、下一級效果）。翻譯表 <節點 ID 大寫>_DESC 裡的
## 「%s」依序填入效果的數值（資料 effects 的順序）；percent 為 true 的數值 × 100 加「%」。
## 用字串取代而不是 % 運算子，因為說明裡本身有「50%」這類文字。不依賴場景樹。

const PLACEHOLDER: String = "%s"


## 節點在 level 級時的說明（level ≤ 0 時用 1 級的數值，介面另外標「未學」）。
static func describe(node_id: String, node: Dictionary, level: int, passives: Dictionary) -> String:
	var text: String = TranslationServer.translate(node_id.to_upper() + "_DESC")
	return fill(text, values(node, maxi(1, level), passives))


static func node_name(node_id: String) -> String:
	return TranslationServer.translate(node_id.to_upper() + "_NAME")


## 依效果順序的數值文字。被動（橫掃）用 data/classes/ 的 passives 的 values[等級 − 1]（百分比）。
static func values(node: Dictionary, level: int, passives: Dictionary) -> PackedStringArray:
	var result: PackedStringArray = []
	for effect: Variant in node.get("effects", []):
		if not effect is Dictionary:
			continue
		var spec: Dictionary = effect
		match str(spec.get("type", "")):
			TalentLoadout.TYPE_PASSIVE:
				var passive: Dictionary = passives.get(str(spec.get("passive", "")), {})
				var list: Array = passive.get("values", [])
				if not list.is_empty():
					result.append(
						number(float(list[clampi(level, 1, list.size()) - 1]) * 100.0) + "%"
					)
			TalentLoadout.TYPE_SKILL, TalentLoadout.TYPE_KEYSTONE, TalentLoadout.TYPE_BASIC_ELEMENT:
				pass
			_:
				var value: float = TalentLoadout.effect_value(spec, level)
				if bool(spec.get("percent", false)):
					result.append(number(value * 100.0) + "%")
				else:
					result.append(number(value))
	return result


## 依序把 text 裡的「%s」換成 values。
static func fill(text: String, values: PackedStringArray) -> String:
	var result: String = text
	for value: String in values:
		var at: int = result.find(PLACEHOLDER)
		if at < 0:
			break
		result = result.substr(0, at) + value + result.substr(at + PLACEHOLDER.length())
	return result


## 數字的顯示：整數不帶小數，其他最多兩位、去掉多餘的 0（0.3 → "0.3"、4.0 → "4"、1.5 → "1.5"）。
static func number(value: float) -> String:
	var rounded: float = snappedf(value, 0.01)
	if is_equal_approx(rounded, roundf(rounded)):
		return str(int(roundf(rounded)))
	var text: String = "%.2f" % rounded
	while text.ends_with("0"):
		text = text.substr(0, text.length() - 1)
	return text
