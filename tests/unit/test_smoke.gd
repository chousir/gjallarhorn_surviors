extends GutTest
## 測試鏈的必過範例：這個檔案失敗代表 GUT 本身或執行腳本壞了，而不是遊戲邏輯壞了。


func test_gut_runs() -> void:
	assert_true(true, "GUT 能執行並回報斷言")


func test_autoloads_are_registered() -> void:
	# 以 --script 執行時 autoload 仍會載入（見 STATUS 的實測筆記）。
	var names: Array[String] = [
		"GameData", "SaveManager", "EventBus", "Session", "AudioManager", "AutoTest"
	]
	for autoload_name: String in names:
		assert_not_null(
			get_tree().root.get_node_or_null(autoload_name), "autoload 應存在：%s" % autoload_name
		)
