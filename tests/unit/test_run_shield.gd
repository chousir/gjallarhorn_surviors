extends GutTest
## 通用護盾（03-formulas.md 第 14.2 節）：RunState.shield 先於 HP 吸收傷害（RunState.absorb），
## 換神祇、拿掉神祇都不清掉護盾；HUD 的增益列與頭像框在有護盾時顯示。
## 目前沒有來源（馬格尼已刪，M-08），測試直接設定 shield。

const GearFixture: GDScript = preload("res://tests/unit/gear_fixture.gd")

const EPSILON: float = 0.001
const DELTA: float = 1.0 / 60.0
const VIEW: Rect2 = Rect2(-24.0, -14.0, 48.0, 28.0)
const SWORDSMAN: Dictionary = {
	"id": "swordsman",
	"attack_type": "melee",
	"default_weapon": "one_hand_sword",
	"default_shield": false,
	"base_hp": 1000.0,
	"hp_per_base_level": 0.0,
	"base_armor": 0.0,
	"default_attributes": {"str": 0, "agi": 0, "vit": 0, "int": 0, "dex": 0, "luk": 0},
	"test_weapon": {"equipment_atk": 40.0},
	"basic_attack": "sw_basic",
}
const OPEN_MAP: Dictionary = {
	"bounds": {"min": [-40.0, -40.0], "max": [40.0, 40.0]},
	"cell_size": 1.0,
	"spawn": [0.0, 0.0],
	"obstacles": [],
}

var _battle: Battle


func before_each() -> void:
	_battle = Battle.new(
		ArenaMap.from_layout(OPEN_MAP),
		SWORDSMAN,
		GameData.map_monsters("map_test_arena"),
		GameData.balance,
		Rng.new(17),
		GameData.skills
	)
	GearFixture.equip(_battle.stats, SWORDSMAN)
	_battle.spawner.enabled = false
	_battle.god_table = GameData.gods
	_battle.attack.multiplier = 0.0
	_battle.attack.cooldown = 999.0
	_battle.stats.block.add_modifier(Modifier.flat(StatIds.EVASION_BONUS, -10.0, "test"))


func test_absorb_takes_shield_first() -> void:
	var run: RunState = _battle.run
	assert_almost_eq(run.absorb(20.0), 20.0, EPSILON, "沒有護盾時原樣回傳")
	run.shield = 30.0
	assert_almost_eq(run.absorb(20.0), 0.0, EPSILON, "全部被吸收")
	assert_almost_eq(run.shield, 10.0, EPSILON)
	assert_almost_eq(run.absorb(25.0), 15.0, EPSILON, "吸收剩下的 10，其餘扣 HP")
	assert_almost_eq(run.shield, 0.0, EPSILON)
	run.shield = 5.0
	assert_almost_eq(run.absorb(0.0), 0.0, EPSILON, "0 傷害不動護盾")
	assert_almost_eq(run.shield, 5.0, EPSILON)


## 怪物的接觸傷害先扣護盾：護盾夠厚時 HP 不變。
func test_contact_damage_hits_shield_before_hp() -> void:
	_battle.run.shield = 100000.0
	var type: int = _battle.enemies.type_index_of("mob_test_grunt")
	_battle.enemies.type_speed[type] = 0.0
	var index: int = _battle.enemies.spawn(type, Vector2(1.0, 0.0))
	_battle.enemies.hp[index] = 100000.0
	var taken: int = 0
	for k: int in roundi(3.0 / DELTA):
		_battle.step(DELTA, ViewFrame.from_rect(VIEW))
		taken += _battle.step_hits_taken
	assert_gt(taken, 0, "有被打到")
	assert_lt(_battle.run.shield, 100000.0, "護盾被扣")
	assert_almost_eq(_battle.run.hp, _battle.run.max_hp, EPSILON, "HP 不變")


## 換神祇、拿掉全部神祇都不清掉護盾（之前只有馬格尼的護盾會跟著神祇消失）。
func test_god_changes_keep_shield() -> void:
	_battle.learn_skill(GameData.get_skill("sw_bash"))
	_battle.learn_skill(GameData.get_skill("sw_shield_slam"))
	assert_true(_battle.add_god("god_vidar"), "取得維達")
	_battle.run.shield = 50.0
	assert_true(_battle.add_god("god_tyr"), "換成提爾")
	assert_almost_eq(_battle.run.shield, 50.0, EPSILON, "換神祇後護盾還在")
	GodSlot.clear(_battle)
	assert_null(_battle.god, "神祇拿掉了")
	assert_almost_eq(_battle.run.shield, 50.0, EPSILON, "拿掉神祇後護盾還在")


func test_hud_shows_shield_only_when_positive() -> void:
	var frame: PlayerFrameHud = PlayerFrameHud.new()
	add_child_autofree(frame)
	frame.setup("swordsman", SWORDSMAN)
	frame.refresh(_battle)
	assert_false(frame.shield_bar.visible, "沒有護盾：不顯示護盾條")
	assert_false(_has_shield_entry(), "沒有護盾：增益列沒有護盾")
	_battle.run.shield = 42.4
	frame.refresh(_battle)
	assert_true(frame.shield_bar.visible, "有護盾：顯示護盾條")
	assert_almost_eq(frame.shield_bar.value, 42.4, EPSILON)
	assert_true(_has_shield_entry(), "有護盾：增益列有護盾")
	for entry: Dictionary in BuffBarHud.entries(_battle):
		if entry[BuffBarHud.KEY_NAME] == SkillTooltip.tr_key("UI_BUFF_SHIELD"):
			assert_eq(entry[BuffBarHud.KEY_BADGE], "43", "角標是無條件進位的護盾量")


func _has_shield_entry() -> bool:
	for entry: Dictionary in BuffBarHud.entries(_battle):
		if entry[BuffBarHud.KEY_NAME] == SkillTooltip.tr_key("UI_BUFF_SHIELD"):
			return true
	return false
