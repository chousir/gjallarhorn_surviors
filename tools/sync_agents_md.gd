extends SceneTree
## 從 CLAUDE.md 產生 AGENTS.md：給 AGY 等其他代理讀的同一份規則，只多開頭兩行說明。
## 用法：Godot --headless --path . --script res://tools/sync_agents_md.gd [-- --check=1]
## --check=1：只檢查兩者是否同步，不改檔；不同步時回傳 1。

const CLAUDE_PATH: String = "res://CLAUDE.md"
const AGENTS_PATH: String = "res://AGENTS.md"
const HEADER: String = (
	"<!-- 本檔由 tools/sync_agents_md.gd 從 CLAUDE.md 產生，給 AGY 等其他代理讀。 -->\n"
	+ "<!-- 要改規則請改 CLAUDE.md 再重產，不要手改（閘門 test_gate_agents_md 會擋）。 -->\n\n"
)

var _done: bool = false


## 換行一律比 LF（.gitattributes 也是 LF），比較結果才不受工作目錄的換行影響。
static func normalized(text: String) -> String:
	return text.replace("\r\n", "\n")


static func expected(claude_text: String) -> String:
	return HEADER + normalized(claude_text)


func _process(_delta: float) -> bool:
	if _done:
		return true
	_done = true
	var want: String = expected(FileAccess.get_file_as_string(CLAUDE_PATH))
	if OS.get_cmdline_user_args().has("--check=1"):
		var have: String = normalized(FileAccess.get_file_as_string(AGENTS_PATH))
		if have != want:
			printerr("[sync_agents_md] AGENTS.md 與 CLAUDE.md 不同步：不帶 --check=1 再跑一次")
			quit(1)
			return true
		print("[sync_agents_md] AGENTS.md 已同步")
		quit(0)
		return true
	var file: FileAccess = FileAccess.open(AGENTS_PATH, FileAccess.WRITE)
	file.store_string(want)
	file.close()
	print("[sync_agents_md] 已重產 AGENTS.md")
	quit(0)
	return true
