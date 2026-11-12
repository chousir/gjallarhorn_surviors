class_name DraftCard
extends RefCounted
## 三選一的一張卡（04-architecture.md 第 8 節）。不依賴場景樹。
## - NEW_SKILL：學會一個新的主動技能（沒有品質）。
## - AFFIX：替已有的技能（含普攻）加一個強化詞條，數值依品質（03-formulas.md 第 13 節）。

enum Kind { NEW_SKILL, AFFIX }
## 沒有品質（新技能卡）。
const NO_QUALITY: int = -1

var kind: Kind = Kind.NEW_SKILL
var skill_id: String = ""
var affix_id: String = ""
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


## 同一張卡（同技能、同種類、同詞條）。
func same_as(other: DraftCard) -> bool:
	return kind == other.kind and skill_id == other.skill_id and affix_id == other.affix_id
