extends RefCounted
## 平衡報告的內容（tools/balance_report.gd 在執行時載入；這裡可以直接用 GameData）。
## 在現行資料上跑 BotRun：兩職業、預設難度、固定種子、正式遊玩的設定加上永久裝備與卡片的掉落，
## 每局記等級時間、災主登場時的等級、存活、每分鐘承受的傷害、擊殺、菁英、掉落。只寫報告，不判定。
## 最後用各職業的平均擊殺數（依階級）做掉落模擬：每局照掉落機率擲 DROP_RUNS 次。

const CLASSES: PackedStringArray = ["swordsman", "mage"]
## 種子 3 同 test_bot_run；多跑幾個看分布（bot 對種子很敏感）。
const DEFAULT_SEEDS: PackedStringArray = ["1", "2", "3"]
## 災主登場後再玩這麼多秒（看進入災主戰的前段）。
const AFTER_CALAMITY: float = 40.0
const DELTA: float = 1.0 / 30.0
## bot 的閃避門檻從平衡矩陣的設定檔讀（和平衡矩陣同一份）。
const PROFILE_BUILDER: String = "res://tools/balance_profile.gd"
const DROP_RUNS: int = 1000
const DROP_SEED: int = 7
const RANK_IDS: PackedStringArray = ["normal", "elite", "miniboss", "boss"]
## 滿難度（五個滑桿全滿、戰利品加成 +100%）通關一局的擊殺組成，取自平衡矩陣滑桿 1.0 的通關局
## （docs/reports/balance-matrix.md），頭目與災主各打倒全部。
const FULL_KILLS: PackedInt32Array = [13200, 80, 4, 1]
## 預設難度通關一局的擊殺組成（平衡矩陣滑桿 0 的通關局）。未練角色的 bot 常活不到最後，
## 所以另外列這一組固定的。
const DEFAULT_KILLS: PackedInt32Array = [3800, 70, 4, 1]
const FULL_LOOT_BONUS: float = 1.0


## 跑完所有局，回傳 Markdown。options：map、seeds（逗號分隔）。
static func run(options: Dictionary) -> String:
	var map_id: String = str(options.get("map", "map_ashen_marches"))
	var seeds: PackedStringArray = str(options.get("seeds", ",".join(DEFAULT_SEEDS))).split(",")
	var until: float = _calamity_time(map_id) + AFTER_CALAMITY
	var rows: PackedStringArray = []
	var drop_rows: PackedStringArray = []
	for class_id: String in CLASSES:
		var kills: PackedFloat32Array = [0.0, 0.0, 0.0, 0.0]
		var finished: int = 0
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
			if not summary["alive"]:
				continue
			finished += 1
			for rank: int in RANK_IDS.size():
				kills[rank] += float(summary["kills_by_rank"][rank])
		if finished > 0:
			for rank: int in RANK_IDS.size():
				kills[rank] /= finished
			var counts: PackedInt32Array = []
			for rank: int in RANK_IDS.size():
				counts.append(roundi(kills[rank]))
			counts[3] = 1
			drop_rows.append(_drop_row(class_id, "預設", map_id, counts, 0.0, str(finished)))
		else:
			drop_rows.append("| %s | 預設 | — | — | — | 沒有活到最後的局 | — | — | 0 |" % class_id)
		drop_rows.append(_drop_row(class_id, "預設（矩陣）", map_id, DEFAULT_KILLS, 0.0, "矩陣"))
		drop_rows.append(_drop_row(class_id, "滿難度", map_id, FULL_KILLS, FULL_LOOT_BONUS, "矩陣"))
	return _markdown(map_id, until, rows, drop_rows, _egg_rows())


## 掉落模擬：counts 是一般怪、菁英、頭目、災主的擊殺數；角色的發現率 0。
static func _drop_row(
	class_id: String,
	label: String,
	map_id: String,
	counts: PackedInt32Array,
	loot_bonus: float,
	sample: String
) -> String:
	var rng: Rng = Rng.new(DROP_SEED)
	var table: GearDrops = Arena.make_gear_drops(map_id, class_id, loot_bonus, rng)
	var gear_total: int = 0
	var card_total: int = 0
	var gear_in_range: int = 0
	for run: int in DROP_RUNS:
		var gear: int = 0
		var cards: int = 0
		for rank: int in RANK_IDS.size():
			var gear_chance: float = table.gear_chance(RANK_IDS[rank])
			var card_chance: float = table.card_chance(RANK_IDS[rank])
			for k: int in counts[rank]:
				if rng.chance(gear_chance):
					gear += 1
				if rng.chance(card_chance):
					cards += 1
		gear_total += gear
		card_total += cards
		if gear >= 2 and gear <= 4:
			gear_in_range += 1
	return (
		"| %s | %s | %d | %d | %d | %.2f | %.0f%% | %.2f | %s |"
		% [
			class_id,
			label,
			counts[0],
			counts[1],
			counts[2],
			float(gear_total) / DROP_RUNS,
			100.0 * gear_in_range / DROP_RUNS,
			float(card_total) / DROP_RUNS,
			sample,
		]
	)


static func _joined(values: PackedInt32Array) -> String:
	var parts: PackedStringArray = []
	for value: int in values:
		parts.append(str(value))
	return "／".join(parts)


## 寵物蛋：每個來源打倒一次掉蛋的機率（不吃戰利品加成與發現率；已經有的不掉）。
static func _egg_rows() -> PackedStringArray:
	var keeper: PetKeeper = PetKeeper.from_game_data()
	var result: PackedStringArray = []
	for pet_id: String in keeper.ids():
		var sources: Dictionary = keeper.egg_sources(pet_id)
		for monster_id: Variant in sources:
			var chance: float = float(sources[monster_id])
			(
				result
				. append(
					(
						"| %s | `%s` | %.0f%% | %s |"
						% [
							pet_id,
							monster_id,
							chance * 100.0,
							"%.0f" % (1.0 / chance) if chance > 0.0 else "—",
						]
					)
				)
			)
	return result


## 一局的數字。
static func play(class_id: String, map_id: String, seed_value: int, until: float) -> Dictionary:
	var start_skill: String = str(GameData.get_class_data(class_id).get(StartSkill.DEFAULT_KEY, ""))
	var bot_run: BotRun = BotRun.create(GameData, class_id, map_id, seed_value, null, start_skill)
	bot_run.delta = DELTA
	var builder: GDScript = load(PROFILE_BUILDER)
	bot_run.bot.configure_dodge(builder.bot_dodge(builder.load_config()))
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
		"kills_by_rank": battle.kills_by_rank,
		"elites": battle.director.elites_spawned if battle.director != null else 0,
		"gear": loot.regular_dropped + loot.calamity_dropped if loot != null else 0,
		"cards": loot.cards_dropped if loot != null else 0,
		"lowest_hp": bot_run.lowest_hp_ratio,
		"events": _event_counts(battle.director),
	}


## 事件次數：圍攻潮、菁英小隊、號角成功:失敗:沒人理、火盆點燃／放了幾座。
static func _event_counts(director: SpawnDirector) -> String:
	if director == null:
		return "—"
	var events: EventDirector = director.events
	return (
		"%d／%d／%d:%d:%d／%d/%d"
		% [
			events.sieges,
			events.squads,
			events.defenses_won,
			events.defenses_lost,
			events.defenses_ignored,
			events.braziers_lit,
			events.braziers_placed,
		]
	)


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
		"| %s | %d | %s | %s | %s | %s（Lv.%d） | %.0f | %d | %d | %d | %d | %.0f%% | %s |"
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
			s["events"],
		]
	)


static func _markdown(
	map_id: String,
	until: float,
	rows: PackedStringArray,
	drop_rows: PackedStringArray,
	egg_rows: PackedStringArray
) -> String:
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
		"| 職業 | 種子 | Lv.5 | Lv.10 | 災主登場時 | 結束時 | 每分鐘承受傷害 | 擊殺 | 菁英 | 裝備 | 卡片 | 最低 HP | 事件 |",
		"| --- | ---: | ---: | ---: | ---: | --- | ---: | ---: | ---: | ---: | ---: | ---: | --- |",
	]
	lines.append_array(rows)
	lines.append("")
	lines.append("- 每分鐘承受傷害：迴避與護甲之前的原始傷害（接觸、敵方投射物、頭目招式）÷ 存活分鐘數。")
	lines.append("- 菁英：生成導演放出的菁英數；裝備：一般掉落加災主掉落的件數。")
	lines.append("- 事件：圍攻潮／菁英小隊／號角低鳴 成功:失敗:沒人理／古代火盆 點燃/放置 的次數。")
	lines.append("")
	lines.append("## 掉落模擬")
	lines.append("")
	lines.append(
		(
			"「預設」用上表各職業**活到最後的局**的平均擊殺數（到模擬結束為止），加上打倒災主 1 隻，戰利品加成 0。"
			+ "「預設（矩陣）」與「滿難度」用 WP6B.11 平衡矩陣通關局的擊殺組成（一般怪／菁英／頭目／災主："
			+ (
				"預設 %s，滿難度 %s），滿難度的戰利品加成 +%d%%。"
				% [_joined(DEFAULT_KILLS), _joined(FULL_KILLS), roundi(FULL_LOOT_BONUS * 100.0)]
			)
		)
	)
	lines.append("照現行掉落機率各擲 %d 局；角色的發現率 0（發現率會把卡片機率最多乘到 caps.card_discovery 的倍數）。" % DROP_RUNS)
	lines.append("災主戰實際打多久因人而異，這裡只算到模擬結束；打得越久，災主戰的菁英掉得越多。")
	lines.append("")
	lines.append("| 職業 | 難度 | 一般怪 | 菁英 | 頭目 | 裝備（平均） | 2～4 件的局 | 卡片（平均） | 取樣局數 |")
	lines.append("| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |")
	lines.append_array(drop_rows)
	lines.append("")
	lines.append("## 寵物蛋")
	lines.append("")
	lines.append("每個來源打倒一次掉蛋的機率（`data/pets.json`）；頭目與災主每局各出現一次，所以「平均局數」是打倒那隻來源怪的局數。")
	lines.append("")
	lines.append("| 寵物 | 來源 | 每次機率 | 平均局數 |")
	lines.append("| --- | --- | ---: | ---: |")
	lines.append_array(egg_rows)
	return "\n".join(lines) + "\n"
