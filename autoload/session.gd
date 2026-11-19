extends Node
## Session：目前登入的角色與場景流程（標題 → 選角 → 主城 → 遠征 → 結算）。
## WP4.2：選角畫面「進入」時記下角色並直接開始遠征；主城在 WP4.3 加入後改成進主城。

## 標題、選角、創角都在主場景（FrontEnd）裡切換。
const FRONT_END_SCENE: String = "res://ui/main/main.tscn"
const ARENA_SCENE: String = "res://game/arena/arena.tscn"

## 目前的角色（角色檔的內容）；還沒選角時是空字典。
var character: Dictionary = {}


func has_character() -> bool:
	return not character.is_empty()


## 登入角色：記住它是「上次的角色」並存帳號檔。
func select_character(data: Dictionary) -> void:
	character = data
	SaveManager.account()["last_character_id"] = str(data.get("id", ""))
	SaveManager.save_account()


## 登出（回到選角畫面時）。
func clear_character() -> void:
	character = {}


## 以目前的角色出發遠征（WP4.3 之後改由主城的統領出發）。
func start_expedition() -> void:
	Arena.requested_class_id = str(character.get("class_id", ""))
	get_tree().change_scene_to_file(ARENA_SCENE)
