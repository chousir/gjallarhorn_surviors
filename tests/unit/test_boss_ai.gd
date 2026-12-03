extends "res://tests/fixtures/baseline_test.gd"
## 頭目的選招（距離、自己的冷卻、權重、召喚物滿了不放）、階段、連招、追蹤的鎖定時間、
## 貼身一律命中（範圍招與投射物招），以及玩家的異常狀態（計時、刷新、持續傷害、移速、HUD）。
## 頭目的招式寫在測試裡，經過 MonsterAbilities 展開（快照的技能庫）；身體借用野豬王，移速設成 0。

const MAP_ID: String = "map_ashen_marches"
const BODY: String = "mini_boar_king"
const DELTA: float = 1.0 / 60.0
const VIEW: Rect2 = Rect2(-24.0, -14.0, 48.0, 28.0)
const EPSILON: float = 0.001
const CLOSE_REACH: float = 1.2
const FROST: Dictionary = {
	"color": "7fd0ff", "effect": {"id": "slow", "strength": 0.4, "duration": 2.0}
}

var _battle: Battle


func before_each() -> void:
	super()
	_battle = _open_battle()


func _open_battle() -> Battle:
	var map: ArenaMap = (
		ArenaMap
		. from_layout(
			{
				"bounds": {"min": [-60.0, -60.0], "max": [60.0, 60.0]},
				"cell_size": 1.0,
				"spawn": [0.0, 0.0],
				"obstacles": [],
			}
		)
	)
	var battle: Battle = Battle.new(
		map,
		GameData.get_class_data("swordsman"),
		GameData.map_monsters(MAP_ID),
		GameData.balance,
		Rng.new(11),
		GameData.skills
	)
	battle.combat_enabled = false
	battle.director = SpawnDirector.new(battle, GameData.get_map(MAP_ID), GameData.balance)
	battle.director.events.next_siege_at = INF
	battle.director.next_elite_at = INF
	battle.director._boss_spawned.fill(true)
	battle.director._backlog = -1.0e9
	battle.test_invincible = true
	return battle


## 放一隻頭目：招式（MonsterAbilities 的寫法）與其他欄位（phases 等）。
func _boss(
	skills: Array, at: Vector2 = Vector2(6.0, 0.0), extra: Dictionary = {}
) -> BossController:
	var data: Dictionary = {
		"id": "mini_test_ai", "rank": "miniboss", "attack_cooldown": 1.0, "skills": skills
	}
	data.merge(extra, true)
	var abilities: MonsterAbilities = MonsterAbilities.new(GameData.monster_abilities)
	var resolved: Dictionary = abilities.resolve(data, {"mob_draugr": true})
	assert_eq(abilities.problems, PackedStringArray(), "資料沒有問題")
	var enemies: EnemyManager = _battle.enemies
	var type: int = enemies.type_index_of(BODY)
	enemies.type_speed[type] = 0.0
	var index: int = enemies.spawn(type, at)
	var boss: BossController = BossController.new(enemies, index, resolved, false)
	_battle.director.bosses.append(boss)
	return boss


func _run(seconds: float) -> void:
	for k: int in roundi(seconds / DELTA):
		_battle.step(DELTA, ViewFrame.from_rect(VIEW))


## 跑到這個頭目出完第 count 招（或 seconds 秒），回傳每一招的索引（依出招順序）。
func _picks(boss: BossController, count: int, seconds: float) -> PackedInt32Array:
	var picks: PackedInt32Array = []
	var last_state: int = boss.state
	for k: int in roundi(seconds / DELTA):
		if boss.attacks_done >= count:
			break
		_battle.step(DELTA, ViewFrame.from_rect(VIEW))
		if boss.state == BossController.STATE_WINDUP and last_state != BossController.STATE_WINDUP:
			picks.append(boss.attack_index)
		last_state = boss.state
	return picks


func _slam_self(radius: float, extra: Dictionary = {}) -> Dictionary:
	var entry: Dictionary = {"id": "slam", "target": "self", "radius": radius, "damage": 10.0}
	entry.merge(extra, true)
	return entry


func test_defaults_keep_the_old_order_and_timing() -> void:
	var boss: BossController = _boss([_slam_self(2.0), {"id": "cone"}, _slam_self(3.0)])
	assert_false(boss.current_attack().has(MonsterAbilities.RANGE), "頭目沒寫 range：不套技能庫給一般怪的預設")
	assert_false(boss.current_attack().has("cooldown"), "沒寫 cooldown：沒有自己的冷卻")
	_run(0.6 - DELTA * 2.0)
	assert_eq(boss.state, BossController.STATE_CHASE, "第一招在 attack_cooldown × 0.6 之後")
	_run(DELTA * 3.0)
	assert_eq(boss.state, BossController.STATE_WINDUP, "時間到就出招")
	_battle = _open_battle()
	boss = _boss([_slam_self(2.0), {"id": "cone"}, _slam_self(3.0)])
	assert_eq(_picks(boss, 6, 40.0), PackedInt32Array([0, 1, 2, 0, 1, 2]), "權重相同、都能放：依序輪流")


func test_range_filters_skills_and_chases_when_none_fit() -> void:
	var near: Dictionary = _slam_self(2.0, {"range": [0.0, 3.0]})
	var far: Dictionary = {"id": "cone", "range": [5.0, 10.0]}
	var boss: BossController = _boss([near, far], Vector2(8.0, 0.0))
	assert_almost_eq(float(boss.current_attack()[MonsterAbilities.MIN_RANGE]), 0.0, EPSILON, "最小")
	assert_eq(_picks(boss, 3, 20.0), PackedInt32Array([1, 1, 1]), "距離 8：只放遠的那招")
	_battle = _open_battle()
	boss = _boss([near, far], Vector2(2.0, 0.0))
	assert_eq(_picks(boss, 3, 20.0), PackedInt32Array([0, 0, 0]), "距離 2：只放近的那招")
	_battle = _open_battle()
	boss = _boss([near, far], Vector2(20.0, 0.0))
	_run(5.0)
	assert_eq(boss.attacks_done, 0, "距離 20：一招都不符合，不空放")
	assert_eq(boss.state, BossController.STATE_CHASE, "繼續追擊")
	assert_eq(_battle.hazards.total_resolved, 0, "沒有預警範圍")


func test_own_cooldown_and_weights() -> void:
	var boss: BossController = _boss([_slam_self(2.0, {"cooldown": 100.0}), {"id": "cone"}])
	assert_eq(_picks(boss, 4, 30.0), PackedInt32Array([0, 1, 1, 1]), "放過的招在自己的冷卻內不再放")
	_battle = _open_battle()
	boss = _boss([_slam_self(2.0, {"weight": 2.0}), {"id": "cone"}])
	var picks: PackedInt32Array = _picks(boss, 6, 40.0)
	assert_eq(picks.count(0), 4, "權重 2：6 招裡 4 次（%s）" % picks)
	assert_eq(picks.count(1), 2, "權重 1：2 次")


func test_summon_waits_while_summons_are_full() -> void:
	var summon: Dictionary = {"id": "summon", "monster": "mob_draugr", "count": 2.0, "radius": 2.0}
	var boss: BossController = _boss([summon, _slam_self(2.0)])
	var picks: PackedInt32Array = _picks(boss, 5, 30.0)
	assert_eq(boss.alive_summons(_battle.enemies), 2, "召喚了 2 隻")
	assert_eq(picks.count(0), 1, "召喚物活著時不再召喚（%s）" % picks)


func test_phase_switches_skills_and_tempo() -> void:
	var phase: Dictionary = {"hp_below": 0.5, "skills": [{"id": "cone"}], "tempo": 0.5}
	var boss: BossController = _boss([_slam_self(2.0)], Vector2(4.0, 0.0), {"phases": [phase]})
	_picks(boss, 1, 10.0)
	assert_eq(boss.phase, 0, "HP 滿：還在第一段")
	var index: int = boss.index_in(_battle.enemies)
	_battle.enemies.hp[index] = boss.max_hp * 0.4
	_run(2.0)
	assert_eq(boss.phase, 1, "HP 40%：換到第二段")
	assert_almost_eq(boss.tempo, 0.5, EPSILON, "節奏 × 0.5")
	var history: Array[Dictionary] = _battle.director.history
	assert_eq(str(history[history.size() - 1]["kind"]), BossController.ANNOUNCE_PHASE, "發公告")
	var library: MonsterAbilities = MonsterAbilities.new(GameData.monster_abilities)
	var cone_windup: float = float(library.find("cone")["params"]["windup"])
	_picks(boss, boss.attacks_done + 1, 10.0)
	assert_eq(str(boss.current_attack()["id"]), "cone", "放第二段的招")
	var found: bool = false
	for hazard: HazardField.Hazard in _battle.hazards.hazards:
		if hazard.shape == HazardField.SHAPE_CONE:
			found = true
			assert_almost_eq(hazard.windup, cone_windup * 0.5, EPSILON, "預備時間 × 節奏")
	assert_true(found, "扇形的預警")


func test_combo_reaims_every_time() -> void:
	var charge: Dictionary = {
		"id": "line_charge",
		"length": 3.0,
		"dash_time": 0.2,
		"combo": {"repeat": 3.0, "interval": 0.35}
	}
	var boss: BossController = _boss([charge], Vector2(6.0, 0.0))
	var directions: Array[Vector2] = []
	var seen: Array[HazardField.Hazard] = []
	var spots: Array[Vector2] = [Vector2(0.0, 6.0), Vector2(-6.0, 0.0)]
	for k: int in roundi(20.0 / DELTA):
		_battle.step(DELTA, ViewFrame.from_rect(VIEW))
		for hazard: HazardField.Hazard in _battle.hazards.hazards:
			if seen.has(hazard):
				continue
			seen.append(hazard)
			directions.append(hazard.direction)
			# 每一段開始後把玩家搬到頭目的另一邊，下一段要重新瞄準。
			var boss_at: Vector2 = _battle.enemies.positions[boss.index_in(_battle.enemies)]
			if not spots.is_empty():
				_battle.motor.position = boss_at + spots.pop_front()
		if boss.attacks_done >= 1:
			break
	assert_eq(boss.casts_done, 3, "連放 3 段")
	assert_eq(boss.attacks_done, 1, "整組算一招")
	assert_eq(directions.size(), 3, "3 個預警")
	assert_true(directions[0].dot(directions[1]) < 0.5, "第 2 段重新瞄準（%s）" % [directions])
	assert_true(directions[1].dot(directions[2]) < 0.5, "第 3 段重新瞄準")


## 連招的每一段都有完整的預警（不因為是後段就縮短）；下一段在上一段出招後 interval 秒才開始預備。
func test_combo_segments_keep_full_windup() -> void:
	var windup: float = 0.9
	var interval: float = 0.6
	var charge: Dictionary = {
		"id": "line_charge",
		"windup": windup,
		"length": 6.0,
		"dash_time": 0.5,
		"combo": {"repeat": 2.0, "interval": interval}
	}
	var boss: BossController = _boss([charge], Vector2(6.0, 0.0))
	var seen: Array[HazardField.Hazard] = []
	var started: PackedFloat32Array = []
	var elapsed: float = 0.0
	for k: int in roundi(20.0 / DELTA):
		_battle.step(DELTA, ViewFrame.from_rect(VIEW))
		elapsed += DELTA
		for hazard: HazardField.Hazard in _battle.hazards.hazards:
			if not seen.has(hazard):
				seen.append(hazard)
				started.append(elapsed)
		if boss.attacks_done >= 1:
			break
	assert_eq(boss.casts_done, 2, "連放 2 段")
	assert_eq(seen.size(), 2, "2 個預警")
	for hazard: HazardField.Hazard in seen:
		assert_almost_eq(hazard.windup, windup, EPSILON, "每一段的預警都是完整的 %.1f 秒" % windup)
	if started.size() == 2:
		assert_almost_eq(started[1] - started[0], windup + interval, DELTA * 2.0, "兩段相隔：預警 + 間隔")


func test_track_locks_before_release() -> void:
	var boss: BossController = _boss(
		[{"id": "cone", "windup": 1.0, "track": 0.4}], Vector2(6.0, 0.0)
	)
	_run(0.6 + DELTA)
	var cone: HazardField.Hazard = _battle.hazards.hazards[0]
	var boss_at: Vector2 = _battle.enemies.positions[boss.index_in(_battle.enemies)]
	_battle.motor.position = boss_at + Vector2(0.0, 5.0)
	_run(0.3)
	assert_almost_eq(cone.direction.dot(Vector2(0.0, 1.0)), 1.0, EPSILON, "預備的前 0.6 秒跟著玩家轉")
	_run(0.35)
	_battle.motor.position = boss_at + Vector2(0.0, -5.0)
	_run(0.2)
	assert_almost_eq(cone.direction.dot(Vector2(0.0, 1.0)), 1.0, EPSILON, "最後 0.4 秒鎖定，不再轉")
	assert_eq(boss.attacks_done, 0, "還沒出完")
	var untracked: BossController = null
	_battle = _open_battle()
	untracked = _boss([{"id": "cone", "windup": 1.0}], Vector2(6.0, 0.0))
	_run(0.6 + DELTA * 2.0)
	var fixed: HazardField.Hazard = _battle.hazards.hazards[0]
	var before: Vector2 = fixed.direction
	_battle.motor.position = Vector2(6.0, 5.0)
	_run(0.3)
	assert_eq(fixed.direction, before, "沒有 track：開始時就鎖定")
	assert_eq(untracked.attacks_done, 0, "還在預備")


## 每一種有傷害的招：玩家貼在頭目身邊、又不在招式範圍裡時，結算時剛好挨一下。
func test_close_range_always_hits_exactly_once() -> void:
	var cases: Dictionary = {
		"cone": {"id": "cone", "radius": 4.0, "angle_deg": 40.0, "damage": 10.0},
		"line_charge": {"id": "line_charge", "length": 6.0, "width": 1.0, "damage": 10.0},
		"slam": {"id": "slam", "target": "player", "radius": 1.0, "damage": 10.0},
		"pounce": {"id": "pounce", "radius": 1.0, "damage": 10.0},
		"barrage": {"id": "barrage", "count": 4.0, "damage": 10.0, "projectile_speed": 6.0},
		"volley": {"id": "volley", "count": 1.0, "damage": 10.0, "projectile_speed": 6.0},
	}
	for kind: String in cases:
		_battle = _open_battle()
		_battle.boss_close_reach = CLOSE_REACH
		var boss: BossController = _boss([cases[kind]], Vector2(0.0, 0.0))
		_battle.motor.position = Vector2(4.0, 0.0)
		_run(0.6 + DELTA * 2.0)
		assert_eq(boss.state, BossController.STATE_WINDUP, "%s：開始預備" % kind)
		# 預備開始後站到頭目身邊 45° 的位置（扇形與衝撞朝 +X、圓在原本的位置、彈幕 4 發的空隙）。
		# 撲擊結算時頭目已經跳到 (4, 0)，所以站在落點旁邊、圓的外面。
		# 單發的射擊朝玩家：站在正前方，驗證「打得到時不重複」。
		var spot: Vector2 = Vector2.RIGHT.rotated(PI * 0.25) * 2.0
		if kind == "pounce":
			spot += Vector2(4.0, 0.0)
		elif kind == "volley":
			spot = Vector2(2.0, 0.0)
		var before: int = _battle.hazards.total_hits + _battle.hostile.total_hits
		for k: int in roundi(3.0 / DELTA):
			_battle.motor.position = spot
			_battle.step(DELTA, ViewFrame.from_rect(VIEW))
			if boss.attacks_done >= 1 and _battle.hostile.count == 0:
				break
		var hits: int = _battle.hazards.total_hits + _battle.hostile.total_hits - before
		assert_eq(hits, 1, "%s：貼身時剛好一下（%d）" % [kind, hits])


func test_player_statuses_timing_and_refresh() -> void:
	var statuses: PlayerStatuses = PlayerStatuses.new({"tick": 0.5, "root_max": 0.6})
	statuses.apply({"id": "slow", "strength": 0.4, "duration": 2.0}, 10.0, 3)
	assert_almost_eq(statuses.speed_multiplier(), 0.6, EPSILON, "緩速 40%")
	statuses.step(1.5)
	statuses.apply({"id": "slow", "strength": 0.2, "duration": 2.0}, 10.0, 3)
	assert_almost_eq(statuses.remaining("slow"), 2.0, EPSILON, "再次命中：重新計時")
	assert_almost_eq(statuses.speed_multiplier(), 0.8, EPSILON, "換成新的強度，不疊加")
	statuses.apply({"id": "root", "duration": 5.0}, 10.0, 3)
	assert_almost_eq(statuses.remaining("root"), 0.6, EPSILON, "定身最多 0.6 秒")
	assert_almost_eq(statuses.speed_multiplier(), 0.0, EPSILON, "定身不能移動")
	statuses.apply({"id": "dot", "kind": "burn", "ratio": 0.3, "duration": 3.0}, 100.0, 7)
	var total: float = 0.0
	var ticks: int = 0
	for k: int in 240:
		statuses.step(1.0 / 60.0)
		for amount: float in statuses.step_ticks:
			total += amount
			ticks += 1
		if k == 54:
			assert_eq(ticks, 1, "每 0.5 秒一下（0.9 秒時 1 下）")
	assert_eq(ticks, 6, "3 秒 6 下")
	assert_almost_eq(total, 30.0, 0.01, "總量 = 命中傷害 × 30%")
	assert_false(statuses.active.has("burn"), "扣完移除")
	assert_false(statuses.active.has("root"), "定身到期")
	assert_false(statuses.active.has("slow"), "緩速到期")
	var off: PlayerStatuses = PlayerStatuses.new({})
	off.apply({"id": "slow", "strength": 0.4, "duration": 2.0}, 10.0, 3)
	assert_true(off.active.is_empty(), "沒有平衡區段時不給狀態")


func test_status_hit_applies_and_shows_on_hud() -> void:
	_battle.status_table = {"chill": FROST}
	_battle.player_statuses = PlayerStatuses.new({"tick": 0.5, "root_max": 0.6})
	_battle.stats.block.add_modifier(Modifier.flat(StatIds.EVASION_BONUS, -10.0, "test"))
	var boss: BossController = _boss(
		[_slam_self(3.0, {"element": "water", "status": "chill", "windup": 0.5})], Vector2(1.5, 0.0)
	)
	_picks(boss, 1, 5.0)
	_run(DELTA)
	assert_true(_battle.player_statuses.active.has("slow"), "帶冰寒狀態的招命中：緩速")
	var speed: float = _battle.motor.move_speed
	var before: Vector2 = _battle.motor.position
	_battle.move_player(Vector2.LEFT, 1.0 / 60.0)
	var moved: float = before.distance_to(_battle.motor.position)
	assert_almost_eq(moved, speed * 0.6 / 60.0, 0.001, "移速 × 0.6")
	var entries: Array[Dictionary] = BuffBarHud.entries(_battle)
	var shown: Dictionary = entries[entries.size() - 1]
	assert_true(bool(shown.get(BuffBarHud.KEY_DEBUFF, false)), "HUD 的增益列多一格（紅框）")
	assert_eq(str(shown[BuffBarHud.KEY_BADGE]), "2", "角標是剩餘秒數")
	assert_eq(str(shown[BuffBarHud.KEY_NAME]), "緩速", "狀態名（翻譯表）")


func test_projectile_status_countdown_while_damage_off() -> void:
	_battle.status_table = {"chill": FROST}
	_battle.player_statuses = PlayerStatuses.new({"tick": 0.5, "root_max": 0.6})
	_battle.stats.block.add_modifier(Modifier.flat(StatIds.EVASION_BONUS, -10.0, "test"))
	var volley: Dictionary = {
		"id": "volley", "count": 1.0, "damage": 10.0, "status": "chill", "windup": 0.5
	}
	var boss: BossController = _boss([volley], Vector2(4.0, 0.0))
	_picks(boss, 1, 5.0)
	for k: int in roundi(2.0 / DELTA):
		_battle.step(DELTA, ViewFrame.from_rect(VIEW))
		if _battle.player_statuses.active.has(PlayerStatuses.SLOW):
			break
	assert_true(_battle.player_statuses.active.has(PlayerStatuses.SLOW), "帶冰寒狀態的投射物命中：緩速")
	_battle.player_damage_enabled = false
	_run(2.5)
	assert_false(_battle.player_statuses.active.has(PlayerStatuses.SLOW), "關掉玩家受傷時狀態照樣倒數到期")
