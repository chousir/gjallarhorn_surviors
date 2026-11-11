extends AutoTestScenario
## smoke：開啟主場景、截一張圖、結束。用來確認遊戲能啟動並畫出東西。

const SETTING_MAIN_SCENE: String = "application/run/main_scene"


func run() -> void:
	var scene: Node = get_tree().current_scene
	if check(scene != null, "主場景已載入"):
		var expected: String = ProjectSettings.get_setting(SETTING_MAIN_SCENE)
		check_equal(scene.scene_file_path, expected, "目前場景是專案設定的主場景")
	await screenshot("01_main")
