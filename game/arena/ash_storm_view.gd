class_name AshStormView
extends Node
## 灰燼風暴的畫面：颳風暴時把霧調濃、光調暗，疊在這一局的時段天氣（RunAmbience）上；強度照
## AshStorm.intensity 漸變，結束後回到原本的天氣。上方的時段標示在風暴期間換成「灰燼風暴」。
## 數值在地圖檔 hazards.ash_storm：fog_density、fog_color（風暴最濃時的霧）、ambient_scale、
## sun_scale（環境光與太陽亮度的倍率）。只有顯示。

const KEY_FOG_DENSITY: String = "fog_density"
const KEY_FOG_COLOR: String = "fog_color"
const KEY_AMBIENT_SCALE: String = "ambient_scale"
const KEY_SUN_SCALE: String = "sun_scale"
const LABEL_KEY: String = "AMBIENCE_ASH_STORM"

var storm: AshStorm
## 目前套用的強度（測試與情境用）。
var shown_intensity: float = 0.0

var _arena: Arena
var _environment: Environment
var _sun: DirectionalLight3D
var _fog_density: float = 0.0
var _fog_color: Color = Color.GRAY
var _ambient_scale: float = 1.0
var _sun_scale: float = 1.0


func setup(
	arena: Arena,
	ash_storm: AshStorm,
	config: Dictionary,
	environment: Environment,
	sun: DirectionalLight3D
) -> void:
	_arena = arena
	_environment = environment
	_sun = sun
	storm = ash_storm
	_fog_density = maxf(0.0, float(config.get(KEY_FOG_DENSITY, 0.0)))
	_fog_color = Color(str(config.get(KEY_FOG_COLOR, "808080")))
	_ambient_scale = float(config.get(KEY_AMBIENT_SCALE, 1.0))
	_sun_scale = float(config.get(KEY_SUN_SCALE, 1.0))


## 每幀呼叫：強度變了才重新套用（先回到原本的時段天氣，再疊上風暴）。
func sync() -> void:
	var director: SpawnDirector = _arena.battle.director
	var now: float = director.elapsed if director != null else _arena.battle.run.elapsed
	var target: float = storm.intensity(now)
	if is_equal_approx(target, shown_intensity):
		return
	var was_on: bool = shown_intensity > 0.0
	shown_intensity = target
	var environment: Environment = _environment
	var sun: DirectionalLight3D = _sun
	if _arena.ambience != null:
		_arena.ambience.apply(environment, sun)
	if target > 0.0:
		var base_fog: float = environment.fog_density if environment.fog_enabled else 0.0
		environment.fog_enabled = true
		environment.fog_density = lerpf(base_fog, maxf(base_fog, _fog_density), target)
		environment.fog_light_color = environment.fog_light_color.lerp(_fog_color, target)
		environment.ambient_light_energy *= lerpf(1.0, _ambient_scale, target)
		sun.light_energy *= lerpf(1.0, _sun_scale, target)
	if target > 0.0 and not was_on:
		_arena.hud.set_ambience(tr(LABEL_KEY))
	elif target <= 0.0 and was_on and _arena.ambience != null:
		_arena.hud.set_ambience(_arena.ambience.label())
