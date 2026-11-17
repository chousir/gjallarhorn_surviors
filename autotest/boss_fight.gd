extends AutoTestScenario
## boss_fight（WP3.5）：灰燼原野的 4 隻頭目與災主，各放在劍士右邊，等第一招的預警範圍出現一半時截圖，
## 檢查預警、頭目血條與登場橫幅；接著等它放完每一招（召喚、彈幕等都要發生）。
## 最後把災主打死：戰鬥結束、結算顯示「遠征成功」（截圖）。
## 玩家無敵、不攻擊（只看頭目）；一般生成全部停止。

const ARENA_SCENE: String = "res://game/arena/arena.tscn"
const MAP_ID: String = "map_ashen_marches"
const SEED: int = 20261117
const BOSS_OFFSET: Vector2 = Vector2(7.0, -1.0)
## 預警進度到這裡才截圖（看得到外框與正在填滿的內圈）。
const SHOT_PROGRESS: float = 0.55
const WAIT_LIMIT: float = 25.0

var _arena: Arena
var _battle: Battle


func run() -> void:
	Arena.map_override = MAP_ID
	Arena.requested_class_id = "swordsman"
	Arena.level_up_draft = false
	Arena.run_loot = false
	Arena.run_meat = false
	get_tree().change_scene_to_file(ARENA_SCENE)
	await wait_frames(3)
	_arena = get_tree().current_scene as Arena
	if not check(_arena != null, "已載入灰燼原野"):
		return
	_battle = _arena.battle
	if not check(_battle.director != null, "有生成導演"):
		return
	_arena.rng.seed = SEED
	_battle.reseed_combat()
	_battle.director.spawning_enabled = false
	_battle.combat_enabled = false
	_battle.enemies.clear()
	_arena.debug_panel.set_invincible(true)
	var step: int = 1
	for entry: Variant in GameData.get_map(MAP_ID)["bosses"]:
		await _show_boss(str((entry as Dictionary)["id"]), step)
		step += 1
	await _clear_with_calamity()


func _show_boss(monster_id: String, step: int) -> void:
	_battle.enemies.clear()
	_battle.hazards.clear()
	_battle.hostile.clear()
	_battle.director.bosses.clear()
	var boss: BossController = _battle.director.place_boss(
		_battle, monster_id, _battle.motor.position + BOSS_OFFSET
	)
	if not check(boss != null, "%s 登場" % monster_id):
		return
	var waited: float = 0.0
	while waited < WAIT_LIMIT:
		var ready: bool = false
		for hazard: HazardField.Hazard in _battle.hazards.hazards:
			ready = ready or (hazard.progress() >= SHOT_PROGRESS and not hazard.resolved)
		if ready:
			break
		await wait_frames(1)
		waited += get_process_delta_time()
	check(not _battle.hazards.hazards.is_empty(), "%s：出招前有預警範圍" % monster_id)
	var event_hud: EventHud = _arena.hud.event_hud
	check(event_hud.boss_bar.visible, "%s：頭目血條" % monster_id)
	check_equal(event_hud.boss_name.text, tr(EventHud.monster_name_key(monster_id)), "血條上的名稱")
	check(
		event_hud.banner_text.contains(tr(EventHud.monster_name_key(monster_id))),
		"%s：登場橫幅" % monster_id
	)
	await screenshot("%02d_%s" % [step, monster_id])
	var attacks: int = (GameData.get_monster(monster_id)["attacks"] as Array).size()
	waited = 0.0
	var fired: int = _battle.hostile.total_fired
	while boss.attacks_done < attacks and waited < WAIT_LIMIT:
		await wait_frames(1)
		waited += get_process_delta_time()
	check_equal(boss.attacks_done, attacks, "%s：%d 招都放出來" % [monster_id, attacks])
	print(
		(
			"[boss_fight] %s：%d 招、範圍結算 %d、打中玩家 %d、投射物 %d"
			% [
				monster_id,
				boss.attacks_done,
				_battle.hazards.total_resolved,
				_battle.hazards.total_hits,
				_battle.hostile.total_fired - fired,
			]
		)
	)


func _clear_with_calamity() -> void:
	var boss: BossController = (
		_battle.director.bosses[0] if not _battle.director.bosses.is_empty() else null
	)
	if not check(boss != null and boss.calamity, "場上是災主"):
		return
	var index: int = boss.index_in(_battle.enemies)
	_battle.enemies.damage(index, 1.0e9)
	await wait_frames(3)
	check(_battle.run.cleared, "擊殺災主 = 通關")
	check(_arena.hud.result_panel.visible, "顯示結算")
	check_equal(_arena.hud.result_title.text, tr("UI_RESULT_CLEARED"), "標題「遠征成功」")
	await screenshot("06_cleared")
