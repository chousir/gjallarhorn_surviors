class_name Battle
extends RefCounted
## 一場戰鬥的邏輯：玩家移動、怪物生成與移動、普攻、投射物、傷害數字、魂晶、
## 本局等級、玩家受傷與死亡。全部是 RefCounted，不依賴場景樹，所以可以在 headless 測試裡
## 以固定的 delta 與種子完整重現一局（tests/integration/test_battle_level_up.gd）。
## Arena 只負責輸入、鏡頭與把狀態畫出來。
##
## 每一幀：
## 1. move_player：玩家移動（之後 Arena 讓鏡頭跟上，再用跟著鏡頭的邏輯視野生成怪物）。
## 2. step：
##    生成 → 怪物移動與接觸傷害 → 玩家承受這一步的接觸傷害（死亡就停在這裡）
##    → 普攻 → 投射物 → 結算這一步的每一下傷害（傷害數字、累計傷害、擊殺、掉魂晶）
##    → 魂晶磁吸與拾取 → 經驗與升級 → 計時。
## 攻擊與投射物都在怪物移動之後，所以用的是這一步剛重建好的空間雜湊格，索引在這一步內穩定。
## 死亡後 step 不再推進任何東西（畫面停在死亡的那一刻），由 Arena 顯示結算。

## timings 的索引：上一次 step 各段的耗時（微秒）。
const TIMING_SPAWN: int = 0
const TIMING_ENEMIES: int = 1
const TIMING_ATTACK: int = 2
const TIMING_PROJECTILES: int = 3
const TIMING_HITS: int = 4
const TIMING_PICKUPS: int = 5
const TIMING_SKILLS: int = 6
const TIMING_COUNT: int = 7
## 各段的名稱（報告用，順序同 TIMING_*）。
const TIMING_LABELS: PackedStringArray = [
	"生成", "怪物（EnemyManager）", "普攻", "投射物", "傷害結算與傷害數字", "魂晶與經驗", "技能"
]
## 戰鬥亂數的種子 = 世界亂數的種子 + 這個值。
const COMBAT_SEED_OFFSET: int = 7919
## 升級三選一的亂數由 rng 的種子加上這個偏移衍生（與戰鬥亂數分開，選卡不影響戰鬥判定）。
const DRAFT_SEED_OFFSET: int = 15331
## 戰利品（碎銀、磁鐵的掉落機率、寶箱位置與寶箱卡片）的亂數偏移。
const LOOT_SEED_OFFSET: int = 27011
## 烤肉的亂數偏移。
const MEAT_SEED_OFFSET: int = 31337
## 限時藥水的亂數偏移：和碎銀、寶箱分開，藥水的掉落不改變其他掉落的序列。
const POTION_SEED_OFFSET: int = 70001
## 永久裝備與卡片掉落的亂數偏移：和 loot_rng 分開，掉落不影響碎銀、菁英計時與寶箱。
const GEAR_SEED_OFFSET: int = 40961
## 寵物蛋的亂數偏移：和裝備、卡片分開，加了寵物蛋不改變其他掉落的序列。
const PET_SEED_OFFSET: int = 52517
## 地圖危險（礦車、落石）的亂數種子差。
const HAZARD_SEED_OFFSET: int = 60013
## current_draft() 顯示的是哪一種三選一。
const DRAFT_LEVEL: int = 0
const DRAFT_CHEST: int = 1

## 職業 ID（swordsman、mage）。
var class_id: String = ""
var map: ArenaMap
## 生成器等「世界」用的亂數。
var rng: Rng
## 戰鬥判定（爆擊、迴避、狀態機率）用的亂數，與 rng 分開：判定次數改變時不會打亂生成的序列。
## 由 rng 的種子衍生；情境改了 rng.seed 之後要呼叫 reseed_combat()。
var combat_rng: Rng
## 升級三選一（抽卡、品質）用的亂數。
var draft_rng: Rng
## 戰利品用的亂數（只在 loot_enabled 時使用，所以關閉時其他亂數序列完全不變）。
var loot_rng: Rng
## 烤肉掉落用的亂數（只在 meat_enabled 時使用）。
var meat_rng: Rng
## 角色數值（素質、裝備、衍生數值）。
var stats: CharacterStats
## 角色的 Base 等級（最大 HP 的職業成長；由 Arena.apply_character 從角色檔設定）。
var base_level: int = 1
## 玩家對怪物的傷害計算。
var calculator: DamageCalculator
var motor: PlayerMotor
var run: RunState
var enemies: EnemyManager
var spawner: EnemySpawner
## 生成導演（波次表、緩和期、菁英、頭目與災主、事件）。null = 沿用 EnemySpawner 的定時生成
## （測試地圖與既有測試）。由呼叫端建立：battle.director = SpawnDirector.new(battle, 地圖資料, balance)。
var director: SpawnDirector = null
## 敵方投射物（遠程怪、頭目的彈幕）與頭目的預警範圍。
var hostile: HostileProjectiles
var hazards: HazardField = HazardField.new()
## 地圖檔 hazards 的礦車與落石（MapHazards.attach；沒有時是 null）。
var map_hazards: MapHazards = null
## 玩家的異常狀態（怪物招式命中時給，招式的 status 欄位）。
var player_statuses: PlayerStatuses = PlayerStatuses.new({})
## 閃避按了但沒發動（冷卻中、定身、瞬移被擋）的次數；介面用它的變化提示。
var dodge_denials: int = 0
## 屬性表（平衡區段 elements：屬性 ID → color）與命中狀態表（hit_statuses：狀態 ID → color、effect）。
var element_table: Dictionary = {}
var status_table: Dictionary = {}
## 頭目的貼身範圍（身體半徑之外再加的距離；平衡區段 boss_ai.close_reach，沒有時 0 = 不啟用）。
var boss_close_reach: float = 0.0
## 平衡區段 boss_ai（BossController 讀連續技的 sequence_tell、換階段的 phase_transition）。
var boss_ai: Dictionary = {}
## 這一場的怪物種類表：傳進來的清單 + 各種一般怪的菁英版（EliteRoster）。索引 = EnemyManager 的種類索引。
var roster: Array[Dictionary] = []
var projectiles: ProjectileManager
var pickups: PickupManager
var damage_numbers: DamageNumberManager
var attack: BasicAttack
## 主動技能（最多 4 格）與它們的持續效果、灰盒特效。
var skills: SkillCaster = SkillCaster.new()
var zones: ZoneManager = ZoneManager.new()
var orbits: OrbitManager = OrbitManager.new()
var effects: SkillEffects = SkillEffects.new()
var walls: WallManager = WallManager.new()
## 這一步玩家造成的每一下傷害。
var hits: HitLog = HitLog.new()
## 玩家是否會自動攻擊（情境不需要戰鬥時關掉）。
var combat_enabled: bool = true
## 怪物的接觸傷害是否會扣玩家的 HP（情境不需要死亡時關掉）。
var player_damage_enabled: bool = true
## 測試無敵（試煉場）：傷害照常結算、顯示、記進受傷統計，每一下結算後立刻補滿 HP，所以不會死。
var test_invincible: bool = false
## 普攻（試煉場可以關掉，只看技能）；combat_enabled 為 false 時普攻與技能都停。
var basic_attack_enabled: bool = true
## 怪物死亡時掉魂晶（試煉場關掉：不給經驗）。
var xp_enabled: bool = true
## 玩家受到的傷害，依怪物與招式分開（傷害統計面板的「受到的傷害」頁）。
var damage_taken: DamageTakenLog
## 玩家的種族與屬性抗性（依怪物種類、攻擊屬性查）。
var resists: PlayerResists
## 這一步玩家被打了幾下（不含迴避）、迴避了幾下、升了幾級（顯示端用）。
var step_hits_taken: int = 0
var step_misses: int = 0
var step_levels_gained: int = 0
## 升級三選一（S1.5-01）：開啟時每升一級排一次選卡，等待選卡期間戰鬥完全停止（計時也停）。
## 預設關閉；Arena 依 Arena.level_up_draft 開啟，情境與測試要自己決定。
var draft_enabled: bool = false
## 還沒處理的升級次數（連續升多級時依序處理），以及目前顯示的三張卡（空 = 還沒抽）。
var pending_levels: int = 0
var draft_cards: Array[DraftCard] = []
## 每個技能（含普攻）已取得各詞條的張數（卡池的張數上限用）。
var affix_stacks: Dictionary = {}
## 詞條表（data/draft/level_up.json 的 affixes）；建立後由呼叫端給（Arena 給 GameData.affixes）。
var affix_table: Dictionary = {}
## 寶箱與局內道具：碎銀與磁鐵掉落、戰場上的寶箱。預設關閉；Arena 依 Arena.run_loot 開啟。
## 寶箱打開時和升級一樣整個 step 停止；同一步同時有升級與寶箱時，先處理完升級再顯示寶箱。
## 寶箱由菁英掉落（D-13），所以菁英也只在開啟時才會出現。
var loot_enabled: bool = false:
	set(value):
		loot_enabled = value
		if spawner != null:
			spawner.elites_enabled = value
var silver: float = 0.0
var silver_pickups: PickupManager
var magnets: PickupManager
var chests: ChestField
var inventory: RunInventory
## 神祇：神祇表（data/draft/gods.json；空 = 寶箱不出神祇；Arena 直接指定 GameData.gods）與本局的神祇（沒有時為 null）。
## 抽選特權：等級、本局次數、放逐與專注的對象。操作在 DraftActions。
var privileges: DraftPrivileges
var god_table: Dictionary[String, Dictionary] = {}
var god: GodModifier = null
## 一般神祇（SX-15）：本局拿到的。資料同樣在 god_table（kind = blessing）；不佔道具欄。
var blessings: RunBlessings = RunBlessings.new()
## 寶箱的三張卡（空 = 沒有打開的寶箱）。
var chest_cards: Array[DraftCard] = []
## 這一步：碰到寶箱但碎銀不夠、撿到磁鐵（顯示端用）。
var step_chest_denied: bool = false
var step_magnet: bool = false
## 最近一次打開的寶箱花了多少碎銀（寶箱介面顯示）。
var last_chest_price: int = 0
## 本局撿到的磁鐵數、碎銀總收入。
var magnets_collected: int = 0
var silver_earned: float = 0.0
## 烤肉（S1.7-12～13）：預設關閉；Arena 依 Arena.run_meat 開啟。
var meat_enabled: bool = false
var meat: MeatSupply
## 限時藥水（SX-31）：菁英與頭目掉落（只在 loot_enabled 時）；藥水表由 Arena 指定（potions.setup）。
var potions: RunPotions
var potion_rng: Rng
## 結算經驗（03-formulas.md 第 21 節）：經驗加成要不要乘到結算經驗（expedition.settlement_uses_xp_gain；
## 鍵缺少時 true = 舊行為）與經驗等級差的曲線（curves.exp_level；enabled 為 false 時不打折）。
var settlement_uses_xp_gain: bool = true
var exp_level: Dictionary = {}
## 永久裝備與卡片：gear_drops 由 Arena 依地圖與難度建立（null = 不掉，headless 測試預設）；
## 只在 loot_enabled 時擲。地上的與撿到的在 drop_field。
var gear_drops: GearDrops = null
var drop_field: GearDropField
var gear_rng: Rng
## 寵物：寵物蛋的掉落（null = 不掉；Arena 只在有登入角色時建立）與出戰的寵物（null = 沒帶）。
var pet_eggs: PetEggs = null
var pet: PetCompanion = null
## 這一步吃到幾塊烤肉、本局烤肉總回復量（顯示端與結算用）。
var step_meat_eaten: int = 0
var meat_healed: float = 0.0
## 依階級的擊殺數（索引 = EnemyManager.RANK_*；平衡報告用）。
var kills_by_rank: PackedInt32Array = [0, 0, 0, 0]
## 上一次 step 各段的耗時（微秒），索引見 TIMING_*。
var timings: PackedInt32Array = []
## 本局卡池可以出的非基礎技能（S1.3-06、SX-03）：建立時是職業資料的 pre_talent_unlocked_skills
## （沒有登入角色、headless 測試）；有角色時由 apply_talents 換成天賦的綠框。
var unlocked_skills: PackedStringArray = []
## 天賦：套用的效果與戰鬥中的條件式部分；沒有套用天賦時兩者都是 null。
var talents: TalentLoadout = null
var talent_runtime: TalentRuntime = null

## 死後留火（特性 burning_remains；這張地圖沒有這種怪時為 null）。
var death_fire: DeathFire = null

## 種類索引 → 階級 ID（data/monsters/ 的 rank）、卡片對應的怪物 ID（菁英 = 原本的一般怪）、
## 怪物等級（level；經驗等級差，菁英 = 原本那種怪的等級）。
var type_rank_ids: PackedStringArray = []
var type_card_monsters: PackedStringArray = []
var type_levels: PackedInt32Array = []
## 碎銀與磁鐵的掉落機率、每筆碎銀的量、回復祝福的間隔（BattleLoot 讀）。
var loot_rates: Dictionary = {}
## 回復祝福（每隔一段時間回復最大 HP 的比例）的計時。
var periodic_heal_timer: float = 0.0

## 種類索引 → 掉落的經驗值。
var _type_xp: PackedFloat32Array = []
## 種類索引 → 種族（data/monsters/ 的 race；魔物卡片的「對某種怪的傷害」）。
var _type_races: PackedStringArray = []
## 種類索引 → 怪物的屬性；相剋表（TypeMultipliers.chart_from，空的 = 全部 ×1）。
var _type_elements: PackedStringArray = []
var _element_chart: PackedFloat32Array = []
var _weapon_intervals: Dictionary[String, float] = {}
## 施法時是否產生動態光源（data/classes/ 的 cast_light，魔法師，S1.2-06）。
var _cast_light: bool = false
var _cast_light_color: Color = Color.WHITE
## 普攻的灰盒顏色（技能資料的 greybox_color）。
var _attack_color: Color = Color.WHITE
var _seen_attacks: int = 0
var _class_data: Dictionary = {}
var _skill_table: Dictionary = {}
var _draft_config: Dictionary = {}
var _chest_config: Dictionary = {}
var _items_config: Dictionary = {}
var _gods_config: Dictionary = {}


## class_data：data/classes/ 的一個職業（basic_attack 是技能 ID，或測試用的設定字典）；
## monsters：data/monsters/ 的清單；balance：平衡區段 的全部內容；skills：技能 ID → 技能資料。
func _init(
	arena_map: ArenaMap,
	class_data: Dictionary,
	monsters: Array[Dictionary],
	balance: Dictionary,
	battle_rng: Rng,
	skill_table: Dictionary = {}
) -> void:
	map = arena_map
	rng = battle_rng
	class_id = str(class_data.get("id", ""))
	motor = PlayerMotor.new(map, _section(balance, "player"), _section(balance, "navigation"))
	var dodge_config: Variant = class_data.get("dodge", {})
	motor.configure_dodge(dodge_config if dodge_config is Dictionary else {})
	stats = CharacterStats.new(class_data, CharacterStats.default_attributes(class_data), balance)
	_apply_starter_gear(class_data)
	run = RunState.new(stats.max_hp(1, 1), _section(balance, "run_level"))
	run.lifesteal_budget = HealBudget.new(stats.caps.limit(StatCaps.LIFESTEAL_PER_SECOND))
	combat_rng = Rng.new(rng.seed + COMBAT_SEED_OFFSET)
	draft_rng = Rng.new(rng.seed + DRAFT_SEED_OFFSET)
	loot_rng = Rng.new(rng.seed + LOOT_SEED_OFFSET)
	meat_rng = Rng.new(rng.seed + MEAT_SEED_OFFSET)
	gear_rng = Rng.new(rng.seed + GEAR_SEED_OFFSET)
	_class_data = class_data
	_skill_table = skill_table
	unlocked_skills = PackedStringArray(class_data.get("pre_talent_unlocked_skills", []))
	_draft_config = _section(balance, "draft").merged(_section(balance, "quality"))
	calculator = DamageCalculator.new(stats, run, combat_rng)
	var elite_config: Variant = balance.get("elites", {})
	roster = EliteRoster.extend(monsters, elite_config if elite_config is Dictionary else {})
	enemies = EnemyManager.new(
		map, roster, _section(balance, "enemies"), _section(balance, "statuses")
	)
	damage_taken = DamageTakenLog.new(enemies.type_ids)
	death_fire = DeathFire.from_roster(roster, damage_taken)
	spawner = EnemySpawner.new(enemies, map, rng, roster, _section(balance, "spawner"))
	spawner.setup_elites(elite_config if elite_config is Dictionary else {}, loot_rng)
	projectiles = ProjectileManager.new(map, _section(balance, "projectiles"))
	projectiles.pierce_limit = int(stats.caps.limit(StatCaps.PIERCE_TARGETS))
	boss_close_reach = float(_section(balance, "boss_ai").get("close_reach", 0.0))
	boss_ai = _section(balance, "boss_ai")
	player_statuses = PlayerStatuses.new(_section(balance, "player_statuses"))
	element_table = _section(balance, "elements")
	status_table = _section(balance, "hit_statuses")
	_element_chart = TypeMultipliers.chart_from(_section(balance, "element_chart"))
	hostile = HostileProjectiles.new(
		map, int(_section(balance, "projectiles").get("hostile_capacity", 0))
	)
	projectiles.rng = combat_rng
	pickups = PickupManager.new(_section(balance, "pickups"))
	damage_numbers = DamageNumberManager.new(_section(balance, "damage_numbers"))
	var silver_config: Dictionary = _section(balance, "silver")
	var magnet_config: Dictionary = _section(balance, "magnet")
	silver_pickups = PickupManager.new(silver_config)
	magnets = PickupManager.new(magnet_config)
	loot_rates = {
		"silver": float(silver_config.get("drop_chance", 0.0)),
		"silver_value": float(silver_config.get("value", 0.0)),
		"magnet": float(magnet_config.get("drop_chance", 0.0)),
	}
	meat = MeatSupply.new(_section(balance, "meat"), meat_rng)
	potion_rng = Rng.new(rng.seed + POTION_SEED_OFFSET)
	var potion_config: Variant = balance.get("potion_drops", {})
	potions = RunPotions.new(potion_config if potion_config is Dictionary else {}, potion_rng)
	var expedition: Variant = balance.get("expedition", {})
	if expedition is Dictionary:
		settlement_uses_xp_gain = bool(
			(expedition as Dictionary).get("settlement_uses_xp_gain", true)
		)
	var curves: Variant = balance.get("curves", {})
	if curves is Dictionary and (curves as Dictionary).get("exp_level") is Dictionary:
		exp_level = (curves as Dictionary)["exp_level"]
	drop_field = GearDropField.new(_section(balance, "loot"))
	_chest_config = _section(balance, "chests")
	_items_config = _section(balance, "run_items")
	loot_rates["periodic_heal_interval"] = float(_items_config.get("periodic_heal_interval", 0.0))
	_gods_config = _section(balance, "gods")
	privileges = DraftPrivileges.new(_section(balance, "privileges"))
	chests = ChestField.new(_chest_config, _section(balance, "chest_price"))
	var item_table: Dictionary[String, Dictionary] = {}
	inventory = RunInventory.new(item_table, int(_items_config.get("slots", 0)))
	var attack_config: Variant = class_data.get("basic_attack", {})
	if attack_config is String:
		var attack_data: Dictionary = skill_table.get(attack_config, {})
		attack = BasicAttack.from_skill(attack_data)
		_attack_color = Color(str(attack_data.get("greybox_color", "ffffff")))
	else:
		attack = BasicAttack.new(attack_config if attack_config is Dictionary else {})
	attack.pierce_cap = stats.caps.limit_or(StatCaps.PIERCE_CHANCE, 1.0)
	attack.scales = stats.scales
	_cast_light = bool(class_data.get("cast_light", false))
	_cast_light_color = Color(str(class_data.get("cast_light_color", "ffffff")))
	var weapons: Dictionary = _section(balance, "weapon_classes")
	_weapon_intervals = {}
	for weapon_id: String in weapons:
		var weapon: Variant = weapons[weapon_id]
		if weapon is Dictionary:
			_weapon_intervals[weapon_id] = float((weapon as Dictionary).get("attack_interval", 0.0))
	for monster: Dictionary in roster:
		_type_xp.append(float(monster.get("xp", 0.0)))
		type_rank_ids.append(str(monster.get("rank", EliteRoster.RANK_NORMAL)))
		type_card_monsters.append(str(monster.get(EliteRoster.KEY_BASE, monster.get("id", ""))))
		_type_races.append(str(monster.get("race", "")))
		_type_elements.append(str(monster.get("element", "")))
		type_levels.append(int(monster.get("level", 1)))
	timings.resize(TIMING_COUNT)
	resists = PlayerResists.new(_type_races, _type_elements)
	# 相剋表與抗性在開局就生效（refresh_stats 要等裝備、道具改變才會呼叫）。
	_refresh_type_multipliers()


## 死亡、通關（擊殺災主）或放棄遠征。
func is_over() -> bool:
	return not run.is_alive() or run.cleared or run.abandoned


## 正在等玩家選卡（升級或寶箱；戰鬥停止）。
func awaiting_draft() -> bool:
	return (pending_levels > 0 or not chest_cards.is_empty()) and not is_over()


## 目前的三選一是升級（DRAFT_LEVEL）還是寶箱（DRAFT_CHEST）。升級優先。
func draft_mode() -> int:
	return DRAFT_LEVEL if pending_levels > 0 else DRAFT_CHEST


## 設定道具表（data/draft/run_items.json；Arena 給 GameData.run_items，測試可以給自己的表）。
func set_item_table(table: Dictionary[String, Dictionary]) -> void:
	inventory = RunInventory.new(table, int(_items_config.get("slots", 0)))


## 玩家移動（鍵盤方向 + 點地移動）。死亡後、選卡中不動。
## dodge：這一幀按了閃避（SX-37；空白鍵或左 Shift），在移動之前發動，方向同 input_direction。
## 定身、冷卻中、瞬移被擋時不發動，dodge_denials 加一。回傳閃避的結果（PlayerMotor.DodgeResult；
## 沒按、結束、選卡中、職業沒有閃避時是 UNAVAILABLE，不算拒絕）。
func move_player(input_direction: Vector2, delta: float, dodge: bool = false) -> int:
	if is_over() or awaiting_draft():
		return PlayerMotor.DodgeResult.UNAVAILABLE
	motor.speed_scale = player_statuses.speed_multiplier()
	if map_hazards != null:
		motor.speed_scale *= map_hazards.speed_multiplier(motor.position)
	var result: int = _dodge(input_direction) if dodge else PlayerMotor.DodgeResult.UNAVAILABLE
	motor.step(input_direction, delta)
	return result


func _dodge(input_direction: Vector2) -> int:
	if motor.dodge_kind.is_empty():
		return PlayerMotor.DodgeResult.UNAVAILABLE
	var result: int = (
		PlayerMotor.DodgeResult.ROOTED
		if player_statuses.is_rooted()
		else motor.try_dodge(input_direction)
	)
	if result != PlayerMotor.DodgeResult.OK:
		dodge_denials += 1
	return result


## 推進戰鬥一步。view：邏輯視野（ViewFrame；生成、回收、事件與頭目用來把怪生在畫面外）。
## 遊戲內以平滑後的鏡頭焦點與 yaw 為準，無頭模式以玩家為中心、yaw 0。
func step(delta: float, view: ViewFrame) -> void:
	step_hits_taken = 0
	step_misses = 0
	step_levels_gained = 0
	step_chest_denied = false
	step_magnet = false
	step_meat_eaten = 0
	hits.clear()
	timings.fill(0)
	if is_over() or delta <= 0.0 or awaiting_draft():
		return
	var clock: int = Time.get_ticks_usec()
	if director != null:
		director.step(self, delta, view)
	else:
		spawner.step(delta, view)
	clock = _lap(TIMING_SPAWN, clock)
	enemies.step(delta, motor.position, motor.radius)
	_step_hostile(delta)
	# 神祇海姆達爾：被挑釁的怪每對玩家出手一次就受到反傷（被迴避、無敵時也算）。
	if god != null:
		for enemy: int in enemies.step_hit_indices:
			god.on_player_hit(self, enemy)
	if player_damage_enabled:
		var contact: PackedInt32Array = enemies.step_hit_types
		_take_hits(enemies.step_hits, damage_taken.contact_sources(contact), contact)
		_take_hits(
			hostile.step_hits,
			hostile.step_hit_sources,
			hostile.step_hit_attackers,
			hostile.step_hit_elements,
			hostile.step_hit_statuses
		)
		_take_hits(
			hazards.step_hits,
			hazards.step_hit_sources,
			hazards.step_hit_attackers,
			hazards.step_hit_elements,
			hazards.step_hit_statuses
		)
		if map_hazards != null:
			map_hazards.apply_player_hits(self)
	_take_status_ticks(delta)
	if player_damage_enabled and is_over():
		return
	# 異常狀態的倒數與持續傷害（經由 hits 結算，和普攻、投射物一樣會掉魂晶、記來源）。
	enemies.statuses.tick(delta, enemies, hits)
	clock = _lap(TIMING_ENEMIES, clock)
	# 從這裡開始才是這一步玩家打出的直接命中（之前的是持續傷害與神祇海姆達爾的反傷，
	# 它們不觸發技能與神祇的命中效果：反傷若記在挑釁名下又觸發挑釁的易傷，會一直延長下去）。
	var first_direct: int = hits.size()
	# 天賦的條件式修正（殘血、霸體期間）與金框：依這一步受傷後的 HP 更新。
	if talent_runtime != null:
		talent_runtime.step(self)
	if combat_enabled and basic_attack_enabled:
		if attack.use_weapon_interval:
			attack.interval = basic_attack_interval()
		attack.step(delta, motor.position, motor.radius, calculator, enemies, projectiles, hits)
		if attack.attack_count != _seen_attacks:
			_seen_attacks = attack.attack_count
			if _cast_light:
				effects.add_light(motor.position, _cast_light_color)
			if attack.is_melee():
				# 單體揮砍的灰盒特效：每個目標一道短光束（D-09；被動橫掃的扇形由 Arena 顯示）。
				for target: Vector2 in attack.last_targets:
					effects.add_line(motor.position, target, _attack_color)
	clock = _lap(TIMING_ATTACK, clock)
	if combat_enabled:
		skills.step(self, delta)
	clock = _lap(TIMING_SKILLS, clock)
	projectiles.step(delta, enemies, hits)
	clock = _lap(TIMING_PROJECTILES, clock)
	# 技能命中（含投射物、區域、環繞）的異常狀態；算在技能的耗時裡。
	var direct_hits: int = hits.size()
	skills.apply_on_hit(self, first_direct)
	# 神祇：直接命中的掛點，之後才是延遲效果（它們造成的傷害不會再觸發 on_hit）。
	if god != null:
		skills.apply_gods(self, first_direct, direct_hits)
		god.step(self, delta)
	# 天賦金框燎原：這一步燒死的怪把燃燒傳出去（死掉的怪還沒被移除）。
	if talent_runtime != null:
		talent_runtime.after_hits(self)
	# 出戰寵物的跟隨與動作：撲咬、雷擊經過 hits，擊殺照常結算；不觸發技能與神祇的命中效果。
	if pet != null:
		pet.step(self, delta)
	timings[TIMING_SKILLS] += Time.get_ticks_usec() - clock
	clock = Time.get_ticks_usec()
	effects.step(delta)
	damage_numbers.step(delta)
	_resolve_hits()
	clock = _lap(TIMING_HITS, clock)
	pickups.step(delta, motor.position)
	# 獲得經驗加成（智慧祝福）在拾取時才乘，所以之後拿到的加成也算在地上的魂晶。
	step_levels_gained = BattleLoot.collect_xp(self)
	if draft_enabled:
		pending_levels += step_levels_gained
	# 自然回復（S1.7-11）。
	run.heal(stats.regen() * delta)
	BattleLoot.step_periodic_heal(self, delta)
	if loot_enabled:
		BattleLoot.step(self, delta)
	if meat_enabled:
		BattleLoot.step_meat(self, delta)
	_lap(TIMING_PICKUPS, clock)
	run.advance(delta)


## 記下從 since 到現在的耗時，回傳現在的時間。
func _lap(stage: int, since: int) -> int:
	var now: int = Time.get_ticks_usec()
	timings[stage] = now - since
	return now


## 遠程怪射出的箭、頭目與一般怪的預警招式、敵方投射物與預警範圍。打中玩家的傷害在 step_hits，
## 和接觸傷害一起由 _take_hits 套用承傷。頭目、災主死亡由導演處理（災主 = 通關）。
func _step_hostile(delta: float) -> void:
	hostile.fire_shots(enemies, motor.position, motor.radius, damage_taken)
	if director != null:
		director.step_bosses(self, delta)
	enemies.abilities.step_casts(self, delta)
	hostile.step(delta, motor.position, motor.radius)
	hazards.step(delta, motor.position, motor.radius)
	# 地圖危險：礦車撞到、落石砸到的怪直接記進 hits（在玩家的直接命中之前），玩家的由 step 套用。
	if map_hazards != null:
		map_hazards.step(self, delta)


## 玩家承受這一步的傷害（接觸、敵方投射物、頭目範圍；03-formulas.md 第 9 節，S1.7-09～10）：
## 每一下先擲迴避（成功 = Miss，傷害 0，在玩家頭上顯示 Miss），否則乘種族與屬性抗性、扣固定護甲、
## 乘百分比減傷與裝備 DEF%、依 caps.damage_rounding 取整，最低 1；持續傷害與地圖危險不走這裡。
## 其餘參數與 raw_hits 同索引：來源 ID（DamageTakenLog；空 = 不記）、怪物種類與攻擊屬性（PlayerResists；
## 沒給屬性 = 接觸傷害，用怪物本身的屬性）、異常狀態 ID（status_table；沒被迴避的那一下給玩家）。
## 閃避的無敵時間（SX-37）：迴避照擲；沒被迴避的那一下不扣護盾與 HP、不記統計、不顯示、不算被打中，
## 只給定身、緩速（那一下沒有受到傷害，所以不給持續傷害）。優先於試煉場的測試無敵。
func _take_hits(
	raw_hits: PackedFloat32Array,
	sources: PackedInt32Array = PackedInt32Array(),
	attackers: PackedInt32Array = PackedInt32Array(),
	elements: PackedByteArray = PackedByteArray(),
	statuses: PackedStringArray = PackedStringArray()
) -> void:
	if raw_hits.is_empty() or is_over():
		return
	var evasion: float = stats.evasion_rate()
	var armor: float = stats.armor()
	var reduction: float = stats.damage_reduction()
	var def_pct: float = stats.def_percent()
	var invulnerable: bool = motor.is_invulnerable()
	for k: int in raw_hits.size():
		var raw: float = raw_hits[k]
		if combat_rng.chance(evasion):
			step_misses += 1
			damage_numbers.spawn(motor.position, 0.0, DamageNumberManager.KIND_MISS)
			continue
		if invulnerable:
			if k < statuses.size():
				_apply_control(statuses[k], sources[k] if k < sources.size() else -1)
			continue
		var attacker: int = attackers[k] if k < attackers.size() else PlayerResists.NO_ATTACKER
		var mitigated: float = Formulas.damage_taken(
			raw,
			armor,
			reduction,
			def_pct,
			stats.damage_reduction_cap,
			stats.min_damage_taken,
			stats.damage_rounding,
			resists.race_resist(attacker),
			resists.element_resist(
				elements[k] if k < elements.size() else resists.contact_element(attacker)
			)
		)
		if k < sources.size():
			damage_taken.record(sources[k], mitigated)
		# 護盾（神祇馬格尼）先吸收；沒有護盾時 absorb 原樣回傳。
		var dealt: float = run.take_hit(run.absorb(mitigated))
		if test_invincible:
			run.hp = run.max_hp
		damage_numbers.add_player_hit(motor.position, dealt)
		step_hits_taken += 1
		if god != null and dealt > 0.0:
			god.on_player_damaged(self, dealt)
		if k < statuses.size() and status_table.has(statuses[k]):
			var spec: Variant = status_table[statuses[k]].get("effect", {})
			if spec is Dictionary:
				player_statuses.apply(spec, mitigated, sources[k] if k < sources.size() else -1)


## 無敵時間裡被打中：異常狀態只給定身、緩速。
func _apply_control(status: String, source: int) -> void:
	if not status_table.has(status):
		return
	var spec: Variant = status_table[status].get("effect", {})
	if spec is Dictionary and str((spec as Dictionary).get("id", "")) != PlayerStatuses.DOT:
		player_statuses.apply(spec, 0.0, source)


## 異常狀態的倒數與持續傷害：護盾照常吸收、記在命中那一招名下；不擲迴避、不再扣護甲，
## 不算「被打中」（不觸發神祇的受傷效果）。關掉玩家受傷（除錯無敵）或閃避的無敵時間裡照樣倒數
## （那幾下作廢），只是不扣血。
func _take_status_ticks(delta: float) -> void:
	player_statuses.step(delta)
	if not player_damage_enabled or motor.is_invulnerable():
		return
	for k: int in player_statuses.step_ticks.size():
		if is_over():
			return
		var amount: float = player_statuses.step_ticks[k]
		damage_taken.record(player_statuses.step_tick_sources[k], amount)
		var dealt: float = run.take_hit(run.absorb(amount))
		if test_invincible:
			run.hp = run.max_hp
		damage_numbers.add_player_hit(motor.position, dealt)


## 結算這一步的每一下傷害：傷害數字、累計傷害、擊殺數、在死亡位置掉魂晶。
## 吸血：這一步直接命中的總傷害 × 吸血比例【提案：持續傷害不吸血】，受每秒額度限制（RunState.heal_lifesteal）。
## 擊殺回復：每擊殺一隻回復固定的 HP（不受額度限制）。
func _resolve_hits() -> void:
	var direct_damage: float = 0.0
	var kills_this_step: int = 0
	for k: int in hits.size():
		var position: Vector2 = hits.positions[k]
		var amount: float = hits.amounts[k]
		damage_numbers.spawn(position, amount, _number_kind(k))
		# 地圖危險打的不算技能傷害、不吸血（持續傷害也不吸血）。
		if hits.damage_types[k] != HitLog.TYPE_HAZARD:
			run.record_damage(hits.sources[k], amount)
		if hits.damage_types[k] != HitLog.TYPE_DOT and hits.damage_types[k] != HitLog.TYPE_HAZARD:
			direct_damage += hits.dealt[k]
		if hits.killed[k] != 0:
			run.kills += 1
			kills_by_rank[enemies.type_rank[hits.types[k]]] += 1
			if enemies.type_rank[hits.types[k]] >= EnemyManager.RANK_MINIBOSS:
				run.slain.append(enemies.type_ids[hits.types[k]])
			kills_this_step += 1
			if xp_enabled:
				var xp: float = _type_xp[hits.types[k]]
				pickups.drop(
					position,
					xp,
					xp * BattleLoot.level_factor(exp_level, base_level, type_levels[hits.types[k]])
				)
			if loot_enabled:
				BattleLoot.drop(self, position, hits.types[k])
			if meat_enabled:
				meat.on_kill(position, enemies.type_rank[hits.types[k]])
			if death_fire != null:
				var scale: float = enemies.damage_scales[hits.indices[k]]
				death_fire.drop(
					self, hits.types[k], position, scale * enemies.abilities.damage_scale
				)
	var lifesteal: float = stats.bonus(StatIds.LIFESTEAL)
	if lifesteal > 0.0 and direct_damage > 0.0:
		run.heal_lifesteal(direct_damage * lifesteal)
	# 魔物卡片的擊殺回復：這一步每擊殺一隻回復固定的 HP。
	var kill_heal: float = stats.bonus(StatIds.KILL_HEAL)
	if kill_heal > 0.0 and kills_this_step > 0:
		run.heal(kill_heal * float(kills_this_step))


## 傷害數字的種類：爆擊優先，其次持續傷害，再來是屬性相剋（03-formulas.md 第 26 節）。
func _number_kind(hit: int) -> int:
	if hits.crits[hit] != 0:
		return DamageNumberManager.KIND_CRIT
	if hits.damage_types[hit] == HitLog.TYPE_DOT:
		return DamageNumberManager.KIND_DOT
	match hits.affinities[hit]:
		HitLog.AFFINITY_WEAK:
			return DamageNumberManager.KIND_WEAK
		HitLog.AFFINITY_RESISTED:
			return DamageNumberManager.KIND_RESISTED
	return DamageNumberManager.KIND_NORMAL


## 普攻間隔（03-formulas.md 第 5 節，資料的算式 attack_interval）：冷卻點數併入急速（haste_pool）時加在
## 算式的急速上；否則武器的基礎間隔先乘 (1 − 冷卻縮減點數的縮減比例)。
func basic_attack_interval() -> float:
	var points: float = attack.affix_total(SkillInstance.AFFIX_COOLDOWN)
	if stats.scales.pools_cooldown_points:
		return stats.attack_interval(basic_attack_base_interval(), points)
	var reduction: float = Formulas.cooldown_reduction_ratio(
		points, stats.cooldown_points_cap, stats.cooldown_points_half
	)
	return stats.attack_interval(basic_attack_base_interval() * (1.0 - reduction))


## 目前武器類別的普攻基礎間隔（沒有急速時的間隔）。
func basic_attack_base_interval() -> float:
	return _weapon_intervals.get(stats.weapon_class, 1.0)


## 技能發動時（SkillCaster 呼叫）：魔法師產生施法光源。
func on_cast(skill: SkillInstance) -> void:
	if _cast_light:
		effects.add_light(motor.position, SkillBehavior.effect_color(skill))


## 學會一個技能（資料來自 GameData.skills）；回傳技能實例，已滿或已有時回傳 null。
func learn_skill(data: Dictionary) -> SkillInstance:
	var skill: SkillInstance = skills.add_skill(
		talents.patch_skill_data(data) if talents != null else data
	)
	if skill != null:
		if talents != null:
			skill.talent_affixes = talents.affixes_for(skill.id)
		skill.area_bonus = stats.scales.stat_bonus(stats.block, StatIds.AREA_BONUS)
		_sync_skill_bonuses(skill)
		if god != null and god.skill_id == skill.id:
			skill.god = god
	return skill


# ---- 升級三選一 ----


## 目前要顯示的卡：有待處理的升級時是升級卡（還沒抽就先抽；候選不到一張時跳過這次升級），
## 否則是寶箱卡（打開寶箱時已經抽好）。
func current_draft() -> Array[DraftCard]:
	while pending_levels > 0 and not is_over() and draft_cards.is_empty():
		draft_cards = DraftPool.draw(draft_context(), draft_rng, int(_draft_config.get("cards", 3)))
		if draft_cards.is_empty():
			pending_levels -= 1
	if pending_levels > 0:
		return draft_cards
	return chest_cards


## 選第 index 張（0 起算）。回傳是否成功；之後若還有待處理的升級，下一次 current_draft() 會重抽
## （卡池依新的狀態重建）。
func choose_card(index: int) -> bool:
	if not awaiting_draft():
		return false
	if draft_mode() == DRAFT_CHEST:
		if index < 0 or index >= chest_cards.size():
			return false
		apply_card(chest_cards[index])
		chest_cards = []
		return true
	if index < 0 or index >= draft_cards.size():
		return false
	apply_card(draft_cards[index])
	draft_cards = []
	pending_levels -= 1
	return true


## 套用一張卡：新技能卡學會技能；強化卡替技能（或普攻）加上詞條，技能等級 +1；道具卡取得或升級道具；
## 一般神祇卡把那個詞條的數值加到角色上；雙效神祇卡（SX-30）把兩個詞條同時加上。
func apply_card(card: DraftCard) -> void:
	if card.kind == DraftCard.Kind.ITEM:
		add_item(card.item_id, card.value, card.quality)
		return
	if card.kind == DraftCard.Kind.GOD_BLESSING or card.kind == DraftCard.Kind.GOD_FORTUNE:
		GodSlot.prepare_for(self, card.item_id)
		var data: Dictionary = god_table.get(card.item_id, {})
		var added: bool = (
			blessings.add_fortune(data, card.values)
			if card.kind == DraftCard.Kind.GOD_FORTUNE
			else blessings.add(data, card.affix_id, card.value)
		)
		if added:
			blessings.apply_to(stats.block, card.item_id)
			_refresh_item_effects()
		return
	if card.kind == DraftCard.Kind.GOD:
		# 換成其他神祇用掉一次變換神祇（S1.6-08、SX-07）；只有還有次數時卡池才會出其他神祇。
		GodSlot.prepare_for(self, card.item_id)
		add_god(card.item_id)
		return
	if card.kind == DraftCard.Kind.NEW_SKILL:
		var learned: SkillInstance = learn_skill(_skill_table.get(card.skill_id, {}))
		if learned != null:
			learned.quality = card.quality
			learned.quality_bonus = card.value
		return
	BattleDraft.apply_affix(self, card)


## 建立卡池需要的狀態快照。
func draft_context() -> DraftContext:
	var context: DraftContext = DraftContext.new()
	for skill_id: String in _skill_table:
		var data: Dictionary = _skill_table[skill_id]
		if str(data.get("class", "")) != class_id:
			continue
		if skill_id == attack.id:
			context.basic_skill = data
		elif str(data.get("behavior", "")) != "basic_attack":
			context.class_skills.append(data)
	for skill: SkillInstance in skills.skills:
		context.owned.append(skill.id)
		context.pierce_totals[skill.id] = skill.pierce_chance()
	context.pierce_cap = stats.caps.limit_or(StatCaps.PIERCE_CHANCE, 1.0)
	BattleDraft.fill_counts(self, context)
	context.slots_used = skills.skills.size()
	context.max_slots = SkillCaster.MAX_SLOTS
	context.affix_stacks = affix_stacks
	context.unlocked = unlocked_skills
	context.weapon_class = stats.weapon_class
	context.has_shield = stats.has_shield
	context.affix_table = affix_table
	context.config = _draft_config
	context.discovery = stats.bonus(StatIds.DISCOVERY)
	context.class_id = class_id
	for item_id: String in inventory.order:
		context.owned_items.append(item_id)
	context.item_slots_full = inventory.is_full()
	var table: Dictionary[String, Dictionary] = inventory.table()
	for item_id: String in table:
		context.items.append(table[item_id])
	for god_id: String in god_table:
		if RunBlessings.is_blessing(god_table[god_id]):
			context.blessings.append(god_table[god_id])
		elif RunBlessings.is_fortune(god_table[god_id]):
			context.fortune_gods.append(god_table[god_id])
		elif GodModifier.is_implemented(god_table[god_id]):
			context.gods.append(god_table[god_id])
	context.owned_blessings = blessings.order.duplicate()
	context.god_chest_total = float(_gods_config.get("chest_weight_total", 1.0))
	context.god_max_per_chest = int(_gods_config.get("max_per_chest", 1))
	context.active_god = god.id if god != null else ""
	context.god_refine = god.refine if god != null else 0
	context.god_max_refine = int(_gods_config.get("max_refine", 0))
	context.item_weight = float(_items_config.get("item_weight", 1.0))
	context.banished = privileges.banished.duplicate()
	context.focused = privileges.focused.duplicate()
	context.god_swap = privileges.uses(DraftPrivileges.SWAP_GOD) > 0
	return context


## 取得神祇（S1.6-05）；已經是這位神祇時精煉 +1（S1.6-07，上限 balance 的 gods.max_refine）。
## 神祇掛在對應的技能上（普攻的神祇維達由 SkillCaster.apply_gods 以來源 ID 對上）。回傳是否成功。
func add_god(god_id: String) -> bool:
	if god != null and god.id == god_id:
		god.refine = mini(god.refine + 1, int(_gods_config.get("max_refine", 0)))
		god.on_attach(self)
		return true
	var data: Dictionary = god_table.get(god_id, {})
	var created: GodModifier = GodModifier.create(data)
	if created == null:
		return false
	if god != null:
		var previous: SkillInstance = skills.get_skill(god.skill_id)
		if previous != null:
			previous.god = null
		# 換掉的神祇留下的護盾（馬格尼）跟著消失。
		run.shield = 0.0
	god = created
	var skill: SkillInstance = skills.get_skill(god.skill_id)
	if skill != null:
		skill.god = god
	god.on_attach(self)
	return true


# ---- 寶箱與局內道具 ----


## 取得（或升級）一件道具並立即生效。回傳是否成功（道具欄已滿且不是已持有的道具時失敗）。
func add_item(item_id: String, value: float, quality: int) -> bool:
	if not inventory.add(item_id, value, quality):
		return false
	inventory.apply_to(stats.block, item_id)
	_refresh_item_effects()
	return true


## 道具或一般神祇改變後：範圍加成給每個技能、射程加成給近戰普攻、重算最大 HP
## （最大 HP 增加的部分同時補進目前 HP）。範圍與射程加成的道具、天賦部分先過來源曲線（by_source）。
func _refresh_item_effects() -> void:
	var reach: float = stats.scales.stat_bonus(stats.block, StatIds.MELEE_RANGE_BONUS)
	attack.set_reach_bonus(reach if attack.is_melee() else 0.0)
	var area: float = stats.scales.stat_bonus(stats.block, StatIds.AREA_BONUS)
	for skill: SkillInstance in skills.skills:
		skill.area_bonus = area
	var before: float = run.max_hp
	refresh_stats()
	if run.max_hp > before:
		run.heal(run.max_hp - before)


## 打開玩家踩著的寶箱：碎銀夠而且抽得出卡才扣錢並打開（戰鬥停止等選卡）；不夠就記下
## step_chest_denied。回傳是否打開。
func try_open_chest() -> bool:
	var index: int = chests.touching_index()
	if index == ChestField.NONE:
		return false
	var price: int = chests.price()
	if silver < float(price):
		step_chest_denied = true
		return false
	var cards: Array[DraftCard] = DraftPool.draw_items(
		draft_context(),
		loot_rng,
		int(_chest_config.get("cards", 3)),
		float(_items_config.get("item_weight", 1.0))
	)
	if cards.is_empty():
		return false
	silver -= float(price)
	last_chest_price = price
	chests.take(index)
	chest_cards = cards
	return true


## 角色數值改變（增益、除錯面板改素質、套用角色檔）後重算最大 HP，並把永久裝備的詞綴（移動速度：過曲線、
## 貫穿、指定技能傷害）同步到移動與技能、魔物卡片的「對某種怪的傷害」同步到 HitLog。
func refresh_stats() -> void:
	run.refresh_max_hp(stats.max_hp(base_level, 1))
	# 拾取範圍加成（寵物幼渡鴉）：魂晶與碎銀的吸取範圍。
	var pickup_scale: float = 1.0 + stats.bonus(StatIds.PICKUP_RADIUS)
	pickups.radius_scale = pickup_scale
	silver_pickups.radius_scale = pickup_scale
	var move_bonus: float = stats.scales.stat_bonus(stats.block, StatIds.MOVE_SPEED_BONUS)
	motor.move_speed = motor.base_move_speed * (1.0 + stats.scales.move_speed(move_bonus))
	attack.gear_pierce = stats.bonus(StatIds.PIERCE_BONUS)
	attack.pierce_cap = stats.caps.limit_or(StatCaps.PIERCE_CHANCE, 1.0)
	attack.set_damage_bonus(stats.bonus(StatIds.skill_damage(attack.id)))
	for skill: SkillInstance in skills.skills:
		_sync_skill_bonuses(skill)
	_refresh_type_multipliers()


## 套用天賦（07-talents.md）：數值修正（來源 talent:<節點>）、卡池的綠框技能、普攻的被動
## （橫掃；迴旋刃舞把扇形改成整圈、波及再加成）、技能的天賦詞條與命中效果、條件式修正與金框。
## 換掉之前的天賦（可以重複呼叫）。passive_table：data/classes/ 的 passives（GameData.passives）。
## 要在套用永久裝備之後呼叫（武器限制看目前的武器與盾牌，loadout 由呼叫端依此建立）。
func apply_talents(
	loadout: TalentLoadout, passive_table: Dictionary, low_hp_threshold: float
) -> void:
	stats.block.remove_by_source_prefix(TalentLoadout.SOURCE_PREFIX)
	stats.block.remove_by_source(TalentRuntime.SOURCE)
	for modifier: Modifier in loadout.modifiers:
		stats.block.add_modifier(modifier)
	talents = loadout
	talent_runtime = TalentRuntime.new(loadout, low_hp_threshold)
	unlocked_skills = loadout.unlocked_skills.duplicate()
	for passive_id: Variant in passive_table:
		attack.set_passive(passive_table[passive_id], int(loadout.passives.get(passive_id, 0)))
	var dance: Dictionary = loadout.keystone("blade_dance")
	if not dance.is_empty() and attack.cleave_ratio > 0.0:
		attack.cleave_half_arc = deg_to_rad(float(dance.get("arc_deg", 0.0))) * 0.5
		attack.cleave_ratio += float(dance.get("ratio_bonus", 0.0))
	attack.talent_affixes = loadout.affixes_for(attack.id)
	var torrent: Dictionary = loadout.keystone(TalentRuntime.KEYSTONE_TORRENT)
	attack.pierce_ramp = float(torrent.get("per_pierce", 0.0))
	for skill: SkillInstance in skills.skills:
		skill.talent_affixes = loadout.affixes_for(skill.id)
	_refresh_item_effects()


## 沒有登入角色時（直接開遠征場景、headless 測試）穿職業的初始裝備（data/classes/ 的 starter_gear；
## 沒有這個欄位的測試資料不穿）。有角色時由 Arena.apply_character 換成角色穿著的裝備。
func _apply_starter_gear(class_data: Dictionary) -> void:
	var starter: Variant = class_data.get("starter_gear", [])
	if not starter is Array or (starter as Array).is_empty():
		return
	var catalog: GearCatalog = GearCatalog.from_game_data()
	GearLoadout.apply(
		stats, GearGenerator.new(catalog).starter_gear(class_data), catalog, class_data
	)


## 屬性相剋與魔物卡片的「對某種怪的傷害」（03-formulas.md 第 26 節、第 16.1 節）：TypeMultipliers。
func _refresh_type_multipliers() -> void:
	TypeMultipliers.fill(hits, stats, _type_races, type_rank_ids, _type_elements, _element_chart)
	resists.refresh(stats)
	# 天賦 M5 與碎冰：依目標狀態的加成、對凍結中的怪必定爆擊。
	hits.bonus_vs_chilled = stats.bonus(StatIds.damage_vs_status(StatIds.STATUS_CHILLED))
	hits.bonus_vs_frozen = stats.bonus(StatIds.damage_vs_status(StatIds.STATUS_FROZEN))
	hits.bonus_vs_burning = stats.bonus(StatIds.damage_vs_status(StatIds.STATUS_BURNING))
	var shatter: bool = talents != null and talents.has_keystone(TalentRuntime.KEYSTONE_SHATTER)
	hits.frozen_crit_multiplier = stats.crit_damage() if shatter else 0.0


## 永久裝備給這個技能的貫穿與傷害加成，以及範圍與射程的曲線（stats.scales）。
func _sync_skill_bonuses(skill: SkillInstance) -> void:
	skill.scales = stats.scales
	skill.pierce_bonus = stats.bonus(StatIds.PIERCE_BONUS)
	skill.pierce_cap = stats.caps.limit_or(StatCaps.PIERCE_CHANCE, 1.0)
	skill.gear_damage_bonus = stats.bonus(StatIds.skill_damage(skill.id))


## 世界亂數的種子改變後，讓戰鬥亂數跟著重新衍生（情境固定種子時用）。
func reseed_combat() -> void:
	combat_rng.seed = rng.seed + COMBAT_SEED_OFFSET
	draft_rng.seed = rng.seed + DRAFT_SEED_OFFSET
	loot_rng.seed = rng.seed + LOOT_SEED_OFFSET
	meat_rng.seed = rng.seed + MEAT_SEED_OFFSET
	potion_rng.seed = rng.seed + POTION_SEED_OFFSET
	gear_rng.seed = rng.seed + GEAR_SEED_OFFSET
	if pet_eggs != null:
		pet_eggs.rng.seed = rng.seed + PET_SEED_OFFSET
	if map_hazards != null:
		map_hazards.rng.seed = rng.seed + HAZARD_SEED_OFFSET


static func _section(balance: Dictionary, key: String) -> Dictionary:
	var section: Variant = balance.get(key, {})
	if section is Dictionary:
		return section
	push_error("[Battle] 缺少平衡區段：%s" % key)
	return {}
