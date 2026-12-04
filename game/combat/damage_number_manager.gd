class_name DamageNumberManager
extends RefCounted
## 傷害數字的邏輯（物件池）：固定數量的格位輪流使用，滿了就覆蓋最舊的一個，不配置記憶體。
## 每個格位記住世界位置（XZ）、數值與已顯示的時間；DamageNumberView 依格位一對一顯示。
## 不依賴場景樹。

## 數字的種類：一般、爆擊（較大、較亮）、迴避（顯示 Miss）、持續傷害、玩家受傷（紅色，玩家頭上）。
const KIND_NORMAL: int = 0
const KIND_CRIT: int = 1
const KIND_MISS: int = 2
const KIND_DOT: int = 3
const KIND_PLAYER_HIT: int = 4
## 屬性相剋：打到弱點、被剋（SX-38）。
const KIND_WEAK: int = 5
const KIND_RESISTED: int = 6
## 整下被頭目的階段門檻或換階段演出擋掉（SX-40）：照樣顯示原本的數值，灰色。
const KIND_VOIDED: int = 7

var capacity: int = 0
## 每個數字顯示多久（秒）。
var lifetime: float = 0.0
## 上升速度（單位／秒）與起始高度。
var rise_speed: float = 0.0
var start_height: float = 0.0
var positions: PackedVector2Array = []
var values: PackedFloat32Array = []
var kinds: PackedByteArray = []
## 已顯示的時間（秒）；>= lifetime 表示這個格位閒置。
var ages: PackedFloat32Array = []
## 每個格位被重新使用的次數，顯示端用來判斷要不要更新文字。
var serials: PackedInt32Array = []
## 累計顯示過的數字數量。
var total_spawned: int = 0
## 玩家受傷數字的合併時間（秒）：上一個受傷數字出現後這段時間內的傷害加到同一個數字上
## （被包圍時每秒可能二十下，避免佔滿池子）。0 = 不合併。
var player_hit_merge: float = 0.0

var _cursor: int = 0
## 目前可以合併的玩家受傷數字格位（-1 = 沒有）。
var _player_hit_slot: int = -1


## config：平衡區段 的 "damage_numbers" 區段。
func _init(config: Dictionary) -> void:
	capacity = int(config.get("capacity", 0))
	lifetime = float(config.get("lifetime", 0.0))
	rise_speed = float(config.get("rise_speed", 0.0))
	start_height = float(config.get("start_height", 0.0))
	player_hit_merge = float(config.get("player_hit_merge", 0.0))
	positions.resize(capacity)
	values.resize(capacity)
	kinds.resize(capacity)
	ages.resize(capacity)
	ages.fill(lifetime)
	serials.resize(capacity)


## 在 position 顯示 value。回傳使用的格位。
func spawn(position: Vector2, value: float, kind: int = KIND_NORMAL) -> int:
	if capacity <= 0:
		return -1
	var slot: int = _cursor
	_cursor = (_cursor + 1) % capacity
	positions[slot] = position
	values[slot] = value
	kinds[slot] = kind
	ages[slot] = 0.0
	serials[slot] += 1
	total_spawned += 1
	return slot


## 玩家受到 amount 點傷害：上一個受傷數字出現不到 player_hit_merge 秒（而且格位沒有被別的數字
## 用掉）時加到它上面，否則在 position 新開一個。回傳使用的格位。
func add_player_hit(position: Vector2, amount: float) -> int:
	var slot: int = _player_hit_slot
	if (
		slot >= 0
		and kinds[slot] == KIND_PLAYER_HIT
		and ages[slot] < player_hit_merge
		and is_active(slot)
	):
		values[slot] += amount
		# 顯示端以 serials 判斷要不要更新文字。
		serials[slot] += 1
		return slot
	slot = spawn(position, amount, KIND_PLAYER_HIT)
	_player_hit_slot = slot
	return slot


func is_active(slot: int) -> bool:
	return ages[slot] < lifetime


## 目前顯示中的數量。
func active_count() -> int:
	var active: int = 0
	for slot: int in capacity:
		if ages[slot] < lifetime:
			active += 1
	return active


## 數字目前的高度。
func height_of(slot: int) -> float:
	return start_height + rise_speed * ages[slot]


func step(delta: float) -> void:
	for slot: int in capacity:
		if ages[slot] < lifetime:
			ages[slot] += delta


func clear() -> void:
	ages.fill(lifetime)
	_player_hit_slot = -1
