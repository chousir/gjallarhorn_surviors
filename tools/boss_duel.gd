extends SceneTree
## 頭目對戰（SX-40）：範本角色照正常的一局玩到每隻頭目登場，再單挑那一隻（BossDuel）。
## 用法（專案根目錄）：
##   跑：Godot --headless --path . --script res://tools/boss_duel.gd
##         -- --profiles=sw_weapon,mg_fire --maps=map_ashen_marches --seeds=1,2,3
##         --boss=boss_frostmane
##         --stand_profiles=sw_weapon,mg_fire --shard=0/5 --out=.artifacts/boss_duel
##   合併：同上加 --merge=1（讀 --out 底下所有 .jsonl，寫 docs/reports/boss-duel.md）
## 會閃的 bot 跑全部流派；不閃的 bot 只跑 --stand_profiles（預設每個職業一個）。
## 每一趟（流派 × 地圖 × 種子 × bot）一行 JSON 寫進 <out>/shard_<i>.jsonl。最後印 "BOSS_DUEL_FINISHED"。

const RUNNER_PATH: String = "res://tools/boss_duel_run.gd"


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	var options: Dictionary = {}
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--") and argument.contains("="):
			var parts: PackedStringArray = argument.substr(2).split("=", true, 1)
			options[parts[0]] = parts[1]
	var runner: GDScript = load(RUNNER_PATH)
	var code: int = runner.main(options)
	print("BOSS_DUEL_FINISHED")
	quit(code)
