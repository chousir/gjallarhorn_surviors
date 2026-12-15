class_name VatCorpses
extends RefCounted
## 被擊殺的怪的屍體（EnemyVat）：每種模型一個 MultiMesh，播一次死亡片段、停一下、沉到地下後消失。
## 容量固定（VatAsset.corpse_capacity），滿了換掉最舊的。資料來自 EnemyManager.step_deaths_*（回收、清場的不算）。

const STRIDE: int = EnemyView.STRIDE
## 沉到地下的深度（公尺，模型放大時跟著放大）。
const SINK_DEPTH: float = 0.75

var _parent: Node3D
var _bounds: AABB
var _pools: Dictionary[String, Pool] = {}


func _init(parent: Node3D, bounds: AABB) -> void:
	_parent = parent
	_bounds = bounds


func add_asset(asset: VatAsset) -> void:
	if _pools.has(asset.id):
		return
	var pool: Pool = Pool.new()
	pool.asset = asset
	pool.buffer.resize(asset.corpse_capacity * STRIDE)
	pool.multimesh = MultiMesh.new()
	pool.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	pool.multimesh.use_custom_data = true
	pool.multimesh.mesh = asset.horde_mesh
	pool.multimesh.instance_count = asset.corpse_capacity
	pool.multimesh.visible_instance_count = 0
	pool.multimesh.custom_aabb = _bounds
	var instance: MultiMeshInstance3D = MultiMeshInstance3D.new()
	instance.name = "%s_corpses" % asset.id
	instance.multimesh = pool.multimesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_parent.add_child(instance)
	_pools[asset.id] = pool


## 把上一步被擊殺的怪放進來。scales、assets：每種怪的縮放與模型；藏在霧裡死的（hiding）不放。
func add_deaths(
	manager: EnemyManager, scales: PackedFloat32Array, assets: Array[VatAsset], hiding: FogPatches
) -> void:
	for k: int in manager.step_deaths.size():
		var asset: VatAsset = assets[manager.step_death_types[k]]
		var position: Vector2 = manager.step_deaths[k]
		if asset == null or (hiding != null and hiding.conceals(position)):
			continue
		var corpse: Corpse = Corpse.new()
		corpse.position = position
		corpse.scale = scales[manager.step_death_types[k]]
		var velocity: Vector2 = manager.step_death_velocities[k]
		if velocity.length_squared() > 0.001:
			corpse.facing = velocity.normalized()
		var pool: Pool = _pools[asset.id]
		if pool.corpses.size() >= asset.corpse_capacity:
			pool.corpses.pop_front()
		pool.corpses.append(corpse)


## delta：這一幀戰鬥前進的時間（停住時 0）。
func sync(delta: float) -> void:
	for pool: Pool in _pools.values():
		pool.sync(delta)


func active_count() -> int:
	var total: int = 0
	for pool: Pool in _pools.values():
		total += pool.corpses.size()
	return total


class Corpse:
	extends RefCounted
	var position: Vector2 = Vector2.ZERO
	var facing: Vector2 = Vector2.DOWN
	var scale: float = 1.0
	var age: float = 0.0


class Pool:
	extends RefCounted
	var asset: VatAsset
	var multimesh: MultiMesh
	var buffer: PackedFloat32Array = []
	## 先死的在前面；所有屍體停留一樣久，所以到期的一定在最前面。
	var corpses: Array[Corpse] = []

	func sync(delta: float) -> void:
		var sink_at: float = asset.death_dur + asset.corpse_fade_delay
		for corpse: Corpse in corpses:
			corpse.age += delta
		while not corpses.is_empty() and corpses[0].age >= sink_at + asset.corpse_fade_dur:
			corpses.pop_front()
		for slot: int in corpses.size():
			var corpse: Corpse = corpses[slot]
			var base: int = slot * STRIDE
			var sink: float = clampf(
				(corpse.age - sink_at) / maxf(asset.corpse_fade_dur, 0.01), 0.0, 1.0
			)
			var played: float = corpse.age / maxf(asset.death_dur, 0.01)
			buffer[base] = corpse.facing.y * corpse.scale
			buffer[base + 2] = corpse.facing.x * corpse.scale
			buffer[base + EnemyView.OFFSET_X] = corpse.position.x
			buffer[base + 5] = corpse.scale
			buffer[base + EnemyView.OFFSET_Y] = -sink * SINK_DEPTH * maxf(1.0, corpse.scale)
			buffer[base + 8] = -corpse.facing.x * corpse.scale
			buffer[base + 10] = corpse.facing.y * corpse.scale
			buffer[base + EnemyView.OFFSET_Z] = corpse.position.y
			buffer[base + EnemyVat.OFFSET_CLIP] = (
				EnemyVat.CLIP_DEATH + minf(played, EnemyVat.PHASE_MAX)
			)
		if not corpses.is_empty():
			multimesh.buffer = buffer
		multimesh.visible_instance_count = corpses.size()
