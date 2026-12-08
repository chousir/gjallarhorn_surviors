class_name PetText
extends RefCounted
## 寵物的顯示文字：效果說明、配件說明、蛋的來源、階段名稱。馴獸師與角色面板的寵物頁共用。
## 說明的翻譯用 {名稱} 佔位（String.format），數值從 pets.json 帶入：
## {value} 效果值（%）；配件另有 {points} 素質點數、{interval} 秒。


## 整數就不帶小數，否則一位小數。
static func num(value: float) -> String:
	if is_equal_approx(value, roundf(value)):
		return str(roundi(value))
	return "%.1f" % value


static func stage_name(stage: int) -> String:
	return TranslationServer.translate("UI_PET_STAGE_%d" % stage)


## 翻譯 ID 的前綴：PET_<去掉 pet_ 的大寫>。
static func prefix(pet_id: String) -> String:
	return "PET_%s" % pet_id.trim_prefix("pet_").to_upper()


## 基本效果（目前的階段、進化）。
static func effect_text(keeper: PetKeeper, pet: Dictionary) -> String:
	var id: String = str(pet.get(PetKeeper.KEY_ID, ""))
	return TranslationServer.translate(prefix(id) + "_EFFECT").format(
		{"value": num(keeper.effect_value(pet) * 100.0)}
	)


## 配件效果（進化後用進化的參數）。
static func accessory_text(keeper: PetKeeper, pet: Dictionary) -> String:
	var id: String = str(pet.get(PetKeeper.KEY_ID, ""))
	var data: Dictionary = keeper.definition(id)
	var value: float = PetKeeper.accessory_param(data, pet, "value")
	return (
		TranslationServer
		. translate(prefix(id) + "_ACCESSORY")
		. format(
			{
				"value": num(value * 100.0),
				"points": num(value),
				"interval": num(PetKeeper.accessory_param(data, pet, "interval")),
			}
		)
	)


## 蛋的來源，依地圖分組（遠征清單的順序）：「擊敗 餘燼縱火祭司（灰燼原野） 有機率掉蛋」。帳號還沒打倒過的
## 來源（PetKeeper.source_known）寫「？？？」、不寫地圖，並加一行說明何時顯示。不在任何一張地圖的
## 來源放在最後、不寫地圖名稱。map_ids 給空陣列時用 data/world/expeditions.json 的地圖清單。
static func source_text(
	keeper: PetKeeper,
	pet_id: String,
	account: Dictionary,
	map_ids: PackedStringArray = PackedStringArray()
) -> String:
	var maps: PackedStringArray = map_ids if not map_ids.is_empty() else expedition_maps()
	var remaining: PackedStringArray = []
	var hidden: int = 0
	for monster_id: Variant in keeper.egg_sources(pet_id):
		if PetKeeper.source_known(account, str(monster_id)):
			remaining.append(str(monster_id))
		else:
			hidden += 1
	var groups: PackedStringArray = []
	for map_id: String in maps:
		var names: PackedStringArray = []
		for monster: Dictionary in GameData.map_monsters(map_id):
			var monster_id: String = str(monster.get("id", ""))
			if remaining.has(monster_id):
				names.append(_monster_name(monster_id))
				remaining.remove_at(remaining.find(monster_id))
		if not names.is_empty():
			(
				groups
				. append(
					(
						TranslationServer.translate("UI_PET_EGG_SOURCE_MAP")
						% [
							"、".join(names),
							TranslationServer.translate(ExpeditionPanel.map_name_key(map_id)),
						]
					)
				)
			)
	var rest: PackedStringArray = []
	for monster_id: String in remaining:
		rest.append(_monster_name(monster_id))
	if not rest.is_empty():
		groups.append("、".join(rest))
	if hidden > 0:
		groups.append(TranslationServer.translate("UI_PET_EGG_SOURCE_UNKNOWN"))
	var text: String = TranslationServer.translate("UI_PET_EGG_SOURCE") % "；".join(groups)
	if hidden > 0:
		text += "\n" + TranslationServer.translate("UI_PET_EGG_SOURCE_HINT")
	return text


## 遠征清單上的地圖（不含試煉場），依清單順序。
static func expedition_maps() -> PackedStringArray:
	var catalog: MapCatalog = MapCatalog.from_data(GameData.expeditions)
	var result: PackedStringArray = []
	for index: int in catalog.count():
		var map_id: String = catalog.map_id(index)
		if map_id != catalog.proving_id and GameData.maps.has(map_id):
			result.append(map_id)
	return result


static func _monster_name(monster_id: String) -> String:
	return TranslationServer.translate(EventHud.monster_name_key(monster_id))
