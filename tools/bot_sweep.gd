extends SceneTree
## 校正工具：headless 跑幾局 BotRun，每局印一行 JSON（BotRun.summary 加上等級曲線）。
## 用法（專案根目錄）：
##   Godot --headless --path . --script res://tools/bot_sweep.gd -- --class=swordsman --seeds=1,2
##     --count=0 --until=760 --map=map_ashen_marches --delta=0.0333
## --count：敵人數量滑桿的位置（0 = 預設難度 ×1、1 = ×3）。--until：模擬到幾秒（遊戲時間）。
## --dodge=0：bot 不閃避（預設照 tools/balance_profiles.json 的 bot_dodge 閃避）。
## 輸出以 "BOTRUN " 開頭的行是結果，最後印 "BOTSWEEP_FINISHED"。

const PROFILE_BUILDER: String = "res://tools/balance_profile.gd"


func _initialize() -> void:
	var options: Dictionary = {
		"class": "swordsman",
		"seeds": "1",
		"count": "0",
		"until": "760",
		"map": "map_ashen_marches",
		"delta": str(1.0 / 30.0),
		"dodge": "1",
	}
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--") and argument.contains("="):
			var parts: PackedStringArray = argument.substr(2).split("=", true, 1)
			options[parts[0]] = parts[1]
	# autoload 在第一個 process 之後才準備好，所以延到下一幀再跑。
	process_frame.connect(_run.bind(options), CONNECT_ONE_SHOT)


func _run(options: Dictionary) -> void:
	var game_data: Node = root.get_node("GameData")
	var balance: Dictionary = game_data.get("balance")
	var builder: GDScript = load(PROFILE_BUILDER)
	var dodge: Dictionary = (
		builder.call("bot_dodge", builder.call("load_config")) if options["dodge"] == "1" else {}
	)
	for class_id: String in str(options["class"]).split(","):
		for seed_text: String in str(options["seeds"]).split(","):
			var settings: DifficultySettings = DifficultySettings.new(balance.get("difficulty", {}))
			settings.set_position(DifficultySettings.ENEMY_COUNT, float(options["count"]))
			var started: int = Time.get_ticks_msec()
			var run: BotRun = BotRun.create(
				game_data, class_id, str(options["map"]), int(seed_text), settings
			)
			run.delta = float(options["delta"])
			run.bot.configure_dodge(dodge)
			run.play(float(options["until"]))
			var summary: Dictionary = run.summary()
			summary["seed"] = int(seed_text)
			summary["count"] = float(options["count"])
			summary["wall_seconds"] = snappedf(float(Time.get_ticks_msec() - started) / 1000.0, 0.1)
			var curve: PackedFloat32Array = []
			for value: float in run.level_times:
				curve.append(snappedf(value, 0.1))
			summary["curve"] = curve
			summary["arrivals"] = run.arrivals
			summary["picks"] = run.bot.picks
			print("BOTRUN " + JSON.stringify(summary))
	print("BOTSWEEP_FINISHED")
	quit(0)
