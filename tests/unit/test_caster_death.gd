extends "res://tests/fixtures/boss_test.gd"
## 怪物死亡後攻擊作廢（SX-54）：每一種會放範圍的招式（abilities.json 裡 kind = skill 的全部，用資料的
## 預設參數）在預備結束的前一步打死發動者 → 範圍（含預警圖形、召喚標記、蓄力圈）全部取消、不扣血；
## 活著時同一招照常打到玩家。已經結算的持續範圍（毒池）、不屬於怪的範圍（陣亡爆燃、地圖危險）不受影響。

## 玩家站在發動者正前方 1 公尺：重擊、閃離的圓、扇形、長條、撲擊、落石與毒池（第一個在玩家腳下）都打得到。
const CASTER_AT: Vector2 = Vector2(4.0, 0.0)
const PLAYER_AT: Vector2 = Vector2(3.0, 0.0)
const KILL: float = 1.0e9
const AFTER: float = 1.5


## 一般怪的身體（不在頭目清單裡，自己的招式交給這裡手動放）。
func _caster() -> int:
	var enemies: EnemyManager = _battle.enemies
	var type: int = enemies.type_index_of(BODY)
	enemies.type_speed[type] = 0.0
	return enemies.spawn(type, CASTER_AT)


func _skills() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for entry: Dictionary in GameData.monster_abilities:
		if str(entry.get("kind", "")) != "skill":
			continue
		var skill: Dictionary = (entry.get("params", {}) as Dictionary).duplicate()
		skill["id"] = entry.get("id", "")
		found.append(skill)
	return found


func _owned(uid: int) -> int:
	var owned: int = 0
	for hazard: HazardField.Hazard in _battle.hazards.hazards:
		if hazard.owner_uid == uid:
			owned += 1
	return owned


## 開始一招；回傳發動者的索引（招式沒有放範圍時回傳 -1，這一招不在本測試的範圍）。
func _begin(skill: Dictionary) -> int:
	_battle.hazards.clear()
	_battle.enemies.clear()
	_battle.motor.position = PLAYER_AT
	var index: int = _caster()
	var cast: MonsterCast = MonsterCast.new()
	cast.begin(_battle, index, skill, 1.0)
	if _battle.hazards.hazards.is_empty():
		return -1
	return index


func test_every_skill_with_hazards_is_cancelled_when_the_caster_dies() -> void:
	var checked: PackedStringArray = []
	for skill: Dictionary in _skills():
		var kind: String = str(skill["id"])
		var index: int = _begin(skill)
		if index < 0:
			continue
		checked.append(kind)
		var uid: int = _battle.enemies.uids[index]
		var placed: int = _battle.hazards.hazards.size()
		assert_eq(_owned(uid), placed, "%s：放的範圍都記上發動者" % kind)
		var windup: float = float(skill.get("windup", 1.0))
		_run(windup - 2.0 * DELTA)
		assert_eq(_owned(uid), placed, "%s：預備還沒結束" % kind)
		var hits: int = _battle.hazards.total_hits
		_battle.enemies.damage(index, KILL)
		_run(AFTER)
		assert_eq(_owned(uid), 0, "%s：發動者死亡 → 範圍與預警圖形消失" % kind)
		assert_eq(_battle.hazards.total_hits - hits, 0, "%s：發動者死亡 → 不扣血" % kind)
	for kind: String in [
		"slam",
		"cone",
		"line_charge",
		"pounce",
		"summon",
		"barrage",
		"volley",
		"rockfall",
		"pool",
		"blink",
		"fog",
		"carts"
	]:
		assert_true(checked.has(kind), "%s 有檢查到" % kind)


func test_the_same_skills_hit_while_the_caster_lives() -> void:
	for kind: String in ["slam", "cone", "line_charge", "pounce", "rockfall", "pool", "blink"]:
		var skill: Dictionary = {}
		for candidate: Dictionary in _skills():
			if candidate["id"] == kind:
				skill = candidate
		var index: int = _begin(skill)
		assert_true(index >= 0, "%s 放了範圍" % kind)
		var hits: int = _battle.hazards.total_hits
		_run(float(skill.get("windup", 1.0)) + AFTER)
		assert_gt(_battle.hazards.total_hits - hits, 0, "%s：發動者活著 → 打到玩家" % kind)


func test_resolved_pools_and_ownerless_hazards_stay() -> void:
	var pool: HazardField.Hazard = _battle.hazards.add_circle(PLAYER_AT, 2.0, 0.0, 0.0)
	pool.owner_uid = 7
	pool.persist = 5.0
	pool.tick = 0.5
	pool.tick_damage = 1.0
	var waiting: HazardField.Hazard = _battle.hazards.add_circle(PLAYER_AT, 2.0, 3.0, 5.0)
	waiting.owner_uid = 7
	var ownerless: HazardField.Hazard = _battle.hazards.add_circle(PLAYER_AT, 2.0, 3.0, 5.0)
	_battle.hazards.step(DELTA, PLAYER_AT, 0.45)
	assert_true(pool.resolved, "毒池已結算")
	var removed: int = _battle.hazards.cancel_owners(PackedInt32Array([7]))
	assert_eq(removed, 1, "只取消還沒結算的那個")
	assert_true(_battle.hazards.hazards.has(pool), "已經結算的毒池照舊")
	assert_false(_battle.hazards.hazards.has(waiting), "預備中的取消")
	assert_true(_battle.hazards.hazards.has(ownerless), "沒有發動者的（陣亡爆燃、地圖危險）不動")
	assert_eq(_battle.hazards.cancel_owners(PackedInt32Array()), 0, "沒有死亡就不取消")


func test_death_fire_and_rockfall_hazards_have_no_owner() -> void:
	_battle.hazards.clear()
	var index: int = _caster()
	var fire: DeathFire = DeathFire.new()
	for k: int in _battle.enemies.type_ids.size():
		fire.pools.append(
			(
				{"windup": 1.0, "radius": 2.0, "duration": 3.0, "damage": 5.0}
				if k == _battle.enemies.types[index]
				else {}
			)
		)
		fire.sources.append(DamageTakenLog.NONE)
	_battle.death_fire = fire
	fire.drop(_battle, _battle.enemies.types[index], CASTER_AT, 1.0)
	var rocks: Rockfall = Rockfall.new(
		{"interval": [12.0, 18.0], "count": [2, 2], "radius": 2.0, "windup": 1.5}, Rng.new(3)
	)
	assert_gt(rocks.drop(_battle.hazards, _battle.map, PLAYER_AT), 0, "落石落下")
	assert_gt(_battle.hazards.hazards.size(), 2, "餘燼與落石都在")
	for hazard: HazardField.Hazard in _battle.hazards.hazards:
		assert_eq(hazard.owner_uid, 0, "陣亡爆燃、地圖危險的範圍不屬於任何怪")
	var uid: int = _battle.enemies.uids[index]
	assert_eq(_battle.hazards.cancel_owners(PackedInt32Array([uid])), 0, "死掉的怪留下的餘燼不會被取消")


## 頭目（BossController）的招式也走 MonsterCast：起手後被打死 → 預警取消、不扣血；活著時照常打到。
func test_boss_windup_is_cancelled_when_the_boss_dies() -> void:
	for dies: bool in [true, false]:
		_battle = _open_battle()
		var boss: BossController = _boss([_slam_self(8.0, {"windup": 1.0})])
		for k: int in roundi(3.0 / DELTA):
			if boss.state == BossController.STATE_WINDUP:
				break
			_battle.step(DELTA, ViewFrame.from_rect(VIEW))
		assert_eq(boss.state, BossController.STATE_WINDUP, "頭目起手")
		var uid: int = boss.uid
		assert_gt(_owned(uid), 0, "頭目的預警記上發動者")
		var hits: int = _battle.hazards.total_hits
		if dies:
			_battle.enemies.hp_floors.clear()
			_battle.enemies.damage(boss.index_in(_battle.enemies), KILL)
		_run(AFTER)
		if dies:
			assert_eq(_owned(uid), 0, "頭目死亡 → 預警消失")
			assert_eq(_battle.hazards.total_hits - hits, 0, "頭目死亡 → 不扣血")
		else:
			assert_gt(_battle.hazards.total_hits - hits, 0, "頭目活著 → 打到玩家")
