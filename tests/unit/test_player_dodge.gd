extends GutTest
## 閃避（SX-37，03-formulas.md 第 25 節）：PlayerMotor 的衝刺與瞬移、DodgeRules 的方向與落點、
## Battle.move_player 的閃避（定身、選卡、沒有閃避的職業）、不影響詠唱、無敵時間的長短。
## 數值用手寫的設定（4 公尺、0.15 秒、冷卻 4 秒、無敵 0.25 秒），不依賴資料檔的現行值。
## 無敵時間裡各種傷害來源的處理在 test_dodge_invulnerable。

const SPEED: float = 5.0
const RADIUS: float = 0.45
const EPSILON: float = 0.001
const DT: float = 1.0 / 60.0
const PLAYER: Dictionary = {"move_speed": SPEED, "radius": RADIUS, "turn_rate": 14.0}
const NAVIGATION: Dictionary = {"grid_margin": 0.05, "stuck_time": 0.5, "stuck_progress_ratio": 0.1}
const DASH: Dictionary = {
	"kind": "dash", "distance": 4.0, "duration": 0.15, "cooldown": 4.0, "invulnerable": 0.25
}
const BLINK: Dictionary = {
	"kind": "blink", "distance": 4.0, "duration": 0.0, "cooldown": 4.0, "invulnerable": 0.25
}
const FRAME_RATES: Array[float] = [1.0 / 30.0, 1.0 / 60.0, 1.0 / 144.0]
## 牆的左面在 x = 5（z −6～6），玩家貼著牆時圓心在 x = 5 − 半徑。
const WALL_FACE: float = 5.0
const LEFT: Vector2 = Vector2(-1.0, 0.0)
const RIGHT: Vector2 = Vector2(1.0, 0.0)
const SEED: int = 91
const GRUNT: String = "mob_test_grunt"
const VIEW: Rect2 = Rect2(-24.0, -14.0, 48.0, 28.0)


## 40×40 的地圖，出生在原點；x = 5～6 有一道牆（z −6～6）。
func _motor(config: Dictionary, extra_box: Rect2 = Rect2()) -> PlayerMotor:
	var map: ArenaMap = ArenaMap.new()
	map.bounds = Rect2(-20.0, -20.0, 40.0, 40.0)
	map.add_box(Rect2(WALL_FACE, -6.0, 1.0, 12.0))
	if extra_box.has_area():
		map.add_box(extra_box)
	var motor: PlayerMotor = PlayerMotor.new(map, PLAYER, NAVIGATION)
	motor.configure_dodge(config)
	return motor


func _battle(class_id: String) -> Battle:
	var map: ArenaMap = ArenaMap.from_layout(GameData.get_map("map_test_arena").get("layout", {}))
	var battle: Battle = Battle.new(
		map,
		GameData.get_class_data(class_id),
		GameData.map_monsters("map_test_arena"),
		GameData.balance,
		Rng.new(SEED),
		GameData.skills
	)
	battle.spawner.enabled = false
	battle.player_damage_enabled = false
	return battle


## 按一下閃避（delta 0：只看發動與否，不移動）。
func _press(battle: Battle, direction: Vector2) -> int:
	return battle.move_player(direction, 0.0, true)


## 一直走到衝刺結束，回傳用了幾步。
func _finish_dash(motor: PlayerMotor, delta: float, input: Vector2 = Vector2.ZERO) -> int:
	var steps: int = 0
	while motor.is_dashing() and steps < 1000:
		motor.step(input, delta)
		steps += 1
	return steps


func test_dash_moves_the_distance_in_the_duration_at_any_frame_rate() -> void:
	for delta: float in FRAME_RATES:
		var motor: PlayerMotor = _motor(DASH)
		assert_eq(motor.try_dodge(LEFT), PlayerMotor.DodgeResult.OK, "可以衝刺")
		assert_true(motor.is_dashing(), "衝刺中")
		assert_eq(motor.position, Vector2.ZERO, "衝刺不是瞬間移動")
		var steps: int = _finish_dash(motor, delta)
		var label: String = "每步 %.4f 秒" % delta
		assert_almost_eq(motor.position, Vector2(-4.0, 0.0), Vector2(EPSILON, EPSILON), label)
		assert_eq(steps, ceili(0.15 / delta - EPSILON), "%s：0.15 秒內走完" % label)
		assert_almost_eq(motor.facing, LEFT, Vector2(EPSILON, EPSILON), "%s：面向衝刺方向" % label)


func test_dash_ignores_input_speed_and_slow() -> void:
	var motor: PlayerMotor = _motor(DASH)
	motor.move_speed = SPEED * 10.0
	motor.speed_scale = 0.5
	motor.try_dodge(LEFT)
	_finish_dash(motor, DT, Vector2(0.0, 1.0))
	assert_almost_eq(motor.position, Vector2(-4.0, 0.0), Vector2(EPSILON, EPSILON), "距離固定、途中不吃輸入")


func test_cooldown_is_fixed_and_counts_only_in_steps() -> void:
	var motor: PlayerMotor = _motor(DASH)
	motor.try_dodge(LEFT)
	_finish_dash(motor, DT)
	assert_eq(motor.try_dodge(LEFT), PlayerMotor.DodgeResult.COOLDOWN, "冷卻中")
	assert_eq(motor.dodge_count, 1, "冷卻中不算發動")
	# 已經走了 0.15 秒（9 步）；再走到 3.95 秒仍在冷卻。
	for k: int in 228:
		motor.step(Vector2.ZERO, DT)
	assert_eq(motor.try_dodge(LEFT), PlayerMotor.DodgeResult.COOLDOWN, "3.95 秒仍在冷卻")
	for k: int in 3:
		motor.step(Vector2.ZERO, DT)
	assert_almost_eq(motor.dodge_cooldown_left, 0.0, EPSILON, "4 秒後冷卻結束")
	motor.step(Vector2.ZERO, DT)
	assert_eq(motor.try_dodge(RIGHT), PlayerMotor.DodgeResult.OK, "冷卻結束可以再用")
	assert_eq(motor.dodge_cooldown_left, 4.0, "冷卻從頭計算")
	motor.step(Vector2.ZERO, 0.0)
	assert_eq(motor.dodge_cooldown_left, 4.0, "delta 0（暫停、選卡）不倒數")


func test_dash_slides_along_a_wall() -> void:
	var motor: PlayerMotor = _motor(DASH)
	motor.position = Vector2(3.0, 0.0)
	motor.try_dodge(Vector2(1.0, -1.0))
	_finish_dash(motor, DT)
	var side: float = 4.0 / sqrt(2.0)
	assert_almost_eq(motor.position.x, WALL_FACE - RADIUS, EPSILON, "貼著牆停下")
	assert_almost_eq(motor.position.y, -side, 0.01, "沿牆滑動")
	assert_false(motor.map.overlaps_circle(motor.position, RADIUS), "不在牆裡")


func test_dash_does_not_tunnel_through_a_thin_wall() -> void:
	var motor: PlayerMotor = _motor(DASH, Rect2(2.0, -5.0, 0.2, 10.0))
	motor.try_dodge(RIGHT)
	_finish_dash(motor, 0.1)
	assert_almost_eq(motor.position.x, 2.0 - RADIUS, EPSILON, "一步 2.7 公尺也不會穿過 0.2 公尺的牆")


func test_blink_is_instant() -> void:
	var motor: PlayerMotor = _motor(BLINK)
	assert_eq(motor.try_dodge(LEFT), PlayerMotor.DodgeResult.OK, "可以瞬移")
	assert_almost_eq(motor.position, Vector2(-4.0, 0.0), Vector2(EPSILON, EPSILON), "瞬間到落點")
	assert_false(motor.is_dashing(), "瞬移沒有衝刺狀態")
	assert_eq(motor.dodge_cooldown_left, 4.0, "進入冷卻")


func test_blink_stops_before_an_obstacle() -> void:
	var motor: PlayerMotor = _motor(BLINK)
	motor.position = Vector2(3.0, 0.0)
	assert_eq(motor.try_dodge(RIGHT), PlayerMotor.DodgeResult.OK, "被擋時仍會發動")
	assert_lt(motor.position.x, WALL_FACE, "沒有越過牆（4 公尺外是牆的另一邊）")
	assert_almost_eq(motor.position.x, WALL_FACE - RADIUS, DodgeRules.LANDING_PRECISION, "停在擋住之前")
	assert_false(motor.map.overlaps_circle(motor.position, RADIUS), "落點不在牆裡")


func test_blink_against_a_wall_fires_in_place() -> void:
	var motor: PlayerMotor = _motor(BLINK)
	var against: Vector2 = Vector2(WALL_FACE - RADIUS, 0.0)
	motor.position = against
	motor.facing = LEFT
	assert_eq(motor.try_dodge(RIGHT), PlayerMotor.DodgeResult.OK, "臉貼著牆照樣發動")
	assert_eq(motor.position, against, "留在原地")
	assert_eq(motor.dodge_origin, against, "特效的起點在原地")
	assert_eq(motor.facing, RIGHT, "面向瞬移的方向")
	assert_eq(motor.dodge_cooldown_left, 4.0, "進入冷卻")
	assert_eq(motor.dodge_count, 1, "算發動")
	assert_true(motor.is_invulnerable(), "照樣有無敵時間")
	assert_eq(motor.try_dodge(RIGHT), PlayerMotor.DodgeResult.COOLDOWN, "再按是冷卻中")


func test_battle_wall_blink_is_not_a_denial() -> void:
	var battle: Battle = _battle("mage")
	var motor: PlayerMotor = battle.motor
	motor.configure_dodge(BLINK)
	motor.map.add_box(Rect2(motor.position.x + RADIUS, motor.position.y - 3.0, 1.0, 6.0))
	var start: Vector2 = motor.position
	assert_eq(_press(battle, RIGHT), PlayerMotor.DodgeResult.OK, "臉貼著牆照樣發動")
	assert_eq(motor.position, start, "留在原地")
	assert_eq(battle.dodge_denials, 0, "不算拒絕（冷卻格不閃紅）")


## 無敵從按下那一刻起算 0.25 秒：任何幀率下 0.249 秒仍無敵、0.25 秒時結束。
func test_invulnerable_window_at_any_frame_rate() -> void:
	for delta: float in FRAME_RATES:
		for config: Dictionary in [DASH, BLINK]:
			var label: String = "%s 每步 %.4f 秒" % [config["kind"], delta]
			var motor: PlayerMotor = _motor(config)
			assert_false(motor.is_invulnerable(), "%s：按下前不是無敵" % label)
			motor.try_dodge(LEFT)
			assert_true(motor.is_invulnerable(), "%s：按下就無敵" % label)
			var elapsed: float = 0.0
			while elapsed + delta <= 0.249:
				motor.step(Vector2.ZERO, delta)
				elapsed += delta
			motor.step(Vector2.ZERO, 0.249 - elapsed)
			assert_true(motor.is_invulnerable(), "%s：0.249 秒仍無敵" % label)
			motor.step(Vector2.ZERO, 0.001)
			assert_false(motor.is_invulnerable(), "%s：0.25 秒時結束" % label)


func test_invulnerable_does_not_count_while_paused() -> void:
	var motor: PlayerMotor = _motor(DASH)
	motor.try_dodge(LEFT)
	motor.step(Vector2.ZERO, 0.0)
	assert_eq(motor.invulnerable_left, 0.25, "delta 0（暫停、選卡）不倒數")


func test_no_invulnerability_when_zero() -> void:
	var config: Dictionary = DASH.duplicate()
	config["invulnerable"] = 0.0
	var motor: PlayerMotor = _motor(config)
	motor.try_dodge(LEFT)
	assert_false(motor.is_invulnerable(), "invulnerable 0 = 沒有無敵")


func test_blink_stays_inside_the_map() -> void:
	var motor: PlayerMotor = _motor(BLINK)
	motor.position = Vector2(-18.0, 0.0)
	motor.try_dodge(LEFT)
	assert_almost_eq(motor.position.x, -20.0 + RADIUS, DodgeRules.LANDING_PRECISION, "停在地圖邊界前")


func test_direction_follows_input_then_path_then_facing() -> void:
	var up: Vector2 = Vector2(0.0, -1.0)
	var diagonal: Vector2 = Vector2(3.0, 4.0)
	assert_eq(DodgeRules.direction(diagonal, LEFT, up), Vector2(0.6, 0.8), "有輸入照輸入（正規化）")
	assert_eq(DodgeRules.direction(Vector2.ZERO, LEFT * 3.0, up), LEFT, "沒有輸入照點地移動的方向")
	assert_eq(DodgeRules.direction(Vector2.ZERO, Vector2.ZERO, up), up, "都沒有照面向")


func test_dodge_during_click_move_keeps_the_destination() -> void:
	var motor: PlayerMotor = _motor(DASH)
	assert_true(motor.set_destination(Vector2(-10.0, 0.0)), "規劃得到路徑")
	motor.step(Vector2.ZERO, DT)
	motor.try_dodge(Vector2.ZERO)
	_finish_dash(motor, DT)
	assert_lt(motor.position.x, -4.0, "往點地移動的方向衝刺")
	assert_true(motor.has_destination(), "衝刺後繼續點地移動")
	assert_almost_eq(
		motor.get_destination(), Vector2(-10.0, 0.0), Vector2(EPSILON, EPSILON), "目的地不變"
	)
	assert_lte(motor.get_path_points()[0].x, motor.position.x + EPSILON, "不走回已經越過的點")
	var keyboard: PlayerMotor = _motor(DASH)
	keyboard.set_destination(Vector2(-10.0, 0.0))
	keyboard.try_dodge(Vector2(0.0, 1.0))
	assert_false(keyboard.has_destination(), "用方向鍵閃避時取消點地移動（同方向鍵移動）")


func test_root_stops_a_dash() -> void:
	var motor: PlayerMotor = _motor(DASH)
	motor.try_dodge(LEFT)
	motor.step(Vector2.ZERO, DT)
	var stopped_at: Vector2 = motor.position
	motor.speed_scale = 0.0
	motor.step(Vector2.ZERO, DT)
	assert_false(motor.is_dashing(), "定身中止衝刺")
	assert_eq(motor.position, stopped_at, "沒有再移動")
	assert_true(motor.is_invulnerable(), "無敵不因定身縮短")
	assert_almost_eq(motor.invulnerable_left, 0.25 - DT * 2.0, EPSILON, "照常倒數")


func test_class_without_dodge() -> void:
	var motor: PlayerMotor = _motor({})
	assert_eq(motor.try_dodge(LEFT), PlayerMotor.DodgeResult.UNAVAILABLE, "沒有設定時不能用")
	var class_data: Dictionary = GameData.get_class_data("swordsman").duplicate(true)
	class_data.erase("dodge")
	var map: ArenaMap = ArenaMap.from_layout(GameData.get_map("map_test_arena").get("layout", {}))
	var battle: Battle = Battle.new(
		map, class_data, GameData.map_monsters("map_test_arena"), GameData.balance, Rng.new(SEED)
	)
	assert_eq(_press(battle, LEFT), PlayerMotor.DodgeResult.UNAVAILABLE, "職業資料沒有 dodge")
	assert_eq(battle.dodge_denials, 0, "不算拒絕")


func test_class_data_kinds() -> void:
	assert_eq(_battle("swordsman").motor.dodge_kind, DodgeRules.KIND_DASH, "劍士衝刺")
	assert_eq(_battle("mage").motor.dodge_kind, DodgeRules.KIND_BLINK, "魔法師瞬移")


func test_battle_refuses_while_rooted_or_drafting() -> void:
	var battle: Battle = _battle("swordsman")
	var start: Vector2 = battle.motor.position
	assert_eq(battle.move_player(LEFT, DT), PlayerMotor.DodgeResult.UNAVAILABLE, "沒按閃避")
	assert_eq(battle.motor.dodge_count, 0, "沒按就不發動")
	battle.motor.position = start
	battle.player_statuses.active[PlayerStatuses.ROOT] = {PlayerStatuses.KEY_REMAINING: 1.0}
	assert_eq(_press(battle, LEFT), PlayerMotor.DodgeResult.ROOTED, "定身中不能用")
	assert_eq(battle.dodge_denials, 1, "定身算拒絕（介面提示）")
	assert_false(battle.motor.is_dashing(), "沒有發動")
	assert_eq(battle.motor.dodge_cooldown_left, 0.0, "不進冷卻")
	battle.player_statuses.active.clear()
	battle.pending_levels = 1
	assert_eq(_press(battle, LEFT), PlayerMotor.DodgeResult.UNAVAILABLE, "選卡中不發動")
	assert_eq(battle.dodge_denials, 1, "選卡中不算拒絕")
	battle.pending_levels = 0
	assert_eq(_press(battle, LEFT), PlayerMotor.DodgeResult.OK, "可以發動")
	assert_eq(battle.motor.position, start, "delta 0 時只發動、還沒移動")
	assert_eq(_press(battle, LEFT), PlayerMotor.DodgeResult.COOLDOWN, "冷卻中")
	assert_eq(battle.dodge_denials, 2, "冷卻中算拒絕")
	battle.move_player(Vector2.ZERO, DT)
	assert_lt(battle.motor.position.x, start.x, "下一步開始衝刺")


func test_blink_does_not_interrupt_casting() -> void:
	var battle: Battle = _battle("mage")
	battle.learn_skill(GameData.get_skill("mg_fire_bolt"))
	battle.enemies.spawn(
		battle.enemies.type_index_of(GRUNT), battle.motor.position + Vector2(4.0, 0.0)
	)
	var skill: SkillInstance = battle.skills.skills[0]
	for k: int in 120:
		battle.move_player(Vector2.ZERO, DT)
		battle.step(DT, ViewFrame.from_rect(VIEW))
		if skill.casting:
			break
	assert_true(skill.casting, "開始詠唱")
	var progress: float = battle.skills.cast_progress(0)
	assert_eq(battle.move_player(Vector2.ZERO, DT, true), PlayerMotor.DodgeResult.OK, "詠唱中可以瞬移")
	battle.step(DT, ViewFrame.from_rect(VIEW))
	assert_true(skill.casting, "詠唱沒有被打斷")
	assert_gt(battle.skills.cast_progress(0), progress, "詠唱繼續進行")
	for k: int in 120:
		battle.move_player(Vector2.ZERO, DT)
		battle.step(DT, ViewFrame.from_rect(VIEW))
		if skill.cast_count > 0:
			break
	assert_eq(skill.cast_count, 1, "照常放出")
