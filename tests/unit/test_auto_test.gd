extends GutTest
## AutoTest 的參數解析與名稱檢查（純函式部分）。實際執行情境的驗證在 autotest/selfcheck.gd。

const AutoTestScript: GDScript = preload("res://autoload/auto_test.gd")


func test_parse_args_key_value() -> void:
	var parsed: Dictionary[String, String] = AutoTestScript.parse_args(
		PackedStringArray(["--autotest=smoke", "--seed=42", "--map=map_mine"])
	)
	assert_eq(parsed.size(), 3)
	assert_eq(parsed["autotest"], "smoke")
	assert_eq(parsed["seed"], "42")
	assert_eq(parsed["map"], "map_mine")


func test_parse_args_flag_has_empty_value() -> void:
	var parsed: Dictionary[String, String] = AutoTestScript.parse_args(
		PackedStringArray(["--fast"])
	)
	assert_true(parsed.has("fast"))
	assert_eq(parsed["fast"], "")


func test_parse_args_keeps_equals_in_value() -> void:
	var parsed: Dictionary[String, String] = AutoTestScript.parse_args(
		PackedStringArray(["--expr=a=b"])
	)
	assert_eq(parsed["expr"], "a=b")


func test_parse_args_ignores_malformed() -> void:
	var parsed: Dictionary[String, String] = AutoTestScript.parse_args(
		PackedStringArray(["smoke", "-x", "--", "--=value", "res://ui/main/main.tscn"])
	)
	assert_eq(parsed.size(), 0)


func test_parse_args_empty() -> void:
	assert_eq(AutoTestScript.parse_args(PackedStringArray()).size(), 0)


func test_parse_timeout_uses_argument() -> void:
	var args: Dictionary[String, String] = {"autotest-timeout": "2.5"}
	assert_almost_eq(AutoTestScript.parse_timeout(args), 2.5, 0.0001)


func test_parse_timeout_falls_back_to_default() -> void:
	var default_timeout: float = AutoTestScript.DEFAULT_TIMEOUT_SEC
	var missing: Dictionary[String, String] = {}
	var not_a_number: Dictionary[String, String] = {"autotest-timeout": "soon"}
	var zero: Dictionary[String, String] = {"autotest-timeout": "0"}
	var negative: Dictionary[String, String] = {"autotest-timeout": "-5"}
	assert_almost_eq(AutoTestScript.parse_timeout(missing), default_timeout, 0.0001)
	assert_almost_eq(AutoTestScript.parse_timeout(not_a_number), default_timeout, 0.0001)
	assert_almost_eq(AutoTestScript.parse_timeout(zero), default_timeout, 0.0001)
	assert_almost_eq(AutoTestScript.parse_timeout(negative), default_timeout, 0.0001)


func test_valid_names() -> void:
	assert_true(AutoTestScenario.is_valid_name("smoke"))
	assert_true(AutoTestScenario.is_valid_name("stress_600"))
	assert_true(AutoTestScenario.is_valid_name("01_main"))


func test_invalid_names() -> void:
	assert_false(AutoTestScenario.is_valid_name(""), "空字串")
	assert_false(AutoTestScenario.is_valid_name("_scenario"), "底線開頭（基底類別檔）")
	assert_false(AutoTestScenario.is_valid_name("../secret"), "路徑穿越")
	assert_false(AutoTestScenario.is_valid_name("sub/smoke"), "子目錄")
	assert_false(AutoTestScenario.is_valid_name("Smoke"), "大寫")
	assert_false(AutoTestScenario.is_valid_name("smoke.gd"), "含副檔名")
	assert_false(AutoTestScenario.is_valid_name("smoke test"), "含空白")
