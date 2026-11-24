extends "res://tests/fixtures/baseline_test.gd"
## 創角（S1.2-01～02、D-06）：名稱檢查、外觀資料（每個性別 4 種髮型、顏色、灰盒幾何體）、
## 創角的資料寫進存檔再讀回、灰盒外觀、設定的解析度格式。

const ROOT: String = "user://test_saves/character_creation"
## 灰盒髮型可以用的幾何體（GreyboxAvatar._mesh）。
const MESH_KINDS: PackedStringArray = [
	"sphere", "hemisphere", "box", "cylinder", "cone", "capsule", "torus"
]


func before_each() -> void:
	super()
	SaveStore.remove_tree(ROOT)


func after_all() -> void:
	super()
	SaveStore.remove_tree(ROOT)


func test_validate_name() -> void:
	var max_length: int = int(GameData.get_balance_section("save")["name_max_length"])
	assert_eq(CharacterProfile.validate_name("索爾薇", max_length), CharacterProfile.NAME_OK)
	assert_eq(CharacterProfile.validate_name("   ", max_length), CharacterProfile.NAME_EMPTY)
	assert_eq(CharacterProfile.validate_name("", max_length), CharacterProfile.NAME_EMPTY)
	assert_eq(
		CharacterProfile.validate_name("a".repeat(max_length + 1), max_length),
		CharacterProfile.NAME_TOO_LONG
	)
	assert_eq(
		CharacterProfile.validate_name("  %s  " % "a".repeat(max_length), max_length),
		CharacterProfile.NAME_OK,
		"前後空白不算"
	)
	assert_eq(CharacterProfile.validate_name("a\tb", max_length), CharacterProfile.NAME_INVALID)
	assert_eq(CharacterProfile.clean_name("  Sol  "), "Sol")


func test_appearance_data_has_four_hair_styles_per_gender() -> void:
	var appearance: Dictionary = GameData.appearance
	var genders: PackedStringArray = CharacterProfile.gender_ids(appearance)
	assert_eq(genders, PackedStringArray(["male", "female"]))
	for gender: String in genders:
		var styles: Array[Dictionary] = CharacterProfile.hair_styles(appearance, gender)
		assert_eq(styles.size(), 4, "%s 的髮型 4 種（D-06）" % gender)
		var suffix: String = gender.substr(0, 1)
		for i: int in styles.size():
			assert_eq(str(styles[i]["id"]), "hair_%s_%02d" % [suffix, i + 1], "ID 依 02-naming.md")
			var key: String = "%s_NAME" % str(styles[i]["id"]).to_upper()
			assert_ne(tr(key), key, "髮型名稱有翻譯：%s" % key)
			var parts: Array = styles[i]["parts"]
			assert_gt(parts.size(), 0)
			for part: Dictionary in parts:
				assert_has(MESH_KINDS, str(part["mesh"]), "%s 的幾何體種類" % styles[i]["id"])


func test_appearance_colors_are_valid() -> void:
	var appearance: Dictionary = GameData.appearance
	for key: String in ["hair_colors", "outfit_colors"]:
		var colors: Array = appearance[key]
		assert_gte(colors.size(), 4, key)
		for hex: Variant in colors:
			assert_true(Color.html_is_valid(str(hex)), "%s：%s" % [key, hex])
	assert_true(Color.html_is_valid(str(appearance["skin_color"])))
	assert_between(int(appearance["default_hair_color"]), 0, appearance["hair_colors"].size() - 1)
	assert_between(
		int(appearance["default_outfit_color"]), 0, appearance["outfit_colors"].size() - 1
	)


func test_hair_style_index_out_of_range_falls_back_to_first() -> void:
	var first: Dictionary = CharacterProfile.hair_style(GameData.appearance, "female", 0)
	assert_eq(CharacterProfile.hair_style(GameData.appearance, "female", 9), first)
	assert_eq(CharacterProfile.hair_style(GameData.appearance, "nobody", 0), {})


func test_created_character_round_trips_through_save() -> void:
	var allocation: AttributeAllocation = AttributeAllocation.for_creation(
		GameData.get_balance_section("attributes")
	)
	for i: int in 5:
		allocation.raise("int")
	var profile: Dictionary = CharacterProfile.build(
		"  芙蕾雅  ", "mage", "female", 2, "c8a165", "8a4fc4", allocation
	)
	var repo: SaveRepository = SaveRepository.new(ROOT, GameData.get_balance_section("save"))
	repo.load_account()
	var created: Dictionary = repo.create_character(profile)
	assert_false(created.is_empty(), "建立成功")
	var loaded: Dictionary = repo.load_character(str(created["id"]))
	assert_eq(loaded["name"], "芙蕾雅", "名稱去掉前後空白")
	assert_eq(loaded["class_id"], "mage")
	assert_eq(loaded["gender"], "female")
	assert_eq(loaded["appearance"], {"hair": 2, "hair_color": "c8a165", "outfit_color": "8a4fc4"})
	assert_eq(int(loaded["attributes"]["int"]), 6)
	assert_eq(loaded["unspent_points"], 48 - 10, "沒用完的點數保留（S1.2-02）")
	assert_eq(loaded["base_level"], 1)
	assert_eq(loaded["job_level"], 0)


func test_greybox_avatar_builds_hair_parts() -> void:
	var avatar: GreyboxAvatar = GreyboxAvatar.new()
	add_child_autofree(avatar)
	var data: Dictionary = {"hair": 3, "hair_color": "a8331f", "outfit_color": "336bd9"}
	avatar.apply("female", data, GameData.appearance)
	var style: Dictionary = CharacterProfile.hair_style(GameData.appearance, "female", 3)
	assert_eq(avatar.hair_part_count(), (style["parts"] as Array).size())
	var outfit: StandardMaterial3D = avatar.body.material_override
	assert_eq(outfit.albedo_color.to_html(false), "336bd9")
	avatar.apply("male", {"hair": 0}, GameData.appearance)
	assert_eq(avatar.hair_part_count(), 1, "換髮型時舊的幾何體移除")


func test_settings_resolution_format() -> void:
	assert_eq(GameSettings.parse_resolution("1600x900"), Vector2i(1600, 900))
	assert_eq(GameSettings.parse_resolution("1600"), Vector2i.ZERO)
	assert_eq(GameSettings.parse_resolution("ax9"), Vector2i.ZERO)
	assert_eq(GameSettings.parse_resolution("0x900"), Vector2i.ZERO)
	var config: Dictionary = GameData.get_balance_section("settings")
	var defaults: Dictionary = GameData.get_balance_section("save")["default_settings"]
	assert_has(config["resolutions"], defaults["resolution"], "預設解析度在清單裡")
	assert_has(config["window_modes"], defaults["window_mode"], "預設視窗模式在清單裡")
	for resolution: Variant in config["resolutions"]:
		assert_ne(GameSettings.parse_resolution(str(resolution)), Vector2i.ZERO, str(resolution))
