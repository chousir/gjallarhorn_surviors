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

### 2. 生成（2026-11-28，使用者確認後送出；餘額 3110 → 預期 2960）

| key | 參數 | 參考積分 | 耗時 | 結果 |
| --- | --- | --- | --- | --- |
| `body_f-gen-mv-v1` | HD v3.1、4K 貼圖、PBR、去光照、細緻幾何 | 55 | 約 100 秒 | 1,985,366 三角面 |
| `head_f-gen-mv-v1` | 同上 | 55 | 約 148 秒 | 1,952,306 三角面 |
| `hair_f_01-gen-mv-v1` | HD v3.1、4K 貼圖、PBR、去光照 | 40 | 約 174 秒 | 999,252 三角面 |

- 三筆同時送出都被接受（專業版 10 個並行）。每筆都是單一網格、單一材質，貼圖三張：BaseColor（JPEG）、ORM（JPEG）、法線（OpenGL，PNG）。
- 下載：`tools/tripo/fetch_model.py`（簽名網址只從 stdin 讀）。記帳：`art_source/tripo_ledger.csv`；每筆的參數在 `art_source/tripo_raw/<ID>/v2_multiview/request.json`。
- **輸出的朝向：正面朝 +X**（Blender 與 glTF 座標相同），中心在原點、高度正規化成 1。免費版的單圖模型也一樣，所以是 Tripo 的慣例，不是視角送錯。正規化時要繞 Z 轉 -90° 讓正面朝 -Y（glTF 的 +Z）。

### 3. 檢視（`tools/blender/review_render.py`，素模 + 貼圖）

算圖在 `art_source/tripo_raw/<ID>/v2_multiview/review/`，`_sheet_*.png` 是拼好的總覽。

- **身體**：比例和參考圖一致。手指五根分開、有指甲、指節清楚（免費版單圖的手指黏成一塊，這次解決）；腳趾也分明。身體自帶的臉，眼睛周圍有破碎的尖刺、耳朵有雜面，這部分會換成 `head_f`，不影響。
- **頭**：五官、耳朵乾淨，貼圖的眉毛與琥珀色眼睛清楚；眼睛是雕在表面、畫在貼圖上，沒有獨立的眼球。脖子底部是平切面。
- **髮型**：編辮、髮髻的形狀清楚，內側是空的、表面封閉（戴在頭上的那一面）。貼圖是灰色，和參考圖一樣，之後由遊戲染髮色。空心頭髮的停損（只試一次）這次一次就過。

### 4. 下一步

1. 正規化：轉向、縮放到身高（`05-art-direction.md` 第 5 節）、腳底在原點。
2. 接頭：身體從脖子切開，`head_f` 對齊身體的脖子後接上；檢查接縫的顏色。
3. 頭髮套到頭上，看合身。
4. 減面、烘焙，再走 Mixamo 與 Tripo 綁骨的比較。
5. 法袍三件等使用者生好參考圖再送。

## 踩過的坑

- 裁圖時三個視角各自算上下範圍，會讓視角之間的比例不一致；改成共用。改的時候 `any(list for ...)` 把非空的 list 當成真，每一列都算有內容，四張都裁成整張高度；改成 `any(any(row) for ...)`。
- Blender 在沒有 .blend 的背景模式下，相對的算圖路徑是相對於磁碟根目錄：第一次算圖寫到 `C:/art_source/...`。腳本的輸出路徑改成先 `resolve()` 成絕對路徑（已把那 26 張搬回來，空資料夾已刪）。
- 檢視腳本原本假設正面朝 -Y，近拍的「手」找成了腳趾；加了 `--front`（預設 +x，Tripo 的慣例）。
