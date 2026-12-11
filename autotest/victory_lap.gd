extends AutoTestScenario
## victory_lap（SX-53）：打倒災主之後的拾取時間。
## 1. 灰燼原野、戰利品開著，周圍放 8 隻焦骨獵犬與一圈地上的裝備，放出災主並打死 →
##    場上的怪全部消失、結算還沒出來、上方顯示「撿拾戰利品 N 秒」倒數、地上的掉落物還在（截圖）。
## 2. 走到一件掉落物上撿起；倒數走完（資料的拾取時間）→ 遠征成功、地上剩下的自動撿起（截圖）。
## 3. 重新開始再打倒一次災主，拾取時間中選「放棄遠征」→ 照通關算（標題「遠征成功」）。
## 沒有登入角色（不寫存檔）。

const ARENA_SCENE: String = "res://game/arena/arena.tscn"
const MAP_ID: String = "map_ashen_marches"
const MOB: String = "mob_cinder_hound"
const MOBS: int = 8
const MOB_RING: float = 9.0
const LOOT_COUNT: int = 5
const DROP_RING: float = 4.5
const KILL_SECONDS: float = 6.0
const LAP_SLACK: float = 3.0

var _arena: Arena
var _battle: Battle
var _rng: Rng = Rng.new(1211)
var _generator: GearGenerator = GearGenerator.new(GearCatalog.from_game_data())


func run() -> void:
	Arena.map_override = MAP_ID
	Arena.level_up_draft = false
	Arena.run_loot = true
	Arena.run_meat = false
	Arena.requested_class_id = "swordsman"
	get_tree().change_scene_to_file(ARENA_SCENE)
	await wait_frames(3)
	if not _attach():
		return
	check(_arena.victory_seconds > 0.0, "拾取時間 %.1f 秒（資料）" % _arena.victory_seconds)
	_setup_field()
	await wait_frames(5)
	if not await _kill_calamity():
		return
	await _lap_state()
	await _pickup_and_finish()
	await click(_arena.hud.restart_buttons[0].get_global_rect().get_center())
	await wait_frames(4)
	if not _attach():
		return
	await wait_frames(5)
	if not await _kill_calamity():
		return
	_arena.abandon()
	await wait_frames(3)
	check(_battle.run.cleared and not _battle.run.abandoned, "拾取時間中放棄遠征 → 照通關算")
	check_equal(_arena.hud.result_title.text, tr("UI_RESULT_CLEARED"), "標題「遠征成功」")


func _attach() -> bool:
	_arena = get_tree().current_scene as Arena
	if not check(_arena != null, "已載入灰燼原野"):
		return false
	_battle = _arena.battle
	_battle.combat_enabled = false
	_battle.director.spawning_enabled = false
	_arena.debug_panel.set_invincible(true)
	_arena.set_ambience("noon", "clear")
	return true


func _setup_field() -> void:
	var type: int = _battle.enemies.type_index_of(MOB)
	for k: int in MOBS:
		var at: Vector2 = Vector2.from_angle(TAU * k / MOBS + 0.3) * MOB_RING
		_battle.enemies.spawn(type, _battle.motor.position + at)
	for k: int in LOOT_COUNT:
		var slot: String = GearSlots.SLOT_TYPES[k % GearSlots.SLOT_TYPES.size()]
		var base_id: String = _generator.catalog.bases_for(slot, "swordsman")[0]
		var drop: Dictionary = {
			GearDrops.KEY_KIND: GearDrops.KIND_GEAR,
			GearDrops.KEY_ITEM: _generator.generate(base_id, 1, k % 5, "swordsman", _rng),
		}
		var at: Vector2 = Vector2.from_angle(TAU * k / LOOT_COUNT) * DROP_RING
		_battle.drop_field.drop(_battle.motor.position + at, drop, null, _rng)


## 放出災主，每幀打到倒下（換階段演出中打不進去）。回傳拾取時間是否開始。
func _kill_calamity() -> bool:
	var boss: BossController = _battle.director.place_boss(
		_battle, "boss_esk", _battle.motor.position + Vector2(7.0, 0.0)
	)
	if not check(boss != null and boss.calamity, "災主登場"):
		return false
	await wait_frames(5)
	var deadline: float = _battle.run.elapsed + KILL_SECONDS
	while boss.index_in(_battle.enemies) != EnemyManager.NONE and _battle.run.elapsed < deadline:
		_battle.enemies.damage(boss.index_in(_battle.enemies), 1.0e9)
		await wait_frames(1)
	await wait_frames(3)
	return check(_battle.victory.active, "打倒災主 → 拾取時間開始")


func _lap_state() -> void:
	var hud: BattleHud = _arena.hud
	check_equal(_battle.enemies.count, 0, "場上的怪全部消失")
	check(_battle.director.bosses.is_empty(), "頭目控制器清掉")
	check(not _battle.run.cleared and not _battle.is_over(), "還沒通關")
	check(not hud.result_panel.visible, "結算還沒出來")
	check(hud.victory_label.visible, "上方顯示倒數：%s" % hud.victory_label.text)
	check(_battle.drop_field.count() >= LOOT_COUNT, "地上的掉落物還在（%d 件）" % _battle.drop_field.count())
	check(_battle.map_hazards == null or _battle.map_hazards.paused, "地圖危險暫停")
	await screenshot("01_victory_lap")


func _pickup_and_finish() -> void:
	var on_field: int = _battle.drop_field.count()
	_battle.motor.position = _battle.drop_field.positions[0]
	await wait_seconds(0.5)
	check(_battle.drop_field.count() < on_field, "拾取時間內撿得到")
	var started: int = Time.get_ticks_msec()
	while (
		not _battle.run.cleared
		and Time.get_ticks_msec() - started < ((_arena.victory_seconds + LAP_SLACK) * 1000.0)
	):
		await wait_frames(1)
	check(_battle.run.cleared, "倒數走完 → 通關")
	await wait_frames(3)
	var hud: BattleHud = _arena.hud
	check(hud.result_panel.visible, "顯示結算")
	check_equal(hud.result_title.text, tr("UI_RESULT_CLEARED"), "標題「遠征成功」")
	check_equal(_battle.drop_field.count(), 0, "通關時地上剩下的自動撿起")
	check(not hud.victory_label.visible, "倒數藏起來")
	await screenshot("02_result")
