class_name BossTellView
extends Node3D
## 頭目連續技的起手預告（SX-20 預讀）：頭目在 BossController.STATE_TELL 時，頭頂上方一片面向鏡頭的
## 方形（灰盒的符文）閃 flashes 下（亮度 |sin(π × flashes × 進度)|）。顏色、大小、高度在
## data/engine/appearance.json 的 boss_tell。頭目很少同時兩隻以上，節點放在小物件池裡重複使用。

const CONFIG_KEY: String = "boss_tell"

var _battle: Battle
var _color: Color = Color.WHITE
var _size: float = 1.0
var _height: float = 0.0
var _flashes: int = 1
var _marks: Array[MeshInstance3D] = []
var _materials: Array[StandardMaterial3D] = []


func setup(battle: Battle, config: Dictionary = GameData.appearance.get(CONFIG_KEY, {})) -> void:
	_battle = battle
	_color = Color(str(config.get("color", "ffffff")))
	_size = float(config.get("size", 1.0))
	_height = float(config.get("height", 0.0))
	_flashes = maxi(1, int(config.get("flashes", 1)))


## 每幀呼叫：起手預告中的頭目頭上顯示符文，其他的藏起來。
func sync() -> void:
	var used: int = 0
	if _battle != null and _battle.director != null:
		var enemies: EnemyManager = _battle.enemies
		for boss: BossController in _battle.director.bosses:
			if boss.state != BossController.STATE_TELL:
				continue
			var index: int = boss.index_in(enemies)
			if index == EnemyManager.NONE:
				continue
			var top: float = float(_battle.roster[enemies.types[index]].get("height", 0.0))
			var position: Vector2 = enemies.positions[index]
			var mark: MeshInstance3D = _mark(used)
			mark.position = Vector3(position.x, top + _height + _size * 0.5, position.y)
			_materials[used].albedo_color = Color(_color, brightness(boss.state_progress()))
			mark.visible = true
			used += 1
	for k: int in range(used, _marks.size()):
		_marks[k].visible = false


## 起手預告進度 progress（0～1）時的亮度。
func brightness(progress: float) -> float:
	return absf(sin(PI * _flashes * clampf(progress, 0.0, 1.0)))


## 目前顯示中的符文數（測試與情境用）。
func visible_count() -> int:
	var count: int = 0
	for mark: MeshInstance3D in _marks:
		if mark.visible:
			count += 1
	return count


func _mark(slot: int) -> MeshInstance3D:
	while _marks.size() <= slot:
		var material: StandardMaterial3D = StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		var mesh: QuadMesh = QuadMesh.new()
		mesh.size = Vector2(_size, _size)
		mesh.material = material
		var mark: MeshInstance3D = MeshInstance3D.new()
		mark.name = "Tell%d" % _marks.size()
		mark.mesh = mesh
		mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mark.visible = false
		add_child(mark)
		_marks.append(mark)
		_materials.append(material)
	return _marks[slot]
