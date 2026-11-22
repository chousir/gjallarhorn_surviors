class_name RunAmbience
extends RefCounted
## 時段與天氣（SV-02，WP3.6）：每局隨機一個時段（清晨、正午、黃昏、夜晚）與一種天氣（晴朗、陰天、起霧），
## 只影響光照與上方的標示文字（純視覺，不影響戰鬥）。資料在 balance.json 的 ambience：
## - 時段：太陽的顏色、強度、俯角（度），環境光的顏色與強度，背景色。
## - 天氣：太陽強度與環境光強度的倍率、霧的濃度（0 = 沒有霧）與顏色。
## 亂數由 Arena 另外建立（世界種子 + 偏移），不消耗戰鬥的任何亂數序列。
## 室內地圖（WP6.3）：地圖檔有 lighting 時不抽時段與天氣，改用 lighting 的固定光照（見 from_lighting），
## 上方標示的文字是 lighting.label 的翻譯（例如「地底」）。

var time_id: String = ""
var weather_id: String = ""
var time_data: Dictionary = {}
var weather_data: Dictionary = {}
## 固定光照的標示文字 ID（室內地圖；空字串 = 用時段・天氣）。
var label_key: String = ""


## 依 rng 均勻抽一個時段與一種天氣。資料是空的時候回傳兩個欄位都空的物件。
static func pick(config: Dictionary, rng: Rng) -> RunAmbience:
	var times: Array[Dictionary] = _entries(config, "times")
	var weathers: Array[Dictionary] = _entries(config, "weathers")
	var ambience: RunAmbience = RunAmbience.new()
	if not times.is_empty():
		ambience.time_data = times[rng.randi_range(0, times.size() - 1)]
	if not weathers.is_empty():
		ambience.weather_data = weathers[rng.randi_range(0, weathers.size() - 1)]
	ambience.time_id = str(ambience.time_data.get("id", ""))
	ambience.weather_id = str(ambience.weather_data.get("id", ""))
	return ambience


## 指定時段與天氣（情境截圖用）。找不到的 ID 留空。
static func make(config: Dictionary, time: String, weather: String) -> RunAmbience:
	var ambience: RunAmbience = RunAmbience.new()
	for entry: Dictionary in _entries(config, "times"):
		if str(entry.get("id", "")) == time:
			ambience.time_data = entry
			ambience.time_id = time
	for entry: Dictionary in _entries(config, "weathers"):
		if str(entry.get("id", "")) == weather:
			ambience.weather_data = entry
			ambience.weather_id = weather
	return ambience


## 室內地圖的固定光照：lighting 的太陽、環境光、背景、霧，欄位與 balance.json 的時段、天氣相同
## （太陽與環境光不再乘天氣倍率）。
static func from_lighting(lighting: Dictionary) -> RunAmbience:
	var ambience: RunAmbience = RunAmbience.new()
	ambience.time_data = lighting.duplicate()
	ambience.weather_data = {
		"sun_scale": 1.0,
		"ambient_scale": 1.0,
		"fog_density": float(lighting.get("fog_density", 0.0)),
		"fog_color": str(lighting.get("fog_color", "808080")),
	}
	ambience.label_key = str(lighting.get("label", ""))
	return ambience


## 上方的標示文字：「黃昏・起霧」；室內地圖是 lighting.label（「地底」）。
func label() -> String:
	if not label_key.is_empty():
		return TranslationServer.translate(label_key)
	if time_id.is_empty() or weather_id.is_empty():
		return ""
	return (
		TranslationServer.translate("UI_HUD_AMBIENCE")
		% [
			TranslationServer.translate("AMBIENCE_TIME_%s" % time_id.to_upper()),
			TranslationServer.translate("AMBIENCE_WEATHER_%s" % weather_id.to_upper()),
		]
	)


## 套用到場景的環境與太陽。
func apply(environment: Environment, sun: DirectionalLight3D) -> void:
	if time_data.is_empty() or weather_data.is_empty():
		return
	var sun_scale: float = float(weather_data.get("sun_scale", 1.0))
	var ambient_scale: float = float(weather_data.get("ambient_scale", 1.0))
	sun.light_color = Color(str(time_data.get("sun_color", "ffffff")))
	sun.light_energy = float(time_data.get("sun_energy", 1.0)) * sun_scale
	sun.rotation.x = deg_to_rad(float(time_data.get("sun_pitch_deg", -50.0)))
	environment.ambient_light_color = Color(str(time_data.get("ambient_color", "ffffff")))
	environment.ambient_light_energy = float(time_data.get("ambient_energy", 0.5)) * ambient_scale
	environment.background_color = Color(str(time_data.get("background", "202020")))
	var fog: float = float(weather_data.get("fog_density", 0.0))
	environment.fog_enabled = fog > 0.0
	environment.fog_density = fog
	environment.fog_light_color = Color(str(weather_data.get("fog_color", "808080")))


static func _entries(config: Dictionary, key: String) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	var raw: Variant = config.get(key, [])
	if raw is Array:
		for entry: Variant in raw as Array:
			if entry is Dictionary:
				list.append(entry)
	return list
