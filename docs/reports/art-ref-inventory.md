# 美術提示詞規劃書與參考圖歸檔清點報告

> 歸檔日期：2026-12-14｜工作分支：`phase07-scene`（方案 A：圖片與影片皆複製至 `phase07-scene/art_source/`，不動 `main`、不刪來源資料夾與既有檔）。
> 來源資料夾：`phase7-needed-prompt-and-ref/`（15 份 md＋161 個媒體檔），外加特例 `art_source/ref3d/scenes/map_ashen_marches/map_ashen_marches.jpeg`。

> **2026-12-16 現況**：本檔是歸檔當時的清點紀錄，檔名與 ID 保留原樣。
> - 清單裡寫 `art_source/<子資料夾>/…` 的圖、影片、音檔，都在 `%EG_ART_SOURCE%\<子資料夾>\…`（`D:\game_assets`）；專案的 `art_source/` 只留文字紀錄。
> - 第 3 節待確認的 5 張已照建議目的地放進 `%EG_ART_SOURCE%\ref3d\prop\`。
> - 來源資料夾 `phase7-needed-prompt-and-ref*/` 已刪：內容都在 `%EG_ART_SOURCE%`，每個檔保留在哪見 `%EG_ART_SOURCE%\_manifests\2026-12-16_phase07_merge\deleted_from_project.tsv`。
> - 第 6 節第一章 9 隻怪的舊美術 ID 已全部改成遊戲 ID（`docs/reports/phase07-merge.md`）。
> - 第 9 節的搬移指令作廢：兩條分支已併回 `main`，路徑也已對齊。

## 總覽摘要

- **已歸檔提示詞規劃書**：**15 份**（均為原字複製；舊 `art_source/prompts/monsters/map01_ashen_marches.md` 僅於第 1 行新增引用）。
- **已歸檔參考圖／影片**：**156 件**（來源精確對上 118 件＋ID 吻合補 `_v1`/`_sheet_v1` 後綴 37 件＋第一章手繪地圖特例 1 件；其中 2 件與 `main` 既有 `_v1.jpg` 內容不同，依決策改存 `_v2.jpeg` 並以本次為現行採納版）。
- **待確認（先未搬）**：**5 張**（均已實際開圖檢視並給出建議目的地，見第 3 節）。
- **來源未用上**：**1 件**（同 SHA 重複副檔名，見第 4 節）。
- **預期清單清點統計（合計 313 筆，依 15 份 md 計列）**：已放 **156**、本來就有（於 `main` 共用 `art_source/`）**21**、來源有疑似圖待確認 **4**、缺 **123**、遊戲成品本次不做 **9**。

## 1. 第 1 步歸檔的提示詞規劃書（15 份＋1 份舊檔加引用）

| 原檔名 | 歸檔路徑 | 狀態 | 檔案大小（Bytes） |
| --- | --- | --- | --- |
| `00_資產製作分類總表.md` | `art_source/prompts/00_資產製作分類總表.md` | 已放 | 20,820 |
| `map01_ashen_marches.md` | `art_source/prompts/maps/map01_ashen_marches.md` | 已放 | 89,294 |
| `map02_nidavellir_deeps.md` | `art_source/prompts/maps/map02_nidavellir_deeps.md` | 已放 | 121,521 |
| `hub_gjallarhold.md` | `art_source/prompts/hub/hub_gjallarhold.md` | 已放 | 41,353 |
| `hub_npcs.md` | `art_source/prompts/hub/hub_npcs.md` | 已放 | 36,505 |
| `player_samples.md` | `art_source/prompts/characters/player_samples.md` | 已放 | 111,324 |
| `pets.md` | `art_source/prompts/characters/pets.md` | 已放 | 14,628 |
| `shared_events_loot.md` | `art_source/prompts/shared/shared_events_loot.md` | 已放 | 34,659 |
| `cards_map01_02.md` | `art_source/prompts/cards/cards_map01_02.md` | 已放 | 43,634 |
| `icons_items_gods.md` | `art_source/prompts/icons/icons_items_gods.md` | 已放 | 106,600 |
| `ui_theme_parts.md` | `art_source/prompts/ui/ui_theme_parts.md` | 已放 | 23,619 |
| `title_loading_screens.md` | `art_source/prompts/ui/title_loading_screens.md` | 已放 | 21,072 |
| `music_bgm.md` | `art_source/prompts/audio/music_bgm.md` | 已放 | 19,149 |
| `vfx_pipeline_plan.md` | `art_source/prompts/vfx/vfx_pipeline_plan.md` | 已放 | 31,678 |
| `vfx_textures.md` | `art_source/prompts/vfx/vfx_textures.md` | 已放 | 60,286 |
| `map01_ashen_marches.md`（既有舊檔） | `art_source/prompts/monsters/map01_ashen_marches.md` | 保留原檔，僅於第 1 行加新版引用 | — |

## 2. 預期檔案清單（依 md 分節）

> 註：「本來就有」表示該檔已存在於主目錄共用 `art_source/`（`phase07-scene` 因 `.gitignore` 不含該舊檔）；合併回 `main` 後由同步指令整併。標註 `【備案／改樣本／Blender】` 的條目實際上不一定要生圖，詳見各 md 標題標籤。

### `00_資產製作分類總表.md`（`art_source/prompts/00_資產製作分類總表.md`，預期 0 筆）

（本檔為跨檔製作分類總表，無獨立資產存放路徑。）

### `map01_ashen_marches.md`（`art_source/prompts/maps/map01_ashen_marches.md`，預期 43 筆）

| 預期路徑 | 來自哪份 md | 狀態 | 備註 |
| --- | --- | --- | --- |
| `art_source/concept/maps/map_ashen_marches_map_v1.png` | `map01_ashen_marches.md` | 已放 | 實際檔 `art_source/concept/maps/map_ashen_marches_map_v1.jpeg`（原檔保留不動，複製為 v1 歸檔） |
| `art_source/concept/maps/ashen_scene_01_village_v1.png` | `map01_ashen_marches.md` | 已放 | 實際檔 `art_source/concept/maps/ashen_scene_01_village_v1.jpeg` |
| `art_source/concept/maps/ashen_scene_02_wheatfield_v1.png` | `map01_ashen_marches.md` | 已放 | 實際檔 `art_source/concept/maps/ashen_scene_02_wheatfield_v1.jpeg` |
| `art_source/concept/maps/ashen_scene_03_crossroads_v1.png` | `map01_ashen_marches.md` | 已放 | 實際檔 `art_source/concept/maps/ashen_scene_03_crossroads_v1.jpeg` |
| `art_source/concept/maps/ashen_scene_04_streamwood_v1.png` | `map01_ashen_marches.md` | 已放 | 實際檔 `art_source/concept/maps/ashen_scene_04_streamwood_v1.jpeg` |
| `art_source/concept/maps/ashen_scene_05_barrows_v1.png` | `map01_ashen_marches.md` | 已放 | 實際檔 `art_source/concept/maps/ashen_scene_05_barrows_v1.jpeg` |
| `art_source/concept/maps/ashen_scene_06_ashpools_v1.png` | `map01_ashen_marches.md` | 已放 | 實際檔 `art_source/concept/maps/ashen_scene_06_ashpools_v1.jpeg` |
| `art_source/concept/maps/ashen_scene_07_brazier_v1.png` | `map01_ashen_marches.md` | 已放 | 實際檔 `art_source/concept/maps/ashen_scene_07_brazier_v1.jpeg` |
| `art_source/concept/maps/ashen_scene_08_forestpath_v1.png` | `map01_ashen_marches.md` | 已放 | 實際檔 `art_source/concept/maps/ashen_scene_08_forestpath_v1.jpeg` |
| `art_source/ref3d/prop/prop_sulfur_vent_sheet_v1.png` | `map01_ashen_marches.md` | 已放 | 實際檔 `art_source/ref3d/prop/prop_sulfur_vent_sheet_v1.jpeg` |
| `art_source/ref3d/prop/prop_sulfur_vent_states_v1.png` | `map01_ashen_marches.md` | 缺（來源有疑似圖，見第 3 節待確認） | 來源：`prop_sulfur_vent_sheet_status_v1.jpeg` |
| `art_source/ref3d/prop/prop_powder_keg_sheet_v1.png` | `map01_ashen_marches.md` | 已放 | 實際檔 `art_source/ref3d/prop/prop_powder_keg_sheet_v1.jpeg` |
| `art_source/ref3d/prop/prop_powder_keg_states_v1.png` | `map01_ashen_marches.md` | 缺（來源有疑似圖，見第 3 節待確認） | 來源：`prop_powder_keg_sheet_status_v1.jpeg` |
| `art_source/ref3d/prop/prop_ashen_breakables_sheet_v1.png` | `map01_ashen_marches.md` | 已放 | 實際檔 `art_source/ref3d/prop/prop_ashen_breakables_sheet_v1.jpeg` |
| `art_source/ref3d/prop/kit_farm_ruin_sheet_v1.png` | `map01_ashen_marches.md` | 已放 | 實際檔 `art_source/ref3d/prop/kit_farm_ruin_sheet_v1.jpeg` |
| `art_source/ref3d/prop/prop_burnt_palisade_sheet_v1.png` | `map01_ashen_marches.md` | 已放 | 實際檔 `art_source/ref3d/prop/prop_burnt_palisade_sheet_v1.jpeg` |
| `art_source/ref3d/prop/prop_stone_well_sheet_v1.png` | `map01_ashen_marches.md` | 已放 | 實際檔 `art_source/ref3d/prop/prop_stone_well_sheet_v1.jpeg` |
| `art_source/ref3d/prop/prop_ashen_village_sheet_v1.png` | `map01_ashen_marches.md` | 已放 | 實際檔 `art_source/ref3d/prop/prop_ashen_village_sheet_v1.jpeg` |
| `art_source/ref3d/prop/prop_gravestone_sheet_v1.png` | `map01_ashen_marches.md` | 已放 | 實際檔 `art_source/ref3d/prop/prop_gravestone_sheet_v1.jpeg` |
| `art_source/ref3d/prop/prop_grave_monument_sheet_v1.png` | `map01_ashen_marches.md` | 缺 |  |
| `art_source/ref3d/env/env_log_stump_sheet_v1.png` | `map01_ashen_marches.md` | 缺 |  |
| `art_source/ref3d/env/env_edge_rock_sheet_v1.png` | `map01_ashen_marches.md` | 缺 |  |
| `art_source/ref3d/env/env_boulder_sheet_v1.png` | `map01_ashen_marches.md` | 已放 | 實際檔 `art_source/ref3d/env/env_boulder_sheet_v1.jpeg` |
| `art_source/ref3d/env/decal_ash_puddle_v1.png` | `map01_ashen_marches.md` | 缺 |  |
| `art_source/ref3d/env/env_dead_pine_sheet_v1.png` | `map01_ashen_marches.md` | 缺 |  |
| `art_source/ref3d/env/env_dead_oak_sheet_v1.png` | `map01_ashen_marches.md` | 缺 |  |
| `art_source/ref3d/env/env_dead_birch_sheet_v1.png` | `map01_ashen_marches.md` | 缺 |  |
| `art_source/ref3d/mob/mob_draugr_sheet_v1.jpg` | `map01_ashen_marches.md` | 本來就有（於 main 共用 `art_source/`） | `art_source/ref3d/mob/mob_draugr_sheet_v1.jpg` |
| `art_source/ref3d/mob/mob_cinder_hound_sheet_v1.png` | `map01_ashen_marches.md` | 本來就有（於 main 共用 `art_source/`） | `art_source/ref3d/mob/mob_charred_hound_sheet_v1.jpg` |
| `art_source/ref3d/mob/mob_ember_thrower_sheet_v1.png` | `map01_ashen_marches.md` | 本來就有（於 main 共用 `art_source/`） | `art_source/ref3d/mob/mob_ember_hurler.jpg` |
| `art_source/ref3d/mob/mob_charwood_walker_sheet_v1.png` | `map01_ashen_marches.md` | 本來就有（於 main 共用 `art_source/`） | `art_source/ref3d/mob/mob_charred_walker.jpg` |
| `art_source/ref3d/mob/mob_mud_crawler_sheet_v1.png` | `map01_ashen_marches.md` | 本來就有（於 main 共用 `art_source/`） | `art_source/ref3d/mob/mob_ash_crawler.jpg` |
| `art_source/ref3d/mob/mob_raven_sheet_v1.png` | `map01_ashen_marches.md` | 本來就有（於 main 共用 `art_source/`） | `art_source/ref3d/mob/mob_scorched_raven_sheet_v1.jpg` |
| `art_source/ref3d/boss/mini_pyre_ravager_sheet_v1.png` | `map01_ashen_marches.md` | 本來就有（於 main 共用 `art_source/`） | `art_source/ref3d/boss/mini_pyre_raider.jpg` |
| `art_source/ref3d/boss/mini_pyre_ravager_axe_sheet_v1.png` | `map01_ashen_marches.md` | 缺 |  |
| `art_source/ref3d/boss/mini_fog_stalker_sheet_v1.png` | `map01_ashen_marches.md` | 本來就有（於 main 共用 `art_source/`） | `art_source/ref3d/boss/mini_ashmist_stalker.jpg` |
| `art_source/ref3d/boss/mini_fog_stalker_blade_sheet_v1.png` | `map01_ashen_marches.md` | 缺 |  |
| `art_source/ref3d/boss/mini_ash_colossus_sheet_v1.png` | `map01_ashen_marches.md` | 本來就有（於 main 共用 `art_source/`） | `art_source/ref3d/boss/mini_ash_colossus.jpg` |
| `art_source/ref3d/boss/mini_ember_priest_sheet_v1.png` | `map01_ashen_marches.md` | 本來就有（於 main 共用 `art_source/`） | `art_source/ref3d/boss/mini_cinder_priest.jpg` |
| `art_source/ref3d/boss/mini_ember_priest_staff_sheet_v1.png` | `map01_ashen_marches.md` | 缺 |  |
| `art_source/ref3d/boss/boss_esk_body_sheet_v1.png` | `map01_ashen_marches.md` | 缺 |  |
| `art_source/ref3d/boss/boss_esk_crown_pauldrons_sheet_v1.png` | `map01_ashen_marches.md` | 缺 |  |
| `art_source/ref3d/boss/boss_esk_weapon_sheet_v1.png` | `map01_ashen_marches.md` | 缺 |  |

### `map02_nidavellir_deeps.md`（`art_source/prompts/maps/map02_nidavellir_deeps.md`，預期 64 筆）

| 預期路徑 | 來自哪份 md | 狀態 | 備註 |
| --- | --- | --- | --- |
| `art_source/concept/maps/map_nidavellir_deeps_map_v1.png` | `map02_nidavellir_deeps.md` | 已放 | 實際檔 `art_source/concept/maps/map_nidavellir_deeps_map_v1.jpeg` |
| `art_source/concept/maps/deeps_scene_01_railyard_v1.png` | `map02_nidavellir_deeps.md` | 缺 |  |
| `art_source/concept/maps/deeps_scene_02_forge_v1.png` | `map02_nidavellir_deeps.md` | 缺 |  |
| `art_source/concept/maps/deeps_scene_03_stairs_v1.png` | `map02_nidavellir_deeps.md` | 缺 |  |
| `art_source/concept/maps/deeps_scene_04_crystal_v1.png` | `map02_nidavellir_deeps.md` | 缺 |  |
| `art_source/concept/maps/deeps_scene_05_vents_v1.png` | `map02_nidavellir_deeps.md` | 缺 |  |
| `art_source/concept/maps/deeps_scene_06_village_v1.png` | `map02_nidavellir_deeps.md` | 缺 |  |
| `art_source/concept/maps/deeps_scene_07_lavaflats_v1.png` | `map02_nidavellir_deeps.md` | 缺 |  |
| `art_source/concept/maps/deeps_scene_08_boss_v1.png` | `map02_nidavellir_deeps.md` | 缺 |  |
| `art_source/ref3d/prop/prop_horn_inscription_stele_sheet_v1.png` | `map02_nidavellir_deeps.md` | 缺 |  |
| `art_source/ref3d/prop/prop_horn_inscription_stele_states_v1.png` | `map02_nidavellir_deeps.md` | 缺 |  |
| `art_source/ref3d/prop/prop_abyss_ore_vein_sheet_v1.png` | `map02_nidavellir_deeps.md` | 缺 |  |
| `art_source/ref3d/prop/prop_abyss_ore_vein_states_v1.png` | `map02_nidavellir_deeps.md` | 缺 |  |
| `art_source/ref3d/prop/prop_blast_keg_cluster_sheet_v1.png` | `map02_nidavellir_deeps.md` | 缺 |  |
| `art_source/ref3d/prop/prop_blast_keg_cluster_states_v1.png` | `map02_nidavellir_deeps.md` | 缺 |  |
| `art_source/ref3d/prop/prop_magma_vent_sheet_v1.png` | `map02_nidavellir_deeps.md` | 缺 |  |
| `art_source/ref3d/prop/prop_magma_vent_states_v1.png` | `map02_nidavellir_deeps.md` | 缺 |  |
| `art_source/ref3d/prop/prop_deeps_breakables_sheet_v1.png` | `map02_nidavellir_deeps.md` | 缺 |  |
| `art_source/ref3d/prop/kit_mine_cliff_sheet_v1.png` | `map02_nidavellir_deeps.md` | 缺 |  |
| `art_source/ref3d/prop/kit_plateau_cliff_sheet_v1.png` | `map02_nidavellir_deeps.md` | 缺 |  |
| `art_source/ref3d/prop/prop_plateau_stairs_sheet_v1.png` | `map02_nidavellir_deeps.md` | 缺 |  |
| `art_source/ref3d/env/env_mine_rock_sheet_v1.png` | `map02_nidavellir_deeps.md` | 缺 |  |
| `art_source/ref3d/prop/prop_timber_shoring_frame_sheet_v1.png` | `map02_nidavellir_deeps.md` | 缺 |  |
| `art_source/ref3d/prop/prop_tunnel_mouth_sheet_v1.png` | `map02_nidavellir_deeps.md` | 缺 |  |
| `art_source/ref3d/prop/bld_giant_forge_sheet_v1.png` | `map02_nidavellir_deeps.md` | 缺 |  |
| `art_source/ref3d/prop/prop_rune_anvil_sheet_v1.png` | `map02_nidavellir_deeps.md` | 缺 |  |
| `art_source/ref3d/prop/prop_slag_heap_sheet_v1.png` | `map02_nidavellir_deeps.md` | 缺 |  |
| `art_source/ref3d/prop/kit_lavafall_sheet_v1.png` | `map02_nidavellir_deeps.md` | 缺 |  |
| `art_source/ref3d/npc/npc_old_smith_shade_sheet_v1.png` | `map02_nidavellir_deeps.md` | 缺 |  |
| `art_source/ref3d/prop/kit_rail_sheet_v1.png` | `map02_nidavellir_deeps.md` | 缺 |  |
| `art_source/ref3d/prop/prop_ghost_cart_v1.png` | `map02_nidavellir_deeps.md` | 缺 |  |
| `art_source/ref3d/prop/prop_ore_cart_sheet_v1.png` | `map02_nidavellir_deeps.md` | 缺 |  |
| `art_source/ref3d/prop/prop_rail_turntable_sheet_v1.png` | `map02_nidavellir_deeps.md` | 缺 |  |
| `art_source/ref3d/prop/prop_loading_crane_sheet_v1.png` | `map02_nidavellir_deeps.md` | 缺 |  |
| `art_source/ref3d/prop/kit_dwarf_ruin_sheet_v1.png` | `map02_nidavellir_deeps.md` | 缺 |  |
| `art_source/ref3d/prop/prop_collapsed_shed_sheet_v1.png` | `map02_nidavellir_deeps.md` | 缺 |  |
| `art_source/ref3d/prop/prop_mine_lamp_sheet_v1.png` | `map02_nidavellir_deeps.md` | 缺 |  |
| `art_source/ref3d/env/decal_slag_glow_v1.png` | `map02_nidavellir_deeps.md` | 缺 |  |
| `art_source/ref3d/env/tex_lava_pool_v1.png` | `map02_nidavellir_deeps.md` | 缺 |  |
| `art_source/ref3d/env/decal_rutted_road_v1.png` | `map02_nidavellir_deeps.md` | 缺 |  |
| `art_source/ref3d/mob/mob_dvergr_miner_sheet_v1.png` | `map02_nidavellir_deeps.md` | 缺 |  |
| `art_source/ref3d/mob/mob_dvergr_miner_pick_sheet_v1.png` | `map02_nidavellir_deeps.md` | 缺 |  |
| `art_source/ref3d/mob/mob_slag_beetle_sheet_v1.png` | `map02_nidavellir_deeps.md` | 缺 |  |
| `art_source/ref3d/mob/mob_keg_puppet_sheet_v1.png` | `map02_nidavellir_deeps.md` | 缺 |  |
| `art_source/ref3d/mob/mob_chain_catcher_sheet_a_v1.png` | `map02_nidavellir_deeps.md` | 缺 |  |
| `art_source/ref3d/mob/mob_chain_catcher_sheet_b_v1.png` | `map02_nidavellir_deeps.md` | 缺 |  |
| `art_source/ref3d/mob/mob_magma_spitter_sheet_v1.png` | `map02_nidavellir_deeps.md` | 缺 |  |
| `art_source/ref3d/mob/mob_scrap_guard_sheet_a_v1.png` | `map02_nidavellir_deeps.md` | 缺 |  |
| `art_source/ref3d/mob/mob_scrap_guard_sheet_b_v1.png` | `map02_nidavellir_deeps.md` | 缺 |  |
| `art_source/ref3d/boss/mini_forge_warden_sheet_v1.png` | `map02_nidavellir_deeps.md` | 缺 |  |
| `art_source/ref3d/boss/mini_forge_warden_hammer_sheet_v1.png` | `map02_nidavellir_deeps.md` | 缺 |  |
| `art_source/ref3d/boss/mini_forge_warden_hammer_hook_sheet_v1.png` | `map02_nidavellir_deeps.md` | 缺 |  |
| `art_source/ref3d/boss/mini_mad_sapper_sheet_a_v1.png` | `map02_nidavellir_deeps.md` | 缺 |  |
| `art_source/ref3d/boss/mini_mad_sapper_sheet_b_v1.png` | `map02_nidavellir_deeps.md` | 缺 |  |
| `art_source/ref3d/boss/mini_magma_drill_chassis_sheet_v1.png` | `map02_nidavellir_deeps.md` | 缺 |  |
| `art_source/ref3d/boss/mini_magma_drill_chassis_drill_sheet_v1.png` | `map02_nidavellir_deeps.md` | 缺 |  |
| `art_source/ref3d/boss/mini_forge_warden_hook_sheet_v1.png` | `map02_nidavellir_deeps.md` | 缺 |  |
| `art_source/ref3d/boss/mini_magma_drill_drill_sheet_v1.png` | `map02_nidavellir_deeps.md` | 缺 |  |
| `art_source/ref3d/boss/mini_cartmaster_cart_sheet_v1.png` | `map02_nidavellir_deeps.md` | 缺 |  |
| `art_source/ref3d/boss/mini_cartmaster_body_sheet_v1.png` | `map02_nidavellir_deeps.md` | 缺 |  |
| `art_source/ref3d/boss/mini_cartmaster_props_sheet_v1.png` | `map02_nidavellir_deeps.md` | 缺 |  |
| `art_source/ref3d/boss/boss_dvalinn_shade_body_sheet_v1.png` | `map02_nidavellir_deeps.md` | 缺 |  |
| `art_source/ref3d/boss/boss_dvalinn_shade_crown_pauldrons_sheet_v1.png` | `map02_nidavellir_deeps.md` | 缺 |  |
| `art_source/ref3d/boss/boss_dvalinn_shade_hammer_sheet_v1.png` | `map02_nidavellir_deeps.md` | 缺 |  |

### `hub_gjallarhold.md`（`art_source/prompts/hub/hub_gjallarhold.md`，預期 20 筆）

| 預期路徑 | 來自哪份 md | 狀態 | 備註 |
| --- | --- | --- | --- |
| `art_source/concept/hub/hub_gjallarhold_plaza_v1.png` | `hub_gjallarhold.md` | 已放 | 實際檔 `art_source/concept/hub/hub_gjallarhold_plaza_v1.jpeg` |
| `art_source/concept/hub/hub_gjallarhold_aerial_v1.png` | `hub_gjallarhold.md` | 已放 | 實際檔 `art_source/concept/hub/hub_gjallarhold_aerial_v1.jpeg` |
| `art_source/concept/hub/hub_gjallarhold_map_v1.png` | `hub_gjallarhold.md` | 已放 | 實際檔 `art_source/concept/hub/hub_gjallarhold_map_v1.jpeg` |
| `art_source/ref3d/prop/bld_oath_hall_sheet_v1.png` | `hub_gjallarhold.md` | 已放 | 實際檔 `art_source/ref3d/prop/bld_oath_hall_sheet_v1.jpeg`（依 md 補齊後綴（原檔名 `bld_oath_hall.jpeg`）） |
| `art_source/ref3d/prop/bld_oath_hall_top_v1.png` | `hub_gjallarhold.md` | 已放 | 實際檔 `art_source/ref3d/prop/bld_oath_hall_top_v1.jpeg` |
| `art_source/ref3d/prop/bld_flank_hall_sheet_v1.png` | `hub_gjallarhold.md` | 已放 | 實際檔 `art_source/ref3d/prop/bld_flank_hall_sheet_v1.jpeg`（依 md 補齊後綴（原檔名 `bld_flank_hall.jpeg`）） |
| `art_source/ref3d/prop/bld_flank_hall_top_v1.png` | `hub_gjallarhold.md` | 已放 | 實際檔 `art_source/ref3d/prop/bld_flank_hall_top_v1.jpeg` |
| `art_source/ref3d/prop/bld_colonnade_sheet_v1.png` | `hub_gjallarhold.md` | 已放 | 實際檔 `art_source/ref3d/prop/bld_colonnade_sheet_v1.jpeg`（依 md 補齊後綴（原檔名 `bld_colonnade.jpeg`）） |
| `art_source/ref3d/prop/bld_longhouse_sheet_v1.png` | `hub_gjallarhold.md` | 已放 | 實際檔 `art_source/ref3d/prop/bld_longhouse_sheet_v1.jpeg`（依 md 補齊後綴（原檔名 `bld_longhouse.jpeg`）） |
| `art_source/ref3d/prop/bld_longhouse_top_v1.png` | `hub_gjallarhold.md` | 已放 | 實際檔 `art_source/ref3d/prop/bld_longhouse_top_v1.jpeg` |
| `art_source/ref3d/prop/bld_wall_hut_sheet_v1.png` | `hub_gjallarhold.md` | 已放 | 實際檔 `art_source/ref3d/prop/bld_wall_hut_sheet_v1.jpeg` |
| `art_source/ref3d/prop/kit_hub_wall_sheet_v1.png` | `hub_gjallarhold.md` | 缺（來源有疑似圖，見第 3 節待確認） | 來源：`prop_wall_segment_sheet.jpeg` |
| `art_source/ref3d/prop/bld_lower_house_sheet_v1.png` | `hub_gjallarhold.md` | 缺（來源有疑似圖，見第 3 節待確認） | 來源：`bld_simple_norse_houses_v1.jpeg` |
| `art_source/ref3d/prop/prop_horn_monument_sheet_v1.png` | `hub_gjallarhold.md` | 已放 | 實際檔 `art_source/ref3d/prop/prop_horn_monument_sheet_v2.jpeg`（與 main 既有 `_v1.jpg` 內容不同，不覆蓋舊檔改存 `_v2`（以本次 `_v2` 為現行採納版；原目標 `art_source/ref3d/prop/prop_horn_monument_sheet_v1.jpeg`）） |
| `art_source/ref3d/prop/prop_hub_statue_sheet_v1.png` | `hub_gjallarhold.md` | 已放 | 實際檔 `art_source/ref3d/prop/prop_hub_statue_sheet_v1.jpeg` |
| `art_source/ref3d/prop/prop_hub_fire_sheet_v1.png` | `hub_gjallarhold.md` | 已放 | 實際檔 `art_source/ref3d/prop/prop_hub_fire_sheet_v1.jpeg` |
| `art_source/ref3d/prop/prop_beast_corner_sheet_v1.png` | `hub_gjallarhold.md` | 已放 | 實際檔 `art_source/ref3d/prop/prop_beast_corner_sheet_v1.jpeg` |
| `art_source/ref3d/prop/prop_smith_corner_sheet_v1.png` | `hub_gjallarhold.md` | 已放 | 實際檔 `art_source/ref3d/prop/prop_smith_corner_sheet_v1.jpeg` |
| `art_source/ref3d/prop/prop_hub_clutter_sheet_v1.png` | `hub_gjallarhold.md` | 已放 | 實際檔 `art_source/ref3d/prop/prop_hub_clutter_sheet_v1.jpeg` |
| `art_source/ref3d/prop/decal_rune_ring_v1.png` | `hub_gjallarhold.md` | 已放 | 實際檔 `art_source/ref3d/prop/decal_rune_ring_v1.jpeg` |

### `hub_npcs.md`（`art_source/prompts/hub/hub_npcs.md`，預期 19 筆）

| 預期路徑 | 來自哪份 md | 狀態 | 備註 |
| --- | --- | --- | --- |
| `art_source/ref3d/npc/npc_marshal_sheet_v1.png` | `hub_npcs.md` | 已放 | 實際檔 `art_source/ref3d/npc/npc_marshal_sheet_v1.jpeg`（依 md 補齊後綴（原檔名 `npc_marshal.jpeg`）） |
| `art_source/ref3d/prop/prop_marshal_helm_wings_sheet_v1.png` | `hub_npcs.md` | 已放 | 實際檔 `art_source/ref3d/prop/prop_marshal_helm_wings_sheet_v1.jpeg`（依 md 補齊後綴（原檔名 `prop_marshal_helm_wings.jpeg`）） |
| `art_source/ref3d/prop/prop_marshal_spear_sheet_v1.png` | `hub_npcs.md` | 已放 | 實際檔 `art_source/ref3d/prop/prop_marshal_spear_sheet_v1.jpeg`（依 md 補齊後綴（原檔名 `prop_marshal_spear.jpeg`）） |
| `art_source/ref3d/prop/prop_marshal_war_table_sheet_v1.png` | `hub_npcs.md` | 已放 | 實際檔 `art_source/ref3d/prop/prop_marshal_war_table_sheet_v1.jpeg`（依 md 補齊後綴（原檔名 `prop_marshal_war_table.jpeg`）） |
| `art_source/ref3d/npc/npc_trader_sheet_v1.png` | `hub_npcs.md` | 已放 | 實際檔 `art_source/ref3d/npc/npc_trader_sheet_v1.jpeg`（依 md 補齊後綴（原檔名 `npc_trader.jpeg`）） |
| `art_source/ref3d/prop/prop_trader_cart_sheet_a_v1.png` | `hub_npcs.md` | 已放 | 實際檔 `art_source/ref3d/prop/prop_trader_cart_sheet_a_v1.jpeg` |
| `art_source/ref3d/prop/prop_trader_cart_sheet_b_v1.png` | `hub_npcs.md` | 已放 | 實際檔 `art_source/ref3d/prop/prop_trader_cart_sheet_b_v1.jpeg` |
| `art_source/ref3d/prop/prop_trader_scale_sheet_v1.png` | `hub_npcs.md` | 已放 | 實際檔 `art_source/ref3d/prop/prop_trader_scale_sheet_v1.jpeg` |
| `art_source/ref3d/npc/npc_smith_sheet_v1.png` | `hub_npcs.md` | 已放 | 實際檔 `art_source/ref3d/npc/npc_smith_sheet_v1.jpeg` |
| `art_source/ref3d/prop/prop_smith_anvil_sheet_v1.png` | `hub_npcs.md` | 已放 | 實際檔 `art_source/ref3d/prop/prop_smith_anvil_sheet_v1.jpeg` |
| `art_source/ref3d/prop/prop_smith_hammer_sheet_v1.png` | `hub_npcs.md` | 已放 | 實際檔 `art_source/ref3d/prop/prop_smith_hammer_sheet_v1.jpeg` |
| `art_source/ref3d/prop/prop_smith_tongs_sheet_v1.png` | `hub_npcs.md` | 已放 | 實際檔 `art_source/ref3d/prop/prop_smith_tongs_sheet_v1.jpeg` |
| `art_source/ref3d/npc/npc_skald_sheet_v1.png` | `hub_npcs.md` | 已放 | 實際檔 `art_source/ref3d/npc/npc_skald_sheet_v1.jpeg` |
| `art_source/ref3d/prop/prop_skald_lyre_sheet_v1.png` | `hub_npcs.md` | 已放 | 實際檔 `art_source/ref3d/prop/prop_skald_lyre_sheet_v1.jpeg` |
| `art_source/ref3d/prop/prop_skald_lectern_sheet_v1.png` | `hub_npcs.md` | 已放 | 實際檔 `art_source/ref3d/prop/prop_skald_lectern_sheet_v1.jpeg` |
| `art_source/ref3d/prop/prop_skald_lyre_broken_sheet_v1.png` | `hub_npcs.md` | 已放 | 實際檔 `art_source/ref3d/prop/prop_skald_lyre_broken_sheet_v1.jpeg` |
| `art_source/ref3d/npc/npc_beastmaster_sheet_a_v1.png` | `hub_npcs.md` | 已放 | 實際檔 `art_source/ref3d/npc/npc_beastmaster_sheet_a_v1.jpeg` |
| `art_source/ref3d/npc/npc_beastmaster_sheet_b_v1.png` | `hub_npcs.md` | 已放 | 實際檔 `art_source/ref3d/npc/npc_beastmaster_sheet_b_v1.jpeg` |
| `art_source/ref3d/npc/npc_beastmaster_wolf_sheet_v1.png` | `hub_npcs.md` | 已放 | 實際檔 `art_source/ref3d/npc/npc_beastmaster_wolf_sheet_v1.jpeg` |

### `player_samples.md`（`art_source/prompts/characters/player_samples.md`，預期 39 筆）

| 預期路徑 | 來自哪份 md | 狀態 | 備註 |
| --- | --- | --- | --- |
| `art_source/ref3d/player/body_f_sheet_v2.jpg` | `player_samples.md` | 已放 | 實際檔 `art_source/ref3d/player/body_f_sheet_v2.jpg`（與 main 既有 `art_source/ref3d/player/body_f_sheet_v2.jpg` SHA 相同） |
| `art_source/ref3d/player/head_f_sheet_v1.jpg` | `player_samples.md` | 已放 | 實際檔 `art_source/ref3d/player/head_f_sheet_v1.jpg`（與 main 既有 `art_source/ref3d/player/head_f_sheet_v1.jpg` SHA 相同） |
| `art_source/ref3d/player/hair_f_01_sheet_v2.jpg` | `player_samples.md` | 本來就有（於 main 共用 `art_source/`） | `art_source/ref3d/player/hair_f_01_sheet_v2.jpg` |
| `art_source/ref3d/player/hair_f_long_black_sheet_v1.jpg` | `player_samples.md` | 本來就有（於 main 共用 `art_source/`） | `art_source/ref3d/player/hair_f_long_black_sheet_v1.jpg` |
| `art_source/ref3d/player/top_robe_f_sheet_v1.jpg` | `player_samples.md` | 本來就有（於 main 共用 `art_source/`） | `art_source/ref3d/player/top_robe_f_sheet_v1.jpg` |
| `art_source/ref3d/player/bottom_robe_f_sheet_v1.jpg` | `player_samples.md` | 本來就有（於 main 共用 `art_source/`） | `art_source/ref3d/player/bottom_robe_f_sheet_v1.jpg` |
| `art_source/ref3d/player/shoes_robe_f_sheet_v1.jpg` | `player_samples.md` | 本來就有（於 main 共用 `art_source/`） | `art_source/ref3d/player/shoes_robe_f_sheet_v1.jpg` |
| `art_source/ref3d/player/headgear_mage_hat_f_sheet_v1.jpg` | `player_samples.md` | 本來就有（於 main 共用 `art_source/`） | `art_source/ref3d/player/headgear_mage_hat_f_sheet_v1.jpg` |
| `art_source/ref3d/player/body_m_sheet_v1.png` | `player_samples.md` | 已放 | 實際檔 `art_source/ref3d/player/body_m_sheet_v1.jpeg` |
| `art_source/ref3d/player/head_m_sheet_v1.png` | `player_samples.md` | 已放 | 實際檔 `art_source/ref3d/player/head_m_sheet_v1.jpeg` |
| `art_source/ref3d/player/top_plate_m_sheet_v1.png` | `player_samples.md` | 已放 | 實際檔 `art_source/ref3d/player/top_plate_m_sheet_v1.jpeg`（依 md 補齊後綴（原檔名 `top_plate_m.jpeg`）） |
| `art_source/ref3d/player/bottom_plate_m_sheet_v1.png` | `player_samples.md` | 已放 | 實際檔 `art_source/ref3d/player/bottom_plate_m_sheet_v1.jpeg`（依 md 補齊後綴（原檔名 `bottom_plate_m.jpeg`）） |
| `art_source/ref3d/player/shoes_plate_sheet_v1.png` | `player_samples.md` | 已放 | 實際檔 `art_source/ref3d/player/shoes_plate_sheet_v1.jpeg`（依 md 補齊後綴（原檔名 `shoes_plate.jpeg`）） |
| `art_source/ref3d/player/headgear_plate_helm_sheet_v1.png` | `player_samples.md` | 已放 | 實際檔 `art_source/ref3d/player/headgear_plate_helm_sheet_v1.jpeg`（依 md 補齊後綴（原檔名 `headgear_plate_helm.jpeg`）） |
| `art_source/ref3d/player/top_plate_f_sheet_v1.png` | `player_samples.md` | 已放 | 實際檔 `art_source/ref3d/player/top_plate_f_sheet_v1.jpeg`（依 md 補齊後綴（原檔名 `top_plate_f.jpeg`）） |
| `art_source/ref3d/player/bottom_plate_f_sheet_v1.png` | `player_samples.md` | 已放 | 實際檔 `art_source/ref3d/player/bottom_plate_f_sheet_v1.jpeg`（依 md 補齊後綴（原檔名 `bottom_plate_f.jpeg`）） |
| `art_source/ref3d/player/top_robe_m_sheet_v1.png` | `player_samples.md` | 已放 | 實際檔 `art_source/ref3d/player/top_robe_m_sheet_v1.jpeg`（依 md 補齊後綴（原檔名 `top_robe_m.jpeg`）） |
| `art_source/ref3d/player/bottom_robe_m_sheet_v1.png` | `player_samples.md` | 已放 | 實際檔 `art_source/ref3d/player/bottom_robe_m_sheet_v1.jpeg`（依 md 補齊後綴（原檔名 `bottom_robe_m.jpeg`）） |
| `art_source/ref3d/player/hair_m_01_sheet_v1.png` | `player_samples.md` | 已放 | 實際檔 `art_source/ref3d/player/hair_m_01_sheet_v1.jpeg` |
| `art_source/ref3d/player/hair_m_02_sheet_v1.png` | `player_samples.md` | 已放 | 實際檔 `art_source/ref3d/player/hair_m_02_sheet_v1.jpeg` |
| `art_source/ref3d/player/hair_m_03_sheet_v1.png` | `player_samples.md` | 缺 |  |
| `art_source/ref3d/player/hair_m_04_sheet_v1.png` | `player_samples.md` | 缺 |  |
| `art_source/ref3d/player/hair_m_05_sheet_v1.png` | `player_samples.md` | 缺 |  |
| `art_source/ref3d/player/hair_m_06_sheet_v1.png` | `player_samples.md` | 缺 |  |
| `art_source/ref3d/player/hair_m_07_sheet_v1.png` | `player_samples.md` | 缺 |  |
| `art_source/ref3d/player/hair_m_08_sheet_v1.png` | `player_samples.md` | 缺 |  |
| `art_source/ref3d/player/hair_f_02_sheet_v1.png` | `player_samples.md` | 已放 | 實際檔 `art_source/ref3d/player/hair_f_02_sheet_v1.jpeg` |
| `art_source/ref3d/player/hair_f_03_sheet_v1.png` | `player_samples.md` | 本來就有（於 main 共用 `art_source/`） | `art_source/ref3d/player/hair_f_03_sheet_v1.jpg` |
| `art_source/ref3d/player/hair_f_04_sheet_v1.png` | `player_samples.md` | 缺 |  |
| `art_source/ref3d/player/hair_f_05_sheet_v1.png` | `player_samples.md` | 缺 |  |
| `art_source/ref3d/player/hair_f_06_sheet_v1.png` | `player_samples.md` | 缺 |  |
| `art_source/ref3d/player/hair_f_07_sheet_v1.png` | `player_samples.md` | 缺 |  |
| `art_source/ref3d/player/hair_f_08_sheet_v1.png` | `player_samples.md` | 缺 |  |
| `art_source/ref3d/player/full_plate_m_sheet_v1.png` | `player_samples.md` | 缺 |  |
| `art_source/ref3d/player/full_plate_f_sheet_v1.png` | `player_samples.md` | 已放 | 實際檔 `art_source/ref3d/player/full_plate_f_sheet_v1.jpeg`（依 md 補齊後綴（原檔名 `full_plate_f.jpeg`）） |
| `art_source/ref3d/player/full_robe_m_sheet_v1.png` | `player_samples.md` | 已放 | 實際檔 `art_source/ref3d/player/full_robe_m_sheet_v1.jpeg`（依 md 補齊後綴（原檔名 `full_robe_m.jpeg`）） |
| `art_source/ref3d/player/full_robe_f_sheet_v1.png` | `player_samples.md` | 已放 | 實際檔 `art_source/ref3d/player/full_robe_f_sheet_v1.jpeg`（依 md 補齊後綴（原檔名 `full_robe_f.jpeg`）） |
| `art_source/ref3d/weapon/weapon_oak_staff_sheet_v1.png` | `player_samples.md` | 缺 |  |
| `art_source/ref3d/weapon/shield_kite_sheet_v1.png` | `player_samples.md` | 缺 |  |

### `pets.md`（`art_source/prompts/characters/pets.md`，預期 8 筆）

| 預期路徑 | 來自哪份 md | 狀態 | 備註 |
| --- | --- | --- | --- |
| `art_source/ref3d/pet/pet_raven_sheet_v1.png` | `pets.md` | 已放 | 實際檔 `art_source/ref3d/pet/pet_raven_sheet_v1.jpeg` |
| `art_source/ref3d/pet/pet_storm_raven_color_v1.png` | `pets.md` | 已放 | 實際檔 `art_source/ref3d/pet/pet_storm_raven_color_v1.jpeg` |
| `art_source/ref3d/pet/pet_wolf_sheet_v1.png` | `pets.md` | 已放 | 實際檔 `art_source/ref3d/pet/pet_wolf_sheet_v1.jpeg` |
| `art_source/ref3d/pet/pet_frost_fang_color_v1.png` | `pets.md` | 已放 | 實際檔 `art_source/ref3d/pet/pet_frost_fang_color_v1.jpeg` |
| `art_source/ref3d/pet/pet_goat_sheet_v1.png` | `pets.md` | 已放 | 實際檔 `art_source/ref3d/pet/pet_goat_sheet_v1.jpeg` |
| `art_source/ref3d/pet/pet_thunder_hoof_color_v1.png` | `pets.md` | 已放 | 實際檔 `art_source/ref3d/pet/pet_thunder_hoof_color_v1.jpeg` |
| `art_source/ref3d/pet/pet_squirrel_sheet_v1.png` | `pets.md` | 已放 | 實際檔 `art_source/ref3d/pet/pet_squirrel_sheet_v1.jpeg` |
| `art_source/ref3d/pet/pet_world_tree_courier_color_v1.png` | `pets.md` | 已放 | 實際檔 `art_source/ref3d/pet/pet_world_tree_courier_color_v1.jpeg` |

### `shared_events_loot.md`（`art_source/prompts/shared/shared_events_loot.md`，預期 9 筆）

| 預期路徑 | 來自哪份 md | 狀態 | 備註 |
| --- | --- | --- | --- |
| `art_source/ref3d/prop/prop_ancient_brazier_sheet_v1.png` | `shared_events_loot.md` | 已放 | 實際檔 `art_source/ref3d/prop/prop_ancient_brazier_sheet_v1.jpeg` |
| `art_source/ref3d/prop/prop_fire_crown_sheet_v1.png` | `shared_events_loot.md` | 已放 | 實際檔 `art_source/ref3d/prop/prop_fire_crown_sheet_v1.jpeg` |
| `art_source/ref3d/prop/prop_horn_beacon_sheet_v1.png` | `shared_events_loot.md` | 已放 | 實際檔 `art_source/ref3d/prop/prop_horn_beacon_sheet_v1.jpeg` |
| `art_source/ref3d/prop/prop_mimir_stele_sheet_v1.png` | `shared_events_loot.md` | 已放 | 實際檔 `art_source/ref3d/prop/prop_mimir_stele_sheet_v1.jpeg` |
| `art_source/ref3d/prop/prop_gnome_portal_sheet_v1.png` | `shared_events_loot.md` | 已放 | 實際檔 `art_source/ref3d/prop/prop_gnome_portal_sheet_v1.jpeg` |
| `art_source/ref3d/mob/evt_greed_gnome_sheet_v1.png` | `shared_events_loot.md` | 缺 |  |
| `art_source/ref3d/boss/evt_divine_enforcer_sheet_v1.png` | `shared_events_loot.md` | 缺 |  |
| `art_source/ref3d/prop/drop_gear_armor_sheet_v1.png` | `shared_events_loot.md` | 已放 | 實際檔 `art_source/ref3d/prop/drop_gear_armor_sheet_v1.jpeg` |
| `art_source/ref3d/prop/pickup_sheet_v1.png` | `shared_events_loot.md` | 已放 | 實際檔 `art_source/ref3d/prop/pickup_sheet_v1.jpeg` |

### `cards_map01_02.md`（`art_source/prompts/cards/cards_map01_02.md`，預期 22 筆）

| 預期路徑 | 來自哪份 md | 狀態 | 備註 |
| --- | --- | --- | --- |
| `art_source/cards_raw/card_mob_draugr_v1.png` | `cards_map01_02.md` | 缺 |  |
| `art_source/cards_raw/card_mob_cinder_hound_v1.png` | `cards_map01_02.md` | 缺 |  |
| `art_source/cards_raw/card_mob_ember_thrower_v1.png` | `cards_map01_02.md` | 缺 |  |
| `art_source/cards_raw/card_mob_charwood_walker_v1.png` | `cards_map01_02.md` | 缺 |  |
| `art_source/cards_raw/card_mob_mud_crawler_v1.png` | `cards_map01_02.md` | 缺 |  |
| `art_source/cards_raw/card_mob_raven_v1.png` | `cards_map01_02.md` | 缺 |  |
| `art_source/cards_raw/card_mini_pyre_ravager_v1.png` | `cards_map01_02.md` | 缺 |  |
| `art_source/cards_raw/card_mini_fog_stalker_v1.png` | `cards_map01_02.md` | 缺 |  |
| `art_source/cards_raw/card_mini_ash_colossus_v1.png` | `cards_map01_02.md` | 缺 |  |
| `art_source/cards_raw/card_mini_ember_priest_v1.png` | `cards_map01_02.md` | 缺 |  |
| `art_source/cards_raw/card_boss_esk_v1.png` | `cards_map01_02.md` | 缺 |  |
| `art_source/cards_raw/card_mob_dvergr_miner_v1.png` | `cards_map01_02.md` | 缺 |  |
| `art_source/cards_raw/card_mob_slag_beetle_v1.png` | `cards_map01_02.md` | 缺 |  |
| `art_source/cards_raw/card_mob_keg_puppet_v1.png` | `cards_map01_02.md` | 缺 |  |
| `art_source/cards_raw/card_mob_chain_catcher_v1.png` | `cards_map01_02.md` | 缺 |  |
| `art_source/cards_raw/card_mob_magma_spitter_v1.png` | `cards_map01_02.md` | 缺 |  |
| `art_source/cards_raw/card_mob_scrap_guard_v1.png` | `cards_map01_02.md` | 缺 |  |
| `art_source/cards_raw/card_mini_forge_warden_v1.png` | `cards_map01_02.md` | 缺 |  |
| `art_source/cards_raw/card_mini_mad_sapper_v1.png` | `cards_map01_02.md` | 缺 |  |
| `art_source/cards_raw/card_mini_magma_drill_v1.png` | `cards_map01_02.md` | 缺 |  |
| `art_source/cards_raw/card_mini_cartmaster_v1.png` | `cards_map01_02.md` | 缺 |  |
| `art_source/cards_raw/card_boss_dvalinn_shade_v1.png` | `cards_map01_02.md` | 缺 |  |

### `icons_items_gods.md`（`art_source/prompts/icons/icons_items_gods.md`，預期 28 筆）

| 預期路徑 | 來自哪份 md | 狀態 | 備註 |
| --- | --- | --- | --- |
| `art_source/icons_raw/skill_sw_sheet_01_v1.png` | `icons_items_gods.md` | 已放 | 實際檔 `art_source/icons_raw/skill_sw_sheet_01_v2.jpeg`（與 main 既有 `_v1.jpg` 內容不同，不覆蓋舊檔改存 `_v2`（以本次 `_v2` 為現行採納版；原目標 `art_source/icons_raw/skill_sw_sheet_01_v1.jpeg`）） |
| `art_source/icons_raw/skill_mg_sheet_01_v1.png` | `icons_items_gods.md` | 已放 | 實際檔 `art_source/icons_raw/skill_mg_sheet_01_v1.jpeg` |
| `art_source/icons_raw/skill_2nd_sheet_01_v1.png` | `icons_items_gods.md` | 缺 |  |
| `art_source/icons_raw/skill_2nd_sheet_02_v1.png` | `icons_items_gods.md` | 缺 |  |
| `art_source/icons_raw/item_sheet_01_v1.png` | `icons_items_gods.md` | 已放 | 實際檔 `art_source/icons_raw/item_sheet_01_v1.jpeg` |
| `art_source/icons_raw/item_sheet_02_v1.png` | `icons_items_gods.md` | 已放 | 實際檔 `art_source/icons_raw/item_sheet_02_v1.jpeg` |
| `art_source/icons_raw/item_sheet_03_v1.png` | `icons_items_gods.md` | 已放 | 實際檔 `art_source/icons_raw/item_sheet_03_v1.jpeg` |
| `art_source/icons_raw/god_sheet_01_v1.png` | `icons_items_gods.md` | 已放 | 實際檔 `art_source/icons_raw/god_sheet_01_v1.jpeg` |
| `art_source/icons_raw/god_sheet_02_v1.png` | `icons_items_gods.md` | 已放 | 實際檔 `art_source/icons_raw/god_sheet_02_v1.jpeg` |
| `art_source/icons_raw/gear_sheet_01_v1.png` | `icons_items_gods.md` | 已放 | 實際檔 `art_source/icons_raw/gear_sheet_01_v1.jpeg` |
| `art_source/icons_raw/gear_sheet_02_v1.png` | `icons_items_gods.md` | 已放 | 實際檔 `art_source/icons_raw/gear_sheet_02_v1.jpeg` |
| `art_source/icons_raw/gear_sheet_03_v1.png` | `icons_items_gods.md` | 已放 | 實際檔 `art_source/icons_raw/gear_sheet_03_v1.jpeg` |
| `art_source/icons_raw/gear_sheet_04_v1.png` | `icons_items_gods.md` | 已放 | 實際檔 `art_source/icons_raw/gear_sheet_04_v1.jpeg` |
| `art_source/icons_raw/gear_sheet_05_v1.png` | `icons_items_gods.md` | 已放 | 實際檔 `art_source/icons_raw/gear_sheet_05_v1.jpeg` |
| `art_source/icons_raw/talent_sw_sheet_01_v1.png` | `icons_items_gods.md` | 已放 | 實際檔 `art_source/icons_raw/talent_sw_sheet_01_v1.jpeg` |
| `art_source/icons_raw/talent_sw_sheet_02_v1.png` | `icons_items_gods.md` | 已放 | 實際檔 `art_source/icons_raw/talent_sw_sheet_02_v1.jpeg` |
| `art_source/icons_raw/talent_sw_sheet_03_v1.png` | `icons_items_gods.md` | 已放 | 實際檔 `art_source/icons_raw/talent_sw_sheet_03_v1.jpeg` |
| `art_source/icons_raw/talent_mg_sheet_01_v1.png` | `icons_items_gods.md` | 已放 | 實際檔 `art_source/icons_raw/talent_mg_sheet_01_v1.jpeg` |
| `art_source/icons_raw/talent_mg_sheet_02_v1.png` | `icons_items_gods.md` | 已放 | 實際檔 `art_source/icons_raw/talent_mg_sheet_02_v1.jpeg` |
| `art_source/icons_raw/talent_mg_sheet_03_v1.png` | `icons_items_gods.md` | 已放 | 實際檔 `art_source/icons_raw/talent_mg_sheet_03_v1.jpeg` |
| `art_source/icons_raw/talent_rb_sheet_01_v1.png` | `icons_items_gods.md` | 缺 |  |
| `art_source/icons_raw/talent_rb_sheet_02_v1.png` | `icons_items_gods.md` | 缺 |  |
| `art_source/icons_raw/talent_rb_sheet_03_v1.png` | `icons_items_gods.md` | 缺 |  |
| `art_source/icons_raw/talent_am_sheet_01_v1.png` | `icons_items_gods.md` | 已放 | 實際檔 `art_source/icons_raw/talent_am_sheet_01_v1.jpeg` |
| `art_source/icons_raw/talent_am_sheet_02_v1.png` | `icons_items_gods.md` | 已放 | 實際檔 `art_source/icons_raw/talent_am_sheet_02_v1.jpeg` |
| `art_source/icons_raw/talent_am_sheet_03_v1.png` | `icons_items_gods.md` | 已放 | 實際檔 `art_source/icons_raw/talent_am_sheet_03_v1.jpeg` |
| `art_source/icons_raw/misc_sheet_01_v1.png` | `icons_items_gods.md` | 已放 | 實際檔 `art_source/icons_raw/misc_sheet_01_v1.jpeg` |
| `art_source/icons_raw/misc_sheet_02_v1.png` | `icons_items_gods.md` | 已放 | 實際檔 `art_source/icons_raw/misc_sheet_02_v1.jpeg` |

### `ui_theme_parts.md`（`art_source/prompts/ui/ui_theme_parts.md`，預期 13 筆）

| 預期路徑 | 來自哪份 md | 狀態 | 備註 |
| --- | --- | --- | --- |
| `art_source/mockups/ui_mockup_levelup_v3.jpg` | `ui_theme_parts.md` | 已放 | 實際檔 `art_source/mockups/ui_mockup_levelup_v3.jpg` |
| `art_source/ui_raw/ui_tex_stone_v1.png` | `ui_theme_parts.md` | 已放 | 實際檔 `art_source/ui_raw/ui_tex_stone_v1.jpeg`（依 md 補齊後綴（原檔名 `ui_tex_stone.jpeg`）） |
| `art_source/ui_raw/ui_tex_parchment_v1.png` | `ui_theme_parts.md` | 已放 | 實際檔 `art_source/ui_raw/ui_tex_parchment_v1.jpeg`（依 md 補齊後綴（原檔名 `ui_tex_parchment.jpeg`）） |
| `art_source/ui_raw/ui_tex_iron_v1.png` | `ui_theme_parts.md` | 已放 | 實際檔 `art_source/ui_raw/ui_tex_iron_v1.jpeg`（依 md 補齊後綴（原檔名 `ui_tex_iron.jpeg`）） |
| `art_source/ui_raw/ui_frame_panel_v1.png` | `ui_theme_parts.md` | 已放 | 實際檔 `art_source/ui_raw/ui_frame_panel_v1.jpeg`（依 md 補齊後綴（原檔名 `ui_frame_panel.jpeg`）） |
| `art_source/ui_raw/ui_button_v1.png` | `ui_theme_parts.md` | 已放 | 實際檔 `art_source/ui_raw/ui_button_v1.jpeg`（依 md 補齊後綴（原檔名 `ui_button.jpeg`）） |
| `art_source/ui_raw/ui_socket_v1.png` | `ui_theme_parts.md` | 已放 | 實際檔 `art_source/ui_raw/ui_socket_v1.jpeg`（依 md 補齊後綴（原檔名 `ui_socket.jpeg`）） |
| `art_source/ui_raw/ui_card_frame_v1.png` | `ui_theme_parts.md` | 已放 | 實際檔 `art_source/ui_raw/ui_card_frame_v1.jpeg`（依 md 補齊後綴（原檔名 `ui_card_frame.jpeg`）） |
| `art_source/ui_raw/ui_gems_quality_v1.png` | `ui_theme_parts.md` | 已放 | 實際檔 `art_source/ui_raw/ui_gems_quality_v1.jpeg`（依 md 補齊後綴（原檔名 `ui_gems_quality.jpeg`）） |
| `art_source/ui_raw/ui_talent_frames_v1.png` | `ui_theme_parts.md` | 已放 | 實際檔 `art_source/ui_raw/ui_talent_frames_v1.jpeg`（依 md 補齊後綴（原檔名 `ui_talent_frames.jpeg`）） |
| `art_source/ui_raw/ui_plates_runes_v1.png` | `ui_theme_parts.md` | 已放 | 實際檔 `art_source/ui_raw/ui_plates_runes_v1.jpeg`（依 md 補齊後綴（原檔名 `ui_plates_runes.jpeg`）） |
| `art_source/ui_raw/ui_portrait_bars_v1.png` | `ui_theme_parts.md` | 已放 | 實際檔 `art_source/ui_raw/ui_portrait_bars_v1.jpeg`（依 md 補齊後綴（原檔名 `ui_portrait_bars.jpeg`）） |
| `art_source/ui_raw/ui_minimap_ornaments_v1.png` | `ui_theme_parts.md` | 已放 | 實際檔 `art_source/ui_raw/ui_minimap_ornaments_v1.jpeg`（依 md 補齊後綴（原檔名 `ui_minimap_ornaments.jpeg`）） |

### `title_loading_screens.md`（`art_source/prompts/ui/title_loading_screens.md`，預期 5 筆）

| 預期路徑 | 來自哪份 md | 狀態 | 備註 |
| --- | --- | --- | --- |
| `art_source/concept/screens/screen_title_keyart_v1.png` | `title_loading_screens.md` | 已放 | 實際檔 `art_source/concept/screens/screen_title_keyart_v1.jpeg`（依 md 補齊後綴（原檔名 `screen_title_keyart.jpeg`）） |
| `art_source/concept/screens/screen_charselect_hall_v1.png` | `title_loading_screens.md` | 已放 | 實際檔 `art_source/concept/screens/screen_charselect_hall_v1.jpeg`（依 md 補齊後綴（原檔名 `screen_charselect_hall.jpeg`）） |
| `art_source/concept/screens/screen_loading_ashen_marches_v1.png` | `title_loading_screens.md` | 已放 | 實際檔 `art_source/concept/screens/screen_loading_ashen_marches_v1.jpeg`（依 md 補齊後綴（原檔名 `screen_loading_ashen_marches.jpeg`）） |
| `art_source/concept/screens/screen_loading_nidavellir_deeps_v1.png` | `title_loading_screens.md` | 已放 | 實際檔 `art_source/concept/screens/screen_loading_nidavellir_deeps_v1.jpeg`（依 md 補齊後綴（原檔名 `screen_loading_nidavellir_deeps.jpeg`）） |
| `art_source/concept/screens/app_icon_v1.png` | `title_loading_screens.md` | 已放 | 實際檔 `art_source/concept/screens/app_icon_v1.jpeg`（依 md 補齊後綴（原檔名 `app_icon.jpeg`）） |

### `music_bgm.md`（`art_source/prompts/audio/music_bgm.md`，預期 16 筆）

| 預期路徑 | 來自哪份 md | 狀態 | 備註 |
| --- | --- | --- | --- |
| `art_source/audio/bgm_raw/bgm_title_v1.mp3` | `music_bgm.md` | 本來就有（於 main 共用 `art_source/`） | `art_source/audio/bgm_raw/bgm_title.mp3` |
| `assets/audio/bgm/bgm_title.ogg` | `music_bgm.md` | 成品（本次不做） | 成品（本次不做） |
| `art_source/audio/bgm_raw/bgm_hub_v1.mp3` | `music_bgm.md` | 缺 |  |
| `assets/audio/bgm/bgm_hub.ogg` | `music_bgm.md` | 成品（本次不做） | 成品（本次不做） |
| `art_source/audio/bgm_raw/bgm_ashen_marches_v1.mp3` | `music_bgm.md` | 本來就有（於 main 共用 `art_source/`） | `art_source/audio/bgm_raw/bgm_ashen_marches.mp3` |
| `assets/audio/bgm/bgm_ashen_marches.ogg` | `music_bgm.md` | 成品（本次不做） | 成品（本次不做） |
| `art_source/audio/bgm_raw/bgm_nidavellir_deeps_v1.mp3` | `music_bgm.md` | 缺 |  |
| `assets/audio/bgm/bgm_nidavellir_deeps.ogg` | `music_bgm.md` | 成品（本次不做） | 成品（本次不做） |
| `art_source/audio/bgm_raw/bgm_boss_v1.mp3` | `music_bgm.md` | 本來就有（於 main 共用 `art_source/`） | `art_source/audio/bgm_raw/bgm_boss.mp3`；`art_source/audio/bgm_raw/bgm_miniboss.mp3` |
| `assets/audio/bgm/bgm_boss.ogg` | `music_bgm.md` | 成品（本次不做） | 成品（本次不做） |
| `art_source/audio/bgm_raw/bgm_calamity_v1.mp3` | `music_bgm.md` | 本來就有（於 main 共用 `art_source/`） | `art_source/audio/bgm_raw/bgm_boss.mp3` |
| `assets/audio/bgm/bgm_calamity.ogg` | `music_bgm.md` | 成品（本次不做） | 成品（本次不做） |
| `art_source/audio/bgm_raw/bgm_victory_v1.mp3` | `music_bgm.md` | 缺 |  |
| `assets/audio/bgm/bgm_victory.ogg` | `music_bgm.md` | 成品（本次不做） | 成品（本次不做） |
| `art_source/audio/bgm_raw/bgm_defeat_v1.mp3` | `music_bgm.md` | 缺 |  |
| `assets/audio/bgm/bgm_defeat.ogg` | `music_bgm.md` | 成品（本次不做） | 成品（本次不做） |

### `vfx_pipeline_plan.md`（`art_source/prompts/vfx/vfx_pipeline_plan.md`，預期 1 筆）

| 預期路徑 | 來自哪份 md | 狀態 | 備註 |
| --- | --- | --- | --- |
| `assets/vfx/LICENSES.md` | `vfx_pipeline_plan.md` | 成品（本次不做） | 階段 8／各管線產出 |

### `vfx_textures.md`（`art_source/prompts/vfx/vfx_textures.md`，預期 26 筆）

| 預期路徑 | 來自哪份 md | 狀態 | 備註 |
| --- | --- | --- | --- |
| `art_source/vfx/inbox/vfx_decal_rune_circle.png` | `vfx_textures.md` | 已放 | 實際檔 `art_source/vfx/inbox/vfx_decal_rune_circle.jpeg` |
| `art_source/vfx/inbox/vfx_decal_frost_spread.png` | `vfx_textures.md` | 已放 | 實際檔 `art_source/vfx/inbox/vfx_decal_frost_spread.jpeg` |
| `art_source/vfx/inbox/vfx_tile_ice.png` | `vfx_textures.md` | 已放 | 實際檔 `art_source/vfx/inbox/vfx_tile_ice.jpeg` |
| `art_source/vfx/inbox/vfx_sheet_ice_shards.png` | `vfx_textures.md` | 已放 | 實際檔 `art_source/vfx/inbox/vfx_sheet_ice_shards.jpeg` |
| `art_source/vfx/video/vfx_fb_frost_burst.mp4` | `vfx_textures.md` | 已放 | 實際檔 `art_source/vfx/video/vfx_fb_frost_burst.mp4` |
| `art_source/vfx/inbox/vfx_sheet_embers.png` | `vfx_textures.md` | 已放 | 實際檔 `art_source/vfx/inbox/vfx_sheet_embers.jpeg` |
| `art_source/vfx/inbox/vfx_decal_scorch.png` | `vfx_textures.md` | 已放 | 實際檔 `art_source/vfx/inbox/vfx_decal_scorch.jpeg` |
| `art_source/vfx/inbox/vfx_decal_magma_pool.png` | `vfx_textures.md` | 已放 | 實際檔 `art_source/vfx/inbox/vfx_decal_magma_pool.jpeg` |
| `art_source/vfx/video/vfx_fb_fire_burst.mp4` | `vfx_textures.md` | 已放 | 實際檔 `art_source/vfx/video/vfx_fb_fire_burst.mp4` |
| `art_source/vfx/video/vfx_fb_flame_loop.mp4` | `vfx_textures.md` | 已放 | 實際檔 `art_source/vfx/video/vfx_fb_flame_loop.mp4` |
| `art_source/vfx/inbox/vfx_sheet_lightning.png` | `vfx_textures.md` | 已放 | 實際檔 `art_source/vfx/inbox/vfx_sheet_lightning.jpeg` |
| `art_source/vfx/inbox/vfx_strip_streak.png` | `vfx_textures.md` | 已放 | 實際檔 `art_source/vfx/inbox/vfx_strip_streak.jpeg` |
| `art_source/vfx/inbox/vfx_sheet_blood.png` | `vfx_textures.md` | 已放 | 實際檔 `art_source/vfx/inbox/vfx_sheet_blood.jpeg` |
| `art_source/vfx/inbox/vfx_decal_blood.png` | `vfx_textures.md` | 已放 | 實際檔 `art_source/vfx/inbox/vfx_decal_blood.jpeg` |
| `art_source/vfx/inbox/vfx_sheet_runes.png` | `vfx_textures.md` | 已放 | 實際檔 `art_source/vfx/inbox/vfx_sheet_runes.jpeg` |
| `art_source/vfx/inbox/vfx_decal_cracks.png` | `vfx_textures.md` | 已放 | 實際檔 `art_source/vfx/inbox/vfx_decal_cracks.jpeg` |
| `art_source/vfx/inbox/vfx_sheet_smoke.png` | `vfx_textures.md` | 已放 | 實際檔 `art_source/vfx/inbox/vfx_sheet_smoke.jpeg` |
| `art_source/vfx/video/vfx_fb_dust_impact.mp4` | `vfx_textures.md` | 已放 | 實際檔 `art_source/vfx/video/vfx_fb_dust_impact.mp4` |
| `art_source/vfx/video/vfx_fb_shadow_smoke.mp4` | `vfx_textures.md` | 已放 | 實際檔 `art_source/vfx/video/vfx_fb_shadow_smoke.mp4` |
| `art_source/vfx/inbox/vfx_strip_telegraph_enemy.png` | `vfx_textures.md` | 已放 | 實際檔 `art_source/vfx/inbox/vfx_strip_telegraph_enemy.jpeg` |
| `art_source/vfx/inbox/vfx_strip_telegraph_ally.png` | `vfx_textures.md` | 已放 | 實際檔 `art_source/vfx/inbox/vfx_strip_telegraph_ally.jpeg` |
| `art_source/vfx/video/vfx_fb_ash_wave.mp4` | `vfx_textures.md` | 已放 | 實際檔 `art_source/vfx/video/vfx_fb_ash_wave.mp4` |
| `art_source/vfx/video/vfx_fb_ash_eruption.mp4` | `vfx_textures.md` | 已放 | 實際檔 `art_source/vfx/video/vfx_fb_ash_eruption.mp4` |
| `art_source/vfx/video/vfx_fb_molten_splash.mp4` | `vfx_textures.md` | 已放 | 實際檔 `art_source/vfx/video/vfx_fb_molten_splash.mp4` |
| `art_source/vfx/inbox/vfx_decal_forge_runes.png` | `vfx_textures.md` | 已放 | 實際檔 `art_source/vfx/inbox/vfx_decal_forge_runes.jpeg` |
| `art_source/vfx/video/vfx_fb_spark_shower.mp4` | `vfx_textures.md` | 已放 | 實際檔 `art_source/vfx/video/vfx_fb_spark_shower.mp4` |

## 3. 待確認表（已開圖檢視，先未搬動）

| 原檔名 | 來源路徑（可點開檢視） | 建議目的地 | 理由 |
| --- | --- | --- | --- |
| `bld_simple_norse_houses_v1.jpeg` | `phase7-needed-prompt-and-ref/bld_simple_norse_houses_v1.jpeg` | `art_source/ref3d/prop/bld_lower_house_sheet_v1.jpeg` | 實際開圖為 3 款北歐小屋（矮木屋、雙層木屋、草皮頂石牆屋）各自三視圖排成一列，符合 `hub_gjallarhold.md` D-6「下層城區小屋 ×3 款（`bld_lower_house_a～c`）」之描述與預期路徑 `art_source/ref3d/prop/bld_lower_house_sheet_v1.png`。 |
| `prop_ancient_brazier_ignited_sheet_v1.jpeg` | `phase7-needed-prompt-and-ref/prop_ancient_brazier_ignited_sheet_v1.jpeg` | `art_source/ref3d/prop/prop_ancient_brazier_ignited_v1.jpeg（或保留原檔名放 `art_source/ref3d/prop/`）` | 實際開圖為左右並排對照（左：熄滅石火盆黑炭；右：點燃火炭＋橘紅發光盧恩符文帶），對應 `shared_events_loot.md` EV-1b「古代石火盆點燃版」（md 雖改標【改樣本：EV-1】未列新檔名，但此圖可留作點燃材質參考）。 |
| `prop_powder_keg_sheet_status_v1.jpeg` | `phase7-needed-prompt-and-ref/prop_powder_keg_sheet_status_v1.jpeg` | `art_source/ref3d/prop/prop_powder_keg_states_v1.jpeg` | 實際開圖由左至右為火藥桶三態（完整紅符文木桶 → 點火發光預警 → 炸毀斷裂鐵箍殘骸），完全符合 `map01_ashen_marches.md` B-2／B-2b；md 表格預期檔名為 `prop_powder_keg_states_v1.png`（原檔拼作 `_sheet_status_v1`）。 |
| `prop_sulfur_vent_sheet_status_v1.jpeg` | `phase7-needed-prompt-and-ref/prop_sulfur_vent_sheet_status_v1.jpeg` | `art_source/ref3d/prop/prop_sulfur_vent_states_v1.jpeg` | 實際開圖由左至右為硫磺燃氣裂口三態（冷灰帶黃綠硫磺岩丘 → 岩縫橘紅發光預警 → 噴發塌陷暗坑），完全符合 `map01_ashen_marches.md` B-1／B-1b；md 表格預期檔名為 `prop_sulfur_vent_states_v1.png`（原檔拼作 `_sheet_status_v1`）。 |
| `prop_wall_segment_sheet.jpeg` | `phase7-needed-prompt-and-ref/prop_wall_segment_sheet.jpeg` | `art_source/ref3d/prop/kit_hub_wall_sheet_v1.jpeg` | 實際開圖為 4 組主城石砌模組（城牆垛口段、轉角哨塔、大石階、矮護牆／柱墩之三視圖），完全符合 `hub_gjallarhold.md` D-6「城牆、垛口、轉角塔、大階梯（`kit_hub_wall_*`）」之描述與預期路徑 `art_source/ref3d/prop/kit_hub_wall_sheet_v1.png`。 |

## 4. 來源資料夾裡沒用上的檔案

| 檔案 | 大小（Bytes） | 原因 |
| --- | --- | --- |
| `phase7-needed-prompt-and-ref/ui_mockup_levelup_v3.jpeg` | 1,560,799 | 與同資料夾 `ui_mockup_levelup_v3.jpg` 內容完全相同（同 SHA-256），已歸檔 `.jpg` 版，此重複副檔名略過。 |

## 5. 第一章（灰燼邊疆）場景專用檔案缺漏清點

### 5.1 手繪地圖與場景 01～08（`art_source/concept/maps/`）

| 預期路徑 | 狀態 | 備註 |
| --- | --- | --- |
| `art_source/concept/maps/map_ashen_marches_map_v1.png` | 已放 | 實際檔 `art_source/concept/maps/map_ashen_marches_map_v1.jpeg`（原檔保留不動，複製為 v1 歸檔） |
| `art_source/concept/maps/ashen_scene_01_village_v1.png` | 已放 | 實際檔 `art_source/concept/maps/ashen_scene_01_village_v1.jpeg` |
| `art_source/concept/maps/ashen_scene_02_wheatfield_v1.png` | 已放 | 實際檔 `art_source/concept/maps/ashen_scene_02_wheatfield_v1.jpeg` |
| `art_source/concept/maps/ashen_scene_03_crossroads_v1.png` | 已放 | 實際檔 `art_source/concept/maps/ashen_scene_03_crossroads_v1.jpeg` |
| `art_source/concept/maps/ashen_scene_04_streamwood_v1.png` | 已放 | 實際檔 `art_source/concept/maps/ashen_scene_04_streamwood_v1.jpeg` |
| `art_source/concept/maps/ashen_scene_05_barrows_v1.png` | 已放 | 實際檔 `art_source/concept/maps/ashen_scene_05_barrows_v1.jpeg` |
| `art_source/concept/maps/ashen_scene_06_ashpools_v1.png` | 已放 | 實際檔 `art_source/concept/maps/ashen_scene_06_ashpools_v1.jpeg` |
| `art_source/concept/maps/ashen_scene_07_brazier_v1.png` | 已放 | 實際檔 `art_source/concept/maps/ashen_scene_07_brazier_v1.jpeg` |
| `art_source/concept/maps/ashen_scene_08_forestpath_v1.png` | 已放 | 實際檔 `art_source/concept/maps/ashen_scene_08_forestpath_v1.jpeg` |

> 結果：**9 張全部齊備（缺 0 張）**。另外 `art_source/ref3d/scenes/map_ashen_marches/` 內既有的 7 個檔案（手繪地圖＋圖層 A/B/C＋3 張主城圖）均保留原位不動。

### 5.2 第一章物件（`map01_ashen_marches.md` 第二部：`art_source/ref3d/prop/`、`env/`）

| 預期路徑 | 狀態 | 備註 |
| --- | --- | --- |
| `art_source/ref3d/prop/prop_sulfur_vent_sheet_v1.png` | 已放 | 實際檔 `art_source/ref3d/prop/prop_sulfur_vent_sheet_v1.jpeg` |
| `art_source/ref3d/prop/prop_sulfur_vent_states_v1.png` | 缺（來源有疑似圖，見第 3 節待確認） | 來源：`prop_sulfur_vent_sheet_status_v1.jpeg` |
| `art_source/ref3d/prop/prop_powder_keg_sheet_v1.png` | 已放 | 實際檔 `art_source/ref3d/prop/prop_powder_keg_sheet_v1.jpeg` |
| `art_source/ref3d/prop/prop_powder_keg_states_v1.png` | 缺（來源有疑似圖，見第 3 節待確認） | 來源：`prop_powder_keg_sheet_status_v1.jpeg` |
| `art_source/ref3d/prop/prop_ashen_breakables_sheet_v1.png` | 已放 | 實際檔 `art_source/ref3d/prop/prop_ashen_breakables_sheet_v1.jpeg` |
| `art_source/ref3d/prop/kit_farm_ruin_sheet_v1.png` | 已放 | 實際檔 `art_source/ref3d/prop/kit_farm_ruin_sheet_v1.jpeg` |
| `art_source/ref3d/prop/prop_burnt_palisade_sheet_v1.png` | 已放 | 實際檔 `art_source/ref3d/prop/prop_burnt_palisade_sheet_v1.jpeg` |
| `art_source/ref3d/prop/prop_stone_well_sheet_v1.png` | 已放 | 實際檔 `art_source/ref3d/prop/prop_stone_well_sheet_v1.jpeg` |
| `art_source/ref3d/prop/prop_ashen_village_sheet_v1.png` | 已放 | 實際檔 `art_source/ref3d/prop/prop_ashen_village_sheet_v1.jpeg` |
| `art_source/ref3d/prop/prop_gravestone_sheet_v1.png` | 已放 | 實際檔 `art_source/ref3d/prop/prop_gravestone_sheet_v1.jpeg` |
| `art_source/ref3d/prop/prop_grave_monument_sheet_v1.png` | 缺 |  |
| `art_source/ref3d/env/env_log_stump_sheet_v1.png` | 缺 |  |
| `art_source/ref3d/env/env_edge_rock_sheet_v1.png` | 缺 |  |
| `art_source/ref3d/env/env_boulder_sheet_v1.png` | 已放 | 實際檔 `art_source/ref3d/env/env_boulder_sheet_v1.jpeg` |
| `art_source/ref3d/env/decal_ash_puddle_v1.png` | 缺 |  |
| `art_source/ref3d/env/env_dead_pine_sheet_v1.png` | 缺 |  |
| `art_source/ref3d/env/env_dead_oak_sheet_v1.png` | 缺 |  |
| `art_source/ref3d/env/env_dead_birch_sheet_v1.png` | 缺 |  |

### 5.3 第一章共用事件物件（`shared_events_loot.md` EV-1～EV-5：`art_source/ref3d/prop/`）

| 預期路徑 | 狀態 | 備註 |
| --- | --- | --- |
| `art_source/ref3d/prop/prop_ancient_brazier_sheet_v1.png` | 已放 | 實際檔 `art_source/ref3d/prop/prop_ancient_brazier_sheet_v1.jpeg` |
| `art_source/ref3d/prop/prop_fire_crown_sheet_v1.png` | 已放 | 實際檔 `art_source/ref3d/prop/prop_fire_crown_sheet_v1.jpeg` |
| `art_source/ref3d/prop/prop_horn_beacon_sheet_v1.png` | 已放 | 實際檔 `art_source/ref3d/prop/prop_horn_beacon_sheet_v1.jpeg` |
| `art_source/ref3d/prop/prop_mimir_stele_sheet_v1.png` | 已放 | 實際檔 `art_source/ref3d/prop/prop_mimir_stele_sheet_v1.jpeg` |
| `art_source/ref3d/prop/prop_gnome_portal_sheet_v1.png` | 已放 | 實際檔 `art_source/ref3d/prop/prop_gnome_portal_sheet_v1.jpeg` |
| `art_source/ref3d/prop/drop_gear_armor_sheet_v1.png` | 已放 | 實際檔 `art_source/ref3d/prop/drop_gear_armor_sheet_v1.jpeg` |
| `art_source/ref3d/prop/pickup_sheet_v1.png` | 已放 | 實際檔 `art_source/ref3d/prop/pickup_sheet_v1.jpeg` |

**第一章場景小結**：手繪地圖＋場景 01～08 缺 **0** 張；共用事件／拾取物件（`shared_events_loot.md` `prop/`）缺 **0** 張（EV-1b 點燃對照圖另列第 3 節待確認）；第一章專屬物件與環境（`map01` `prop/`、`env/`）尚未到位 **9** 筆（其中 2 筆三態圖在來源裡待確認，實際缺圖 **7** 筆：`prop_grave_monument_sheet_v1`、`env_dead_pine/oak/birch_sheet_v1`、`env_log_stump_sheet_v1`、`env_edge_rock_sheet_v1`、`decal_ash_puddle_v1`——其中 `F-0` 枯木／倒木／岩塊 md 標註 CC0 優先）。

## 6. 美術 ID 與遊戲 ID 差異對照（不改任何既有檔名，僅列差異）

| 項目 | 新版 md 遊戲 ID | 分支既有模型／main 參考圖 ID | 備註 |
| --- | --- | --- | --- |
| 焦骨獵犬 | `mob_cinder_hound` | `mob_charred_hound` | 第一章已完成模型，沿用不重做 |
| 餘燼投擲者 | `mob_ember_thrower` | `mob_ember_hurler` | 第一章已完成模型，沿用不重做 |
| 焦木行者 | `mob_charwood_walker` | `mob_charred_walker` | 第一章已完成模型（舊稿），沿用不重做 |
| 灰泥爬行者 | `mob_mud_crawler` | `mob_ash_crawler` | 第一章已完成模型（舊稿），沿用不重做 |
| 焦翅渡鴉 | `mob_raven` | `mob_scorched_raven` | 第一章已完成模型，沿用不重做 |
| 焚村戰鬼 | `mini_pyre_ravager` | `mini_pyre_raider` | 第一章已完成模型（舊稿，尚無另掛巨斧 7-1） |
| 灰霧獵殺者 | `mini_fog_stalker` | `mini_ashmist_stalker` | 第一章已完成模型（舊稿，尚無另掛彎刀 8-1） |
| 餘燼縱火祭司 | `mini_ember_priest` | `mini_cinder_priest` | 第一章已完成模型（舊稿，尚無另掛長杖 10-1） |
| 焦土領主・厄斯克 | `boss_esk`（分件 `_body`/`_armor`/`_weapon`） | `boss_scorch_lord_askr`（含 `_crown_pauldrons`、`_weapon`） | 第一章已完成三件模型 |
| 尼達維勒深淵配樂 | `bgm_nidavellir_deeps` | `bgm_deeps`（舊草稿） | 尚未生新版 |
| 頭目戰配樂 | `bgm_boss` | `bgm_miniboss`（main 既有 `bgm_miniboss.mp3`） | 舊檔 `bgm_boss.mp3` 對應新版 `bgm_calamity` |
| 災主戰配樂 | `bgm_calamity` | `bgm_boss`（main 既有 `bgm_boss.mp3`） | 新版將頭目戰／災主戰 ID 拆清 |

## 7. 既有檔衝突與重複處理紀錄

| 檔案 | 衝突對象（main 共用 `art_source/`） | 處理方式 |
| --- | --- | --- |
| `prop_horn_monument_sheet_v1.jpeg`（1,810,578 B） | `art_source/ref3d/prop/prop_horn_monument_sheet_v1.jpg`（2,122,054 B，內容不同） | 不覆蓋舊檔，存為 `art_source/ref3d/prop/prop_horn_monument_sheet_v2.jpeg`（**以本次 `_v2` 為現行採納版**） |
| `skill_sw_sheet_01_v1.jpeg`（2,298,134 B） | `art_source/icons_raw/skill_sw_sheet_01_v1.jpg`（2,272,495 B，內容不同） | 不覆蓋舊檔，存為 `art_source/icons_raw/skill_sw_sheet_01_v2.jpeg`（**以本次 `_v2` 為現行採納版**） |
| `body_f_sheet_v2.jpg`、`head_f_sheet_v1.jpg` | `art_source/ref3d/player/` 同名檔（SHA 完全相同） | 已複製一份至 `phase07-scene/art_source/ref3d/player/`，與 main 內容一致 |
| `phase07-scene/art_source/ref3d/scenes/map_ashen_marches/` 既有 7 檔 | 含 `map_ashen_marches.jpeg`、3 個圖層、3 張 `hub_gjallarhold_*` | 全部保留原位不動；主城 3 張與 `map_ashen_marches.jpeg` 另已複製一份至 `art_source/concept/hub/` 與 `art_source/concept/maps/` |

## 8. 禁用名稱自我檢查（`tools/gates/forbidden_names.txt` 掃全部 `art_source/prompts/`）

共命中 **10 處**（全數為英文提示詞裡「血滴／水滴」`drops`，誤擊禁用名單之 `Drops`；依規則未改動任何提示詞內容）：

| 檔案 | 行號 | 命中詞 | 該行節錄 |
| --- | --- | --- | --- |
| `art_source/prompts/icons/icons_items_gods.md` | L145 | `Drops` | `7. three fast crossing slash marks in deep red, with drops of blood being drawn back along` |
| `art_source/prompts/icons/icons_items_gods.md` | L151 | `Drops` | `13. one simple symbol: a deep cut with three dark red blood drops falling from it.` |
| `art_source/prompts/icons/icons_items_gods.md` | L325 | `Drops` | `6. sickly green liquid with three glowing drops dripping down inside.` |
| `art_source/prompts/icons/icons_items_gods.md` | L460 | `Drops` | `6. SYMBOL, no portrait: the open jaws of a giant wolf with a broken chain and drops of blo` |
| `art_source/prompts/icons/icons_items_gods.md` | L782 | `Drops` | `13. a broken jagged blade with drops of dark red blood.` |
| `art_source/prompts/icons/icons_items_gods.md` | L1098 | `Drops` | `9. drops of dark red blood being drawn into a sword blade, the blade glowing faintly red.` |
| `art_source/prompts/icons/icons_items_gods.md` | L1276 | `Drops` | `15. a golden starlight sword with drops of dark red blood running off its edge.` |
| `art_source/prompts/maps/map01_ashen_marches.md` | L798 | `Drops` | `- No floating drops, no splashes, no smoke.` |
| `art_source/prompts/vfx/vfx_textures.md` | L287 | `Drops` | `Subject: 16 variations of blood droplets and spray seen straight on: single round drops, s` |
| `art_source/prompts/vfx/vfx_textures.md` | L305 | `Drops` | `One central splat with droplet trails radiating out from it and small scattered drops arou` |

## 9. 後續交接提醒（方案 A 合併與 SC-1 路徑對齊）

1. **日後 `phase07-scene` merge 回 `main`（帶入新 `.gitignore`）後**，因參考圖與影片不進 git 版控，刪除 worktree 前請於專案根目錄執行下列 PowerShell 指令，把 `phase07-scene/art_source/` 的不進版控圖片／影片同步至主目錄共用 `art_source/`（`tools/pipeline/recipe.py` 預設讀取處）：

```powershell
foreach ($dir in @('ref3d','concept','icons_raw','cards_raw','ui_raw','mockups','vfx','audio')) {
    $src = Join-Path '.claude\worktrees\phase07-scene\art_source' $dir
    if (Test-Path $src) { robocopy $src (Join-Path 'art_source' $dir) /E /XO /NFL /NDL }
}
```

2. **重開 SC-1（灰燼邊疆地圖設計）時**：請記得將 `docs/plans/phase-07-scene-pipeline.md` 與 `pipelines/scene/Core_Scene_Pipeline.md` 內的舊路徑（`art_source/prompts/scenes/`、`art_source/ref3d/scenes/`）對齊更新為新版 `art_source/prompts/maps/` 與 `art_source/concept/maps/`。
