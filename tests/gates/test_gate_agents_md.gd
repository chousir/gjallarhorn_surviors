extends GutTest
## 閘門：AGENTS.md（給 AGY 讀）由 tools/sync_agents_md.gd 從 CLAUDE.md 產生，兩者要同步，
## 才不會變成第二份過期的規則。

const Sync = preload("res://tools/sync_agents_md.gd")


func test_self_check_expected() -> void:
	var text: String = Sync.expected("# 標題\r\n內文\n")
	assert_true(text.begins_with("<!--"), "開頭是產生說明")
	assert_true(text.ends_with("# 標題\n內文\n"), "本文照抄")
	assert_false(text.contains("\r\n"), "換行統一成 LF")


func test_agents_md_matches_claude_md() -> void:
	var claude: String = FileAccess.get_file_as_string(Sync.CLAUDE_PATH)
	var agents: String = FileAccess.get_file_as_string(Sync.AGENTS_PATH)
	assert_false(agents.is_empty(), "缺 AGENTS.md")
	assert_eq(
		Sync.normalized(agents),
		Sync.expected(claude),
		"AGENTS.md 與 CLAUDE.md 不同步：跑 tools/sync_agents_md.gd"
	)
