class_name EnemySpawner
extends RefCounted
## 簡易生成器（階段 1 用）：在鏡頭看不到的環帶上生成怪物，生成率隨時間線性提高。
##
## 環帶 = 畫面照到的地面範圍（矩形）往外 view_margin 之後，再往外 band_width 的那一圈。
## 生成點必須在地圖內且不能壓到障礙物；玩家靠近地圖邊緣時，環帶有一部分在地圖外，
## 抽不到合格位置的那一隻就放棄，不會卡住。
## 種類依 monsters.json 的 spawn_weight 加權抽選。所有亂數都來自傳入的 Rng，同種子可重現。
## 階段 3 會由生成導演與各地圖的波次表取代（03-formulas.md 第 19 節）。
## 不依賴場景樹。

## 抽不到合格位置時的回傳值。
const NO_POSITION: Vector2 = Vector2.INF
const SECONDS_PER_MINUTE: float = 60.0

## 是否依時間自動生成（spawn_batch 不受影響）。
var enabled: bool = true
## 自動生成已經進行的時間（秒）。
var elapsed: float = 0.0

var _manager: EnemyManager
var _map: ArenaMap
var _rng: Rng
var _weights: PackedFloat32Array = []
var _max_alive: int = 0
var _base_rate: float = 0.0
var _rate_growth_per_minute: float = 0.0
var _view_margin: float = 0.0
var _band_width: float = 0.0
var _placement_attempts: int = 0
## 累積的待生成數（小數）。
var _backlog: float = 0.0


## monsters：data/monsters.json 的怪物清單（順序須與 EnemyManager 相同）；
## config：balance.json 的 "spawner" 區段。
func _init(
	manager: EnemyManager, map: ArenaMap, rng: Rng, monsters: Array[Dictionary], config: Dictionary
) -> void:
	_manager = manager
	_map = map
	_rng = rng
	for monster: Dictionary in monsters:
		_weights.append(float(monster.get("spawn_weight", 0.0)))
	_max_alive = int(config.get("max_alive", 0))
	_base_rate = float(config.get("base_rate", 0.0))
	_rate_growth_per_minute = float(config.get("rate_growth_per_minute", 0.0))
	_view_margin = float(config.get("view_margin", 0.0))
	_band_width = float(config.get("band_width", 0.0))
	_placement_attempts = int(config.get("placement_attempts", 1))


## 目前的生成率（隻／秒）：起始值 + 每分鐘成長量 × 已進行的分鐘數。
func current_rate() -> float:
	return _base_rate + _rate_growth_per_minute * elapsed / SECONDS_PER_MINUTE


## 每幀呼叫。view：畫面照到的地面範圍（世界座標）。回傳這一步生成了幾隻。
## 場上已達 max_alive 時不生成，也不累積待生成數。
func step(delta: float, view: Rect2) -> int:
	if not enabled or delta <= 0.0:
		return 0
	elapsed += delta
	if _manager.count >= _max_alive:
		_backlog = 0.0
		return 0
	_backlog += current_rate() * delta
	var wanted: int = mini(int(_backlog), _max_alive - _manager.count)
	_backlog -= float(int(_backlog))
	return _spawn(wanted, view)


## 立刻生成 amount 隻（不看生成率與 max_alive，只受 EnemyManager 的容量限制）。
## 回傳實際生成的數量。
func spawn_batch(amount: int, view: Rect2) -> int:
	return _spawn(amount, view)


## 在環帶上抽一個放得下半徑 radius 的位置；試了 placement_attempts 次都不合格時回傳 NO_POSITION。
func pick_position(view: Rect2, radius: float) -> Vector2:
	var inner: Rect2 = view.grow(_view_margin)
	var perimeter: float = (inner.size.x + inner.size.y) * 2.0
	for attempt: int in _placement_attempts:
		var along: float = _rng.randf() * perimeter
		var depth: float = _rng.randf() * _band_width
		var point: Vector2 = _point_on_band(inner, along, depth)
		if not _map.overlaps_circle(point, radius):
			return point
	return NO_POSITION


func _spawn(amount: int, view: Rect2) -> int:
	var spawned: int = 0
	for index: int in amount:
		var type_index: int = _rng.pick_weighted(_weights)
		if type_index < 0:
			break
		var point: Vector2 = pick_position(view, _manager.type_radius[type_index])
		if not point.is_finite():
			continue
		if _manager.spawn(type_index, point) == EnemyManager.NONE:
			break
		spawned += 1
	return spawned


## 沿矩形周長走 along 的距離（從左上角順時針），再往外 depth。
static func _point_on_band(rect: Rect2, along: float, depth: float) -> Vector2:
	var remaining: float = along
	if remaining < rect.size.x:
		return Vector2(rect.position.x + remaining, rect.position.y - depth)
	remaining -= rect.size.x
	if remaining < rect.size.y:
		return Vector2(rect.end.x + depth, rect.position.y + remaining)
	remaining -= rect.size.y
	if remaining < rect.size.x:
		return Vector2(rect.end.x - remaining, rect.end.y + depth)
	remaining -= rect.size.x
	return Vector2(rect.position.x - depth, rect.end.y - minf(remaining, rect.size.y))
