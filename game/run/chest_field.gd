class_name ChestField
extends RefCounted
## 戰場上的寶箱（S1.6-01、SV-09、D-13；WP3.2，WP3B.4 改為多個）。不依賴場景樹。
## - 寶箱由菁英死亡時掉在原地（Battle 呼叫 drop_at），不再定時出現。場上同時最多 max_on_field 個；
##   滿了的時候 drop_at 回傳 false，由 Battle 改掉 overflow_silver 碎銀。沒打開的寶箱一直留著。
## - 落點：先用死亡的位置；放不下（壓到障礙物、超出地圖）時先試著推出障礙物，再不行就由近到遠
##   找周圍放得下的點（固定順序，不用亂數）。「放得下」= 半徑 radius 的圓在地圖內、不碰障礙物；
##   radius 比玩家的半徑大，所以放得下的地方玩家一定站得進去。
## - 玩家「走進」任何一個寶箱的 open_radius 時 step 回報一次（待在裡面不會一直回報，離開再進來才會）；
##   touching_index 是目前踩著的那一個（同時踩到多個時取最早掉的）。
##   Battle：踩著而且碎銀夠就打開，碎銀不足的提示只在走進來的那一步。
## - 價格 = 03-formulas.md 第 14 節（balance.json 的 chest_price），n = 本局已開啟數；每個寶箱一樣。

const NONE: int = -1
## 找落點時每一圈往外多遠、最多找幾圈、每一圈試幾個方向。
const SEARCH_STEP: float = 0.5
const SEARCH_RINGS: int = 24
const SEARCH_DIRECTIONS: int = 12

## 場上每個寶箱的位置（依掉落順序）。
var positions: PackedVector2Array = []
## 與 positions 同索引：玩家目前是否在它的開啟半徑內。
var touching: PackedByteArray = []
## 本局已開啟的寶箱數、掉出來的寶箱總數、因為場上已滿而沒掉的次數。
var opened: int = 0
var dropped_total: int = 0
var overflow_total: int = 0

var radius: float = 0.0
var open_radius: float = 0.0
var max_on_field: int = 0
var overflow_silver: float = 0.0
var _price_base: float = 0.0
var _price_linear: float = 0.0
var _price_quadratic: float = 0.0


## config：balance.json 的 chests；price：chest_price。
func _init(config: Dictionary, price: Dictionary) -> void:
	radius = float(config.get("radius", 0.0))
	open_radius = float(config.get("open_radius", 0.0))
	max_on_field = int(config.get("max_on_field", 1))
	overflow_silver = float(config.get("overflow_silver", 0.0))
	_price_base = float(price.get("base", 0.0))
	_price_linear = float(price.get("linear", 0.0))
	_price_quadratic = float(price.get("quadratic", 0.0))


## 場上的寶箱數。
func count() -> int:
	return positions.size()


func is_full() -> bool:
	return positions.size() >= max_on_field


## 下一個寶箱的價格。
func price() -> int:
	return Formulas.chest_price(opened, _price_base, _price_linear, _price_quadratic)


## 菁英死在 point：在那裡（或最近放得下的地方）掉一個寶箱。場上已滿時不掉，回傳 false。
func drop_at(point: Vector2, map: ArenaMap) -> bool:
	if is_full():
		overflow_total += 1
		return false
	place(landing_point(point, map))
	dropped_total += 1
	return true


## 直接在 point 放一個寶箱（情境與測試用：不檢查位置與數量上限）。回傳它的索引。
func place(point: Vector2) -> int:
	positions.append(point)
	touching.append(0)
	return positions.size() - 1


## 拿掉場上所有寶箱（情境用；開啟數不變）。
func clear() -> void:
	positions.clear()
	touching.clear()


## 更新每個寶箱的接觸狀態。回傳這一步玩家是否「剛走進」某個寶箱。
func step(player_position: Vector2) -> bool:
	var entered: bool = false
	var reach_sq: float = open_radius * open_radius
	for index: int in positions.size():
		var inside: bool = player_position.distance_squared_to(positions[index]) <= reach_sq
		if inside and touching[index] == 0:
			entered = true
		touching[index] = 1 if inside else 0
	return entered


## 玩家目前踩著的寶箱（沒有時回傳 NONE）。
func touching_index() -> int:
	return touching.find(1)


## 第 index 個寶箱被打開：從場上拿掉，開啟數 +1。
func take(index: int) -> void:
	if index < 0 or index >= positions.size():
		return
	positions.remove_at(index)
	touching.remove_at(index)
	opened += 1


## point 附近放得下寶箱的位置（見檔頭）。都找不到時回傳夾進地圖內的 point。
func landing_point(point: Vector2, map: ArenaMap) -> Vector2:
	var start: Vector2 = map.clamp_to_bounds(point, radius)
	if not map.overlaps_circle(start, radius):
		return start
	var pushed: Vector2 = map.resolve_circle(start, radius)
	if not map.overlaps_circle(pushed, radius):
		return pushed
	for ring: int in range(1, SEARCH_RINGS + 1):
		var distance: float = SEARCH_STEP * ring
		for k: int in SEARCH_DIRECTIONS:
			var offset: Vector2 = Vector2.from_angle(TAU * k / SEARCH_DIRECTIONS) * distance
			var candidate: Vector2 = start + offset
			if not map.overlaps_circle(candidate, radius):
				return candidate
	return start
