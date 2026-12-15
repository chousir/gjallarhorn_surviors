class_name Arena
extends Node3D
## 灰盒戰鬥場景：依地圖資料建出地面與障礙物，處理玩家移動輸入，讓鏡頭跟隨，
## 每幀推進戰鬥（Battle：怪群、普攻、投射物、魂晶、本局等級），並把狀態畫出來；
## 玩家死亡、通關或放棄遠征時顯示結算：從主城出發的遠征把經驗存進角色檔、可返回號角堡或再次遠征；
## 直接開場景（沒有登入角色）時可選職業重新開始。Esc 暫停（暫停時不推進戰鬥）。
## 每局隨機一個時段與天氣（RunAmbience，純視覺）；室內地圖（地圖檔有 lighting）用固定的光照，
## 另外有礦燈與跟著玩家的光源（MapDressing）。
## 火山黑日（EventDirector.darkness_target）：靠近未點燃的古代火盆時，太陽與環境光在 dim_fade 秒內漸暗到
## 1 − dim_strength（室內 dim_strength_indoor），戶外地圖玩家身上亮起一盞 lamp_range 的燈；
## 預警與投射物是無光照材質、外框也是，不受影響。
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
## 閃避（空白鍵、左 Shift）。讀事件而不是在 _process 查 Input：介面按鈕用空白鍵確認時事件被介面吃掉，
## 不會傳到這裡，Input 的按下狀態卻照樣會變。
const ACTION_DODGE: StringName = &"dodge"
## 灰盒色碼（05-art-direction.md）：障礙物為深灰。
const OBSTACLE_COLOR: Color = Color(0.25, 0.25, 0.27)
## 地面往地圖外多鋪的寬度：焦點只夾在地圖範圍內，玩家靠邊時畫面會照到地圖外；允許的鏡頭姿勢下
## 照到的地面離焦點最遠 30.3 公尺（docs/reports/3d-terrain-evaluation.md 第 3.4 節），外圍以壓暗、
## 往背景色淡出的地面顯示，不露出背景。
const GROUND_PADDING: float = 40.0
## 命令列指定職業、地圖的參數（放在 -- 之後）。
const CLASS_ARG_PREFIX: String = "--class="
const MAP_ARG_PREFIX: String = "--map="
const START_SKILL_ARG_PREFIX: String = "--start-skill="
## 測試地圖（長牆、窄縫、測試怪；情境預設用它，見 AutoTestScenario）。
const TEST_MAP_ID: String = "map_test_arena"
## 橫掃扇形的顏色（半透明）。
const SWING_COLOR: Color = Color(1.0, 0.92, 0.6, 0.4)
const SWING_SEGMENTS: int = 24
const SWING_HEIGHT: float = 0.06
## 玩家受擊時身體閃紅。
const HURT_COLOR: Color = Color(1.0, 0.15, 0.1)
const HURT_FLASH_TIME: float = 0.15
## 閃避的無敵時間裡身體泛的光（灰盒提示；受擊閃紅優先）。
const INVULNERABLE_COLOR: Color = Color(0.55, 0.85, 1.0)
## view_timings 的索引：上一幀各顯示同步的耗時（微秒）。
const VIEW_TIMING_ENEMIES: int = 0
const VIEW_TIMING_PROJECTILES: int = 1
const VIEW_TIMING_PICKUPS: int = 2
const VIEW_TIMING_DAMAGE_NUMBERS: int = 3
const VIEW_TIMING_HUD: int = 4
const VIEW_TIMING_SKILLS: int = 5
const VIEW_TIMING_COUNT: int = 6
const VIEW_TIMING_LABELS: PackedStringArray = ["怪物顯示", "投射物顯示", "魂晶顯示", "傷害數字顯示", "HUD 與玩家", "技能顯示"]
## 火山黑日漸暗時玩家身上的燈：顏色與離地高度（範圍與亮度在 events.brazier）。
const DARK_LAMP_COLOR: Color = Color(1.0, 0.88, 0.7)
const DARK_LAMP_HEIGHT: float = 3.0
## 時段與天氣的亂數 = 世界亂數的種子 + 這個值（不消耗戰鬥的亂數）。
const AMBIENCE_SEED_OFFSET: int = 40009
## 熔角銘文殘碑的落點亂數（不動世界亂數，沒有角色時的序列不變）。
const INSCRIPTION_SEED_OFFSET: int = 61027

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

## 正式 3D 模型的接點（階段 7；預設全關，畫面是灰盒）。
var models: ArenaModels
## 碎銀、磁鐵、寶箱的顯示。
var loot_view: LootView
## 出戰寵物的灰盒（沒帶寵物時 null）。
var pet_view: PetView = null
## 敵方投射物、頭目的預警範圍、號角低鳴的號角與圈、古代火盆。
var threat_view: ThreatView
## 頭目連續技的起手預告（頭頂符文）。
var tell_view: BossTellView
## 死後泥坑的灰盒（這張地圖沒有灰泥爬行者時 null）。
var mud_view: MudPoolView = null
var gnome_portal_view: GnomePortalView = null
var interactable_view: InteractableView = null
## 靈異礦車（地圖有 hazards.ghost_carts 時；否則 null）。
var cart_view: GhostCartView = null
## 局部濃霧的畫面（地圖有 hazards.fog_patches 時；否則 null）。
var fog_view: FogPatchView = null
## 水坑的灰盒（地圖有 hazards.puddles 時；否則 null）。
var puddle_view: PuddleView = null
## 戰鬥邏輯。下面幾個是 battle 底下的物件，方便情境直接取用。
var battle: Battle
## 地圖邏輯。
var map: ArenaMap
## 玩家移動邏輯。
var motor: PlayerMotor
## 衝刺的殘影、瞬移的光柱。
var dodge_view: DodgeView
## 本場戰鬥的亂數來源（生成器等共用）。情境可以改 rng.seed 以固定結果。
var rng: Rng = Rng.new()
## 怪群邏輯。
var enemies: EnemyManager
## 怪物生成器。把 spawner.enabled 設為 false 可停止自動生成。
var spawner: EnemySpawner
## 設定後由它決定移動方向，取代鍵盤輸入（情境與 bot 用）。
var autopilot: KiteBot = null
## 打倒災主之後的拾取時間（director.calamity.victory_pickup_time；情境可以改）。
var victory_seconds: float = 0.0
## 上一幀各顯示同步的耗時（微秒），索引見 VIEW_TIMING_*。
var view_timings: PackedInt32Array = []
## 除錯面板（只在開發版建立，否則為 null）。
var debug_panel: DebugPanel = null
## 這一局的時段與天氣。
var ambience: RunAmbience
## 格子版面的軌道、礦燈與室內的玩家光源。
var dressing: MapDressing
## 這一局的難度滑桿（統領介面指定；沒有指定時是預設難度）。
var difficulty: DifficultySettings
## 試煉場（SX-18）與它的設定面板（不是試煉場時 null）。
var proving: bool = false
var proving_panel: ProvingPanel = null
## 火山黑日的漸暗（0～1）。
var darkness: float = 0.0

var _turn_rate: float = 0.0
var _swing_show_time: float = 0.0
## 邏輯視野的基本半寬（camera.json）與生怪帶的內距（spawner.view_margin），寬螢幕加寬用。
var _view_half: Vector2 = Vector2.ZERO
var _view_margin: float = 0.0
var _swing_timer: float = 0.0
## 目前扇形網格的半角（-1 = 還沒建立）與已顯示過的橫掃次數。
var _swing_half_arc: float = -1.0
var _seen_cleaves: int = 0
var _hurt_timer: float = 0.0
var _body_material: StandardMaterial3D
var _result_shown: bool = false
## 這一幀收到閃避鍵（_process 用完就清掉，暫停或結束時不留到之後）。
var _dodge_requested: bool = false
## 這張地圖的災主（結算的「已討伐」）。
var _calamity_id: String = ""
## 套用漸暗之前的太陽與環境光亮度、是否室內地圖、戶外地圖的玩家燈。
var _base_sun_energy: float = 0.0
var _base_ambient_energy: float = 0.0
var _indoor: bool = false
var _dark_lamp: OmniLight3D = null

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
	battle.potions.setup(GameData.potions)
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
	MapInteractables.attach(battle, map_data)
	victory_seconds = float(
		(GameData.get_balance_section("director").get("calamity", {}) as Dictionary).get(
			"victory_pickup_time", 0.0
		)
	)
	if from_character and battle.director != null:
		_arm_inscription()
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
	dodge_view = DodgeView.new()
	dodge_view.name = "Dodge"
	add_child(dodge_view)
	dodge_view.setup(motor, _player_body, _body_material.albedo_color)
	dressing = MapDressing.new()
	dressing.name = "Dressing"
	add_child(dressing)
	dressing.setup(map, map_data, _player_view)
	_build_swing()
	_view_half = ViewFrame.half_from(GameData.get_balance_section("camera"))
	_view_margin = float(GameData.get_balance_section("spawner").get("view_margin", 0.0))
	camera.configure(GameData.get_balance_section("camera"), map.bounds, _view_margin)
	camera.apply_settings(SaveManager.account().get("settings", {}))
	camera.snap_to(motor.position)
	ArenaModels.apply_args()
	_enemy_view.setup(enemies, battle.roster, map.bounds)
	_enemy_view.director = battle.director
	models = ArenaModels.new()
	models.name = "Models"
	add_child(models)
	models.setup(battle, _enemy_view, _player_view, [_player_body, _weapon])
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
	tell_view = BossTellView.new()
	tell_view.name = "BossTells"
	add_child(tell_view)
	tell_view.setup(battle)
	if battle.director != null:
		gnome_portal_view = GnomePortalView.new()
		gnome_portal_view.name = "GnomePortal"
		add_child(gnome_portal_view)
		gnome_portal_view.setup(battle.director.events.gnomes)
	if battle.interactables != null:
		interactable_view = InteractableView.new()
		interactable_view.name = "Interactables"
		add_child(interactable_view)
		interactable_view.setup(battle.interactables)
	if battle.death_fire != null and battle.death_fire.mud != null:
		mud_view = MudPoolView.new()
		mud_view.name = "MudPools"
		add_child(mud_view)
		mud_view.setup(battle.death_fire.mud)
	if battle.map_hazards != null and battle.map_hazards.carts != null:
		cart_view = GhostCartView.new()
		cart_view.name = "GhostCarts"
		add_child(cart_view)
		var cart_config: Dictionary = map_data.get("hazards", {}).get(
			MapHazards.KEY_GHOST_CARTS, {}
		)
		cart_view.setup(battle.map_hazards.carts, str(cart_config.get("color", "")))
	if battle.map_hazards != null:
		_build_fog_and_puddles(battle.map_hazards, map_data.get("hazards", {}))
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
	hud.pause_menu.settings_panel.closed.connect(_apply_camera_settings)
	if proving:
		_build_proving_panel(map_data)
	var lighting: Dictionary = map_data.get("lighting", {})
	_indoor = not lighting.is_empty()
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
	var table: GearDrops = GearDrops.new(
		GameData.get_balance_section("loot").merged(GameData.get_balance_section("quality")),
		GearGenerator.new(GearCatalog.from_game_data()),
		target_class_id,
		tiers,
		loot_bonus,
		gear_rng
	)
	table.card_discovery_cap = StatCaps.from_balance(GameData.balance).limit(
		StatCaps.CARD_DISCOVERY
	)
	return table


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


## 遠征使用角色的真實素質、Base 等級（不用固定範本）與穿著的永久裝備（
## account 是帳號檔：倉庫在那裡）。職業不同時不套用（角色檔是另一個職業的，例如情境以 --class 指定）。
## 先整理穿戴（GearLoadout.prepare；只改記憶體，結算時隨角色檔與帳號檔一起存）。接著套用天賦。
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
	GearLoadout.prepare(account, character, class_data, GearGenerator.new(catalog))
	GearLoadout.apply(target.stats, GearLoadout.worn_items(account, character), catalog, class_data)
	target.base_level = maxi(1, int(character.get(CharacterSheet.KEY_BASE_LEVEL, 1)))
	target.skills.max_slots = JobTier.active_slots(
		class_data, GameData.get_promotion(target.class_id), JobTier.of(character)
	)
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
	if battle.victory.active:
		# 已經打倒災主：放棄 = 提早結束拾取時間，照通關算。
		battle.victory.finish(battle)
	elif not battle.is_over():
		battle.run.abandoned = true


func _apply_ambience(chosen: RunAmbience) -> void:
	ambience = chosen
	ambience.apply(_environment, _sun)
	_base_sun_energy = _sun.light_energy
	_base_ambient_energy = _environment.ambient_light_energy
	_apply_darkness()
	hud.set_ambience(ambience.label())
	(_ground.material_override as ShaderMaterial).set_shader_parameter(
		&"fog_color", _environment.background_color
	)


static func _ambience_config() -> Dictionary:
	return GameData.get_balance_section("ambience")


## 以 next_class_id 重新開始（重新載入場景，局內狀態全部重置）。試煉場重新開始時仍是試煉場。
func restart(next_class_id: String) -> void:
	requested_class_id = next_class_id
	if proving:
		requested_map_id = map_id
	get_tree().reload_current_scene()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(ACTION_DODGE):
		_dodge_requested = not battle.is_over() and not hud.is_paused()
		return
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
	camera.controls_enabled = not hud.is_paused() and not battle.is_over()
	# 打倒災主之後的拾取時間：自動操作（bot 情境）不等。
	battle.victory.seconds = 0.0 if autopilot != null else victory_seconds
	if delta > 0.0:
		var input_direction: Vector2 = (
			autopilot.decide(battle, delta)
			if autopilot != null
			else camera.relative_move(
				Input.get_vector(ACTION_LEFT, ACTION_RIGHT, ACTION_UP, ACTION_DOWN)
			)
		)
		var dodge: bool = _dodge_requested or (autopilot != null and autopilot.wants_dodge)
		var dodges_before: int = motor.dodge_count
		battle.move_player(input_direction, delta, dodge)
		if motor.dodge_count != dodges_before:
			dodge_view.trigger(motor)
		camera.follow(motor.position, delta)
		battle.step(delta, view_frame())
		_shake_on_phase_change()
		_record_inscription()
		_update_darkness(delta)
	_dodge_requested = false
	var clock: int = Time.get_ticks_usec()
	# 選卡與結算時戰鬥停住，模型的動作也跟著停。
	var model_delta: float = 0.0 if battle.is_over() or battle.awaiting_draft() else delta
	_enemy_view.sync(model_delta, motor.position)
	models.sync(model_delta)
	clock = _view_lap(VIEW_TIMING_ENEMIES, clock)
	_projectile_view.sync()
	clock = _view_lap(VIEW_TIMING_PROJECTILES, clock)
	_pickup_view.sync()
	loot_view.sync(delta)
	if pet_view != null:
		pet_view.sync(delta)
	threat_view.sync()
	tell_view.sync()
	if gnome_portal_view != null:
		gnome_portal_view.sync(delta, battle.director.elapsed)
	if mud_view != null:
		mud_view.sync()
	if interactable_view != null:
		interactable_view.sync(delta)
	if cart_view != null:
		cart_view.sync(delta)
	if fog_view != null:
		fog_view.sync()
	clock = _view_lap(VIEW_TIMING_PICKUPS, clock)
	_damage_number_view.sync()
	clock = _view_lap(VIEW_TIMING_DAMAGE_NUMBERS, clock)
	_update_views(delta)
	dodge_view.sync(delta)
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


## 頭目換階段的那一步鏡頭震一下（只移動鏡頭本身，不動焦點與邏輯視野）。
func _shake_on_phase_change() -> void:
	if battle.director == null:
		return
	for announcement: Dictionary in battle.director.announcements:
		if str(announcement.get("kind", "")) == BossController.ANNOUNCE_PHASE:
			camera.shake()
			return


## 熔角銘文殘碑（SX-43）：地圖在 events.inscription.maps 而且帳號還沒讀滿時，這一局放一塊。
func _arm_inscription() -> void:
	var recorded: int = Achievements.record_of(
		SaveManager.account(), Achievements.RECORD_INSCRIPTIONS
	)
	if EventDirector.wants_inscription(GameData.get_balance_section("events"), map_id, recorded):
		battle.director.events.arm_inscription(recorded, rng.seed + INSCRIPTION_SEED_OFFSET)


## 讀完殘碑：有登入角色時寫進帳號紀錄並立刻存檔（陣亡、放棄、直接關遊戲都不會丟；
## 結算用的是同一份帳號，不會蓋掉）。
func _record_inscription() -> void:
	if battle.director == null or not Session.has_character():
		return
	for announcement: Dictionary in battle.director.announcements:
		if str(announcement.get("kind", "")) == EventDirector.KIND_INSCRIPTION_READ:
			var cap: int = int(battle.director.events.inscription_config().get("record_cap", 0))
			Achievements.record_inscription(SaveManager.account(), cap)
			SaveManager.save_account()


## 火山黑日：darkness 往 EventDirector.darkness_target 漸變（dim_fade 秒走完 0～1）。
func _update_darkness(delta: float) -> void:
	if battle.director == null:
		return
	var config: Dictionary = battle.director.events.brazier_config()
	if config.is_empty():
		return
	var target: float = battle.director.events.darkness_target(motor.position)
	if is_equal_approx(darkness, target):
		return
	darkness = move_toward(
		darkness, target, delta / maxf(float(config.get("dim_fade", 0.0)), 0.001)
	)
	_apply_darkness()


func _apply_darkness() -> void:
	if battle == null or battle.director == null:
		return
	var config: Dictionary = battle.director.events.brazier_config()
	if config.is_empty():
		return
	var strength: float = float(
		config.get("dim_strength_indoor" if _indoor else "dim_strength", 0.0)
	)
	var scale: float = 1.0 - strength * darkness
	_sun.light_energy = _base_sun_energy * scale
	_environment.ambient_light_energy = _base_ambient_energy * scale
	if _indoor:
		return
	if _dark_lamp == null:
		_dark_lamp = OmniLight3D.new()
		_dark_lamp.name = "DarkLamp"
		_dark_lamp.light_color = DARK_LAMP_COLOR
		_dark_lamp.shadow_enabled = false
		_dark_lamp.position = Vector3(0.0, DARK_LAMP_HEIGHT, 0.0)
		_player_view.add_child(_dark_lamp)
	_dark_lamp.omni_range = float(config.get("lamp_range", 0.0))
	_dark_lamp.light_energy = float(config.get("lamp_energy", 0.0)) * darkness
	_dark_lamp.visible = darkness > 0.0


## 設定選單關閉時重新套用鏡頭設定（滾輪縮放、靈敏度、上下反轉）。
func _apply_camera_settings() -> void:
	camera.apply_settings(SaveManager.account().get("settings", {}))


## 遠征結算：有登入角色時把經驗、撿到的裝備與卡片存進存檔（Session.settle_expedition），
## 回傳結算摘要加上這一局的戰利品加成（loot_bonus）；沒有角色時回傳空字典（結算畫面顯示重新開始按鈕）。
## 通關時地上剩下的裝備與卡片全部自動撿起（陣亡、放棄時不算）。試煉場不結算（回傳空字典）。
func settle() -> Dictionary:
	if proving:
		return {}
	if battle.run.cleared:
		battle.drop_field.collect_all()
	var summary: Dictionary = Session.settle_expedition(
		battle.run.settlement_xp,
		battle.run.cleared,
		map_id,
		battle.drop_field.collected,
		battle.run.kills,
		battle.run.slain,
		battle.run.home_silver
	)
	if not summary.is_empty():
		summary[ResultPanel.KEY_LOOT_BONUS] = difficulty.loot_bonus()
		summary[ResultPanel.KEY_MAP_ID] = map_id
		# 經驗等級差開啟時，結算畫面寫出打折的比例（03-formulas.md 第 21 節）。
		if bool(battle.exp_level.get("enabled", false)):
			summary[ResultPanel.KEY_LEVEL_RATIO] = battle.run.settlement_ratio()
	return summary


## 局部濃霧（霧的畫面、怪物顯示時藏住霧裡的怪）與水坑的灰盒。
func _build_fog_and_puddles(hazards: MapHazards, config: Dictionary) -> void:
	if hazards.fog != null:
		fog_view = FogPatchView.new()
		fog_view.name = "FogPatches"
		add_child(fog_view)
		fog_view.setup(battle, hazards.fog, config.get(MapHazards.KEY_FOG_PATCHES, {}))
		_enemy_view.fog = hazards.fog
	if hazards.puddles != null:
		puddle_view = PuddleView.new()
		puddle_view.name = "Puddles"
		add_child(puddle_view)
		puddle_view.setup(hazards.puddles, config.get(MapHazards.KEY_PUDDLES, {}))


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


## 邏輯視野：以平滑後的鏡頭焦點為中心、跟著鏡頭的 yaw 轉；寬螢幕時半寬加寬到蓋住鏡頭照到的地面
## （CameraMath.logic_half，用實際距離與俯角）。
func view_frame() -> ViewFrame:
	var size: Vector2 = get_viewport().get_visible_rect().size
	var aspect: float = size.x / size.y if size.y > 0.0 else 1.0
	var half: Vector2 = CameraMath.logic_half(
		_view_half, camera.pitch_deg, camera.distance, camera.fov, aspect, _view_margin
	)
	return ViewFrame.around(camera.focus, half, camera.yaw)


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
	# 受擊：身體短暫閃紅；閃避的無敵時間裡泛淡藍光。
	if battle.step_hits_taken > 0:
		_hurt_timer = HURT_FLASH_TIME
	_hurt_timer = maxf(0.0, _hurt_timer - delta)
	_body_material.emission = HURT_COLOR if _hurt_timer > 0.0 else INVULNERABLE_COLOR
	_body_material.emission_enabled = _hurt_timer > 0.0 or motor.is_invulnerable()


## 玩家身體目前泛的光（沒有時是透明；情境用）。
func body_glow() -> Color:
	return _body_material.emission if _body_material.emission_enabled else Color.TRANSPARENT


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


## 依職業的灰盒外觀設定身體顏色與武器（05-art-direction.md：劍士藍膠囊 + 灰長方塊，
## 魔法師紫膠囊 + 棕細柱）。膠囊的粗細跟著碰撞半徑（平衡區段 player.radius）。
func _build_player(class_data: Dictionary) -> void:
	(_player_body.mesh as CapsuleMesh).radius = motor.radius
	_body_material = StandardMaterial3D.new()
	_body_material.albedo_color = Color(str(class_data.get("greybox_body_color", "ffffff")))
	_body_material.roughness = 0.6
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
