extends "res://tests/fixtures/boss_test.gd"
## 頭目的連續技（SX-20）：資料展開與檢查、起手預告、步與步之間的 delay（乘節奏）、at 的施放位置
## （end 等衝撞停下）、整串的冷卻與距離、召喚步跳過、換階段等整串出完再站定演出。


## 跑到 done() 為真（或 seconds 秒），回傳經過的秒數。
func _run_until(done: Callable, seconds: float) -> float:
	var elapsed: float = 0.0
	while elapsed < seconds and not done.call():
		_battle.step(DELTA, ViewFrame.from_rect(VIEW))
		elapsed += DELTA
	return elapsed


## 這一步之後新出現的預警（seen 會記下來）。
func _new_hazards(seen: Array[HazardField.Hazard]) -> Array[HazardField.Hazard]:
	var found: Array[HazardField.Hazard] = []
	for hazard: HazardField.Hazard in _battle.hazards.hazards:
		if not seen.has(hazard):
			seen.append(hazard)
			found.append(hazard)
	return found


func test_sequence_data_is_resolved_and_checked() -> void:
	var library: MonsterAbilities = MonsterAbilities.new(GameData.monster_abilities)
	var skills: Array = [
		_slam_self(2.0, {"tag": "near"}), {"id": "slam", "target": "player"}, {"id": "cone"}
	]
	var good: Dictionary = {
		"id": "mini_test_ai",
		"rank": "miniboss",
		"skills": skills,
		"sequences":
		[
			{
				"id": "a",
				"range": [0.0, 9.0],
				"steps": [{"skill": "cone"}, {"skill": "near", "at": "end", "delay": 0.4}]
			}
		],
	}
	var resolved: Dictionary = library.resolve(good, {})
	assert_eq(library.problems, PackedStringArray(), "沒有問題")
	var sequence: Dictionary = resolved["sequences"][0]
	assert_eq(int(sequence["steps"][0]["index"]), 2, "cone 在招式表第 3 個")
	assert_eq(int(sequence["steps"][1]["index"]), 0, "tag near 指到第一個 slam")
	assert_almost_eq(float(sequence[MonsterAbilities.RANGE]), 9.0, EPSILON, "range 展開")
	var bad_steps: Array = [
		[{"skill": "slam"}, {"skill": "cone"}],  # slam 有兩個，又沒用 tag
		[{"skill": "pounce"}, {"skill": "cone"}],  # 不在招式表
		[{"skill": "cone", "at": "end"}, {"skill": "near"}],  # at 不能寫在扇形
		[{"skill": "near", "at": "end"}, {"skill": "cone"}],  # 第一步沒有上一步的終點
		[{"skill": "near", "at": "left"}, {"skill": "cone"}],  # at 不合法
		[{"skill": "cone", "delay": 0.5}, {"skill": "near"}],  # 第一步不寫 delay
		[{"skill": "cone"}, {"skill": "near", "delay": -1.0}],  # delay 負的
		[{"skill": "cone"}],  # 只有一步
		[{"skill": "cone"}, {"skill": "near", "wait": 1.0}],  # 不認得的欄位
	]
	for steps: Array in bad_steps:
		library = MonsterAbilities.new(GameData.monster_abilities)
		var data: Dictionary = good.duplicate(true)
		data["sequences"] = [{"id": "a", "steps": steps}]
		resolved = library.resolve(data, {})
		assert_eq(library.problems.size(), 1, "%s → %s" % [steps, library.problems])
		assert_eq((resolved["sequences"] as Array).size(), 0, "有問題的連續技不收")
	library = MonsterAbilities.new(GameData.monster_abilities)
	var phased: Dictionary = good.duplicate(true)
	phased.erase("sequences")
	phased["phases"] = [
		{"hp_below": 0.5, "skills": [{"id": "cone"}], "sequences": good["sequences"]}
	]
	library.resolve(phased, {})
	assert_eq(library.problems.size(), 1, "階段的連續技只看那一段的招式表（near 不在）")


func test_sequence_runs_after_tell_with_delays() -> void:
	_battle.boss_ai = {"sequence_tell": 0.4}
	var sequence: Dictionary = {
		"id": "cone_then_slam",
		"weight": 10.0,
		"steps": [{"skill": "cone"}, {"skill": "slam", "delay": 0.5}],
	}
	var boss: BossController = _boss(
		[_slam_self(2.0, {"windup": 0.6}), {"id": "cone", "windup": 0.5}],
		Vector2(4.0, 0.0),
		{"sequences": [sequence]}
	)
	_run_until(func() -> bool: return boss.state != BossController.STATE_CHASE, 5.0)
	assert_eq(boss.state, BossController.STATE_TELL, "挑到連續技：先起手預告")
	assert_eq(boss.sequence_index, 0, "第一串")
	var tell: float = _run_until(
		func() -> bool: return boss.state != BossController.STATE_TELL, 5.0
	)
	assert_almost_eq(tell, 0.4, DELTA * 1.5, "起手預告 0.4 秒")
	assert_eq(boss.state, BossController.STATE_WINDUP, "接著放第一步")
	assert_eq(str(boss.current_attack()["id"]), "cone", "第一步是扇形")
	_run_until(func() -> bool: return boss.state != BossController.STATE_WINDUP, 5.0)
	assert_eq(boss.state, BossController.STATE_LINK, "步與步之間")
	assert_eq(boss.attacks_done, 0, "還沒出完整串")
	var gap: float = _run_until(func() -> bool: return boss.state != BossController.STATE_LINK, 5.0)
	assert_almost_eq(gap, 0.5, DELTA * 1.5, "delay 0.5 秒")
	assert_eq(str(boss.current_attack()["id"]), "slam", "第二步是重擊")
	_run_until(func() -> bool: return boss.state != BossController.STATE_WINDUP, 5.0)
	assert_eq(boss.state, BossController.STATE_RECOVER, "最後一步出完就收招")
	assert_eq(boss.casts_done, 2, "放了 2 段")
	assert_eq(boss.attacks_done, 1, "整串算一招")
	assert_eq(boss.sequences_done, 1, "放完一串")
	assert_eq(boss.sequence_index, -1, "不在連續技裡")


func test_sequence_delay_follows_tempo_and_no_tell_without_data() -> void:
	_battle.boss_ai = {}
	var phase: Dictionary = {
		"hp_below": 0.99,
		"tempo": 0.5,
		"skills": [{"id": "cone", "windup": 0.5}, _slam_self(2.0, {"windup": 0.6})],
		"sequences":
		[
			{
				"id": "s",
				"weight": 10.0,
				"steps": [{"skill": "cone"}, {"skill": "slam", "delay": 0.8}],
			}
		],
	}
	var boss: BossController = _boss([{"id": "cone"}], Vector2(4.0, 0.0), {"phases": [phase]})
	var index: int = boss.index_in(_battle.enemies)
	_battle.enemies.hp[index] = boss.max_hp * 0.9
	_run_until(func() -> bool: return boss.phase == 1, 5.0)
	assert_ne(boss.state, BossController.STATE_TRANSITION, "沒有 phase_transition：不站定演出")
	_run_until(func() -> bool: return boss.state == BossController.STATE_WINDUP, 5.0)
	assert_eq(boss.sequence_index, 0, "沒有 sequence_tell：挑到就直接放第一步")
	_run_until(func() -> bool: return boss.state == BossController.STATE_LINK, 5.0)
	var gap: float = _run_until(func() -> bool: return boss.state != BossController.STATE_LINK, 5.0)
	assert_almost_eq(gap, 0.4, DELTA * 1.5, "delay 0.8 × 節奏 0.5")


func test_at_end_waits_for_the_charge_to_stop() -> void:
	var charge: Dictionary = {
		"id": "line_charge", "windup": 0.5, "length": 8.0, "width": 2.0, "dash_time": 0.4
	}
	var sequence: Dictionary = {
		"id": "charge_slam",
		"weight": 10.0,
		"steps": [{"skill": "line_charge"}, {"skill": "slam", "at": "end", "delay": 0.3}],
	}
	var start: Vector2 = Vector2(6.0, 0.0)
	var boss: BossController = _boss(
		[charge, _slam_self(2.5, {"windup": 0.6})], start, {"sequences": [sequence]}
	)
	_run_until(func() -> bool: return boss.state == BossController.STATE_WINDUP, 5.0)
	# 方向已經鎖定（不追蹤）；把玩家搬開，衝撞才衝得到底。
	_battle.motor.position = Vector2(0.0, 12.0)
	_run_until(func() -> bool: return boss.state == BossController.STATE_LINK, 5.0)
	var link: float = _run_until(
		func() -> bool: return boss.state != BossController.STATE_LINK, 5.0
	)
	assert_almost_eq(link, 0.4 + 0.3, DELTA * 1.5, "等衝完 0.4 秒再 delay 0.3 秒")
	var boss_at: Vector2 = _battle.enemies.positions[boss.index_in(_battle.enemies)]
	var slam: HazardField.Hazard = _battle.hazards.hazards[_battle.hazards.hazards.size() - 1]
	assert_eq(slam.shape, HazardField.SHAPE_CIRCLE, "重擊的圓")
	assert_almost_eq(
		slam.origin.distance_to(Vector2(-2.0, 0.0)), 0.0, 0.2, "圓心在衝撞的終點（%s）" % slam.origin
	)
	assert_almost_eq(slam.origin.distance_to(boss_at), 0.0, EPSILON, "就是頭目停下的位置")
	assert_gt(slam.origin.distance_to(start), 7.0, "不是衝撞的起點")


func test_at_self_and_player_place_the_center() -> void:
	var sequence: Dictionary = {
		"id": "s",
		"weight": 10.0,
		"steps":
		[
			{"skill": "rockfall", "at": "self"},
			{"skill": "slam", "at": "player", "delay": 0.3},
			{"skill": "pounce", "at": "end", "delay": 0.3},
		],
	}
	var rockfall: Dictionary = {"id": "rockfall", "windup": 0.5, "count": 1.0, "radius": 1.5}
	var pounce: Dictionary = {"id": "pounce", "windup": 0.6, "radius": 1.5, "track": 0.4}
	var boss_at: Vector2 = Vector2(5.0, 0.0)
	var boss: BossController = _boss(
		[rockfall, _slam_self(2.0, {"windup": 0.5}), pounce], boss_at, {"sequences": [sequence]}
	)
	var seen: Array[HazardField.Hazard] = []
	var origins: Array[Vector2] = []
	var player_at: Array[Vector2] = []
	_run_until(
		func() -> bool:
			for hazard: HazardField.Hazard in _new_hazards(seen):
				origins.append(hazard.origin)
				player_at.append(_battle.motor.position)
				_battle.motor.position += Vector2(0.0, 3.0)
			return boss.attacks_done >= 1,
		10.0
	)
	assert_eq(origins.size(), 3, "三步各一個範圍")
	assert_almost_eq(origins[0].distance_to(boss_at), 0.0, EPSILON, "落石 at self：在頭目腳下")
	assert_almost_eq(origins[1].distance_to(player_at[1]), 0.0, EPSILON, "自身重擊 at player：打玩家的位置")
	var pounce_zone: HazardField.Hazard = seen[2]
	assert_almost_eq(
		pounce_zone.origin.distance_to(origins[1]), 0.0, EPSILON, "撲擊 at end：落在上一步的圓心，不追蹤玩家"
	)


func test_sequence_cooldown_is_for_the_whole_chain() -> void:
	var sequence: Dictionary = {
		"id": "s", "cooldown": 100.0, "steps": [{"skill": "cone"}, {"skill": "slam", "delay": 0.3}]
	}
	var skills: Array = [{"id": "cone", "windup": 0.4}, _slam_self(2.0, {"windup": 0.4})]
	var boss: BossController = _boss(skills, Vector2(4.0, 0.0), {"sequences": [sequence]})
	_run_until(func() -> bool: return boss.attacks_done >= 6, 40.0)
	assert_eq(boss.attacks_done, 6, "出了 6 招")
	assert_eq(boss.sequences_done, 1, "冷卻 100 秒：連續技只放一次")
	_battle = _open_battle()
	sequence.erase("cooldown")
	boss = _boss(skills, Vector2(4.0, 0.0), {"sequences": [sequence]})
	_run_until(func() -> bool: return boss.attacks_done >= 6, 40.0)
	assert_eq(boss.sequences_done, 2, "沒有冷卻：和兩個單招輪流（6 招裡 2 串）")


func test_sequence_range_and_full_summon_step() -> void:
	var far_only: Dictionary = {
		"id": "far",
		"weight": 10.0,
		"range": [8.0, 20.0],
		"steps": [{"skill": "cone"}, {"skill": "cone"}]
	}
	var boss: BossController = _boss(
		[{"id": "cone", "windup": 0.4}], Vector2(4.0, 0.0), {"sequences": [far_only]}
	)
	_run_until(func() -> bool: return boss.attacks_done >= 3, 20.0)
	assert_eq(boss.sequences_done, 0, "距離 4：不在連續技的 range 內")
	_battle = _open_battle()
	var summon: Dictionary = {
		"id": "summon", "monster": "mob_draugr", "count": 1.0, "radius": 2.0, "windup": 0.4
	}
	var chain: Dictionary = {
		"id": "s",
		"steps":
		[{"skill": "cone"}, {"skill": "summon", "delay": 0.3}, {"skill": "cone", "delay": 0.3}],
	}
	boss = _boss([{"id": "cone", "windup": 0.4}, summon], Vector2(4.0, 0.0), {"sequences": [chain]})
	_run_until(func() -> bool: return boss.sequences_done >= 1, 20.0)
	assert_eq(boss.alive_summons(_battle.enemies), 1, "召喚了 1 隻")
	var casts: int = boss.casts_done
	_run_until(func() -> bool: return boss.sequences_done >= 2, 30.0)
	assert_eq(boss.sequences_done, 2, "第二串")
	assert_eq(boss.alive_summons(_battle.enemies), 1, "召喚物還在")
	assert_lt(boss.casts_done - casts, 4, "第二串的召喚步跳過（中間可能夾單招）")


func test_phase_waits_for_the_chain_then_stands_still() -> void:
	_battle.boss_ai = {"phase_transition": 1.5}
	var sequence: Dictionary = {
		"id": "s", "weight": 10.0, "steps": [{"skill": "cone"}, {"skill": "cone", "delay": 0.5}]
	}
	var phase: Dictionary = {"hp_below": 0.5, "skills": [_slam_self(2.0, {"windup": 0.5})]}
	var boss: BossController = _boss(
		[{"id": "cone", "windup": 0.5}],
		Vector2(4.0, 0.0),
		{"sequences": [sequence], "phases": [phase]}
	)
	_run_until(func() -> bool: return boss.state == BossController.STATE_LINK, 10.0)
	var index: int = boss.index_in(_battle.enemies)
	_battle.enemies.hp[index] = boss.max_hp * 0.4
	_run_until(func() -> bool: return boss.state != BossController.STATE_LINK, 5.0)
	assert_eq(boss.phase, 0, "連續技中不換階段")
	_run_until(func() -> bool: return boss.phase == 1, 5.0)
	assert_eq(boss.sequences_done, 1, "整串出完才換")
	assert_eq(boss.state, BossController.STATE_TRANSITION, "換階段：站定演出")
	assert_true(boss.is_transitioning(), "演出中")
	var casts: int = boss.casts_done
	var standing: float = _run_until(func() -> bool: return not boss.is_transitioning(), 5.0)
	assert_almost_eq(standing, 1.5, DELTA * 1.5, "站 1.5 秒")
	assert_eq(boss.casts_done, casts, "演出中不出招")
	assert_eq(boss.state, BossController.STATE_CHASE, "演出完回到追擊")
	_run(DELTA * 2.0)
	assert_eq(boss.state, BossController.STATE_WINDUP, "演出完立刻出第二段的招")
	assert_eq(str(boss.current_attack()["id"]), "slam", "第二段的招式表")
