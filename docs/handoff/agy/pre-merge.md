# AGY 合併前交接檔（`phase07-tripo` → `main`）

> 產出日期：2026-12-15｜作業分支：`phase07-tripo`（`.claude/worktrees/phase07-tripo`）
> 用途：供 Claude Code 合併 `phase07-tripo` 回 `main` 時查閱；合併完成後可依流程歸檔入報告並刪除此檔。

---

## 1. 分支狀態與 SC-1 進度

- **`phase07-tripo` 整理前最後 commit**：`7ff18df5d8f9772085bd6f363e3e8cc49e52c000`（`chore(tripo): record batch 5 event mob and remaining player hairstyles`）；與 `origin/phase07-tripo` 同步（本交接檔與 4 份 `.md` 更新將於本次收尾 commit 後一併 push）。
- **其他本機分支狀態（已執行 `git fetch origin`，均未改動）**：
  - `phase07-scene`：本機 `a5325d7`（領先 `origin/phase07-scene` `aa44c6a` **1 個未 push commit**：`a5325d7 chore(art): 美術提示詞規劃書與參考圖歸檔`）。已用 `git branch -a --contains a5325d7` 確認 `a5325d7` 完整包含於 `phase07-tripo` 與 `origin/phase07-tripo`。
  - `phase07-pilot`：本機 `60ad0d1`（無遠端追蹤），已完整包含於 `phase07-tripo`。
  - `docs/phase07-plan`：本機 `89cae99`（無遠端追蹤），已完整包含於 `phase07-tripo`。
  - `main`：本機 `84e4cc8`（領先 `origin/main` `1b1f9c7` 共 7 個 commit；主倉庫工作樹另有 22 筆開發中未提交／未追蹤項目）。
- **SC-1（`map01` 灰燼邊疆場景）進度**：**沒做**。目前僅完成 SC-0 管線骨架（`tools/scene/*`、`pipelines/scene/*`、`recipes/scenes/_sample_min.json`），`docs/plans/phase-07-scene-pipeline.md` 仍標示 SC-1 待做；沒有 `recipes/scenes/map_ashen_marches.json` 或任何 SC-1 半成品。

---

## 2. 美術 ID 清單（`tripo_raw/` 與 `recipes/`）

### 2.1 `tripo_raw/` 全部 70 個資料夾對應表

> 註：標「僅主倉備份」者為早期未追蹤 `request.json` 的 15 個資料夾，現已完整複製進 `D:\game_assets\tripo_raw\`；其餘 55 個皆於 `phase07-tripo` 追蹤 `request.json`。

| 類別 | `tripo_raw` 資料夾 | 對應遊戲 ID／玩家部件名 | 備註 |
| --- | --- | --- | --- |
| 試驗／組裝 | `_assembly_f` | （無獨立 ID：女玩家部件組裝檢視） | 僅主倉備份 |
| 試驗／組裝 | `_test_draugr_free_20261128` | `mob_draugr`（灰燼屍鬼） | `recipes/monsters/mob_draugr.json` 原料來源 |
| 試驗／組裝 | `body_head_f` | 女素體＋頭合併試作（已拆為 `body_f`＋`head_f`） | 早期綁骨試作 |
| 第一章怪物（舊 ID） | `mob_charred_walker` | `mob_charwood_walker`（焦木行者） | 僅主倉備份；沿用不重做 |
| 第一章怪物（舊 ID） | `mob_charred_hound` | `mob_cinder_hound`（焦骨獵犬） | 僅主倉備份；沿用不重做 |
| 第一章怪物（舊 ID） | `mob_ember_hurler` | `mob_ember_thrower`（餘燼投擲者） | 僅主倉備份；沿用不重做 |
| 第一章怪物（舊 ID） | `mob_scorched_raven` | `mob_raven`（焦翅渡鴉） | 僅主倉備份；沿用不重做 |
| 第一章怪物（舊 ID） | `mob_ash_crawler` | `mob_mud_crawler`（灰泥爬行者） | 僅主倉備份；沿用不重做 |
| 第一章頭目（舊 ID） | `mini_pyre_raider` | `mini_pyre_ravager`（焚村戰鬼） | 僅主倉備份；舊稿尚無另掛巨斧 |
| 第一章頭目（舊 ID） | `mini_ashmist_stalker` | `mini_fog_stalker`（灰霧獵殺者） | 僅主倉備份；舊稿尚無另掛彎刀 |
| 第一章頭目 | `mini_ash_colossus` | `mini_ash_colossus`（火山灰巨像） | 僅主倉備份；兩邊 ID 相同 |
| 第一章頭目（舊 ID） | `mini_cinder_priest` | `mini_ember_priest`（餘燼縱火祭司） | 僅主倉備份；舊稿尚無另掛長杖 |
| 第一章災主（舊 ID） | `boss_scorch_lord_askr` | `boss_esk`（焦土領主・厄斯克，軀體） | 僅主倉備份 |
| 第一章災主（舊 ID） | `boss_scorch_lord_askr_crown` | `boss_esk`（焦土領主・厄斯克，冠盔肩甲） | 僅主倉備份 |
| 第一章災主（舊 ID） | `boss_scorch_lord_askr_weapon` | `boss_esk`（焦土領主・厄斯克，大劍） | 僅主倉備份 |
| 第二章怪物 | `mob_dvergr_miner` | `mob_dvergr_miner`（狂化侏儒礦工） | 與 `main` 6J 一致 |
| 第二章怪物 | `mob_slag_beetle` | `mob_slag_beetle`（熔渣甲蟲） | 與 `main` 6J 一致 |
| 第二章怪物 | `mob_keg_puppet` | `mob_keg_puppet`（火藥桶傀儡） | 與 `main` 6J 一致 |
| 第二章怪物 | `mob_chain_catcher` | `mob_chain_catcher`（鐵鏈抓捕手） | 與 `main` 6J 一致 |
| 第二章怪物 | `mob_magma_spitter` | `mob_magma_spitter`（熔岩噴吐蟲） | 與 `main` 6J 一致 |
| 第二章怪物 | `mob_scrap_guard` | `mob_scrap_guard`（廢鐵盾衛） | 與 `main` 6J 一致 |
| 第二章頭目 | `mini_forge_warden` | `mini_forge_warden`（熔爐監工） | 與 `main` 6J 一致 |
| 第二章頭目 | `mini_mad_sapper` | `mini_mad_sapper`（瘋狂爆破師） | 與 `main` 6J 一致 |
| 第二章頭目 | `mini_cartmaster_body` | `mini_cartmaster`（失控礦車長，車長本體） | 礦車載具走 Blender；`mini_magma_drill` 純機械不走 Tripo |
| 第二章災主 | `boss_dvalinn_shade_body` | `boss_dvalinn_shade`（赤鐵鍛造主・德瓦林執念，軀體） | 與 `main` 6J 一致 |
| 第二章災主 | `boss_dvalinn_shade_crown_pauldrons` | `boss_dvalinn_shade`（冠盔肩甲） | 戰錘走 Blender |
| 事件怪 | `evt_greed_gnome` | `evt_greed_gnome`（逃竄金袋侏儒） | 與 `main` `data/monsters/events.json` 一致 |
| 主城 NPC | `npc_marshal` | `npc_marshal`（女武神統領・希格倫） | 與 `02-naming.md` 一致 |
| 主城 NPC | `npc_trader` | `npc_trader`（侏儒行商・布洛克） | 與 `02-naming.md` 一致 |
| 主城 NPC | `npc_smith` | `npc_smith`（符文鐵匠・辛德里） | 與 `02-naming.md` 一致 |
| 主城 NPC | `npc_skald` | `npc_skald`（吟遊史官・布拉吉） | 與 `02-naming.md` 一致 |
| 主城 NPC | `npc_beastmaster` | `npc_beastmaster`（馴獸師・艾拉） | 與 `02-naming.md` 一致 |
| 主城 NPC 伴生 | `npc_beastmaster_wolf` | `npc_beastmaster` 伴生狼（主城場景裝飾／隨行狼） | 非玩家寵物 `pet_wolf` |
| 寵物 | `pet_raven` | `pet_raven`（幼渡鴉；進化形態 `pet_storm_raven` 共用骨架／改色） | 與 `data/pets.json` 一致 |
| 寵物 | `pet_wolf` | `pet_wolf`（幼狼；進化形態 `pet_frost_fang`） | 與 `data/pets.json` 一致 |
| 寵物 | `pet_goat` | `pet_goat`（小山羊；進化形態 `pet_thunder_hoof`） | 與 `data/pets.json` 一致 |
| 寵物 | `pet_squirrel` | `pet_squirrel`（松鼠信使；進化形態 `pet_world_tree_courier`） | 與 `data/pets.json` 一致 |
| 玩家部件（素體／頭） | `body_f`、`head_f`、`body_m`、`head_m` | 部件名：`body_f`、`head_f`、`body_m`、`head_m` | 男女基礎素體與頭模 |
| 玩家部件（女法袍） | `top_robe_f`、`bottom_robe_f`、`shoes_robe_f`、`headgear_mage_hat_f` | 部件名：同資料夾名 | `headgear_mage_hat_f` 僅主倉備份 |
| 玩家部件（男法袍） | `top_robe_m`、`bottom_robe_m` | 部件名：`top_robe_m`、`bottom_robe_m` | 法袍靴共用或未分件 |
| 玩家部件（板甲） | `top_plate_m`、`bottom_plate_m`、`top_plate_f`、`bottom_plate_f`、`shoes_plate`、`headgear_plate_helm` | 部件名：同資料夾名 | 男女劍士套件 |
| 玩家部件（女髮型） | `hair_f_01`～`hair_f_08`、`hair_f_long_black` | 部件名：`hair_f_01`～`hair_f_08`、`hair_f_long_black`（舊試作長黑髮） | `hair_f_long_black` 僅主倉備份；`hair_f_02` 含 v1／v2（採用 v2） |
| 玩家部件（男髮型） | `hair_m_01`～`hair_m_08` | 部件名：`hair_m_01`～`hair_m_08` | 全 8 款到位 |

### 2.2 `recipes/` 全部 4 個子目錄（22 份配方）對應表

| 子目錄 | 配方檔名（不含 `.json`） | 對應遊戲 ID／用途 |
| --- | --- | --- |
| `recipes/characters/` | `player_f_mage`、`player_f_pilot` | 玩家女性法師組裝配方、早期女性試作組裝配方 |
| `recipes/monsters/` | `mob_draugr`、`mini_ash_colossus` | 兩邊 ID 相同（`mob_draugr`、`mini_ash_colossus`） |
| `recipes/monsters/` | `mob_charred_walker`、`mob_charred_hound`、`mob_ember_hurler`、`mob_scorched_raven`、`mob_ash_crawler` | 第一章舊 ID → `mob_charwood_walker`、`mob_cinder_hound`、`mob_ember_thrower`、`mob_raven`、`mob_mud_crawler` |
| `recipes/monsters/` | `mini_pyre_raider`、`mini_ashmist_stalker`、`mini_cinder_priest`、`boss_scorch_lord_askr` | 第一章舊 ID → `mini_pyre_ravager`、`mini_fog_stalker`、`mini_ember_priest`、`boss_esk` |
| `recipes/parts/` | `body_f`、`head_f`、`hair_f_01`、`hair_f_long_black`、`top_robe_f`、`bottom_robe_f`、`shoes_robe_f`、`headgear_mage_hat_f` | 玩家部件名（與檔名相同） |
| `recipes/scenes/` | `_sample_min` | SC-0 場景管線最小單元測試樣本（非正式地圖） |

---

## 3. Tripo 積分狀態

- 帳本路徑：`art_source/tripo_ledger.csv`（共 65 筆資料列；本輪依指示不修改帳本檔）。
- **帳本最後一筆有填實扣餘額**：第 52 筆（檔案第 53 行）`hair_f_03-gen-mv-v1`，`balance_after = 1310`。
- **尚未填 `balance_after` 的筆數**：全表共 **53 筆**（各批依慣例僅在批次末筆填實扣餘額）；**自 `1310` 之後尚未填入實扣餘額的尾端共 13 筆**（`hair_f_02-gen-mv-v2` 1 筆＋第 5 批 `evt_greed_gnome` 與 11 款髮型共 12 筆，參考點數合計 510）。
- **使用者實報目前帳號實際剩餘點數**：**920 點**（第 5 批驗收通過後於 2026-12-15 回報；合併後請補填至 `tripo_ledger.csv` 第 66 行 `hair_f_08-gen-mv-v1` 的 `balance_after`）。

---

## 4. `art-ref-inventory.md` 第 3 節 5 張待確認圖狀態

已逐張開圖目檢，**5 張外型與對應企劃書完全一致**；已依使用者同意保留 `phase7-needed-prompt-and-ref/` 原檔不動，並複製歸檔至 `D:\game_assets\ref3d\prop\`（目標路徑均已確認計數與位元組吻合）：

| 原檔名（`phase7-needed-prompt-and-ref/`） | 確認結果 | 歸檔至 `D:\game_assets\` |
| --- | --- | --- |
| `bld_simple_norse_houses_v1.jpeg` | 吻合（3 款北歐小屋三視圖，對應 `hub_gjallarhold.md` D-6） | `ref3d\prop\bld_lower_house_sheet_v1.jpeg` |
| `prop_ancient_brazier_ignited_sheet_v1.jpeg` | 吻合（熄滅／點燃石火盆對照，對應 `shared_events_loot.md` EV-1b） | `ref3d\prop\prop_ancient_brazier_ignited_v1.jpeg` |
| `prop_powder_keg_sheet_status_v1.jpeg` | 吻合（完整／引信預警／炸毀殘骸三態，對應 `map01` B-2/B-2b） | `ref3d\prop\prop_powder_keg_states_v1.jpeg` |
| `prop_sulfur_vent_sheet_status_v1.jpeg` | 吻合（休眠／岩縫發光／塌陷暗坑三態，對應 `map01` B-1/B-1b） | `ref3d\prop\prop_sulfur_vent_states_v1.jpeg` |
| `prop_wall_segment_sheet.jpeg` | 吻合（城牆／哨塔／大石階／矮護牆三視圖，對應 `hub_gjallarhold.md` D-6） | `ref3d\prop\kit_hub_wall_sheet_v1.jpeg` |

---

## 5. 被忽略原始檔複製清點表與 `EG_ART_SOURCE` 驗證

### 5.1 複製與驗證清點表（均使用 `robocopy /E`，未移動、未刪除原檔）

> 註：依使用者指示，除主倉庫與 `phase07-tripo` 外，一併納入 `.claude/worktrees/phase07-scene/art_source/` 與 `.claude/worktrees/phase07-pilot/assets/models/review/` 獨有原始檔，以及主倉庫 `art_source/_pipeline_work/` 與 `art_source/monsters/`，確保日後刪除舊 worktree 不遺失任何資產。

| 來源被忽略／未進版控項目 | 大小 | 檔案數 | 複製目的地（`D:\game_assets\`） | 驗證結果 |
| --- | --- | --- | --- | --- |
| `main/art_source/tripo_raw/` ＋ `phase07-tripo` 衝突檔（見註 1） | 7,160.99 MB | 1,800 | `tripo_raw\` | 檔數／大小完全一致；3 件 SHA-256＋衝突檔抽檢 PASS |
| `main/art_source/_pipeline_work/` | 5,224.58 MB | 680 | `_pipeline_work\` | 檔數／大小完全一致 |
| `main/art_source/downloads/` | 1,523.07 MB | 289 | `downloads\` | 檔數／大小完全一致；SHA-256 抽檢 PASS |
| `main/art_source/ref3d/`（95）＋ `phase07-scene/art_source/ref3d/`（補 50，33 重複全同）＋ 5 張待確認圖 | 271.20 MB | 150 | `ref3d\` | 檔數／大小完全一致；SHA-256 抽檢 PASS |
| `main/_reference/` | 221.29 MB | 42 | `_reference\` | 檔數／大小完全一致 |
| `main/art_source/mixamo/` | 208.07 MB | 330 | `mixamo\` | 檔數／大小完全一致；SHA-256 抽檢 PASS |
| `phase07-pilot/assets/models/review/` | 93.10 MB | 307 | `review\` | 檔數／大小完全一致；SHA-256 抽檢 PASS |
| `phase07-scene/art_source/vfx/` | 60.71 MB | 26 | `vfx\` | 檔數／大小完全一致；SHA-256 抽檢 PASS |
| `main/art_source/mockups/`（25）＋ `phase07-scene/art_source/mockups/`（補 `ui_mockup_levelup_v3.jpg`） | 57.40 MB | 26 | `mockups\` | 檔數／大小完全一致；SHA-256 抽檢 PASS |
| `phase07-scene/art_source/concept/` | 56.83 MB | 18 | `concept\` | 檔數／大小完全一致；SHA-256 抽檢 PASS |
| `main/art_source/icons_raw/`（1）＋ `phase07-scene/art_source/icons_raw/`（23） | 53.81 MB | 24 | `icons_raw\` | 檔數／大小完全一致 |
| `main/art_source/audio/` | 43.62 MB | 13 | `audio\` | 檔數／大小完全一致；SHA-256 抽檢 PASS |
| `phase07-scene/art_source/ui_raw/` | 22.17 MB | 12 | `ui_raw\` | 檔數／大小完全一致 |
| `main/art_source/monsters/` | 4.23 MB | 2 | `monsters\` | 檔數／大小完全一致 |
| **本次複製合計** | **14.65 GB** | **3,719** | `D:\game_assets\` | **14/14 子目錄全吻合，12/12 SHA-256 PASS** |
| （既有保留）`D:\game_assets\sonniss\` | 6.45 GB | 5 | `sonniss\`（未動） | 原樣保留，合計 `D:\game_assets` 共 **3,724 檔、21.10 GB** |
| （略過不複製）各處 `.godot/`、`.artifacts/`、`__pycache__/`、`zh_TW.zh_TW.translation`、主倉舊 `art_source/tripo_ledger.csv`（0.7 KB） | — | — | 不複製 | 依規則排除 |

- **註 1（同名不同內容保留）**：`art_source/tripo_raw/head_f/v1_free_single/request.json` 在主倉庫與 `phase07-tripo` 內容不同，兩份均保留：主倉版於 `D:\game_assets\tripo_raw\head_f\v1_free_single\request.json`，worktree 版另存為 `request_from_wt.json`（SHA-256 驗證 PASS）。

### 5.2 `EG_ART_SOURCE` 與 `tools/pipeline` dry-run 結果

- 已執行 `setx EG_ART_SOURCE D:\game_assets`，以 `[Environment]::GetEnvironmentVariable('EG_ART_SOURCE','User')` 確認值為 `D:\game_assets`（`D:\game_assets` 亦已由使用者授予 `msi\steven` 修改權限；注意已開啟中的舊殼層需重開終端機才會繼承新環境變數）。
- 以 `EG_ART_SOURCE=D:\game_assets`（不傳 `--art-source`）實測 `python -B tools/pipeline/run.py <recipe> --dry-run`：
  - **通過（9 份）**：`recipes/characters/player_f_pilot.json` 與全部 8 份 `recipes/parts/*.json` 均顯示 `[pipeline] art_source=D:/game_assets`、`[acquire] READY`、`EXIT=0`。
  - **缺尚未生成素材（1 份）**：`recipes/characters/player_f_mage.json` 顯示 `NEED_USER_ACQUIRE(missing=1, est_credits=20)`（缺尚未生成的 `tripo_raw/anim_mage_attack_r/v1/model.glb`，屬既有狀況）。
  - **既有工具 schema 不相容（11 份）**：全部 11 份 `recipes/monsters/*.json` 在 `tools/pipeline/run.py:375` 拋出 `KeyError: 'rig_id'`（怪物 recipe 的 `skeleton` 僅含 `type`，`shared_rig_id` 位於 `profile`）；本輪依規則不改工具程式，留待合併後處理。
  - **非本工具對象（1 份）**：`recipes/scenes/_sample_min.json` 為 schema 1.0，給 `tools/scene/` 使用，不走 `tools/pipeline/run.py`。

---

## 6. 合併衝突預警與注意事項

1. **兩邊皆改動的 16 個檔案**（以 `merge-base(main, phase07-tripo) = ef524604` 實測）：
   - 引擎／戰鬥與測試（6 個）：`autotest/stress_600.gd`、`game/arena/arena.gd`、`game/enemies/boss_controller.gd`、`game/enemies/enemy_manager.gd`、`game/enemies/enemy_view.gd`、`game/enemies/monster_cast.gd`。
   - 文件與規格（10 個）：`CLAUDE.md`、`docs/STATUS.md`、`docs/backlog-v1.1.md`、`docs/design/01-spec.md`、`docs/design/05-art-direction.md`、`docs/design/06-acceptance.md`、`docs/design/08-asset-pipeline.md`、`docs/plans/00-master-plan.md`、`docs/plans/phase-06b-balance-engine.md`、`docs/plans/phase-07-art-3d.md`。
2. **`phase07-scene` 未推的 1 個 commit**：`origin/phase07-scene` 停在 `aa44c6a`，本機 `phase07-scene` 在 `a5325d7`；因 `a5325d7` 已是 `origin/phase07-tripo` 的祖先，合併 `origin/phase07-tripo` 即可完整納入，但開工檢查若執行 `git merge-base --is-ancestor origin/phase07-scene origin/phase07-tripo` 也會成立（若未來要對 `phase07-scene` 打 tag 請以本機 `a5325d7` 為準）。
3. **第一章怪物 ID 切換**：`recipes/monsters/*.json` 與 `D:\game_assets\tripo_raw\` 的 9 隻舊 ID（詳見第 2 節）需對齊 `main` 6J ID；其中 `mob_draugr` 的來源指到 `tripo_raw/_test_draugr_free_20261128/model_meshopt.glb`，改名或整理時留意不要斷鏈。另外 `tools/gates/retired_ids.txt` 目前只列 6L～6O 技能／神祇／事件參數，**尚未列第一章舊怪物 ID**。
4. **`art_source/prompts/` 與禁用名稱**：本輪已更新 `00_資產製作分類總表.md`、`icons_items_gods.md`、`map01_ashen_marches.md`、`vfx_textures.md` 共 4 份（並改寫 `00` 第 11 行說明文字避開誤觸詞），4 份均已檢驗無 BOM 且 `forbidden_names.txt` 0 命中；`shared_events_loot.md` 保留 12-14 EV-6 版本。
5. **`.gitignore` 與 `tripo_raw` 檢查**：`art_source/vfx/inbox/`、`art_source/vfx/video/` 已在 `.gitignore`；`git ls-files art_source/tripo_raw` 僅有 58 份 `request.json`，無任何大型二進位檔進 git。合併時請留意主倉未進版控的 `art_source/_pipeline_work/`、`art_source/monsters/`、`phase7-needed-prompt-and-ref*` 尚未納入 `.gitignore`。
6. **`docs/handoff/agy/props.md`**：本分支不存在此檔（本輪未進行 Blender 物件生產，無需額外登記至 `LICENSES.csv`）。
