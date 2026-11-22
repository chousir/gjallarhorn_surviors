class_name PetText
extends RefCounted
## 寵物的顯示文字（WP6.2）：效果說明、配件說明、蛋的來源、階段名稱。馴獸師與角色面板的寵物頁共用。
## 說明的翻譯用 {名稱} 佔位（String.format），數值從 pets.json 帶入：
## {value} 效果值（%）、{interval} 秒、{range}／{radius} 公尺、{ratio} 倍率（%）、{slow} 緩速（%）、
## {duration} 秒、{chance} 機率（%）、{freeze} 凍結秒數。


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
	var effect: Dictionary = keeper.definition(id).get("effect", {})
	return (
		TranslationServer
		. translate(prefix(id) + "_EFFECT")
		. format(
			{
				"value": num(keeper.effect_value(pet) * 100.0),
				"interval": num(float(effect.get("interval", 0.0))),
				"range": num(float(effect.get("range", 0.0))),
			}
		)
	)


## 配件效果（進化後用進化的參數；幼狼進化後是另一句）。
static func accessory_text(keeper: PetKeeper, pet: Dictionary) -> String:
	var id: String = str(pet.get(PetKeeper.KEY_ID, ""))
	var data: Dictionary = keeper.definition(id)
	var key: String = prefix(id) + "_ACCESSORY"
	if bool(pet.get(PetKeeper.KEY_EVOLVED, false)):
		var evolved_key: String = key + "_EVOLVED"
		if TranslationServer.translate(evolved_key) != evolved_key:
			key = evolved_key
	var param: Callable = func(name: String) -> float:
		return PetKeeper.accessory_param(data, pet, name)
	return (
		TranslationServer
		. translate(key)
		. format(
			{
				"value": num(param.call("value") * 100.0),
				"interval": num(param.call("interval")),
				"radius": num(param.call("radius")),
				"ratio": num(param.call("ratio") * 100.0),
				"slow": num((1.0 - param.call("slow_factor")) * 100.0),
				"duration": num(param.call("slow_duration")),
				"chance": num(param.call("freeze_chance") * 100.0),
				"freeze": num(param.call("freeze_duration")),
			}
		)
	)


## 蛋的來源：「擊敗 渡鴉女巫、食腐渡鴉 有機率掉蛋」。
static func source_text(keeper: PetKeeper, pet_id: String) -> String:
	var names: PackedStringArray = []
	for monster_id: Variant in keeper.egg_sources(pet_id):
		names.append(TranslationServer.translate(EventHud.monster_name_key(str(monster_id))))
	return TranslationServer.translate("UI_PET_EGG_SOURCE") % "、".join(names)
