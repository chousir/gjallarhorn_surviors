class_name ChestField
extends RefCounted
## 戰場上的寶箱（S1.6-01、SV-09；WP3.2）。不依賴場景樹。
## - 同時最多一個寶箱【提案】。開局 first_delay 秒後出現；打開後 respawn_delay 秒再出現下一個。
## - 位置：離玩家 min_distance～max_distance 的隨機點，在地圖範圍內、不與障礙物重疊（半徑 radius），
##   而且走得到（與生成點相同的流場檢查 EnemySpawner.is_reachable）。試 placement_attempts 次都不合格
##   就等下一步再試（spawn_failures 記次數）。
## - 玩家「走進」open_radius 時回報一次接觸（待在裡面不會一直回報，離開再進來才會）；touching 表示
##   目前在裡面。Battle：在裡面而且碎銀夠就打開，碎銀不足的提示只在走進來的那一步。
## - 價格 = 03-formulas.md 第 14 節（balance.json 的 chest_price），n = 本局已開啟數。

const NO_POSITION: Vector2 = Vector2(INF, INF)

var active: bool = false
var position: Vector2 = NO_POSITION
## 本局已開啟的寶箱數。
var opened: int = 0
## 距離下一個寶箱出現的時間（秒）。
var timer: float = 0.0
## 玩家目前是否在開啟半徑內（只在走進來的那一步回報接觸）。
var touching: bool = false
var spawn_failures: int = 0

var radius: float = 0.0
var open_radius: float = 0.0
var _respawn_delay: float = 0.0
var _min_distance: float = 0.0
var _max_distance: float = 0.0
var _attempts: int = 0
var _price_base: float = 0.0
var _price_linear: float = 0.0
var _price_quadratic: float = 0.0


## config：balance.json 的 chests；price：chest_price。
func _init(config: Dictionary, price: Dictionary) -> void:
	timer = float(config.get("first_delay", 0.0))
	_respawn_delay = float(config.get("respawn_delay", 0.0))
	radius = float(config.get("radius", 0.0))
	open_radius = float(config.get("open_radius", 0.0))
	_min_distance = float(config.get("min_distance", 0.0))
	_max_distance = float(config.get("max_distance", 0.0))
	_attempts = int(config.get("placement_attempts", 0))
	_price_base = float(price.get("base", 0.0))
	_price_linear = float(price.get("linear", 0.0))
	_price_quadratic = float(price.get("quadratic", 0.0))


## 下一個寶箱的價格。
func price() -> int:
	return Formulas.chest_price(opened, _price_base, _price_linear, _price_quadratic)


## 前進一步：計時、放置寶箱、偵測玩家走進開啟半徑。回傳這一步玩家是否「剛走進」寶箱。
func step(
	delta: float, player_position: Vector2, map: ArenaMap, spawner: EnemySpawner, rng: Rng
) -> bool:
	if not active:
		timer -= delta
		if timer <= 0.0:
			var point: Vector2 = pick_position(player_position, map, spawner, rng)
			if point.is_finite():
				place(point)
			else:
				spawn_failures += 1
		return false
	var inside: bool = player_position.distance_to(position) <= open_radius
	var entered: bool = inside and not touching
	touching = inside
	return entered


## 把寶箱放在 point（情境也可以直接指定位置）。
func place(point: Vector2) -> void:
	active = true
	position = point
	touching = false


## 寶箱被打開：開啟數 +1，計時下一個。
func take() -> void:
	opened += 1
	active = false
	position = NO_POSITION
	touching = false
	timer = _respawn_delay


## 在玩家周圍的環帶上抽一個合格的位置；都不合格回傳 NO_POSITION。
func pick_position(
	player_position: Vector2, map: ArenaMap, spawner: EnemySpawner, rng: Rng
) -> Vector2:
	for attempt: int in _attempts:
		var angle: float = rng.randf() * TAU
		var distance: float = lerpf(_min_distance, _max_distance, rng.randf())
		var point: Vector2 = player_position + Vector2.from_angle(angle) * distance
		if not map.bounds.grow(-radius).has_point(point):
			continue
		if map.overlaps_circle(point, radius):
			continue
		if spawner != null and not spawner.is_reachable(point):
			continue
		return point
	return NO_POSITION
