class_name EventSchedule
extends RefCounted
## 動態事件的開局時間軸（M-47、SX-42；03-formulas.md 第 19 節「事件」）：純函式，不依賴場景樹。
## - 安全時段：從 0 秒到第一隻災主登場之間，扣掉每個頭目（含災主）登場前後 clearance 秒；
##   剛好差 clearance 秒算安全。沒有災主的地圖安全時段到無限遠。
## - 開始時間在災主登場以後的時間窗不排（災主戰期間跳過）。
## - 每個時間窗先和安全時段取交集；整個窗都不安全時，把整個窗平移到最近的安全時段
##   （移動距離最小的那一邊，一樣近時往後），超出那個時段的部分切掉。
## - 在可用的範圍裡均勻取一個時間（各段依長度加權）；和已排的事件不到 gap 秒就往後推，
##   推到不安全的地方就再推到下一個安全時段的開頭；推過災主就不排。
## - 金袋侏儒另有規則（plan_pushed）：在場上的 life 秒碰到頭目登場就往後延 push 秒，離其他事件不到 gap 秒
##   就推到那一個之後 gap 秒，推到 cutoff（災主登場前 45 秒）以後就不排。

## 往後推的最多次數（每次至少前進一點，實際上幾次就停）。
const MAX_PUSHES: int = 64


## 安全時段（每段 Vector2(開始, 結束)，閉區間，由早到晚）。
static func safe_segments(
	boss_times: PackedFloat32Array, calamity_at: float, clearance: float
) -> Array[Vector2]:
	var segments: Array[Vector2] = [Vector2(0.0, calamity_at)]
	for boss_time: float in boss_times:
		var cut_from: float = boss_time - clearance
		var cut_to: float = boss_time + clearance
		var kept: Array[Vector2] = []
		for segment: Vector2 in segments:
			if cut_to <= segment.x or cut_from >= segment.y:
				kept.append(segment)
				continue
			if segment.x < cut_from:
				kept.append(Vector2(segment.x, cut_from))
			if cut_to < segment.y:
				kept.append(Vector2(cut_to, segment.y))
		segments = kept
	return segments


## 一個時間窗（Vector2(開始, 結束)）實際可用的範圍（見檔頭）。沒有安全時段、或窗在災主之後時是空的。
static func window_ranges(
	window: Vector2, segments: Array[Vector2], calamity_at: float = INF
) -> Array[Vector2]:
	var result: Array[Vector2] = []
	if window.x >= calamity_at:
		return result
	for segment: Vector2 in segments:
		var lo: float = maxf(window.x, segment.x)
		var hi: float = minf(window.y, segment.y)
		if lo <= hi:
			result.append(Vector2(lo, hi))
	if not result.is_empty():
		return result
	var length: float = window.y - window.x
	var best: Vector2 = Vector2.INF
	var best_distance: float = INF
	for segment: Vector2 in segments:
		var moved: Vector2
		var distance: float
		if segment.y < window.x:
			distance = window.x - segment.y
			moved = Vector2(maxf(segment.x, segment.y - length), segment.y)
		else:
			distance = segment.x - window.y
			moved = Vector2(segment.x, minf(segment.y, segment.x + length))
		if distance <= best_distance:
			best_distance = distance
			best = moved
	if best.is_finite():
		result.append(best)
	return result


## t 是否在安全時段裡。
static func is_safe(t: float, segments: Array[Vector2]) -> bool:
	for segment: Vector2 in segments:
		if t >= segment.x and t <= segment.y:
			return true
	return false


## t 之後（含 t）最早的時間：在安全時段裡、離 taken 的每一個都至少 gap 秒。找不到時 INF。
static func next_free(
	t: float, segments: Array[Vector2], taken: PackedFloat32Array, gap: float
) -> float:
	var at: float = t
	for push: int in MAX_PUSHES:
		var moved: bool = false
		if not is_safe(at, segments):
			var next_start: float = INF
			for segment: Vector2 in segments:
				if segment.x > at:
					next_start = minf(next_start, segment.x)
			if not is_finite(next_start):
				return INF
			at = next_start
			moved = true
		for other: float in taken:
			if absf(at - other) < gap:
				at = other + gap
				moved = true
		if not moved:
			return at
	return INF


## 依序替每個時間窗排一個時間（windows：Vector2 陣列，由早到晚）。排不進的窗略過，所以結果可能比窗少。
## taken：其他已排的事件時間（一起算 gap；不會改動它）。rng：這個時間軸自己的亂數。calamity_at：災主登場秒數。
static func plan(
	windows: Array[Vector2],
	segments: Array[Vector2],
	taken: PackedFloat32Array,
	gap: float,
	rng: Rng,
	calamity_at: float = INF
) -> PackedFloat32Array:
	var result: PackedFloat32Array = []
	var used: PackedFloat32Array = taken.duplicate()
	for window: Vector2 in windows:
		var ranges: Array[Vector2] = window_ranges(window, segments, calamity_at)
		if ranges.is_empty():
			continue
		var at: float = next_free(_pick(ranges, rng), segments, used, gap)
		if not is_finite(at):
			continue
		result.append(at)
		used.append(at)
	return result


## 金袋侏儒的時間軸（見檔頭）：每個窗均勻取一點，再照規則往後推。boss_times：頭目（含災主）登場秒數。
## taken：其他已排的事件（號角；不會改動它）。結果可能比窗少。
static func plan_pushed(
	windows: Array[Vector2],
	boss_times: PackedFloat32Array,
	life: float,
	push: float,
	cutoff: float,
	taken: PackedFloat32Array,
	gap: float,
	rng: Rng
) -> PackedFloat32Array:
	var result: PackedFloat32Array = []
	var used: PackedFloat32Array = taken.duplicate()
	for window: Vector2 in windows:
		var at: float = pushed(
			rng.randf_range(window.x, window.y), boss_times, life, push, used, gap
		)
		if at >= cutoff:
			continue
		result.append(at)
		used.append(at)
	return result


## t 照金袋侏儒的規則往後推到哪裡（見檔頭；推不停時 INF）。
static func pushed(
	t: float,
	boss_times: PackedFloat32Array,
	life: float,
	push: float,
	taken: PackedFloat32Array,
	gap: float
) -> float:
	var at: float = t
	for k: int in MAX_PUSHES:
		var moved: bool = false
		for boss_at: float in boss_times:
			if boss_at >= at and boss_at <= at + life:
				at += push
				moved = true
				break
		if moved:
			continue
		for other: float in taken:
			if absf(at - other) < gap:
				at = other + gap
				moved = true
				break
		if not moved:
			return at
	return INF


## 資料的時間窗（[[開始, 結束], …]）轉成 Vector2 陣列；格式不對的略過。
static func read_windows(value: Variant) -> Array[Vector2]:
	var result: Array[Vector2] = []
	if not value is Array:
		return result
	for entry: Variant in value:
		if entry is Array and (entry as Array).size() == 2:
			result.append(Vector2(float(entry[0]), float(entry[1])))
	return result


## 在幾段範圍裡均勻取一點（各段依長度加權；全部長度為 0 時取第一段的開頭）。
static func _pick(ranges: Array[Vector2], rng: Rng) -> float:
	var total: float = 0.0
	for range_value: Vector2 in ranges:
		total += range_value.y - range_value.x
	if total <= 0.0:
		return ranges[0].x
	var roll: float = rng.randf() * total
	for range_value: Vector2 in ranges:
		var length: float = range_value.y - range_value.x
		if roll <= length:
			return range_value.x + roll
		roll -= length
	return ranges[ranges.size() - 1].y
