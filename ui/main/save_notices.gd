class_name SaveNotices
extends RefCounted
## 存檔通知（SaveRepository.notices）的顯示文字：翻譯表 UI_SAVE_NOTICE_<種類的大寫>。
## 有 args 的通知（遷移退款、天賦重置）用 args 填字，其餘用檔案路徑填 %s。

const KEY_PREFIX: String = "UI_SAVE_NOTICE_"


static func text(notice: Dictionary) -> String:
	var template: String = TranslationServer.translate(
		KEY_PREFIX + str(notice.get("kind", "")).to_upper()
	)
	var args: Variant = notice.get("args")
	if args is Array and not (args as Array).is_empty():
		return template % args
	return template % str(notice.get("file", ""))
