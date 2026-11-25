---
name: add-skill
description: 在本遊戲新增或修改一個主動技能（劍士 sw_、魔法師 mg_）的完整檢查表：資料、行為腳本、測試、圖示佔位、翻譯文字、追溯表。新增任何主動技能時必用。
---

# 新增主動技能檢查表

技能框架在階段 2 WP2.3 建立。動手前先確認框架已存在（`game/skills/skill_instance.gd`、`game/skills/behaviors/`）；若還沒有，停下來，這不是現在的工作包。

## 0. 先讀

- `docs/design/02-naming.md`：技能的中文名與英文 ID（前綴 `sw_`／`mg_`）。
- `docs/design/01-spec.md`：S1.4-06～09（自動施放、詠唱鎖定、預警、索敵優先）、S1.5-04（標籤與詞條池）。
- `docs/design/03-formulas.md`：傷害、冷卻、詠唱公式；技能本身的倍率若標【提案】，照抄並保持【提案】狀態。
- `docs/design/04-architecture.md` 第 7 節（技能框架）與第 9 節（資料範例）。

## 1. 資料 `data/skills/<職業>/<id>.json`

- [ ] `id`、`class`、`tags`、`scaling`（`atk`／`matk`）、`base_multiplier`、`base_cooldown`、`base_cast`、`range`、`is_basic_skill`、`affix_pool`、`god`、`quality_stat`（新技能卡的品質加成加在 `damage`／`duration`／`strength`）；行為基底需要的其他欄位（數量、半徑、持續時間…）也放這裡。
- [ ] 武器限制（例如限長矛、限持盾）以資料欄位表示，不寫死在腳本。
- [ ] **程式裡不得出現任何平衡數字**；全部從這份 JSON 讀。
- [ ] `tests/unit/test_data_schema.gd` 能驗過：必要欄位、ID 唯一、`god`／`affix_pool` 的交叉引用存在。

## 2. 行為腳本 `game/skills/behaviors/`

- [ ] 繼承對應標籤的行為基底（單體、多目標、投射物、範圍、控制、區域、環繞、增益），只覆寫差異部分。
- [ ] 邏輯在 XZ 平面用 `Vector2`；命中查詢走空間雜湊格，不為投射物或區域建立逐隻節點。
- [ ] 每筆傷害帶來源技能 ID（DPS 面板與 tooltip 依此統計）。
- [ ] 機率判定（爆擊、二重詠唱、異常狀態）一律走 `core/rng.gd`。
- [ ] 有詠唱：鎖定目標並顯示己方金色預警；範圍技顯示範圍貼花。
- [ ] 灰盒特效即可（形狀＋顏色），正式特效在階段 8。
- [ ] 全面靜態型別；`gdformat` 後再 `gdlint`。

## 3. 測試

- [ ] `tests/unit/test_skill_<id>.gd`：至少一個測試，用固定種子驗證傷害落在公式預期值（倍率 × ATK／MATK 等）。
- [ ] 有特殊規則的（貫穿上限、擊退、阻擋、連鎖跳數、控制時間）各一個測試。
- [ ] 詞條套用後數值正確（有詞條池時）。

## 4. 文字 `data/strings/zh_TW.csv`

- [ ] 名稱與說明寫進翻譯表（`SKILL_<ID>_NAME`、`SKILL_<ID>_DESC`），中文名與 `02-naming.md` 一致。
- [ ] 鍵齊不齊、有沒有寫死的中文、禁用名稱、檔名，跑 `check.ps1`（含規範閘門 `tests/gates`）。

## 5. 圖示佔位

- [ ] 在技能資料中指定圖示路徑；正式圖示在階段 8（128×128）。灰盒階段用統一的佔位圖，不要為每個技能各畫一張。
- [ ] 不得使用參考遊戲的圖示；`_reference/` 內容不得複製。

## 6. 驗證與收尾

- [ ] `.\tools\check.ps1` 全綠（含規範閘門）。
- [ ] 對應的展示情境（`sw_skills`／`mg_skills`）加入此技能並截圖；用 Read 看過截圖，回報中描述看到的畫面。
- [ ] `docs/design/06-acceptance.md` 第 5 節追溯表更新相關規格 ID。
- [ ] 若技能設計是新想法（規格書沒有），先記進 `docs/backlog-v1.1.md`，不要直接做，除非使用者明確要求。
