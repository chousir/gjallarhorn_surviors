class_name DraftCard
extends RefCounted
## 三選一的一張卡（04-architecture.md 第 8 節）。不依賴場景樹。
## - NEW_SKILL：學會一個新的主動技能；有品質（SX-17），value = 學到時的品質加成（DraftPool.new_skill_bonus）。
## - AFFIX：替已有的技能（含普攻）加一個強化詞條，數值依品質（03-formulas.md 第 13 節）。
## - ITEM：寶箱道具（靈藥、祝福、料理），數值依品質。已持有的是升級（upgrade = true）。
## - GOD：神祇，品質固定傳說；已持有的同一位神祇是精煉（upgrade = true）。
## - GOD_BLESSING：一般神祇（SX-15）：item_id = 神祇、affix_id = 這張卡的詞條（數值 ID），數值依品質；
##   已經拿過這位神祇時 upgrade = true（只影響顯示，數值一律相加）。
## - GOD_FORTUNE：雙效神祇（SX-30）：item_id = 神祇，一張卡同時給全部詞條；values = 各詞條的數值
##   （資料 affixes 的順序），品質只擲一次。拿過時 upgrade = true（數值一律相加）。

## 新的種類一律加在最後（RunBot 的選卡紀錄以序號記種類）。
enum Kind { NEW_SKILL, AFFIX, ITEM, GOD, GOD_BLESSING, GOD_FORTUNE }
## 沒有品質（還沒擲）。
const NO_QUALITY: int = -1

var kind: Kind = Kind.NEW_SKILL
var skill_id: String = ""
var affix_id: String = ""
## 寶箱道具 ID（Kind.ITEM）或神祇 ID（Kind.GOD），以及是否為「升級既有道具／精煉」（SV-10、S1.6-07）。
var item_id: String = ""
var upgrade: bool = false
## 品質序號 0～4（普通 … 傳說）；還沒擲時為 NO_QUALITY。
var quality: int = NO_QUALITY
## 詞條數值（依品質線性取值）；新技能卡是品質加成。
var value: float = 0.0
## 雙效神祇卡的各詞條數值（資料 affixes 的順序）；其他種類是空的。
var values: Array[float] = []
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


static func blessing(id: String, stat: String, owned: bool, card_weight: float) -> DraftCard:
	var card: DraftCard = item(id, owned, card_weight)
	card.kind = Kind.GOD_BLESSING
	card.affix_id = stat
	return card


static func fortune(id: String, owned: bool, card_weight: float) -> DraftCard:
	var card: DraftCard = item(id, owned, card_weight)
	card.kind = Kind.GOD_FORTUNE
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


## 不能同時出現在同一組卡裡：同一張卡，或同一位一般神祇的不同詞條（SX-15：同一組同一位只出一張）。
func conflicts_with(other: DraftCard) -> bool:
	if kind == Kind.GOD_BLESSING and other.kind == Kind.GOD_BLESSING:
		return item_id == other.item_id
	return same_as(other)
