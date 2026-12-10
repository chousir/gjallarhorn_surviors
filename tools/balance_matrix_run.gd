extends RefCounted
## 平衡矩陣的內容（tools/balance_matrix.gd 在執行時載入）。跑一個分片的局、或把所有分片合併成報告。

const PROFILE_PATH: String = "res://tools/balance_profile.gd"
const REPORT_PATH: String = "res://docs/reports/balance-matrix.md"
const DEFAULT_MAPS: String = "map_ashen_marches,map_nidavellir_deeps"
const DEFAULT_SLIDERS: String = "0,0.5,1"
const DEFAULT_SEEDS: String = "1,2,3"
const DEFAULT_OUT: String = ".artifacts/balance_matrix"
## 災主登場後最多再打這麼多秒；打倒災主就提早結束。
const CLEAR_MARGIN: float = 300.0
const DELTA: float = 1.0 / 30.0
## 受到的傷害記前幾名的來源（怪物／招式、總量、次數、單次最大）。
const TAKEN_ROWS: int = 8
const CURVE_LEVELS: PackedInt32Array = [5, 10, 20, 30]
## 經驗估算：從這個等級練到範本的等級要幾局（第一張地圖從新角色開始）。
const START_LEVELS: Dictionary = {
	"map_ashen_marches": Vector2i(1, 0),
	"map_nidavellir_deeps": Vector2i(10, 10),
}


static func main(options: Dictionary) -> int:
	var builder: GDScript = load(PROFILE_PATH)
	var config: Dictionary = builder.load_config(str(options.get("config", builder.CONFIG_PATH)))
	var out_dir: String = ProjectSettings.globalize_path(
		"res://" + str(options.get("out", DEFAULT_OUT))
	)
	if str(options.get("check", "")) == "1":
		return _check(builder, config)
	if str(options.get("merge", "")) == "1":
		return _merge(builder, config, out_dir)
	DirAccess.make_dir_recursive_absolute(out_dir)
	var profiles: PackedStringArray = (
		str(options.get("profiles", ",".join(builder.profile_ids(config)))).split(",")
	)
	var maps: PackedStringArray = str(options.get("maps", DEFAULT_MAPS)).split(",")
	var sliders: PackedStringArray = str(options.get("sliders", DEFAULT_SLIDERS)).split(",")
	var seeds: PackedStringArray = str(options.get("seeds", DEFAULT_SEEDS)).split(",")
	var shard: PackedStringArray = str(options.get("shard", "0/1")).split("/")
	var shard_index: int = int(shard[0])
	var shard_count: int = maxi(1, int(shard[1]))
	var path: String = out_dir.path_join("shard_%d.jsonl" % shard_index)
	# 每次跑都從空檔開始：合併讀資料夾裡所有 .jsonl，留著上一次的紀錄會混進報告。
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var case_index: int = -1
	for map_id: String in maps:
		for slider: String in sliders:
			for profile_id: String in profiles:
				for seed_text: String in seeds:
					case_index += 1
					if case_index % shard_count != shard_index:
						continue
					var started: int = Time.get_ticks_msec()
					var record: Dictionary = play(
						builder, config, profile_id, map_id, float(slider), int(seed_text)
					)
					record["wall_seconds"] = snappedf(
						float(Time.get_ticks_msec() - started) / 1000.0, 0.1
					)
					_append(path, record)
					print(
						(
							"[balance_matrix] %s %s 滑桿 %s 種子 %s：%s %.0f 秒（實際 %.0f 秒）"
							% [
								profile_id,
								map_id,
								slider,
								seed_text,
								_outcome(record),
								float(record.get("elapsed", 0.0)),
								record["wall_seconds"],
							]
						)
					)
	return 0


## 一局。slider：五個難度滑桿都放在這個位置。
static func play(
	builder: GDScript,
	config: Dictionary,
	profile_id: String,
	map_id: String,
	slider: float,
	seed_value: int
) -> Dictionary:
	var settings: DifficultySettings = DifficultySettings.new(
		GameData.get_balance_section("difficulty")
	)
	for key: String in DifficultySettings.KEYS:
		settings.set_position(key, slider)
	var made: Dictionary = builder.create_run(config, profile_id, map_id, seed_value, settings)
	var built: Dictionary = made["built"]
	var record: Dictionary = {
		"profile": profile_id,
		"map": map_id,
		"slider": slider,
		"seed": seed_value,
		"problems": built["problems"],
	}
	var run: BotRun = made["run"]
	if run == null or not (built["problems"] as PackedStringArray).is_empty():
		return record
	run.delta = DELTA
	var battle: Battle = run.battle
	record["start_max_hp"] = roundi(battle.run.max_hp)
	run.play(_calamity_time(map_id) + CLEAR_MARGIN)
	var summary: Dictionary = run.summary()
	for key: String in [
		"class", "cleared", "alive", "elapsed", "level", "kills", "calamity_at", "calamity_level"
	]:
		record[key] = summary[key]
	record["skills"] = summary["skills"]
	record["god"] = summary["god"]
	record["damage"] = summary["damage"]
	record["lowest_hp"] = summary["lowest_hp"]
	record["max_hp"] = summary["max_hp"]
	record["raw_taken"] = summary["raw_taken"]
	record["recent_taken"] = summary["recent_taken"]
	record["near_at_end"] = summary["near_at_end"]
	for key: String in ["dodges", "dodges_hazard", "dodges_crowd"]:
		record[key] = summary[key]
	var taken_rows: Array = []
	for row: Dictionary in battle.damage_taken.rows(battle.run.elapsed).slice(0, TAKEN_ROWS):
		(
			taken_rows
			. append(
				[
					"%s/%s" % [row[DamageTakenLog.KEY_MONSTER], row[DamageTakenLog.KEY_ABILITY]],
					roundi(row[DamageTakenLog.KEY_TOTAL]),
					row[DamageTakenLog.KEY_HITS],
					roundi(row[DamageTakenLog.KEY_MAX]),
				]
			)
		)
	record["taken"] = taken_rows
	record["kills_by_rank"] = Array(battle.kills_by_rank)
	record["total_xp"] = roundi(battle.run.total_xp)
	# 結算的 Base／Job 經驗用打折後的結算經驗（經驗等級差、settlement_uses_xp_gain；03-formulas.md 第 21 節）。
	record["settlement_xp"] = roundi(battle.run.settlement_xp)
	var curve: Dictionary = {}
	for level: int in CURVE_LEVELS:
		curve[str(level)] = snappedf(run.time_of_level(level), 0.1)
	record["curve"] = curve
	return record


static func _check(builder: GDScript, config: Dictionary) -> int:
	var failed: int = 0
	for map_id: Variant in config.get("templates", {}):
		for profile_id: String in builder.profile_ids(config):
			var made: Dictionary = builder.create_run(config, profile_id, str(map_id), 1, null)
			var built: Dictionary = made["built"]
			var problems: PackedStringArray = built["problems"]
			if not problems.is_empty():
				failed += 1
			var run: BotRun = made["run"]
			print(
				(
					"[balance_matrix] %s %s：天賦 %d 點、金框 %s、GS %.0f、最大 HP %s、技能 %s、問題 %s"
					% [
						profile_id,
						map_id,
						int(built.get("talent_points", 0)),
						str(built.get("keystone", "")),
						float(built.get("gear_score", 0.0)),
						str(roundi(run.battle.run.max_hp)) if run != null else "—",
						str(run.summary()["skills"]) if run != null else "—",
						"無" if problems.is_empty() else "; ".join(problems),
					]
				)
			)
	return 1 if failed > 0 else 0


static func _append(path: String, record: Dictionary) -> void:
	var file: FileAccess = FileAccess.open(
		path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE
	)
	file.seek_end()
	file.store_line(JSON.stringify(record))
	file.close()


static func _outcome(record: Dictionary) -> String:
	if not (record.get("problems", []) as Array).is_empty():
		return "角色有問題"
	if bool(record.get("cleared", false)):
		return "通關"
	if bool(record.get("alive", false)):
		return "活到上限"
	return "陣亡"


static func _calamity_time(map_id: String) -> float:
	for entry: Variant in GameData.get_map(map_id).get("bosses", []):
		if entry is Dictionary and bool((entry as Dictionary).get("calamity", false)):
			return float((entry as Dictionary).get("time", 0.0))
	return 0.0


static func _seconds(value: float) -> String:
	return "—" if value < 0.0 else "%d:%02d" % [int(value) / 60, int(value) % 60]


# --- 合併成報告 ---


static func _merge(builder: GDScript, config: Dictionary, out_dir: String) -> int:
	var records: Array[Dictionary] = []
	for file_name: String in DirAccess.get_files_at(out_dir):
		if not file_name.ends_with(".jsonl"):
			continue
		for line: String in FileAccess.get_file_as_string(out_dir.path_join(file_name)).split("\n"):
			var parsed: Variant = (
				JSON.parse_string(line) if not line.strip_edges().is_empty() else null
			)
			if parsed is Dictionary and (parsed["problems"] as Array).is_empty():
				records.append(parsed)
	if records.is_empty():
		push_error("[balance_matrix] %s 沒有結果" % out_dir)
		return 1
	var profiles: PackedStringArray = builder.profile_ids(config)
	var maps: PackedStringArray = _distinct(records, "map")
	var sliders: PackedStringArray = _distinct(records, "slider")
	var lines: PackedStringArray = [
		"# 平衡矩陣",
		"",
		(
			"> 由 `tools/balance_matrix.gd --merge=1` 產生，不要手改。"
			+ "bot 帶進度範本的角色（`tools/balance_profiles.json`）跑**現行資料**；"
			+ "分析在 `phase-06-balance.md`。"
		),
		"",
		"- 產生時間：%s；%d 局" % [Time.get_datetime_string_from_system(false, true), records.size()],
		"- 每局跑到打倒災主、陣亡或災主登場後 %d 秒；五個難度滑桿都放在同一個位置（0 = 預設難度）。" % int(CLEAR_MARGIN),
		"",
	]
	lines.append_array(_profile_table(builder, config, profiles, maps))
	lines.append_array(_clear_table(records, profiles, maps, sliders))
	for map_id: String in maps:
		lines.append_array(_detail_table(records, profiles, map_id))
		lines.append_array(_damage_table(records, profiles, map_id))
	lines.append_array(_skill_table(records, maps))
	lines.append_array(_xp_table(config, records, maps))
	var file: FileAccess = FileAccess.open(REPORT_PATH, FileAccess.WRITE)
	file.store_string("\n".join(lines) + "\n")
	file.close()
	print("[balance_matrix] 寫入 %s（%d 局）" % [REPORT_PATH, records.size()])
	return 0


static func _distinct(records: Array[Dictionary], key: String) -> PackedStringArray:
	var values: PackedStringArray = []
	for record: Dictionary in records:
		var value: String = str(record[key])
		if not values.has(value):
			values.append(value)
	values.sort()
	return values


static func _select(
	records: Array[Dictionary], profile_id: String, map_id: String, slider: String = ""
) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for record: Dictionary in records:
		if str(record["profile"]) != profile_id or str(record["map"]) != map_id:
			continue
		if not slider.is_empty() and not is_equal_approx(float(record["slider"]), float(slider)):
			continue
		result.append(record)
	return result


static func _profile_table(
	builder: GDScript, config: Dictionary, profiles: PackedStringArray, maps: PackedStringArray
) -> PackedStringArray:
	var lines: PackedStringArray = [
		"## 角色",
		"",
		"| 流派 | 地圖 | Base | Job | 天賦點 | 金框 | GS | 起手技能 |",
		"| --- | --- | ---: | ---: | ---: | --- | ---: | --- |",
	]
	for map_id: String in maps:
		var template: Dictionary = config["templates"][map_id]
		for profile_id: String in profiles:
			var built: Dictionary = builder.build(config, profile_id, map_id)
			(
				lines
				. append(
					(
						"| %s | %s | %d | %d | %d | %s | %.0f | %s |"
						% [
							profile_id,
							map_id,
							int(template["base_level"]),
							int(template["job_level"]),
							int(built["talent_points"]),
							"—" if str(built["keystone"]).is_empty() else str(built["keystone"]),
							float(built["gear_score"]),
							str(builder.profile(config, profile_id).get("start_skill", "")),
						]
					)
				)
			)
	lines.append("")
	return lines


static func _clear_table(
	records: Array[Dictionary],
	profiles: PackedStringArray,
	maps: PackedStringArray,
	sliders: PackedStringArray
) -> PackedStringArray:
	var header: String = "| 流派 |"
	var align: String = "| --- |"
	for map_id: String in maps:
		for slider: String in sliders:
			header += " %s 滑桿 %s |" % [map_id.trim_prefix("map_"), slider]
			align += " --- |"
	var lines: PackedStringArray = [
		"## 通關率",
		"",
		"每格：打倒災主／局數（活到上限 n、陣亡的平均時間）。",
		"",
		header,
		align,
	]
	for profile_id: String in profiles:
		var row: String = "| %s |" % profile_id
		for map_id: String in maps:
			for slider: String in sliders:
				row += " %s |" % _clear_cell(_select(records, profile_id, map_id, slider))
		lines.append(row)
	lines.append("")
	return lines


static func _clear_cell(runs: Array[Dictionary]) -> String:
	if runs.is_empty():
		return "—"
	var cleared: int = 0
	var alive: int = 0
	var death_time: float = 0.0
	var deaths: int = 0
	for record: Dictionary in runs:
		if bool(record["cleared"]):
			cleared += 1
		elif bool(record["alive"]):
			alive += 1
		else:
			deaths += 1
			death_time += float(record["elapsed"])
	var notes: PackedStringArray = []
	if alive > 0:
		notes.append("活到上限 %d" % alive)
	if deaths > 0:
		notes.append("陣亡 %s" % _seconds(death_time / deaths))
	return (
		"%d／%d" % [cleared, runs.size()]
		+ ("（%s）" % "、".join(notes) if not notes.is_empty() else "")
	)


## 預設難度的細節：等級曲線、災主登場時的等級、擊殺、最低 HP、通關時間。
static func _detail_table(
	records: Array[Dictionary], profiles: PackedStringArray, map_id: String
) -> PackedStringArray:
	var lines: PackedStringArray = [
		"## %s（預設難度）" % map_id,
		"",
		"| 流派 | 局數 | 開局最大 HP | Lv.10 | Lv.20 | Lv.30 | 災主登場時 | 打倒災主的時間 | 擊殺 | 最低 HP | 閃避（預警／被包圍） | 神祇 |",
		"| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | --- |",
	]
	for profile_id: String in profiles:
		var runs: Array[Dictionary] = _select(records, profile_id, map_id, "0")
		if runs.is_empty():
			continue
		var gods: PackedStringArray = []
		var calamity_levels: PackedStringArray = []
		var clear_times: PackedStringArray = []
		var kills: float = 0.0
		var lowest: float = 0.0
		var dodges: Vector3 = Vector3.ZERO
		for record: Dictionary in runs:
			kills += float(record["kills"])
			lowest += float(record["lowest_hp"])
			dodges += Vector3(
				float(record.get("dodges", 0)),
				float(record.get("dodges_hazard", 0)),
				float(record.get("dodges_crowd", 0))
			)
			if int(record["calamity_level"]) > 0:
				calamity_levels.append("Lv.%d" % int(record["calamity_level"]))
			if bool(record["cleared"]):
				clear_times.append(_seconds(float(record["elapsed"])))
			var god: String = str(record["god"])
			if not god.is_empty() and not gods.has(god):
				gods.append(god)
		(
			lines
			. append(
				(
					"| %s | %d | %d | %s | %s | %s | %s | %s | %.0f | %.0f%% | %.0f（%.1f／%.0f） | %s |"
					% [
						profile_id,
						runs.size(),
						int(runs[0]["start_max_hp"]),
						_average_time(runs, "10"),
						_average_time(runs, "20"),
						_average_time(runs, "30"),
						"、".join(calamity_levels) if not calamity_levels.is_empty() else "—",
						"、".join(clear_times) if not clear_times.is_empty() else "—",
						kills / runs.size(),
						100.0 * lowest / runs.size(),
						dodges.x / runs.size(),
						dodges.y / runs.size(),
						dodges.z / runs.size(),
						"、".join(gods) if not gods.is_empty() else "—",
					]
				)
			)
		)
	lines.append("")
	lines.append("等級時間是有到那一級的局的平均（括號內是到達的局數）。")
	lines.append("")
	return lines


static func _average_time(runs: Array[Dictionary], level: String) -> String:
	var total: float = 0.0
	var count: int = 0
	for record: Dictionary in runs:
		var value: float = float(record["curve"].get(level, -1.0))
		if value >= 0.0:
			total += value
			count += 1
	if count == 0:
		return "—"
	return (
		"%s（%d）" % [_seconds(total / count), count]
		if count < runs.size()
		else _seconds(total / count)
	)


## 各流派的傷害佔比（所有難度合計）：前幾名來源。
static func _damage_table(
	records: Array[Dictionary], profiles: PackedStringArray, map_id: String
) -> PackedStringArray:
	var lines: PackedStringArray = [
		"### %s 的傷害佔比（所有難度合計，前 6 名）" % map_id,
		"",
		"| 流派 | 來源（佔比） |",
		"| --- | --- |",
	]
	for profile_id: String in profiles:
		var totals: Dictionary = {}
		var sum: float = 0.0
		for record: Dictionary in _select(records, profile_id, map_id):
			for source: Variant in record["damage"]:
				var value: float = float(record["damage"][source])
				totals[source] = float(totals.get(source, 0.0)) + value
				sum += value
		if sum <= 0.0:
			continue
		var keys: Array = totals.keys()
		keys.sort_custom(func(a: Variant, b: Variant) -> bool: return totals[a] > totals[b])
		var parts: PackedStringArray = []
		for k: int in mini(6, keys.size()):
			parts.append("%s %.0f%%" % [keys[k], 100.0 * float(totals[keys[k]]) / sum])
		lines.append("| %s | %s |" % [profile_id, "、".join(parts)])
	lines.append("")
	return lines


## 每個技能：學到的局的比例、學到的局裡的平均傷害佔比（依職業與地圖，所有流派與難度）。
static func _skill_table(records: Array[Dictionary], maps: PackedStringArray) -> PackedStringArray:
	var lines: PackedStringArray = [
		"## 技能的選取與傷害",
		"",
		"學到的局 = 結束時技能欄裡有它的局（含起手技能）；佔比只算學到的局。流派固定偏好自己分支的技能，沒被偏好的技能學到的局少，不代表沒有價值。",
		"",
		"| 職業 | 地圖 | 技能 | 學到的局 | 平均等級 | 平均傷害佔比 |",
		"| --- | --- | --- | ---: | ---: | ---: |",
	]
	for class_id: String in ["swordsman", "mage"]:
		for map_id: String in maps:
			var runs: Array[Dictionary] = []
			for record: Dictionary in records:
				if str(record["class"]) == class_id and str(record["map"]) == map_id:
					runs.append(record)
			if runs.is_empty():
				continue
			var learned: Dictionary = {}
			for skill_id: Variant in GameData.skills:
				var data: Dictionary = GameData.skills[skill_id]
				if (
					str(data.get("class", "")) == class_id
					and str(data.get("behavior", "")) != StartSkill.BASIC_ATTACK_BEHAVIOR
				):
					learned[str(skill_id)] = [0, 0.0, 0.0]
			for record: Dictionary in runs:
				var sum: float = 0.0
				for source: Variant in record["damage"]:
					sum += float(record["damage"][source])
				for entry: Variant in record["skills"]:
					var parts: PackedStringArray = str(entry).split(" Lv.")
					if not learned.has(parts[0]):
						continue
					var stats: Array = learned[parts[0]]
					stats[0] += 1
					stats[1] += float(parts[1]) if parts.size() > 1 else 0.0
					stats[2] += float(record["damage"].get(parts[0], 0.0)) / maxf(sum, 1.0)
			var ids: Array = learned.keys()
			ids.sort()
			for skill_id: Variant in ids:
				var stats: Array = learned[skill_id]
				var count: int = stats[0]
				(
					lines
					. append(
						(
							"| %s | %s | %s | %d／%d | %s | %s |"
							% [
								class_id,
								map_id.trim_prefix("map_"),
								skill_id,
								count,
								runs.size(),
								"%.1f" % (stats[1] / count) if count > 0 else "—",
								"%.1f%%" % (100.0 * stats[2] / count) if count > 0 else "—",
							]
						)
					)
				)
	lines.append("")
	return lines


## 經驗：預設難度每局結算的 Base／Job 經驗（打倒災主有通關加成），以及練到範本等級要幾局。
static func _xp_table(
	config: Dictionary, records: Array[Dictionary], maps: PackedStringArray
) -> PackedStringArray:
	var level_config: Dictionary = GameData.get_balance_section("character_level")
	var lines: PackedStringArray = [
		"## 經驗",
		"",
		"預設難度、所有流派的平均。局數 = 從起點練到該地圖範本的 Base／Job 等級，每局都拿這個平均（第一張地圖的新角色實際上前幾局拿得比較少，見 `balance-latest.md`）。",
		"",
		"| 地圖 | 局數 | 本局經驗 | 結算 Base | 結算 Job | 起點 | 範本 | Base 要幾局 | Job 要幾局 |",
		"| --- | ---: | ---: | ---: | ---: | --- | --- | ---: | ---: |",
	]
	var catalog: MapCatalog = MapCatalog.from_data(GameData.expeditions)
	for map_id: String in maps:
		var runs: Array[Dictionary] = []
		for record: Dictionary in records:
			if str(record["map"]) == map_id and is_zero_approx(float(record["slider"])):
				runs.append(record)
		if runs.is_empty():
			continue
		var run_xp: float = 0.0
		var base_gain: float = 0.0
		var job_gain: float = 0.0
		for record: Dictionary in runs:
			run_xp += float(record["total_xp"])
			var reward: Dictionary = CharacterProgress.rewards(
				float(record.get("settlement_xp", record["total_xp"])),
				bool(record["cleared"]),
				level_config,
				catalog.settlement_multiplier_of(map_id)
			)
			base_gain += float(reward[CharacterProgress.KEY_BASE_XP])
			job_gain += float(reward[CharacterProgress.KEY_JOB_XP])
		run_xp /= runs.size()
		base_gain /= runs.size()
		job_gain /= runs.size()
		var start: Vector2i = START_LEVELS.get(map_id, Vector2i(1, 0))
		var template: Dictionary = config["templates"][map_id]
		var base_need: int = 0
		for level: int in range(start.x, int(template["base_level"])):
			base_need += CharacterProgress.base_xp_to_next(level, level_config)
		var job_need: int = 0
		for level: int in range(start.y, int(template["job_level"])):
			job_need += CharacterProgress.job_xp_to_next(level, level_config)
		(
			lines
			. append(
				(
					"| %s | %d | %.0f | %.0f | %.0f | Base %d／Job %d | Base %d／Job %d | %.1f | %.1f |"
					% [
						map_id,
						runs.size(),
						run_xp,
						base_gain,
						job_gain,
						start.x,
						start.y,
						int(template["base_level"]),
						int(template["job_level"]),
						base_need / maxf(base_gain, 1.0),
						job_need / maxf(job_gain, 1.0),
					]
				)
			)
		)
	lines.append("")
	return lines
