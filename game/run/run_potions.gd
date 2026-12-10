class_name RunPotions
extends RefCounted
## 局內的限時藥水（SX-31；資料 data/economy/potions.json，平衡區段 potion_drops）。
## 不依賴場景樹，也不持有 Battle：Battle（BattleLoot）在擊殺時呼叫 on_kill、每一步呼叫 step。
##
## 規則：
## - 菁英、頭目死亡時依 potion_drops.chance（依階級）掉一瓶；種類平均抽。一般怪與災主（M-32）不掉。
##   災主戰期間的菁英不掉（同寶箱）。
## - 地上的藥水沿用 PickupManager（每種一個；values 是瓶數），磁鐵吸得到。
## - 撿到立刻生效：StatBlock 一筆 FLAT 修正，來源 "potion:<ID>"、種類 BUFF；持續 duration 秒。
##   同種再撿重新計時、不疊加。diminish 開時數值先過 curves.by_source.potion（ScaleCurves.source_affix）。
## - 時間到移除修正。計時只在戰鬥推進時減少（選卡、暫停時不算）。
## 亂數用 Battle 傳進來的獨立 Rng；機率 0 或沒有藥水時完全不擲，開關藥水不影響其他判定。

const SOURCE_PREFIX: String = "potion:"
## curves.by_source 的來源名稱。
const CURVE_SOURCE: String = "potion"

## 藥水資料（data/economy/potions.json 的順序）與各自的地上拾取物（索引相同）。
var table: Array[Dictionary] = []
var pickups: Array[PickupManager] = []
## 生效中的藥水 ID → 剩餘秒數（取得順序 = 增益列的順序）。
var remaining: Dictionary[String, float] = {}
## 本局累計：掉了幾瓶、撿了幾瓶。
var total_dropped: int = 0
var total_collected: int = 0

## 階級（EnemyManager.RANK_*）→ 掉一瓶的機率。
var _chances: PackedFloat32Array = []
var _config: Dictionary = {}
var _rng: Rng


## config：平衡區段 potion_drops。
func _init(config: Dictionary, rng: Rng) -> void:
	_config = config
	_rng = rng
	_chances.resize(EnemyManager.RANK_IDS.size())
	var chance: Variant = config.get("chance", {})
	if chance is Dictionary:
		for rank: int in EnemyManager.RANK_IDS.size():
			_chances[rank] = float((chance as Dictionary).get(EnemyManager.RANK_IDS[rank], 0.0))


## 指定藥水表（GameData.potions；空 = 不掉藥水）。
func setup(potions: Dictionary) -> void:
	table.clear()
	pickups.clear()
	remaining.clear()
	for potion_id: Variant in potions:
		var data: Variant = potions[potion_id]
		if data is Dictionary:
			table.append(data)
			pickups.append(PickupManager.new(_config))


## 這個階級的掉落機率。
func chance_of(rank: int) -> float:
	return _chances[rank] if rank >= 0 and rank < _chances.size() else 0.0


## 一隻怪在 position 死亡（rank = EnemyManager.RANK_*；calamity = 災主戰進行中）。
## 回傳掉的藥水 ID（沒掉時為空字串）。
func on_kill(position: Vector2, rank: int, calamity: bool) -> String:
	if table.is_empty() or (calamity and rank == EnemyManager.RANK_ELITE):
		return ""
	var probability: float = chance_of(rank)
	if probability <= 0.0 or not _rng.chance(probability):
		return ""
	var index: int = _rng.randi_range(0, table.size() - 1)
	pickups[index].drop(position, 1.0)
	total_dropped += 1
	return str(table[index].get("id", ""))


## 磁鐵：場上的藥水全部飛向玩家。
func attract_all() -> void:
	for manager: PickupManager in pickups:
		manager.attract_all()


## 這種藥水生效中嗎。
func is_active(potion_id: String) -> bool:
	return remaining.has(potion_id)


## 前進一步：倒數（時間到移除修正），然後拾取（撿到的生效、重新計時）。
## 回傳這一步修正有沒有改變（Battle 依此重算角色數值）。
func step(delta: float, player_position: Vector2, block: StatBlock, scales: ScaleCurves) -> bool:
	var changed: bool = false
	for potion_id: String in remaining.keys():
		remaining[potion_id] -= delta
		if remaining[potion_id] <= 0.0:
			remaining.erase(potion_id)
			block.remove_by_source(SOURCE_PREFIX + potion_id)
			changed = true
	for index: int in pickups.size():
		var manager: PickupManager = pickups[index]
		if manager.count == 0:
			continue
		manager.step(delta, player_position)
		if manager.collected_xp > 0.0:
			total_collected += roundi(manager.collected_xp)
			apply(table[index], block, scales)
			changed = true
	return changed


## 一瓶藥水生效（同種已生效時只重新計時，數值不疊加）。
func apply(data: Dictionary, block: StatBlock, scales: ScaleCurves) -> void:
	var potion_id: String = str(data.get("id", ""))
	var stat: String = str(data.get("stat", ""))
	var value: float = float(data.get("value", 0.0))
	if bool(data.get("diminish", false)) and scales != null:
		value = scales.source_affix(CURVE_SOURCE, stat, value)
	var source: String = SOURCE_PREFIX + potion_id
	block.remove_by_source(source)
	block.add_modifier(Modifier.flat(StringName(stat), value, source, Modifier.SourceKind.BUFF))
	# 重新放到最後：增益列依取得順序排，剛撿的在最右邊。
	remaining.erase(potion_id)
	remaining[potion_id] = float(data.get("duration", 0.0))


## 某種藥水的資料（沒有時回傳空字典）。
func data_of(potion_id: String) -> Dictionary:
	for data: Dictionary in table:
		if str(data.get("id", "")) == potion_id:
			return data
	return {}
