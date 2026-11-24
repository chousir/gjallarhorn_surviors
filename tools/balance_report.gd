extends SceneTree
## 平衡報告：在現行資料上跑 bot，寫到 docs/reports/balance-latest.md（內容見 tools/balance_report_run.gd）。
## 用法（專案根目錄）：
##   Godot --headless --path . --script res://tools/balance_report.gd
##     -- --seeds=1,2,3 --map=map_ashen_marches
## 最後印 "BALANCE_REPORT_FINISHED"。

## 執行時才載入：以 --script 執行時，編譯期還看不到 autoload，用到 GameData 的類別會編譯失敗。
const RUNNER_PATH: String = "res://tools/balance_report_run.gd"
const OUTPUT_PATH: String = "res://docs/reports/balance-latest.md"


func _initialize() -> void:
	# autoload 在第一個 process 之後才準備好，所以延到下一幀再跑。
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	var options: Dictionary = {}
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--") and argument.contains("="):
			var parts: PackedStringArray = argument.substr(2).split("=", true, 1)
			options[parts[0]] = parts[1]
	var runner: GDScript = load(RUNNER_PATH)
	var text: String = runner.run(options)
	var file: FileAccess = FileAccess.open(OUTPUT_PATH, FileAccess.WRITE)
	file.store_string(text)
	file.close()
	print(text)
	print("BALANCE_REPORT_FINISHED")
	quit(0)
