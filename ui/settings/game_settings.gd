class_name GameSettings
extends RefCounted
## 套用設定（SX-13 基本版）：音量與視窗模式、解析度。設定值存在帳號檔的 settings
## （預設值見 balance.json 的 save.default_settings，可選的值見 balance.json 的 settings）。
## 情境執行中與 headless 時不改視窗（AutoTest 自己把視窗設成固定的基準解析度）。

const KEY_MASTER_VOLUME: String = "master_volume"
const KEY_MUSIC_VOLUME: String = "music_volume"
const KEY_SFX_VOLUME: String = "sfx_volume"
const KEY_WINDOW_MODE: String = "window_mode"
const KEY_RESOLUTION: String = "resolution"
const WINDOW_MODE_WINDOWED: String = "windowed"
const WINDOW_MODE_FULLSCREEN: String = "fullscreen"
## 音量設定 → 音訊匯流排（default_bus_layout.tres）。
const VOLUME_BUSES: Dictionary[String, StringName] = {
	KEY_MASTER_VOLUME: &"Master",
	KEY_MUSIC_VOLUME: &"Music",
	KEY_SFX_VOLUME: &"SFX",
}
## 音量 0 時直接靜音（linear_to_db(0) 是負無限大）。
const MUTE_THRESHOLD: float = 0.001


## 「寬x高」→ Vector2i；格式不對時回傳 Vector2i.ZERO。
static func parse_resolution(text: String) -> Vector2i:
	var parts: PackedStringArray = text.split("x")
	if parts.size() != 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int():
		return Vector2i.ZERO
	var size: Vector2i = Vector2i(parts[0].to_int(), parts[1].to_int())
	return size if size.x > 0 and size.y > 0 else Vector2i.ZERO


## 音量（0～1）→ 匯流排的分貝（0 另外以靜音處理，見 apply_audio）。
static func volume_db(volume: float) -> float:
	return linear_to_db(clampf(volume, MUTE_THRESHOLD, 1.0))


## 套用全部設定。window 是要調整的視窗（通常是 get_window()）；can_change_window 為 false 時只套用音量。
static func apply(settings: Dictionary, window: Window, can_change_window: bool) -> void:
	apply_audio(settings)
	if can_change_window:
		apply_display(settings, window)


static func apply_audio(settings: Dictionary) -> void:
	for key: String in VOLUME_BUSES:
		var bus: int = AudioServer.get_bus_index(VOLUME_BUSES[key])
		if bus < 0:
			continue
		var volume: float = float(settings.get(key, 1.0))
		AudioServer.set_bus_mute(bus, volume < MUTE_THRESHOLD)
		AudioServer.set_bus_volume_db(bus, volume_db(volume))


## 視窗模式與解析度。視窗模式的解析度不超過螢幕的可用範圍，並置中。
static func apply_display(settings: Dictionary, window: Window) -> void:
	if str(settings.get(KEY_WINDOW_MODE, WINDOW_MODE_WINDOWED)) == WINDOW_MODE_FULLSCREEN:
		window.mode = Window.MODE_FULLSCREEN
		return
	window.mode = Window.MODE_WINDOWED
	var size: Vector2i = parse_resolution(str(settings.get(KEY_RESOLUTION, "")))
	if size == Vector2i.ZERO:
		return
	var usable: Rect2i = DisplayServer.screen_get_usable_rect(window.current_screen)
	size = Vector2i(mini(size.x, usable.size.x), mini(size.y, usable.size.y))
	window.size = size
	window.position = usable.position + (usable.size - size) / 2
