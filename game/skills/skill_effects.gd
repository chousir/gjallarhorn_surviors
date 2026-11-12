class_name SkillEffects
extends RefCounted
## 技能的一次性灰盒特效（只供顯示，不影響邏輯）：光束（從 A 到 B 的一道線）與圓（範圍）。
## 每個特效顯示 lifetime 秒後消失；超過容量時覆蓋最舊的。SkillEffectView 依格位一對一顯示。
## 不依賴場景樹。

const KIND_NONE: int = 0
const KIND_LINE: int = 1
const KIND_RING: int = 2
## 施法光源（S1.2-06）：不畫網格，由 SkillView 的動態光源池顯示。
const KIND_LIGHT: int = 3
## 同時最多幾個特效、每個顯示多久（純顯示用，不是平衡數值）。
const CAPACITY: int = 48
const LIFETIME: float = 0.25
## 施法光源亮多久（比一般特效長一點，看得出照亮周圍）。
const LIGHT_LIFETIME: float = 0.4

var kinds: PackedByteArray = []
var starts: PackedVector2Array = []
## 光束的終點；圓的 (半徑, 0)。
var ends: PackedVector2Array = []
var colors: PackedColorArray = []
var ages: PackedFloat32Array = []
var serials: PackedInt32Array = []

var _cursor: int = 0


func _init() -> void:
	kinds.resize(CAPACITY)
	starts.resize(CAPACITY)
	ends.resize(CAPACITY)
	colors.resize(CAPACITY)
	ages.resize(CAPACITY)
	ages.fill(LIGHT_LIFETIME)
	serials.resize(CAPACITY)


func add_line(from: Vector2, to: Vector2, color: Color) -> void:
	_add(KIND_LINE, from, to, color)


func add_ring(center: Vector2, radius: float, color: Color) -> void:
	_add(KIND_RING, center, Vector2(radius, 0.0), color)


func add_light(at: Vector2, color: Color) -> void:
	_add(KIND_LIGHT, at, Vector2.ZERO, color)


func is_active(slot: int) -> bool:
	return ages[slot] < _lifetime_of(slot) and kinds[slot] != KIND_NONE


func _lifetime_of(slot: int) -> float:
	return LIGHT_LIFETIME if kinds[slot] == KIND_LIGHT else LIFETIME


func clear() -> void:
	ages.fill(LIGHT_LIFETIME)


func step(delta: float) -> void:
	for slot: int in CAPACITY:
		if ages[slot] < LIGHT_LIFETIME:
			ages[slot] += delta


func _add(kind: int, start: Vector2, end: Vector2, color: Color) -> void:
	var slot: int = _cursor
	_cursor = (_cursor + 1) % CAPACITY
	kinds[slot] = kind
	starts[slot] = start
	ends[slot] = end
	colors[slot] = color
	ages[slot] = 0.0
	serials[slot] += 1
