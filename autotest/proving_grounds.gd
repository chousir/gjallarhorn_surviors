extends AutoTestScenario
## proving_grounds：試煉場（SX-18）。用左側面板只帶狂擊 Lv.5、選提爾精煉 3、叫出火山灰巨像（頭目）
## 與 8 隻屍鬼，在頭目第一招的預警填到一半時截圖（面板、頭目招式、玩家頭上的受傷數字、HP 是滿的）；
## 再等幾秒、切到傷害統計的「受到的傷害」頁截圖（有數字）。最後換成靜止木樁、收起面板截圖。
## 測試無敵全程開著：要看到受傷數字，但 HP 一直是滿的，遠征不會結束。

const ARENA_SCENE: String = "res://game/arena/arena.tscn"
const MAP_ID: String = "map_proving_grounds"
const SEED: int = 20261125
const BOSS_ID: String = "mini_ash_colossus"
const SKILL_ID: String = "sw_bash"
const GOD_ID: String = "god_tyr"
const SHOT_PROGRESS: float = 0.55
const WAIT_LIMIT: float = 20.0

var _arena: Arena
var _battle: Battle
var _panel: ProvingPanel


func run() -> void:
	Arena.map_override = MAP_ID
	Arena.requested_class_id = "swordsman"
	get_tree().change_scene_to_file(ARENA_SCENE)
	await wait_frames(3)
	_arena = get_tree().current_scene as Arena
	if not check(_arena != null and _arena.proving, "已載入試煉場"):
		return
	_battle = _arena.battle
	_panel = _arena.proving_panel
	_arena.rng.seed = SEED
	_battle.reseed_combat()
	check(_panel != null and _panel.is_open(), "左側面板打開")
	check(_arena.hud.stats_panel.visible, "傷害統計預設打開")
	check(_battle.test_invincible, "測試無敵預設開")
	await _setup_build()
	await _boss_cast()
	await _taken_stats()
	await _dummies()
	check(not _battle.is_over(), "全程沒有結束遠征")


func _setup_build() -> void:
	ProvingPanel.pick(_panel.skill_picker, _panel.skill_ids, SKILL_ID)
	_panel.skill_level_box.value = 5
	_panel.apply_skill()
	check_equal(_battle.skills.skills.size(), 1, "技能列只有一個")
	check_equal(_battle.skills.skills[0].level, 5, "技能等級 5")
	ProvingPanel.pick(_panel.god_picker, _panel.god_ids, GOD_ID)
	_panel.refine_box.value = 3
	_panel.apply_god()
	check(_battle.god != null and _battle.god.id == GOD_ID, "神祇是提爾")
	check_equal(_battle.god.refine if _battle.god != null else -1, 3, "精煉 3 層")
	await wait_frames(2)


func _boss_cast() -> void:
	ProvingPanel.pick(_panel.monster_picker, _panel.monster_ids, BOSS_ID)
	_panel.count_box.value = 1
	_panel.distance_box.value = 6
	check_equal(_panel.spawn_selected(), 1, "叫出頭目")
	ProvingPanel.pick(_panel.monster_picker, _panel.monster_ids, "mob_draugr")
	_panel.count_box.value = 8
	_panel.distance_box.value = 3
	check_equal(_panel.spawn_selected(), 8, "叫出 8 隻屍鬼")
	check_equal(_battle.director.bosses.size(), 1, "頭目有招式控制器")
	var waited: float = 0.0
	while waited < WAIT_LIMIT:
		var ready: bool = false
		for hazard: HazardField.Hazard in _battle.hazards.hazards:
			ready = (
				ready
				or (
					hazard.progress() >= SHOT_PROGRESS
					and not hazard.resolved
					and hazard.damage > 0.0
				)
			)
		if ready and _battle.damage_taken.total() > 0.0:
			break
		await wait_frames(1)
		waited += get_process_delta_time()
	check(not _battle.hazards.hazards.is_empty(), "頭目出招前有預警範圍")
	check(_battle.damage_taken.total() > 0.0, "已經受到傷害")
	check(_has_player_hit_number(), "玩家頭上有受傷數字")
	check_equal(_battle.run.hp, _battle.run.max_hp, "測試無敵：HP 是滿的")
	await screenshot("01_boss_cast")


func _taken_stats() -> void:
	var boss: BossController = (
		_battle.director.bosses[0] if not _battle.director.bosses.is_empty() else null
	)
	var waited: float = 0.0
	while boss != null and boss.attacks_done < 2 and waited < WAIT_LIMIT:
		await wait_frames(1)
		waited += get_process_delta_time()
	check(boss != null and boss.attacks_done >= 2, "頭目放了兩招")
	_arena.hud.stats_panel.show_page(DamageStatsPanel.PAGE_TAKEN)
	await wait_frames(2)
	var rows: Array[Dictionary] = _battle.damage_taken.rows(_battle.run.elapsed)
	check(rows.size() >= 2, "受傷統計至少兩列（%d）" % rows.size())
	var from_boss: bool = false
	for row: Dictionary in rows:
		from_boss = from_boss or str(row[DamageTakenLog.KEY_MONSTER]) == BOSS_ID
	check(from_boss, "有頭目的招式")
	check(_arena.hud.stats_panel.body.text.contains(EventHud.monster_label(BOSS_ID)), "面板列出頭目")
	check_equal(_battle.run.hp, _battle.run.max_hp, "HP 仍是滿的")
	check(_battle.run.kills > 0, "狂擊有打死屍鬼（%d）" % _battle.run.kills)
	check_equal(_battle.pickups.count, 0, "不掉魂晶")
	check_equal(_battle.run.level, 1, "不升級")
	await screenshot("02_taken_stats")


func _dummies() -> void:
	_panel.clear_all()
	check_equal(_battle.enemies.count, 0, "清除全部")
	_arena.hud.stats_panel.reset_taken()
	ProvingPanel.pick(_panel.monster_picker, _panel.monster_ids, "mob_cinder_hound_elite")
	_panel.count_box.value = 6
	_panel.distance_box.value = 4
	_panel.anchored_box.button_pressed = true
	check_equal(_panel.spawn_selected(), 6, "6 隻菁英木樁")
	var uid: int = _battle.enemies.uids[0]
	var before: Vector2 = _battle.enemies.positions[0]
	_panel.toggle()
	await wait_seconds(2.0)
	check(not _panel.is_open(), "面板收合")
	var index: int = _battle.enemies.index_of_uid(uid)
	check(
		index == EnemyManager.NONE or _battle.enemies.positions[index].distance_to(before) < 0.5,
		"木樁沒有走動"
	)
	check_equal(_battle.damage_taken.total(), 0.0, "木樁不攻擊（重設後沒有受傷）")
	await screenshot("03_dummies_collapsed")


## 畫面上有沒有玩家受傷的數字。
func _has_player_hit_number() -> bool:
	var numbers: DamageNumberManager = _battle.damage_numbers
	for slot: int in numbers.capacity:
		if numbers.is_active(slot) and numbers.kinds[slot] == DamageNumberManager.KIND_PLAYER_HIT:
			return true
	return false
