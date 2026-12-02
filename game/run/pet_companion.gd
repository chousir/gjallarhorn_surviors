class_name PetCompanion
extends RefCounted
## 遠征中出戰的寵物（SX-12、docs/design/09-pets.md 第 3 節）：跟在玩家身後。寵物只做輔助：
## 數值類效果（拾取範圍、最大 HP、碎銀、發現率、爆擊、VIT）在開局由 Arena 加進角色的數值
## （PetKeeper.stat_modifiers），這裡只處理跟隨與動作類的飛一圈（幼渡鴉的配件：每 interval 秒把全場的
## 魂晶吸向玩家）。寵物不造成傷害、不會受傷、不擋路、怪物不打它。不依賴場景樹。

const COLOR_SWEEP: Color = Color(0.55, 0.7, 1.0)

var id: String = ""
var evolved: bool = false
var stage: int = 0
## 位置（XZ 平面）。
var position: Vector2 = Vector2.ZERO
## 飛一圈的次數（情境、測試用）。
var sweeps: int = 0
## 這一步有沒有做動作（顯示端用）。
var step_acted: bool = false

var _follow_distance: float = 0.0
var _follow_speed: float = 0.0
var _sweep_interval: float = 0.0
var _sweep_timer: float = 0.0


## pet：帳號檔的那一筆（PetKeeper.entry）；start：玩家的位置。
func _init(keeper: PetKeeper, pet: Dictionary, start: Vector2) -> void:
	id = str(pet.get(PetKeeper.KEY_ID, ""))
	evolved = bool(pet.get(PetKeeper.KEY_EVOLVED, false))
	stage = keeper.stage_of(pet)
	_follow_distance = keeper.rule("follow_distance")
	_follow_speed = keeper.rule("follow_speed")
	position = start + Vector2(-_follow_distance, 0.0)
	if not PetKeeper.accessory_active(pet):
		return
	var data: Dictionary = keeper.definition(id)
	var accessory: Dictionary = data.get("accessory_effect", {})
	if str(accessory.get("kind", "")) == PetKeeper.EFFECT_SWEEP:
		_sweep_interval = PetKeeper.accessory_param(data, pet, "interval")
	_sweep_timer = _sweep_interval


func step(battle: Battle, delta: float) -> void:
	step_acted = false
	_follow(battle.motor.position, delta)
	if not battle.combat_enabled:
		return
	if _sweep_interval > 0.0:
		_sweep_timer -= delta
		if _sweep_timer <= 0.0:
			_sweep_timer += _sweep_interval
			battle.pickups.attract_all()
			battle.effects.add_light(battle.motor.position, COLOR_SWEEP)
			sweeps += 1
			step_acted = true


## 跟在玩家身後：離玩家超過 follow_distance 時朝玩家靠近（停在 follow_distance 的位置）。
func _follow(player: Vector2, delta: float) -> void:
	var offset: Vector2 = position - player
	var distance: float = offset.length()
	if distance <= _follow_distance:
		return
	var goal: Vector2 = player + offset / distance * _follow_distance
	position = position.move_toward(
		goal, maxf(_follow_speed * delta, (distance - _follow_distance) * 0.5)
	)
