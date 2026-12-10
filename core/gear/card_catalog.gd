class_name CardCatalog
extends RefCounted
## 魔物卡片的資料（S1.9-05）：每種怪物（含頭目與災主）一張卡，ID = card_ + 怪物 ID
## （GearDrops.card_id）。不依賴場景樹；資料由呼叫端傳入（遊戲裡用 from_game_data），所以可以直接測試。
##
## data/cards/：
## - cards：[{id, slots, effects: [{stat, value}]}]。slots 是可以鑲進的部位（GearSlots.SLOT_TYPES，可以多個；
##   沒寫時不限部位，現行資料由閘門要求一定要寫）。stat 是 StatIds 的數值 ID（含 damage_vs:<目標>、
##   kill_heal、skill_damage:<技能>），value 是加在 StatBlock 上的固定值（百分比類存小數）。
##   依檔案順序 = 卡片頁的順序。
## - rank_targets：「對某種怪的傷害」也能指定的階級。
## - races：怪物的種族（data/monsters/ 的 race）；遊戲裡由 from_game_data 從平衡區段 races
##   （data/combat/elements.json）放進來。
## - card_ranks：卡片 ID → 怪物的階級（normal／miniboss／boss；插卡的戰備值用）；遊戲裡由 from_game_data
##   從 data/monsters/ 的 rank 放進來。
## 不在資料裡的卡（例如之後刪掉的怪）：has_card 是 false，卡片頁與數值都略過。

const KEY_CARDS: String = "cards"
const KEY_ID: String = "id"
const KEY_SLOTS: String = "slots"
const KEY_EFFECTS: String = "effects"
const KEY_STAT: String = "stat"
const KEY_VALUE: String = "value"
const KEY_RACES: String = "races"
const KEY_CARD_RANKS: String = "card_ranks"

## 卡片 ID → 資料，依檔案順序。
var cards: Dictionary[String, Dictionary] = {}
## 怪物的種族與可指定的階級（「對某種怪的傷害」的目標）。
var races: PackedStringArray = []
var rank_targets: PackedStringArray = []
## 卡片 ID → 怪物的階級（見檔頭 card_ranks）。
var card_ranks: Dictionary[String, String] = {}


func _init(data: Dictionary) -> void:
	for entry: Variant in data.get(KEY_CARDS, []):
		if entry is Dictionary:
			cards[str((entry as Dictionary).get(KEY_ID, ""))] = entry
	for race: Variant in data.get(KEY_RACES, []):
		races.append(str(race))
	for rank: Variant in data.get("rank_targets", []):
		rank_targets.append(str(rank))
	var ranks: Variant = data.get(KEY_CARD_RANKS, {})
	if ranks is Dictionary:
		for card_id: Variant in ranks:
			card_ranks[str(card_id)] = str((ranks as Dictionary)[card_id])


static func from_game_data() -> CardCatalog:
	var data: Dictionary = GameData.cards.duplicate()
	data[KEY_RACES] = GameData.balance.get(KEY_RACES, [])
	var ranks: Dictionary = {}
	for monster: Variant in GameData.monsters:
		if monster is Dictionary:
			var entry: Dictionary = monster
			ranks[GearDrops.card_id(str(entry.get("id", "")))] = str(entry.get("rank", ""))
	data[KEY_CARD_RANKS] = ranks
	return CardCatalog.new(data)


## 卡片怪物的階級（normal／miniboss／boss）；不認得的卡是空字串。
func rank_of(card_id: String) -> String:
	return card_ranks.get(card_id, "")


func has_card(card_id: String) -> bool:
	return cards.has(card_id)


## 全部卡片 ID（檔案順序）。
func ids() -> PackedStringArray:
	return PackedStringArray(cards.keys())


## 可以鑲進的部位（依 GearSlots.SLOT_TYPES 的順序）；資料沒寫 slots 時是全部部位。
func slots_of(card_id: String) -> PackedStringArray:
	var listed: Variant = cards.get(card_id, {}).get(KEY_SLOTS, [])
	var allowed: Array = listed if listed is Array else []
	var result: PackedStringArray = []
	for slot_type: String in GearSlots.SLOT_TYPES:
		if allowed.is_empty() or allowed.has(slot_type):
			result.append(slot_type)
	return result


## 這張卡能不能鑲進 slot_type 部位的裝備。
func fits(card_id: String, slot_type: String) -> bool:
	return slots_of(card_id).has(slot_type)


## 一張卡的效果 [{stat, value}]；不在資料裡時是空的。
func effects(card_id: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for entry: Variant in cards.get(card_id, {}).get(KEY_EFFECTS, []):
		if entry is Dictionary:
			result.append(entry)
	return result


## 一張卡的數值 ID → 值（同一個數值出現兩次時相加）。
func stat_values(card_id: String) -> Dictionary[StringName, float]:
	var result: Dictionary[StringName, float] = {}
	for effect: Dictionary in effects(card_id):
		var stat: StringName = StringName(str(effect.get(KEY_STAT, "")))
		result[stat] = result.get(stat, 0.0) + float(effect.get(KEY_VALUE, 0.0))
	return result


## 「對某種怪的傷害」可以指定的目標（種族或階級）。
func is_target(target: String) -> bool:
	return races.has(target) or rank_targets.has(target)
