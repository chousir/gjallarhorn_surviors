class_name QualityModel
extends RefCounted
## 品質的共用規則（03-formulas.md 第 13 節，SX-27；平衡區段 quality 與 loot）。升級卡、寶箱卡、
## 裝備掉落都從這裡取品質權重與強化倍率；config 是已經併入 quality 區段的設定字典。不依賴場景樹。
##
## - 發現率模型 discovery_model：shift（舊：從普通移走百分點，Formulas.quality_weights）或
##   exponential（Formulas.quality_weights_exponential）。缺少時是 shift。
## - 最低品質 min_quality_mode：clamp（舊：擲出來低於最低品質就拉到最低品質）或 exclude（低於最低品質的
##   權重歸 0 再正規化）。缺少時是 clamp。
## - 強化倍率：scale = multiplier 的詞條值 = base × upgrade_factor。傳說依 legendary_upgrade_mode：
##   dual_epic_plus_rare = 史詩倍率 + 稀有倍率（同一個詞條）；multiplier_3x 與 none = 傳說自己的倍率。
## - 整數詞條（scale = integer，數量卡）的值 = integer_upgrades[品質]；傳說 dual 同樣是史詩值 + 稀有值
##   （integer_parts），multiplier_3x 與 none = 傳說自己的值。

const MODEL_SHIFT: String = "shift"
const MODEL_EXPONENTIAL: String = "exponential"
const MIN_MODE_CLAMP: String = "clamp"
const MIN_MODE_EXCLUDE: String = "exclude"
const LEGENDARY_NONE: String = "none"
const LEGENDARY_DUAL: String = "dual_epic_plus_rare"
const LEGENDARY_MULTIPLIER_3X: String = "multiplier_3x"

const QUALITY_RARE: int = 2
const QUALITY_EPIC: int = 3
const QUALITY_LEGENDARY: int = 4


## 五種品質的權重（百分點，含發現率）。
static func weights(config: Dictionary, discovery: float) -> PackedFloat32Array:
	var base: PackedFloat32Array = PackedFloat32Array(config.get("quality_base", [1.0]))
	if str(config.get("discovery_model", MODEL_SHIFT)) == MODEL_EXPONENTIAL:
		return Formulas.quality_weights_exponential(discovery, base)
	return Formulas.quality_weights(
		discovery,
		base,
		float(config.get("quality_shift_per_10pct", 0.0)),
		PackedFloat32Array(config.get("quality_shift_split", []))
	)


## 最低品質是不是用 exclude（低於最低品質的權重歸 0 再正規化）。
static func excludes_below_min(config: Dictionary) -> bool:
	return str(config.get("min_quality_mode", MIN_MODE_CLAMP)) == MIN_MODE_EXCLUDE


## 低於 min_quality 的權重歸 0；剩下的權重全是 0 時回傳原本的權重（呼叫端再拉到最低品質）。
static func without_below(source: PackedFloat32Array, min_quality: int) -> PackedFloat32Array:
	var result: PackedFloat32Array = source.duplicate()
	var remaining: float = 0.0
	for index: int in result.size():
		if index < min_quality:
			result[index] = 0.0
		else:
			remaining += maxf(0.0, result[index])
	return result if remaining > 0.0 else source


## 擲品質序號（最低 min_quality）：exclude 時先排除低於最低品質的權重；clamp 時擲完再拉到最低品質。
static func roll(config: Dictionary, discovery: float, rng: Rng, min_quality: int = 0) -> int:
	var table: PackedFloat32Array = weights(config, discovery)
	if min_quality > 0 and excludes_below_min(config):
		table = without_below(table, min_quality)
	return maxi(min_quality, maxi(0, rng.pick_weighted(table)))


## scale = multiplier 的詞條在某品質的倍率（upgrade_multipliers；傳說依 legendary_upgrade_mode）。
static func upgrade_factor(config: Dictionary, quality: int) -> float:
	var parts: PackedFloat32Array = legendary_parts(config, quality)
	if not parts.is_empty():
		return parts[0] + parts[1]
	return _by_quality(config.get("upgrade_multipliers", []), quality)


## 傳說 dual 的兩個組成倍率 [史詩, 稀有]；不是傳說或模式不是 dual 時回傳空陣列。
static func legendary_parts(config: Dictionary, quality: int) -> PackedFloat32Array:
	return _dual_parts(config, quality, "upgrade_multipliers")


## scale = integer 的詞條在某品質的值（integer_upgrades，取整數；傳說 dual = 史詩值 + 稀有值）。
static func integer_upgrade(config: Dictionary, quality: int) -> int:
	var parts: PackedFloat32Array = integer_parts(config, quality)
	if not parts.is_empty():
		return roundi(parts[0] + parts[1])
	return roundi(_by_quality(config.get("integer_upgrades", []), quality))


## 整數詞條的傳說 dual 組成 [史詩值, 稀有值]（取整數）；不是傳說或模式不是 dual 時回傳空陣列。
static func integer_parts(config: Dictionary, quality: int) -> PackedFloat32Array:
	var parts: PackedFloat32Array = _dual_parts(config, quality, "integer_upgrades")
	for index: int in parts.size():
		parts[index] = float(roundi(parts[index]))
	return parts


static func _dual_parts(config: Dictionary, quality: int, key: String) -> PackedFloat32Array:
	if quality < QUALITY_LEGENDARY:
		return PackedFloat32Array()
	if str(config.get("legendary_upgrade_mode", LEGENDARY_NONE)) != LEGENDARY_DUAL:
		return PackedFloat32Array()
	var list: Variant = config.get(key, [])
	return PackedFloat32Array([_by_quality(list, QUALITY_EPIC), _by_quality(list, QUALITY_RARE)])


static func _by_quality(list: Variant, quality: int) -> float:
	if not list is Array or (list as Array).is_empty() or quality < 0:
		return 0.0
	var values: Array = list
	return float(values[mini(quality, values.size() - 1)])
