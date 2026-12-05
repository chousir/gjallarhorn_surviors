extends AutoTestScenario
## element_numbers：屬性相剋的傷害數字（SX-38，03-formulas.md 第 26 節）。灰燼原野、魔法師只帶冰霜新星
## （水屬性），身邊放暈眩的焦骨獵犬（火：弱點 ×1.5）、焦翅渡鴉（風：被剋 ×0.5）、灰泥爬行者（地：×1），
## 等三種數字（弱點、被剋、一般）同時在畫面上就截圖，並檢查各自受到的傷害的大小順序。

const ARENA_SCENE: String = "res://game/arena/arena.tscn"
const SEED: int = 20261204
const SKILL: String = "mg_frost_nova"
## [怪物 ID, 相對玩家的位置]
const TARGETS: Array[Array] = [
	["mob_cinder_hound", Vector2(1.6, 0.0)],
	["mob_cinder_hound", Vector2(1.2, 1.2)],
	["mob_raven", Vector2(-1.6, 0.0)],
	["mob_raven", Vector2(-1.2, -1.2)],
	["mob_mud_crawler", Vector2(0.0, 1.7)],
]
const WAIT_LIMIT: float = 8.0
const TARGET_HP: float = 1.0e7
const NO_BASIC_COOLDOWN: float = 999.0

var _arena: Arena
var _battle: Battle


func run() -> void:
	Arena.requested_class_id = "mage"
	Arena.map_override = "map_ashen_marches"
	Arena.level_up_draft = false
	Arena.run_loot = false
	Arena.run_meat = false
	get_tree().change_scene_to_file(ARENA_SCENE)
	await wait_frames(3)
	_arena = get_tree().current_scene as Arena
	if not check(_arena != null, "已載入遠征場景"):
		return
	_battle = _arena.battle
	_arena.rng.seed = SEED
	_battle.reseed_combat()
	_battle.spawner.enabled = false
	_arena.debug_panel.set_invincible(true)
	_battle.enemies.clear()
	_battle.attack.multiplier = 0.0
	_battle.attack.cooldown = NO_BASIC_COOLDOWN
	check(_arena.debug_panel.learn(SKILL), "學會冰霜新星")
	var indices: Dictionary[String, Array] = {}
	for target: Array in TARGETS:
		var id: String = target[0]
		var kind: int = _battle.enemies.type_index_of(id)
		if not check(kind >= 0, "%s 在這張地圖" % id):
			return
		var index: int = _battle.enemies.spawn(
			kind, _battle.motor.position + (target[1] as Vector2)
		)
		_battle.enemies.statuses.apply_stun(index, kind, 999.0)
		_battle.enemies.hp[index] = TARGET_HP
		if not indices.has(id):
			indices[id] = []
		indices[id].append(index)
	var numbers: DamageNumberView = _arena.get_node("%DamageNumbers")
	var waited: float = 0.0
	while waited < WAIT_LIMIT:
		await wait_frames(1)
		waited += get_process_delta_time()
		if (
			numbers.visible_count_of(DamageNumberManager.KIND_WEAK) > 0
			and numbers.visible_count_of(DamageNumberManager.KIND_RESISTED) > 0
			and numbers.visible_count_of(DamageNumberManager.KIND_NORMAL) > 0
		):
			break
	check(numbers.visible_count_of(DamageNumberManager.KIND_WEAK) > 0, "有弱點的數字")
	check(numbers.visible_count_of(DamageNumberManager.KIND_RESISTED) > 0, "有被剋的數字")
	check(numbers.visible_count_of(DamageNumberManager.KIND_NORMAL) > 0, "有一般的數字")
	await screenshot("01_affinity_numbers")
	_check_ratios(indices)


## 每種怪平均每隻受到的傷害：火（×1.5）> 地（×1）> 風（×0.5）。
func _check_ratios(indices: Dictionary[String, Array]) -> void:
	var average: Dictionary[String, float] = {}
	for id: String in indices:
		var lost: float = 0.0
		for index: int in indices[id]:
			lost += TARGET_HP - _battle.enemies.hp[index]
		average[id] = lost / float(indices[id].size())
	print("[element_numbers] 平均受傷 %s" % average)
	check(average["mob_cinder_hound"] > average["mob_mud_crawler"], "焦骨獵犬（火）受的傷比灰泥爬行者（地）多")
	check(average["mob_raven"] < average["mob_mud_crawler"], "渡鴉（風）受的傷比灰泥爬行者（地）少")
