class_name PickupManager
extends RefCounted
## 魂晶（soul_shard，局內經驗掉落物）的管理器：結構陣列 + 固定容量，不建立節點。
## 碎銀與磁鐵也各用一個實例（values 是碎銀數量／磁鐵個數；collected_xp 就是這一步拾取的合計）。
## 座標是 XZ 平面的 Vector2(x, z)。
##
## 規則：
## - 怪物死亡時在死亡位置掉一顆魂晶，經驗值 = 該怪物的 xp。
## - 玩家進入魂晶的磁吸半徑後，魂晶開始飛向玩家（之後不會停下），速度逐漸加快。
## - 魂晶進入拾取半徑即被拾取，經驗計入這一步的 collected_xp。
## - 顏色階級依經驗值：shard_tiers 是各階的最低經驗值（藍 → 綠 → 紅）。
## - 容量滿了時，新的經驗併入一顆既有的魂晶（輪流挑選），經驗不會遺失；該魂晶的階級隨之更新。
## - 每顆另外帶一個附帶值 extras（魂晶：打折後的結算經驗，03-formulas.md 第 21 節）；合併時和經驗分別相加，
##   拾取時合計在 collected_extra。沒有指定時等於 value（碎銀、磁鐵、烤肉不用它）。
## 移除時把最後一顆搬到空位，索引不穩定。不依賴場景樹。

var count: int = 0
var capacity: int = 0
var positions: PackedVector2Array = []
var values: PackedFloat32Array = []
## 附帶值（魂晶的結算經驗）；索引同 values。
var extras: PackedFloat32Array = []
## 顏色階級（0 = 藍、1 = 綠、2 = 紅）。
var tiers: PackedInt32Array = []
## 被磁吸後的飛行速度（單位／秒）；0 = 還沒被吸住。
var speeds: PackedFloat32Array = []
## 各階的最低經驗值。
var tier_thresholds: PackedFloat32Array = []
## 這一步拾取的總經驗；每次 step 開頭歸零。
var collected_xp: float = 0.0
## 這一步拾取的附帶值合計；每次 step 開頭歸零。
var collected_extra: float = 0.0
## 累計掉落數、拾取數、因容量已滿而合併的次數。
var total_dropped: int = 0
var total_collected: int = 0
var total_merged: int = 0
## 吸取範圍的倍率（拾取範圍加成；1 = 原本的 magnet_radius）。
var radius_scale: float = 1.0

var _magnet_radius: float = 0.0
var _collect_radius: float = 0.0
var _attract_speed: float = 0.0
var _attract_acceleration: float = 0.0
var _merge_cursor: int = 0


## config：平衡區段 的 "pickups" 區段。
func _init(config: Dictionary) -> void:
	capacity = int(config.get("capacity", 0))
	_magnet_radius = float(config.get("magnet_radius", 0.0))
	_collect_radius = float(config.get("collect_radius", 0.0))
	_attract_speed = float(config.get("attract_speed", 0.0))
	_attract_acceleration = float(config.get("attract_acceleration", 0.0))
	var thresholds: Variant = config.get("shard_tiers", [])
	if thresholds is Array:
		for value: Variant in thresholds as Array:
			tier_thresholds.append(float(value))
	positions.resize(capacity)
	values.resize(capacity)
	extras.resize(capacity)
	tiers.resize(capacity)
	speeds.resize(capacity)


## 經驗值對應的顏色階級。
func tier_of(value: float) -> int:
	var tier: int = 0
	for index: int in tier_thresholds.size():
		if value >= tier_thresholds[index]:
			tier = index
	return tier


## 在 position 掉一顆經驗值 value 的魂晶（extra：附帶值，負值 = 等於 value）。容量滿了就併入既有的一顆。
func drop(position: Vector2, value: float, extra: float = -1.0) -> void:
	if value <= 0.0 or capacity <= 0:
		return
	var bonus: float = value if extra < 0.0 else extra
	total_dropped += 1
	if count >= capacity:
		var target: int = _merge_cursor % count
		_merge_cursor = target + 1
		values[target] += value
		extras[target] += bonus
		tiers[target] = tier_of(values[target])
		total_merged += 1
		return
	positions[count] = position
	values[count] = value
	extras[count] = bonus
	tiers[count] = tier_of(value)
	speeds[count] = 0.0
	count += 1


func clear() -> void:
	count = 0


## 磁鐵（SV-14）：目前場上的每一顆都開始飛向玩家（之後掉的不受影響）。回傳這次被吸住的數量。
func attract_all() -> int:
	var pulled: int = 0
	for index: int in count:
		if speeds[index] <= 0.0:
			speeds[index] = _attract_speed
			pulled += 1
	return pulled


## 前進一步：磁吸、飛行、拾取。拾取的經驗放在 collected_xp。
func step(delta: float, player_position: Vector2) -> void:
	collected_xp = 0.0
	collected_extra = 0.0
	if delta <= 0.0:
		return
	var magnet: float = _magnet_radius * radius_scale
	var magnet_sq: float = magnet * magnet
	var collect_sq: float = _collect_radius * _collect_radius
	var i: int = 0
	while i < count:
		var position: Vector2 = positions[i]
		var to_player: Vector2 = player_position - position
		var distance_sq: float = to_player.length_squared()
		var speed: float = speeds[i]
		if speed <= 0.0 and distance_sq <= magnet_sq:
			speed = _attract_speed
		if speed > 0.0:
			speed += _attract_acceleration * delta
			var distance: float = sqrt(distance_sq)
			var travel: float = speed * delta
			# 這一步就會飛到玩家身上：直接拾取，不會飛過頭。
			if travel >= distance:
				distance_sq = 0.0
			else:
				position += to_player / distance * travel
				distance_sq = position.distance_squared_to(player_position)
			speeds[i] = speed
		if distance_sq <= collect_sq:
			collected_xp += values[i]
			collected_extra += extras[i]
			total_collected += 1
			_remove(i)
			continue
		positions[i] = position
		i += 1


func _remove(index: int) -> void:
	var last: int = count - 1
	if index != last:
		positions[index] = positions[last]
		values[index] = values[last]
		extras[index] = extras[last]
		tiers[index] = tiers[last]
		speeds[index] = speeds[last]
	count = last
