class_name TraderSelection
extends RefCounted
## 行商販賣頁的標記（WP5.5；S1.10-03）。只記「標記了什麼」，能不能賣、值多少由 Trader 判斷。
##
## - 裝備：點一下標記、再點一下取消。
## - 卡片：每多點一下多標記一張；已經標記到收藏的張數時，再點一下歸零（取消）。
##   另外可以一次減一張（介面的右鍵）【提案：規格只寫了累加，取消的方法是我補的】。

## 標記的裝備 uid（鍵）。
var gear: Dictionary = {}
## 標記的卡片：卡片 ID → 張數（0 張的不留）。
var cards: Dictionary = {}


func is_gear_marked(uid: int) -> bool:
	return gear.has(uid)


func set_gear(uid: int, marked: bool) -> void:
	if marked:
		gear[uid] = true
	else:
		gear.erase(uid)


## 點一下裝備：切換標記。回傳切換後是否標記中。
func toggle_gear(uid: int) -> bool:
	set_gear(uid, not is_gear_marked(uid))
	return is_gear_marked(uid)


func gear_uids() -> Array[int]:
	var result: Array[int] = []
	for uid: Variant in gear:
		result.append(int(uid))
	result.sort()
	return result


func card_count(card_id: String) -> int:
	return int(cards.get(card_id, 0))


## 點一下卡片：多標記一張；超過 available（收藏中的張數）時歸零。回傳點完的張數。
func click_card(card_id: String, available: int) -> int:
	var next: int = card_count(card_id) + 1
	return set_card(card_id, next if next <= available else 0)


## 少標記一張（不低於 0）。回傳點完的張數。
func unclick_card(card_id: String) -> int:
	return set_card(card_id, card_count(card_id) - 1)


func set_card(card_id: String, count: int) -> int:
	if count > 0:
		cards[card_id] = count
	else:
		cards.erase(card_id)
	return maxi(0, count)


func is_empty() -> bool:
	return gear.is_empty() and cards.is_empty()


func clear() -> void:
	gear.clear()
	cards.clear()
