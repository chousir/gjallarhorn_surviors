extends GutTest
## 閘門：顯示文字走翻譯表（data/strings/zh_TW.csv）。
## (1) 程式裡的翻譯鍵字面值都在翻譯表；(2) 用資料 ID 組出來的鍵都在；(3) 翻譯表沒有重複的鍵；
## (4) 玩家看得到的中文不寫死在程式（log 與錯誤訊息除外）；(5) 不可逆操作一律用確認視窗（ConfirmDialog），
## 翻譯表不得有要玩家「再按一次」來確認的文字。

const Checks = preload("res://tests/gates/gate_checks.gd")
const DataStrings = preload("res://tools/data_strings.gd")
const CSV_PATH: String = "res://data/strings/zh_TW.csv"
## 「再按一次確認」式的文字（不可逆操作改用 ConfirmDialog）。「再點一次取消」是取消選取，不算。
const PRESS_AGAIN_PATTERN: String = "再(按|點)一(次|下)(?!取消)"
## 查翻譯鍵字面值的目錄。
const KEY_DIRS: PackedStringArray = [
	"res://core", "res://game", "res://ui", "res://meta", "res://autoload", "res://autotest"
]
## 查寫死中文的目錄。
const TEXT_DIRS: PackedStringArray = [
	"res://core", "res://game", "res://ui", "res://meta", "res://autoload"
]
## 查「有沒有人用這個鍵」的目錄與副檔名（孤兒鍵）：程式、場景、資料。
const USE_DIRS: PackedStringArray = [
	"res://core",
	"res://game",
	"res://ui",
	"res://meta",
	"res://autoload",
	"res://autotest",
	"res://data"
]
const USE_EXTENSIONS: PackedStringArray = ["gd", "tscn", "tres", "json"]
## 掃描看不出來的組鍵方式（字面值是「鍵 + 後綴」的後綴）：鍵的樣式 → 在哪裡組的。
const DYNAMIC_KEY_PATTERNS: Dictionary[String, String] = {
	"UI_TOOLTIP_%s_CURVED": 'game/skills/skill_tooltip.gd 的 _curved_line（key + "_CURVED"）',
}
## 整個檔案都不查寫死中文：情境框架的報告只給開發者看。
const TEXT_SKIP_FILES: PackedStringArray = ["res://autoload/auto_test.gd"]
## 例外：只出現在效能報告與 log 的分段名稱，玩家看不到。
const TEXT_ALLOWED: Dictionary[String, PackedStringArray] = {
	"res://game/arena/arena.gd": ["怪物顯示", "投射物顯示", "魂晶顯示", "傷害數字顯示", "HUD 與玩家", "技能顯示"],
	"res://game/arena/battle.gd":
	["生成", "怪物（EnemyManager）", "普攻", "投射物", "傷害結算與傷害數字", "魂晶與經驗", "技能"],
}


func _keys() -> PackedStringArray:
	return Checks.csv_first_column(CSV_PATH)


# --- 自我測試 ---


func test_self_check_csv_and_duplicates() -> void:
	var path: String = "user://gate_strings_sample.csv"
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string('keys,zh_TW\nUI_A,"甲,乙\n丙"\nUI_B,乙\nUI_A,重複\n')
	file.close()
	var keys: PackedStringArray = Checks.csv_first_column(path)
	DirAccess.remove_absolute(path)
	assert_eq(keys, PackedStringArray(["UI_A", "UI_B", "UI_A"]), "引號裡的逗號與換行不切開")
	assert_eq(Checks.duplicates(keys), PackedStringArray(["UI_A"]))
	assert_eq(Checks.duplicates(PackedStringArray(["UI_A", "UI_B"])), PackedStringArray())


func test_self_check_missing_keys() -> void:
	var keys: PackedStringArray = ["MONSTER_MOB_A_NAME"]
	assert_eq(
		Checks.missing_keys(PackedStringArray(["MONSTER_MOB_A_NAME", "MONSTER_MOB_B_NAME"]), keys),
		PackedStringArray(["MONSTER_MOB_B_NAME"])
	)


func test_self_check_string_literals() -> void:
	var source: String = (
		'var a = "UI_A"  # "UI_IN_COMMENT"\n'
		+ "var color = Color('#ffcc00')\n"
		+ 'var b = """多\n行"""\n'
		+ 'var c = "跳脫\\"引號"\n'
		+ 'push_error(\n\t"錯誤 %s" % tr("UI_B")\n)\n'
		+ 'label.text = "中文"\n'
	)
	var literals: Array[Dictionary] = Checks.string_literals(source)
	var texts: Array = literals.map(func(item: Dictionary) -> String: return item["text"])
	assert_eq(texts, ["UI_A", "#ffcc00", "多\n行", '跳脫\\"引號', "錯誤 %s", "UI_B", "中文"])
	assert_false(texts.has("UI_IN_COMMENT"), "註解裡的不算")
	var lines: Array = literals.map(func(item: Dictionary) -> int: return item["line"])
	assert_eq(lines, [1, 2, 3, 5, 7, 7, 9], "行號（多行字串之後的行號正確）")
	var logged: Array = literals.map(func(item: Dictionary) -> bool: return item["logged"])
	assert_eq(logged, [false, false, false, false, true, true, false], "跨行的 push_error 也算 log")


func test_self_check_key_literals() -> void:
	var keys: PackedStringArray = ["UI_HELLO", "UI_DENY_FULL", "SKILL_X_NAME"]
	var literals: Array[Dictionary] = Checks.string_literals(
		'tr("UI_HELLO")\ntr("UI_HELO")\ntr("UI_DENY_" + x)\ntr("UI_NOPE_" + x)\nvar k = "KEY_OK"\n'
	)
	assert_eq(
		Checks.unknown_key_literals(literals, keys),
		PackedStringArray(["第 2 行：UI_HELO", "第 4 行：UI_NOPE_"]),
		"拼錯的鍵與找不到的前綴；不是翻譯表前綴的大寫字串不管"
	)


func test_self_check_hardcoded_text() -> void:
	var literals: Array[Dictionary] = Checks.string_literals(
		'a.text = "中文"\nprint("記錄")\nb = "、".join(x)\nc = "%d／%d"\nd = "例外"\n'
	)
	assert_eq(
		Checks.hardcoded_text(literals, PackedStringArray(["例外"])),
		PackedStringArray(["第 1 行：中文"]),
		"log、全形標點、例外清單都不算"
	)


func test_self_check_press_again() -> void:
	var rows: Dictionary[String, String] = {
		"UI_A": "再按一次確認重置", "UI_B": "再點一下以進化", "UI_C": "確定要重置嗎？", "UI_D": "點一下標記、再點一次取消"
	}
	assert_eq(_press_again(rows), PackedStringArray(["UI_A", "UI_B"]))


# --- 實際檢查 ---


func test_csv_has_no_duplicate_keys() -> void:
	var duplicated: PackedStringArray = Checks.duplicates(_keys())
	assert_true(duplicated.is_empty(), "翻譯表重複的鍵：\n" + "\n".join(duplicated))


func test_key_literals_in_code_exist() -> void:
	var keys: PackedStringArray = _keys()
	var problems: PackedStringArray = []
	for dir: String in KEY_DIRS:
		for path: String in Checks.list_files(dir, PackedStringArray(["gd"])):
			var literals: Array[Dictionary] = Checks.string_literals(
				FileAccess.get_file_as_string(path)
			)
			for problem: String in Checks.unknown_key_literals(literals, keys):
				problems.append("%s %s" % [Checks.relative(path), problem])
	assert_true(problems.is_empty(), "翻譯表沒有的鍵：\n" + "\n".join(problems))


func test_data_id_keys_exist() -> void:
	var missing: PackedStringArray = Checks.missing_keys(_data_keys(), _keys())
	assert_true(missing.is_empty(), "資料 ID 組出來的鍵不在翻譯表：\n" + "\n".join(missing))


func test_no_hardcoded_text_in_code() -> void:
	var problems: PackedStringArray = []
	for dir: String in TEXT_DIRS:
		for path: String in Checks.list_files(dir, PackedStringArray(["gd"])):
			if TEXT_SKIP_FILES.has(path):
				continue
			var literals: Array[Dictionary] = Checks.string_literals(
				FileAccess.get_file_as_string(path)
			)
			var allowed: PackedStringArray = TEXT_ALLOWED.get(path, PackedStringArray())
			for problem: String in Checks.hardcoded_text(literals, allowed):
				problems.append("%s %s" % [Checks.relative(path), problem])
	assert_true(problems.is_empty(), "寫死在程式的中文（改用翻譯表）：\n" + "\n".join(problems))


## 資料檔的 name、desc 是名稱的來源，翻譯表要和它一致（tools/data_strings.gd 的對應）。
func test_data_names_match_csv() -> void:
	var csv: Dictionary[String, String] = {}
	var file: FileAccess = FileAccess.open(CSV_PATH, FileAccess.READ)
	file.get_csv_line()
	while not file.eof_reached():
		var row: PackedStringArray = file.get_csv_line()
		if row.size() >= 2:
			csv[row[0]] = row[1]
	var problems: PackedStringArray = []
	for entry: Dictionary in DataStrings.entries(GameData):
		var key: String = entry["key"]
		if str(entry["text"]).is_empty():
			problems.append("%s 沒有 name" % entry["where"])
		elif csv.get(key, "") != entry["text"]:
			problems.append("%s：%s" % [entry["where"], key])
	assert_true(
		problems.is_empty(), "資料的名稱和翻譯表不一致（執行 tools/sync_strings.gd）：\n" + "\n".join(problems)
	)


## 依各系統組鍵的規則（盡量呼叫遊戲本身組鍵的函式）。
func _data_keys() -> PackedStringArray:
	var result: PackedStringArray = []
	for monster: Dictionary in GameData.monsters:
		result.append(EventHud.monster_name_key(str(monster["id"])))
	for skill_id: String in GameData.skills:
		result.append("SKILL_%s_NAME" % skill_id.to_upper())
		result.append("SKILL_%s_DESC" % skill_id.to_upper())
	for god_id: String in GameData.gods:
		result.append("GOD_%s_NAME" % god_id.to_upper())
		if RunBlessings.is_transform(GameData.gods[god_id]):
			result.append("GOD_%s_DESC" % god_id.to_upper())
	for potion_id: String in GameData.potions:
		result.append("POTION_%s_NAME" % potion_id.to_upper())
	for node: Dictionary in GameData.talents.get("nodes", []):
		result.append(str(node["id"]).to_upper() + "_NAME")
		result.append(str(node["id"]).to_upper() + "_DESC")
	for map_id: String in GameData.maps:
		result.append(ExpeditionPanel.map_name_key(map_id))
	for item_id: String in GameData.run_items:
		result.append("ITEM_%s_NAME" % item_id.to_upper())
	for card: Dictionary in GameData.cards.get("cards", []):
		var monster_id: String = GearDrops.card_monster(str(card["id"]))
		assert_ne(monster_id, "", "%s 的 ID 是 card_ + 怪物 ID" % card["id"])
		result.append(EventHud.monster_name_key(monster_id))
	for pet: Dictionary in GameData.pets.get("pets", []):
		for suffix: String in ["_NAME", "_EFFECT", "_ACCESSORY"]:
			result.append(PetText.prefix(str(pet["id"])) + suffix)
	for achievement: Dictionary in GameData.achievements:
		result.append(Achievements.name_key(str(achievement["id"])))
	for passive_id: String in GameData.passives:
		result.append("%s_NAME" % passive_id.to_upper())
		result.append("%s_DESC" % passive_id.to_upper())
	for gender: Variant in GameData.appearance.get("genders", []):
		var gender_id: String = str((gender as Dictionary).get("id", ""))
		for style: Dictionary in CharacterProfile.hair_styles(GameData.appearance, gender_id):
			result.append("%s_NAME" % str(style.get("id", "")).to_upper())
	for npc: Variant in GameData.hub.get("npcs", []):
		var npc_id: String = str((npc as Dictionary).get("id", ""))
		result.append(HubLayout.name_key(npc_id))
		result.append(HubLayout.desc_key(npc_id))
	return result


func test_self_check_orphan_keys() -> void:
	var literals: Array[Dictionary] = Checks.string_literals(
		'tr("UI_NOTICE_" + kind)\ntr("SKILL_%s_NAME" % id)\nvar x = "Ui_lower_"\nvar y = "UI_OK"\n'
	)
	var patterns: PackedStringArray = Checks.key_patterns(literals)
	assert_eq(patterns, PackedStringArray(["UI_NOTICE_", "SKILL_%s_NAME"]), "前綴與格式")
	var tokens: Dictionary[String, bool] = {}
	Checks.upper_tokens('"UI_OK" text = UI_TITLE', tokens)
	var keys: PackedStringArray = [
		"UI_OK",
		"UI_TITLE",
		"UI_NOTICE_SAVED",
		"SKILL_SW_BASH_NAME",
		"SKILL_SW_BASH_DESC",
		"GEAR_X",
		"UI_GONE"
	]
	assert_eq(
		Checks.orphan_keys(keys, tokens, patterns, PackedStringArray(["GEAR_X"])),
		PackedStringArray(["SKILL_SW_BASH_DESC", "UI_GONE"])
	)


func test_no_orphan_keys() -> void:
	var tokens: Dictionary[String, bool] = {}
	var patterns: PackedStringArray = PackedStringArray(DYNAMIC_KEY_PATTERNS.keys())
	for dir: String in USE_DIRS:
		for path: String in Checks.list_files(dir, USE_EXTENSIONS):
			if path == CSV_PATH:
				continue
			var text: String = FileAccess.get_file_as_string(path)
			Checks.upper_tokens(text, tokens)
			if path.get_extension() == "gd":
				for pattern: String in Checks.key_patterns(Checks.string_literals(text)):
					if not patterns.has(pattern):
						patterns.append(pattern)
	var data_keys: PackedStringArray = _data_keys()
	for entry: Dictionary in DataStrings.entries(GameData):
		data_keys.append(str(entry["key"]))
	var orphans: PackedStringArray = Checks.orphan_keys(_keys(), tokens, patterns, data_keys)
	assert_true(orphans.is_empty(), "翻譯表裡沒人用的鍵（手動刪掉）：\n" + "\n".join(orphans))


func test_no_press_again_confirmation() -> void:
	var found: PackedStringArray = _press_again(_csv_rows())
	assert_true(found.is_empty(), "要玩家再按一次確認的文字（改用 ConfirmDialog）：" + "、".join(found))


## 翻譯表的 鍵 → 文字。
func _csv_rows() -> Dictionary[String, String]:
	var csv: Dictionary[String, String] = {}
	var file: FileAccess = FileAccess.open(CSV_PATH, FileAccess.READ)
	file.get_csv_line()
	while not file.eof_reached():
		var row: PackedStringArray = file.get_csv_line()
		if row.size() >= 2:
			csv[row[0]] = row[1]
	return csv


## 文字符合 PRESS_AGAIN_PATTERN 的鍵。
func _press_again(rows: Dictionary[String, String]) -> PackedStringArray:
	var regex: RegEx = RegEx.create_from_string(PRESS_AGAIN_PATTERN)
	var result: PackedStringArray = []
	for key: String in rows:
		if regex.search(rows[key]) != null:
			result.append(key)
	return result
