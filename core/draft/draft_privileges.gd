class_name DraftPrivileges
extends RefCounted
## 抽選特權（WP3.4，S1.6-08、SV-08）的局內狀態：每種特權的等級（= 每局次數）、本局剩下的次數、
## 放逐與專注的對象。純資料，不依賴場景樹；實際的操作在 DraftActions（game/arena/）。
## 等級：階段 6 由局外升級決定；目前是 balance.json privileges 的 initial，除錯面板可以改。
## 對象 ID：技能（含普攻）用技能 ID、道具用道具 ID、神祇用神祇 ID（前綴不同，不會撞名）。

const REROLL_ALL: String = "reroll_all"
const REROLL_CARD: String = "reroll_card"
const BANISH: String = "banish"
const FOCUS: String = "focus"
const SWAP_GOD: String = "swap_god"
const IDS: Array[String] = [REROLL_ALL, REROLL_CARD, BANISH, FOCUS, SWAP_GOD]

## 特權 ID → 等級（每局次數）、等級上限（S1.6-08【規格】）、本局剩下的次數。
var levels: Dictionary[String, int] = {}
var max_levels: Dictionary[String, int] = {}
var remaining: Dictionary[String, int] = {}
## 本局放逐的對象（不再出現；已擁有的技能不再出強化卡、已持有的道具不再出升級卡）。
var banished: PackedStringArray = []
## 本局專注的對象（權重 × 3，卡上標示）。
var focused: PackedStringArray = []


## config：balance.json 的 privileges 區段（{特權 ID: {max, initial}}）。
func _init(config: Dictionary = {}) -> void:
	for id: String in IDS:
		var entry: Dictionary = config.get(id, {})
		max_levels[id] = int(entry.get("max", 0))
		set_level(id, int(entry.get("initial", 0)))


## 設定等級（夾在 0～上限），本局次數同時重設為新的等級。
func set_level(id: String, level: int) -> void:
	levels[id] = clampi(level, 0, int(max_levels.get(id, 0)))
	remaining[id] = levels[id]


func uses(id: String) -> int:
	return int(remaining.get(id, 0))


## 用掉一次；沒有次數時回傳 false。
func spend(id: String) -> bool:
	if uses(id) <= 0:
		return false
	remaining[id] = uses(id) - 1
	return true


## 一張卡的對象 ID：技能卡與強化卡是技能 ID，道具卡與神祇卡（轉化、一般）是道具／神祇 ID。
static func target_of(card: DraftCard) -> String:
	if card.kind == DraftCard.Kind.NEW_SKILL or card.kind == DraftCard.Kind.AFFIX:
		return card.skill_id
	return card.item_id
