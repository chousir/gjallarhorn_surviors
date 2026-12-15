extends GutTest
## 閘門：場地互動物件（M-46、SX-46；03-formulas.md 第 31 節）。每張有 interactables 的地圖：
## - 資料規則：只寫認得的欄位、ID 前綴 ia_ 而且不重複、kind 與 lifecycle 認得、機關打 2 下／資源物打 1 下、
##   可重生的 respawn_sec 35～45、spawn_count 與 cluster 是 [下限, 上限]、預警 0～1 秒、效果半徑與身體半徑
##   大於 0、chain_trigger 是布林、效果是物件、灰盒顏色合法。
## - 資源物各種合計 15～20 個。
## - 擺放：用現行資料與遊戲同一個 MapInteractables.place，幾個種子每一種都放得到 spawn_count 的下限。

const SEEDS: PackedInt32Array = [1, 2, 3, 4, 5, 6]
const PREFIX: String = "ia_"
const RESPAWN_RANGE: Vector2 = Vector2(35.0, 45.0)
## 效果可以寫的欄位（InteractableEffects）；比例類要在 0～1。
const ENEMY_EFFECT_KEYS: PackedStringArray = [
	"max_hp_ratio",
	"boss_max_hp_ratio",
	"element",
	"ignore_armor",
	"burn_stacks",
	"knockback",
	"burn_max_hp_ratio",
	"boss_burn_max_hp_ratio",
	"vulnerable",
]
const PLAYER_EFFECT_KEYS: PackedStringArray = [
	"max_hp_ratio", "status", "status_time", "tick_max_hp_ratio", "slow"
]
const RATIO_KEYS: PackedStringArray = [
	"max_hp_ratio",
	"boss_max_hp_ratio",
	"burn_max_hp_ratio",
	"boss_burn_max_hp_ratio",
	"vulnerable",
	"tick_max_hp_ratio",
	"slow",
]
## 資源物合計幾個 [最少, 最多]（M-46）。
const LOOT_TOTAL: Vector2i = Vector2i(15, 20)
const KEYS: PackedStringArray = [
	"id",
	"name",
	"kind",
	"lifecycle",
	"respawn_sec",
	"spawn_count",
	"cluster",
	"hit_count",
	"telegraph_sec",
	"radius",
	"body_radius",
	"chain_trigger",
	"duration",
	"enemy_effect",
	"player_effect",
	"greybox_color",
]


## 資源物各種 spawn_count 的合計（最少、最多）。
static func loot_total(entries: Array) -> Vector2i:
	var total: Vector2i = Vector2i.ZERO
	for value: Variant in entries:
		var entry: Dictionary = value
		if str(entry.get("kind", "")) == MapInteractables.KIND_LOOT:
			var bounds: Array = entry.get("spawn_count", [0, 0])
			total += Vector2i(int(bounds[0]), int(bounds[1]))
	return total


## 一項的資料問題（空的 = 通過）。
static func entry_problems(entry: Dictionary) -> PackedStringArray:
	var problems: PackedStringArray = []
	var id: String = str(entry.get("id", ""))
	if not id.begins_with(PREFIX):
		problems.append("%s 不是 ia_ 開頭" % id)
	if str(entry.get("name", "")).is_empty():
		problems.append("%s 沒有 name" % id)
	var kind: String = str(entry.get("kind", ""))
	if not MapInteractables.KINDS.has(kind):
		problems.append("%s 的 kind %s 不認得" % [id, kind])
	var lifecycle: String = str(entry.get("lifecycle", ""))
	if not MapInteractables.LIFECYCLES.has(lifecycle):
		problems.append("%s 的 lifecycle %s 不認得" % [id, lifecycle])
	var hits: int = 2 if kind == MapInteractables.KIND_HAZARD else 1
	if int(entry.get("hit_count", 0)) != hits:
		problems.append("%s 要打 %d 下" % [id, hits])
	var respawn: float = float(entry.get("respawn_sec", 0.0))
	if (
		lifecycle == MapInteractables.LIFE_RESPAWN
		and (respawn < RESPAWN_RANGE.x or respawn > RESPAWN_RANGE.y)
	):
		problems.append("%s 的重生 %.0f 秒不在 35～45" % [id, respawn])
	for key: String in ["radius", "body_radius"]:
		if float(entry.get(key, 0.0)) <= 0.0:
			problems.append("%s 的 %s 要大於 0" % [id, key])
	problems.append_array(_shape_problems(id, entry))
	return problems


## 欄位、範圍、型別。
static func _shape_problems(id: String, entry: Dictionary) -> PackedStringArray:
	var problems: PackedStringArray = []
	for key: String in entry:
		if not KEYS.has(key):
			problems.append("%s 的欄位 %s 不認得" % [id, key])
	for key: String in ["spawn_count", "cluster"]:
		if key == "cluster" and not entry.has(key):
			continue
		var pair: Variant = entry.get(key)
		if (
			not pair is Array
			or (pair as Array).size() != 2
			or int(pair[0]) < 1
			or int(pair[0]) > int(pair[1])
		):
			problems.append("%s 的 %s 要是 [下限, 上限]" % [id, key])
	var telegraph: float = float(entry.get("telegraph_sec", -1.0))
	if telegraph < 0.0 or telegraph > 1.0:
		problems.append("%s 的預警要在 0～1 秒" % id)
	if not entry.get("chain_trigger") is bool:
		problems.append("%s 的 chain_trigger 要是布林" % id)
	for key: String in ["enemy_effect", "player_effect"]:
		var effect: Variant = entry.get(key, {})
		if not effect is Dictionary:
			problems.append("%s 的 %s 要是物件" % [id, key])
			continue
		var allowed: PackedStringArray = (
			ENEMY_EFFECT_KEYS if key == "enemy_effect" else PLAYER_EFFECT_KEYS
		)
		for field: String in effect:
			if not allowed.has(field):
				problems.append("%s 的 %s.%s 不認得" % [id, key, field])
			elif (
				RATIO_KEYS.has(field)
				and not (float(effect[field]) >= 0.0 and float(effect[field]) <= 1.0)
			):
				problems.append("%s 的 %s.%s 要在 0～1" % [id, key, field])
	if not str(entry.get("greybox_color", "")).is_valid_html_color():
		problems.append("%s 的灰盒顏色不合法" % id)
	return problems


## 一張地圖、一個種子的擺放問題。
static func placement_problems(
	map: ArenaMap, entries: Array, config: Dictionary, seed_value: int
) -> PackedStringArray:
	var problems: PackedStringArray = []
	var props: MapInteractables = MapInteractables.new(entries, config)
	props.place(map, map.spawn, Rng.new(seed_value))
	for type: int in entries.size():
		var placed: int = 0
		for k: int in props.count():
			if props.types[k] == type:
				placed += 1
		var bounds: Array = (entries[type] as Dictionary).get("spawn_count", [0, 0])
		if placed < int(bounds[0]):
			problems.append("種子 %d 的 %s 只放得下 %d 個" % [seed_value, props.type_ids[type], placed])
	return problems


func test_map_interactables() -> void:
	var config: Dictionary = GameData.get_balance_section(MapInteractables.KEY_SECTION)
	var checked: int = 0
	for map_id: String in GameData.maps:
		var map_data: Dictionary = GameData.get_map(map_id)
		var entries: Array = map_data.get(MapInteractables.KEY_SECTION, [])
		if entries.is_empty():
			continue
		checked += 1
		var seen: Dictionary[String, bool] = {}
		for entry: Variant in entries:
			assert_true(entry is Dictionary, "%s 的每一項是物件" % map_id)
			if not entry is Dictionary:
				continue
			var id: String = str((entry as Dictionary).get("id", ""))
			assert_false(seen.has(id), "%s 的 %s 不重複" % [map_id, id])
			seen[id] = true
			var problems: PackedStringArray = entry_problems(entry)
			assert_true(problems.is_empty(), "%s：%s" % [map_id, "；".join(problems)])
		var total: Vector2i = loot_total(entries)
		assert_between(total.x, LOOT_TOTAL.x, LOOT_TOTAL.y, "%s 資源物最少 %d 個" % [map_id, total.x])
		assert_between(total.y, LOOT_TOTAL.x, LOOT_TOTAL.y, "%s 資源物最多 %d 個" % [map_id, total.y])
		var map: ArenaMap = ArenaMap.from_layout(map_data.get("layout", {}))
		for seed_value: int in SEEDS:
			var problems: PackedStringArray = placement_problems(map, entries, config, seed_value)
			assert_true(problems.is_empty(), "%s：%s" % [map_id, "；".join(problems)])
	assert_gte(checked, 2, "至少檢查兩張有場地互動物件的地圖")


## 自我檢查：錯的資料、擠不下的地圖要被抓到。
func test_gate_catches_problems() -> void:
	var bad: Dictionary = {
		"id": "crate",
		"kind": "hazard_prop",
		"lifecycle": "respawn",
		"respawn_sec": 10.0,
		"hit_count": 1,
		"radius": 0.0,
		"body_radius": 0.5,
	}
	var caught: PackedStringArray = entry_problems(bad)
	for word: String in ["ia_", "要打", "重生", "radius", "spawn_count", "預警", "chain_trigger", "灰盒"]:
		assert_true(word in "；".join(caught), "抓到 %s" % word)
	var map: ArenaMap = ArenaMap.from_layout(
		{"bounds": {"min": [-8, -8], "max": [8, 8]}, "spawn": [0, 0]}
	)
	var crowd: Dictionary = {
		"id": "ia_t",
		"kind": "hazard_prop",
		"lifecycle": "one_shot",
		"spawn_count": [10, 10],
		"hit_count": 2,
		"telegraph_sec": 0.4,
		"radius": 3.0,
		"body_radius": 0.5,
		"chain_trigger": false,
		"greybox_color": "ffffff",
	}
	var config: Dictionary = GameData.get_balance_section(MapInteractables.KEY_SECTION)
	assert_false(placement_problems(map, [crowd], config, 1).is_empty(), "16 公尺見方放不下 10 個")
