extends GutTest
## 在凍結的資料快照上跑的測試基底（tests/fixtures/data_baseline/，由 tools/freeze_baseline.gd 產生）。
## 給兩種測試用：平衡校正類的整合測試，與用現行數值驗證機制的單元測試（快照就是它們自己的假資料）。
## 使用者改 data/ 的數值不會讓這些測試變紅；平衡的變化看 tools/balance_report.gd 的報告。
## - 每個測試開始前切到快照，整個檔結束時切回 data/。
## - 同一個檔裡要檢查「現行資料」的測試（資料完整性、每一筆都有說明……），開頭呼叫 use_live_data()。
## - 覆寫 before_all／before_each／after_all 時要先呼叫 super()。

const BASELINE_ROOT: String = "res://tests/fixtures/data_baseline"


func before_all() -> void:
	use_data(BASELINE_ROOT)


func before_each() -> void:
	use_data(BASELINE_ROOT)


func after_all() -> void:
	use_data(DataLoader.DEFAULT_ROOT)


## 這個測試改讀現行資料（data/）；下一個測試開始時會切回快照。
func use_live_data() -> void:
	use_data(DataLoader.DEFAULT_ROOT)


func use_data(root: String) -> void:
	if GameData.data_root != root:
		GameData.load_from(root)
