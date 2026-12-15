class_name ArenaModels
extends Node3D
## 正式 3D 模型在遠征場景的接點（階段 7；預設全關，畫面是灰盒，戰鬥規則與數值完全不受影響）：
## 一般怪與菁英（EnemyVat，由 EnemyView 建立）、頭目與災主（BossView）、角色試作（PilotAvatar）。
##
## 命令列（放在 -- 之後）或情境在載入場景前直接寫靜態開關：
## --mob_vat[=<怪物 ID>]：一般怪、菁英與頭目都用模型；有寫 ID 時，沒有模型的一般怪借用那一隻的。
## --boss_model[=<頭目 ID>]：只開頭目與災主；有寫 ID 時，沒有模型的頭目借用那一隻的。
## --mob_shadow=csm|blob|off：怪群的陰影（EnemyVat.SHADOW_*）。
## --spawn_boss=<頭目 ID>：開場在玩家前方放一隻這張地圖的頭目。
## --pilot_model：玩家用角色試作的模型。

const MOB_ARG: String = "--mob_vat"
const BOSS_ARG: String = "--boss_model"
const SHADOW_ARG_PREFIX: String = "--mob_shadow="
const SPAWN_ARG_PREFIX: String = "--spawn_boss="
const PILOT_ARG: String = "--pilot_model"
## --spawn_boss 的頭目離玩家多遠（公尺）、離地圖邊界多遠。
const SPAWN_OFFSET: Vector2 = Vector2(0.0, -7.0)
const SPAWN_MARGIN: float = 1.5

var boss_view: BossView
## 玩家的模型；null = 灰盒膠囊。
var pilot_avatar: PilotAvatar = null

var _battle: Battle
var _player_view: Node3D
var _greybox: Array[Node3D] = []
var _seen_attacks: int = 0


## 讀命令列的開關（沒寫的照情境設定好的值）。在 EnemyView.setup 之前呼叫。
static func apply_args() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg == MOB_ARG or arg.begins_with(MOB_ARG + "="):
			EnemyVat.enabled = true
			BossView.enabled = true
			EnemyVat.fallback_id = arg.trim_prefix(MOB_ARG).trim_prefix("=")
		elif arg == BOSS_ARG or arg.begins_with(BOSS_ARG + "="):
			BossView.enabled = true
			BossView.fallback_id = arg.trim_prefix(BOSS_ARG).trim_prefix("=")
		elif arg.begins_with(SHADOW_ARG_PREFIX):
			EnemyVat.shadow_mode = arg.substr(SHADOW_ARG_PREFIX.length())


## player_greybox：玩家的膠囊與武器，換成角色模型時藏起來。
func setup(
	battle: Battle, enemy_view: EnemyView, player_view: Node3D, player_greybox: Array[Node3D]
) -> void:
	_battle = battle
	_player_view = player_view
	_greybox = player_greybox
	boss_view = BossView.new()
	boss_view.name = "Bosses"
	add_child(boss_view)
	boss_view.setup(battle, enemy_view)
	for arg: String in OS.get_cmdline_user_args():
		if arg == PILOT_ARG:
			build_pilot_avatar()
		elif arg.begins_with(SPAWN_ARG_PREFIX):
			_spawn_boss(arg.substr(SPAWN_ARG_PREFIX.length()))


## 每幀在 EnemyView.sync 之後呼叫。delta：這一幀戰鬥前進的時間（停住時 0）。
func sync(delta: float) -> void:
	boss_view.sync(delta)
	if pilot_avatar == null:
		return
	pilot_avatar.drive(_battle.motor.velocity.length(), delta)
	if _battle.attack.attack_count != _seen_attacks:
		_seen_attacks = _battle.attack.attack_count
		pilot_avatar.cast(_battle.attack.interval)


## 玩家換成角色試作的模型；模型檔不在或不完整時照舊用灰盒。
func build_pilot_avatar() -> void:
	if not PilotAvatar.available():
		push_warning("[ArenaModels] pilot model not found: %s" % PilotAvatar.MODEL_PATH)
		return
	var avatar: PilotAvatar = PilotAvatar.new()
	avatar.name = "PilotAvatar"
	_player_view.add_child(avatar)
	var missing: Array[String] = []
	if not avatar.setup(missing):
		push_warning("[ArenaModels] pilot model incomplete: %s" % ", ".join(missing))
		avatar.queue_free()
		return
	for node: Node3D in _greybox:
		node.visible = false
	avatar.start_tree()
	pilot_avatar = avatar
	_seen_attacks = _battle.attack.attack_count


func _spawn_boss(boss_id: String) -> void:
	if _battle.director == null or _battle.enemies.type_index_of(boss_id) < 0:
		push_warning("[ArenaModels] this map has no boss: %s" % boss_id)
		return
	var spot: Vector2 = _battle.map.clamp_to_bounds(
		_battle.motor.position + SPAWN_OFFSET, SPAWN_MARGIN
	)
	_battle.director.place_boss(_battle, boss_id, spot)
