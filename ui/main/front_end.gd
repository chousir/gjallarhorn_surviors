class_name FrontEnd
extends Control
## 主場景（WP4.2）：標題 → 選角 → 創角，以及設定選單。三個畫面都是這個節點的子節點，一次顯示一個。
## 啟動時開啟存檔（SaveManager）並套用設定；存檔的提示（從備份還原、讀不到……）顯示在畫面上方。
## 進入角色：Session.select_character → Session.enter_hub（WP4.3：主城）。從主城切換角色（X）回來時直接顯示選角畫面。

enum Screen { TITLE, SELECT, CREATE }

const NOTICE_BACKGROUND: Color = Color(0.35, 0.12, 0.1, 0.92)
const NOTICE_FONT_SIZE: int = 22
const NOTICE_WIDTH: float = 1400.0

var title_screen: TitleScreen
var select_screen: CharacterSelect
var create_screen: CharacterCreate
var settings_panel: SettingsPanel
## 存檔提示的條（有提示時才顯示），以及關閉按鈕。
var notice_bar: PanelContainer
var notice_label: Label
var notice_close_button: Button
var current_screen: Screen = Screen.TITLE


func _ready() -> void:
	theme = FrontTheme.build()
	SaveManager.notice_added.connect(_on_save_notice)
	title_screen = TitleScreen.new()
	add_child(title_screen)
	select_screen = CharacterSelect.new()
	add_child(select_screen)
	create_screen = CharacterCreate.new()
	add_child(create_screen)
	settings_panel = SettingsPanel.new()
	add_child(settings_panel)
	_build_notice_bar()
	title_screen.start_pressed.connect(show_select)
	title_screen.settings_pressed.connect(open_settings)
	title_screen.quit_pressed.connect(_quit)
	select_screen.create_requested.connect(show_create)
	select_screen.enter_requested.connect(enter_character)
	select_screen.delete_confirmed.connect(delete_character)
	select_screen.back_requested.connect(show_title)
	create_screen.create_confirmed.connect(create_character)
	create_screen.cancelled.connect(show_select)
	settings_panel.closed.connect(_on_settings_closed)
	SaveManager.repository()
	GameSettings.apply(
		SaveManager.account().get("settings", {}),
		get_window(),
		not AutoTest.active and DisplayServer.get_name() != "headless"
	)
	Session.clear_character()
	if Session.consume_front_start() == Session.FrontStart.SELECT:
		show_select()
	else:
		show_title()


func show_title() -> void:
	_show(Screen.TITLE)
	title_screen.focus_default()


## 選角畫面：重新讀角色清單，預設選上次的角色。
func show_select(select_id: String = "") -> void:
	var repository: SaveRepository = SaveManager.repository()
	var list: Array[Dictionary] = repository.list_characters()
	SaveManager.flush_notices()
	if select_id.is_empty():
		select_id = str(SaveManager.account().get("last_character_id", ""))
	select_screen.refresh(list, repository.max_characters, select_id)
	_show(Screen.SELECT)


func show_create() -> void:
	if SaveManager.repository().character_count() >= SaveManager.repository().max_characters:
		return
	create_screen.reset_form()
	_show(Screen.CREATE)
	create_screen.name_edit.grab_focus()


func open_settings() -> void:
	settings_panel.open(SaveManager.account()["settings"])


## 建立角色並回到選角畫面、選中新角色；失敗（已滿、寫檔失敗）時留在創角畫面顯示原因。
func create_character(profile: Dictionary) -> void:
	var data: Dictionary = SaveManager.repository().create_character(profile)
	SaveManager.flush_notices()
	if data.is_empty():
		create_screen.show_error("UI_CREATE_FAILED")
		return
	show_select(str(data.get("id", "")))


func delete_character(character_id: String) -> void:
	SaveManager.repository().delete_character(character_id)
	SaveManager.flush_notices()
	show_select()


func enter_character(data: Dictionary) -> void:
	Session.select_character(data)
	Session.enter_hub()


func _show(screen: Screen) -> void:
	current_screen = screen
	title_screen.visible = screen == Screen.TITLE
	select_screen.visible = screen == Screen.SELECT
	create_screen.visible = screen == Screen.CREATE


func _on_settings_closed() -> void:
	SaveManager.save_account()
	title_screen.focus_default()


func _on_save_notice(notice: Dictionary) -> void:
	var line: String = (
		tr("UI_SAVE_NOTICE_" + str(notice.get("kind", "")).to_upper()) % str(notice.get("file", ""))
	)
	notice_label.text = line if notice_label.text.is_empty() else notice_label.text + "\n" + line
	notice_bar.visible = true


func _close_notices() -> void:
	notice_label.text = ""
	notice_bar.visible = false


func _quit() -> void:
	get_tree().quit()


func _build_notice_bar() -> void:
	notice_bar = PanelContainer.new()
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = NOTICE_BACKGROUND
	style.set_corner_radius_all(8)
	style.set_content_margin_all(16)
	notice_bar.add_theme_stylebox_override("panel", style)
	notice_bar.set_anchors_preset(Control.PRESET_CENTER_TOP)
	notice_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	notice_bar.custom_minimum_size = Vector2(NOTICE_WIDTH, 0.0)
	notice_bar.offset_top = 24.0
	notice_bar.visible = false
	add_child(notice_bar)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	notice_bar.add_child(row)
	notice_label = Label.new()
	notice_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	notice_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notice_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	notice_label.add_theme_font_size_override("font_size", NOTICE_FONT_SIZE)
	row.add_child(notice_label)
	notice_close_button = Button.new()
	notice_close_button.text = "UI_NOTICE_CLOSE"
	notice_close_button.add_theme_font_size_override("font_size", NOTICE_FONT_SIZE)
	notice_close_button.pressed.connect(_close_notices)
	row.add_child(notice_close_button)
