extends Node
## Session：目前登入的角色與場景流程（標題 → 選角 → 主城 → 遠征 → 結算）。
## WP4.2：選角畫面「進入」時記下角色。WP4.3：進入後到主城；主城的統領出發遠征、`X` 回到選角畫面。

## 回到主場景時要顯示哪個畫面（FrontEnd 讀一次後清掉）。
enum FrontStart { TITLE, SELECT }

## 標題、選角、創角都在主場景（FrontEnd）裡切換。
const FRONT_END_SCENE: String = "res://ui/main/main.tscn"
const HUB_SCENE: String = "res://game/hub/hub.tscn"
const ARENA_SCENE: String = "res://game/arena/arena.tscn"

## 目前的角色（角色檔的內容）；還沒選角時是空字典。
var character: Dictionary = {}
## 下一次開啟主場景時的第一個畫面。
var front_start: FrontStart = FrontStart.TITLE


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


## 進入主城（號角堡・盟誓廣場）。
func enter_hub() -> void:
	get_tree().change_scene_to_file(HUB_SCENE)


## 切換角色（主城的 X）：登出並回到選角畫面（預設選中剛才的角色）。
func return_to_select() -> void:
	clear_character()
	front_start = FrontStart.SELECT
	get_tree().change_scene_to_file(FRONT_END_SCENE)


## 回到標題畫面（主城的選項選單）。
func return_to_title() -> void:
	clear_character()
	front_start = FrontStart.TITLE
	get_tree().change_scene_to_file(FRONT_END_SCENE)


## 讀取並清掉「回到主場景時的第一個畫面」。
func consume_front_start() -> FrontStart:
	var result: FrontStart = front_start
	front_start = FrontStart.TITLE
	return result


## 以目前的角色出發遠征（WP4.3：主城的統領；WP4.4 換成選圖後出發）。map_id 空字串 = 遠征場景的預設地圖。
func start_expedition(map_id: String = "") -> void:
	Arena.requested_class_id = str(character.get("class_id", ""))
	Arena.requested_map_id = map_id
	get_tree().change_scene_to_file(ARENA_SCENE)
