class_name FlowField
extends RefCounted
## 流場尋路（04-architecture.md 第 5 節）：以目標（玩家）所在格為起點的 Dijkstra 距離圖，
## 每一格記下「往目標該走哪個方向」，怪物只要查自己所在格就知道怎麼繞過障礙。
##
## 做法：
## - 格子沿用地圖的可行走格（ArenaMap.build_blocked_cells，依單位半徑外擴）。
## - 八方向、直走成本 10、斜走成本 14，斜走不能切過障礙物的角。成本是小整數，所以用
##   「依成本分桶」的佇列，不需要堆積。只算到離目標 max_distance 的路徑距離為止。
## - 每格的結果是一個代碼（見 CODE_*）。能直線看到目標的格子標成 CODE_DIRECT，
##   怪物在這些格子直接朝目標走，其餘才沿流場走；否則空地上的怪會排成八方向的星芒狀。
## - 被障礙物外擴範圍蓋住的格子不展開，但會記下「往最近的可行走格」的方向，
##   讓貼著牆的小型怪走得出來。
## - 計算分散在多幀（每次 advance 展開 cells_per_step 格），算完才與目前使用中的結果交換。
##   目標沒有換格就不重算。
## - 牆邊成本（WP3A.4，flow_wall_cost）：緊鄰障礙物的格子多一點成本，最短路離牆一格。
## - 算完的路徑長度也保留（與 codes 一起交換，不含牆邊成本），distance_at 回傳路徑距離
##   （WP3A.4：生成點要走得到、回收卡住的怪）。障礙物外擴範圍內、緊鄰可行走格的格子也記下長度
##   （不展開），貼牆的小型怪不會被當成「沒算到」。
## 不依賴場景樹。熱迴圈（EnemyManager）直接讀取 codes，請勿從外部寫入。

## 這一格沒有算到（太遠、被圍住，或在障礙物深處）：直接朝目標走。
const CODE_NONE: int = 0
## 這一格能直線看到目標：直接朝目標走。
const CODE_DIRECT: int = 1
## 代碼 ≥ 這個值時，方向 = DIRECTIONS[代碼 - CODE_FIRST_DIRECTION]。
const CODE_FIRST_DIRECTION: int = 2
const DIAGONAL: float = 0.70710678
## 八個方向的單位向量：右、左、下、上、右下、左下、右上、左上（x = 右，y = 下／+Z）。
const DIRECTIONS: PackedVector2Array = [
	Vector2(1.0, 0.0),
	Vector2(-1.0, 0.0),
	Vector2(0.0, 1.0),
	Vector2(0.0, -1.0),
	Vector2(DIAGONAL, DIAGONAL),
	Vector2(-DIAGONAL, DIAGONAL),
	Vector2(DIAGONAL, -DIAGONAL),
	Vector2(-DIAGONAL, -DIAGONAL),
]
## DIRECTIONS 中每個方向的反方向的索引。
const OPPOSITE: PackedInt32Array = [1, 0, 3, 2, 7, 6, 5, 4]
const DIRECTION_COUNT: int = 8
## 前四個方向是直走，之後是斜走。
const FIRST_DIAGONAL: int = 4
const COST_STRAIGHT: int = 10
const COST_DIAGONAL: int = 14
## 分桶數：必須是 2 的次方且大於最大的單步成本（斜走 + 牆邊成本）。
const BUCKET_COUNT: int = 64
const BUCKET_MASK: int = BUCKET_COUNT - 1
## 牆邊成本的上限：COST_DIAGONAL + MAX_WALL_COST < BUCKET_COUNT。
const MAX_WALL_COST: int = BUCKET_COUNT - COST_DIAGONAL - 1
const UNREACHED: int = 1 << 30
const NO_CELL: int = -1

## 使用中的結果：每格一個代碼。格陣列外圍多一圈（視為障礙物），格索引 = y × width + x。
var codes: PackedByteArray = []
## 含外圈的格數。
var width: int = 0
var height: int = 0
## 含外圈的格陣列左上角（世界座標）與格寬的倒數。
var origin: Vector2 = Vector2.ZERO
var inv_cell_size: float = 1.0
## 使用中的結果：沿流場走到目標的路徑長度（直走一格 = COST_STRAIGHT，不含牆邊成本；
## 沒算到 = UNREACHED），格索引同 codes。
var lengths: PackedInt32Array = []
## 使用中的結果是以哪一格為目標算的（NO_CELL = 還沒有結果）。
var target_cell: int = NO_CELL
## 完成過幾次計算。
var build_count: int = 0

var _blocked: PackedByteArray = []
var _max_cost: int = 0
var _interval: float = 0.0
var _cells_per_step: int = 0

## 每格額外的成本：緊鄰障礙物外擴範圍的可行走格 = flow_wall_cost，其餘 0。
var _wall_penalty: PackedInt32Array = []
var _offsets: PackedInt32Array = []
var _costs: PackedInt32Array = []
## 斜走時要檢查的兩個直向鄰格（相對位移）；直走的項目不使用。
var _corner_a: PackedInt32Array = []
var _corner_b: PackedInt32Array = []

# 計算中的狀態。
var _building: bool = false
var _work_codes: PackedByteArray = []
var _work_target: int = NO_CELL
var _work_target_x: int = 0
var _work_target_y: int = 0
## Dijkstra 用的成本（含牆邊成本）與同一條路徑的實際長度（不含）。
var _distances: PackedInt32Array = []
var _lengths: PackedInt32Array = []
var _buckets: Array[PackedInt32Array] = []
var _pending: int = 0
var _current_cost: int = 0
var _since_build_started: float = 0.0


## agent_radius：可行走格外擴的半徑（通常是最大的怪物半徑加一點邊距）。
## config：balance.json 的 "enemies" 區段，使用 flow_radius（算到離目標多遠，世界單位）、
## flow_interval（兩次計算開始之間至少隔幾秒）、flow_cells_per_frame（每次 advance 展開幾格）、
## flow_wall_cost（牆邊成本，沒寫 = 0）。
func _init(map: ArenaMap, agent_radius: float, config: Dictionary) -> void:
	var size: Vector2i = map.grid_size()
	width = size.x + 2
	height = size.y + 2
	origin = map.bounds.position - Vector2(map.cell_size, map.cell_size)
	inv_cell_size = 1.0 / map.cell_size
	_max_cost = int(float(config.get("flow_radius", 0.0)) * inv_cell_size * COST_STRAIGHT)
	_interval = float(config.get("flow_interval", 0.0))
	_cells_per_step = int(config.get("flow_cells_per_frame", 0))
	_copy_blocked(map.build_blocked_cells(agent_radius), size)
	var cell_count: int = width * height
	codes.resize(cell_count)
	_work_codes.resize(cell_count)
	lengths.resize(cell_count)
	lengths.fill(UNREACHED)
	_lengths.resize(cell_count)
	_distances.resize(cell_count)
	_offsets = [1, -1, width, -width, width + 1, width - 1, -width + 1, -width - 1]
	_build_wall_penalty(int(config.get("flow_wall_cost", 0)))
	_costs = [
		COST_STRAIGHT,
		COST_STRAIGHT,
		COST_STRAIGHT,
		COST_STRAIGHT,
		COST_DIAGONAL,
		COST_DIAGONAL,
		COST_DIAGONAL,
		COST_DIAGONAL,
	]
	_corner_a = [0, 0, 0, 0, 1, -1, 1, -1]
	_corner_b = [0, 0, 0, 0, width, width, -width, -width]
	for index: int in BUCKET_COUNT:
		_buckets.append(PackedInt32Array())


## 每幀呼叫：必要時開始重算，並推進計算中的工作。還沒有任何結果時會一次算完。
func advance(target: Vector2, delta: float) -> void:
	_since_build_started += delta
	if target_cell == NO_CELL:
		rebuild_now(target)
		return
	if not _building:
		if _since_build_started < _interval or not _target_moved(target):
			return
		_begin(target)
	if _expand(_cells_per_step):
		_finish()


## 目標是否離開目前的目標格夠遠、需要重算：換了格而且離目標格中心超過一格（WP3A.4）。
## 只看「換格」時，站在兩格交界來回晃的玩家會讓目標格每次重算都換邊；兩邊的最短路不同時
## （例如玩家卡在牆角），怪物會跟著來回掉頭、原地打轉。
func _target_moved(target: Vector2) -> bool:
	if cell_index_of(target) == target_cell:
		return false
	var reach: float = 1.0 / inv_cell_size
	return target.distance_squared_to(cell_center(target_cell)) > reach * reach


## 立刻以 target 為目標算完整個流場（進場時，或測試用）。
func rebuild_now(target: Vector2) -> void:
	_begin(target)
	_expand(UNREACHED)
	_finish()


## 是否正在分幀計算下一份結果。
func is_building() -> bool:
	return _building


## 點所在的格索引（地圖外的點算進最近的邊緣格）。
func cell_index_of(point: Vector2) -> int:
	var local: Vector2 = (point - origin) * inv_cell_size
	return clampi(int(local.y), 1, height - 2) * width + clampi(int(local.x), 1, width - 2)


## 格索引 → 格中心（世界座標）。
func cell_center(cell: int) -> Vector2:
	@warning_ignore("integer_division")
	var row: int = cell / width
	return origin + (Vector2(cell % width, row) + Vector2(0.5, 0.5)) / inv_cell_size


## 該格是否被障礙物（依外擴半徑）蓋住。
func is_blocked(cell: int) -> bool:
	return _blocked[cell] != 0


## point 到目標格的路徑距離（世界單位，八方向格子路徑，所以略大於直線距離）；
## 沒算到（太遠、被圍住、在障礙物深處，或還沒有任何結果）時回傳負值。
## 牆邊成本只影響選哪條路，不算進這個距離。
func distance_at(point: Vector2) -> float:
	var length: int = lengths[cell_index_of(point)]
	if length >= UNREACHED:
		return -1.0
	return float(length) / (COST_STRAIGHT * inv_cell_size)


## 使用中的結果的目標格中心（世界座標）；還沒有結果時回傳 Vector2.INF。
func target_point() -> Vector2:
	return Vector2.INF if target_cell == NO_CELL else cell_center(target_cell)


## 站在 point 的單位要前往 target 時該走的方向（單位向量；已經在 target 上時為零向量）。
## target 應該是目前的目標位置：直視或沒算到的格子會直接朝它走。
func direction_at(point: Vector2, target: Vector2) -> Vector2:
	var code: int = codes[cell_index_of(point)]
	if code >= CODE_FIRST_DIRECTION:
		return DIRECTIONS[code - CODE_FIRST_DIRECTION]
	return point.direction_to(target)


# ---- 內部 ----


## 把地圖的可行走格（無外圈）複製到含外圈的陣列，外圈一律視為障礙物。
func _copy_blocked(source: PackedByteArray, size: Vector2i) -> void:
	_blocked.resize(width * height)
	_blocked.fill(1)
	for y: int in size.y:
		var from: int = y * size.x
		var to: int = (y + 1) * width + 1
		for x: int in size.x:
			_blocked[to + x] = source[from + x]


## 牆邊成本（WP3A.4）：緊鄰障礙物外擴範圍的可行走格，走進去要多付 wall_cost，
## 所以最短路離牆一格，怪群繞過牆端時不會全部貼著牆排成一列。
## 單步成本必須小於桶數，所以 wall_cost 夾在 MAX_WALL_COST 以內。
func _build_wall_penalty(wall_cost: int) -> void:
	_wall_penalty.resize(width * height)
	_wall_penalty.fill(0)
	var penalty: int = clampi(wall_cost, 0, MAX_WALL_COST)
	if penalty == 0:
		return
	for cell: int in range(width + 1, width * (height - 1) - 1):
		if _blocked[cell] != 0:
			continue
		for offset: int in _offsets:
			if _blocked[cell + offset] != 0:
				_wall_penalty[cell] = penalty
				break


func _begin(target: Vector2) -> void:
	_building = true
	_since_build_started = 0.0
	_work_codes.fill(CODE_NONE)
	_distances.fill(UNREACHED)
	_lengths.fill(UNREACHED)
	for bucket: PackedInt32Array in _buckets:
		bucket.clear()
	_work_target = cell_index_of(target)
	_work_target_x = _work_target % width
	@warning_ignore("integer_division")
	_work_target_y = _work_target / width
	# 目標格即使被外擴範圍蓋住（玩家貼著牆）也照樣當起點。
	_distances[_work_target] = 0
	_lengths[_work_target] = 0
	_work_codes[_work_target] = CODE_DIRECT
	_buckets[0].append(_work_target)
	_pending = 1
	_current_cost = 0


func _finish() -> void:
	_building = false
	var previous: PackedByteArray = codes
	codes = _work_codes
	_work_codes = previous
	var previous_lengths: PackedInt32Array = lengths
	lengths = _lengths
	_lengths = previous_lengths
	target_cell = _work_target
	build_count += 1


## 展開至少 budget 格（以整桶為單位，所以會略多）；全部算完時回傳 true。
func _expand(budget: int) -> bool:
	var remaining: int = budget
	while _pending > 0:
		var bucket: PackedInt32Array = _buckets[_current_cost & BUCKET_MASK]
		var size: int = bucket.size()
		# 展開時只會把格子加進別的桶（單步成本都大於 0 且小於桶數），這一桶不會變長。
		for index: int in size:
			var cell: int = bucket[index]
			# 同一格可能被加入多次；只有成本仍然相符的那一次有效。
			if _distances[cell] == _current_cost:
				_expand_cell(cell)
				remaining -= 1
		_pending -= size
		bucket.clear()
		_current_cost += 1
		if remaining <= 0 and _pending > 0:
			return false
	return true


func _expand_cell(cell: int) -> void:
	if cell != _work_target and _sees_target(cell):
		_work_codes[cell] = CODE_DIRECT
	for k: int in DIRECTION_COUNT:
		var neighbor: int = cell + _offsets[k]
		if _blocked[neighbor] != 0:
			# 障礙物外擴範圍內的格子：不展開，只記下走回可行走格的方向與距離。
			# 這些格子不會進佇列，記下距離不影響其他格子的結果。
			if _work_codes[neighbor] == CODE_NONE:
				_work_codes[neighbor] = OPPOSITE[k] + CODE_FIRST_DIRECTION
			_lengths[neighbor] = mini(_lengths[neighbor], _lengths[cell] + _costs[k])
			continue
		if (
			k >= FIRST_DIAGONAL
			and (_blocked[cell + _corner_a[k]] != 0 or _blocked[cell + _corner_b[k]] != 0)
		):
			continue
		var cost: int = _current_cost + _costs[k] + _wall_penalty[neighbor]
		if cost < _distances[neighbor] and cost <= _max_cost:
			_distances[neighbor] = cost
			_lengths[neighbor] = _lengths[cell] + _costs[k]
			_work_codes[neighbor] = OPPOSITE[k] + CODE_FIRST_DIRECTION
			_buckets[cost & BUCKET_MASK].append(neighbor)
			_pending += 1


## 這一格能否直線看到目標格：沿著直線往目標退一格，看那一格（或剛好在兩格中間時的兩格）
## 是否也看得到目標。較靠近目標的格子一定先展開，所以只要查已經寫好的代碼。
## 退的那一步若是斜的，兩側的直向鄰格也必須可行走（與移動相同：不切角）。
## 判定偏保守：算錯時只會把「看得到」當成「看不到」，那些格子改沿流場走，結果仍然正確。
func _sees_target(cell: int) -> bool:
	@warning_ignore("integer_division")
	var dy: int = cell / width - _work_target_y
	var dx: int = cell % width - _work_target_x
	var step_x: int = signi(dx)
	var step_y: int = signi(dy) * width
	var along: int = absi(dx)
	var across: int = absi(dy)
	# straight：只沿主軸退一格；diagonal：主軸與副軸各退一格。
	var straight: int = cell - step_x
	if across > along:
		straight = cell - step_y
		var swap: int = along
		along = across
		across = swap
	var diagonal: int = cell - step_x - step_y
	var twice: int = across * 2
	if twice <= along and _work_codes[straight] != CODE_DIRECT:
		return false
	if twice >= along:
		if _work_codes[diagonal] != CODE_DIRECT:
			return false
		if _blocked[cell - step_x] != 0 or _blocked[cell - step_y] != 0:
			return false
	return true
