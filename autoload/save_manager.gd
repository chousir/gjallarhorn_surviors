extends Node
## SaveManager：讀寫帳號與角色存檔、遷移、備份（04-architecture.md 第 10 節）。
## 實際的邏輯在 core/save/ 的 SaveRepository；這裡只決定存檔位置、把提示轉成訊號。
## 啟動時不碰磁碟：第一次用到（repository()）或呼叫 open() 時才讀帳號檔，
## 所以 headless 測試與既有情境不會產生存檔。情境要用存檔時以 open() 指定獨立的目錄。

## 有新的提示（從備份還原、讀不到、版本太新、寫檔失敗）。notice = {"kind", "file"}。
signal notice_added(notice: Dictionary)

## 正式的存檔位置。
const DEFAULT_ROOT: String = "user://save"

var _repository: SaveRepository = null


## 開啟一個存檔目錄並讀帳號檔（沒有就建立）。root 省略時用正式位置。
func open(root: String = DEFAULT_ROOT) -> SaveRepository:
	_repository = SaveRepository.new(root, GameData.get_balance_section("save"))
	_repository.load_account()
	flush_notices()
	return _repository


## 目前的存檔；還沒開啟時開啟正式位置。
func repository() -> SaveRepository:
	if _repository == null:
		open()
	return _repository


## 目前的帳號資料（跨角色共用）。
func account() -> Dictionary:
	return repository().account


func save_account() -> bool:
	var saved: bool = repository().save_account()
	flush_notices()
	return saved


func save_character(data: Dictionary) -> bool:
	var saved: bool = repository().save_character(data)
	flush_notices()
	return saved


## 把累積的提示逐一發出訊號後清空。
func flush_notices() -> void:
	if _repository == null:
		return
	var pending: Array[Dictionary] = _repository.notices.duplicate()
	_repository.notices.clear()
	for notice: Dictionary in pending:
		notice_added.emit(notice)
