class_name PetEggs
extends RefCounted
## 遠征中的寵物蛋掉落（WP6.2，docs/design/09-pets.md 第 2.1 節）：擊殺來源怪時依機率掉蛋。
## 帳號已經有的寵物不掉；同一局同一種最多掉一顆。用自己的亂數（Battle.PET_SEED_OFFSET），
## 不改變裝備、卡片、碎銀的掉落序列。只在有登入角色的遠征建立（Arena）；Battle.pet_eggs 是 null 時不掉。

## 這一局已經掉過的寵物。
var dropped: PackedStringArray = []
## 擲蛋與落點偏移用的亂數。
var rng: Rng
## 怪物 ID → [[寵物 ID, 機率], …]。
var _sources: Dictionary[String, Array] = {}


## owned：帳號已經有的寵物（不掉）。
func _init(keeper: PetKeeper, owned: PackedStringArray, egg_rng: Rng) -> void:
	rng = egg_rng
	for pet_id: String in keeper.ids():
		if owned.has(pet_id):
			continue
		var sources: Dictionary = keeper.egg_sources(pet_id)
		for monster_id: Variant in sources:
			var key: String = str(monster_id)
			if not _sources.has(key):
				_sources[key] = []
			_sources[key].append([pet_id, float(sources[monster_id])])


## 還有可以掉的寵物蛋（全部都有了時 false）。
func has_sources() -> bool:
	return not _sources.is_empty()


## 擊殺 monster_id（菁英用原本的一般怪）時擲蛋：掉了回傳寵物 ID，否則空字串。
func roll(monster_id: String) -> String:
	if not _sources.has(monster_id):
		return ""
	for pair: Array in _sources[monster_id]:
		var pet_id: String = str(pair[0])
		if dropped.has(pet_id):
			continue
		if rng.chance(float(pair[1])):
			dropped.append(pet_id)
			return pet_id
	return ""


## 掉落物字典（GearDropField 用）。
static func drop_data(pet_id: String) -> Dictionary:
	return {GearDrops.KEY_KIND: PetKeeper.KIND_EGG, PetKeeper.KEY_PET: pet_id}
