class_name GodModifier
extends RefCounted
## 神祇（S1.6-05～07）：掛在一個技能上、改變它運作方式的「技能修飾器」（04-architecture.md 第 7 節）。
## 資料在 data/draft/gods.json：每個數值是 [基礎, 每精煉一層的增加]，value(key) = 基礎 + 增加 × 精煉層數；
## 資料的 caps 可以給某個數值上限（尤彌爾的脈動次數）。
##
## 掛點（都由 Battle／SkillCaster 呼叫，沒有神祇時完全不呼叫，所以既有的戰鬥不受影響）：
## - param_scale／param_add／multiplier_scale：SkillInstance.param() 與 multiplier() 讀到的值（資料的
##   param_scale、param_add、multiplier_value 指定哪個參數用哪個數值）。
## - crit_bonus／crit_damage_bonus：這個技能的爆擊率與爆擊傷害加成（DamageCalculator.roll）。
## - on_cast：技能每發動一次（二重詠唱的第二次也算）。
## - on_hit：這一步這個技能的每一下「直接命中」（hits 的索引 k；包含打死的那一下，hits.killed[k] 判斷）。
##   神祇自己造成的傷害、爆炸等追加傷害都在這之後才加進 hits，所以不會再觸發 on_hit。
## - on_player_hit：怪物打玩家的每一下（含被迴避的），enemy 是出手的怪物索引。
## - on_player_damaged：玩家實際被扣 HP 的每一下（目前沒有神祇用到）。
## - step：延遲的效果（第二次爆炸、脈動）。延遲效果只存位置與時間，不存怪物索引。
## 神祇造成的傷害都記在原技能的名下（傷害統計與 tooltip 不必新增來源）。不依賴場景樹。

const EFFECT_PARAMS: String = "params"
const EFFECT_CRIT: String = "crit"
const LEGENDARY_QUALITY: int = 4
## 延遲效果的計時容許誤差（計時存在 PackedFloat32Array，0.6 − 0.6 可能剩一點點正數）。
const TIME_EPSILON: float = 1e-4

var id: String = ""
var skill_id: String = ""
var data: Dictionary = {}
## 精煉層數（第一次取得為 0；再抽到同一位 +1，S1.6-07）。
var refine: int = 0


## 依資料建立神祇；效果還沒實作的回傳 null（卡池會略過）。
static func create(god_data: Dictionary) -> GodModifier:
	var god: GodModifier = null
	match str(god_data.get("effect", "")):
		EFFECT_PARAMS, EFFECT_CRIT:
			god = GodModifier.new()
		"reflect":
			god = GodReflect.new()
		"low_hp_frenzy":
			god = GodLowHpFrenzy.new()
		"second_blast":
			god = GodSecondBlast.new()
		"pulse":
			god = GodPulse.new()
	if god != null:
		god.data = god_data
		god.id = str(god_data.get("id", ""))
		god.skill_id = str(god_data.get("skill", ""))
	return god


## 這位神祇的效果已經實作了嗎（卡池只出實作了的）。
static func is_implemented(god_data: Dictionary) -> bool:
	return create(god_data) != null


## 數值 = 基礎 + 每層增加 × 精煉層數。
func value(key: String) -> float:
	var entry: Variant = (data.get("values", {}) as Dictionary).get(key, [])
	if not entry is Array or (entry as Array).is_empty():
		return 0.0
	var pair: Array = entry
	var per_refine: float = float(pair[1]) if pair.size() > 1 else 0.0
	var amount: float = float(pair[0]) + per_refine * refine
	var caps: Variant = data.get("caps", {})
	if caps is Dictionary and (caps as Dictionary).has(key):
		amount = minf(amount, float((caps as Dictionary)[key]))
	return amount


# ---- 參數修飾 ----


func param_scale(key: String) -> float:
	var mapping: Variant = data.get("param_scale", {})
	if mapping is Dictionary and (mapping as Dictionary).has(key):
		return value(str((mapping as Dictionary)[key]))
	return 1.0


func param_add(key: String) -> float:
	var mapping: Variant = data.get("param_add", {})
	if mapping is Dictionary and (mapping as Dictionary).has(key):
		return value(str((mapping as Dictionary)[key]))
	return 0.0


func multiplier_scale() -> float:
	var key: String = str(data.get("multiplier_value", ""))
	return 1.0 if key.is_empty() else value(key)


func crit_bonus() -> float:
	return value("crit_bonus")


func crit_damage_bonus() -> float:
	return value("crit_damage_bonus")


# ---- 掛點（子類別覆寫） ----


## 掛上技能時（取得或精煉之後）呼叫一次。
func on_attach(_battle: Battle) -> void:
	pass


func on_cast(_battle: Battle, _skill: SkillInstance) -> void:
	pass


func on_hit(_battle: Battle, _k: int) -> void:
	pass


func on_player_hit(_battle: Battle, _enemy: int) -> void:
	pass


## 玩家實際被扣 HP 的每一下（amount = 扣掉的 HP；被迴避、被護盾完全吸收的不算）。
func on_player_damaged(_battle: Battle, _amount: float) -> void:
	pass


func step(_battle: Battle, _delta: float) -> void:
	pass


# ---- 共用 ----


## 以 center 為圓心、radius 內看得到的怪（exclude 以外）各打一下：傷害 = roll(scaling, multiplier)，
## 記在 source 名下，屬性是 element（被轉化的技能的屬性，ElementIds）。回傳打到的怪物索引。
static func strike_circle(
	battle: Battle,
	center: Vector2,
	radius: float,
	scaling: String,
	multiplier: float,
	source: String,
	element: int,
	exclude: int = -1
) -> PackedInt32Array:
	var struck: PackedInt32Array = []
	MapInteractables.circle(battle, center, radius, source)
	var inside: PackedInt32Array = battle.enemies.query_circle(center, radius)
	for index: int in Targeting.visible_only(battle.enemies, center, radius, inside):
		if index == exclude:
			continue
		var amount: float = battle.calculator.roll(scaling, multiplier)
		if battle.hits.strike(
			battle.enemies,
			index,
			amount,
			source,
			battle.calculator.last_crit,
			battle.calculator.last_type,
			element,
			battle.calculator.last_crit_multiplier
		):
			struck.append(index)
	return struck


## 卡片與 tooltip 的說明：GOD_<ID>_DESC 依資料的 text（[數值鍵, 格式]）依序填入
## （格式 percent = ×100、int = 整數、number = 最多一位小數）。
func description() -> String:
	var args: Array = []
	for entry: Variant in data.get("text", []):
		var pair: Array = entry
		var amount: float = value(str(pair[0]))
		match str(pair[1]):
			"percent":
				args.append(("%.1f" % (amount * 100.0)).trim_suffix(".0"))
			"int":
				args.append(str(roundi(amount)))
			_:
				args.append(("%.1f" % amount).trim_suffix(".0"))
	var template: String = TranslationServer.translate("GOD_%s_DESC" % id.to_upper())
	return template % args if template.count("%s") == args.size() else template


static func name_of(god_id: String) -> String:
	return TranslationServer.translate("GOD_%s_NAME" % god_id.to_upper())


## 這位神祇的技能實例（本局還沒學會時回傳 null）。
func skill_of(battle: Battle) -> SkillInstance:
	return battle.skills.get_skill(skill_id)
