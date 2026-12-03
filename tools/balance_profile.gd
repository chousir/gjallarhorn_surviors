extends RefCounted
## 平衡矩陣的角色：照 tools/balance_profiles.json 的流派與地圖範本，用正式的 API 建帳號檔與角色檔
## （素質 AttributeAllocation、裝備 GearGenerator + GearLoadout.equip、天賦 TalentTree.raise），
## 再用 Arena.apply_character 套進 BotRun 的戰鬥。用到 GameData，所以由呼叫端在執行時 load()。

const CONFIG_PATH: String = "res://tools/balance_profiles.json"
const CHARACTER_ID: String = "bot"
## bot 的閃避門檻（RunBot.configure_dodge；沒有這一節時 bot 不閃避）。
const KEY_BOT_DODGE: String = "bot_dodge"


static func load_config(path: String = CONFIG_PATH) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


## bot 的閃避門檻（沒有時空字典）。
static func bot_dodge(config: Dictionary) -> Dictionary:
	var section: Variant = config.get(KEY_BOT_DODGE, {})
	return section if section is Dictionary else {}


static func profile_ids(config: Dictionary) -> PackedStringArray:
	var ids: PackedStringArray = []
	for entry: Variant in config.get("profiles", []):
		ids.append(str((entry as Dictionary).get("id", "")))
	return ids


static func profile(config: Dictionary, profile_id: String) -> Dictionary:
	for entry: Variant in config.get("profiles", []):
		if str((entry as Dictionary).get("id", "")) == profile_id:
			return entry
	return {}


## 建帳號檔與角色檔。回傳 {account, character, problems, talent_points, keystone, gear_score}；
## problems 是建不出合法角色的原因（空 = 合法）。
static func build(config: Dictionary, profile_id: String, map_id: String) -> Dictionary:
	var problems: PackedStringArray = []
	var entry: Dictionary = profile(config, profile_id)
	var template: Dictionary = config.get("templates", {}).get(map_id, {})
	if entry.is_empty() or template.is_empty():
		problems.append("沒有流派 %s 或地圖範本 %s" % [profile_id, map_id])
		return {"problems": problems}
	var class_id: String = str(entry["class"])
	var class_data: Dictionary = GameData.get_class_data(class_id)
	var account: Dictionary = SaveSchema.new_account({})
	var character: Dictionary = (
		SaveSchema
		. new_character(
			CHARACTER_ID,
			{
				CharacterSheet.KEY_CLASS_ID: class_id,
				CharacterSheet.KEY_ATTRIBUTES: class_data.get("default_attributes", {}),
			},
			0
		)
	)
	var base_level: int = int(template["base_level"])
	var job_level: int = int(template["job_level"])
	character[CharacterSheet.KEY_BASE_LEVEL] = base_level
	character[TalentTree.KEY_JOB_LEVEL] = job_level
	_allocate_attributes(
		character, base_level, config.get("attribute_weights", {}).get(class_id, {})
	)
	var catalog: GearCatalog = GearCatalog.from_game_data()
	_equip_gear(
		account, character, entry, template, int(config.get("gear_seed", 1)), catalog, problems
	)
	var tree: TalentTree = TalentTree.from_game_data(class_id)
	var talents: Dictionary = _allocate_talents(tree, entry.get("talents", []), job_level, problems)
	character[TalentTree.KEY_TALENTS] = talents
	if tree.validate(talents, job_level) != TalentTree.OK:
		problems.append("天賦不合法：%s" % tree.validate(talents, job_level))
	var keystone: String = ""
	for node_id: Variant in talents:
		if str(tree.nodes.get(node_id, {}).get("frame", "")) == TalentTree.FRAME_CORE:
			keystone = str(node_id)
	var gear_score: float = GearLoadout.gear_score(account, character, catalog)
	if gear_score < _unlock_gs(map_id):
		problems.append("戰備值 %.0f 低於 %s 的門檻" % [gear_score, map_id])
	return {
		"account": account,
		"character": character,
		"problems": problems,
		"talent_points": tree.total(talents),
		"keystone": keystone,
		"gear_score": gear_score,
	}


## 建一局：BotRun 照 Arena 的設定，套用角色、起手技能、偏好技能、依難度的掉落。
## 回傳 {run: BotRun, built: build 的結果}；problems 另外加上未生效的天賦與不能選的起手技能。
static func create_run(
	config: Dictionary,
	profile_id: String,
	map_id: String,
	seed_value: int,
	settings: DifficultySettings
) -> Dictionary:
	var built: Dictionary = build(config, profile_id, map_id)
	var problems: PackedStringArray = built["problems"]
	if not problems.is_empty():
		return {"run": null, "built": built}
	var entry: Dictionary = profile(config, profile_id)
	var class_id: String = str(entry["class"])
	var run: BotRun = BotRun.create(GameData, class_id, map_id, seed_value, settings, "")
	var battle: Battle = run.battle
	if not Arena.apply_character(battle, built["character"], built["account"]):
		problems.append("套用角色失敗")
	if battle.talents != null and not battle.talents.inactive.is_empty():
		problems.append("未生效的天賦：%s" % ", ".join(battle.talents.inactive))
	var start_skill: String = str(entry.get("start_skill", ""))
	var options: PackedStringArray = StartSkill.options_for_character(
		built["character"],
		GameData.get_class_data(class_id),
		GameData.skills,
		battle.stats.weapon_class,
		battle.stats.has_shield
	)
	if not options.has(start_skill):
		problems.append("起手技能不能選：%s" % start_skill)
	else:
		battle.learn_skill(GameData.get_skill(start_skill))
	run.bot.preferred_skills = PackedStringArray(entry.get("preferred", []))
	run.bot.configure_dodge(bot_dodge(config))
	battle.gear_drops = Arena.make_gear_drops(
		map_id, class_id, settings.loot_bonus() if settings != null else 0.0, battle.gear_rng
	)
	return {"run": run, "built": built}


## Base 升級得到的點依 weights 的比例分配：每次加在「已加的值 ÷ 權重」最小、而且點數夠的素質上。
static func _allocate_attributes(
	character: Dictionary, base_level: int, weights: Dictionary
) -> void:
	var config: Dictionary = GameData.get_balance_section("attributes")
	var formulas: FormulaSet = FormulaSet.for_allocation(config)
	var points: int = 0
	for level: int in range(2, base_level + 1):
		points += floori(formulas.evaluate("points_per_level", [level]))
	character[CharacterSheet.KEY_UNSPENT] = points
	var start: Dictionary = CharacterSheet.attributes_of(character, config)
	var allocation: AttributeAllocation = CharacterSheet.allocation_of(character, config)
	while true:
		var best: String = ""
		var best_ratio: float = INF
		for attribute: Variant in weights:
			var key: String = str(attribute)
			if not allocation.can_raise(key):
				continue
			var ratio: float = (
				float(allocation.values[key] - int(start.get(key, 1))) / float(weights[attribute])
			)
			if ratio < best_ratio:
				best = key
				best_ratio = ratio
		if best.is_empty():
			break
		allocation.raise(best)
	CharacterSheet.commit(character, allocation)


static func _equip_gear(
	account: Dictionary,
	character: Dictionary,
	entry: Dictionary,
	template: Dictionary,
	gear_seed: int,
	catalog: GearCatalog,
	problems: PackedStringArray
) -> void:
	var generator: GearGenerator = GearGenerator.new(catalog)
	var rng: Rng = Rng.new(gear_seed)
	var list: Array = GearLoadout.storage(account)
	var uid: int = 1
	for base_id: Variant in entry.get("gear", []):
		var item: Dictionary = generator.generate(
			str(base_id),
			int(template["gear_tier"]),
			int(template["gear_quality"]),
			str(entry["class"]),
			rng
		)
		item[GearItem.KEY_UID] = uid
		item[GearItem.KEY_OWNER] = CHARACTER_ID
		list.append(item)
		var reason: String = GearLoadout.equip(account, character, uid, catalog)
		if reason != GearLoadout.OK:
			problems.append("穿不上 %s：%s" % [base_id, reason])
		uid += 1
	account[GearLoadout.KEY_NEXT_UID] = uid
	character[GearLoadout.KEY_STARTER_GRANTED] = true


## 依 plan（[[節點, 目標等級], ...]）一點一點加，點數用完就停；其他拒絕原因記進 problems。
static func _allocate_talents(
	tree: TalentTree, plan: Array, job_level: int, problems: PackedStringArray
) -> Dictionary:
	var allocation: Dictionary = {}
	for step: Variant in plan:
		var node_id: String = str(step[0])
		while tree.level_of(allocation, node_id) < int(step[1]):
			var reason: String = tree.raise(allocation, node_id, job_level)
			if reason == TalentTree.DENY_NO_POINTS:
				return allocation
			if reason != TalentTree.OK:
				problems.append("天賦 %s 加不上：%s" % [node_id, reason])
				return allocation
	return allocation


static func _unlock_gs(map_id: String) -> float:
	for entry: Variant in GameData.expeditions.get("maps", []):
		if str((entry as Dictionary).get("id", "")) == map_id:
			return float((entry as Dictionary).get("unlock_gs", 0))
	return 0.0
