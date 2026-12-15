class_name SaveSchema
extends RefCounted
## 存檔的資料模型（04-architecture.md 第 10 節）：帳號檔與角色檔的欄位、預設值、型別整理、基本檢查。
## 帳號檔放跨角色共用的進度（S1.1-05），角色檔放每個角色獨立的進度（S1.1-04）。
## 欄位的意義一旦有玩家進度就不可以改；要改就提高版本並在 SaveMigrator 加遷移步驟。

const KIND_ACCOUNT: String = "account"
const KIND_CHARACTER: String = "character"
## 目前的版本。提高時要在 SaveMigrator.for_kind 加上舊版 → 新版的步驟。
## 帳號檔第 2 版：卡片依部位限制，鑲在不允許部位的卡退回收藏。第 3 版：怪物換血（D-25）的怪物 ID
## （卡片、紀錄、首殺成就；SaveMigrator.ROSTER_6J）。第 4 版：長矛、符文書刪除並退款（D-27）。
## 第 5～8 版見 SaveMigrator.for_kind（第 8 版：特權兩階段，M-42）。
## 角色檔第 2 版：天賦配置版本 talent_layout。
const ACCOUNT_VERSION: int = 8
const CHARACTER_VERSION: int = 2
const VERSION_KEY: String = "version"
## 角色檔的天賦配置版本（和 data/talents/rules.json 的 layouts[職業] 比對，見 SaveRepository）。
const KEY_TALENT_LAYOUT: String = "talent_layout"

## 帳號檔（跨角色共用，S1.1-05）的欄位與預設值。settings 的預設值另外由 平衡區段 的
## save.default_settings 提供（見 normalize_account）。
const ACCOUNT_FIELDS: Dictionary = {
	"silver": 0,
	"marks": 0,
	"saga_points": 0,
	## 抽選特權 ID → 等級；沒有列出的用 平衡區段 privileges 的初始等級。
	"privilege_levels": {},
	## 裝備倉庫：裝備實例的清單。
	"gear_storage": [],
	## 下一個裝備實例 ID（角色檔的 equipped 存的是這個 ID）。
	"next_gear_uid": 1,
	## 卡片收藏：卡片 ID → 張數。
	"cards": {},
	## 精煉礦石（向行商購買、精煉時消耗）：礦石 ID → 個數。
	"ores": {},
	## 行商每日限購（OreSale）：紀錄的日期（YYYY-MM-DD，本機日期）與那天買的個數（礦石 ID → 個數）。
	## 新欄位，讀檔時補上。
	"daily_purchase_date": "",
	"daily_purchases": {},
	## 寵物（PetKeeper）：每隻 {id, intimacy, accessory（已買配件）, equipped（穿著配件）, evolved}。
	## 用 PetKeeper 讀寫（會整理型別）。
	"pets": [],
	## 沒有使用（配件記在 pets 的每一筆）；保留欄位不刪。
	"pet_accessories": [],
	## 已解鎖染料。
	"dyes": [],
	## 成就 ID → 1 = 已在吟遊史官領取傳頌點數（Achievements；進度由 records 與 cleared_maps 算）。
	"achievements": {},
	## 成就用的累積紀錄（Achievements.RECORD_*）：kills、refines、job_level（各角色最高的 Job 等級）、
	## slain:<頭目或災主 ID>、card:<卡片 ID>（收集過的種類）→ 整數。新欄位，讀檔時補上，不需要遷移。
	"records": {},
	## 已通關的地圖 ID。
	"cleared_maps": [],
	"settings": {},
	## 選角畫面的順序（角色 ID）；建立時加在最後，刪除時移除。
	"character_order": [],
	## 上次進入的角色 ID（選角畫面預設選它）。
	"last_character_id": "",
	## 上次出發的遠征：{map_id, difficulty: 滑桿 ID → 位置 0～1}；統領介面預設沿用。
	"last_expedition": {},
}

## 角色檔（每個角色獨立，S1.1-04）的欄位與預設值。等級的起點是規格（SX-02：Base 1、Job 0）。
const CHARACTER_FIELDS: Dictionary = {
	"id": "",
	"name": "",
	"class_id": "",
	"gender": "",
	## 外觀：髮型索引、髮色、服裝色（S1.2-01）。
	"appearance": {"hair": 0, "hair_color": "", "outfit_color": ""},
	## 建立時間（Unix 秒）。
	"created_at": 0,
	"base_level": 1,
	"base_xp": 0,
	"job_level": 0,
	"job_xp": 0,
	## 職業階段（JobTier）：1 = 1 轉、2 = 2 轉。新欄位，讀檔時補上，不需要遷移。
	"job_tier": 1,
	## 六項素質的已分配值（StatIds.ATTRIBUTES 的字串 → 值；初始值見 平衡區段 attributes）。
	"attributes": {},
	## 還沒分配的素質點（創角剩下的與 Base 升級取得的）。
	"unspent_points": 0,
	## 天賦節點 ID → 等級。
	"talents": {},
	## 2 轉天賦節點 ID → 等級（TalentTree 的 2 轉樹）。新欄位，讀檔時補上，不需要遷移。
	"talents_t2": {},
	## 天賦配置版本：存檔時的 data/talents/rules.json layouts[職業]。不符時讀檔會重置天賦、退回點數。
	"talent_layout": 0,
	## 裝備欄 → 裝備實例 ID。
	"equipped": {},
	## 已經發過初始裝備（GearLoadout.grant_starter_gear；舊角色讀進來是 false，進入時補發）。
	"starter_gear_granted": false,
	## 上次出發時選的起手技能（StartSkill；空字串 = 用職業的預設。新欄位，讀檔時補上，不需要遷移）。
	"start_skill": "",
	## 出戰的寵物 ID（PetKeeper；空字串 = 不帶。新欄位，讀檔時補上，不需要遷移）。
	"pet": "",
}

## 值一律是整數的字典欄位（JSON 讀回來的數字是浮點數，要轉回整數）。
const INT_MAP_FIELDS: PackedStringArray = [
	"privilege_levels",
	"cards",
	"ores",
	"daily_purchases",
	"achievements",
	"records",
	"attributes",
	"talents",
	"talents_t2",
	"equipped",
]


## 新帳號。settings_defaults 來自 平衡區段 save.default_settings。
static func new_account(settings_defaults: Dictionary) -> Dictionary:
	return normalize_account({VERSION_KEY: ACCOUNT_VERSION}, settings_defaults)


## 新角色。profile 可以有 name、class_id、gender、appearance、attributes、unspent_points。
static func new_character(id: String, profile: Dictionary, created_at: int) -> Dictionary:
	var data: Dictionary = profile.duplicate(true)
	data[VERSION_KEY] = CHARACTER_VERSION
	data["id"] = id
	data["created_at"] = created_at
	return normalize_character(data)


## 依欄位表整理帳號檔：補上缺的欄位、型別不對的換成預設值、數字轉回正確型別。
## 欄位表以外的鍵原樣保留（不丟資料）。
static func normalize_account(data: Dictionary, settings_defaults: Dictionary) -> Dictionary:
	var result: Dictionary = _normalize(data, ACCOUNT_FIELDS)
	result["settings"] = _conform(data.get("settings", {}), settings_defaults)
	result[VERSION_KEY] = version_of(data)
	return result


## 依欄位表整理角色檔（同 normalize_account）。
static func normalize_character(data: Dictionary) -> Dictionary:
	var result: Dictionary = _normalize(data, CHARACTER_FIELDS)
	result[VERSION_KEY] = version_of(data)
	return result


## 檔案的版本；沒有或不是數字時回傳 0。
static func version_of(data: Dictionary) -> int:
	var value: Variant = data.get(VERSION_KEY)
	if value is int or value is float:
		return int(value)
	return 0


## 讀檔時的基本檢查（決定要不要改用備份）：有版本；角色檔另外要有 ID、名稱、職業。
static func is_valid(data: Dictionary, kind: String) -> bool:
	if version_of(data) < 1:
		return false
	if kind == KIND_CHARACTER:
		for key: String in ["id", "name", "class_id"]:
			var value: Variant = data.get(key)
			if not value is String or (value as String).is_empty():
				return false
	return true


static func current_version(kind: String) -> int:
	return CHARACTER_VERSION if kind == KIND_CHARACTER else ACCOUNT_VERSION


## 隨機的 UUID（第 4 版）字串，當角色 ID 與檔名用。不是機率判定，所以不走 Rng。
static func new_uuid() -> String:
	var bytes: PackedByteArray = Crypto.new().generate_random_bytes(16)
	bytes[6] = (bytes[6] & 0x0f) | 0x40
	bytes[8] = (bytes[8] & 0x3f) | 0x80
	var hex: String = bytes.hex_encode()
	return (
		"%s-%s-%s-%s-%s"
		% [hex.substr(0, 8), hex.substr(8, 4), hex.substr(12, 4), hex.substr(16, 4), hex.substr(20)]
	)


static func _normalize(data: Dictionary, fields: Dictionary) -> Dictionary:
	var result: Dictionary = data.duplicate(true)
	for key: String in fields:
		var value: Variant = _conform(data.get(key), fields[key])
		if key in INT_MAP_FIELDS and value is Dictionary:
			value = _int_values(value)
		result[key] = value
	return result


## 依預設值的型別整理一個值：型別不合就用預設值的副本；字典依預設值的鍵逐一整理，多的鍵保留。
static func _conform(value: Variant, default: Variant) -> Variant:
	match typeof(default):
		TYPE_INT:
			return int(value) if (value is int or value is float) else default
		TYPE_FLOAT:
			return float(value) if (value is int or value is float) else default
		TYPE_BOOL:
			return value if value is bool else default
		TYPE_STRING:
			return value if value is String else default
		TYPE_ARRAY:
			return (
				(value as Array).duplicate(true)
				if value is Array
				else (default as Array).duplicate(true)
			)
		TYPE_DICTIONARY:
			var source: Dictionary = value if value is Dictionary else {}
			var result: Dictionary = source.duplicate(true)
			var defaults: Dictionary = default
			for key: Variant in defaults:
				result[key] = _conform(source.get(key), defaults[key])
			return result
	return value if value != null else default


static func _int_values(source: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for key: Variant in source:
		var value: Variant = source[key]
		if value is int or value is float:
			result[str(key)] = int(value)
	return result
