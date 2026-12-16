---
name: scene-pipeline
description: 執行本專案的 3D 場景建立管線（P6 / Pipeline B）：從地圖設計 JSON、自動檢查與俯視圖，到灰盒、參考圖、物件設定圖、物件管線串接與獨立預覽場景組裝。在進行 SC-0～SC-8 場景相關工作包時使用。
---

# 場景建立管線操作手冊（P6 / Pipeline B）

完整規劃與進度紀錄見 `docs/plans/phase-07-scene-pipeline.md`，主幹規範見 `pipelines/scene/Core_Scene_Pipeline.md`。

## 1. 開工條件

- SC-1 起要等階段 6I 的地形與兩張地圖定案，輪到時 `docs/STATUS.md` 的「下一個工作包」會寫；在那之前只有 SC-0 的工具可以用。
- 照一般工作包的流程做：進度寫 `docs/STATUS.md`，細節寫規劃書第 7 節。
- 地圖以使用者的定稿地圖為準：圖在 `%EG_ART_SOURCE%/concept/maps/`，座標在 `art_source/prompts/maps/`。和 6I 規則對不上的在 `docs/plans/phase-06i-terrain-maps.md` 第 10 節，使用者決定之前不要自己改規則或地圖。
- 參考圖、高模、下載的素材只放 `%EG_ART_SOURCE%`，不放進專案。

## 2. 常用指令（在專案根目錄執行）

```powershell
# 工具單元測試（不需 Godot／Blender）
python tools\scene\test_scene_tools.py

# 展開散佈組（固定種子，寫回 obstacles；保留手放障礙物）
python tools\scene\expand_scatter.py recipes\scenes\<map_id>.json

# 執行設計規則檢查（輸出 validation.json / validation.md 到 .artifacts/scene/<map_id>/）
python tools\scene\validate_design.py recipes\scenes\<map_id>.json

# 產生俯視標註圖（畫面上方 = -Z，附圖例與檢查摘要）
python tools\scene\render_topdown.py recipes\scenes\<map_id>.json

# 預覽地形高度圖（可選）
python tools\scene\terrain_preview.py recipes\scenes\<map_id>.json --out .artifacts\scene\<map_id>\height.png
```

## 3. 必停的 6 道審查閘門（沒核准不往下做）

1. **G1 配置審查**（S1 後）：交出俯視標註圖 `topdown.png`、`validation.md`、`.notes.md`；用 Read 開圖確認中文與圖層正常。
2. **G2 參考圖審查**（S3 後）：先出 2 張風格定調圖讓使用者選 1 張作「風格錨點」，再以「風格錨點＋各區灰盒底圖」出各區疊畫圖。
3. **G3 物件設定圖審查**（S4 後）：單類多變體並排設定圖、地表材質樣本、`scene_bible.md`。
4. **G4 清單與花費審查**（S5a 後）：既有庫／Blender／Tripo／CC0 分流表、Tripo 積分估算、CC0 下載清單與大小。
5. **G5 物件批次審查**（S5b 每類後）：走 `pipelines/prop/Core_Prop_Pipeline.md` 8 站；障礙物必帶 `aligns_logic_footprint` 且禁 `-col` 碰撞體。
6. **G6 組裝審查**（S6 後）：獨立預覽場景 `game/scene_preview/scene_preview.tscn` 同機位截圖，輸出「灰盒｜參考圖｜成品」三欄對照與面數／繪製呼叫粗量（`stress_600` 註明未驗證，等轉成正式地圖資料後執行）。

## 4. 生圖與檔案擺放規則

- 提示詞不得指名任何現有遊戲、作品、IP 或畫家，也不得出現 `tools/gates/forbidden_names.txt` 內禁用字。
- 產出路徑：
  - 設計配方：`recipes/scenes/<map_id>.json`、`<map_id>.notes.md`（進版控）
  - 提示詞：`art_source/prompts/maps/`（進版控）
  - 場景參考圖：`%EG_ART_SOURCE%/concept/maps/`；物件設定圖：`%EG_ART_SOURCE%/ref3d/prop/`、`env/`（不進版控）
  - 檢查報告、俯視圖、灰盒與對照圖：`.artifacts/scene/<map_id>/`（不進版控）
- 每次對話只做一個工作包，收尾跑 `test_scene_tools.py`、`test_pipeline.py` 與 `.\tools\check.ps1`，commit 後提醒使用者 `/clear`。
