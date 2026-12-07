class_name Arena
extends Node3D
## 灰盒戰鬥場景：依地圖資料建出地面與障礙物，處理玩家移動輸入，讓鏡頭跟隨，
## 每幀推進戰鬥（Battle：怪群、普攻、投射物、魂晶、本局等級），並把狀態畫出來；
## 玩家死亡、通關或放棄遠征時顯示結算：從主城出發的遠征把經驗存進角色檔、可返回號角堡或再次遠征；
## 直接開場景（沒有登入角色）時可選職業重新開始。Esc 暫停（暫停時不推進戰鬥）。
## 每局隨機一個時段與天氣（RunAmbience，純視覺）；室內地圖（地圖檔有 lighting）用固定的光照，
## 另外有礦燈與跟著玩家的光源（MapDressing）。
## 試煉場（地圖檔標 proving_grounds，ProvingGrounds）：左側多一個設定面板，傷害統計預設打開；
## 結算不存檔、放棄時直接回主城、換職業時重新載入試煉場。
##
## 邏輯都在 Battle 與它底下的 RefCounted（XZ 平面的 Vector2），
## 本腳本只負責輸入、每幀的呼叫順序，以及把邏輯狀態畫出來。
## 直接啟動：Godot --path . res://game/arena/arena.tscn [-- --class=mage] [--start-skill=<技能 ID>|none]
## 職業的決定順序：requested_class_id（重新開始與情境用）→ 命令列 --class=<ID> → class_id。
## 起手技能（07-talents.md 第 9 節）：命令列 --start-skill= → 角色檔的選擇 → 沒有角色時職業的預設
## （default_start_skill 為 false 時不帶：情境的預設）。

const ACTION_LEFT: StringName = &"move_left"
const ACTION_RIGHT: StringName = &"move_right"
const ACTION_UP: StringName = &"move_up"
const ACTION_DOWN: StringName = &"move_down"
const ACTION_CLICK: StringName = &"move_click"
## 灰盒色碼（05-art-direction.md）：障礙物為深灰。
const OBSTACLE_COLOR: Color = Color(0.25, 0.25, 0.27)
## 地面往地圖外多鋪的寬度：鏡頭夾限後畫面上方兩角會照到地圖外（見 FollowCamera），
## 外圍以較暗的地面顯示，不露出背景。
const GROUND_PADDING: float = 30.0
## 命令列指定職業、地圖的參數（放在 -- 之後）。
const CLASS_ARG_PREFIX: String = "--class="
const MAP_ARG_PREFIX: String = "--map="
const START_SKILL_ARG_PREFIX: String = "--start-skill="
## 角色試作的外觀（PilotAvatar）取代灰盒膠囊；只在模型檔存在時有效（試作分支）。
const PILOT_MODEL_ARG: String = "--pilot_model"
## 怪物試作的 UV2 VAT 外觀（EnemyView）、頭目骨架外觀（BossView）與陰影模式（試作分支）。
const MOB_VAT_ARG: String = "--mob_vat"
const BOSS_MODEL_ARG: String = "--boss_model"
const SPAWN_BOSS_ARG_PREFIX: String = "--spawn_boss="
const MOB_SHADOW_ARG_PREFIX: String = "--mob_shadow="
## 測試地圖（長牆、窄縫、測試怪；情境預設用它，見 AutoTestScenario）。
const TEST_MAP_ID: String = "map_test_arena"
## 橫掃扇形的顏色（半透明）。
const SWING_COLOR: Color = Color(1.0, 0.92, 0.6, 0.4)
const SWING_SEGMENTS: int = 24
const SWING_HEIGHT: float = 0.06
## 玩家受擊時身體閃紅。
const HURT_COLOR: Color = Color(1.0, 0.15, 0.1)
const HURT_FLASH_TIME: float = 0.15
## view_timings 的索引：上一幀各顯示同步的耗時（微秒）。
const VIEW_TIMING_ENEMIES: int = 0
const VIEW_TIMING_PROJECTILES: int = 1
const VIEW_TIMING_PICKUPS: int = 2
const VIEW_TIMING_DAMAGE_NUMBERS: int = 3
const VIEW_TIMING_HUD: int = 4
const VIEW_TIMING_SKILLS: int = 5
const VIEW_TIMING_COUNT: int = 6
const VIEW_TIMING_LABELS: PackedStringArray = ["怪物顯示", "投射物顯示", "魂晶顯示", "傷害數字顯示", "HUD 與玩家", "技能顯示"]
## 時段與天氣的亂數 = 世界亂數的種子 + 這個值（不消耗戰鬥的亂數）。
const AMBIENCE_SEED_OFFSET: int = 40009

## 下一次載入場景時要用的職業（重新開始、情境指定）；用過即清空。
static var requested_class_id: String = ""
## 升級三選一。正式遊玩開啟；情境要在載入場景前自己決定（重新載入場景後仍保留）。
static var level_up_draft: bool = true
## 寶箱與局內道具（碎銀、磁鐵、寶箱）。正式遊玩開啟；會打怪的情境要自己決定（多數關閉，
## 以免寶箱暫停戰鬥、碎銀改變拾取物的數量）。
static var run_loot: bool = true
## 烤肉（掉落、45 秒保底、回復）。正式遊玩開啟；既有的情境關閉（回歸數字不變），新的情境自己決定。
static var run_meat: bool = true
## 不是空字串時，每次載入場景都用這張地圖（情境用；重新開始後仍保留）。優先於命令列 --map= 與 map_id。
static var map_override: String = ""
## 下一次載入場景要用的地圖（主城出發時指定，讀一次就清掉）。優先於命令列 --map= 與 map_id。
static var requested_map_id: String = ""
## 下一次載入場景要用的難度滑桿位置（DifficultySettings.to_dict()；統領出發時指定，讀一次就清掉）。
static var requested_difficulty: Dictionary = {}
## 沒有登入角色時要不要帶職業預設的起手技能。直接開遠征場景時 true；情境基底設為 false
## （既有情境都假設開局技能欄是空的），要帶的情境自己打開或用 --start-skill=。
static var default_start_skill: bool = true

## 要載入的地圖 ID（data/world/maps/<ID>.json）。決定順序：map_override → 命令列 --map=<ID> → 這個值。
@export var map_id: String = "map_ashen_marches"
## 預設職業（沒有其他指定時）。
@export var class_id: String = "swordsman"

## 碎銀、磁鐵、寶箱的顯示。
var loot_view: LootView
## 出戰寵物的灰盒（沒帶寵物時 null）。
var pet_view: PetView = null
## 敵方投射物、頭目的預警範圍、定點防守的烽火圈。
var threat_view: ThreatView
## 頭目與災主的獨立骨架呈現（未啟用正式頭目模型時仍存在但閒置）。
var boss_view: BossView
## 靈異礦車（地圖有 hazards.ghost_carts 時；否則 null）。
var cart_view: GhostCartView = null
## 灰燼風暴的畫面（地圖有 hazards.ash_storm 時；否則 null）。
var storm_view: AshStormView = null
## 戰鬥邏輯。下面幾個是 battle 底下的物件，方便情境直接取用。
var battle: Battle
## 地圖邏輯。
var map: ArenaMap
## 玩家移動邏輯。
var motor: PlayerMotor
## 本場戰鬥的亂數來源（生成器等共用）。情境可以改 rng.seed 以固定結果。
var rng: Rng = Rng.new()
## 怪群邏輯。
var enemies: EnemyManager
## 怪物生成器。把 spawner.enabled 設為 false 可停止自動生成。
var spawner: EnemySpawner
## 設定後由它決定移動方向，取代鍵盤輸入（情境與 bot 用）。
var autopilot: KiteBot = null
## 上一幀各顯示同步的耗時（微秒），索引見 VIEW_TIMING_*。
var view_timings: PackedInt32Array = []
## 除錯面板（只在開發版建立，否則為 null）。
var debug_panel: DebugPanel = null
## 角色試作的外觀（命令列 --pilot_model 或情境 pilot_character 設定）；null = 灰盒膠囊。
var pilot_avatar: PilotAvatar = null
## 這一局的時段與天氣。
var ambience: RunAmbience
## 格子版面的軌道、礦燈與室內的玩家光源。
var dressing: MapDressing
## 這一局的難度滑桿（統領介面指定；沒有指定時是預設難度）。
var difficulty: DifficultySettings
## 試煉場（SX-18）與它的設定面板（不是試煉場時 null）。
var proving: bool = false
var proving_panel: ProvingPanel = null

var _pilot_attacks: int = 0
var _turn_rate: float = 0.0
var _swing_show_time: float = 0.0
var _swing_timer: float = 0.0
## 目前扇形網格的半角（-1 = 還沒建立）與已顯示過的橫掃次數。
var _swing_half_arc: float = -1.0
var _seen_cleaves: int = 0
var _hurt_timer: float = 0.0
var _body_material: StandardMaterial3D
var _result_shown: bool = false
## 這張地圖的災主（結算的「已討伐」）。
var _calamity_id: String = ""

@onready var camera: FollowCamera = %Camera
@onready var hud: BattleHud = %Hud
@onready var _player_view: Node3D = %Player
@onready var _player_body: MeshInstance3D = %Player.get_node("Body")
@onready var _weapon: MeshInstance3D = %Player.get_node("Weapon")
@onready var _ground: MeshInstance3D = %Ground
@onready var _obstacles: Node3D = %Obstacles
@onready var _destination_marker: Node3D = %DestinationMarker
@onready var _enemy_view: EnemyView = %Enemies
@onready var _projectile_view: ProjectileView = %Projectiles
@onready var _pickup_view: PickupView = %Pickups
@onready var _damage_number_view: DamageNumberView = %DamageNumbers
@onready var _swing: MeshInstance3D = %Swing
@onready var _skill_view: SkillView = %SkillView
@onready var _environment: Environment = ($WorldEnvironment as WorldEnvironment).environment
@onready var _sun: DirectionalLight3D = $Sun


func _ready() -> void:
	view_timings.resize(VIEW_TIMING_COUNT)
	class_id = resolve_class_id(class_id)
	print("[Arena] 職業：%s" % class_id)
	var class_data: Dictionary = GameData.get_class_data(class_id)
	map_id = resolve_map_id(map_id)
	var map_data: Dictionary = GameData.get_map(map_id)
	map = ArenaMap.from_layout(map_data.get("layout", {}))
	battle = Battle.new(
		map, class_data, GameData.map_monsters(map_id), GameData.balance, rng, GameData.skills
	)
	battle.affix_table = GameData.affixes
	battle.draft_enabled = level_up_draft
	battle.loot_enabled = run_loot
	battle.meat_enabled = run_meat
	battle.set_item_table(GameData.run_items)
	battle.god_table = GameData.gods
	var from_character: bool = (
		Session.has_character()
		and apply_character(battle, Session.character, SaveManager.account())
	)
	# 抽選特權的每局次數：有角色時用帳號在吟遊史官升級的等級；沒有角色時是 平衡區段 的初始值。
	if from_character:
		PrivilegeShop.apply(
			battle.privileges, SaveManager.account(), GameData.get_balance_section("privileges")
		)
		# 寵物：寵物蛋的掉落與出戰的寵物（沒有角色時都沒有，情境與測試的序列不變）。
		apply_pet(battle, Session.character, SaveManager.account())
	difficulty = DifficultySettings.new(GameData.get_balance_section("difficulty"))
	difficulty.load_positions(requested_difficulty)
	requested_difficulty = {}
	battle.gear_drops = make_gear_drops(map_id, class_id, difficulty.loot_bonus(), battle.gear_rng)
	# 有波次表的地圖由生成導演接手生成；測試地圖沿用 EnemySpawner 的定時生成。
	if map_data.has("waves"):
		battle.director = SpawnDirector.new(battle, map_data, GameData.balance, difficulty)
	MapHazards.attach(battle, map_data)
	proving = ProvingGrounds.is_proving(map_data)
	if proving:
		ProvingGrounds.setup(battle, map_data, GameData.balance)
	for entry: Variant in map_data.get("bosses", []):
		if entry is Dictionary and bool((entry as Dictionary).get("calamity", false)):
			_calamity_id = str((entry as Dictionary).get("id", ""))
	# 普攻的被動：有角色時由天賦給（apply_character）；沒有角色（直接開遠征場景、情境）時
	# 照舊用職業資料的暫用值（預設空 = 單體普攻）。
	var passives: Variant = class_data.get("pre_talent_passives", {})
	if not from_character and passives is Dictionary:
		battle.attack.apply_passives(GameData.passives, passives)
	var start_skill: String = resolve_start_skill(
		class_data,
		Session.character if from_character else {},
		battle.stats.weapon_class,
		battle.stats.has_shield
	)
	if not start_skill.is_empty():
		battle.learn_skill(GameData.get_skill(start_skill))
	print("[Arena] 起手技能：%s" % (start_skill if not start_skill.is_empty() else "（無）"))
	motor = battle.motor
	enemies = battle.enemies
	spawner = battle.spawner
	_turn_rate = float(GameData.get_balance_section("player").get("turn_rate", 0.0))
	_swing_show_time = float(GameData.get_balance_section("combat").get("swing_show_time", 0.0))
	_build_ground()
	_build_obstacles(map_data.get("greybox_colors", {}))
	_build_player(class_data)
	if OS.get_cmdline_user_args().has(PILOT_MODEL_ARG):
		_build_pilot_avatar()
	dressing = MapDressing.new()
	dressing.name = "Dressing"
	add_child(dressing)
	dressing.setup(map, map_data, _player_view)
	_build_swing()
	camera.configure(GameData.get_balance_section("camera"), map.bounds)
	camera.snap_to(motor.position)
	_apply_mob_view_args()
	_enemy_view.setup(enemies, battle.roster, map.bounds)
	boss_view = BossView.new()
	boss_view.name = "Bosses"
	add_child(boss_view)
	boss_view.setup(battle, battle.roster)
	_spawn_requested_boss()
	_projectile_view.setup(battle.projectiles, map.bounds)
	_pickup_view.setup(battle.pickups, map.bounds)
	loot_view = LootView.new()
	loot_view.name = "Loot"
	add_child(loot_view)
	loot_view.setup(battle, map.bounds)
	if battle.pet != null:
		pet_view = PetView.new()
		pet_view.name = "Pet"
		add_child(pet_view)
		pet_view.setup(battle.pet, PetKeeper.from_game_data())
	threat_view = ThreatView.new()
	threat_view.name = "Threats"
	add_child(threat_view)
	threat_view.setup(battle, map.bounds)
	if battle.map_hazards != null and battle.map_hazards.carts != null:
		cart_view = GhostCartView.new()
		cart_view.name = "GhostCarts"
		add_child(cart_view)
		var cart_config: Dictionary = map_data.get("hazards", {}).get(
			MapHazards.KEY_GHOST_CARTS, {}
		)
		cart_view.setup(battle.map_hazards.carts, str(cart_config.get("color", "")))
	if battle.map_hazards != null and battle.map_hazards.storm != null:
		storm_view = AshStormView.new()
		storm_view.name = "AshStorm"
		add_child(storm_view)
		var storm_config: Dictionary = map_data.get("hazards", {}).get(MapHazards.KEY_ASH_STORM, {})
		storm_view.setup(self, battle.map_hazards.storm, storm_config, _environment, _sun)
	_damage_number_view.setup(battle.damage_numbers)
	_skill_view.setup(battle)
	if OS.is_debug_build():
		debug_panel = DebugPanel.new()
		debug_panel.battle = battle
		add_child(debug_panel)
	hud.restart_requested.connect(restart)
	hud.abandon_requested.connect(abandon)
	hud.hub_requested.connect(Session.enter_hub)
	hud.retry_requested.connect(Session.retry_expedition)
	hud.bind(battle, class_id, map_id)
	if Session.has_character():
		hud.player_frame.set_display_name(str(Session.character.get("name", "")))
	hud.bind_camera(camera)
	if proving:
		_build_proving_panel(map_data)
	var lighting: Dictionary = map_data.get("lighting", {})
	if lighting.is_empty():
		_apply_ambience(
			RunAmbience.pick(_ambience_config(), Rng.new(rng.seed + AMBIENCE_SEED_OFFSET))
		)
	else:
		_apply_ambience(RunAmbience.from_lighting(lighting))
	_player_view.rotation.y = facing_to_yaw(motor.facing)
	_update_views(0.0)
	hud.update_from(battle.run)


## 這一局的永久裝備與卡片掉落：地圖要在 data/world/expeditions.json 而且有掉落階級（測試地圖沒有 = 不掉）。
static func make_gear_drops(
	target_map_id: String, target_class_id: String, loot_bonus: float, gear_rng: Rng
) -> GearDrops:
	var catalog: MapCatalog = MapCatalog.from_data(GameData.expeditions)
	var index: int = catalog.index_of(target_map_id)
	if index < 0:
		return null
	var tiers: Vector2i = catalog.gear_tiers(index)
	if tiers == Vector2i.ZERO:
		return null
	return GearDrops.new(
		GameData.get_balance_section("loot").merged(GameData.get_balance_section("quality")),
		GearGenerator.new(GearCatalog.from_game_data()),
		target_class_id,
		tiers,
		loot_bonus,
		gear_rng
	)


## 決定這一場的職業：requested_class_id → 命令列 --class=<ID> → fallback。
## 指定的職業不存在時回報錯誤並改用 fallback。
static func resolve_class_id(fallback: String) -> String:
	var chosen: String = requested_class_id
	requested_class_id = ""
	if chosen.is_empty():
		for arg: String in OS.get_cmdline_user_args():
			if arg.begins_with(CLASS_ARG_PREFIX):
				chosen = arg.substr(CLASS_ARG_PREFIX.length())
	if chosen.is_empty():
		return fallback
	for entry: Dictionary in GameData.classes:
		if str(entry.get("id", "")) == chosen:
			return chosen
	push_error("[Arena] 沒有這個職業：%s，改用 %s" % [chosen, fallback])
	return fallback


## 決定這一場的起手技能：命令列 --start-skill=<ID>（none = 不帶）→ 有角色（character 不是空的）時角色檔的選擇
## （StartSkill.resolve：已經不能選時用職業預設）→ 沒有角色時職業的預設（default_start_skill 為 false 時不帶）。
## 回傳空字串 = 不帶。指定的技能不能用（不是這個職業的、放不出來）時回報錯誤並不帶。
static func resolve_start_skill(
	class_data: Dictionary, character: Dictionary, weapon_class: String, has_shield: bool
) -> String:
	var requested: String = ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with(START_SKILL_ARG_PREFIX):
			requested = arg.substr(START_SKILL_ARG_PREFIX.length())
	if requested == StartSkill.NONE:
		return ""
	var default_id: String = str(class_data.get(StartSkill.DEFAULT_KEY, ""))
	if not character.is_empty():
		var choices: PackedStringArray = StartSkill.options_for_character(
			character, class_data, GameData.skills, weapon_class, has_shield
		)
		if requested.is_empty():
			var saved: String = StartSkill.saved_of(character)
			# 情境（default_start_skill = false）的角色沒選過時不帶，以免既有情境的數字改變。
			if saved.is_empty() and not default_start_skill:
				return ""
			return StartSkill.resolve(saved, choices, default_id)
		if choices.has(requested):
			return requested
		push_error("[Arena] 起手技能不能用：%s" % requested)
		return ""
	if requested.is_empty():
		return default_id if default_start_skill else ""
	var data: Dictionary = GameData.get_skill(requested)
	if str(data.get("class", "")) != str(class_data.get("id", "")):
		push_error("[Arena] 起手技能不是這個職業的：%s" % requested)
		return ""
	return requested


## 決定這一場的地圖：map_override → requested_map_id → 命令列 --map=<ID> → fallback。
## 不存在的地圖回報錯誤並改用 fallback。
static func resolve_map_id(fallback: String) -> String:
	var chosen: String = map_override
	if chosen.is_empty():
		chosen = requested_map_id
	requested_map_id = ""
	if chosen.is_empty():
		for arg: String in OS.get_cmdline_user_args():
			if arg.begins_with(MAP_ARG_PREFIX):
				chosen = arg.substr(MAP_ARG_PREFIX.length())
	if chosen.is_empty():
		return fallback
	if GameData.maps.has(chosen):
		return chosen
	push_error("[Arena] 沒有這張地圖：%s，改用 %s" % [chosen, fallback])
	return fallback


## 遠征使用角色的真實素質、Base 等級（取代階段 3 的固定範本）與穿著的永久裝備（
## account 是帳號檔：倉庫在那裡）。職業不同時不套用（角色檔是另一個職業的，例如情境以 --class 指定）。
## 還沒拿過初始裝備的角色先發放（只改記憶體，結算時隨角色檔與帳號檔一起存）。接著套用天賦。
## 套用後 HP 補滿。回傳是否套用（職業不同時 false，呼叫端改用職業的暫用被動）。
static func apply_character(target: Battle, character: Dictionary, account: Dictionary) -> bool:
	if str(character.get(CharacterSheet.KEY_CLASS_ID, "")) != target.class_id:
		return false
	var config: Dictionary = GameData.get_balance_section("attributes")
	CharacterSheet.set_attributes(
		target.stats.block, CharacterSheet.attributes_of(character, config)
	)
	var catalog: GearCatalog = GearCatalog.from_game_data()
	var class_data: Dictionary = GameData.get_class_data(target.class_id)
	GearLoadout.grant_starter_gear(account, character, class_data, GearGenerator.new(catalog))
	GearLoadout.apply(target.stats, GearLoadout.worn_items(account, character), catalog, class_data)
	target.base_level = maxi(1, int(character.get(CharacterSheet.KEY_BASE_LEVEL, 1)))
	# 天賦：武器限制看剛套用的裝備；不合法的配點整個重置（07-talents.md 第 1 節）。
	# 還沒有天賦資料的職業照舊用職業資料的暫用解鎖與被動（兩個職業都有資料後只是保險）。
	var tree: TalentTree = TalentTree.from_game_data(target.class_id)
	if tree.nodes.is_empty():
		var passives: Variant = class_data.get("pre_talent_passives", {})
		if passives is Dictionary:
			target.attack.apply_passives(GameData.passives, passives)
	else:
		tree.sanitize(character)
		target.apply_talents(
			TalentLoadout.build(
				tree,
				TalentTree.talents_of(character),
				target.stats.weapon_class,
				target.stats.has_shield
			),
			GameData.passives,
			tree.low_hp_threshold
		)
	target.refresh_stats()
	target.run.hp = target.run.max_hp
	return true


## 寵物：建立寵物蛋的掉落（帳號還沒有的寵物）；角色有出戰的寵物時把數值類效果加進角色
## （來源 pet:<ID>，HP 補滿）並讓牠跟著出征。
static func apply_pet(target: Battle, character: Dictionary, account: Dictionary) -> void:
	var keeper: PetKeeper = PetKeeper.from_game_data()
	target.pet_eggs = PetEggs.new(
		keeper, PetKeeper.owned_ids(account), Rng.new(target.rng.seed + Battle.PET_SEED_OFFSET)
	)
	var id: String = PetKeeper.active_of(character, account)
	if id.is_empty():
		return
	var pet: Dictionary = PetKeeper.entry(account, id)
	for modifier: Modifier in keeper.stat_modifiers(pet):
		target.stats.block.add_modifier(modifier)
	target.refresh_stats()
	target.run.hp = target.run.max_hp
	target.pet = PetCompanion.new(keeper, pet, target.motor.position)


## 指定時段與天氣（情境截圖用；ID 見 平衡區段 ambience）。
func set_ambience(time_id: String, weather_id: String) -> void:
	_apply_ambience(RunAmbience.make(_ambience_config(), time_id, weather_id))


## 放棄遠征（暫停選單確認後）：戰鬥結束，下一幀顯示結算。試煉場有登入角色時直接回主城。
func abandon() -> void:
	if proving and Session.has_character():
		Session.enter_hub()
		return
	if not battle.is_over():
		battle.run.abandoned = true


func _apply_ambience(chosen: RunAmbience) -> void:
	ambience = chosen
	ambience.apply(_environment, _sun)
	hud.set_ambience(ambience.label())


static func _ambience_config() -> Dictionary:
	return GameData.get_balance_section("ambience")


## 以 next_class_id 重新開始（重新載入場景，局內狀態全部重置）。試煉場重新開始時仍是試煉場。
func restart(next_class_id: String) -> void:
	requested_class_id = next_class_id
	if proving:
		requested_map_id = map_id
	get_tree().reload_current_scene()


func _unhandled_input(event: InputEvent) -> void:
	if battle.is_over() or not event.is_action_pressed(ACTION_CLICK):
		return
	var mouse: InputEventMouseButton = event as InputEventMouseButton
	if mouse == null:
		return
	var hit: Variant = screen_to_ground(mouse.position)
	if hit is Vector2:
		motor.set_destination(hit)
		get_viewport().set_input_as_handled()


func _process(frame_delta: float) -> void:
	# 暫停選單開著時戰鬥、計時、特效都不前進（畫面照常重畫）。
	var delta: float = 0.0 if hud.is_paused() else frame_delta
	if delta > 0.0:
		var input_direction: Vector2 = (
			autopilot.decide(battle, delta)
			if autopilot != null
			else Input.get_vector(ACTION_LEFT, ACTION_RIGHT, ACTION_UP, ACTION_DOWN)
		)
		battle.move_player(input_direction, delta)
		camera.follow(motor.position, delta)
		battle.step(delta, camera.view_bounds())
	var clock: int = Time.get_ticks_usec()
	_enemy_view.sync(delta, motor.position)
	boss_view.sync(delta)
	clock = _view_lap(VIEW_TIMING_ENEMIES, clock)
	_projectile_view.sync()
	clock = _view_lap(VIEW_TIMING_PROJECTILES, clock)
	_pickup_view.sync()
	loot_view.sync(delta)
	if pet_view != null:
		pet_view.sync(delta)
	threat_view.sync()
	if cart_view != null:
		cart_view.sync(delta)
	if storm_view != null:
		storm_view.sync()
	clock = _view_lap(VIEW_TIMING_PICKUPS, clock)
	_damage_number_view.sync()
	clock = _view_lap(VIEW_TIMING_DAMAGE_NUMBERS, clock)
	_update_views(delta)
	hud.update_from(battle.run)
	clock = _view_lap(VIEW_TIMING_HUD, clock)
	_skill_view.sync()
	_view_lap(VIEW_TIMING_SKILLS, clock)
	if battle.is_over() and not _result_shown:
		_result_shown = true
		motor.clear_destination()
		var settlement: Dictionary = settle()
		hud.show_result(battle.run, class_id, _calamity_id, settlement, battle.drop_field.collected)
		# 試煉場不結算（顯示重新開始按鈕）；有登入角色時另外給「返回號角堡」。
		if proving and Session.has_character():
			hud.result_panel.hub_button.visible = true


## 遠征結算：有登入角色時把經驗、撿到的裝備與卡片存進存檔（Session.settle_expedition），
## 回傳結算摘要加上這一局的戰利品加成（loot_bonus）；沒有角色時回傳空字典（結算畫面顯示重新開始按鈕）。
## 通關時地上剩下的裝備與卡片全部自動撿起（陣亡、放棄時不算）。試煉場不結算（回傳空字典）。
func settle() -> Dictionary:
	if proving:
		return {}
	if battle.run.cleared:
		battle.drop_field.collect_all()
	var summary: Dictionary = Session.settle_expedition(
		battle.run.total_xp,
		battle.run.cleared,
		map_id,
		battle.drop_field.collected,
		battle.run.kills,
		battle.run.slain
	)
	if not summary.is_empty():
		summary[ResultPanel.KEY_LOOT_BONUS] = difficulty.loot_bonus()
		summary[ResultPanel.KEY_MAP_ID] = map_id
	return summary


func _build_proving_panel(map_data: Dictionary) -> void:
	proving_panel = ProvingPanel.new()
	proving_panel.name = "ProvingPanel"
	add_child(proving_panel)
	proving_panel.setup(battle, ProvingGrounds.config_of(map_data))
	proving_panel.class_requested.connect(restart)
	proving_panel.leave_requested.connect(_leave_proving)
	if not hud.stats_panel.visible:
		hud.stats_panel.toggle()


## 離開試煉場：有登入角色時回主城；沒有時（直接開場景）結束這一局，顯示重新開始。
func _leave_proving() -> void:
	if Session.has_character():
		Session.enter_hub()
	elif not battle.is_over():
		battle.run.abandoned = true


func _view_lap(stage: int, since: int) -> int:
	var now: int = Time.get_ticks_usec()
	view_timings[stage] = now - since
	return now


## 畫面座標（視埠座標）→ 地面上的 XZ 位置；照不到地面時回傳 null。
func screen_to_ground(screen_point: Vector2) -> Variant:
	var origin: Vector3 = camera.project_ray_origin(screen_point)
	var direction: Vector3 = camera.project_ray_normal(screen_point)
	var hit: Variant = Plane(Vector3.UP, 0.0).intersects_ray(origin, direction)
	if hit == null:
		return null
	var point: Vector3 = hit
	return Vector2(point.x, point.z)


## 地面 XZ 位置 → 畫面座標（視埠座標）。
func ground_to_screen(point: Vector2) -> Vector2:
	return camera.unproject_position(Vector3(point.x, 0.0, point.y))


## 朝向向量 → 繞 Y 軸的旋轉角，使節點的前方（-Z）指向該方向。
static func facing_to_yaw(facing: Vector2) -> float:
	return atan2(-facing.x, -facing.y)


func _update_views(delta: float) -> void:
	_player_view.position = Vector3(motor.position.x, 0.0, motor.position.y)
	var target_yaw: float = facing_to_yaw(motor.facing)
	_player_view.rotation.y = lerp_angle(
		_player_view.rotation.y, target_yaw, 1.0 - exp(-_turn_rate * delta)
	)
	_destination_marker.visible = motor.has_destination()
	if _destination_marker.visible:
		var destination: Vector2 = motor.get_destination()
		_destination_marker.position = Vector3(destination.x, 0.0, destination.y)
	_update_swing(delta)
	if pilot_avatar != null:
		pilot_avatar.drive(motor.velocity.length(), delta)
		if battle.attack.attack_count != _pilot_attacks:
			_pilot_attacks = battle.attack.attack_count
			pilot_avatar.cast(battle.attack.interval)
	# 受擊：身體短暫閃紅。
	if battle.step_hits_taken > 0:
		_hurt_timer = HURT_FLASH_TIME
	_hurt_timer = maxf(0.0, _hurt_timer - delta)
	_body_material.emission_enabled = _hurt_timer > 0.0


## 橫掃（普攻的被動）：有這個被動的揮砍出手的那一幀亮起扇形（朝揮出的方向、半徑 = 當時的
## 射程），之後淡出。單體揮砍的光束由 Battle 放進 effects，在 SkillView 顯示。
func _update_swing(delta: float) -> void:
	var attack: BasicAttack = battle.attack
	if attack.cleave_count != _seen_cleaves:
		_seen_cleaves = attack.cleave_count
		_swing_timer = _swing_show_time
		_build_swing_mesh(attack.cleave_half_arc)
		_swing.rotation.y = facing_to_yaw(attack.aim)
		_swing.scale = Vector3(attack.reach, 1.0, attack.reach)
	_swing_timer = maxf(0.0, _swing_timer - delta)
	_swing.position = Vector3(motor.position.x, SWING_HEIGHT, motor.position.y)
	_swing.visible = _swing_timer > 0.0 and _swing_show_time > 0.0
	if _swing.visible:
		_swing.transparency = 1.0 - _swing_timer / _swing_show_time


## 套用命令列的怪物 VAT、頭目獨立骨架與陰影模式開關（情境可另外直接寫靜態屬性）。
static func _apply_mob_view_args() -> void:
	var vat_prefix: String = MOB_VAT_ARG + "="
	var boss_prefix: String = BOSS_MODEL_ARG + "="
	for arg: String in OS.get_cmdline_user_args():
		if arg == MOB_VAT_ARG:
			EnemyView.vat_enabled = true
			BossView.boss_model_enabled = true
		elif arg.begins_with(vat_prefix):
			EnemyView.vat_enabled = true
			EnemyView.vat_fallback_id = arg.substr(vat_prefix.length())
		elif arg == BOSS_MODEL_ARG:
			BossView.boss_model_enabled = true
		elif arg.begins_with(boss_prefix):
			BossView.boss_model_enabled = true
			BossView.boss_fallback_id = arg.substr(boss_prefix.length())
		elif arg.begins_with(MOB_SHADOW_ARG_PREFIX):
			EnemyView.shadow_mode = arg.substr(MOB_SHADOW_ARG_PREFIX.length())


## 若命令列指定 --spawn_boss=<ID>，開局立即在玩家前方召喚該頭目方便試玩檢視。
func _spawn_requested_boss() -> void:
	if battle.director == null:
		return
	for arg: String in OS.get_cmdline_user_args():
		if not arg.begins_with(SPAWN_BOSS_ARG_PREFIX):
			continue
		var boss_id: String = arg.substr(SPAWN_BOSS_ARG_PREFIX.length())
		if enemies.type_index_of(boss_id) < 0:
			push_warning("[Arena] unknown boss id for --spawn_boss: %s" % boss_id)
			continue
		var spot: Vector2 = map.clamp_to_bounds(motor.position + Vector2(0.0, -7.0), 1.5)
		battle.director.place_boss(battle, boss_id, spot)


## 角色試作的外觀取代膠囊與灰盒武器（模型不在時照舊用膠囊）。
func _build_pilot_avatar() -> void:
	if not PilotAvatar.available():
		push_warning("[Arena] pilot model not found: %s" % PilotAvatar.MODEL_PATH)
		return
	var avatar: PilotAvatar = PilotAvatar.new()
	avatar.name = "PilotAvatar"
	_player_view.add_child(avatar)
	var missing: Array[String] = []
	if not avatar.setup(missing):
		push_warning("[Arena] pilot model incomplete: %s" % ", ".join(missing))
		avatar.queue_free()
		return
	_player_body.visible = false
	_weapon.visible = false
	avatar.start_tree()
	pilot_avatar = avatar
	_pilot_attacks = battle.attack.attack_count


## 依職業的灰盒外觀設定身體顏色與武器（05-art-direction.md：劍士藍膠囊 + 灰長方塊，
## 魔法師紫膠囊 + 棕細柱）。膠囊的粗細跟著碰撞半徑（平衡區段 player.radius）。
func _build_player(class_data: Dictionary) -> void:
	(_player_body.mesh as CapsuleMesh).radius = motor.radius
	_body_material = StandardMaterial3D.new()
	_body_material.albedo_color = Color(str(class_data.get("greybox_body_color", "ffffff")))
	_body_material.roughness = 0.6
	_body_material.emission = HURT_COLOR
	_player_body.material_override = _body_material
	var weapon_material: StandardMaterial3D = StandardMaterial3D.new()
	weapon_material.albedo_color = Color(str(class_data.get("greybox_weapon_color", "ffffff")))
	weapon_material.roughness = 0.5
	var weapon_mesh: BoxMesh = BoxMesh.new()
	var size: Variant = class_data.get("greybox_weapon_size", [])
	if size is Array and (size as Array).size() == 3:
		var values: Array = size
		weapon_mesh.size = Vector3(float(values[0]), float(values[1]), float(values[2]))
	_weapon.mesh = weapon_mesh
	_weapon.material_override = weapon_material


## 橫掃的扇形網格：以原點為圓心、半徑 1、半角 half_arc，朝 -Z（節點前方）；顯示時以 scale 放大到
## 實際半徑。半角和上一次相同時不重建。
func _build_swing_mesh(half_arc: float) -> void:
	if is_equal_approx(half_arc, _swing_half_arc):
		return
	_swing_half_arc = half_arc
	var vertices: PackedVector3Array = []
	for segment: int in SWING_SEGMENTS:
		var from: float = lerpf(-half_arc, half_arc, float(segment) / SWING_SEGMENTS)
		var to: float = lerpf(-half_arc, half_arc, float(segment + 1) / SWING_SEGMENTS)
		vertices.append(Vector3.ZERO)
		vertices.append(Vector3(sin(from), 0.0, -cos(from)))
		vertices.append(Vector3(sin(to), 0.0, -cos(to)))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_swing.mesh = mesh


## 橫掃扇形的材質（網格在第一次揮出時依被動的張角建立）。
func _build_swing() -> void:
	_swing.visible = false
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_color = SWING_COLOR
	_swing.material_override = material
	_swing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_ground() -> void:
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = map.bounds.size + Vector2(GROUND_PADDING, GROUND_PADDING) * 2.0
	_ground.mesh = plane
	var center: Vector2 = map.bounds.get_center()
	_ground.position = Vector3(center.x, 0.0, center.y)
	var material: ShaderMaterial = _ground.material_override as ShaderMaterial
	material.set_shader_parameter(&"bounds_min", map.bounds.position)
	material.set_shader_parameter(&"bounds_max", map.bounds.end)


## kind_colors：地圖檔的 greybox_colors（方塊種類 → 色碼，例如礦坑的岩壁與礦車）；沒寫的用深灰。
func _build_obstacles(kind_colors: Dictionary) -> void:
	var material: StandardMaterial3D = _obstacle_material(OBSTACLE_COLOR)
	var kind_materials: Dictionary[String, StandardMaterial3D] = {}
	for kind: Variant in kind_colors:
		kind_materials[str(kind)] = _obstacle_material(Color(str(kind_colors[kind])))
	for i: int in map.boxes.size():
		var rect: Rect2 = map.boxes[i]
		var height: float = map.box_heights[i]
		var box: BoxMesh = BoxMesh.new()
		box.size = Vector3(rect.size.x, height, rect.size.y)
		var center: Vector2 = rect.get_center()
		_add_obstacle_mesh(
			box,
			Vector3(center.x, height * 0.5, center.y),
			kind_materials.get(map.box_kinds[i], material)
		)
	for i: int in map.circle_centers.size():
		var height: float = map.circle_heights[i]
		var cylinder: CylinderMesh = CylinderMesh.new()
		cylinder.top_radius = map.circle_radii[i]
		cylinder.bottom_radius = map.circle_radii[i]
		cylinder.height = height
		var center: Vector2 = map.circle_centers[i]
		_add_obstacle_mesh(cylinder, Vector3(center.x, height * 0.5, center.y), material)


static func _obstacle_material(color: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.9
	return material


func _add_obstacle_mesh(mesh: Mesh, at: Vector3, material: Material) -> void:
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	_obstacles.add_child(instance)
