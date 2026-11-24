extends GutTest
## 主城（S1.4-05、SV-01）：data/world/hub.json 的資料（v1.0 的 5 位 NPC、名稱與說明有翻譯、站位不在障礙物裡）、
## 互動範圍（最近的一位、邊界、一樣近時取前面的）、每位 NPC 從出生點走得到而且走到後在互動範圍內、
## NPC 擋路，以及場景流程的小工具（回選角畫面、主城指定出發地圖）。

## v1.0 的 NPC（02-naming.md）。
const V1_NPCS: PackedStringArray = [
	"npc_marshal", "npc_trader", "npc_smith", "npc_skald", "npc_beastmaster"
]
const STEP: float = 0.05
const WALK_LIMIT: float = 30.0

var _hub: HubLayout


func before_each() -> void:
	_hub = HubLayout.from_data(GameData.hub)


func _motor(hub: HubLayout) -> PlayerMotor:
	return PlayerMotor.new(
		hub.map, GameData.get_balance_section("player"), GameData.get_balance_section("navigation")
	)


func test_hub_data_has_the_v1_npcs() -> void:
	assert_eq(_hub.id, "hub_gjallarhold", "主城 ID 依 02-naming.md")
	assert_eq(_hub.npc_count(), V1_NPCS.size(), "5 位 NPC")
	for npc_id: String in V1_NPCS:
		assert_gte(_hub.npc_index(npc_id), 0, "有 %s" % npc_id)
	var expedition: int = 0
	for i: int in _hub.npc_count():
		var npc_id: String = _hub.npc_ids[i]
		for key: String in [HubLayout.name_key(npc_id), HubLayout.desc_key(npc_id)]:
			assert_ne(tr(key), key, "有翻譯：%s" % key)
		var service: String = _hub.npc_services[i]
		assert_has(
			[
				HubLayout.SERVICE_EXPEDITION,
				HubLayout.SERVICE_TRADER,
				HubLayout.SERVICE_SMITH,
				HubLayout.SERVICE_SKALD,
				HubLayout.SERVICE_BEASTMASTER,
				HubLayout.SERVICE_COMING_SOON,
			],
			service,
			"%s 的功能" % npc_id
		)
		if service == HubLayout.SERVICE_EXPEDITION:
			expedition += 1
			assert_eq(npc_id, "npc_marshal", "出發遠征的是統領（S1.10-01）")
		if service == HubLayout.SERVICE_TRADER:
			assert_eq(npc_id, "npc_trader", "買賣的是侏儒行商（S1.10-02）")
		if service == HubLayout.SERVICE_SMITH:
			assert_eq(npc_id, "npc_smith", "精煉的是符文鐵匠（S1.10-05）")
		if service == HubLayout.SERVICE_SKALD:
			assert_eq(npc_id, "npc_skald", "成就與特權的是吟遊史官（S1.10-06）")
		if service == HubLayout.SERVICE_BEASTMASTER:
			assert_eq(npc_id, "npc_beastmaster", "寵物的是馴獸師（S1.10-07）")
		var data: Dictionary = _hub.npc_data[i]
		assert_has(CharacterProfile.gender_ids(GameData.appearance), str(data.get("gender", "")))
		var appearance: Dictionary = data.get("appearance", {})
		var hair: int = int(appearance.get("hair", -1))
		assert_between(hair, 0, 3, "%s 的髮型索引" % npc_id)
		for key: String in ["hair_color", "outfit_color"]:
			assert_true(
				Color.html_is_valid(str(appearance.get(key, ""))), "%s 的 %s" % [npc_id, key]
			)
	assert_eq(expedition, 1, "只有一位出發遠征")
	assert_gt(_hub.interact_radius, _hub.npc_radius, "互動範圍比 NPC 本身大")
	assert_ne(tr("HUB_GJALLARHOLD_NAME"), "HUB_GJALLARHOLD_NAME", "地名有翻譯")


func test_npcs_stand_in_open_ground() -> void:
	var bare: ArenaMap = ArenaMap.from_layout(GameData.hub["layout"])
	var player_radius: float = float(GameData.get_balance_section("player")["radius"])
	var bounds: Rect2 = bare.bounds.grow(-(_hub.npc_radius + player_radius * 2.0))
	assert_false(bare.overlaps_circle(bare.spawn, player_radius), "出生點不在障礙物裡")
	assert_eq(_hub.npc_in_reach(bare.spawn), -1, "出生點不在任何 NPC 的互動範圍")
	for i: int in _hub.npc_count():
		var at: Vector2 = _hub.npc_positions[i]
		assert_true(bounds.has_point(at), "%s 離邊界夠遠" % _hub.npc_ids[i])
		assert_false(
			bare.overlaps_circle(at, _hub.npc_radius + player_radius), "%s 周圍走得過去" % _hub.npc_ids[i]
		)
		for j: int in range(i + 1, _hub.npc_count()):
			assert_gt(
				at.distance_to(_hub.npc_positions[j]),
				_hub.interact_radius * 2.0,
				"%s 與 %s 的互動範圍不重疊" % [_hub.npc_ids[i], _hub.npc_ids[j]]
			)


func test_npc_in_reach_picks_the_nearest() -> void:
	var bounds: Dictionary = {"min": [-10.0, -10.0], "max": [10.0, 10.0]}
	var npcs: Array = [
		{"id": "npc_a", "position": [0.0, 0.0]}, {"id": "npc_b", "position": [3.0, 0.0]}
	]
	var data: Dictionary = {
		"interact_radius": 2.0,
		"npc_radius": 0.5,
		"layout": {"bounds": bounds, "spawn": [0.0, 5.0]},
		"npcs": npcs,
	}
	var hub: HubLayout = HubLayout.from_data(data)
	assert_eq(hub.npc_in_reach(Vector2(1.0, 0.0)), 0, "靠近 A")
	assert_eq(hub.npc_in_reach(Vector2(2.2, 0.0)), 1, "兩位都在範圍內時取最近的 B")
	assert_eq(hub.npc_in_reach(Vector2(1.5, 0.0)), 0, "一樣近時取資料順序在前的")
	assert_eq(hub.npc_in_reach(Vector2(0.0, 2.0)), 0, "剛好在邊界上算在範圍內")
	assert_eq(hub.npc_in_reach(Vector2(0.0, 2.01)), -1, "超出邊界")
	assert_eq(hub.npc_in_reach(Vector2(-5.0, 5.0)), -1, "遠處沒有")
	assert_eq(hub.npc_services[0], HubLayout.SERVICE_COMING_SOON, "沒寫功能時是即將開放")
	assert_eq(hub.npc_facings[0], Vector2(0.0, 1.0), "沒寫朝向時面向鏡頭")


func test_every_npc_can_be_reached_by_walking() -> void:
	var player_radius: float = float(GameData.get_balance_section("player")["radius"])
	for i: int in _hub.npc_count():
		var motor: PlayerMotor = _motor(_hub)
		var target: Vector2 = _hub.npc_front(i, _hub.npc_radius + player_radius + 0.4)
		assert_true(motor.set_destination(target), "%s：找得到路" % _hub.npc_ids[i])
		var elapsed: float = 0.0
		while motor.has_destination() and elapsed < WALK_LIMIT:
			motor.step(Vector2.ZERO, STEP)
			elapsed += STEP
		assert_false(motor.has_destination(), "%s：%.1f 秒內走到" % [_hub.npc_ids[i], elapsed])
		assert_eq(_hub.npc_in_reach(motor.position), i, "%s：走到後可以交談" % _hub.npc_ids[i])


func test_npcs_block_the_player() -> void:
	var player_radius: float = float(GameData.get_balance_section("player")["radius"])
	var index: int = _hub.npc_index("npc_trader")
	var npc: Vector2 = _hub.npc_positions[index]
	var motor: PlayerMotor = _motor(_hub)
	motor.position = npc + Vector2(0.0, 4.0)
	for i: int in 100:
		motor.step(Vector2(0.0, -1.0), STEP)
	assert_gte(motor.position.distance_to(npc), _hub.npc_radius + player_radius - 0.01, "不能穿過 NPC")
	assert_gt(motor.position.y, npc.y, "停在 NPC 前面那一側，沒有穿過去")
	assert_eq(_hub.npc_in_reach(motor.position), index, "被擋在 NPC 前面時可以交談")


func test_session_front_start_is_read_once() -> void:
	Session.front_start = Session.FrontStart.SELECT
	assert_eq(Session.consume_front_start(), Session.FrontStart.SELECT, "主城切換角色 → 選角畫面")
	assert_eq(Session.consume_front_start(), Session.FrontStart.TITLE, "讀過一次後回到標題")


func test_requested_map_is_used_once() -> void:
	Arena.requested_map_id = "map_test_arena"
	assert_eq(Arena.resolve_map_id("map_ashen_marches"), "map_test_arena", "主城指定的地圖")
	assert_eq(Arena.resolve_map_id("map_ashen_marches"), "map_ashen_marches", "只用一次")
