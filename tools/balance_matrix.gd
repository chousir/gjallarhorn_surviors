extends SceneTree
## 平衡矩陣：六個流派 × 地圖 × 難度滑桿 × 種子，bot 帶進度範本的角色（tools/balance_profiles.json）。
## 用法（專案根目錄）：
##   跑：Godot --headless --path . --script res://tools/balance_matrix.gd
##         -- --profiles=sw_weapon,mg_fire --maps=map_ashen_marches --sliders=0,0.5,1 --seeds=1,2,3
##         --shard=0/4 --out=.artifacts/balance_matrix
##   合併：同上加 --merge=1（讀 --out 底下所有 .jsonl，寫 docs/reports/balance-matrix.md）
##   檢查角色：--check=1（只建角色、印出問題，不跑戰鬥）
##   換一份設定：--config=res://<路徑>.json（預設 tools/balance_profiles.json）
## 每局一行 JSON 寫進 <out>/shard_<i>.jsonl（跑完一局寫一行）。最後印 "BALANCE_MATRIX_FINISHED"。

const RUNNER_PATH: String = "res://tools/balance_matrix_run.gd"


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
	print("BALANCE_MATRIX_FINISHED")
	quit(code)
