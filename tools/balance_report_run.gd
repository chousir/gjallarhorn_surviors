extends RefCounted
## 平衡報告的內容（tools/balance_report.gd 在執行時載入；這裡可以直接用 GameData）。
## 在現行資料上跑 BotRun：兩職業、預設難度、固定種子、正式遊玩的設定加上永久裝備與卡片的掉落，
## 每局記等級時間、災主登場時的等級、存活、每分鐘承受的傷害、擊殺、菁英、掉落。只寫報告，不判定。

const CLASSES: PackedStringArray = ["swordsman", "mage"]
## 種子 3 同 test_bot_run；多跑幾個看分布（bot 對種子很敏感）。
const DEFAULT_SEEDS: PackedStringArray = ["1", "2", "3"]
## 災主登場後再玩這麼多秒（看進入災主戰的前段）。
const AFTER_CALAMITY: float = 40.0
const DELTA: float = 1.0 / 30.0


## 跑完所有局，回傳 Markdown。options：map、seeds（逗號分隔）。
static func run(options: Dictionary) -> String:
	var map_id: String = str(options.get("map", "map_ashen_marches"))
	var seeds: PackedStringArray = str(options.get("seeds", ",".join(DEFAULT_SEEDS))).split(",")
	var until: float = _calamity_time(map_id) + AFTER_CALAMITY
	var rows: PackedStringArray = []
	for class_id: String in CLASSES:
		for seed_text: String in seeds:
			var started: int = Time.get_ticks_msec()
			var summary: Dictionary = play(class_id, map_id, int(seed_text), until)
			print(
				(
					"[balance_report] %s 種子 %s：%.1f 秒"
					% [class_id, seed_text, float(Time.get_ticks_msec() - started) / 1000.0]
				)
			)
			rows.append(_row(summary))
	return _markdown(map_id, until, rows)


## 一局的數字。
static func play(class_id: String, map_id: String, seed_value: int, until: float) -> Dictionary:
	var start_skill: String = str(GameData.get_class_data(class_id).get(StartSkill.DEFAULT_KEY, ""))
	var bot_run: BotRun = BotRun.create(GameData, class_id, map_id, seed_value, null, start_skill)
	bot_run.delta = DELTA
	var battle: Battle = bot_run.battle
	battle.gear_drops = Arena.make_gear_drops(map_id, class_id, 0.0, battle.gear_rng)
	bot_run.play(until)
	var minutes: float = maxf(battle.run.elapsed / 60.0, 1.0 / 60.0)
	var taken: float = 0.0
	for value: float in bot_run.raw_taken:
		taken += value
	var loot: GearDrops = battle.gear_drops
	return {
		"class": class_id,
		"seed": seed_value,
		"lv5": bot_run.time_of_level(5),
		"lv10": bot_run.time_of_level(10),
		"calamity_level": bot_run.calamity_level,
		"alive": battle.run.is_alive(),
		"elapsed": battle.run.elapsed,
		"level": battle.run.level,
		"taken_per_minute": taken / minutes,
		"kills": battle.run.kills,
		"elites": battle.director.elites_spawned if battle.director != null else 0,
		"gear": loot.regular_dropped + loot.calamity_dropped if loot != null else 0,
		"cards": loot.cards_dropped if loot != null else 0,
		"lowest_hp": bot_run.lowest_hp_ratio,
	}


static func _calamity_time(map_id: String) -> float:
	for entry: Variant in GameData.get_map(map_id).get("bosses", []):
		if entry is Dictionary and bool((entry as Dictionary).get("calamity", false)):
			return float((entry as Dictionary).get("time", 0.0))
	return 0.0


static func _seconds(value: float) -> String:
	return "—" if value < 0.0 else "%d:%02d" % [int(value) / 60, int(value) % 60]


static func _row(s: Dictionary) -> String:
	var survived: String = "活著" if s["alive"] else "死亡 %s" % _seconds(s["elapsed"])
	return (
		"| %s | %d | %s | %s | %s | %s（Lv.%d） | %.0f | %d | %d | %d | %d | %.0f%% |"
		% [
			s["class"],
			s["seed"],
			_seconds(s["lv5"]),
			_seconds(s["lv10"]),
			"—" if int(s["calamity_level"]) < 0 else "Lv.%d" % s["calamity_level"],
			survived,
			s["level"],
			s["taken_per_minute"],
			s["kills"],
			s["elites"],
			s["gear"],
			s["cards"],
			float(s["lowest_hp"]) * 100.0,
		]
	)


static func _markdown(map_id: String, until: float, rows: PackedStringArray) -> String:
	var lines: PackedStringArray = [
		"# 平衡報告",
		"",
		(
			"> 由 `tools/balance_report.gd` 產生，不要手改。在**現行資料**（`data/`）上跑 bot："
			+ "預設難度、正式遊玩的設定（三選一、寶箱、烤肉、神祇、起手技能）加上永久裝備與卡片的掉落。"
		),
		"> 只是報告，不判定通過或失敗；有改平衡的工作包在回報中引用這裡的數字。bot 對種子很敏感，看多個種子的趨勢。",
		"",
		"- 產生時間：%s" % Time.get_datetime_string_from_system(false, true),
		"- 地圖：`%s`；模擬到 %s（災主登場後再 %d 秒），每步 1/30 秒" % [map_id, _seconds(until), int(AFTER_CALAMITY)],
		"",
		"| 職業 | 種子 | Lv.5 | Lv.10 | 災主登場時 | 結束時 | 每分鐘承受傷害 | 擊殺 | 菁英 | 裝備 | 卡片 | 最低 HP |",
		"| --- | ---: | ---: | ---: | ---: | --- | ---: | ---: | ---: | ---: | ---: | ---: |",
	]
	lines.append_array(rows)
	lines.append("")
	lines.append("- 每分鐘承受傷害：迴避與護甲之前的原始傷害（接觸、敵方投射物、頭目招式）÷ 存活分鐘數。")
	lines.append("- 菁英：生成導演放出的菁英數；裝備：一般掉落加災主掉落的件數。")
	return "\n".join(lines) + "\n"
