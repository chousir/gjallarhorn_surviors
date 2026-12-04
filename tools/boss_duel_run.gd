extends RefCounted
## 頭目對戰的內容（tools/boss_duel.gd 在執行時載入）：跑一個分片的趟數、或把所有分片合併成報告。

const PROFILE_PATH: String = "res://tools/balance_profile.gd"
const REPORT_PATH: String = "res://docs/reports/boss-duel.md"
const DEFAULT_MAPS: String = "map_ashen_marches,map_nidavellir_deeps"
const DEFAULT_SEEDS: String = "1,2,3"
const DEFAULT_STAND: String = "sw_weapon,mg_fire"
const DEFAULT_OUT: String = ".artifacts/boss_duel"
const DELTA: float = 1.0 / 30.0
const MODE_NAMES: Dictionary[int, String] = {
	DuelBot.Mode.DODGE: "dodge",
	DuelBot.Mode.STAND: "stand",
}


static func main(options: Dictionary) -> int:
	var builder: GDScript = load(PROFILE_PATH)
	var config: Dictionary = builder.load_config(str(options.get("config", builder.CONFIG_PATH)))
	var out_dir: String = ProjectSettings.globalize_path(
		"res://" + str(options.get("out", DEFAULT_OUT))
	)
	if str(options.get("merge", "")) == "1":
		return _merge(out_dir)
	DirAccess.make_dir_recursive_absolute(out_dir)
	var profiles: PackedStringArray = (
		str(options.get("profiles", ",".join(builder.profile_ids(config)))).split(",")
	)
	var stand: PackedStringArray = str(options.get("stand_profiles", DEFAULT_STAND)).split(",")
	var maps: PackedStringArray = str(options.get("maps", DEFAULT_MAPS)).split(",")
	var seeds: PackedStringArray = str(options.get("seeds", DEFAULT_SEEDS)).split(",")
	var only: PackedStringArray = []
	if options.has("boss"):
		only = str(options["boss"]).split(",")
	var shard: PackedStringArray = str(options.get("shard", "0/1")).split("/")
	var shard_index: int = int(shard[0])
	var shard_count: int = maxi(1, int(shard[1]))
	var path: String = out_dir.path_join("shard_%d.jsonl" % shard_index)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	var case_index: int = -1
	for map_id: String in maps:
		for mode: int in [DuelBot.Mode.DODGE, DuelBot.Mode.STAND]:
			for profile_id: String in profiles:
				if mode == DuelBot.Mode.STAND and not stand.has(profile_id):
					continue
				for seed_text: String in seeds:
					case_index += 1
					if case_index % shard_count != shard_index:
						continue
					var started: int = Time.get_ticks_msec()
					var record: Dictionary = play_pass(
						builder, config, profile_id, map_id, int(seed_text), mode, only
					)
					record["wall_seconds"] = snappedf(
						float(Time.get_ticks_msec() - started) / 1000.0, 0.1
					)
					_append(path, record)
					print(
						(
							"[boss_duel] %s %s 種子 %s %s：%s（實際 %.0f 秒）"
							% [
								profile_id,
								map_id,
								seed_text,
								MODE_NAMES[mode],
								_brief(record),
								record["wall_seconds"],
							]
						)
					)
	return 0


## 一趟：建角色、照順序打這張地圖的頭目。only：只量這些頭目（打完最後一隻就停）。
static func play_pass(
	builder: GDScript,
	config: Dictionary,
	profile_id: String,
	map_id: String,
	seed_value: int,
	mode: int,
	only: PackedStringArray = []
) -> Dictionary:
	var made: Dictionary = builder.create_run(config, profile_id, map_id, seed_value, null)
	var built: Dictionary = made["built"]
	var record: Dictionary = {
		"profile": profile_id,
		"map": map_id,
		"seed": seed_value,
		"mode": MODE_NAMES[mode],
		"problems": built["problems"],
	}
	var run: BotRun = made["run"]
	if run == null or not (built["problems"] as PackedStringArray).is_empty():
		return record
	run.delta = DELTA
	var duel: BossDuel = BossDuel.new(run, mode, GameData.get_balance_section("boss_ai"))
	var bosses: Array = GameData.get_map(map_id).get("bosses", [])
	var stop_after: String = ""
	if not only.is_empty():
		for entry: Variant in bosses:
			if entry is Dictionary and only.has(str((entry as Dictionary).get("id", ""))):
				stop_after = str((entry as Dictionary)["id"])
	duel.play(bosses, only, stop_after)
	record["revives"] = duel.revives
	record["results"] = duel.results
	return record


static func _brief(record: Dictionary) -> String:
	if not (record.get("problems", []) as Array).is_empty():
		return "角色有問題 %s" % str(record["problems"])
	var parts: PackedStringArray = []
	for result: Variant in record.get("results", []):
		var row: Dictionary = result
		(
			parts
			. append(
				(
					"%s %s %.0f 秒 命中 %d／威脅 %d"
					% [
						row.get("boss", ""),
						row.get("outcome", "?"),
						float(row.get("time", 0.0)),
						int(row.get("hits", 0)),
						int(row.get("threats", 0)),
					]
				)
			)
		)
	return "；".join(parts)


static func _append(path: String, record: Dictionary) -> void:
	var file: FileAccess = FileAccess.open(
		path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE
	)
	file.seek_end()
	file.store_line(JSON.stringify(record))
	file.close()


## 讀 out_dir 底下所有 .jsonl（每行一趟）。
static func load_records(out_dir: String) -> Array[Dictionary]:
	var records: Array[Dictionary] = []
	var dir: DirAccess = DirAccess.open(out_dir)
	if dir == null:
		return records
	for file_name: String in dir.get_files():
		if not file_name.ends_with(".jsonl"):
			continue
		var text: String = FileAccess.get_file_as_string(out_dir.path_join(file_name))
		for line: String in text.split("\n", false):
			var parsed: Variant = JSON.parse_string(line)
			if parsed is Dictionary:
				records.append(parsed)
	return records


## 一隻頭目、一種 bot 的統計（rows：那些對戰的紀錄）。
static func summarize(rows: Array[Dictionary]) -> Dictionary:
	var kill_times: PackedFloat32Array = []
	var deaths: int = 0
	var timeouts: int = 0
	var threats: int = 0
	var hits: int = 0
	var telegraphs: int = 0
	var tick_hits: int = 0
	var mismatches: int = 0
	var dodges: int = 0
	var lowest: PackedFloat32Array = []
	var lost: PackedFloat32Array = []
	var transition: PackedFloat32Array = []
	var levels: PackedFloat32Array = []
	var kinds: Dictionary = {}
	var raw: PackedFloat32Array = [0.0, 0.0, 0.0, 0.0]
	for row: Dictionary in rows:
		var row_raw: Array = row.get("raw_taken", [])
		for k: int in mini(row_raw.size(), raw.size()):
			raw[k] += float(row_raw[k])
		var row_kinds: Variant = row.get("hit_kinds", {})
		if row_kinds is Dictionary:
			for kind: Variant in row_kinds:
				kinds[str(kind)] = int(kinds.get(str(kind), 0)) + int(row_kinds[kind])
		var outcome: String = str(row.get("outcome", ""))
		if outcome == "killed":
			kill_times.append(float(row["time"]))
			transition.append(float(row.get("transition_time", 0.0)))
		elif outcome == "died":
			deaths += 1
		else:
			timeouts += 1
		threats += int(row.get("threats", 0))
		hits += int(row.get("hits", 0))
		telegraphs += int(row.get("telegraphs", 0))
		tick_hits += int(row.get("tick_hits", 0))
		mismatches += int(row.get("mismatches", 0))
		dodges += int(row.get("dodges", 0))
		lowest.append(float(row.get("lowest_hp", 1.0)))
		lost.append(float(row.get("hp_lost", 0.0)))
		levels.append(float(row.get("level", 0)))
	return {
		"count": rows.size(),
		"kills": kill_times.size(),
		"deaths": deaths,
		"timeouts": timeouts,
		"kill_median": median(kill_times),
		"kill_min": _min(kill_times),
		"kill_max": _max(kill_times),
		"transition_median": median(transition),
		"threats": threats,
		"hits": hits,
		"telegraphs": telegraphs,
		"tick_hits": tick_hits,
		"mismatches": mismatches,
		"avoided": 1.0 - float(hits) / float(threats) if threats > 0 else 1.0,
		"dodges": float(dodges) / maxf(rows.size(), 1.0),
		"lowest_median": median(lowest),
		"lost_median": median(lost),
		"level_median": median(levels),
		"hit_kinds": kinds,
		"raw": raw,
		"heavy_share":
		float(_count_heavy(rows)) / float(rows.size()) if not rows.is_empty() else 0.0,
	}


## 「掉 ≥ 60% HP 或死亡」的對戰數（最低 HP ≤ 40% 或死亡）。
static func _count_heavy(rows: Array[Dictionary]) -> int:
	var heavy: int = 0
	for row: Dictionary in rows:
		if str(row.get("outcome", "")) == "died" or float(row.get("lowest_hp", 1.0)) <= 0.4:
			heavy += 1
	return heavy


static func median(values: PackedFloat32Array) -> float:
	if values.is_empty():
		return -1.0
	var sorted: PackedFloat32Array = values.duplicate()
	sorted.sort()
	var middle: int = sorted.size() / 2
	if sorted.size() % 2 == 1:
		return sorted[middle]
	return (sorted[middle - 1] + sorted[middle]) * 0.5


static func _min(values: PackedFloat32Array) -> float:
	var result: float = INF
	for value: float in values:
		result = minf(result, value)
	return result if result != INF else -1.0


static func _max(values: PackedFloat32Array) -> float:
	var result: float = -INF
	for value: float in values:
		result = maxf(result, value)
	return result if result != -INF else -1.0


static func _merge(out_dir: String) -> int:
	var records: Array[Dictionary] = load_records(out_dir)
	if records.is_empty():
		push_error("[boss_duel] %s 沒有紀錄" % out_dir)
		return 1
	var ai: Dictionary = GameData.get_balance_section("boss_ai")
	## 頭目 ID → bot → 對戰紀錄（附上流派）。
	var by_boss: Dictionary = {}
	var order: PackedStringArray = []
	var revives: int = 0
	var problems: PackedStringArray = []
	for record: Dictionary in records:
		revives += int(record.get("revives", 0))
		if not (record.get("problems", []) as Array).is_empty():
			problems.append("%s %s：%s" % [record["profile"], record["map"], record["problems"]])
		for result: Variant in record.get("results", []):
			var row: Dictionary = (result as Dictionary).duplicate()
			row["profile"] = record["profile"]
			row["seed"] = record["seed"]
			var boss: String = str(row["boss"])
			if not by_boss.has(boss):
				by_boss[boss] = {"dodge": [] as Array[Dictionary], "stand": [] as Array[Dictionary]}
				order.append(boss)
			(by_boss[boss][str(row["mode"])] as Array[Dictionary]).append(row)
	var lines: PackedStringArray = [
		"# 頭目對戰（WP6H.4）",
		"",
		(
			"> 由 `tools/boss_duel.gd` 產生（`--merge=1`），不要手改。%d 趟、對戰以外死亡補血 %d 次。"
			% [records.size(), revives]
		),
		"> 量法：範本角色（`tools/balance_profiles.json`）、預設難度，照正常的一局玩到頭目登場，再單挑（`game/bot/boss_duel.gd`）。",
		(
			"> 目標（`boss_ai`）：頭目 %.0f～%.0f 秒、災主 %.0f～%.0f 秒；會閃的避開 ≥ 85%% 的威脅預警；不閃的掉 ≥ 60%% HP 或死亡。"
			% [
				float(ai.get("kill_time_miniboss_min", 0.0)),
				float(ai.get("kill_time_miniboss_max", 0.0)),
				float(ai.get("kill_time_boss_min", 0.0)),
				float(ai.get("kill_time_boss_max", 0.0)),
			]
		),
		"",
		"## 每隻頭目",
		"",
		(
			"| 頭目 | HP | 等級 | 擊殺（會閃）中位數（範圍） | 擊殺／死亡／逾時 | 演出 | 避開威脅預警"
			+ " | 每場閃避 | 最低 HP（會閃） | 承傷（會閃）：身體／召喚物／投射物／預警"
			+ " | 不閃：掉 ≥ 60% 或死亡 | 不閃：最低 HP | 建議 HP |"
		),
		"| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |",
	]
	for boss: String in order:
		var dodge: Dictionary = summarize(by_boss[boss]["dodge"])
		var stand: Dictionary = summarize(by_boss[boss]["stand"])
		var sample: Array[Dictionary] = by_boss[boss]["dodge"]
		var hp: int = int(sample[0].get("boss_hp", 0)) if not sample.is_empty() else 0
		var is_calamity: bool = (
			bool(sample[0].get("calamity", false)) if not sample.is_empty() else false
		)
		(
			lines
			. append(
				(
					"| `%s` | %d | %.0f | %s | %d／%d／%d | %.1f 秒 | %s | %.1f | %.2f | %s | %s | %s | %s |"
					% [
						boss,
						hp,
						float(dodge["level_median"]),
						_kill_text(dodge),
						int(dodge["kills"]),
						int(dodge["deaths"]),
						int(dodge["timeouts"]),
						float(dodge["transition_median"]),
						_avoid_text(dodge),
						float(dodge["dodges"]),
						float(dodge["lowest_median"]),
						_raw_text(dodge),
						_share_text(stand),
						"%.2f" % float(stand["lowest_median"]) if int(stand["count"]) > 0 else "—",
						_suggest(hp, dodge, ai, is_calamity),
					]
				)
			)
		)
	(
		lines
		. append_array(
			[
				"",
				(
					"- 擊殺時間從頭目放下（離玩家 10 公尺）算到死亡；含換階段演出（「演出」欄）與停在門檻上的時間。"
					+ "中位數只算打倒的（死亡、逾時不算），沒打倒的有一半以上時不給建議 HP（中位數不可靠）。"
				),
				"- 避開威脅預警 = 1 − 結算時打中 ÷ 預備期間碰過的有傷害預警（不管迴避與無敵）；毒池每一跳另計。",
				"- 打中的種類：形狀（circle、ring、cone、line），只因貼身範圍打中的寫 guard，" + "那一刻閃避在冷卻中的加 /cd。",
				"- 建議 HP = 現在的 HP ×（目標中值 − 演出）÷（會閃的擊殺中位數 − 演出）（`03-formulas.md` 第 29 節）；改完要再量一次。",
				"",
				"## 各流派（會閃的，擊殺秒數；死亡寫「死」、逾時寫「逾」）",
				"",
			]
		)
	)
	var profiles: PackedStringArray = []
	for record: Dictionary in records:
		if str(record["mode"]) == "dodge" and not profiles.has(str(record["profile"])):
			profiles.append(str(record["profile"]))
	var header: String = "| 頭目 | " + " | ".join(profiles) + " |"
	lines.append(header)
	lines.append("| --- |" + " --- |".repeat(profiles.size()))
	for boss: String in order:
		var cells: PackedStringArray = []
		for profile_id: String in profiles:
			var times: PackedStringArray = []
			for row: Dictionary in by_boss[boss]["dodge"]:
				if str(row["profile"]) == profile_id:
					times.append(_cell(row))
			cells.append(" ".join(times) if not times.is_empty() else "—")
		lines.append("| `%s` | %s |" % [boss, " | ".join(cells)])
	lines.append_array(["", "## 自我檢查", ""])
	var mismatches: int = 0
	for boss: String in order:
		for mode: String in ["dodge", "stand"]:
			mismatches += int(summarize(by_boss[boss][mode])["mismatches"])
	lines.append("- 預警命中的歸屬和 `HazardField.total_hits` 對不上的步數：%d。" % mismatches)
	if not problems.is_empty():
		lines.append("- 建不出角色：%s" % "；".join(problems))
	lines.append("")
	var file: FileAccess = FileAccess.open(REPORT_PATH, FileAccess.WRITE)
	file.store_string("\n".join(lines))
	file.close()
	print("[boss_duel] 寫入 %s（%d 趟）" % [REPORT_PATH, records.size()])
	return 0


static func _kill_text(stats: Dictionary) -> String:
	if int(stats["kills"]) == 0:
		return "—"
	var censored: int = int(stats["count"]) - int(stats["kills"])
	return (
		"%.1f（%.1f～%.1f）%s"
		% [
			float(stats["kill_median"]),
			float(stats["kill_min"]),
			float(stats["kill_max"]),
			"，只算打倒的，另 %d 場沒打倒" % censored if censored > 0 else "",
		]
	)


static func _avoid_text(stats: Dictionary) -> String:
	var kinds: PackedStringArray = []
	var table: Dictionary = stats["hit_kinds"]
	var keys: Array = table.keys()
	keys.sort()
	for kind: Variant in keys:
		kinds.append("%s %d" % [kind, int(table[kind])])
	return (
		"%.0f%%（%d／%d，全部預警 %d，毒池 %d 跳%s）"
		% [
			float(stats["avoided"]) * 100.0,
			int(stats["hits"]),
			int(stats["threats"]),
			int(stats["telegraphs"]),
			int(stats["tick_hits"]),
			"；打中：" + "、".join(kinds) if not kinds.is_empty() else "",
		]
	)


## 承受的原始傷害的比例（頭目身體、召喚物、投射物、預警範圍）。
static func _raw_text(stats: Dictionary) -> String:
	var raw: PackedFloat32Array = stats["raw"]
	var total: float = 0.0
	for value: float in raw:
		total += value
	if total <= 0.0:
		return "—"
	var parts: PackedStringArray = []
	for value: float in raw:
		parts.append("%.0f%%" % (value / total * 100.0))
	return "／".join(parts)


static func _share_text(stats: Dictionary) -> String:
	if int(stats["count"]) == 0:
		return "—"
	return (
		"%.0f%%（%d 場，死 %d）"
		% [float(stats["heavy_share"]) * 100.0, int(stats["count"]), int(stats["deaths"])]
	)


static func _suggest(hp: int, stats: Dictionary, ai: Dictionary, is_calamity: bool) -> String:
	var low: float = float(
		ai.get("kill_time_boss_min" if is_calamity else "kill_time_miniboss_min", 0.0)
	)
	var high: float = float(
		ai.get("kill_time_boss_max" if is_calamity else "kill_time_miniboss_max", 0.0)
	)
	var measured: float = float(stats["kill_median"])
	if measured <= 0.0:
		return "—"
	if int(stats["kills"]) * 2 <= int(stats["count"]):
		return "—（死亡／逾時過半）"
	if measured >= low and measured <= high:
		return "（在目標內）"
	var fixed: float = maxf(float(stats["transition_median"]), 0.0)
	var scale: float = ((low + high) * 0.5 - fixed) / maxf(measured - fixed, 0.1)
	return str(roundi(float(hp) * scale / 100.0) * 100)


static func _cell(row: Dictionary) -> String:
	match str(row.get("outcome", "")):
		"killed":
			return "%.0f" % float(row["time"])
		"died":
			return "死"
	return "逾"
