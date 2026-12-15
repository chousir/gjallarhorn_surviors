extends RefCounted
## 資料的跨欄位規則（JSON Schema 表達不了的），由 test_gate_data_rules.gd 使用。
## 每個函式的輸入是已解析的資料，回傳違規清單（空 = 通過），所以能用壞樣本自我測試。

## 組名的樣子（同 run_items.schema.json 的 group pattern）。
const GROUP_PATTERN: String = "^[a-z][a-z0-9_]*$"
## 寵物效果允許的種類（09-pets.md 第 3 節：寵物只做輔助）。
const PET_EFFECT_KINDS: PackedStringArray = ["stat", "sweep"]
## 寵物的 stat 不能加的傷害類數值；開頭符合 PET_DAMAGE_PREFIXES 的也不行。爆擊率、爆擊傷害是使用者
## 同意的輔助（2026-11-30 的回覆），不在清單裡。
const PET_DAMAGE_STATS: PackedStringArray = [
	"damage_bonus",
	"physical_damage_bonus",
	"magical_damage_bonus",
	"dot_bonus",
	"equipment_atk",
	"equipment_matk",
]
const PET_DAMAGE_PREFIXES: PackedStringArray = [
	"skill_damage:", "damage_vs:", "damage_vs_element:", "damage_vs_status:"
]


## 主城 NPC 的進度台詞（SX-43）：每句有 text 而且在翻譯表裡；when 只用 HubLines.CONDITIONS，
## cleared 是存在的地圖、record_min 的 key 合法（Achievements.is_record_key）、count ≥ 1。
## 熔角銘文的上限（record_cap）也要讀得到：用到 horn_inscriptions 的條件不能超過上限。
static func hub_line_problems(
	npcs: Array, map_ids: PackedStringArray, string_keys: Dictionary, inscription_cap: int
) -> PackedStringArray:
	var problems: PackedStringArray = []
	for npc: Variant in npcs:
		if not npc is Dictionary:
			continue
		var npc_id: String = str((npc as Dictionary).get(HubLines.KEY_ID, ""))
		var lines: Variant = (npc as Dictionary).get(HubLines.KEY_LINES, [])
		if not lines is Array:
			problems.append("%s：lines 不是陣列" % npc_id)
			continue
		for k: int in (lines as Array).size():
			var label: String = "%s 第 %d 句" % [npc_id, k + 1]
			var line: Variant = (lines as Array)[k]
			if not line is Dictionary:
				problems.append("%s：不是物件" % label)
				continue
			var text: String = str((line as Dictionary).get(HubLines.KEY_TEXT, ""))
			if text.is_empty() or not string_keys.has(text):
				problems.append("%s：text「%s」不在翻譯表" % [label, text])
			var when: Variant = (line as Dictionary).get(HubLines.KEY_WHEN, {})
			if not when is Dictionary:
				problems.append("%s：when 不是物件" % label)
				continue
			problems.append_array(_when_problems(label, when, map_ids, inscription_cap))
	return problems


static func _when_problems(
	label: String, when: Dictionary, map_ids: PackedStringArray, inscription_cap: int
) -> PackedStringArray:
	var problems: PackedStringArray = []
	for condition: Variant in when:
		var name: String = str(condition)
		if not HubLines.CONDITIONS.has(name):
			problems.append("%s：不認得的條件 %s" % [label, name])
		elif name == HubLines.WHEN_CLEARED:
			if not map_ids.has(str(when[condition])):
				problems.append("%s：cleared 的地圖 %s 不存在" % [label, when[condition]])
		else:
			var need: Variant = when[condition]
			if not need is Dictionary:
				problems.append("%s：record_min 不是物件" % label)
				continue
			var key: String = str((need as Dictionary).get(HubLines.KEY_RECORD, ""))
			var count: int = int((need as Dictionary).get(HubLines.KEY_COUNT, 0))
			if not Achievements.is_record_key(key):
				problems.append("%s：紀錄 key %s 不合法" % [label, key])
			if count < 1:
				problems.append("%s：count 要 ≥ 1" % label)
			if key == Achievements.RECORD_INSCRIPTIONS and count > inscription_cap:
				problems.append("%s：銘文要 %d 塊，但上限只有 %d" % [label, count, inscription_cap])
	return problems


## 寶箱道具的組別（S1.6-02 的同性質道具）：每件都有合法的 group；加同一個 stat 的道具必須同組。
static func item_group_problems(items: Array) -> PackedStringArray:
	var problems: PackedStringArray = []
	var pattern: RegEx = RegEx.create_from_string(GROUP_PATTERN)
	var group_of_stat: Dictionary = {}
	var first_of_stat: Dictionary = {}
	for entry: Variant in items:
		var data: Dictionary = entry if entry is Dictionary else {}
		var item_id: String = str(data.get("id", "?"))
		var group: Variant = data.get("group")
		if not group is String or pattern.search(group) == null:
			problems.append("%s：group 缺少或不合法（%s）" % [item_id, str(group)])
			continue
		var stat: String = str(data.get("stat", ""))
		if not group_of_stat.has(stat):
			group_of_stat[stat] = group
			first_of_stat[stat] = item_id
		elif group_of_stat[stat] != group:
			problems.append(
				(
					"%s（%s）和 %s（%s）都加 %s，必須同組"
					% [item_id, group, first_of_stat[stat], group_of_stat[stat], stat]
				)
			)
	return problems


## 寵物蛋的來源（09-pets.md 2.1）：每隻寵物恰好一個來源；來源都是某張正式地圖的頭目或災主；每張地圖
## 恰好兩個來源，一隻頭目＋該圖的災主。maps：地圖 ID → {minibosses: 頭目 ID 清單, calamity: 災主 ID}。
static func egg_source_problems(pets: Array, maps: Dictionary) -> PackedStringArray:
	var problems: PackedStringArray = []
	var map_of: Dictionary = {}
	for map_id: Variant in maps:
		var info: Dictionary = maps[map_id]
		for boss_id: Variant in info.get("minibosses", []):
			map_of[str(boss_id)] = str(map_id)
		map_of[str(info.get("calamity", ""))] = str(map_id)
	var minibosses_on: Dictionary = {}
	var calamity_on: Dictionary = {}
	for entry: Variant in pets:
		var data: Dictionary = entry if entry is Dictionary else {}
		var pet_id: String = str(data.get("id", "?"))
		var sources: Variant = data.get("egg_sources", {})
		var source_ids: Array = (sources as Dictionary).keys() if sources is Dictionary else []
		if source_ids.size() != 1:
			problems.append("%s：蛋的來源要恰好一個（現在 %d 個）" % [pet_id, source_ids.size()])
		for monster_id: Variant in source_ids:
			var id: String = str(monster_id)
			if not map_of.has(id):
				problems.append("%s：來源 %s 不是任何正式地圖的頭目或災主" % [pet_id, id])
				continue
			var map_id: String = map_of[id]
			if id == str((maps[map_id] as Dictionary).get("calamity", "")):
				calamity_on[map_id] = int(calamity_on.get(map_id, 0)) + 1
			else:
				minibosses_on[map_id] = int(minibosses_on.get(map_id, 0)) + 1
	for map_id: Variant in maps:
		if int(minibosses_on.get(map_id, 0)) != 1 or int(calamity_on.get(map_id, 0)) != 1:
			(
				problems
				. append(
					(
						"%s：蛋的來源要是一隻頭目＋災主（現在頭目 %d、災主 %d）"
						% [
							map_id,
							int(minibosses_on.get(map_id, 0)),
							int(calamity_on.get(map_id, 0)),
						]
					)
				)
			)
	return problems


## 寵物的效果（09-pets.md 第 3 節）：基本效果與配件效果的種類都在 PET_EFFECT_KINDS；stat 必須是
## known 裡的數值 ID，而且不是傷害類。
static func pet_effect_problems(pets: Array, known: PackedStringArray) -> PackedStringArray:
	var problems: PackedStringArray = []
	for entry: Variant in pets:
		var data: Dictionary = entry if entry is Dictionary else {}
		var pet_id: String = str(data.get("id", "?"))
		for key: String in ["effect", "accessory_effect"]:
			var effect: Dictionary = data.get(key, {}) if data.get(key) is Dictionary else {}
			var kind: String = str(effect.get("kind", ""))
			if not PET_EFFECT_KINDS.has(kind):
				problems.append("%s 的 %s：種類 %s 不是輔助類" % [pet_id, key, kind])
				continue
			if kind != "stat":
				continue
			var stat: String = str(effect.get("stat", ""))
			if not known.has(stat):
				problems.append("%s 的 %s：%s 不是數值 ID" % [pet_id, key, stat])
			if PET_DAMAGE_STATS.has(stat):
				problems.append("%s 的 %s：%s 是傷害類" % [pet_id, key, stat])
			for prefix: String in PET_DAMAGE_PREFIXES:
				if stat.begins_with(prefix):
					problems.append("%s 的 %s：%s 是傷害類" % [pet_id, key, stat])
	return problems


## 扇形招式不追蹤（使用者 2026-11-30 的回覆：扇形追蹤躲不過）：每隻怪物的招式表（含各階段）與技能庫
## 的預設值裡，cone 的 track 必須是 0 或不寫。monsters：怪物資料清單；abilities：技能庫的 abilities。
static func cone_track_problems(monsters: Array, abilities: Array) -> PackedStringArray:
	var problems: PackedStringArray = []
	for entry: Variant in abilities:
		var ability: Dictionary = entry if entry is Dictionary else {}
		var params: Dictionary = (
			ability.get("params", {}) if ability.get("params") is Dictionary else {}
		)
		if str(ability.get("id", "")) == "cone" and float(params.get("track", 0.0)) != 0.0:
			problems.append("技能庫的 cone：track %s 必須是 0" % str(params["track"]))
	for entry: Variant in monsters:
		var data: Dictionary = entry if entry is Dictionary else {}
		var monster_id: String = str(data.get("id", "?"))
		var tables: Array = [["招式表", data.get("skills", [])]]
		var phases: Array = data.get("phases", []) if data.get("phases") is Array else []
		for k: int in phases.size():
			var phase: Dictionary = phases[k] if phases[k] is Dictionary else {}
			tables.append(["第 %d 階段" % (k + 2), phase.get("skills", [])])
		for table: Array in tables:
			var skills: Array = table[1] if table[1] is Array else []
			for skill: Variant in skills:
				if (
					skill is Dictionary
					and str(skill.get("id", "")) == "cone"
					and float(skill.get("track", 0.0)) != 0.0
				):
					problems.append(
						(
							"%s 的%s：cone 的 track %s 必須是 0 或不寫"
							% [monster_id, table[0], str(skill["track"])]
						)
					)
	return problems


## 資料 ID 的前綴（02-naming.md）：每個 ID 都要以 prefixes 的其中一個開頭。label 是錯誤訊息裡的種類。
static func id_prefix_problems(
	ids: PackedStringArray, prefixes: PackedStringArray, label: String
) -> PackedStringArray:
	var problems: PackedStringArray = []
	for id: String in ids:
		var matched: bool = false
		for prefix: String in prefixes:
			if id.begins_with(prefix):
				matched = true
				break
		if not matched:
			problems.append("%s %s 的前綴不是 %s" % [label, id, "、".join(prefixes)])
	return problems


## 職業的閃避（SX-37，03-formulas.md 第 25 節）：每個職業都有 dodge；距離與冷卻 > 0；衝刺（dash）
## 的時間 > 0，瞬移（blink）的時間 = 0；無敵時間比冷卻短（否則一直按就一直無敵）。
## kind 是否合法、無敵時間 ≥ 0 由 classes.schema.json 檢查。classes：職業資料清單。
static func dodge_problems(classes: Array) -> PackedStringArray:
	var problems: PackedStringArray = []
	for entry: Variant in classes:
		var data: Dictionary = entry if entry is Dictionary else {}
		var class_id: String = str(data.get("id", "?"))
		var dodge: Variant = data.get("dodge")
		if not dodge is Dictionary:
			problems.append("職業 %s 沒有 dodge" % class_id)
			continue
		var config: Dictionary = dodge
		for key: String in ["distance", "cooldown"]:
			if float(config.get(key, 0.0)) <= 0.0:
				problems.append("職業 %s 的 dodge.%s 要 > 0" % [class_id, key])
		if float(config.get("invulnerable", 0.0)) >= float(config.get("cooldown", 0.0)):
			problems.append("職業 %s 的 dodge.invulnerable 要比 cooldown 短" % class_id)
		var duration: float = float(config.get("duration", -1.0))
		match str(config.get("kind", "")):
			"dash":
				if duration <= 0.0:
					problems.append("職業 %s 的衝刺 duration 要 > 0" % class_id)
			"blink":
				if duration != 0.0:
					problems.append("職業 %s 的瞬移 duration 要是 0" % class_id)
	return problems


## 屬性與種族（SX-38）：每隻怪物有合法的 race 與 element，不得再有舊欄位 family；怪物招式表（含各階段）、
## 技能庫的預設值與玩家技能寫了 element 就要是七屬性之一，寫了 status 就要在命中狀態表裡。
## monsters：怪物資料清單；abilities：技能庫的 abilities；skills：玩家技能清單；
## elements、races、statuses：合法的屬性、種族、命中狀態 ID。
static func element_race_problems(
	monsters: Array,
	abilities: Array,
	skills: Array,
	elements: PackedStringArray,
	races: PackedStringArray,
	statuses: PackedStringArray
) -> PackedStringArray:
	var problems: PackedStringArray = []
	for entry: Variant in monsters:
		var data: Dictionary = entry if entry is Dictionary else {}
		var monster_id: String = str(data.get("id", "?"))
		if data.has("family"):
			problems.append("%s 還有舊欄位 family（改用 race）" % monster_id)
		if not races.has(str(data.get("race", ""))):
			problems.append("%s 的 race「%s」不合法" % [monster_id, str(data.get("race", ""))])
		if not elements.has(str(data.get("element", ""))):
			problems.append("%s 的 element「%s」不合法" % [monster_id, str(data.get("element", ""))])
		var tables: Array = [data.get("skills", [])]
		var phases: Array = data.get("phases", []) if data.get("phases") is Array else []
		for phase: Variant in phases:
			tables.append((phase as Dictionary).get("skills", []) if phase is Dictionary else [])
		for table: Variant in tables:
			for skill: Variant in table if table is Array else []:
				if skill is Dictionary:
					problems.append_array(_tag_problems(skill, monster_id, elements, statuses))
	for entry: Variant in abilities:
		var ability: Dictionary = entry if entry is Dictionary else {}
		var params: Variant = ability.get("params", {})
		if params is Dictionary:
			problems.append_array(
				_tag_problems(params, "技能庫 %s" % ability.get("id", "?"), elements, statuses)
			)
	for entry: Variant in skills:
		var skill_data: Dictionary = entry if entry is Dictionary else {}
		problems.append_array(
			_tag_problems(skill_data, "技能 %s" % skill_data.get("id", "?"), elements, statuses)
		)
	return problems


## 數值 ID 的目標（SX-38）：damage_vs: 是種族或階級，damage_vs_element: 與 resist_element: 是屬性，
## resist_race: 是種族。stats：資料裡所有 stat 欄位的值；ranks：可當目標的階級。
static func stat_target_problems(
	stats: PackedStringArray,
	races: PackedStringArray,
	elements: PackedStringArray,
	ranks: PackedStringArray
) -> PackedStringArray:
	var problems: PackedStringArray = []
	var allowed: Dictionary[String, PackedStringArray] = {
		"damage_vs:": races + ranks,
		"damage_vs_element:": elements,
		"resist_race:": races,
		"resist_element:": elements,
	}
	for stat: String in stats:
		for prefix: String in allowed:
			if stat.begins_with(prefix) and not allowed[prefix].has(stat.substr(prefix.length())):
				problems.append("%s 的目標不合法" % stat)
	return problems


static func _tag_problems(
	data: Dictionary, where: String, elements: PackedStringArray, statuses: PackedStringArray
) -> PackedStringArray:
	var problems: PackedStringArray = []
	if data.has("element") and not elements.has(str(data["element"])):
		problems.append("%s 的 element「%s」不合法" % [where, str(data["element"])])
	if data.has("status") and not statuses.has(str(data["status"])):
		problems.append("%s 的 status「%s」不在命中狀態表" % [where, str(data["status"])])
	return problems


## 資料 ID 都列在命名表（02-naming.md 開頭：程式與資料以本檔的英文 ID 為準）：每個 ID 都要在
## doc 裡以 `ID` 出現。ids 由呼叫端收集（卡片 ID、測試用的 *_test_* 不收）。
static func naming_problems(ids: PackedStringArray, doc: String) -> PackedStringArray:
	var problems: PackedStringArray = []
	for id: String in ids:
		if not doc.contains("`%s`" % id):
			problems.append("%s 沒有列在 02-naming.md" % id)
	return problems


## 成就表（M-42）：kind 合法；clear_map 的目標是遠征清單裡的地圖、slay 的目標是存在的頭目或災主，
## 數量型沒有目標；goal、points ≥ 1；ID 不重複。kinds：合法的種類；maps：遠征地圖 ID；
## bosses：頭目與災主 ID。
static func achievement_problems(
	achievements: Array,
	kinds: PackedStringArray,
	maps: PackedStringArray,
	bosses: PackedStringArray
) -> PackedStringArray:
	var problems: PackedStringArray = []
	var seen: Dictionary = {}
	for entry: Variant in achievements:
		var data: Dictionary = entry if entry is Dictionary else {}
		var id: String = str(data.get("id", ""))
		if seen.has(id):
			problems.append("%s：ID 重複" % id)
		seen[id] = true
		var kind: String = str(data.get("kind", ""))
		var target: String = str(data.get("target", ""))
		if not kinds.has(kind):
			problems.append("%s：不認得的種類 %s" % [id, kind])
		elif kind == "clear_map" and not maps.has(target):
			problems.append("%s：地圖 %s 不在遠征清單" % [id, target])
		elif kind == "slay" and not bosses.has(target):
			problems.append("%s：%s 不是頭目或災主" % [id, target])
		elif kind != "clear_map" and kind != "slay" and not target.is_empty():
			problems.append("%s：數量型不寫目標" % id)
		if int(data.get("goal", 0)) < 1 or int(data.get("points", 0)) < 1:
			problems.append("%s：goal、points 至少 1" % id)
	return problems


## 2 轉職業（M-21、M-44）：parent_class 是 1 轉職業、innate_skills 剛好對到它的三條天賦分支。
## available 是 true（能轉職）時：每個天賦節點都有效果、綠框剛好學一個這個職業的技能，這些技能與
## innate_skills 都有技能資料；false 時樹只供預覽，不檢查效果與技能。
static func promotion_problems(
	promotions: Array, class_ids: PackedStringArray, talents: Dictionary, skills: Dictionary
) -> PackedStringArray:
	var problems: PackedStringArray = []
	for entry: Dictionary in promotions:
		var class_id: String = str(entry.get("id", "?"))
		if not class_ids.has(str(entry.get("parent_class", ""))):
			problems.append("%s 的 parent_class 不是 1 轉職業" % class_id)
		var branches: Array = []
		for branch: Dictionary in talents.get("branches", []):
			if str(branch.get("class", "")) == class_id:
				branches.append(str(branch.get("id", "")))
		var covered: Array = []
		for skill: Dictionary in entry.get("innate_skills", []):
			covered.append(str(skill.get("branch", "")))
		branches.sort()
		covered.sort()
		if branches.is_empty() or branches != covered:
			problems.append("%s 的 innate_skills 要每條天賦分支一個" % class_id)
		if bool(entry.get("available", false)):
			problems.append_array(_open_promotion_problems(entry, talents, skills))
	return problems


static func _open_promotion_problems(
	entry: Dictionary, talents: Dictionary, skills: Dictionary
) -> PackedStringArray:
	var problems: PackedStringArray = []
	var class_id: String = str(entry.get("id", "?"))
	var needed: PackedStringArray = []
	for skill: Dictionary in entry.get("innate_skills", []):
		needed.append(str(skill.get("id", "")))
	for node: Dictionary in talents.get("nodes", []):
		if str(node.get("class", "")) != class_id:
			continue
		var effects: Array = node.get("effects", [])
		if effects.is_empty():
			problems.append("%s 已開放轉職，天賦 %s 沒有效果" % [class_id, node.get("id", "?")])
		if str(node.get("frame", "")) == "skill":
			var learned: Array = effects.filter(
				func(effect: Dictionary) -> bool: return str(effect.get("type", "")) == "skill"
			)
			if learned.size() != 1:
				problems.append("%s 的綠框 %s 要剛好學一個技能" % [class_id, node.get("id", "?")])
			for effect: Dictionary in learned:
				needed.append(str(effect.get("skill", "")))
	for skill_id: String in needed:
		var data: Dictionary = skills.get(skill_id, {})
		if str(data.get("class", "")) != class_id:
			problems.append("%s 已開放轉職，沒有技能資料 %s" % [class_id, skill_id])
	return problems
