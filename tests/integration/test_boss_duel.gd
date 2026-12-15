extends GutTest
## 頭目對戰的門檻（SX-40）：代表性的組合（灰燼原野、種子 SEED；會閃的用 test_bot_run 同一個流派），
## 完整組合在 tools/boss_duel.gd 的報告 docs/reports/boss-duel.md。
## **讀現行資料**（data/ 與 tools/balance_profiles.json，不是凍結快照）：這是頭目數值的驗收，和資料閘門
## 一樣跟著現行資料走；改了頭目的血量或招式，這裡要跟著過。快照沒有 boss_ai 的演出秒數，也看不到重訂的 HP。
##
## 每一隻頭目、每一項檢查：
## - survive：會閃的 bot 打倒牠而且沒死。
## - avoid：會閃的 bot 避開 ≥ AVOID_MIN 的威脅預警（BossDuel 的定義；沒有威脅預警算過）。
## - kill_time：會閃的 bot 的擊殺時間在 boss_ai 目標放寬 KILL_SLACK 倍之內（目標是全部流派的中位數，
##   單一流派會偏；這一項防「又被秒殺」與「打不死」）。打不倒時由 survive 擋。
## - heavy：不閃的 bot（只打前兩隻控制時間）掉 ≥ 60% HP（最低 HP ≤ HEAVY_HP）或死亡。
## - 每一場的預警命中歸屬都和 HazardField.total_hits 對得上（mismatches = 0）。
## KNOWN_GAPS 是還沒達到、由後面的工作包處理的項目：列在這裡的檢查要**仍然不過**（過了就紅，提醒把它從
## 清單拿掉）；沒列的都要過。改完頭目招式的工作包要清空（值是負責的工作包）。

const BUILDER_PATH: String = "res://tools/balance_profile.gd"
const PROFILE_ID: String = "sw_weapon"
const STAND_PROFILE_ID: String = "mg_fire"
const MAP_ID: String = "map_ashen_marches"
const SEED: int = 2
const DELTA: float = 1.0 / 30.0
const AVOID_MIN: float = 0.85
const HEAVY_HP: float = 0.4
const KILL_SLACK: float = 2.0
const STAND_STOP_AFTER: String = "mini_fog_stalker"
## 「頭目 ID/檢查」→ 負責的工作包（原因見 docs/reports/boss-duel.md 與 phase-06h-boss-challenge.md）。
## 換血後的新頭目（招式尺寸與 HP 沿用前身）在種子 2 的對戰結果。
const KNOWN_GAPS: Dictionary[String, String] = {
	# 範本角色照 M-24／M-36 改成 Base／Job 10、T1 綠裝 +4（原本 15／15、T1 綠裝 +0）之後，
	# 對戰前那段遊玩的角色與亂數不同：霧行者 2 次中 1 次。招式沒改。
	"mini_fog_stalker/avoid": "WP6H.5",
	# SX-54（發動者死亡時預警作廢）之後，對戰前那段遊玩的走向不同，角色與亂數又不同（關掉作廢時
	# 結果和之前一模一樣）：掠焚者 6 次中 4 次、霧行者 5 次中 3 次、餘燼祭司 16 次中 3 次，都是閃避還在
	# 冷卻時被打中（hit_kinds 的 /cd）；灰燼巨像這次全閃掉，拿掉。招式沒改。號角改成開局時間軸
	# （M-47）之後餘燼祭司 13 次中 12 次（0.92），拿掉。
	"mini_pyre_ravager/avoid": "WP6H.5",
	# 超速怪、灰泥泥坑、擊退每步上限 0.4（SX-50）之後對戰前那段遊玩的走向又不同：灰燼巨像 4 次中 1 次，
	# 也是閃避還在冷卻時被打中（circle/cd）；三隻超速怪改回舊速度時是 6 次中 1 次，不是單一原因。招式沒改。
	# 同一次範本調整之後武器流派打不倒厄斯克（6 次預警中了 2 次）；6P.3 的新基準之後由 6H.5 重量。
	# 火盆改成開局全放、打倒火盆菁英直升 2 級（M-47.2）之後，bot 對戰前會去點火盆，等級變高：
	# 厄斯克打得倒了（survive 拿掉），但掠焚者 12.1、霧行者 14.9、餘燼祭司 13.7、厄斯克 41.4 秒就倒
	# （低於下限）；餘燼祭司 6 次中 3 次（閃避冷卻中）。招式與 HP 沒改，6H.5 照新基準重量。
	# 場地互動物件（M-46）之後，普攻在射程內沒有怪時會打物件，對戰前那段遊玩的亂數又不同：
	# 灰燼巨像全閃掉、厄斯克 7 次全閃掉、掠焚者 16.1、霧行者 18.0 秒（達標，拿掉）；灰燼巨像 12.4 秒就倒。
	# 戰術機關有效果、bot 會引怪去炸（M-46）之後，對戰前那段遊玩又不同：灰燼巨像 19.5、餘燼祭司
	# 20.2 秒（達標，拿掉），掠焚者 13.8 秒就倒；厄斯克 32 秒時剩 3% 血陣亡、6 次中 1 次（閃避冷卻中）。
	"mini_pyre_ravager/kill_time": "WP6H.5",
	"mini_ember_priest/avoid": "WP6H.5",
	"boss_esk/survive": "WP6H.5",
	"boss_esk/avoid": "WP6H.5",
}


func before_all() -> void:
	if GameData.data_root != DataLoader.DEFAULT_ROOT:
		GameData.load_from(DataLoader.DEFAULT_ROOT)


func _duel(profile_id: String, mode: int, stop_after: String) -> BossDuel:
	var builder: GDScript = load(BUILDER_PATH)
	var config: Dictionary = builder.load_config()
	var made: Dictionary = builder.create_run(config, profile_id, MAP_ID, SEED, null)
	var problems: PackedStringArray = made["built"]["problems"]
	assert_true(problems.is_empty(), "%s：角色建得出來 %s" % [profile_id, problems])
	var run: BotRun = made["run"]
	if run == null:
		return null
	run.delta = DELTA
	var duel: BossDuel = BossDuel.new(run, mode, GameData.get_balance_section("boss_ai"))
	duel.play(GameData.get_map(MAP_ID).get("bosses", []), [], stop_after)
	for result: Dictionary in duel.results:
		gut.p("%s %s" % [profile_id, JSON.stringify(result)])
	return duel


## 一項檢查：沒列在 KNOWN_GAPS 的要過；列了的要仍然不過。
func _judge(boss: String, check: String, ok: bool, detail: String) -> void:
	var key: String = "%s/%s" % [boss, check]
	if KNOWN_GAPS.has(key):
		gut.p("已知未達（%s）：%s %s" % [KNOWN_GAPS[key], key, detail])
		assert_false(ok, "%s 已經達到了，從 KNOWN_GAPS 拿掉（%s）" % [key, detail])
	else:
		assert_true(ok, "%s %s" % [key, detail])


func test_dodging_bot() -> void:
	var duel: BossDuel = _duel(PROFILE_ID, DuelBot.Mode.DODGE, "")
	if duel == null:
		return
	var ai: Dictionary = GameData.get_balance_section("boss_ai")
	assert_eq(duel.results.size(), 5, "4 隻頭目 + 災主")
	for result: Dictionary in duel.results:
		var boss: String = str(result["boss"])
		var outcome: String = str(result.get("outcome", ""))
		assert_eq(int(result.get("mismatches", -1)), 0, "%s：命中的歸屬對得上" % boss)
		_judge(boss, "survive", outcome == "killed", outcome)
		var threats: int = int(result.get("threats", 0))
		var avoided: float = 1.0 - float(result.get("hits", 0)) / float(maxi(threats, 1))
		_judge(
			boss,
			"avoid",
			avoided >= AVOID_MIN,
			"%.2f（%s／%d）" % [avoided, result.get("hits"), threats]
		)
		if outcome != "killed":
			continue
		var prefix: String = (
			"kill_time_boss_" if bool(result["calamity"]) else "kill_time_miniboss_"
		)
		var time: float = float(result.get("time", 0.0))
		var low: float = float(ai[prefix + "min"]) / KILL_SLACK
		var high: float = float(ai[prefix + "max"]) * KILL_SLACK
		_judge(
			boss, "kill_time", time >= low and time <= high, "%.1f 秒（%.0f～%.0f）" % [time, low, high]
		)


func test_standing_bot_takes_heavy_damage() -> void:
	var duel: BossDuel = _duel(STAND_PROFILE_ID, DuelBot.Mode.STAND, STAND_STOP_AFTER)
	if duel == null:
		return
	assert_eq(duel.results.size(), 2, "前兩隻")
	for result: Dictionary in duel.results:
		var boss: String = str(result["boss"])
		assert_eq(int(result.get("mismatches", -1)), 0, "%s：命中的歸屬對得上" % boss)
		var outcome: String = str(result.get("outcome", ""))
		var lowest: float = float(result.get("lowest_hp", 1.0))
		_judge(
			boss,
			"heavy",
			outcome == "died" or lowest <= HEAVY_HP,
			"%s 最低 HP %.2f" % [outcome, lowest]
		)


func test_known_gaps_name_real_checks() -> void:
	var bosses: PackedStringArray = []
	for entry: Variant in GameData.get_map(MAP_ID).get("bosses", []):
		bosses.append(str((entry as Dictionary).get("id", "")))
	for key: String in KNOWN_GAPS:
		var parts: PackedStringArray = key.split("/")
		assert_eq(parts.size(), 2, "%s：「頭目/檢查」" % key)
		if parts.size() == 2:
			assert_true(bosses.has(parts[0]), "%s：這張地圖的頭目" % key)
			assert_true(["survive", "avoid", "kill_time", "heavy"].has(parts[1]), "%s：檢查名稱" % key)
