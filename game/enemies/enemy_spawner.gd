class_name EnemySpawner
extends RefCounted
## 簡易生成器（階段 1 用）：在鏡頭看不到的環帶上生成怪物，生成率隨時間線性提高。
##
## 環帶 = 畫面照到的地面範圍（矩形）往外 view_margin 之後，再往外 band_width 的那一圈。
## 生成點必須在地圖內且不能壓到障礙物；玩家靠近地圖邊緣時，環帶有一部分在地圖外，
## 抽不到合格位置的那一隻就放棄，不會卡住。
## 種類依 monsters.json 的 spawn_weight 加權抽選。所有亂數都來自傳入的 Rng，同種子可重現。
##
## WP3A.4（docs/plans/phase-03a-review-fixes.md 第 2.2 節）：
## - 生成點要走得到：流場算得到這一點，而且路徑距離不超過直線距離的 max_path_ratio 倍
##   （流場還沒有結果時不檢查）。沒寫 max_path_ratio 時不檢查（WP3A.4 之前的行為）。
## - 回收：一般怪在畫面外（畫面範圍往外 view_margin 以外）待超過 recycle_offscreen_time 秒，
##   而且「流場沒算到牠」「離玩家超過 recycle_distance」「recycle_stall_time 秒內路徑距離沒有比參考點
##   縮短一格以上」任一項成立（參考點見 _should_recycle），就搬到新的生成點（保留 HP，清掉異常狀態）。每一步只檢查一部分怪
##   （每隻約每 recycle_check_interval 秒輪到一次），最多搬 recycle_per_step 隻。
##   菁英以上不回收；停用自動生成（enabled = false）時也不回收。沒寫 recycle_offscreen_time 時不回收。
## 階段 3 會由生成導演與各地圖的波次表取代（03-formulas.md 第 19 節）；屆時回收與「走得到」的檢查
## 要搬過去。
## 不依賴場景樹。

## 抽不到合格位置時的回傳值。
const NO_POSITION: Vector2 = Vector2.INF
const SECONDS_PER_MINUTE: float = 60.0

## 是否依時間自動生成並回收（spawn_batch 不受影響）。
var enabled: bool = true
## 自動生成已經進行的時間（秒）；回收紀錄的時鐘。
var elapsed: float = 0.0
## 累計回收（搬到新生成點）的次數。
var recycled_total: int = 0
## 累計 pick_position 失敗（試了 placement_attempts 次都不合格）的次數。
var pick_failures: int = 0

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
var _max_path_ratio: float = 0.0
var _recycle_offscreen_time: float = 0.0
var _recycle_distance_sq: float = 0.0
var _recycle_stall_time: float = 0.0
var _recycle_per_step: int = 0
var _recycle_check_interval: float = 0.0
## 累積的待生成數（小數）。
var _backlog: float = 0.0
## 累積的待檢查數（小數）與下一隻要檢查的索引。
var _check_backlog: float = 0.0
var _check_cursor: int = 0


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
	_max_path_ratio = float(config.get("max_path_ratio", 0.0))
	_recycle_offscreen_time = float(config.get("recycle_offscreen_time", 0.0))
	var recycle_distance: float = float(config.get("recycle_distance", INF))
	_recycle_distance_sq = recycle_distance * recycle_distance
	_recycle_stall_time = float(config.get("recycle_stall_time", INF))
	_recycle_per_step = int(config.get("recycle_per_step", 0))
	_recycle_check_interval = float(config.get("recycle_check_interval", 0.0))


## 目前的生成率（隻／秒）：起始值 + 每分鐘成長量 × 已進行的分鐘數。
func current_rate() -> float:
	return _base_rate + _rate_growth_per_minute * elapsed / SECONDS_PER_MINUTE


## 每幀呼叫。view：畫面照到的地面範圍（世界座標）。回傳這一步生成了幾隻。
## 場上已達 max_alive 時不生成，也不累積待生成數（回收照常進行）。
func step(delta: float, view: Rect2) -> int:
	if not enabled or delta <= 0.0:
		return 0
	elapsed += delta
	_recycle(delta, view)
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


## 在環帶上抽一個放得下半徑 radius、而且走得到的位置；
## 試了 placement_attempts 次都不合格時回傳 NO_POSITION。
func pick_position(view: Rect2, radius: float) -> Vector2:
	var inner: Rect2 = view.grow(_view_margin)
	var perimeter: float = (inner.size.x + inner.size.y) * 2.0
	for attempt: int in _placement_attempts:
		var along: float = _rng.randf() * perimeter
		var depth: float = _rng.randf() * _band_width
		var point: Vector2 = _point_on_band(inner, along, depth)
		if not _map.overlaps_circle(point, radius) and is_reachable(point):
			return point
	pick_failures += 1
	return NO_POSITION


## 生成點是否走得到（max_path_ratio 沒設定、或流場還沒有結果時一律算走得到）。
func is_reachable(point: Vector2) -> bool:
	if _max_path_ratio <= 0.0:
		return true
	var flow: FlowField = _manager.flow
	var target: Vector2 = flow.target_point()
	if not target.is_finite():
		return true
	var path: float = flow.distance_at(point)
	return path >= 0.0 and path <= point.distance_to(target) * _max_path_ratio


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


# ---- 回收 ----


## 檢查這一步輪到的怪，把符合條件的搬到新的生成點。
func _recycle(delta: float, view: Rect2) -> void:
	var count: int = _manager.count
	if _recycle_offscreen_time <= 0.0 or _recycle_check_interval <= 0.0 or count == 0:
		return
	var target: Vector2 = _manager.flow.target_point()
	if not target.is_finite():
		return
	_check_backlog += float(count) * delta / _recycle_check_interval
	var checks: int = mini(int(_check_backlog), count)
	_check_backlog -= float(int(_check_backlog))
	var visible: Rect2 = view.grow(_view_margin)
	var moved: int = 0
	for k: int in checks:
		_check_cursor = (_check_cursor + 1) % count
		if moved < _recycle_per_step and _should_recycle(_check_cursor, visible, target):
			var point: Vector2 = pick_position(view, _manager.radii[_check_cursor])
			if point.is_finite():
				_manager.relocate(_check_cursor, point)
				moved += 1
				recycled_total += 1


## 更新第 index 隻的回收紀錄，回傳是否該回收。visible：畫面範圍加 view_margin（在裡面的不搬）。
func _should_recycle(index: int, visible: Rect2, target: Vector2) -> bool:
	var manager: EnemyManager = _manager
	if not manager.is_alive(index):
		return false
	if manager.type_rank[manager.types[index]] != EnemyManager.RANK_NORMAL:
		return false
	var position: Vector2 = manager.positions[index]
	var path: float = manager.flow.distance_at(position)
	if _inside(visible, position):
		manager.offscreen_since[index] = -1.0
		manager.best_path[index] = path if path >= 0.0 else INF
		manager.progress_at[index] = elapsed
		return false
	if manager.offscreen_since[index] < 0.0:
		manager.offscreen_since[index] = elapsed
	# 路徑距離比參考點短一格以上才算有進展（距離以格為單位，更小的變化是量化誤差）。
	# 路徑變長時（玩家跑遠）參考點跟著往上移：之後只要往回走就算進展，被甩在後面、正在
	# 走回來的怪不會被當成停住；一直追不上（路徑只增不減）的才算停住。
	if path >= 0.0 and path < manager.best_path[index] - _map.cell_size:
		manager.best_path[index] = path
		manager.progress_at[index] = elapsed
	elif path > manager.best_path[index]:
		manager.best_path[index] = path
	if manager.progress_at[index] < 0.0:
		manager.progress_at[index] = elapsed
	if elapsed - manager.offscreen_since[index] < _recycle_offscreen_time:
		return false
	return (
		path < 0.0
		or position.distance_squared_to(target) > _recycle_distance_sq
		or elapsed - manager.progress_at[index] >= _recycle_stall_time
	)


## 點是否在矩形內（含四邊）。
static func _inside(rect: Rect2, point: Vector2) -> bool:
	return (
		point.x >= rect.position.x
		and point.x <= rect.end.x
		and point.y >= rect.position.y
		and point.y <= rect.end.y
	)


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
