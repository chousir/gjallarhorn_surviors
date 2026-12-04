extends GutTest
## 屬性相剋（SX-38，03-formulas.md 第 26 節）在每一條傷害路徑上都生效：投射物、持續傷害、火牆、
## 連鎖、神祇衍生的傷害、普攻；打到弱點 ×1.5、被剋 ×0.5，衍生的傷害不重複乘。
## 讀現行資料（相剋表照現行的）。假人是同一隻測試怪、只改屬性，
## 所以同一個種子下兩局的傷害只差相剋倍率。

const GearFixture: GDScript = preload("res://tests/unit/gear_fixture.gd")

const EPSILON: float = 0.001
const DELTA: float = 1.0 / 60.0
const VIEW: Rect2 = Rect2(-24.0, -14.0, 48.0, 28.0)
const BODY: String = "mob_test_brute"
const MAGE: Dictionary = {
	"id": "mage",
	"attack_type": "ranged",
	"default_weapon": "staff",
	"default_shield": false,
	"base_hp": 60.0,
	"hp_per_base_level": 0.0,
	"base_armor": 0.0,
	"default_attributes": {"str": 0, "agi": 0, "vit": 0, "int": 0, "dex": 0, "luk": 0},
	"test_weapon": {"equipment_matk": 40.0},
	"basic_attack": "mg_basic",
}
const OPEN_MAP: Dictionary = {
	"bounds": {"min": [-40.0, -40.0], "max": [40.0, 40.0]},
	"cell_size": 1.0,
	"spawn": [0.0, 0.0],
	"obstacles": [],
}

var _battle: Battle


## 開一局，場上的怪物種類只有一種：測試重兵改成 element 屬性。
func _setup(element: String) -> void:
	var body: Dictionary = {}
	for monster: Dictionary in GameData.monsters:
		if str(monster.get("id", "")) == BODY:
			body = monster.duplicate(true)
	body["element"] = element
	var roster: Array[Dictionary] = [body]
	_battle = Battle.new(
		ArenaMap.from_layout(OPEN_MAP), MAGE, roster, GameData.balance, Rng.new(9), GameData.skills
	)
	GearFixture.equip(_battle.stats, MAGE)
	_battle.god_table = GameData.gods
	_battle.spawner.enabled = false
	_battle.player_damage_enabled = false


func _silence_basic() -> void:
	_battle.attack.multiplier = 0.0
	_battle.attack.cooldown = 999.0


## 不會走動、HP 很多的假人。
func _dummy(at: Vector2) -> int:
	var index: int = _battle.enemies.spawn(0, at)
	_battle.enemies.statuses.apply_stun(index, 0, 999.0)
	_battle.enemies.hp[index] = 1.0e7
	_battle.enemies.grid.rebuild(_battle.enemies.positions, _battle.enemies.count)
	return index


func _run(seconds: float) -> void:
	for k: int in roundi(seconds / DELTA):
		_battle.step(DELTA, ViewFrame.from_rect(VIEW))


func _damage_of(source: String) -> float:
	return float(_battle.run.damage_by_source.get(source, 0.0))


## 學 skill_id（普攻關掉）、在 at 放一個 element 屬性的假人，跑 seconds 秒，回傳 skill_id 的累計傷害。
func _skill_damage(element: String, skill_id: String, at: Vector2, seconds: float) -> float:
	_setup(element)
	_silence_basic()
	_battle.learn_skill(GameData.get_skill(skill_id))
	_dummy(at)
	_run(seconds)
	return _damage_of(skill_id)


func test_chart_is_loaded() -> void:
	_setup("earth")
	var types: int = _battle.roster.size()
	assert_eq(_battle.hits.type_count, types, "種類數（含菁英版）")
	assert_eq(_battle.hits.type_multipliers.size(), ElementIds.COUNT * types, "攻擊屬性 × 種類")
	var slot: int = ElementIds.index_of("fire") * types
	assert_almost_eq(_battle.hits.type_multipliers[slot], 1.5, EPSILON, "火打地 ×1.5")
	assert_eq(_battle.hits.type_affinities[slot], HitLog.AFFINITY_WEAK, "弱點")
	var water: int = ElementIds.index_of("water") * types
	assert_almost_eq(_battle.hits.type_multipliers[water], 1.0, EPSILON, "水打地 ×1")


## 投射物（火矢；含它的燃燒）：打地屬性 ×1.5、打水屬性 ×0.5、打無屬性 ×1。
func test_projectile_weak_and_resisted() -> void:
	var neutral: float = _skill_damage("neutral", "mg_fire_bolt", Vector2(5.0, 0.0), 3.0)
	assert_gt(neutral, 0.0, "火矢打到了")
	var earth: float = _skill_damage("earth", "mg_fire_bolt", Vector2(5.0, 0.0), 3.0)
	var water: float = _skill_damage("water", "mg_fire_bolt", Vector2(5.0, 0.0), 3.0)
	assert_almost_eq(earth / neutral, 1.5, EPSILON, "火打地 ×1.5")
	assert_almost_eq(water / neutral, 0.5, EPSILON, "火打水 ×0.5")


## 火球術（含爆炸與燃燒）：打地屬性 ×1.5、打水屬性 ×0.5。
func test_fire_ball_weak_and_resisted() -> void:
	var neutral: float = _skill_damage("neutral", "mg_fire_ball", Vector2(5.0, 0.0), 3.0)
	assert_gt(neutral, 0.0, "火球術打到了")
	var earth: float = _skill_damage("earth", "mg_fire_ball", Vector2(5.0, 0.0), 3.0)
	var water: float = _skill_damage("water", "mg_fire_ball", Vector2(5.0, 0.0), 3.0)
	assert_almost_eq(earth / neutral, 1.5, EPSILON, "火打地 ×1.5")
	assert_almost_eq(water / neutral, 0.5, EPSILON, "火打水 ×0.5")


## 持續傷害：每跳用施加它的技能的屬性；base_amounts 是乘相剋之前（衍生的傷害不重複乘）。
func test_dot_tick_uses_skill_element_once() -> void:
	_setup("earth")
	var index: int = _dummy(Vector2(3.0, 0.0))
	var statuses: EnemyStatuses = _battle.enemies.statuses
	statuses.apply_dot(
		index, EnemyStatuses.Dot.BURN, 10.0, 2.0, "mg_fire_bolt", ElementIds.index_of("fire")
	)
	_battle.hits.clear()
	statuses.tick(1.0, _battle.enemies, _battle.hits)
	assert_gt(_battle.hits.size(), 0, "燃燒跳了")
	assert_almost_eq(_battle.hits.base_amounts[0], 10.0, EPSILON, "乘相剋之前")
	assert_almost_eq(_battle.hits.amounts[0], 15.0, EPSILON, "每跳 ×1.5（不是 ×2.25）")
	assert_eq(_battle.hits.affinities[0], HitLog.AFFINITY_WEAK, "記成弱點")


## 火球術：命中 ×1.5，燃燒每跳 = 命中的基礎傷害 × 燃燒倍率 × 1.5（不是 × 1.5²）。
func test_fire_ball_burn_not_doubled() -> void:
	_setup("earth")
	var ball: SkillInstance = _battle.learn_skill(GameData.get_skill("mg_fire_ball"))
	var index: int = _dummy(Vector2(3.0, 0.0))
	_battle.hits.strike(
		_battle.enemies, index, 10.0, "mg_fire_ball", false, HitLog.TYPE_MAGIC, ball.element
	)
	assert_almost_eq(_battle.hits.amounts[0], 15.0, EPSILON, "命中 ×1.5")
	_battle.skills.apply_on_hit(_battle, 0)
	_battle.hits.clear()
	_battle.enemies.statuses.tick(1.0, _battle.enemies, _battle.hits)
	assert_gt(_battle.hits.size(), 0, "燃燒跳了")
	var base: float = _battle.hits.base_amounts[0]
	assert_almost_eq(_battle.hits.amounts[0], base * 1.5, EPSILON, "每跳只乘一次 1.5")


## 火牆（牆的管理器走 SkillBehavior.strike）。
func test_wall_weak() -> void:
	var neutral: float = _skill_damage("neutral", "mg_fire_wall", Vector2(4.0, 0.0), 4.0)
	assert_gt(neutral, 0.0, "火牆打到了")
	var earth: float = _skill_damage("earth", "mg_fire_wall", Vector2(4.0, 0.0), 4.0)
	assert_almost_eq(earth / neutral, 1.5, EPSILON, "火牆打地 ×1.5")


## 連鎖閃電（風）：打水 ×1.5、打地 ×0.5。
func test_chain_wind() -> void:
	var neutral: float = _skill_damage("neutral", "mg_chain_lightning", Vector2(5.0, 0.0), 3.0)
	assert_gt(neutral, 0.0, "連鎖閃電打到了")
	var water: float = _skill_damage("water", "mg_chain_lightning", Vector2(5.0, 0.0), 3.0)
	var earth: float = _skill_damage("earth", "mg_chain_lightning", Vector2(5.0, 0.0), 3.0)
	assert_almost_eq(water / neutral, 1.5, EPSILON, "風打水 ×1.5")
	assert_almost_eq(earth / neutral, 0.5, EPSILON, "風打地 ×0.5")


## 神祇衍生的傷害（巴德爾：火球術的二次爆炸）用被轉化技能的屬性。
func test_god_second_blast_uses_skill_element() -> void:
	var neutral: float = _blast_damage("neutral")
	assert_gt(neutral, 0.0, "二次爆炸打到了")
	assert_almost_eq(_blast_damage("earth") / neutral, 1.5, EPSILON, "火打地 ×1.5")


func _blast_damage(element: String) -> float:
	_setup(element)
	_silence_basic()
	var ball: SkillInstance = _battle.learn_skill(GameData.get_skill("mg_fire_ball"))
	assert_true(_battle.add_god(str(GameData.get_skill("mg_fire_ball").get("god", ""))), "取得神祇")
	_battle.god.on_attach(_battle)
	var target: int = _dummy(Vector2(6.0, 0.0))
	_battle.hits.strike(
		_battle.enemies, target, 10.0, "mg_fire_ball", false, HitLog.TYPE_MAGIC, ball.element
	)
	_battle.god.on_hit(_battle, _battle.hits.size() - 1)
	var since: int = _battle.hits.size()
	_battle.god.step(_battle, 0.5)
	var total: float = 0.0
	for k: int in range(since, _battle.hits.size()):
		total += _battle.hits.amounts[k]
	return total


## 普攻（魔力彈，無屬性）：打什麼屬性都 ×1。
func test_basic_attack_neutral() -> void:
	_setup("neutral")
	_dummy(Vector2(4.0, 0.0))
	_run(2.0)
	var neutral: float = _damage_of("mg_basic")
	assert_gt(neutral, 0.0, "普攻打到了")
	_setup("earth")
	_dummy(Vector2(4.0, 0.0))
	_run(2.0)
	assert_almost_eq(_damage_of("mg_basic"), neutral, EPSILON, "無屬性打地 ×1")


## 傷害數字：弱點與被剋各一種；爆擊優先。
func test_number_kinds() -> void:
	_setup("earth")
	var index: int = _dummy(Vector2(3.0, 0.0))
	var hits: HitLog = _battle.hits
	hits.strike(_battle.enemies, index, 10.0, "mg_fire_bolt", false, 1, ElementIds.index_of("fire"))
	hits.strike(
		_battle.enemies, index, 10.0, "mg_frost_bolt", false, 1, ElementIds.index_of("water")
	)
	hits.strike(
		_battle.enemies, index, 10.0, "mg_chain_lightning", false, 1, ElementIds.index_of("wind")
	)
	hits.strike(_battle.enemies, index, 10.0, "mg_fire_bolt", true, 1, ElementIds.index_of("fire"))
	assert_eq(_battle.hits.number_kind(0), DamageNumberManager.KIND_WEAK, "火打地：弱點")
	assert_eq(_battle.hits.number_kind(1), DamageNumberManager.KIND_NORMAL, "水打地：一般")
	assert_eq(_battle.hits.number_kind(2), DamageNumberManager.KIND_RESISTED, "風打地：被剋")
	assert_eq(_battle.hits.number_kind(3), DamageNumberManager.KIND_CRIT, "爆擊優先")
