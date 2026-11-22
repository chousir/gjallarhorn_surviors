class_name PetCompanion
extends RefCounted
## 遠征中出戰的寵物（WP6.2；SX-12、docs/design/09-pets.md 第 3 節）：跟在玩家身後，定時做動作。
## 數值類效果（拾取範圍、最大 HP、碎銀、發現率）在開局由 Arena 加進角色的數值（PetKeeper.stat_modifiers），
## 這裡只處理動作類：
## - 撲咬（幼狼）：每 interval 秒咬 range 公尺內最近的一隻，傷害 = 攻擊力 × 比例（ATK、MATK 取高的；會爆擊）。
##   配件：附帶緩速；進化後改成機率凍結。
## - 雷擊（小山羊的配件）：每 interval 秒對身邊 radius 公尺的敵人造成 MATK × 比例。
## - 飛一圈（幼渡鴉的配件）：每 interval 秒把全場的魂晶吸向玩家。
## 傷害經過 Battle.hits（來源 = 寵物 ID），擊殺、掉落、傷害排行照常；不觸發技能與神祇的命中效果。
## 寵物不會受傷、不擋路、怪物不打它。不依賴場景樹。

const COLOR_BITE: Color = Color(0.9, 0.9, 0.95)
const COLOR_THUNDER: Color = Color(1.0, 0.9, 0.35)
const COLOR_SWEEP: Color = Color(0.55, 0.7, 1.0)

var id: String = ""
var evolved: bool = false
var stage: int = 0
## 位置（XZ 平面）。
var position: Vector2 = Vector2.ZERO
## 各動作的次數（情境、測試用）。
var bites: int = 0
var thunders: int = 0
var sweeps: int = 0
## 這一步有沒有做動作（顯示端用）。
var step_acted: bool = false

var _follow_distance: float = 0.0
var _follow_speed: float = 0.0
var _bite_interval: float = 0.0
var _bite_range: float = 0.0
var _bite_ratio: float = 0.0
var _slow_factor: float = 1.0
var _slow_duration: float = 0.0
var _freeze_chance: float = 0.0
var _freeze_duration: float = 0.0
var _thunder_interval: float = 0.0
var _thunder_radius: float = 0.0
var _thunder_ratio: float = 0.0
var _sweep_interval: float = 0.0
var _bite_timer: float = 0.0
var _thunder_timer: float = 0.0
var _sweep_timer: float = 0.0


## pet：帳號檔的那一筆（PetKeeper.entry）；start：玩家的位置。
func _init(keeper: PetKeeper, pet: Dictionary, start: Vector2) -> void:
	id = str(pet.get(PetKeeper.KEY_ID, ""))
	evolved = bool(pet.get(PetKeeper.KEY_EVOLVED, false))
	stage = keeper.stage_of(pet)
	_follow_distance = keeper.rule("follow_distance")
	_follow_speed = keeper.rule("follow_speed")
	position = start + Vector2(-_follow_distance, 0.0)
	var data: Dictionary = keeper.definition(id)
	var effect: Dictionary = data.get("effect", {})
	if str(effect.get("kind", "")) == PetKeeper.EFFECT_BITE:
		_bite_interval = float(effect.get("interval", 0.0))
		_bite_range = float(effect.get("range", 0.0))
		_bite_ratio = keeper.effect_value(pet)
	if not PetKeeper.accessory_active(pet):
		return
	var accessory: Dictionary = data.get("accessory_effect", {})
	match str(accessory.get("kind", "")):
		PetKeeper.EFFECT_BITE_STATUS:
			if evolved:
				_freeze_chance = PetKeeper.accessory_param(data, pet, "freeze_chance")
				_freeze_duration = PetKeeper.accessory_param(data, pet, "freeze_duration")
			else:
				_slow_factor = PetKeeper.accessory_param(data, pet, "slow_factor")
				_slow_duration = PetKeeper.accessory_param(data, pet, "slow_duration")
		PetKeeper.EFFECT_THUNDER:
			_thunder_interval = PetKeeper.accessory_param(data, pet, "interval")
			_thunder_radius = PetKeeper.accessory_param(data, pet, "radius")
			_thunder_ratio = PetKeeper.accessory_param(data, pet, "ratio")
		PetKeeper.EFFECT_SWEEP:
			_sweep_interval = PetKeeper.accessory_param(data, pet, "interval")
	_thunder_timer = _thunder_interval
	_sweep_timer = _sweep_interval


func step(battle: Battle, delta: float) -> void:
	step_acted = false
	_follow(battle.motor.position, delta)
	if not battle.combat_enabled:
		return
	if _bite_interval > 0.0:
		_bite_timer -= delta
		if _bite_timer <= 0.0:
			_bite_timer = _bite_interval if _bite(battle) else 0.0
	if _thunder_interval > 0.0:
		_thunder_timer -= delta
		if _thunder_timer <= 0.0:
			_thunder_timer += _thunder_interval
			_thunder(battle)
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


## 撲咬最近的一隻；身邊沒有敵人時回傳 false（下一步再找）。
func _bite(battle: Battle) -> bool:
	var candidates: PackedInt32Array = battle.enemies.query_circle(position, _bite_range)
	var picked: PackedInt32Array = TalentRuntime.nearest(
		battle.enemies, position, candidates, -1, 1
	)
	if picked.is_empty():
		return false
	var target: int = picked[0]
	var stats: CharacterStats = battle.stats
	var scaling: String = (
		CharacterStats.SCALING_ATK
		if (
			stats.base_power(CharacterStats.SCALING_ATK)
			>= stats.base_power(CharacterStats.SCALING_MATK)
		)
		else CharacterStats.SCALING_MATK
	)
	var amount: float = battle.calculator.roll(scaling, _bite_ratio)
	var at: Vector2 = battle.enemies.positions[target]
	var type_index: int = battle.enemies.types[target]
	if battle.hits.strike(
		battle.enemies, target, amount, id, battle.calculator.last_crit, battle.calculator.last_type
	):
		if battle.enemies.is_alive(target):
			if _freeze_chance > 0.0 and battle.combat_rng.chance(_freeze_chance):
				battle.enemies.statuses.apply_freeze(target, type_index, _freeze_duration)
			elif _slow_duration > 0.0:
				battle.enemies.statuses.apply_slow(target, type_index, _slow_factor, _slow_duration)
	battle.effects.add_line(position, at, COLOR_BITE)
	position = position.lerp(at, 0.5)
	bites += 1
	step_acted = true
	return true


func _thunder(battle: Battle) -> void:
	for target: int in battle.enemies.query_circle(position, _thunder_radius):
		var amount: float = battle.calculator.roll(CharacterStats.SCALING_MATK, _thunder_ratio)
		battle.hits.strike(
			battle.enemies,
			target,
			amount,
			id,
			battle.calculator.last_crit,
			battle.calculator.last_type
		)
	battle.effects.add_light(position, COLOR_THUNDER)
	thunders += 1
	step_acted = true
