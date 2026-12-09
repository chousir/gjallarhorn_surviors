extends AutoTestScenario
## combat_basic：兩個職業的普攻、傷害數字、魂晶、升級、HUD、死亡結算與重新開始。
##
## 1. 劍士揮砍：圍一圈怪，確認自動朝最近的怪揮砍、只打一隻（D-09）、畫出光束、跳出傷害數字、打死後掉魂晶。
## 2. 魂晶：在玩家左邊放藍／綠／紅三顆魂晶（情境直接放置，只驗證顯示），走過去讓磁吸拾取，確認升級加成。
## 3. 劍士打到目標等級（TARGET_LEVEL）：開啟自動生成、玩家會受傷，由 KiteBot 操作，時間加速 2 倍（截圖時恢復 1 倍；倍率越高每幀的時間越長，bot 越容易判斷失誤）。
## 4. 死亡：關掉攻擊、放一群怪圍住玩家，先確認玩家頭上跳出紅色受傷數字並截圖，再確認結算面板；點「以魔法師重新開始」，確認局內狀態重置（S1.1-01）。
## 1b. 溢位爆傷（M-51.1）：用除錯加成把劍士的爆擊率拉到 150%，確認每一下都爆擊、爆擊倍率多出 0.5 × 1.5、
##     普攻 tooltip 多一行溢位爆傷，截圖看爆擊數字。
## 5. 魔法師投射物：圍一圈怪，確認投射物飛出、命中、擊殺。
## 5b. 普攻二重詠唱（M-05）與魔力彈同目標衰減（M-51.3）：二重詠唱率拉到 100%、4 發，確認每次出手打兩輪、
##     打同一隻的 8 發合計 2 × 2.95 發的傷害。
## 6. 魔法師打到目標等級（同第 3 步）。
## 第 1、2、5 步關掉玩家受傷（只看畫面），第 3、6 步是完整的戰鬥迴圈。
## 整個情境要 3～4 分鐘，超過預設的 120 秒逾時，請用：
##   .\tools\run_scenario.ps1 combat_basic --autotest-timeout=420

const ARENA_SCENE: String = "res://game/arena/arena.tscn"
const SEED: int = 20261112
## 打到目標等級的步驟用的時間倍率。
const FAST_SCALE: float = 2.0
## 目標等級：與 tests/integration/test_battle_level_up.gd 的 BASIC_ONLY_TARGET_LEVEL 相同（普攻是單體，
## 只靠普攻到不了 Lv.10；這是回歸檢查，不是平衡目標）。
const TARGET_LEVEL: Dictionary[String, int] = {"swordsman": 6, "mage": 6}
## 打到目標等級的遊戲時間上限（秒）。
const LEVEL_TIME_LIMIT: float = 330.0
## 打到目標等級的過程中，第幾秒截一張戰鬥畫面。
const FIGHT_SHOT_AT: float = 40.0
## 截圖存檔會讓接下來的一兩幀特別長，截圖後先等這幾幀。
const SETTLE_FRAMES: int = 3
const RING_COUNT: int = 12
const MELEE_RING_RADIUS: float = 4.5
## 魔法師的圈放在射程邊緣，投射物飛得比較久，截圖時才看得到。
const RANGED_RING_RADIUS: float = 13.0
const WAIT_LIMIT: float = 8.0
const DEATH_SWARM: int = 80
const EPSILON: float = 0.001
const NEWLINE: String = "\n"

var _arena: Arena


func run() -> void:
	Arena.requested_class_id = "swordsman"
	# 這個情境不測升級三選一：升級不停下來選卡。
	Arena.level_up_draft = false
	Arena.run_loot = false
	Arena.run_meat = false
	get_tree().change_scene_to_file(ARENA_SCENE)
	await wait_frames(3)
	if not _load_arena("swordsman"):
		return
	await _swordsman_swing()
	await _crit_overflow()
	await _soul_shards()
	await _level_to_target("03_swordsman_fight", "04_swordsman_target")
	if not await _death_and_restart():
		return
	await _mage_projectiles()
	await _double_cast_volley()
	await _level_to_target("07_mage_fight", "08_mage_target")
	Engine.time_scale = 1.0


# ---- 1. 劍士揮砍 ----


func _swordsman_swing() -> void:
	_quiet(false)
	_spawn_ring(RING_COUNT, MELEE_RING_RADIUS)
	var attack: BasicAttack = _arena.battle.attack
	var waited: float = 0.0
	while attack.attack_count == 0 and waited < WAIT_LIMIT:
		await wait_frames(1)
		waited += get_process_delta_time()
	check(attack.attack_count > 0, "怪進入射程後自動揮砍（%.1f 秒）" % waited)
	check_equal(attack.last_targets.size(), 1, "揮砍只打一個目標（D-09）")
	await wait_frames(1)
	var effects: int = (_arena.get_node("%SkillView") as SkillView).visible_counts()["effects"]
	check(effects > 0, "揮砍畫出朝目標的光束（%d 道）" % effects)
	var numbers: DamageNumberView = _arena.get_node("%DamageNumbers")
	check(numbers.visible_count() > 0, "跳出傷害數字（%d 個）" % numbers.visible_count())
	var target: Vector2 = attack.aim
	check(absf(target.length() - 1.0) < EPSILON, "揮砍方向是單位向量")
	await screenshot("01_swordsman_swing")
	await wait_frames(SETTLE_FRAMES)
	await wait_seconds(3.0)
	var run: RunState = _arena.battle.run
	check(run.kills > 0, "劍士打死怪物（%d 隻）" % run.kills)
	check(float(run.damage_by_source.get("sw_basic", 0.0)) > 0.0, "傷害記在 sw_basic 底下")
	check(_arena.battle.pickups.total_dropped == run.kills, "每打死一隻掉一顆魂晶")


# ---- 1b. 溢位爆傷 ----


func _crit_overflow() -> void:
	_quiet(false)
	var battle: Battle = _arena.battle
	var stats: CharacterStats = battle.stats
	var bonus: float = 1.5 - stats.raw_crit_rate()
	stats.block.add_modifier(Modifier.flat(StatIds.CRIT_BONUS, bonus, "autotest_crit"))
	check(absf(stats.raw_crit_rate() - 1.5) < EPSILON, "面板爆擊率 150%")
	var expected: float = stats.crit_damage() + 0.5 * stats.crit_overflow_ratio
	var plain: float = battle.calculator.roll(battle.attack.scaling, battle.attack.multiplier, -9.0)
	var crit: float = battle.calculator.roll(battle.attack.scaling, battle.attack.multiplier)
	check(battle.calculator.last_crit, "爆擊率超過 100%：必定爆擊")
	check(
		absf(crit / plain - expected) < EPSILON,
		(
			"爆擊倍率 %.3f = %.2f + 0.5 × %.1f"
			% [crit / plain, stats.crit_damage(), stats.crit_overflow_ratio]
		)
	)
	var lines: String = NEWLINE.join(SkillTooltip.basic_lines(battle))
	var overflow_line: String = SkillTooltip.tr_key("UI_TOOLTIP_CRIT_OVERFLOW") % 75.0
	check(lines.contains(overflow_line), "普攻 tooltip 有「%s」" % overflow_line)
	print("[combat_basic] 普攻 tooltip：%s" % lines.replace(NEWLINE, "／"))
	_spawn_ring(RING_COUNT, MELEE_RING_RADIUS)
	# 等第二刀（第一刀的數字剛好還在往上飄）再截，畫面上同時有兩個爆擊數字。
	var hits_before: int = battle.attack.attack_count
	var waited: float = 0.0
	while battle.attack.attack_count < hits_before + 2 and waited < WAIT_LIMIT:
		await wait_frames(1)
		waited += get_process_delta_time()
	check(battle.attack.attack_count >= hits_before + 2, "揮砍了兩刀")
	await wait_frames(4)
	var numbers: DamageNumberView = _arena.get_node("%DamageNumbers")
	check(numbers.visible_count() > 0, "爆擊數字在畫面上（%d 個）" % numbers.visible_count())
	await screenshot("01b_crit_overflow")
	await wait_frames(SETTLE_FRAMES)
	stats.block.remove_by_source("autotest_crit")
	_quiet(false)


# ---- 2. 魂晶與升級 ----


func _soul_shards() -> void:
	_quiet(false)
	var battle: Battle = _arena.battle
	var run: RunState = battle.run
	var player: Vector2 = battle.motor.position
	# 藍（1）、綠（5）、紅（20）各一顆，放在玩家左方磁吸範圍外（右方有長牆）。
	battle.pickups.drop(player + Vector2(-6.0, 0.0), 1.0)
	battle.pickups.drop(player + Vector2(-7.0, 1.5), 5.0)
	battle.pickups.drop(player + Vector2(-7.0, -1.5), 20.0)
	await wait_frames(2)
	var view: PickupView = _arena.get_node("%Pickups")
	for tier: int in 3:
		check_equal(view.visible_count(tier), 1, "第 %d 階魂晶畫出一顆" % tier)
	await screenshot("02_soul_shards")
	await wait_frames(SETTLE_FRAMES)
	var level_before: int = run.level
	var collected_before: int = battle.pickups.total_collected
	await press_action(&"move_left")
	var waited: float = 0.0
	while battle.pickups.count > 0 and waited < WAIT_LIMIT:
		await wait_frames(1)
		waited += get_process_delta_time()
	await release_action(&"move_left")
	check_equal(battle.pickups.total_collected - collected_before, 3, "三顆魂晶都被拾取")
	check(run.level > level_before, "拾取 26 點經驗後升級（Lv.%d → Lv.%d）" % [level_before, run.level])
	check(
		(
			absf(run.max_hp - run.base_max_hp * run.hp_multiplier_at(run.level)) < EPSILON
			and run.max_hp > run.base_max_hp
		),
		"最大 HP 套用本局等級加成（%.2f）" % run.max_hp
	)
	check(run.damage_multiplier() > 1.0, "傷害倍率套用本局等級加成（%.2f）" % run.damage_multiplier())
	await wait_frames(2)
	check_equal(_arena.hud.level_label.text, "Lv.%d" % run.level, "HUD 顯示目前等級")
	await screenshot("03_shards_collected")
	await wait_frames(SETTLE_FRAMES)


# ---- 3、6. 打到目標等級 ----


func _level_to_target(fight_shot: String, done_shot: String) -> void:
	var battle: Battle = _arena.battle
	var run: RunState = battle.run
	battle.combat_enabled = true
	battle.player_damage_enabled = true
	battle.spawner.enabled = true
	_arena.autopilot = KiteBot.new()
	var start: float = run.elapsed
	var shot_taken: bool = false
	var target: int = TARGET_LEVEL.get(_arena.class_id, 8)
	Engine.time_scale = FAST_SCALE
	while run.level < target and not battle.is_over() and run.elapsed - start < LEVEL_TIME_LIMIT:
		await wait_frames(1)
		if not shot_taken and run.elapsed - start >= FIGHT_SHOT_AT:
			shot_taken = true
			await _shot(fight_shot)
	Engine.time_scale = 1.0
	_arena.autopilot = null
	var label: String = "%s 由 Lv.1 開局" % _arena.class_id
	check(not battle.is_over(), "%s：打到 Lv.%d 前沒有死亡" % [label, target])
	check(
		run.level >= target,
		"%s：打到 Lv.%d（%.0f 秒內達到 Lv.%d）" % [label, target, run.elapsed - start, run.level]
	)
	check(shot_taken, "%s：有截到戰鬥畫面" % label)
	print(
		(
			"[combat_basic] %s：Lv.%d、本段 %.0f 秒、擊殺 %d、HP %.0f／%.0f、場上 %d 隻、魂晶 %d、投射物 %d"
			% [
				_arena.class_id,
				run.level,
				run.elapsed - start,
				run.kills,
				run.hp,
				run.max_hp,
				battle.enemies.count,
				battle.pickups.count,
				battle.projectiles.count
			]
		)
	)
	# 停下生成與戰鬥，讓截圖時畫面穩定。
	battle.spawner.enabled = false
	await wait_frames(2)
	check_equal(_arena.hud.level_label.text, "Lv.%d" % run.level, "HUD 顯示 Lv.%d" % run.level)
	await screenshot(done_shot)
	await wait_frames(SETTLE_FRAMES)


# ---- 4. 死亡與重新開始 ----


func _death_and_restart() -> bool:
	var battle: Battle = _arena.battle
	battle.combat_enabled = false
	battle.player_damage_enabled = true
	battle.spawner.enabled = false
	battle.spawner.spawn_batch(DEATH_SWARM, _arena.view_frame())
	await _player_hit_number()
	Engine.time_scale = FAST_SCALE
	var waited: float = 0.0
	while not battle.is_over() and waited < 120.0:
		await wait_frames(1)
		waited += get_process_delta_time()
	Engine.time_scale = 1.0
	if not check(battle.is_over(), "被包圍後死亡"):
		return false
	await wait_frames(3)
	var hud: BattleHud = _arena.hud
	check(hud.result_panel.visible, "顯示結算面板")
	var text: String = hud.result_label.text
	check(text.contains("Lv.%d" % battle.run.level), "結算顯示本局等級：%s" % text.replace("\n", "／"))
	check(text.contains(str(battle.run.kills)), "結算顯示擊殺數")
	await screenshot("05_result")
	await wait_frames(SETTLE_FRAMES)
	var button: Button = hud.restart_buttons[1]
	await click(button.get_global_rect().get_center())
	await wait_frames(4)
	if not _load_arena("mage"):
		return false
	var run: RunState = _arena.battle.run
	check_equal(run.level, 1, "重新開始後本局等級回到 Lv.1（S1.1-01）")
	check_equal(run.kills, 0, "擊殺數歸零")
	check(run.elapsed < 1.0, "計時從頭開始")
	check_equal(_arena.battle.pickups.count, 0, "魂晶清空")
	check(not _arena.hud.result_panel.visible, "結算面板關閉")
	return true


## 正常速度等到玩家第一次受傷，確認紅色受傷數字顯示在玩家頭上，在合併時間內截圖。
func _player_hit_number() -> void:
	var battle: Battle = _arena.battle
	var numbers: DamageNumberView = _arena.get_node("%DamageNumbers")
	# 清掉前一段（bot 打怪）還在顯示的數字，確認看到的是這一步新跳出的受傷數字。
	battle.damage_numbers.clear()
	# 畫面上的數字（DamageNumberView）下一幀才同步；不等這一幀，前一段留下的紅色數字會讓迴圈
	# 馬上結束（出現過「0 下」）。這一幀裡的受傷也要算進去。
	await wait_frames(1)
	# 受傷是否真的發生：累計等待期間每一步的 step_hits_taken（直接比 HP 會被自然回復補回來，
	# HP 接近上限時 1 點傷害在下一幀就回滿）。
	var hits_taken: int = battle.step_hits_taken
	var waited: float = 0.0
	while (
		numbers.visible_count_of(DamageNumberManager.KIND_PLAYER_HIT) == 0
		and not battle.is_over()
		and waited < WAIT_LIMIT * 4.0
	):
		await wait_frames(1)
		hits_taken += battle.step_hits_taken
		waited += get_process_delta_time()
	var shown: int = numbers.visible_count_of(DamageNumberManager.KIND_PLAYER_HIT)
	check(shown > 0, "玩家受傷時頭上跳出紅色數字（%d 個，%.1f 秒）" % [shown, waited])
	check(hits_taken > 0, "受傷數字出現前確實被打到（%d 下）" % hits_taken)
	await screenshot("04b_player_hit")
	await wait_frames(SETTLE_FRAMES)


# ---- 5. 魔法師投射物 ----


func _mage_projectiles() -> void:
	_quiet(false)
	_spawn_ring(RING_COUNT, RANGED_RING_RADIUS)
	var projectiles: ProjectileManager = _arena.battle.projectiles
	var waited: float = 0.0
	while projectiles.count == 0 and waited < WAIT_LIMIT:
		await wait_frames(1)
		waited += get_process_delta_time()
	check(projectiles.count > 0, "魔法師自動發射投射物（場上 %d 顆）" % projectiles.count)
	var view: ProjectileView = _arena.get_node("%Projectiles")
	await wait_frames(1)
	check_equal(view.multimesh.visible_instance_count, projectiles.count, "投射物的 MultiMesh 實例數一致")
	await screenshot("06_mage_projectiles")
	await wait_frames(SETTLE_FRAMES)
	await wait_seconds(3.0)
	var run: RunState = _arena.battle.run
	check(projectiles.total_hits > 0, "投射物命中（%d 次）" % projectiles.total_hits)
	check(run.kills > 0, "魔法師打死怪物（%d 隻）" % run.kills)
	check(float(run.damage_by_source.get("mg_basic", 0.0)) > 0.0, "傷害記在 mg_basic 底下")


# ---- 5b. 普攻二重詠唱與同目標衰減 ----


func _double_cast_volley() -> void:
	_quiet(false)
	var battle: Battle = _arena.battle
	var attack: BasicAttack = battle.attack
	battle.stats.block.add_modifier(Modifier.flat(StatIds.DOUBLE_CAST_BONUS, 1.0, "autotest_dc"))
	# 不爆擊，傷害才好比。
	battle.stats.block.add_modifier(Modifier.flat(StatIds.CRIT_BONUS, -9.0, "autotest_dc"))
	var affixes: Dictionary[String, float] = attack.affixes.duplicate()
	attack.affixes[SkillInstance.AFFIX_PROJECTILES] = 3.0
	check_equal(attack.count(), 4, "4 發")
	var lines: String = NEWLINE.join(SkillTooltip.basic_lines(battle))
	var falloff_line: String = SkillTooltip.tr_key("UI_TOOLTIP_SAME_TARGET") % 65.0
	check(lines.contains(falloff_line), "魔力彈 tooltip 有「%s」" % falloff_line)
	var dc_line: String = SkillTooltip.tr_key("UI_TOOLTIP_DOUBLE_CAST") % 100.0
	check(lines.contains(dc_line), "普攻 tooltip 有「%s」" % dc_line)
	print("[combat_basic] 魔力彈 tooltip：%s" % lines.replace(NEWLINE, "／"))
	var enemies: EnemyManager = battle.enemies
	var target: int = enemies.spawn(
		enemies.type_index_of("mob_test_brute"), battle.motor.position + Vector2(7.0, 0.0)
	)
	enemies.hp[target] = 1.0e7
	var uid: int = enemies.uids[target]
	var per_shot: float = battle.calculator.roll(attack.scaling, attack.multiplier, -9.0)
	var casts_before: int = attack.double_cast_count
	var attacks_before: int = attack.attack_count
	var waited: float = 0.0
	while attack.attack_count == attacks_before and waited < WAIT_LIMIT:
		await wait_frames(1)
		waited += get_process_delta_time()
	attack.cooldown = 999.0
	check_equal(attack.double_cast_count - casts_before, 1, "一次出手觸發一次二重詠唱")
	check_equal(battle.projectiles.count, 8, "兩輪共 8 發")
	await wait_seconds(0.25)
	await screenshot("06b_double_cast_volley")
	await wait_seconds(1.5)
	var index: int = enemies.index_of_uid(uid)
	var dealt: float = 1.0e7 - enemies.hp[index]
	check(
		absf(dealt / per_shot - 2.0 * 2.95) < 0.01,
		"同一隻挨 8 發 = %.3f 發的傷害（應為 2 × 2.95）" % (dealt / per_shot)
	)
	battle.stats.block.remove_by_source("autotest_dc")
	attack.affixes = affixes
	attack.cooldown = 0.0
	_quiet(false)


# ---- 共用 ----


func _load_arena(expected_class: String) -> bool:
	_arena = get_tree().current_scene as Arena
	if not check(_arena != null, "已載入灰盒地圖"):
		return false
	check_equal(_arena.class_id, expected_class, "職業")
	_arena.rng.seed = SEED
	_arena.battle.reseed_combat()
	return true


## 清掉場上的怪、魂晶、投射物並停止生成；player_damage：玩家是否受傷。
func _quiet(player_damage: bool) -> void:
	var battle: Battle = _arena.battle
	battle.spawner.enabled = false
	battle.player_damage_enabled = player_damage
	battle.combat_enabled = true
	battle.enemies.clear()
	battle.pickups.clear()
	battle.projectiles.clear()


## 在玩家周圍等距放 amount 隻怪（每 4 隻有 1 隻慢而硬，其餘為標準）。
func _spawn_ring(amount: int, radius: float) -> void:
	var enemies: EnemyManager = _arena.battle.enemies
	var center: Vector2 = _arena.battle.motor.position
	var brute: int = enemies.type_index_of("mob_test_brute")
	var grunt: int = enemies.type_index_of("mob_test_grunt")
	for k: int in amount:
		var angle: float = TAU * float(k) / float(amount)
		enemies.spawn(brute if k % 4 == 0 else grunt, center + Vector2.from_angle(angle) * radius)


## 截圖時恢復正常速度，截完再恢復原本的倍率。
func _shot(step: String) -> void:
	var scale: float = Engine.time_scale
	Engine.time_scale = 1.0
	await screenshot(step)
	await wait_frames(SETTLE_FRAMES)
	Engine.time_scale = scale
