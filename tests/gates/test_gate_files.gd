extends GutTest
## 閘門：檔案規範。(1) BOM：tools 的 .ps1 要有，其他文字檔不能有；(2) 參考與原稿目錄有 .gdignore；
## (3) 程式、場景、資料不引用參考與原稿目錄；(4) assets/ 的檔案都登記在授權表；(5) 檔名是 snake_case；
## (6) 參考與原稿目錄只放 .gitignore 放行的文字紀錄：圖、模型、影音的原始檔放 EG_ART_SOURCE。

const Checks = preload("res://tests/gates/gate_checks.gd")
const TEXT_EXTS: PackedStringArray = [
	"gd",
	"json",
	"md",
	"csv",
	"tscn",
	"tres",
	"cfg",
	"gdshader",
	"txt",
	"ps1",
	"godot",
	"html",
	"js"
]
## 不查 BOM 的目錄：外部套件、參考資料、使用者的原稿。點開頭的（.godot、.git、.artifacts）本來就略過。
const BOM_SKIP_DIRS: PackedStringArray = ["res://addons", "res://_reference", "res://art_source"]
const IGNORED_DIRS: PackedStringArray = ["res://_reference", "res://art_source", "res://.artifacts"]
## 程式、場景、資料：不得引用參考與原稿目錄，檔名要是 snake_case。
const SOURCE_DIRS: PackedStringArray = [
	"res://core",
	"res://game",
	"res://ui",
	"res://meta",
	"res://autoload",
	"res://autotest",
	"res://tests",
	"res://tools",
	"res://data",
]
## 不查目錄引用的：閘門自己要寫出這些路徑才能比對。
const GATES_DIRS: PackedStringArray = ["res://tests/gates"]
## 檔名不查 snake_case 的目錄：翻譯表依語系命名（zh_TW）。
const SNAKE_SKIP_DIRS: PackedStringArray = ["res://data/strings"]
## 檔名不查 snake_case 的檔：慣例上大寫的說明檔。
const SNAKE_SKIP_FILES: PackedStringArray = ["README.md"]
const ASSETS_DIR: String = "res://assets"
const LICENSES_PATH: String = "res://assets/LICENSES.csv"
## assets/ 裡不必登記的：Godot 產生的匯入與 UID 檔。
const ASSET_SKIP_EXTS: PackedStringArray = ["import", "uid"]
const GITIGNORE_PATH: String = "res://.gitignore"
## 不能放原始檔的目錄（相對於專案）。
const RAW_DIRS: PackedStringArray = ["art_source/", "_reference/"]
const MAX_LISTED: int = 20

# --- 自我測試 ---


func test_self_check_bom() -> void:
	var with_bom: PackedByteArray = [0xEF, 0xBB, 0xBF]
	var without: PackedByteArray = [0x23, 0x20, 0x41]
	assert_eq(Checks.bom_problem("tools/a.ps1", with_bom), "")
	assert_ne(Checks.bom_problem("tools/a.ps1", without), "", ".ps1 缺 BOM")
	assert_eq(Checks.bom_problem("core/a.gd", without), "")
	assert_ne(Checks.bom_problem("core/a.gd", with_bom), "", ".gd 有 BOM")
	assert_ne(Checks.bom_problem("data/a.json", with_bom), "", ".json 有 BOM")


func test_self_check_gdignore() -> void:
	assert_eq(
		Checks.missing_gdignore(PackedStringArray(["res://core", "res://no_such_dir"])),
		PackedStringArray(["res://core"]),
		"有目錄但沒有 .gdignore 才算，目錄不存在不算"
	)


func test_self_check_res_refs() -> void:
	var text: String = 'const A = "res://core/a.gd"\nconst B = "res://_reference/x.png"\n'
	assert_eq(Checks.forbidden_res_refs(text), PackedStringArray(["第 2 行：res://_reference"]))
	assert_eq(
		Checks.forbidden_res_refs("res://art_sources_ok"),
		PackedStringArray(["第 1 行：res://art_source"])
	)


func test_self_check_unregistered() -> void:
	var registered: PackedStringArray = ["assets/icons/a.png", "assets/fonts"]
	var files: PackedStringArray = [
		"assets/icons/a.png", "assets/icons/b.png", "assets/fonts/x.ttf", "assets/fontsx/y.ttf"
	]
	assert_eq(
		Checks.unregistered(files, registered),
		PackedStringArray(["assets/icons/b.png", "assets/fontsx/y.ttf"]),
		"目錄列涵蓋底下的檔案，但不涵蓋同字首的別的目錄"
	)


func test_self_check_snake_case() -> void:
	var paths: PackedStringArray = [
		"core/good_name.gd", "core/good_name.gd.uid", "core/BadName.gd", "Core/a.gd", "core/a-b.gd"
	]
	assert_eq(
		Checks.non_snake_paths(paths),
		PackedStringArray(["core/BadName.gd", "Core/a.gd", "core/a-b.gd"])
	)


func test_self_check_raw_files() -> void:
	var gitignore: String = (
		"art_source/**\n!art_source/**/\n!art_source/ledger.csv\n"
		+ "!art_source/prompts/**/*.md\n!art_source/raw/**/request.json\n!other/*.md\n"
	)
	var files: PackedStringArray = [
		"art_source/ledger.csv",
		"art_source/prompts/a.md",
		"art_source/prompts/maps/b.md",
		"art_source/raw/mob/v1/request.json",
		"art_source/prompts/maps/b.png",
		"art_source/raw/mob/v1/model.glb",
		"art_source/raw/mob/v1/other_request.json",
		"art_source/notes.md",
	]
	assert_eq(
		Checks.not_matching(files, Checks.unignored_patterns(gitignore, "art_source/")),
		files.slice(4)
	)
	assert_eq(Checks.not_matching(files, PackedStringArray()), files, "沒有放行規則時全部算違規")


# --- 實際檢查 ---


func test_bom_rules() -> void:
	var problems: PackedStringArray = []
	for path: String in Checks.list_files("res://", TEXT_EXTS, BOM_SKIP_DIRS):
		var problem: String = Checks.bom_problem(path, Checks.file_head(path))
		if not problem.is_empty():
			problems.append("%s %s" % [Checks.relative(path), problem])
	assert_true(problems.is_empty(), "BOM：\n" + "\n".join(problems))


func test_reference_dirs_have_gdignore() -> void:
	var missing: PackedStringArray = Checks.missing_gdignore(IGNORED_DIRS)
	assert_true(missing.is_empty(), "缺 .gdignore：\n" + "\n".join(missing))


func test_no_references_to_ignored_dirs() -> void:
	var problems: PackedStringArray = []
	for dir: String in SOURCE_DIRS:
		for path: String in Checks.list_files(dir, TEXT_EXTS, GATES_DIRS):
			for hit: String in Checks.forbidden_res_refs(FileAccess.get_file_as_string(path)):
				problems.append("%s %s" % [Checks.relative(path), hit])
	for hit: String in Checks.forbidden_res_refs(
		FileAccess.get_file_as_string("res://project.godot")
	):
		problems.append("project.godot %s" % hit)
	assert_true(problems.is_empty(), "引用了參考或原稿目錄：\n" + "\n".join(problems))


func test_assets_are_registered() -> void:
	var files: PackedStringArray = []
	for path: String in Checks.list_files(ASSETS_DIR):
		if path != LICENSES_PATH and not ASSET_SKIP_EXTS.has(path.get_extension()):
			files.append(Checks.relative(path))
	var missing: PackedStringArray = Checks.unregistered(
		files, Checks.csv_first_column(LICENSES_PATH)
	)
	assert_true(missing.is_empty(), "沒登記在 assets/LICENSES.csv：\n" + "\n".join(missing))


func test_source_file_names_are_snake_case() -> void:
	var paths: PackedStringArray = []
	for dir: String in SOURCE_DIRS:
		for path: String in Checks.list_files(dir, PackedStringArray(), SNAKE_SKIP_DIRS):
			if not SNAKE_SKIP_FILES.has(path.get_file()):
				paths.append(Checks.relative(path))
	var problems: PackedStringArray = Checks.non_snake_paths(paths)
	assert_true(problems.is_empty(), "檔名不是 snake_case：\n" + "\n".join(problems))


func test_raw_files_live_outside_the_project() -> void:
	var gitignore: String = FileAccess.get_file_as_string(GITIGNORE_PATH)
	for dir: String in RAW_DIRS:
		var patterns: PackedStringArray = Checks.unignored_patterns(gitignore, dir)
		assert_false(patterns.is_empty(), ".gitignore 沒有 %s 的放行規則" % dir)
		var files: PackedStringArray = []
		for path: String in Checks.list_files("res://" + dir.trim_suffix("/")):
			files.append(Checks.relative(path))
		var problems: PackedStringArray = Checks.not_matching(files, patterns)
		assert_true(
			problems.is_empty(),
			(
				"%s 有 %d 個原始檔，要移到環境變數 EG_ART_SOURCE 指的目錄：\n%s"
				% [dir, problems.size(), "\n".join(problems.slice(0, MAX_LISTED))]
			)
		)
