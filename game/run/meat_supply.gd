class_name MeatSupply
extends RefCounted
## 烤肉（S1.7-12～13；03-formulas.md 第 10 節）：怪物死亡時的掉落判定、45 秒保底、地上的烤肉。
## 不依賴場景樹，也不持有 Battle；Battle 在擊殺時呼叫 on_kill、每一步呼叫 advance 與 collect，
## 回復量由 Battle 依 Formulas.meat_heal 計算（比例與最低值是這裡的 heal_ratio、heal_min）。
##
## 規則（數值在平衡區段 meat）：
## - 一般怪每擊殺擲一次 drop_chance（1.5%）。
## - 菁英以上依 rank_drops 固定掉落：菁英 1、頭目 1【提案：規格沒寫頭目】、災主 0（M-32）。
## - 保底：距離上一次掉落烤肉已滿 pity_time（45 秒）時，下一次擊殺必掉一塊。
##   任何來源的掉落（機率、菁英、保底）都把計時歸零。計時只在戰鬥推進時增加（選卡、暫停時不算）。
## - 一般怪的機率每次擊殺都會擲（保底觸發時也擲），所以保底不會打亂之後的亂數序列。
## - 地上的烤肉要走過去撿（小範圍磁吸），不受磁鐵影響；撿到一塊回復一次。
## 亂數用 Battle 傳進來的獨立 Rng，開關烤肉不影響其他判定。

## 地上的烤肉（values 是塊數；容量滿了會併入既有的一塊，撿到時照塊數回復）。
var pickups: PickupManager
var drop_chance: float = 0.0
var pity_time: float = 0.0
## 每塊回復最大 HP 的比例與最低回復量（15%、30【規格 S1.7-12】）。
var heal_ratio: float = 0.0
var heal_min: float = 0.0
## 距離上一次掉落的秒數（保底計時）。
var since_last_drop: float = 0.0
## 本局累計：掉落幾塊、其中保底幾次、吃了幾塊。
var total_dropped: int = 0
var pity_drops: int = 0
var total_eaten: int = 0

## 階級（EnemyManager.RANK_*）→ 固定掉落的塊數（0 = 擲機率）。
var _rank_drops: PackedInt32Array = []
var _spread: float = 0.0
var _rng: Rng


## config：平衡區段 meat 區段。
func _init(config: Dictionary, rng: Rng) -> void:
	_rng = rng
	pickups = PickupManager.new(config)
	drop_chance = float(config.get("drop_chance", 0.0))
	pity_time = float(config.get("pity_time", 0.0))
	heal_ratio = float(config.get("heal_ratio", 0.0))
	heal_min = float(config.get("heal_min", 0.0))
	_spread = float(config.get("drop_spread", 0.0))
	_rank_drops.resize(EnemyManager.RANK_IDS.size())
	var drop_list: Variant = config.get("rank_drops", {})
	if drop_list is Dictionary:
		for rank: int in EnemyManager.RANK_IDS.size():
			_rank_drops[rank] = int((drop_list as Dictionary).get(EnemyManager.RANK_IDS[rank], 0))


## 這個階級固定掉幾塊（0 = 擲機率）。
func fixed_drops(rank: int) -> int:
	return _rank_drops[rank] if rank >= 0 and rank < _rank_drops.size() else 0


## 保底是否已經到期（下一次擊殺必掉）。
func pity_ready() -> bool:
	return pity_time > 0.0 and since_last_drop >= pity_time


## 推進保底計時。
func advance(delta: float) -> void:
	if delta > 0.0:
		since_last_drop += delta


## 一隻怪在 position 死亡（rank = EnemyManager.RANK_*）。回傳這次掉了幾塊。
func on_kill(position: Vector2, rank: int) -> int:
	var pieces: int = fixed_drops(rank)
	if pieces <= 0:
		var rolled: bool = drop_chance > 0.0 and _rng.chance(drop_chance)
		if rolled:
			pieces = 1
		elif pity_ready():
			pieces = 1
			pity_drops += 1
	if pieces <= 0:
		return 0
	since_last_drop = 0.0
	total_dropped += pieces
	for k: int in pieces:
		# 多塊時沿 X 軸排開，看得出是兩塊。
		var offset: float = (float(k) - float(pieces - 1) * 0.5) * _spread
		pickups.drop(position + Vector2(offset, 0.0), 1.0)
	return pieces


## 地上的烤肉的磁吸與拾取；回傳這一步撿到幾塊。
func collect(delta: float, player_position: Vector2) -> int:
	pickups.step(delta, player_position)
	var eaten: int = roundi(pickups.collected_xp)
	total_eaten += eaten
	return eaten
