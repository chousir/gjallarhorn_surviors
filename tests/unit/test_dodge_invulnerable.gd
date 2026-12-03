extends GutTest
## 閃避的無敵時間（SX-37，03-formulas.md 第 25 節）在 Battle 的承傷：接觸、敵方投射物、預警、地圖危險
## （礦車、落石）、持續傷害都不扣 HP、不扣護盾、不記受傷統計、不顯示、不算被打中（神祇馬格尼不轉護盾）；
## 定身、緩速照樣上身，持續傷害不上身；海姆達爾的反傷照常。每一種來源都有不無敵的對照組。
## 無敵用 PlayerMotor.invulnerable_left 直接設定（時間長短在 test_player_dodge）；元素與異常狀態寫在測試裡。

const GearFixture: GDScript = preload("res://tests/unit/gear_fixture.gd")

const EPSILON: float = 0.001
const DELTA: float = 1.0 / 60.0
const VIEW: Rect2 = Rect2(-24.0, -14.0, 48.0, 28.0)
## 比每段測試都長的無敵時間。
const LONG: float = 1000.0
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
const HIT_STATUSES: Dictionary = {
	"chill": {"effect": {"id": "slow", "strength": 0.5, "duration": 2.0}},
	"root": {"effect": {"id": "root", "duration": 1.0}},
	"poison": {"effect": {"id": "dot", "kind": "poison", "ratio": 1.0, "duration": 2.0}},
}
const DASH: Dictionary = {
	"kind": "dash", "distance": 4.0, "duration": 0.15, "cooldown": 4.0, "invulnerable": 0.25
}
const STATUSES: Dictionary = {"tick": 0.5, "root_max": 0.6}
const CART_CONFIG: Dictionary = {
	"count": 1,
	"speed": 0.0,
	"radius": 0.9,
	"hit_ratio": 0.2,
	"mob_hit_ratio": 0.0,
	"hit_cooldown": 1.0,
	"warn_length": 4.0,
}
const ROCK_CONFIG: Dictionary = {
	"interval": [12.0, 18.0],
	"count": [1, 1],
	"radius": 2.0,
	"windup": 0.5,
	"scatter": 6.0,
	"hit_ratio": 0.2,
	"mob_hit_ratio": 0.0,
}

var _battle: Battle


## 承傷開著、迴避壓到 0、普攻不出手、沒有自動生怪。
func _setup(invulnerable: bool) -> void:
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
	_battle.status_table = HIT_STATUSES
	_battle.player_statuses = PlayerStatuses.new(STATUSES)
	_battle.stats.block.add_modifier(Modifier.flat(StatIds.EVASION_BONUS, -10.0, "test"))
	_battle.motor.invulnerable_left = LONG if invulnerable else 0.0


## 跑 seconds 秒，回傳期間「被打中」的次數（step_hits_taken 的總和）。
func _run(seconds: float) -> int:
	var taken: int = 0
	for k: int in roundi(seconds / DELTA):
		_battle.step(DELTA, ViewFrame.from_rect(VIEW))
		taken += _battle.step_hits_taken
	return taken


func _lost() -> float:
	return _battle.run.max_hp - _battle.run.hp


func _player_numbers() -> int:
	var numbers: DamageNumberManager = _battle.damage_numbers
	var shown: int = 0
	for slot: int in numbers.capacity:
		if numbers.is_active(slot) and numbers.kinds[slot] == DamageNumberManager.KIND_PLAYER_HIT:
			shown += 1
	return shown


func _recorded() -> int:
	var total: int = 0
	for count: int in _battle.damage_taken.hit_counts:
		total += count
	return total


## 無敵時：沒扣 HP、沒被打中、沒記、沒顯示。
func _assert_untouched(taken: int, label: String) -> void:
	assert_almost_eq(_lost(), 0.0, EPSILON, "%s：不扣 HP" % label)
	assert_eq(taken, 0, "%s：不算被打中" % label)
	assert_eq(_recorded(), 0, "%s：不記受傷統計" % label)
	assert_eq(_player_numbers(), 0, "%s：不顯示受傷數字" % label)


func _spawn_attacker(at: Vector2) -> int:
	var type: int = _battle.enemies.type_index_of("mob_test_grunt")
	_battle.enemies.type_speed[type] = 0.0
	var index: int = _battle.enemies.spawn(type, at)
	_battle.enemies.hp[index] = 100000.0
	return index


func test_contact() -> void:
	for invulnerable: bool in [false, true]:
		_setup(invulnerable)
		_spawn_attacker(Vector2(1.0, 0.0))
		var swings: int = 0
		for k: int in roundi(3.0 / DELTA):
			_battle.step(DELTA, ViewFrame.from_rect(VIEW))
			swings += _battle.enemies.step_hits.size()
		assert_gt(swings, 0, "怪有出手")
		if invulnerable:
			assert_almost_eq(_lost(), 0.0, EPSILON, "接觸：不扣 HP")
			assert_eq(_recorded(), 0, "接觸：不記受傷統計")
		else:
			assert_gt(_lost(), 0.0, "對照組：接觸會扣 HP")


func test_hostile_projectile_and_slow() -> void:
	for invulnerable: bool in [false, true]:
		_setup(invulnerable)
		_battle.hostile.fire(Vector2(3.0, 0.0), Vector2(-10.0, 0.0), 0.3, 50.0, 2.0, -1, "chill")
		var taken: int = _run(0.5)
		assert_eq(_battle.hostile.total_hits, 1, "投射物打到玩家（無敵時也用掉）")
		assert_eq(_battle.hostile.count, 0, "投射物消失")
		assert_true(_battle.player_statuses.active.has(PlayerStatuses.SLOW), "緩速照樣上身")
		if invulnerable:
			_assert_untouched(taken, "投射物")
		else:
			assert_gt(_lost(), 0.0, "對照組：投射物會扣 HP")


func test_telegraph_and_root() -> void:
	for invulnerable: bool in [false, true]:
		_setup(invulnerable)
		var hazard: HazardField.Hazard = _battle.hazards.add_circle(Vector2.ZERO, 2.0, 0.1, 50.0)
		hazard.status = "root"
		var hits_before: int = _battle.hazards.total_hits
		var taken: int = _battle.step_hits_taken
		var rooted: bool = false
		for k: int in roundi(0.3 / DELTA):
			_battle.step(DELTA, ViewFrame.from_rect(VIEW))
			taken += _battle.step_hits_taken
			rooted = rooted or _battle.player_statuses.is_rooted()
		assert_eq(_battle.hazards.total_hits - hits_before, 1, "預警結算打到玩家")
		assert_true(rooted, "定身照樣上身")
		_battle.motor.configure_dodge(DASH)
		assert_eq(
			_battle.move_player(Vector2.ZERO, 0.0, true), PlayerMotor.DodgeResult.ROOTED, "定身中仍不能閃避"
		)
		if invulnerable:
			_assert_untouched(taken, "預警")
		else:
			assert_gt(_lost(), 0.0, "對照組：預警會扣 HP")


func test_hit_does_not_start_damage_over_time() -> void:
	for invulnerable: bool in [false, true]:
		_setup(invulnerable)
		var hazard: HazardField.Hazard = _battle.hazards.add_circle(Vector2.ZERO, 2.0, 0.1, 50.0)
		hazard.status = "poison"
		_run(0.2)
		assert_eq(
			_battle.player_statuses.active.has("poison"),
			not invulnerable,
			"無敵時那一下沒有受到傷害，不給持續傷害（對照組會給）"
		)


func test_damage_over_time_ticks() -> void:
	var spec: Dictionary = HIT_STATUSES["poison"]["effect"]
	for invulnerable: bool in [false, true]:
		_setup(invulnerable)
		_battle.player_statuses.apply(spec, 100.0, -1)
		var taken: int = _run(2.5)
		assert_false(_battle.player_statuses.active.has("poison"), "持續傷害照樣倒數到結束")
		if invulnerable:
			_assert_untouched(taken, "持續傷害")
		else:
			assert_almost_eq(_lost(), 100.0, 1.0, "對照組：四下共扣 100")


func test_ghost_cart() -> void:
	for invulnerable: bool in [false, true]:
		_setup(invulnerable)
		var points: PackedVector2Array = []
		for x: int in 6:
			points.append(Vector2(x * 2 + 1, 1))
		var hazards: MapHazards = MapHazards.new()
		hazards.rng = Rng.new(5)
		hazards.carts = GhostCarts.new(
			RailNetwork.from_points(points, Vector2.ZERO, 2.0), CART_CONFIG, hazards.rng
		)
		hazards.cart_ratio = float(CART_CONFIG["hit_ratio"])
		_battle.map_hazards = hazards
		hazards.carts.place(0, Vector2i(2, 0), Vector2i.RIGHT)
		_battle.motor.position = hazards.carts.positions[0]
		var taken: int = _run(0.5)
		assert_eq(hazards.total_player_hits, 1, "礦車撞到玩家")
		if invulnerable:
			_assert_untouched(taken, "礦車")
		else:
			assert_almost_eq(_lost(), _battle.run.max_hp * 0.2, 1.0, "對照組：扣最大 HP 的 20%")


func test_rockfall() -> void:
	for invulnerable: bool in [false, true]:
		_setup(invulnerable)
		var hazards: MapHazards = MapHazards.new()
		hazards.rng = Rng.new(9)
		hazards.rockfall = Rockfall.new(ROCK_CONFIG, hazards.rng)
		hazards.rock_ratio = float(ROCK_CONFIG["hit_ratio"])
		_battle.map_hazards = hazards
		hazards.rockfall.drop(_battle.hazards, _battle.map, _battle.motor.position)
		hazards.rockfall.next_in = INF
		var rocks: int = 0
		var taken: int = 0
		for k: int in roundi(1.0 / DELTA):
			_battle.step(DELTA, ViewFrame.from_rect(VIEW))
			rocks += hazards.rockfall.step_player_hits
			taken += _battle.step_hits_taken
		assert_eq(rocks, 1, "落石砸到玩家")
		if invulnerable:
			_assert_untouched(taken, "落石")
		else:
			assert_almost_eq(_lost(), _battle.run.max_hp * 0.2, 1.0, "對照組：扣最大 HP 的 20%")


## 護盾不被吃掉；試煉場的測試無敵也不顯示數字（閃避的無敵優先）。
func test_shield_and_proving_invincible() -> void:
	_setup(true)
	_battle.run.shield = 30.0
	_battle.test_invincible = true
	_battle.hostile.fire(Vector2(3.0, 0.0), Vector2(-10.0, 0.0), 0.3, 50.0, 2.0)
	var taken: int = _run(0.5)
	assert_eq(_battle.hostile.total_hits, 1, "投射物打到玩家")
	assert_almost_eq(_battle.run.shield, 30.0, EPSILON, "護盾沒被吃掉")
	_assert_untouched(taken, "試煉場")


## 馬格尼：霸體期間被打也不轉護盾（沒有實際扣到 HP）。
func test_magni_gets_nothing() -> void:
	_setup(true)
	var endure: SkillInstance = _battle.learn_skill(GameData.get_skill("sw_endure"))
	assert_true(_battle.add_god(str(GameData.get_skill("sw_endure").get("god", ""))), "取得馬格尼")
	_battle.god.on_attach(_battle)
	endure.effect_remaining = 6.0
	_spawn_attacker(Vector2(1.0, 0.0))
	_run(2.0)
	assert_almost_eq((_battle.god as GodShield).granted, 0.0, EPSILON, "沒有轉護盾")
	assert_almost_eq(_lost(), 0.0, EPSILON, "不扣 HP")


## 海姆達爾：被挑釁的怪打玩家，無敵時照樣反傷（03-formulas.md 第 14.2 節「含玩家無敵時」）。
func test_heimdall_reflects_while_invulnerable() -> void:
	_setup(true)
	_battle.learn_skill(GameData.get_skill("sw_provoke"))
	assert_true(_battle.add_god(str(GameData.get_skill("sw_provoke").get("god", ""))), "取得海姆達爾")
	_battle.god.on_attach(_battle)
	var attacker: int = _spawn_attacker(Vector2(1.0, 0.0))
	_battle.enemies.statuses.apply_vulnerable(attacker, 0.25, 999.0)
	_run(3.0)
	assert_gt((_battle.god as GodReflect).reflected, 0, "照樣反傷")
	assert_almost_eq(_lost(), 0.0, EPSILON, "玩家不扣 HP")
