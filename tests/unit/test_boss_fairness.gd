extends GutTest
## 頭目招式的公平性模型（BossFairness，SX-20）：各形狀最壞位置的逃離距離（向量；落石與扇形的參考值
## 由另一套逐方向步進的算法算出）、分類、連招與補圓的間隔規則；現行資料上逃不掉要衝刺的重擊
## 和規劃書（phase-06h-boss-challenge.md 第 2 節）的表一致。全部頭目沒有不公平的招在閘門
## test_gate_boss_fairness 檢查。

const TOLERANCE: float = 0.0001
## 扇形沿中軸取樣的步長造成的誤差上限。
const CONE_TOLERANCE: float = 0.01
## 參考值（逐方向步進 0.005 公尺）的誤差上限。
const MARCH_TOLERANCE: float = 0.006
const PAD: float = 0.45


func _config() -> Dictionary:
	return {
		BossFairness.KEY_SPEED: 5.0,
		BossFairness.KEY_PAD: PAD,
		BossFairness.KEY_DASH_DISTANCE: 4.0,
		BossFairness.KEY_DASH_TIME: 0.15,
		BossFairness.KEY_DASH_COOLDOWN: 4.0,
		BossFairness.KEY_REACTION: 0.25,
		BossFairness.KEY_MIN_GAP: 0.3,
		BossFairness.KEY_DASH_MARGIN: 0.5,
		BossFairness.KEY_CLOSE_REACH: 1.2,
	}


func _live_config() -> Dictionary:
	return BossFairness.config_from(
		GameData.balance, GameData.get_class_data("swordsman").get("dodge", {})
	)


func test_config_reads_data() -> void:
	var config: Dictionary = _live_config()
	for key: String in _config():
		assert_true(config.has(key), "config 有 %s" % key)
	assert_gt(float(config[BossFairness.KEY_SPEED]), 0.0, "移速")
	assert_gt(float(config[BossFairness.KEY_DASH_DISTANCE]), 0.0, "劍士衝刺距離")
	assert_gt(float(config[BossFairness.KEY_REACTION]), 0.0, "反應餘裕在資料裡")


func test_circle_and_ring() -> void:
	assert_almost_eq(BossFairness.circle_escape(3.0, 0.0, PAD), 3.45, TOLERANCE, "圓：半徑 + 身體")
	assert_almost_eq(BossFairness.circle_escape(8.0, 3.0, PAD), 2.95, TOLERANCE, "環：中線")


func test_cone() -> void:
	# 沒有貼身範圍：最壞在中軸 d = R ÷ (1 + sin θ)，距離 = R sin θ ÷ (1 + sin θ) + 身體半徑。
	var plain: float = BossFairness.cone_escape(4.0, 60.0, PAD, 0.0)
	assert_almost_eq(plain, 4.0 * 0.5 / 1.5 + PAD, CONE_TOLERANCE, "60° 扇形")
	# 貼身範圍比扇形還大：側邊出不去，只能往外，最壞在頭目身上。
	assert_almost_eq(BossFairness.cone_escape(4.0, 60.0, PAD, 10.0), 4.45, CONE_TOLERANCE, "只能往外")
	# 參考值（換血前的頭目招式，數字只當公式向量）：8 公尺、70°、身體 1.6 的扇形；3.5 公尺、120°、身體 1.2 的扇形。
	assert_almost_eq(
		BossFairness.cone_escape(8.0, 70.0, PAD, 2.8), 3.3638, CONE_TOLERANCE, "8 公尺 70° 的扇形"
	)
	assert_almost_eq(
		BossFairness.cone_escape(3.5, 120.0, PAD, 2.4), 2.4025, CONE_TOLERANCE, "3.5 公尺 120° 的扇形"
	)


func test_nearest_free() -> void:
	var one: Array[Vector3] = [Vector3(0.0, 0.0, 2.0)]
	assert_almost_eq(BossFairness.nearest_free(one), 2.0, TOLERANCE, "一個圓")
	var two: Array[Vector3] = [Vector3(0.0, 0.0, 1.0), Vector3(1.5, 0.0, 1.0)]
	assert_almost_eq(BossFairness.nearest_free(two), 1.0, TOLERANCE, "往另一個圓的反方向")
	var away: Array[Vector3] = [Vector3(3.0, 0.0, 1.0)]
	assert_almost_eq(BossFairness.nearest_free(away), 0.0, TOLERANCE, "原點不在圓裡")
	# 四個圓把原點附近蓋滿：要走到交點。
	var cross: Array[Vector3] = [
		Vector3(0.0, 0.0, 1.0),
		Vector3(1.0, 0.0, 1.0),
		Vector3(-1.0, 0.0, 1.0),
		Vector3(0.0, 1.0, 1.0),
		Vector3(0.0, -1.0, 1.0),
	]
	assert_almost_eq(BossFairness.nearest_free(cross), sqrt(2.0), TOLERANCE, "交點")


func test_scatter() -> void:
	assert_almost_eq(BossFairness.scatter_escape(2.0, 1, 0.0, PAD), 2.45, TOLERANCE, "一個圓")
	# 參考值（換血前的頭目招式）：8 顆落石、5 顆落石、6 個毒池（含身體半徑）。
	assert_almost_eq(BossFairness.scatter_escape(1.6, 8, 4.0, PAD), 2.055, MARCH_TOLERANCE, "8 顆")
	assert_almost_eq(BossFairness.scatter_escape(1.8, 5, 3.0, PAD), 2.875, MARCH_TOLERANCE, "5 顆")
	assert_almost_eq(BossFairness.scatter_escape(2.2, 6, 3.5, PAD), 4.505, MARCH_TOLERANCE, "6 個池")


func test_volley() -> void:
	# 3 發、25°、投射物 0.4：鑽不進空隙，要走出扇形。
	assert_almost_eq(BossFairness.volley_escape(4.0, 3, 25.0, 0.4, PAD), 1.757, 0.002, "走出扇形")
	# 兩發、中間的空隙夠寬：原地就安全。
	assert_almost_eq(BossFairness.volley_escape(10.0, 2, 40.0, 0.3, PAD), 0.0, TOLERANCE, "站在空隙")


func test_classify() -> void:
	var config: Dictionary = _config()
	assert_eq(BossFairness.classify(2.5, 0.5, config), BossFairness.CLASS_WALK, "2.5 公尺 0.5 秒走得掉")
	assert_eq(BossFairness.classify(3.0, 0.5, config), BossFairness.CLASS_DASH, "要衝刺")
	assert_eq(BossFairness.classify(5.0, 0.35, config), BossFairness.CLASS_DASH, "衝刺 4 + 走 1，剛好")
	assert_eq(BossFairness.classify(6.0, 0.5, config), BossFairness.CLASS_UNFAIR, "衝刺也不夠")


func test_available_time() -> void:
	var config: Dictionary = _config()
	var slam: Dictionary = {"id": "slam", "radius": 2.0, "windup": 1.0, "target": "player"}
	var row: Dictionary = BossFairness.evaluate(slam, 0.8, 1.0, config)
	assert_almost_eq(float(row["available"]), 0.55, TOLERANCE, "預備 × tempo − 反應")
	var tracked: Dictionary = {"id": "pounce", "radius": 2.0, "windup": 1.0, "track": 0.1}
	tracked["leap_time"] = 0.2
	assert_almost_eq(
		float(BossFairness.evaluate(tracked, 1.0, 1.0, config)["available"]),
		0.55,
		TOLERANCE,
		"撲擊的追蹤至少 leap_time"
	)
	var summon: Dictionary = {"id": "summon", "windup": 1.0}
	assert_true(BossFairness.evaluate(summon, 1.0, 1.0, config).is_empty(), "召喚不評估")


func test_combo_rules() -> void:
	var config: Dictionary = _config()
	var combo: Dictionary = {
		"id": "slam",
		"target": "player",
		"radius": 3.2,
		"windup": 0.9,
		"combo": {"repeat": 3.0, "interval": 0.5},
	}
	var row: Dictionary = BossFairness.evaluate(combo, 0.85, 1.4, config)
	assert_eq(int(row["class"]), BossFairness.CLASS_UNFAIR, "每段都要衝刺的連招不公平")
	combo["windup"] = 1.2
	row = BossFairness.evaluate(combo, 0.85, 1.4, config)
	assert_eq(int(row["class"]), BossFairness.CLASS_WALK, "每段走得掉就可以連")
	combo["combo"] = {"repeat": 3.0, "interval": 0.3}
	row = BossFairness.evaluate(combo, 0.85, 1.4, config)
	assert_false((row["problems"] as PackedStringArray).is_empty(), "連招間隔 0.255 秒太短")
	var spaced: Dictionary = {
		"id": "slam", "target": "player", "radius": 3.0, "windup": 1.0, "count": 3, "spacing": 0.6
	}
	row = BossFairness.evaluate(spaced, 0.85, 1.5, config)
	assert_eq(int(row["class"]), BossFairness.CLASS_UNFAIR, "補圓每個都要衝刺")


## 加開礦車：可用時間 = min_distance ÷ 車速 − 反應（預備不算），逃離 = 車身半徑 + 身體半徑；
## 落下 = 預備 × tempo + 開過來的時間。放霧沒有傷害，不評。
func test_carts_and_fog() -> void:
	var config: Dictionary = _config()
	var carts: Dictionary = {
		"id": "carts", "windup": 1.0, "min_distance": 10.0, "speed": 7.0, "radius": 0.9
	}
	var row: Dictionary = BossFairness.evaluate(carts, 0.5, 1.4, config)
	assert_almost_eq(float(row["available"]), 10.0 / 7.0 - 0.25, TOLERANCE, "開過來的時間 − 反應")
	assert_almost_eq(float(row["distance"]), 1.35, TOLERANCE, "車身 0.9 + 身體 0.45")
	assert_eq(int(row["class"]), BossFairness.CLASS_WALK, "側移離開軌道走得掉")
	var close: Dictionary = carts.duplicate()
	close["min_distance"] = 4.0
	close["speed"] = 8.0
	close["radius"] = 2.5
	row = BossFairness.evaluate(close, 1.0, 1.4, config)
	assert_eq(int(row["class"]), BossFairness.CLASS_DASH, "2.95 公尺、0.25 秒：要衝刺")
	close["min_distance"] = 2.0
	close["speed"] = 10.0
	row = BossFairness.evaluate(close, 1.0, 1.4, config)
	assert_eq(int(row["class"]), BossFairness.CLASS_UNFAIR, "太近太快")
	var timeline: Array = BossFairness.cast_timeline(carts, 0.5)
	assert_almost_eq(
		(timeline[0] as PackedFloat32Array)[0], 0.5 + 10.0 / 7.0, TOLERANCE, "落下 = 預備 + 開過來"
	)
	assert_almost_eq(float(timeline[1]), 0.5, TOLERANCE, "出完照預備")
	var fog: Dictionary = {"id": "fog", "windup": 1.0, "radius": 6.0}
	assert_true(BossFairness.evaluate(fog, 1.0, 1.4, config).is_empty(), "放霧不評")


## 一招的落下時間與出完的時間（連續技的步間用）。
func test_cast_timeline() -> void:
	var cases: Array = [
		[{"id": "slam", "windup": 1.0}, 0.5, [0.5], 0.5],
		[{"id": "slam", "windup": 1.0, "count": 3, "spacing": 0.6}, 1.0, [1.0, 1.6, 2.2], 2.2],
		[
			{"id": "line_charge", "windup": 0.8, "combo": {"repeat": 2.0, "interval": 0.4}},
			0.5,
			[0.4, 1.0],
			1.0
		],
		[{"id": "barrage", "windup": 1.0, "waves": 3, "wave_interval": 0.5}, 1.0, [1.0], 2.0],
	]
	for case: Array in cases:
		var timeline: Array = BossFairness.cast_timeline(case[0], case[1])
		var landings: PackedFloat32Array = timeline[0]
		assert_eq(landings.size(), (case[2] as Array).size(), "%s 落下次數" % [case[0]])
		for k: int in landings.size():
			assert_almost_eq(landings[k], float(case[2][k]), TOLERANCE, "%s 第 %d 次" % [case[0], k])
		assert_almost_eq(float(timeline[1]), float(case[3]), TOLERANCE, "%s 出完" % [case[0]])
	assert_almost_eq(
		BossFairness.settle_time({"id": "line_charge", "dash_time": 0.5}), 0.5, TOLERANCE, "衝撞衝完"
	)
	assert_almost_eq(BossFairness.settle_time({"id": "slam"}), 0.0, TOLERANCE, "重擊不移動")
	assert_almost_eq(
		BossFairness.sequence_delay({"delay": 0.8}, 0.85), 0.68, TOLERANCE, "delay × 節奏"
	)


## 連續技的步間：空檔不少於 min_gap（衝撞的衝刺時間算在空檔裡）；整串裡相鄰兩次要衝刺的落下
## （不一定是相鄰的步）間隔不少於衝刺冷卻 + 餘裕（4.5 秒）。
func test_sequence_rules() -> void:
	var config: Dictionary = _config()
	var big: Dictionary = {"id": "slam", "target": "self", "radius": 4.5, "windup": 1.0}
	var small: Dictionary = {"id": "slam", "target": "player", "radius": 1.5, "windup": 1.0}
	var charge: Dictionary = {"id": "line_charge", "width": 2.0, "windup": 0.8, "dash_time": 0.5}
	var skills: Array = [big, small, charge]
	var classes: PackedInt32Array = []
	for skill: Dictionary in skills:
		classes.append(int(BossFairness.evaluate(skill, 1.0, 1.0, config)["class"]))
	assert_eq(
		classes,
		PackedInt32Array(
			[BossFairness.CLASS_DASH, BossFairness.CLASS_WALK, BossFairness.CLASS_WALK]
		),
		"大圓要衝刺、小圓與衝撞走得掉"
	)
	# [[步的招式索引, delay]…], 問題數
	var cases: Array = [
		[[[0, 0.0], [1, 0.2]], 1],  # 空檔 0.2 秒
		[[[0, 0.0], [0, 1.0]], 1],  # 兩次衝刺隔 2 秒
		[[[0, 0.0], [1, 0.5], [0, 0.5]], 1],  # 中間夾一步，兩次衝刺隔 3 秒
		[[[0, 0.0], [1, 0.5], [1, 0.5], [1, 0.5], [0, 0.5]], 0],  # 隔 6 秒
		[[[2, 0.0], [1, 0.0]], 0],  # 衝撞衝完 0.5 秒就是空檔
	]
	for case: Array in cases:
		var steps: Array = []
		for pair: Array in case[0]:
			steps.append({"index": pair[0], "delay": pair[1]})
		var problems: PackedStringArray = BossFairness.sequence_problems(
			{"steps": steps}, skills, classes, 1.0, config
		)
		assert_eq(problems.size(), int(case[1]), "%s：%s" % [case[0], problems])
	var slow: PackedStringArray = BossFairness.sequence_problems(
		{"steps": [{"index": 0}, {"index": 1, "delay": 0.3}]}, skills, classes, 0.5, config
	)
	assert_eq(slow.size(), 1, "delay 0.3 × 節奏 0.5 = 0.15 秒太短")


func test_barrage() -> void:
	var config: Dictionary = _config()
	var barrage: Dictionary = {
		"id": "barrage", "windup": 0.8, "count": 12, "projectile_radius": 0.35, "waves": 1
	}
	var row: Dictionary = BossFairness.evaluate(barrage, 1.0, 1.1, config)
	# 從 1.55 公尺走 0.55 秒到 4.3 公尺：半個空隙 4.3 × sin 15° ≈ 1.11 ≥ 0.8。
	assert_eq(int(row["class"]), BossFairness.CLASS_WALK, "12 發放得下")
	barrage["count"] = 40
	row = BossFairness.evaluate(barrage, 1.0, 1.1, config)
	assert_eq(int(row["class"]), BossFairness.CLASS_UNFAIR, "40 發太密")
	barrage["count"] = 12
	barrage["waves"] = 3
	barrage["wave_interval"] = 0.1
	barrage["rotate_deg"] = 15.0
	row = BossFairness.evaluate(barrage, 1.0, 1.1, config)
	assert_eq(int(row["class"]), BossFairness.CLASS_UNFAIR, "換空隙來不及")


## 規劃書第 2 節的表（6J.2、6J.3 換成新頭目）：這些自身重擊走不掉、要衝刺（不是不公平）。
func test_live_slams_need_dash() -> void:
	var config: Dictionary = _live_config()
	for monster_id: String in [
		"boss_dvalinn_shade",
		"mini_mad_sapper",
		"mini_magma_drill",
		"mini_ember_priest",
	]:
		var found: bool = false
		for row: Dictionary in BossFairness.monster_rows(GameData.get_monster(monster_id), config):
			var skill: Dictionary = _skill_of(monster_id, int(row["phase"]), int(row["index"]))
			if row["skill"] != "slam" or str(skill.get("target", "")) != "self":
				continue
			if float(skill.get("inner_radius", 0.0)) > 0.0:
				continue
			found = true
			assert_eq(
				int(row["class"]),
				BossFairness.CLASS_DASH,
				"%s 第 %d 段的自身重擊要衝刺" % [monster_id, row["phase"]]
			)
		assert_true(found, "%s 有自身重擊" % monster_id)


func _skill_of(monster_id: String, phase: int, index: int) -> Dictionary:
	var monster: Dictionary = GameData.get_monster(monster_id)
	var skills: Array = (
		monster["skills"] if phase == 0 else (monster["phases"][phase - 1] as Dictionary)["skills"]
	)
	return skills[index]
