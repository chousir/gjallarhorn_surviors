class_name Hub
extends Node3D
## 主城：號角堡・盟誓廣場（S1.4-05、SV-01）。灰盒：石板廣場、中央的號角紀念碑、
## 周圍的建築方塊、火盆與雕像，5 位 NPC（灰盒外觀與名牌）。
##
## - 移動沿用遠征的控制（PlayerMotor：WASD／方向鍵／滑鼠點地，沿牆滑動，NPC 也擋路）。
## - 靠近 NPC（HubLayout.npc_in_reach）時下方顯示「與 〇〇 交談 [空白鍵]」，名牌變金色；
##   Space 開啟功能視窗：統領 = 選圖介面（地圖、難度滑桿、出發），行商 = 買賣，
##   鐵匠 = 精煉，史官 = 成就與特權，馴獸師 = 寵物，其他 = 「即將開放」。
## - 快捷鍵（SV-01）：C 角色面板（狀態頁與配點，確定配點時存角色檔）、X 切換角色（回選角畫面）、
##   Esc 選項選單。
## - 視窗或選單開著時不能移動、不能交談。
##
## 直接啟動：Godot --path . res://game/hub/hub.tscn（沒有登入角色時用預設的劍士外觀）。

const ACTION_LEFT: StringName = &"move_left"
const ACTION_RIGHT: StringName = &"move_right"
const ACTION_UP: StringName = &"move_up"
const ACTION_DOWN: StringName = &"move_down"
const ACTION_CLICK: StringName = &"move_click"
const ACTION_PAUSE: StringName = &"pause"
const ACTION_INTERACT: StringName = &"interact"
const ACTION_CHARACTER: StringName = &"open_character_panel"
const ACTION_SWITCH: StringName = &"switch_character"
## 沒有登入角色時（直接開主城場景）的職業與性別。
const FALLBACK_CLASS: String = "swordsman"
const FALLBACK_GENDER: String = "male"
## 地面往主城外多鋪的寬度（同 Arena.GROUND_PADDING：焦點只夾在範圍內，靠邊時畫面會照到外面）。
const GROUND_PADDING: float = 40.0
const NAMEPLATE_HEIGHT: float = 2.25
const NAMEPLATE_FONT_SIZE: int = 44
const NAMEPLATE_PIXEL_SIZE: float = 0.008
const NAMEPLATE_COLOR: Color = Color(0.95, 0.95, 0.97)
const NAMEPLATE_ACTIVE_COLOR: Color = Color(1.0, 0.82, 0.38)
## 灰盒的顏色（05-art-direction.md）。
const KIND_COLORS: Dictionary[String, Color] = {
	"landmark": Color(0.5, 0.48, 0.45),
	"brazier": Color(0.22, 0.2, 0.19),
	"statue": Color(0.58, 0.58, 0.6),
	"building": Color(0.4, 0.31, 0.22),
}
const ROOF_COLOR: Color = Color(0.24, 0.21, 0.2)
const HORN_COLOR: Color = Color(0.86, 0.8, 0.66)
const FLAME_COLOR: Color = Color(0.95, 0.45, 0.12)
const ROOF_HEIGHT: float = 2.0
const BRAZIER_LIGHT_RANGE: float = 6.0
const BRAZIER_LIGHT_ENERGY: float = 0.9
const MARKER_COLOR: Color = Color(0.95, 0.85, 0.35)

var layout: HubLayout
var motor: PlayerMotor
## 目前的角色（Session 的角色；直接啟動時是預設值）。
var character: Dictionary = {}
## 倉庫所在的帳號檔：有登入角色時是 SaveManager.account()；直接開主城場景時是只在記憶體的帳號
## （預設角色的初始裝備放在這裡，不存檔）。
var gear_account: Dictionary = {}
var gear_catalog: GearCatalog
## 行商的規則與價格（第一次交談時建立）。
var trader: Trader
## 鐵匠的規則（第一次交談時建立；礦石的對應用 trader）。
var smith: Smith
## 目前可以交談的 NPC 索引（-1 = 沒有）。
var reach_index: int = -1
var player_avatar: GreyboxAvatar
var npc_avatars: Array[GreyboxAvatar] = []
var nameplates: Array[Label3D] = []

var _turn_rate: float = 0.0
var _player_pivot: Node3D
var _destination_marker: MeshInstance3D

@onready var camera: FollowCamera = %Camera
@onready var hud: HubHud = %Hud
@onready var _ground: MeshInstance3D = %Ground


func _ready() -> void:
	layout = HubLayout.from_data(GameData.hub)
	motor = PlayerMotor.new(
		layout.map,
		GameData.get_balance_section("player"),
		GameData.get_balance_section("navigation")
	)
	_turn_rate = float(GameData.get_balance_section("player").get("turn_rate", 0.0))
	character = Session.character if Session.has_character() else _fallback_character()
	_prepare_gear()
	var camera_config: Dictionary = GameData.get_balance_section("camera").duplicate()
	camera_config.merge(GameData.hub.get("camera", {}), true)
	camera.configure(
		camera_config,
		layout.map.bounds,
		float(GameData.get_balance_section("spawner").get("view_margin", 0.0))
	)
	camera.apply_settings(SaveManager.account().get("settings", {}))
	camera.snap_to(motor.position)
	_build_ground()
	_build_obstacles()
	_build_npcs()
	_build_player()
	hud.bind_character(character, gear_account)
	hud.character_pressed.connect(open_character_panel)
	hud.switch_pressed.connect(switch_character)
	hud.options_pressed.connect(open_menu)
	hud.expedition.depart_requested.connect(Session.start_expedition)
	hud.character_panel.committed.connect(_on_attributes_committed)
	hud.character_panel.gear_changed.connect(_on_gear_changed)
	hud.character_panel.talents_changed.connect(_on_talents_changed)
	hud.character_panel.attributes_reset.connect(_on_talents_changed)
	hud.trader.changed.connect(_on_trade)
	hud.smith.changed.connect(_on_refine)
	hud.skald.changed.connect(_on_skald_changed)
	hud.beastmaster.changed.connect(_on_beastmaster_changed)
	hud.menu.title_requested.connect(Session.return_to_title)
	hud.menu.quit_requested.connect(_quit)
	hud.menu.settings_panel.closed.connect(_apply_camera_settings)
	_update_player_view(0.0)
	_update_reach()


func _process(delta: float) -> void:
	camera.controls_enabled = not hud.is_modal()
	if not hud.is_modal():
		var input_direction: Vector2 = camera.relative_move(
			Input.get_vector(ACTION_LEFT, ACTION_RIGHT, ACTION_UP, ACTION_DOWN)
		)
		motor.step(input_direction, delta)
	camera.follow(motor.position, delta)
	_update_player_view(delta)
	_update_reach()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(ACTION_PAUSE):
		if hud.expedition.difficulty_panel.visible:
			hud.expedition.difficulty_panel.close()
		elif hud.expedition.visible:
			hud.expedition.close()
		elif hud.character_panel.visible:
			hud.character_panel.close()
		elif hud.trader.visible:
			hud.trader.close()
		elif hud.smith.visible:
			hud.smith.close()
		elif hud.skald.visible:
			hud.skald.close()
		elif hud.beastmaster.visible:
			hud.beastmaster.close()
		elif hud.dialog.visible:
			hud.dialog.close()
		elif hud.menu.visible:
			hud.menu.close()
		else:
			open_menu()
		get_viewport().set_input_as_handled()
		return
	if hud.is_modal():
		return
	# 先標記已處理再執行：切換角色會換場景，之後這個節點已不在場景樹上。
	if event.is_action_pressed(ACTION_INTERACT):
		get_viewport().set_input_as_handled()
		talk()
	elif event.is_action_pressed(ACTION_CHARACTER):
		get_viewport().set_input_as_handled()
		open_character_panel()
	elif event.is_action_pressed(ACTION_SWITCH):
		get_viewport().set_input_as_handled()
		switch_character()
	elif event.is_action_pressed(ACTION_CLICK) and event is InputEventMouseButton:
		get_viewport().set_input_as_handled()
		var hit: Variant = screen_to_ground((event as InputEventMouseButton).position)
		if hit is Vector2:
			motor.set_destination(hit)


## 設定選單關閉時重新套用鏡頭設定。
func _apply_camera_settings() -> void:
	camera.apply_settings(SaveManager.account().get("settings", {}))


## 與目前可以交談的 NPC 交談（Space）；沒有時回傳 false。
func talk() -> bool:
	if reach_index < 0 or hud.is_modal():
		return false
	var npc_id: String = layout.npc_ids[reach_index]
	var to_npc: Vector2 = layout.npc_positions[reach_index] - motor.position
	if to_npc.length_squared() > 0.0:
		motor.facing = to_npc.normalized()
	motor.clear_destination()
	var title: String = tr(HubLayout.name_key(npc_id))
	var body: String = tr(HubLayout.desc_key(npc_id))
	var service: String = layout.npc_services[reach_index]
	if service == HubLayout.SERVICE_EXPEDITION:
		open_expedition()
	elif service == HubLayout.SERVICE_TRADER:
		open_trader()
	elif service == HubLayout.SERVICE_SMITH:
		open_smith()
	elif service == HubLayout.SERVICE_SKALD:
		open_skald()
	elif service == HubLayout.SERVICE_BEASTMASTER:
		open_beastmaster()
	else:
		hud.dialog.open(npc_id, title, body)
	return true


## 統領的選圖介面。戰備值是穿著的裝備的全身 GS（有小數時捨去）。
func open_expedition() -> void:
	motor.clear_destination()
	var account: Dictionary = SaveManager.account()
	var last: Variant = account.get("last_expedition", {})
	hud.expedition.open(
		gear_score(),
		account.get("cleared_maps", []),
		MapCatalog.built_maps(GameData.maps),
		last if last is Dictionary else {}
	)
	# 起手技能：依角色已確定的天賦與穿著的武器；預選上次的（不能選了就用職業預設）。
	# 沒有登入角色（直接開主城）時不顯示。
	if character.is_empty():
		hud.expedition.set_start_skills(PackedStringArray(), "")
		return
	var class_data: Dictionary = GameData.get_class_data(str(character.get("class_id", "")))
	var worn: CharacterStats = CharacterSheet.stats_of(
		character, class_data, GameData.balance, gear_account, gear_catalog
	)
	var options: PackedStringArray = StartSkill.options_for_character(
		character, class_data, GameData.skills, worn.weapon_class, worn.has_shield
	)
	hud.expedition.set_start_skills(
		options,
		StartSkill.resolve(
			StartSkill.saved_of(character), options, str(class_data.get(StartSkill.DEFAULT_KEY, ""))
		)
	)


## 侏儒行商的買賣：倉庫與碎銀在 gear_account。
func open_trader() -> void:
	motor.clear_destination()
	if trader == null:
		trader = Trader.from_game_data(gear_catalog)
	hud.trader.open(
		trader, gear_account, character, Session.worn_by_others() if Session.has_character() else {}
	)


## 符文鐵匠的精煉：倉庫、礦石與碎銀在 gear_account；碎掉穿著中的裝備時會改角色檔。
func open_smith() -> void:
	motor.clear_destination()
	if trader == null:
		trader = Trader.from_game_data(gear_catalog)
	if smith == null:
		smith = Smith.from_game_data(gear_catalog, trader)
	hud.smith.open(
		smith, gear_account, character, Session.worn_by_others() if Session.has_character() else {}
	)


## 吟遊史官：成就與抽選特權都是帳號共用（gear_account；直接開主城場景時是空的帳號，只改記憶體）。
func open_skald() -> void:
	motor.clear_destination()
	if Session.has_character():
		Achievements.sync(gear_account, SaveManager.repository().list_characters())
	hud.skald.open(gear_account, GameData.get_balance_section("privileges"))


## 馴獸師：寵物是帳號共用（gear_account）。
func open_beastmaster() -> void:
	motor.clear_destination()
	hud.beastmaster.open(gear_account)


## 馴獸師的餵食、配件、進化（花盟約印記）：存帳號檔、更新左上的盟約印記。
func _on_beastmaster_changed() -> void:
	_on_skald_changed()
	hud.bind_character(character, gear_account)


## 史官的領取或升級：存帳號檔（直接開主城場景時只改記憶體）。
func _on_skald_changed() -> void:
	if Session.has_character():
		SaveManager.save_account()


## 角色面板（C）：預設在狀態頁。
func open_character_panel() -> void:
	if hud.is_modal():
		return
	motor.clear_destination()
	hud.character_panel.open(
		character, gear_account, Session.worn_by_others() if Session.has_character() else {}
	)


## 目前角色的全身戰備值（取整數，地圖解鎖用；S1.8-01）。
func gear_score() -> int:
	return floori(GearLoadout.gear_score(gear_account, character, gear_catalog) + 0.0001)


## 切換角色（X）：回到選角畫面。
func switch_character() -> void:
	if hud.is_modal():
		return
	Session.return_to_select()


## 選項選單（Esc）。
func open_menu() -> void:
	if hud.is_modal():
		return
	motor.clear_destination()
	hud.menu.open()


## 畫面座標 → 地面上的 XZ 位置；照不到地面時回傳 null。
func screen_to_ground(screen_point: Vector2) -> Variant:
	var origin: Vector3 = camera.project_ray_origin(screen_point)
	var direction: Vector3 = camera.project_ray_normal(screen_point)
	var hit: Variant = Plane(Vector3.UP, 0.0).intersects_ray(origin, direction)
	if hit == null:
		return null
	var point: Vector3 = hit
	return Vector2(point.x, point.z)


## 地面 XZ 位置 → 畫面座標。
func ground_to_screen(point: Vector2) -> Vector2:
	return camera.unproject_position(Vector3(point.x, 0.0, point.y))


## 朝向向量 → 讓 GreyboxAvatar（面向 +Z）面向該方向的旋轉角。
static func avatar_yaw(facing: Vector2) -> float:
	return atan2(facing.x, facing.y)


## 確定配點：角色檔已由面板改好（CharacterSheet.commit），這裡存檔。沒有登入角色（直接開主城場景）
## 時只改記憶體中的預設角色。
func _on_attributes_committed() -> void:
	if Session.has_character():
		SaveManager.save_character(character)


## 穿脫裝備、清掉「新取得」：存帳號檔與角色檔（直接開主城場景時只改記憶體）。
func _on_gear_changed() -> void:
	if Session.has_character():
		SaveManager.save_character(character)
		SaveManager.save_account()


## 天賦確定或重置、素質重置（重置扣碎銀）：存角色檔與帳號檔、更新左上的碎銀（直接開主城場景時只改記憶體）。
func _on_talents_changed() -> void:
	if Session.has_character():
		SaveManager.save_character(character)
		SaveManager.save_account()
	hud.bind_character(character, gear_account)


## 行商成交或買礦石：存帳號檔（直接開主城場景時只改記憶體）、更新左上的碎銀與盟約印記。
func _on_trade() -> void:
	if Session.has_character():
		SaveManager.save_account()
	hud.bind_character(character, gear_account)


## 精煉一次：存帳號檔（倉庫、礦石、碎銀）與角色檔（碎掉穿著中的裝備時會改）；直接開主城場景時只改記憶體。
func _on_refine() -> void:
	# 成就的精煉紀錄：成功才算；剛達成的成就在畫面上方通知。
	if bool(hud.smith.last_result.get(Smith.KEY_SUCCESS, false)):
		var achievements: Achievements = Achievements.from_game_data()
		var before: PackedStringArray = achievements.reached_ids(gear_account)
		Achievements.record_refine(gear_account)
		hud.notify_achievements(
			Achievements.newly_reached(before, achievements.reached_ids(gear_account))
		)
	if Session.has_character():
		SaveManager.save_character(character)
		SaveManager.save_account()
	hud.bind_character(character, gear_account)


## 倉庫與穿戴（GearLoadout.prepare）：補發初始裝備、拿掉倉庫裡已經沒有的裝備
## （通常 Session.select_character 已經做過）。
func _prepare_gear() -> void:
	gear_catalog = GearCatalog.from_game_data()
	gear_account = SaveManager.account() if Session.has_character() else {}
	var granted: bool = GearLoadout.prepare(
		gear_account,
		character,
		GameData.get_class_data(str(character.get("class_id", FALLBACK_CLASS))),
		GearGenerator.new(gear_catalog)
	)
	if granted and Session.has_character():
		SaveManager.save_character(character)
		SaveManager.save_account()


func _quit() -> void:
	get_tree().quit()


func _update_reach() -> void:
	var index: int = -1 if hud.is_modal() else layout.npc_in_reach(motor.position)
	if index == reach_index:
		return
	if reach_index >= 0:
		nameplates[reach_index].modulate = NAMEPLATE_COLOR
	reach_index = index
	if reach_index >= 0:
		nameplates[reach_index].modulate = NAMEPLATE_ACTIVE_COLOR
	hud.set_prompt(layout.npc_ids[reach_index] if reach_index >= 0 else "")


func _update_player_view(delta: float) -> void:
	_player_pivot.position = Vector3(motor.position.x, 0.0, motor.position.y)
	var target: float = avatar_yaw(motor.facing)
	_player_pivot.rotation.y = (
		target
		if delta <= 0.0
		else lerp_angle(_player_pivot.rotation.y, target, 1.0 - exp(-_turn_rate * delta))
	)
	_destination_marker.visible = motor.has_destination()
	if _destination_marker.visible:
		var destination: Vector2 = motor.get_destination()
		_destination_marker.position = Vector3(destination.x, 0.02, destination.y)


func _fallback_character() -> Dictionary:
	var appearance: Dictionary = GameData.appearance
	var hair_colors: Array = appearance.get("hair_colors", [])
	var outfit_colors: Array = appearance.get("outfit_colors", [])
	var hair_index: int = int(appearance.get("default_hair_color", 0))
	var outfit_index: int = int(appearance.get("default_outfit_color", 0))
	return {
		"name": "",
		"class_id": FALLBACK_CLASS,
		"gender": FALLBACK_GENDER,
		"base_level": 1,
		"job_level": 0,
		"appearance":
		{
			"hair": 0,
			"hair_color": str(hair_colors[hair_index]) if hair_index < hair_colors.size() else "",
			"outfit_color":
			str(outfit_colors[outfit_index]) if outfit_index < outfit_colors.size() else "",
		},
	}


func _build_ground() -> void:
	var bounds: Rect2 = layout.map.bounds
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = bounds.size + Vector2(GROUND_PADDING, GROUND_PADDING) * 2.0
	_ground.mesh = plane
	var center: Vector2 = bounds.get_center()
	_ground.position = Vector3(center.x, 0.0, center.y)
	var material: ShaderMaterial = _ground.material_override as ShaderMaterial
	material.set_shader_parameter(&"bounds_min", bounds.position)
	material.set_shader_parameter(&"bounds_max", bounds.end)
	var ground: Dictionary = GameData.hub.get("ground", {})
	for key: String in ["base_color", "line_color"]:
		if ground.has(key):
			material.set_shader_parameter(StringName(key), Color(str(ground[key])))
	if ground.has("grid_step"):
		material.set_shader_parameter(&"grid_step", float(ground["grid_step"]))
	var environment: Environment = ($WorldEnvironment as WorldEnvironment).environment
	material.set_shader_parameter(&"fog_color", environment.background_color)


## 依 data/world/hub.json 的障礙物畫出灰盒：kind 決定顏色與附加的裝飾（屋頂、號角、火焰與光源、雕像的頭）。
func _build_obstacles() -> void:
	var root: Node3D = Node3D.new()
	root.name = "Obstacles"
	add_child(root)
	var layout_data: Dictionary = GameData.hub.get("layout", {})
	for entry: Variant in layout_data.get("obstacles", []):
		if not entry is Dictionary:
			continue
		var obstacle: Dictionary = entry
		var kind: String = str(obstacle.get("kind", "building"))
		var center: Vector2 = HubLayout.to_vector2(obstacle.get("center", []))
		var height: float = float(obstacle.get("height", 1.0))
		var color: Color = KIND_COLORS.get(kind, KIND_COLORS["building"])
		if str(obstacle.get("shape", "")) == ArenaMap.SHAPE_BOX:
			var size: Vector2 = HubLayout.to_vector2(obstacle.get("size", []))
			var box: BoxMesh = BoxMesh.new()
			box.size = Vector3(size.x, height, size.y)
			_add_mesh(root, box, Vector3(center.x, height * 0.5, center.y), color)
			if kind == "building":
				var roof: PrismMesh = PrismMesh.new()
				roof.size = Vector3(size.x + 0.4, ROOF_HEIGHT, size.y + 0.4)
				_add_mesh(
					root, roof, Vector3(center.x, height + ROOF_HEIGHT * 0.5, center.y), ROOF_COLOR
				)
			continue
		var radius: float = float(obstacle.get("radius", 0.5))
		var cylinder: CylinderMesh = CylinderMesh.new()
		cylinder.top_radius = radius
		cylinder.bottom_radius = radius
		cylinder.height = height
		_add_mesh(root, cylinder, Vector3(center.x, height * 0.5, center.y), color)
		var top: Vector3 = Vector3(center.x, height, center.y)
		match kind:
			"landmark":
				_build_horn(root, top)
			"brazier":
				_build_flame(root, top, radius)
			"statue":
				var head: SphereMesh = SphereMesh.new()
				head.radius = radius * 0.6
				head.height = radius * 1.2
				_add_mesh(root, head, top + Vector3(0.0, radius * 0.5, 0.0), color)


## 號角紀念碑：台座上的方形底座 + 斜放的圓錐（號角）+ 號口的環。
func _build_horn(root: Node3D, top: Vector3) -> void:
	var base: BoxMesh = BoxMesh.new()
	base.size = Vector3(1.4, 1.0, 1.4)
	_add_mesh(root, base, top + Vector3(0.0, 0.5, 0.0), KIND_COLORS["landmark"])
	var horn: CylinderMesh = CylinderMesh.new()
	horn.top_radius = 0.08
	horn.bottom_radius = 0.55
	horn.height = 3.6
	var instance: MeshInstance3D = _add_mesh(root, horn, top + Vector3(0.3, 2.4, 0.0), HORN_COLOR)
	instance.rotation = Vector3(0.0, 0.0, deg_to_rad(-55.0))
	var ring: TorusMesh = TorusMesh.new()
	ring.inner_radius = 0.45
	ring.outer_radius = 0.62
	var mouth: MeshInstance3D = _add_mesh(
		root, ring, top + Vector3(1.75, 3.4, 0.0), KIND_COLORS["landmark"]
	)
	mouth.rotation = Vector3(0.0, 0.0, deg_to_rad(-55.0))


## 火盆：發光的火焰球 + 點光源。
func _build_flame(root: Node3D, top: Vector3, radius: float) -> void:
	var flame: SphereMesh = SphereMesh.new()
	flame.radius = radius * 0.7
	flame.height = radius * 1.4
	var instance: MeshInstance3D = _add_mesh(
		root, flame, top + Vector3(0.0, radius * 0.4, 0.0), FLAME_COLOR
	)
	var material: StandardMaterial3D = instance.material_override as StandardMaterial3D
	material.emission_enabled = true
	material.emission = FLAME_COLOR
	material.emission_energy_multiplier = 1.2
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var light: OmniLight3D = OmniLight3D.new()
	light.light_color = FLAME_COLOR
	light.omni_range = BRAZIER_LIGHT_RANGE
	light.light_energy = BRAZIER_LIGHT_ENERGY
	light.position = top + Vector3(0.0, 0.8, 0.0)
	root.add_child(light)


func _build_npcs() -> void:
	var root: Node3D = Node3D.new()
	root.name = "Npcs"
	add_child(root)
	for i: int in layout.npc_count():
		var data: Dictionary = layout.npc_data[i]
		var avatar: GreyboxAvatar = GreyboxAvatar.new()
		avatar.name = layout.npc_ids[i]
		root.add_child(avatar)
		avatar.apply(str(data.get("gender", "")), data.get("appearance", {}), GameData.appearance)
		var position_2d: Vector2 = layout.npc_positions[i]
		avatar.position = Vector3(position_2d.x, 0.0, position_2d.y)
		avatar.rotation.y = avatar_yaw(layout.npc_facings[i])
		npc_avatars.append(avatar)
		var plate: Label3D = Label3D.new()
		plate.text = tr(HubLayout.name_key(layout.npc_ids[i]))
		plate.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		plate.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		plate.no_depth_test = true
		plate.fixed_size = false
		plate.font_size = NAMEPLATE_FONT_SIZE
		plate.pixel_size = NAMEPLATE_PIXEL_SIZE
		plate.outline_size = 12
		plate.modulate = NAMEPLATE_COLOR
		plate.position = Vector3(position_2d.x, NAMEPLATE_HEIGHT, position_2d.y)
		root.add_child(plate)
		nameplates.append(plate)


func _build_player() -> void:
	_player_pivot = Node3D.new()
	_player_pivot.name = "Player"
	add_child(_player_pivot)
	player_avatar = GreyboxAvatar.new()
	_player_pivot.add_child(player_avatar)
	player_avatar.apply(
		str(character.get("gender", FALLBACK_GENDER)),
		character.get("appearance", {}),
		GameData.appearance
	)
	var class_data: Dictionary = GameData.get_class_data(
		str(character.get("class_id", FALLBACK_CLASS))
	)
	var size: Variant = class_data.get("greybox_weapon_size", [])
	if size is Array and (size as Array).size() == 3:
		var values: Array = size
		var weapon: BoxMesh = BoxMesh.new()
		weapon.size = Vector3(float(values[0]), float(values[1]), float(values[2]))
		_add_mesh(
			_player_pivot,
			weapon,
			Vector3(-0.42, 0.9, 0.3),
			Color(str(class_data.get("greybox_weapon_color", "ffffff")))
		)
	_destination_marker = MeshInstance3D.new()
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = 0.32
	torus.outer_radius = 0.48
	_destination_marker.mesh = torus
	var marker_material: StandardMaterial3D = StandardMaterial3D.new()
	marker_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	marker_material.albedo_color = MARKER_COLOR
	_destination_marker.material_override = marker_material
	_destination_marker.visible = false
	add_child(_destination_marker)


static func _add_mesh(parent: Node3D, mesh: Mesh, at: Vector3, color: Color) -> MeshInstance3D:
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = mesh
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.85
	instance.material_override = material
	instance.position = at
	parent.add_child(instance)
	return instance
