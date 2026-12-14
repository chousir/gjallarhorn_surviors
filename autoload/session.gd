extends Node
## Session：目前登入的角色與場景流程（標題 → 選角 → 主城 → 遠征 → 結算）。
## 選角畫面「進入」時記下角色，進入後到主城；主城的統領出發遠征、`X` 回到選角畫面。
## 統領選圖與難度後出發；結算把經驗存進角色檔，「返回號角堡」回主城、「再次遠征」同設定再出發。

## 回到主場景時要顯示哪個畫面（FrontEnd 讀一次後清掉）。
enum FrontStart { TITLE, SELECT }

## 標題、選角、創角都在主場景（FrontEnd）裡切換。
const FRONT_END_SCENE: String = "res://ui/main/main.tscn"
const HUB_SCENE: String = "res://game/hub/hub.tscn"
const ARENA_SCENE: String = "res://game/arena/arena.tscn"
## expedition 的鍵。
const KEY_MAP_ID: String = "map_id"
const KEY_DIFFICULTY: String = "difficulty"
const KEY_START_SKILL: String = "start_skill"
## 結算摘要多加的鍵：這一局是不是第一次通關這張地圖。
const KEY_FIRST_CLEAR: String = "first_clear"
## 結算摘要裡這一局剛達成的成就 ID（PackedStringArray）。
const KEY_ACHIEVEMENTS: String = "achievements"
## 結算摘要：這一局孵化的寵物（PackedStringArray）、出戰寵物加的親密度（{id, gain, stage, evolved}；
## 沒帶寵物時空字典）。
const KEY_PETS_HATCHED: String = "pets_hatched"
const KEY_PET_GAIN: String = "pet_gain"
## 結算摘要：帶回主城的碎銀（局外，加進帳號的 silver）。
const KEY_HOME_SILVER: String = "home_silver"

## 目前的角色（角色檔的內容）；還沒選角時是空字典。
var character: Dictionary = {}
## 下一次開啟主場景時的第一個畫面。
var front_start: FrontStart = FrontStart.TITLE
## 這一次的遠征：{map_id, difficulty}；結算畫面的「再次遠征」沿用。
var expedition: Dictionary = {}


func has_character() -> bool:
	return not character.is_empty()


## 登入角色：記住它是「上次的角色」並存帳號檔。穿戴在這裡整理（GearLoadout.prepare：補發初始裝備、
## 拿掉倉庫裡已經沒有的裝備、武器欄空著就穿初始武器），有改就存角色檔。
func select_character(data: Dictionary) -> void:
	character = data
	var account: Dictionary = SaveManager.account()
	account["last_character_id"] = str(data.get("id", ""))
	if GearLoadout.prepare(
		account,
		character,
		GameData.get_class_data(str(character.get("class_id", ""))),
		GearGenerator.new(GearCatalog.from_game_data())
	):
		SaveManager.save_character(character)
	# 成就：舊存檔補登各角色最高的 Job 等級與收集過的卡片（可以重複呼叫）。
	Achievements.sync(account, SaveManager.repository().list_characters())
	SaveManager.save_account()


## 別的角色穿著中的裝備（uid → 角色名；背包與販賣鎖定用）。
func worn_by_others() -> Dictionary:
	return GearBag.worn_by_others(
		SaveManager.repository().list_characters(), str(character.get("id", ""))
	)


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


## 以目前的角色出發遠征（統領的選圖介面）。map_id 空字串 = 遠征場景的預設地圖；
## difficulty = 五項滑桿的位置（DifficultySettings.to_dict()，空字典 = 預設難度）。
## 有登入角色時記進帳號檔的 last_expedition（統領介面下次預設沿用）。
## start_skill：選圖介面選的起手技能；不是空字串時記進角色檔（下次預選、Arena 照它開局）。
## 試煉場（SX-18）不改存檔：不記 last_expedition、不記起手技能。
func start_expedition(
	map_id: String = "", difficulty: Dictionary = {}, start_skill: String = ""
) -> void:
	expedition = {KEY_MAP_ID: map_id, KEY_DIFFICULTY: difficulty.duplicate()}
	var proving: bool = (
		GameData.maps.has(map_id) and ProvingGrounds.is_proving(GameData.get_map(map_id))
	)
	if has_character() and not proving:
		SaveManager.account()["last_expedition"] = expedition.duplicate(true)
		SaveManager.save_account()
		if not start_skill.is_empty() and StartSkill.saved_of(character) != start_skill:
			character[StartSkill.KEY] = start_skill
			SaveManager.save_character(character)
	Arena.requested_class_id = str(character.get("class_id", ""))
	Arena.requested_map_id = map_id
	Arena.requested_difficulty = difficulty.duplicate()
	get_tree().change_scene_to_file(ARENA_SCENE)


## 結算畫面的「再次遠征」：同一張地圖、同樣的難度。
func retry_expedition() -> void:
	start_expedition(
		str(expedition.get(KEY_MAP_ID, "")), expedition.get(KEY_DIFFICULTY, {}) as Dictionary
	)


## 遠征結算（S1.1-03：死亡、放棄、通關都會結算）：把 Base／Job 經驗加到目前的角色、通關時記下
## 已通關的地圖、撿到的裝備與卡片寫進帳號檔（GearDrops.deposit），存角色檔與帳號檔。
## 回傳 CharacterProgress.apply 的摘要，另加 first_clear、deposit 的 gear、cards 與剛達成的成就（achievements）；
## kills、slain 是這一局的擊殺數與擊敗的頭目、災主（成就的紀錄）；home_silver 是帶回主城的碎銀
## （RunState.home_silver，加進帳號的 silver，摘要的 home_silver）。
## 沒有登入角色（直接開遠征場景、情境）時不結算、回傳空字典。
func settle_expedition(
	run_xp: float,
	cleared: bool,
	map_id: String,
	drop_list: Array[Dictionary] = [],
	kills: int = 0,
	slain: PackedStringArray = [],
	home_silver: int = 0
) -> Dictionary:
	if not has_character():
		return {}
	var config: Dictionary = GameData.get_balance_section("character_level")
	var maps: MapCatalog = MapCatalog.from_data(GameData.expeditions)
	var gained: Dictionary = CharacterProgress.rewards(
		run_xp, cleared, config, maps.settlement_multiplier_of(map_id)
	)
	var summary: Dictionary = CharacterProgress.apply(
		character,
		int(gained[CharacterProgress.KEY_BASE_XP]),
		int(gained[CharacterProgress.KEY_JOB_XP]),
		config,
		GameData.get_balance_section("attributes")
	)
	var account: Dictionary = SaveManager.account()
	var achievements: Achievements = Achievements.from_game_data()
	var reached_before: PackedStringArray = achievements.reached_ids(account)
	var cleared_maps: Array = account.get("cleared_maps", [])
	summary[KEY_FIRST_CLEAR] = cleared and not map_id.is_empty() and not cleared_maps.has(map_id)
	if summary[KEY_FIRST_CLEAR]:
		cleared_maps.append(map_id)
		account["cleared_maps"] = cleared_maps
	summary.merge(GearDrops.deposit(account, drop_list))
	summary[KEY_HOME_SILVER] = maxi(0, home_silver)
	account["silver"] = int(account.get("silver", 0)) + maxi(0, home_silver)
	# 寵物：出戰的寵物加親密度（先算，剛孵化的不會是出戰的）、撿到的寵物蛋孵化。
	var keeper: PetKeeper = PetKeeper.from_game_data()
	var active_pet: String = PetKeeper.active_of(character, account)
	summary[KEY_PET_GAIN] = {}
	if not active_pet.is_empty():
		var gain: int = keeper.grant_expedition(account, active_pet, cleared)
		var pet: Dictionary = PetKeeper.entry(account, active_pet)
		summary[KEY_PET_GAIN] = {
			PetKeeper.KEY_ID: active_pet,
			"gain": gain,
			"stage": keeper.stage_of(pet),
			PetKeeper.KEY_EVOLVED: bool(pet[PetKeeper.KEY_EVOLVED]),
		}
	summary[KEY_PETS_HATCHED] = keeper.hatch_drops(account, drop_list)
	# 成就的累積紀錄：擊殺、首殺、Job 等級、拿到的卡片；剛達成的列在結算畫面。
	Achievements.record_expedition(
		account,
		kills,
		slain,
		int(character.get("job_level", 0)),
		(summary.get(GearDrops.KEY_CARD_COUNTS, {}) as Dictionary).keys()
	)
	summary[KEY_ACHIEVEMENTS] = Achievements.newly_reached(
		reached_before, achievements.reached_ids(account)
	)
	SaveManager.save_character(character)
	SaveManager.save_account()
	return summary
