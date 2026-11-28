extends AutoTestScenario
## hud_stats：技能列（SV-04）、傷害統計面板（S1.4-02）、技能 tooltip（SV-05）。
## 劍士裝上 4 個技能，在一圈怪裡打一陣子；按 K 開傷害統計（截圖），檢查每個造成傷害的技能都在面板上、
## 合計等於本局累計；滑鼠移到狂擊的格子上看 tooltip（截圖），檢查每擊傷害等於公式；按右上角的按鈕關掉面板。

const ARENA_SCENE: String = "res://game/arena/arena.tscn"
const SEED: int = 20261118
const SKILLS: PackedStringArray = ["sw_bash", "sw_flame_burst", "sw_sword_wave", "sw_endure"]
const FIGHT_SECONDS: float = 6.0
const SETTLE_FRAMES: int = 3

var _arena: Arena
var _battle: Battle


func run() -> void:
	Arena.requested_class_id = "swordsman"
	# 這個情境不測升級三選一：升級不停下來選卡。
	Arena.level_up_draft = false
	Arena.run_loot = false
	Arena.run_meat = false
	get_tree().change_scene_to_file(ARENA_SCENE)
	await wait_frames(3)
	_arena = get_tree().current_scene as Arena
	if not check(_arena != null, "已載入灰盒地圖"):
		return
	_battle = _arena.battle
	_arena.rng.seed = SEED
	_battle.reseed_combat()
	_battle.spawner.enabled = false
	var panel: DebugPanel = _arena.debug_panel
	panel.set_invincible(true)
	for skill_id: String in SKILLS:
		panel.learn(skill_id)
	panel.spawn("mob_test_brute", 16)
	await wait_seconds(FIGHT_SECONDS)
	await _stats_panel()
	await _tooltip()
	await _close_with_button()


func _stats_panel() -> void:
	var hud: BattleHud = _arena.hud
	check(not hud.stats_panel.visible, "傷害統計預設關閉")
	await tap_action(&"toggle_damage_stats")
	check(hud.stats_panel.visible, "按 K 打開")
	hud.stats_panel.refresh()
	var text: String = hud.stats_panel.body.text
	for skill_id: String in _battle.run.damage_by_source:
		if float(_battle.run.damage_by_source[skill_id]) <= 0.0:
			continue
		var name: String = tr("SKILL_%s_NAME" % skill_id.to_upper())
		check(text.contains(name), "面板列出 %s（%s）" % [name, skill_id])
	var sum: float = DamageReport.total(_battle.run.damage_by_source)
	check(text.contains("%.0f" % sum), "合計 %.0f 等於本局累計" % sum)
	await wait_frames(2)
	await screenshot("01_stats_panel")
	await wait_frames(SETTLE_FRAMES)


func _tooltip() -> void:
	var bar: SkillBarHud = _arena.hud.skill_bar
	var bash_slot: Control = bar.slots[
		1 + _battle.skills.skills.find(_battle.skills.get_skill("sw_bash"))
	]
	# 狂擊先拿 30 點冷卻點數，tooltip 的冷卻寫實際秒數與總縮短比例。現行資料的點數併入急速；
	# 舊設定（card_points = separate）是獨立的縮減曲線，上限 25%。
	var bash: SkillInstance = _battle.skills.get_skill("sw_bash")
	bash.add_affix(SkillInstance.AFFIX_COOLDOWN, 30.0)
	# 射程 +133%：現行資料過射程曲線（hyperbolic，上限 +200%）→ +80%，tooltip 寫曲線前後。
	bash.add_affix(SkillInstance.AFFIX_RANGE, 1.33)
	await move_mouse(bash_slot.get_global_rect().get_center())
	await wait_frames(3)
	check(bar.tooltip.visible, "滑鼠停在狂擊上顯示 tooltip")
	var cooldown_text: String = SkillTooltip.cooldown_line(
		bash.cooldown(_battle.stats), bash.base_cooldown()
	)
	check(
		bar.tooltip_label.text.contains(cooldown_text), "tooltip 的冷卻含 30 點冷卻縮減（%s）" % cooldown_text
	)
	var stats: CharacterStats = _battle.stats
	if stats.scales.pools_cooldown_points:
		var pooled: float = bash.base_cooldown() / (1.0 + (stats.haste() + 30.0) / 100.0)
		check(
			absf(bash.cooldown(stats) - pooled) < 0.0001,
			"冷卻點數併入急速：基礎 × 1 / (1 + (急速 + 30) / 100) = %.2f" % pooled
		)
		var pool_line: String = (
			tr("UI_TOOLTIP_HASTE_POOL")
			% [
				SkillTooltip.points_text(stats.haste()),
				"30",
				SkillTooltip.points_text(stats.haste() + 30.0)
			]
		)
		check(bar.tooltip_label.text.contains(pool_line), "tooltip 寫急速合計（%s）" % pool_line)
	else:
		check(bash.cooldown(stats) > bash.base_cooldown() * 0.75 * 0.9, "冷卻縮減點數不超過 25%%（急速另計）")
	var range_curved: float = bash.scales.attack_range(1.33)
	var range_line: String = (
		tr("UI_TOOLTIP_RANGE_CURVED") % [133.0, range_curved * 100.0]
		if absf(range_curved - 1.33) >= 0.0005
		else tr("UI_TOOLTIP_RANGE") % 133.0
	)
	check(bar.tooltip_label.text.contains(range_line), "tooltip 寫射程加成（%s）" % range_line)
	var per_hit: float = SkillTooltip.per_hit(_battle, bash.scaling(), bash.multiplier())
	check(
		bar.tooltip_label.text.contains(tr("UI_TOOLTIP_PER_HIT") % per_hit),
		"tooltip 的每擊傷害 = ATK × 2.2 × 本局等級倍率（%.0f）" % per_hit
	)
	check(bar.tooltip_label.text.contains(tr("UI_TOOLTIP_CRIT").split("%")[0]), "tooltip 列出爆擊率")
	await screenshot("02_tooltip")
	await wait_frames(SETTLE_FRAMES)
	await move_mouse(Vector2(960.0, 300.0))
	await wait_frames(2)
	check(not bar.tooltip.visible, "滑鼠移開後 tooltip 消失")


func _close_with_button() -> void:
	var hud: BattleHud = _arena.hud
	await click(hud.stats_button.get_global_rect().get_center())
	await wait_frames(2)
	check(not hud.stats_panel.visible, "按右上角的按鈕關掉面板")
