# 角色試作：女性（法袍）

> 2026-11-28 開始。使用者訂閱 Tripo Studio 專業版一個月後決定：先照流程做出一個完整的女性角色，把做法定下來，再寫回階段 7 的規劃書。分支 `phase07-pilot`（從 `docs/phase07-plan` 分出），階段 6B 由另一個 session 在 main 繼續。
>
> 試作的紀錄只寫在本檔，`docs/STATUS.md` 與 `06-acceptance.md` 的追溯表等合併時再一起改，避免和 6B 的 session 衝突。

## 使用者的決定（2026-11-28）

- 參考圖用三視圖，走 Tripo 多視角生成（免費版不能用多視角，訂閱後可以）。
- 身體用新的 `body_f_sheet_v2.jpg`（2528×1696）。免費積分生成的單圖版手指很粗糙，這次要注意手指等細節。
- 服裝試作法袍；上衣、下衣、鞋子各一張圖（提示詞在 `asset-prompts-pilot.md` A4，組好的三段在 `art_source/ref3d/player/prompts_robe_f.md`）。
- 綁骨 Mixamo 與 Tripo（`spec: mixamo`）都做，比較後定一種。
- 不合格的舊參考圖移到 `art_source/ref3d/_rejected/`。
- H3.5 透過 MCP 用不了（工具的版本清單沒有），要用只能在網頁手動生成。

## 步驟與結果

### 1. 三視圖裁成多視角的單張圖

- 工具：`tools/tripo/split_sheet.py`。背景色取四角的中位數，依欄位把主體分成三塊（左到右 = 正面、側面、背面），三個視角共用同一個上下範圍與正方形尺寸，保留相對比例與地面高度。
- 側面送 `left`：參考圖的側面是臉朝畫面左邊，看到的是角色自己的左側；Tripo 的 `left` 是角色自己的左側（ComfyUI 的 Tripo 節點文件寫 Left view = 90°，Scenario 的文件相同）。
- 輸出在 `art_source/tripo_raw/<ID>/v2_multiview/input/`（`front.png`、`left.png`、`back.png`、`split.json`）。

| ID | 來源 | 裁出的範圍 |
| --- | --- | --- |
| `body_f` | `body_f_sheet_v2.jpg` | 正方形 1714 |
| `head_f` | `head_f_sheet_v1.jpg` | 正方形 1445 |
| `hair_f_01` | `hair_f_01_sheet_v2.jpg`（編髮盤髻） | 正方形 910 |
| `hair_f_03` | `hair_f_03_sheet_v1.jpg`（馬尾） | 正方形 1008 |

### 2. 生成（待使用者確認送出清單）

| key | 輸入 | 參數 | 參考積分 |
| --- | --- | --- | --- |
| `body_f-gen-mv-v1` | `body_f` 三視角 | HD v3.1、4K 貼圖、PBR、去光照、細緻幾何 | 55 |
| `head_f-gen-mv-v1` | `head_f` 三視角 | 同上 | 55 |
| `hair_f_0x-gen-mv-v1` | 使用者選的髮型 | HD v3.1、4K 貼圖、PBR、去光照 | 40 |

## 踩過的坑

- 裁圖時三個視角各自算上下範圍，會讓視角之間的比例不一致；改成共用。改的時候 `any(list for ...)` 把非空的 list 當成真，每一列都算有內容，四張都裁成整張高度；改成 `any(any(row) for ...)`。
