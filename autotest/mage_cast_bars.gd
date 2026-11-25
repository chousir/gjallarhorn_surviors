extends AutoTestScenario
## mage_cast_bars：魔法師頭上的施法條（SX-21）。玩家無敵、不生成怪、普攻停用；同時學會四個有詠唱的
## 技能，在左方放一群慢而硬的怪，四招同一步開始詠唱。同時有三條以上、再過一下時暫停截圖，檢查條數、順序照
## 技能欄、每條都在頭上而且在畫面內；放完以後條會消失。最後換成劍士，確認劍士預設沒有施法條。

const ARENA_SCENE: String = "res://game/arena/arena.tscn"
const SEED: int = 20261126
const SKILLS: PackedStringArray = ["mg_fire_bolt", "mg_fire_wall", "mg_blizzard", "mg_thunderstorm"]
const TARGET_OFFSETS: Array[Vector2] = [
	Vector2(-6.0, 0.0), Vector2(-6.8, 1.2), Vector2(-6.8, -1.2), Vector2(-7.6, 0.0)
]
const WANTED_BARS: int = 3
## 四招同時開始詠唱後再等一下才截圖（讓各條的進度不同；最短的詠唱還沒放完）。
const SHOT_DELAY: float = 0.3
const WAIT_LIMIT: float = 6.0
const NO_BASIC_COOLDOWN: float = 999.0

var _arena: Arena
var _battle: Battle


func run() -> void:
	Arena.requested_class_id = "mage"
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
	_arena.debug_panel.set_invincible(true)
	_battle.attack.multiplier = 0.0
	_battle.attack.cooldown = NO_BASIC_COOLDOWN
	var bars: CastBarHud = _arena.hud.cast_bars
	if not check(bars != null, "魔法師有施法條"):
		return
	await _many_bars(bars)
	await _bars_clear(bars)
	await _hidden_after_the_run(bars)
	await _swordsman_has_none()


func _many_bars(bars: CastBarHud) -> void:
	_battle.enemies.clear()
	var brute: int = _battle.enemies.type_index_of("mob_test_brute")
	for offset: Vector2 in TARGET_OFFSETS:
		_battle.enemies.spawn(brute, _battle.motor.position + offset)
	for skill_id: String in SKILLS:
		check(_arena.debug_panel.learn(skill_id), "%s：學會" % skill_id)
	var most: int = 0
	var waited: float = 0.0
	while waited < WAIT_LIMIT and bars.bars.size() < WANTED_BARS:
		await wait_frames(1)
		waited += get_process_delta_time()
		most = maxi(most, bars.bars.size())
	var settle: float = 0.0
	while settle < SHOT_DELAY and bars.bars.size() >= WANTED_BARS:
		await wait_frames(1)
		settle += get_process_delta_time()
	most = maxi(most, bars.bars.size())
	check(most >= WANTED_BARS, "同時有 %d 條以上（最多 %d 條）" % [WANTED_BARS, most])
	Engine.time_scale = 0.0
	await wait_frames(2)
	check(bars.bars.size() >= WANTED_BARS, "截圖時有 %d 條" % bars.bars.size())
	check(float(bars.bars[0][1]) > 0.0, "第一條已經有進度")
	_check_layout(bars)
	await screenshot("01_cast_bars")
	Engine.time_scale = 1.0


func _check_layout(bars: CastBarHud) -> void:
	var order: PackedStringArray = []
	for skill: SkillInstance in _battle.skills.skills:
		order.append(skill.id)
	var last_slot: int = -1
	var last_bottom: float = -INF
	var screen: Rect2 = Rect2(Vector2.ZERO, bars.size)
	var feet: Vector2 = _arena.hud.foot_hp.bar_rect.position
	for bar: Array in bars.bars:
		var slot: int = order.find(str(bar[0]))
		check(slot > last_slot, "%s：照技能欄順序（第 %d 格）" % [bar[0], slot + 1])
		last_slot = slot
		var rect: Rect2 = bar[2]
		check(rect.position.y > last_bottom, "%s：由上而下排" % bar[0])
		last_bottom = rect.end.y
		check(screen.encloses(rect), "%s：在畫面內" % bar[0])
		check(rect.end.y < feet.y, "%s：在腳下 HP 條的上方" % bar[0])
		var progress: float = bar[1]
		check(progress >= 0.0 and progress <= 1.0, "%s：進度 %.2f" % [bar[0], progress])


func _bars_clear(bars: CastBarHud) -> void:
	for skill: SkillInstance in _battle.skills.skills.duplicate():
		_battle.skills.remove_skill(_battle, skill.id)
	await wait_frames(3)
	check(bars.bars.is_empty(), "沒有技能在詠唱時沒有施法條")
	await screenshot("02_no_bars")


## 戰鬥結束（陣亡）後不畫：詠唱到一半時結束戰鬥，條要消失、不報錯。
func _hidden_after_the_run(bars: CastBarHud) -> void:
	_arena.debug_panel.set_invincible(false)
	_battle.enemies.clear()
	var brute: int = _battle.enemies.type_index_of("mob_test_brute")
	_battle.enemies.spawn(brute, _battle.motor.position + TARGET_OFFSETS[0])
	check(_arena.debug_panel.learn(SKILLS[3]), "%s：再學一次" % SKILLS[3])
	var waited: float = 0.0
	while waited < WAIT_LIMIT and bars.bars.is_empty():
		await wait_frames(1)
		waited += get_process_delta_time()
	check(not bars.bars.is_empty(), "結束前正在詠唱")
	_battle.run.hp = 0.0
	await wait_frames(3)
	check(_battle.is_over(), "戰鬥結束")
	check(bars.bars.is_empty(), "戰鬥結束後沒有施法條")


func _swordsman_has_none() -> void:
	Arena.requested_class_id = "swordsman"
	get_tree().change_scene_to_file(ARENA_SCENE)
	await wait_frames(3)
	var arena: Arena = get_tree().current_scene as Arena
	if not check(arena != null, "換成劍士"):
		return
	check(arena.hud.cast_bars == null, "劍士預設沒有施法條（職業資料 cast_bars）")
