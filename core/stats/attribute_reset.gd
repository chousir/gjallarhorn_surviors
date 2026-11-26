class_name AttributeReset
extends RefCounted
## 素質重置（SX-23；03-formulas.md 第 1.1 節）：六項素質回到初始值，返還當初加點花掉的素質點，
## 花費 = 返還的素質點 × reset_silver_per_point 碎銀（扣帳號檔的碎銀）。
## 不依賴場景樹；config 是平衡區段 attributes（initial_value、point_cost、reset_silver_per_point）。

const OK: String = ""
## 拒絕的原因（翻譯表的 ID）。
const DENY_EMPTY: String = "UI_ATTR_RESET_DENY_EMPTY"
const DENY_SILVER: String = "UI_ATTR_RESET_DENY_SILVER"
const KEY_SILVER: String = "silver"


## 重置會返還的素質點：每項素質從初始值加到目前值的消耗總和（算式 point_cost）。
static func refund(character: Dictionary, config: Dictionary) -> int:
	var initial: int = int(config.get("initial_value", 1))
	var allocation: AttributeAllocation = AttributeAllocation.new({}, 0, config)
	var values: Dictionary = CharacterSheet.attributes_of(character, config)
	var total: int = 0
	for key: Variant in values:
		for value: int in range(initial, int(values[key])):
			total += allocation.point_cost(value)
	return total


## 重置的花費（碎銀）。
static func cost(character: Dictionary, config: Dictionary) -> int:
	return refund(character, config) * maxi(0, int(config.get("reset_silver_per_point", 0)))


## 能不能重置：OK、DENY_EMPTY（素質都在初始值）、DENY_SILVER（碎銀不夠）。
static func check(character: Dictionary, account: Dictionary, config: Dictionary) -> String:
	if refund(character, config) <= 0:
		return DENY_EMPTY
	if int(account.get(KEY_SILVER, 0)) < cost(character, config):
		return DENY_SILVER
	return OK


## 重置（直接改角色檔與帳號檔；存檔由呼叫端負責）。回傳 OK 或拒絕的原因（被拒絕時不改）。
static func apply(character: Dictionary, account: Dictionary, config: Dictionary) -> String:
	var reason: String = check(character, account, config)
	if reason != OK:
		return reason
	var points: int = refund(character, config)
	account[KEY_SILVER] = int(account.get(KEY_SILVER, 0)) - cost(character, config)
	var initial: int = int(config.get("initial_value", 1))
	var values: Dictionary = {}
	for attribute: StringName in StatIds.ATTRIBUTES:
		values[String(attribute)] = initial
	character[CharacterSheet.KEY_ATTRIBUTES] = values
	var unspent: int = maxi(0, int(character.get(CharacterSheet.KEY_UNSPENT, 0)))
	character[CharacterSheet.KEY_UNSPENT] = unspent + points
	return OK
