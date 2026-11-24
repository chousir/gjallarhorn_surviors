extends GutTest
## 閘門：交接檔 docs/STATUS.md 每次對話都要讀，只寫還沒解決的事，大小有上限。

const CommentChecks = preload("res://tests/gates/comment_checks.gd")
const STATUS_PATH: String = "res://docs/STATUS.md"
const STATUS_MAX_BYTES: int = 12 * 1024


func test_self_check_size_limit() -> void:
	assert_eq(CommentChecks.size_problem(STATUS_PATH, 1 << 30), "")
	assert_ne(CommentChecks.size_problem(STATUS_PATH, 1), "", "超過上限要擋下")
	assert_ne(CommentChecks.size_problem("res://docs/no_such_file.md", 1 << 30), "", "讀不到")


func test_status_within_limit() -> void:
	assert_eq(CommentChecks.size_problem(STATUS_PATH, STATUS_MAX_BYTES), "")
