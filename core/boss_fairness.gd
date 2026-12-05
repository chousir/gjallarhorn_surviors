class_name BossFairness
extends RefCounted
## 頭目招式的公平性（SX-20）：每一招在「最壞位置」要逃多遠、有多少時間，分成走得掉、要衝刺、
## 不公平。純函式、不依賴場景樹；招式是展開後的技能資料（MonsterAbilities.resolve）。
##
## 逃離距離都含玩家的身體半徑（命中判定是「身體碰到範圍」，HazardField.touches）：
## - 以自己或玩家為中心的圓（重擊、撲擊、閃離）：最壞在圓心，半徑 + 身體半徑。
## - 環（重擊的 inner_radius）：最壞在環的中線，(外半徑 − 內半徑) ÷ 2 + 身體半徑。
## - 扇形：沿中軸找最難逃的點（往外出半徑、往側邊出扇形，取近的）；側邊的落點還要在頭目的
##   貼身範圍（身體半徑 + close_reach，不含玩家身體半徑）之外。
## - 長條：最壞在中線，寬度 ÷ 2 + 身體半徑。
## - 落石、毒池（一個在玩家腳下、其餘一圈）：從玩家位置到「所有圓的聯集之外」最近的點。
## - 環狀彈幕（方向固定）：玩家從貼身開始、在可用時間內往外走到的距離上，兩發之間要放得下身體；
##   多波轉角時，換到下一個空隙要在波間隔內走得到。只分公平、不公平（不靠衝刺）。
## - 扇形齊射（出招時才瞄準玩家）：只有飛行時間能躲，在最近的施放距離算；離開扇形或鑽進空隙取近的。
## - 加開礦車（carts）：出招時才在離玩家至少 min_distance 的軌道格出現，側移離開軌道 = 車身半徑 + 身體半徑。
## - 放霧（fog）沒有傷害，和召喚一樣不評；火痕（line_charge 的 pool_duration）就是剛逃出的長條，
##   和重擊留池一樣不另外評。
## 可用時間 = 預備時間 × tempo − 追蹤時間（track；撲擊至少 leap_time）− 反應餘裕；齊射是飛行時間 − 反應餘裕，
## 加開礦車是 min_distance ÷ 車速 − 反應餘裕（開過來的時間，預備不算）。
## 走得掉：距離 ÷ 移速 ≤ 可用時間；要衝刺：一次衝刺（比較弱的劍士衝刺）＋其餘步行 ≤ 可用時間；
## 其餘不公平。
## 連招（combo）、重擊的 count、彈幕的波：段與段之間的空檔不少於 min_gap；要衝刺的招連續落下時，
## 間隔不少於衝刺冷卻 + dash_margin（否則算不公平）。不同招之間的輪替不在這裡檢查。
## 連續技（sequences）：每一步的招本來就在招式表裡、照上面評估；另外檢查步與步之間：上一步落下
## （最後一段結算）到下一步的預警出現 = 收尾的移動（settle_time）+ delay × tempo，不少於 min_gap；
## 整串裡相鄰兩次「要衝刺」的落下（跨步）間隔不少於衝刺冷卻 + dash_margin。
## settle_time 與 sequence_delay 也是 BossController 排程用的規則（同一份）。

const CLASS_WALK: int = 0
const CLASS_DASH: int = 1
const CLASS_UNFAIR: int = 2
## 報告用的名稱（依 CLASS_*）。
const CLASS_NAMES: PackedStringArray = ["walk", "dash", "unfair"]
## 浮點誤差的容忍（剛好等於門檻算通過）。
const EPSILON: float = 0.0001
## 扇形沿中軸找最壞位置的步長（公尺）。
const CONE_STEP: float = 0.01

const KEY_SPEED: String = "speed"
const KEY_PAD: String = "pad"
const KEY_DASH_DISTANCE: String = "dash_distance"
const KEY_DASH_TIME: String = "dash_time"
const KEY_DASH_COOLDOWN: String = "dash_cooldown"
const KEY_REACTION: String = "reaction"
const KEY_MIN_GAP: String = "min_gap"
const KEY_DASH_MARGIN: String = "dash_margin"
const KEY_CLOSE_REACH: String = "close_reach"


## 從平衡資料組 config。balance：GameData.balance（player、boss_ai 兩節）；dodge：比較弱的閃避
## （劍士職業檔的 dodge）。
static func config_from(balance: Dictionary, dodge: Dictionary) -> Dictionary:
	var player: Dictionary = balance.get("player", {})
	var boss_ai: Dictionary = balance.get("boss_ai", {})
	return {
		KEY_SPEED: float(player.get("move_speed", 0.0)),
		KEY_PAD: float(player.get("radius", 0.0)),
		KEY_DASH_DISTANCE: float(dodge.get("distance", 0.0)),
		KEY_DASH_TIME: float(dodge.get("duration", 0.0)),
		KEY_DASH_COOLDOWN: float(dodge.get("cooldown", 0.0)),
		KEY_REACTION: float(boss_ai.get("fairness_reaction", 0.0)),
		KEY_MIN_GAP: float(boss_ai.get("fairness_min_gap", 0.0)),
		KEY_DASH_MARGIN: float(boss_ai.get("fairness_dash_margin", 0.0)),
		KEY_CLOSE_REACH: float(boss_ai.get("close_reach", 0.0)),
	}


## 環（inner > 0）或實心圓的逃離距離。
static func circle_escape(outer: float, inner: float, pad: float) -> float:
	if inner > 0.0:
		return (outer - inner) * 0.5 + pad
	return outer + pad


## 扇形（radius、全角 angle_deg）的逃離距離；guard：頭目貼身範圍的半徑（從頭目中心算）。
static func cone_escape(radius: float, angle_deg: float, pad: float, guard: float) -> float:
	var half: float = deg_to_rad(angle_deg) * 0.5
	var edge: Vector2 = Vector2.from_angle(half)
	var normal: Vector2 = Vector2.from_angle(half + PI * 0.5)
	# 側邊的落點在「邊外推 pad 的那條線」上，離頭目中心至少 guard。
	var t_min: float = sqrt(maxf(0.0, guard * guard - pad * pad))
	var t_max: float = radius + pad
	var worst: float = 0.0
	var d: float = 0.0
	while d <= radius:
		var point: Vector2 = Vector2(d, 0.0)
		var outward: float = radius + pad - d
		var side: float = INF
		if t_min <= t_max:
			var t: float = clampf(point.dot(edge), t_min, t_max)
			side = point.distance_to(edge * t + normal * pad)
		worst = maxf(worst, minf(outward, side))
		d += CONE_STEP
	return worst


## 原點到「circles（x, y = 圓心，z = 半徑）的聯集之外」最近的距離。最近的點不是在某個圓上離原點
## 最近或最遠的那一點，就是兩圓的交點；逐一檢查沒有被其他圓蓋住的候選。
static func nearest_free(circles: Array[Vector3]) -> float:
	var candidates: Array[Vector2] = [Vector2.ZERO]
	for i: int in circles.size():
		var c: Vector2 = Vector2(circles[i].x, circles[i].y)
		var r: float = circles[i].z
		var toward: Vector2 = c.normalized() if c.length() > EPSILON else Vector2.RIGHT
		candidates.append(c - toward * r)
		candidates.append(c + toward * r)
		for j: int in range(i + 1, circles.size()):
			candidates.append_array(
				_intersections(c, r, Vector2(circles[j].x, circles[j].y), circles[j].z)
			)
	var best: float = INF
	for point: Vector2 in candidates:
		if point.length() < best and not _covered(point, circles):
			best = point.length()
	return best


## 落石、毒池：一個在玩家腳下，其餘 count − 1 個平均排在離玩家 spread 的一圈上。
static func scatter_escape(radius: float, count: int, spread: float, pad: float) -> float:
	var circles: Array[Vector3] = [Vector3(0.0, 0.0, radius + pad)]
	for k: int in maxi(0, count - 1):
		var at: Vector2 = Vector2.from_angle(TAU * k / maxi(1, count - 1)) * spread
		circles.append(Vector3(at.x, at.y, radius + pad))
	return nearest_free(circles)


## 扇形齊射：玩家在施放距離 distance、正對中間；往側邊走多遠能讓每一發（中心線）離身體中心
## 至少 projectile_radius + pad（鑽進空隙或離開扇形，取近的）。
static func volley_escape(
	distance: float, count: int, spread_deg: float, projectile_radius: float, pad: float
) -> float:
	var reach: float = projectile_radius + pad
	var half: float = deg_to_rad(spread_deg) * 0.5
	var blocked: Array[Vector2] = []
	for k: int in count:
		var angle: float = 0.0 if count == 1 else lerpf(-half, half, float(k) / (count - 1))
		var center: float = distance * tan(angle)
		var width: float = reach / cos(angle)
		blocked.append(Vector2(center - width, center + width))
	var candidates: Array[float] = [0.0]
	for band: Vector2 in blocked:
		candidates.append(band.x)
		candidates.append(band.y)
	var best: float = INF
	for x: float in candidates:
		var free: bool = true
		for band: Vector2 in blocked:
			if x > band.x + EPSILON and x < band.y - EPSILON:
				free = false
				break
		if free:
			best = minf(best, absf(x))
	return best


## 一招出完後頭目還在移動的時間（衝撞沿長條衝到底）；連續技的下一步等它停下來才開始算 delay。
static func settle_time(skill: Dictionary) -> float:
	if str(skill.get("id", "")) == "line_charge":
		return float(skill.get("dash_time", 0.0))
	return 0.0


## 連續技一步的 delay（秒）：跟連招間隔一樣乘上階段的節奏倍數。
static func sequence_delay(step: Dictionary, tempo: float) -> float:
	return float(step.get("delay", 0.0)) * tempo


## 一招（含連招的每一段、重擊補圓）從預警出現起算的各次落下時間，與出完的時間（最後一段結算）。
## 回傳 [落下時間（PackedFloat32Array）, 出完的時間]；彈幕的後幾波不算落下（另外檢查）。
## 加開礦車的落下 = 預備 × tempo + min_distance ÷ 車速（最早開到的時間）；出完的時間照預備。
static func cast_timeline(skill: Dictionary, tempo: float) -> Array:
	var windup: float = float(skill.get("windup", 0.0)) * tempo
	var segment: float = windup
	var landings: PackedFloat32Array = [windup]
	if str(skill.get("id", "")) == "carts":
		landings[0] = windup + cart_travel(skill)
	if str(skill.get("id", "")) == "slam" and int(skill.get("count", 1)) > 1:
		var spacing: float = float(skill.get("spacing", 0.0))
		for j: int in range(1, int(skill.get("count", 1))):
			landings.append(windup + spacing * j)
		segment = windup + spacing * (int(skill.get("count", 1)) - 1)
	elif str(skill.get("id", "")) == "barrage":
		segment = (
			windup
			+ (
				float(skill.get("wave_interval", 0.0))
				* tempo
				* (maxi(1, int(skill.get("waves", 1))) - 1)
			)
		)
	var combo: Dictionary = skill.get("combo", {})
	var repeat: int = maxi(1, int(combo.get("repeat", 1)))
	var interval: float = float(combo.get("interval", 0.0)) * tempo
	var one: PackedFloat32Array = landings.duplicate()
	var finish: float = segment
	for r: int in range(1, repeat):
		var start: float = (segment + interval) * r
		for t: float in one:
			landings.append(start + t)
		finish = start + segment
	return [landings, finish]


## 一個連續技的步間問題。skills：同一張招式表（展開後）；classes：每一招的分類（-1 = 沒有傷害範圍）。
static func sequence_problems(
	sequence: Dictionary, skills: Array, classes: PackedInt32Array, tempo: float, config: Dictionary
) -> PackedStringArray:
	var problems: PackedStringArray = []
	var min_gap: float = float(config[KEY_MIN_GAP])
	var dash_gap: float = float(config[KEY_DASH_COOLDOWN]) + float(config[KEY_DASH_MARGIN])
	var steps: Array = sequence.get("steps", [])
	var clock: float = 0.0
	var last_dash: float = -INF
	var last_dash_step: int = -1
	for k: int in steps.size():
		var step: Dictionary = steps[k]
		var index: int = int(step.get("index", -1))
		if index < 0 or index >= skills.size():
			continue
		var skill: Dictionary = skills[index]
		if k > 0:
			var previous: Dictionary = skills[int((steps[k - 1] as Dictionary).get("index", 0))]
			var gap: float = settle_time(previous) + sequence_delay(step, tempo)
			if gap < min_gap - EPSILON:
				problems.append(
					"step %d: %.2f s after the previous step lands, too short" % [k, gap]
				)
			clock += gap
		var timeline: Array = cast_timeline(skill, tempo)
		if classes[index] == CLASS_DASH:
			for landing: float in timeline[0]:
				var at: float = clock + landing
				if (
					last_dash_step >= 0
					and last_dash_step != k
					and at - last_dash < dash_gap - EPSILON
				):
					problems.append(
						(
							"step %d: needs a dash %.2f s after step %d's dash"
							% [k, at - last_dash, last_dash_step]
						)
					)
				last_dash = at
				last_dash_step = k
		clock += float(timeline[1])
	return problems


## 加開礦車從出現到開到玩家最少要幾秒：min_distance ÷ 車速（車速 0 時 INF）。
static func cart_travel(skill: Dictionary) -> float:
	var speed: float = float(skill.get("speed", 0.0))
	return float(skill.get("min_distance", 0.0)) / speed if speed > 0.0 else INF


## 走得掉、要衝刺、不公平（CLASS_*）。
static func classify(distance: float, available: float, config: Dictionary) -> int:
	var speed: float = float(config[KEY_SPEED])
	if distance / speed <= available + EPSILON:
		return CLASS_WALK
	var dash: float = (
		float(config[KEY_DASH_TIME])
		+ maxf(0.0, distance - float(config[KEY_DASH_DISTANCE])) / speed
	)
	return CLASS_DASH if dash <= available + EPSILON else CLASS_UNFAIR


## 一招的評估：{class, distance, available, problems}；召喚、放霧這類沒有傷害範圍的招回傳空字典。
## tempo：階段的節奏倍數；boss_radius：頭目的身體半徑。
static func evaluate(
	skill: Dictionary, tempo: float, boss_radius: float, config: Dictionary
) -> Dictionary:
	var kind: String = str(skill.get("id", ""))
	var pad: float = float(config[KEY_PAD])
	var windup: float = float(skill.get("windup", 0.0)) * tempo
	var track: float = float(skill.get("track", 0.0))
	if kind == "pounce" and track > 0.0:
		track = maxf(track, float(skill.get("leap_time", 0.0)))
	var available: float = windup - track - float(config[KEY_REACTION])
	var distance: float = 0.0
	match kind:
		"slam":
			distance = circle_escape(
				float(skill.get("radius", 0.0)), float(skill.get("inner_radius", 0.0)), pad
			)
		"pounce", "blink":
			distance = circle_escape(float(skill.get("radius", 0.0)), 0.0, pad)
		"cone":
			var guard: float = boss_radius + float(config[KEY_CLOSE_REACH])
			distance = cone_escape(
				float(skill.get("radius", 0.0)), float(skill.get("angle_deg", 0.0)), pad, guard
			)
		"line_charge":
			distance = float(skill.get("width", 0.0)) * 0.5 + pad
		"rockfall", "pool":
			distance = scatter_escape(
				float(skill.get("radius", 0.0)),
				int(skill.get("count", 1)),
				float(skill.get("spread", 0.0)),
				pad
			)
		"barrage":
			return _barrage(skill, tempo, boss_radius, available, config)
		"volley":
			var near: float = maxf(float(skill.get("min_range", 0.0)), boss_radius + pad)
			available = (
				near / float(skill.get("projectile_speed", 1.0)) - float(config[KEY_REACTION])
			)
			distance = volley_escape(
				near,
				int(skill.get("count", 1)),
				float(skill.get("spread_deg", 0.0)),
				float(skill.get("projectile_radius", 0.0)),
				pad
			)
		"carts":
			available = cart_travel(skill) - float(config[KEY_REACTION])
			distance = float(skill.get("radius", 0.0)) + pad
		_:
			return {}
	var result: Dictionary = {
		"class": classify(distance, available, config),
		"distance": distance,
		"available": available,
		"problems": PackedStringArray(),
	}
	_check_repeats(skill, tempo, windup, result, config)
	return result


## 一隻頭目的全部招式（登場時的招式表與各階段）：[{monster, phase, index, skill, class, distance,
## available, problems}]；phase 0 是登場時的招式表。沒有傷害範圍的招不列。
## 連續技一串一列：{monster, phase, index, skill = "sequence <id>", class = CLASS_UNFAIR 或 CLASS_WALK,
## problems}（只看步間；每一步的招在自己那一列）。
static func monster_rows(monster: Dictionary, config: Dictionary) -> Array[Dictionary]:
	var tables: Array[Array] = [
		[1.0, monster.get("skills", []), monster.get(MonsterAbilities.SEQUENCES, [])]
	]
	for phase: Variant in monster.get("phases", []):
		var entry: Dictionary = phase
		tables.append(
			[
				float(entry.get("tempo", 1.0)),
				entry["skills"],
				entry.get(MonsterAbilities.SEQUENCES, [])
			]
		)
	var rows: Array[Dictionary] = []
	var radius: float = float(monster.get("radius", 0.0))
	for p: int in tables.size():
		var skills: Array = tables[p][1]
		var classes: PackedInt32Array = []
		for i: int in skills.size():
			var row: Dictionary = evaluate(skills[i], float(tables[p][0]), radius, config)
			classes.append(-1 if row.is_empty() else int(row["class"]))
			if row.is_empty():
				continue
			row["monster"] = str(monster.get("id", ""))
			row["phase"] = p
			row["index"] = i
			row["skill"] = str((skills[i] as Dictionary).get("id", ""))
			if (
				int(row["class"]) == CLASS_UNFAIR
				and (row["problems"] as PackedStringArray).is_empty()
			):
				# PackedStringArray 是值型別：改完要放回去。
				var problems: PackedStringArray = row["problems"]
				problems.append(
					(
						"unfair: %.2f m to escape in %.2f s even with a dash"
						% [row["distance"], row["available"]]
					)
				)
				row["problems"] = problems
			rows.append(row)
		var sequences: Array = tables[p][2]
		for i: int in sequences.size():
			var sequence: Dictionary = sequences[i]
			var found: PackedStringArray = sequence_problems(
				sequence, skills, classes, float(tables[p][0]), config
			)
			(
				rows
				. append(
					{
						"monster": str(monster.get("id", "")),
						"phase": p,
						"index": i,
						"skill": "sequence %s" % sequence.get("id", ""),
						"class": CLASS_UNFAIR if not found.is_empty() else CLASS_WALK,
						"distance": 0.0,
						"available": 0.0,
						"problems": found,
					}
				)
			)
	return rows


## 環狀彈幕：從貼身往外走到的距離上，兩發之間放得下身體；多波時換空隙要來得及。
static func _barrage(
	skill: Dictionary, tempo: float, boss_radius: float, available: float, config: Dictionary
) -> Dictionary:
	var pad: float = float(config[KEY_PAD])
	var speed: float = float(config[KEY_SPEED])
	var reach: float = boss_radius + pad + speed * maxf(0.0, available)
	var count: int = maxi(1, int(skill.get("count", 1)))
	var half_gap: float = reach * sin(PI / count)
	var need: float = float(skill.get("projectile_radius", 0.0)) + pad
	var problems: PackedStringArray = []
	if half_gap < need - EPSILON:
		problems.append("barrage: no gap for the body at %.2f m" % reach)
	if int(skill.get("waves", 1)) > 1:
		var interval: float = float(skill.get("wave_interval", 0.0)) * tempo
		var shift: float = reach * deg_to_rad(float(skill.get("rotate_deg", 0.0))) / speed
		if interval < float(config[KEY_MIN_GAP]) - EPSILON:
			problems.append("barrage: wave interval %.2f s too short" % interval)
		if shift > interval + EPSILON:
			problems.append(
				"barrage: %.2f s to reach the next gap, waves every %.2f s" % [shift, interval]
			)
	return {
		"class": CLASS_WALK if problems.is_empty() else CLASS_UNFAIR,
		"distance": half_gap,
		"available": reach,
		"problems": problems,
	}


## 連招與重擊 count 的空檔與衝刺間隔（寫進 result 的 problems，衝刺間隔不夠時改成不公平）。
static func _check_repeats(
	skill: Dictionary, tempo: float, windup: float, result: Dictionary, config: Dictionary
) -> void:
	var problems: PackedStringArray = result["problems"]
	var min_gap: float = float(config[KEY_MIN_GAP])
	var dash_gap: float = float(config[KEY_DASH_COOLDOWN]) + float(config[KEY_DASH_MARGIN])
	var dash: bool = int(result["class"]) == CLASS_DASH
	var combo: Dictionary = skill.get("combo", {})
	if int(combo.get("repeat", 1)) > 1:
		var interval: float = float(combo.get("interval", 0.0)) * tempo
		if interval < min_gap - EPSILON:
			problems.append("combo: interval %.2f s too short" % interval)
		if dash and interval + windup < dash_gap - EPSILON:
			problems.append("combo: every segment needs a dash, %.2f s apart" % (interval + windup))
			result["class"] = CLASS_UNFAIR
	if str(skill.get("id", "")) == "slam" and int(skill.get("count", 1)) > 1:
		var spacing: float = float(skill.get("spacing", 0.0))
		if spacing < min_gap - EPSILON:
			problems.append("slam count: spacing %.2f s too short" % spacing)
		if dash and spacing < dash_gap - EPSILON:
			problems.append("slam count: every circle needs a dash, %.2f s apart" % spacing)
			result["class"] = CLASS_UNFAIR
	result["problems"] = problems


static func _covered(point: Vector2, circles: Array[Vector3]) -> bool:
	for circle: Vector3 in circles:
		if point.distance_to(Vector2(circle.x, circle.y)) < circle.z - EPSILON:
			return true
	return false


static func _intersections(a: Vector2, ra: float, b: Vector2, rb: float) -> Array[Vector2]:
	var d: float = a.distance_to(b)
	if d < EPSILON or d > ra + rb or d < absf(ra - rb):
		return []
	var along: float = (ra * ra - rb * rb + d * d) / (2.0 * d)
	var height: float = sqrt(maxf(0.0, ra * ra - along * along))
	var axis: Vector2 = (b - a) / d
	var base: Vector2 = a + axis * along
	var perpendicular: Vector2 = Vector2(-axis.y, axis.x) * height
	return [base + perpendicular, base - perpendicular]
