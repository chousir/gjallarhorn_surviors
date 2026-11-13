class_name DraftCard
extends RefCounted
## 三選一的一張卡（04-architecture.md 第 8 節）。不依賴場景樹。
## - NEW_SKILL：學會一個新的主動技能（沒有品質）。
## - AFFIX：替已有的技能（含普攻）加一個強化詞條，數值依品質（03-formulas.md 第 13 節）。
## - ITEM：寶箱道具（靈藥、祝福、料理；WP3.2），數值依品質。已持有的是升級（upgrade = true）。
## - GOD：神祇（WP3.3），品質固定傳說；已持有的同一位神祇是精煉（upgrade = true）。

enum Kind { NEW_SKILL, AFFIX, ITEM, GOD }
## 沒有品質（新技能卡）。
const NO_QUALITY: int = -1

var kind: Kind = Kind.NEW_SKILL
var skill_id: String = ""
var affix_id: String = ""
## 寶箱道具 ID（Kind.ITEM）或神祇 ID（Kind.GOD），以及是否為「升級既有道具／精煉」（SV-10、S1.6-07）。
var item_id: String = ""
var upgrade: bool = false
## 品質序號 0～4（普通 … 傳說）；新技能卡為 NO_QUALITY。
var quality: int = NO_QUALITY
## 詞條數值（依品質線性取值）。
var value: float = 0.0
## 抽選權重（建立候選池時決定）。
var weight: float = 1.0


static func new_skill(id: String, card_weight: float) -> DraftCard:
	var card: DraftCard = DraftCard.new()
	card.kind = Kind.NEW_SKILL
	card.skill_id = id
	card.weight = card_weight
	return card


static func affix(id: String, affix_name: String, card_weight: float) -> DraftCard:
	var card: DraftCard = DraftCard.new()
	card.kind = Kind.AFFIX
	card.skill_id = id
	card.affix_id = affix_name
	card.weight = card_weight
	return card


static func god(id: String, is_refine: bool, card_weight: float) -> DraftCard:
	var card: DraftCard = item(id, is_refine, card_weight)
	card.kind = Kind.GOD
	card.quality = GodModifier.LEGENDARY_QUALITY
	return card


static func item(id: String, is_upgrade: bool, card_weight: float) -> DraftCard:
	var card: DraftCard = DraftCard.new()
	card.kind = Kind.ITEM
	card.item_id = id
	card.upgrade = is_upgrade
	card.weight = card_weight
	return card


## 同一張卡（同技能、同種類、同詞條、同道具）。
func same_as(other: DraftCard) -> bool:
	return (
		kind == other.kind
		and skill_id == other.skill_id
		and affix_id == other.affix_id
		and item_id == other.item_id
	)
