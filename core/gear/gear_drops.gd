class_name GearDrops
extends RefCounted
## 遠征中的永久裝備與卡片掉落（WP5.2；S1.8-04～05、S1.1-03；03-formulas.md 第 15 節）。不依賴場景樹。
##
## - 每隻怪死亡時依階級擲裝備（gear_chance）與卡片（card_chance）；參數在 balance.json 的 loot。
## - 一般怪、菁英、頭目共用每局上限 floor(4 + 4 × 戰利品加成)；災主（rank = boss）另計，
##   每局最多 calamity_drop_cap 件（S1.8-05）。上限算的是「掉出來」的件數，不是撿到的件數。
## - 品質：Formulas.quality_weights，發現率 = 戰利品加成 + 角色的發現率加成；再套階級的最低品質。
## - 階級：地圖的 gear_tiers（最低, 最高），top_tier_chance 的機率是最高階；災主一律最高階。
## - 基底：只出掉落時的職業能穿的（先均勻抽部位，再均勻抽該部位的基底）。
## - 卡片：每種怪一張，ID = CARD_PREFIX + 怪物 ID（菁英用原本那種一般怪的卡）；沒有上限。
## 亂數都走建構時給的 Rng（Battle 的 gear_rng，和碎銀、寶箱的 loot_rng 分開）。
##
## 掉落物（drop）是一個字典：{kind: "gear", item: 裝備實例} 或 {kind: "card", card: 卡片 ID}。
## deposit() 把一局撿到的掉落物寫進帳號檔（裝備發 uid 加入倉庫、卡片加張數）。

const KIND_GEAR: String = "gear"
const KIND_CARD: String = "card"
const KEY_KIND: String = "kind"
const KEY_ITEM: String = "item"
const KEY_CARD: String = "card"
const CARD_PREFIX: String = "card_"
## 災主的階級 ID（monsters.json 的 rank）。
const RANK_CALAMITY: String = "boss"
## deposit() 回傳的鍵：存進倉庫的裝備（已發 uid）、卡片 ID → 這次加的張數。
const KEY_GEAR_LIST: String = "gear"
const KEY_CARD_COUNTS: String = "cards"

## 一般怪、菁英、頭目共用的每局上限。
var cap: int = 0
## 已經掉出來的件數（一般 + 菁英 + 頭目）、災主掉的件數、卡片張數。
var regular_dropped: int = 0
var calamity_dropped: int = 0
var cards_dropped: int = 0
var loot_bonus: float = 0.0

var _config: Dictionary = {}
var _generator: GearGenerator
var _class_id: String = ""
var _tiers: Vector2i = Vector2i.ONE
var _rng: Rng
## 部位 → 這個職業能穿的基底（沒有基底的部位不列入）。
var _bases_by_slot: Dictionary[String, PackedStringArray] = {}
var _slots: Array[String] = []


## config：balance.json 的 loot；tiers：地圖的 gear_tiers（最低, 最高）；bonus：戰利品加成（0～1）。
func _init(
	config: Dictionary,
	generator: GearGenerator,
	class_id: String,
	tiers: Vector2i,
	bonus: float,
	rng: Rng
) -> void:
	_config = config
	_generator = generator
	_class_id = class_id
	_tiers = Vector2i(maxi(1, tiers.x), maxi(maxi(1, tiers.x), tiers.y))
	_rng = rng
	loot_bonus = maxf(0.0, bonus)
	cap = Formulas.equipment_drop_cap(
		loot_bonus,
		float(config.get("drop_cap_base", 0.0)),
		float(config.get("drop_cap_per_bonus", 0.0))
	)
	for slot_type: String in GearSlots.SLOT_TYPES:
		var bases: PackedStringArray = generator.catalog.bases_for(slot_type, class_id)
		if not bases.is_empty():
			_bases_by_slot[slot_type] = bases
			_slots.append(slot_type)


## 卡片 ID（monster_id 是原本的怪物 ID；菁英要先換成原本那種一般怪）。
static func card_id(monster_id: String) -> String:
	return CARD_PREFIX + monster_id


## 卡片 ID → 怪物 ID（不是卡片 ID 時回傳空字串）。
static func card_monster(card: String) -> String:
	return card.substr(CARD_PREFIX.length()) if card.begins_with(CARD_PREFIX) else ""


## 一隻怪死亡時的掉落（0～2 筆）。rank_id：monsters.json 的 rank；card_monster_id：卡片對應的怪物
## （菁英用原本的一般怪）；discovery：角色的發現率加成（另外加上戰利品加成）。
func roll_kill(
	rank_id: String, card_monster_id: String, discovery: float = 0.0
) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var calamity: bool = rank_id == RANK_CALAMITY
	if _gear_allowed(calamity) and _rng.chance(_rank_value("gear_chance", rank_id, 0.0)):
		var item: Dictionary = roll_item(
			int(_rank_value("gear_min_quality", rank_id, 0.0)), calamity, discovery
		)
		if not item.is_empty():
			if calamity:
				calamity_dropped += 1
			else:
				regular_dropped += 1
			result.append({KEY_KIND: KIND_GEAR, KEY_ITEM: item})
	if not card_monster_id.is_empty() and _rng.chance(_rank_value("card_chance", rank_id, 0.0)):
		cards_dropped += 1
		result.append({KEY_KIND: KIND_CARD, KEY_CARD: card_id(card_monster_id)})
	return result


## 擲一件裝備（不檢查上限）：部位 → 基底 → 階級 → 品質。這個職業沒有任何基底時回傳空字典。
func roll_item(min_quality: int, top_tier: bool, discovery: float = 0.0) -> Dictionary:
	if _slots.is_empty():
		return {}
	var bases: PackedStringArray = _bases_by_slot[_slots[_rng.randi_range(0, _slots.size() - 1)]]
	var base_id: String = bases[_rng.randi_range(0, bases.size() - 1)]
	var tier: int = roll_tier(top_tier)
	var quality: int = maxi(min_quality, roll_quality(discovery))
	return _generator.generate(base_id, tier, quality, _class_id, _rng)


## 階級：top 或擲中 top_tier_chance 時是地圖的最高階，否則最低階到最高階減一之間均勻。
func roll_tier(top: bool) -> int:
	if top or _tiers.x == _tiers.y or _rng.chance(float(_config.get("top_tier_chance", 0.0))):
		return _tiers.y
	return _rng.randi_range(_tiers.x, _tiers.y - 1)


## 品質序號 0～4（03-formulas.md 第 13 節的權重；發現率 = 戰利品加成 + discovery）。
func roll_quality(discovery: float = 0.0) -> int:
	var weights: PackedFloat32Array = Formulas.quality_weights(
		loot_bonus + maxf(0.0, discovery),
		PackedFloat32Array(_config.get("quality_base", [1.0])),
		float(_config.get("quality_shift_per_10pct", 0.0)),
		PackedFloat32Array(_config.get("quality_shift_split", []))
	)
	return maxi(0, _rng.pick_weighted(weights))


## 災主的獨立名額是否還有剩（給顯示與測試用）。
func calamity_cap() -> int:
	return int(_config.get("calamity_drop_cap", 0))


func _gear_allowed(calamity: bool) -> bool:
	if calamity:
		return calamity_dropped < calamity_cap()
	return regular_dropped < cap


func _rank_value(key: String, rank_id: String, fallback: float) -> float:
	var table: Variant = _config.get(key, {})
	if table is Dictionary:
		return float((table as Dictionary).get(rank_id, fallback))
	return fallback


## 把一局撿到的掉落物寫進帳號檔（S1.1-03：死亡、放棄、通關都保留）：裝備用 next_gear_uid 發號、
## 加入 gear_storage；卡片加到 cards 的張數。回傳 {gear: [存進去的裝備], cards: {卡片 ID: 張數}}。
## 不存檔（呼叫端存）。
static func deposit(account: Dictionary, drop_list: Array[Dictionary]) -> Dictionary:
	var stored: Array[Dictionary] = []
	var card_counts: Dictionary = {}
	var storage: Array = account.get("gear_storage", [])
	var cards: Dictionary = account.get("cards", {})
	var next_uid: int = maxi(1, int(account.get("next_gear_uid", 1)))
	for drop: Dictionary in drop_list:
		var kind: String = str(drop.get(KEY_KIND, ""))
		if kind == KIND_GEAR:
			var item: Dictionary = (drop.get(KEY_ITEM, {}) as Dictionary).duplicate(true)
			if item.is_empty():
				continue
			item[GearItem.KEY_UID] = next_uid
			next_uid += 1
			storage.append(item)
			stored.append(item)
		elif kind == KIND_CARD:
			var card: String = str(drop.get(KEY_CARD, ""))
			if card.is_empty():
				continue
			cards[card] = int(cards.get(card, 0)) + 1
			card_counts[card] = int(card_counts.get(card, 0)) + 1
	account["gear_storage"] = storage
	account["cards"] = cards
	account["next_gear_uid"] = next_uid
	return {KEY_GEAR_LIST: stored, KEY_CARD_COUNTS: card_counts}
