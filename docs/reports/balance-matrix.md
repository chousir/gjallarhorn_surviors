# 平衡矩陣

> 由 `tools/balance_matrix.gd --merge=1` 產生，不要手改。bot 帶進度範本的角色（`tools/balance_profiles.json`）跑**現行資料**；分析在 `phase-06-balance.md`。

- 產生時間：2026-12-04 06:38:49；108 局
- 每局跑到打倒災主、陣亡或災主登場後 300 秒；五個難度滑桿都放在同一個位置（0 = 預設難度）。

## 角色

| 流派 | 地圖 | Base | Job | 天賦點 | 金框 | GS | 起手技能 |
| --- | --- | ---: | ---: | ---: | --- | ---: | --- |
| sw_weapon | map_ashen_marches | 15 | 15 | 15 | — | 100 | sw_bash |
| sw_fury | map_ashen_marches | 15 | 15 | 15 | — | 100 | sw_whirlwind |
| sw_guard | map_ashen_marches | 15 | 15 | 15 | — | 100 | sw_shield_slam |
| mg_fire | map_ashen_marches | 15 | 15 | 15 | — | 100 | mg_fire_bolt |
| mg_frost | map_ashen_marches | 15 | 15 | 15 | — | 100 | mg_frost_bolt |
| mg_arcane | map_ashen_marches | 15 | 15 | 15 | — | 100 | mg_einherjar_bolts |
| sw_weapon | map_nidavellir_deeps | 25 | 35 | 35 | tal_sw_break_formation | 200 | sw_bash |
| sw_fury | map_nidavellir_deeps | 25 | 35 | 35 | tal_sw_blade_dance | 200 | sw_whirlwind |
| sw_guard | map_nidavellir_deeps | 25 | 35 | 35 | tal_sw_citadel | 200 | sw_shield_slam |
| mg_fire | map_nidavellir_deeps | 25 | 35 | 35 | tal_mg_wildfire | 200 | mg_fire_bolt |
| mg_frost | map_nidavellir_deeps | 25 | 35 | 35 | tal_mg_shatter | 200 | mg_frost_bolt |
| mg_arcane | map_nidavellir_deeps | 25 | 35 | 35 | tal_mg_arcane_torrent | 200 | mg_einherjar_bolts |

## 通關率

每格：打倒災主／局數（活到上限 n、陣亡的平均時間）。

| 流派 | ashen_marches 滑桿 0.0 | ashen_marches 滑桿 0.5 | ashen_marches 滑桿 1.0 | nidavellir_deeps 滑桿 0.0 | nidavellir_deeps 滑桿 0.5 | nidavellir_deeps 滑桿 1.0 |
| --- | --- | --- | --- | --- | --- | --- |
| sw_weapon | 3／3 | 2／3（陣亡 9:37） | 0／3（陣亡 8:34） | 3／3 | 2／3（陣亡 11:54） | 0／3（陣亡 5:31） |
| sw_fury | 3／3 | 2／3（陣亡 10:54） | 1／3（陣亡 6:32） | 3／3 | 3／3 | 1／3（陣亡 9:17） |
| sw_guard | 3／3 | 3／3 | 1／3（陣亡 9:12） | 3／3 | 3／3 | 2／3（陣亡 12:02） |
| mg_fire | 3／3 | 3／3 | 3／3 | 3／3 | 2／3（陣亡 10:28） | 1／3（陣亡 5:45） |
| mg_frost | 3／3 | 3／3 | 2／3（陣亡 10:23） | 3／3 | 2／3（陣亡 12:38） | 0／3（陣亡 9:11） |
| mg_arcane | 3／3 | 3／3 | 0／3（陣亡 8:15） | 3／3 | 3／3 | 0／3（陣亡 5:27） |

## map_ashen_marches（預設難度）

| 流派 | 局數 | 開局最大 HP | Lv.10 | Lv.20 | Lv.30 | 災主登場時 | 打倒災主的時間 | 擊殺 | 最低 HP | 閃避（預警／被包圍） | 神祇 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| sw_weapon | 3 | 335 | 2:12 | 5:31 | 10:30 | Lv.32、Lv.32、Lv.32 | 12:18、12:16、12:22 | 3907 | 78% | 45（0.7／45） | god_fenrir_blood、god_surtr |
| sw_fury | 3 | 335 | 2:17 | 6:11 | 10:34（2） | Lv.27、Lv.31、Lv.32 | 12:56、12:38、12:25 | 3480 | 75% | 66（3.0／63） | god_vidar、god_heimdall |
| sw_guard | 3 | 352 | 2:11 | 5:32 | 10:09 | Lv.32、Lv.33、Lv.34 | 12:40、12:43、13:12 | 3989 | 71% | 77（6.0／71） | god_heimdall、god_vidar |
| mg_fire | 3 | 298 | 2:08 | 5:25 | 9:51 | Lv.34、Lv.34、Lv.32 | 12:31、12:31、12:17 | 3985 | 55% | 52（1.0／51） | god_muspel |
| mg_frost | 3 | 309 | 2:14 | 5:43 | 10:33 | Lv.31、Lv.32、Lv.32 | 12:29、12:36、12:24 | 4021 | 70% | 61（2.0／59） | god_skadi、god_ymir |
| mg_arcane | 3 | 298 | 2:15 | 5:49 | 10:41 | Lv.32、Lv.33、Lv.32 | 12:14、12:10、12:13 | 3976 | 83% | 5（0.3／4） | god_thor、god_odin |

等級時間是有到那一級的局的平均（括號內是到達的局數）。

### map_ashen_marches 的傷害佔比（所有難度合計，前 6 名）

| 流派 | 來源（佔比） |
| --- | --- |
| sw_weapon | sw_flame_burst 37%、sw_sword_wave 28%、sw_bash 19%、sw_whirlwind 12%、sw_basic 4% |
| sw_fury | sw_whirlwind 38%、sw_basic 38%、sw_provoke 12%、sw_blood_flurry 7%、sw_bash 6% |
| sw_guard | sw_provoke 50%、sw_whirlwind 27%、sw_basic 15%、sw_shield_slam 9% |
| mg_fire | mg_fire_ball 39%、mg_fire_wall 39%、mg_basic 10%、mg_fire_bolt 9%、mg_frost_bolt 3% |
| mg_frost | mg_blizzard 52%、mg_frost_nova 17%、mg_frost_bolt 14%、mg_basic 10%、mg_fire_bolt 7% |
| mg_arcane | mg_basic 45%、mg_einherjar_bolts 36%、mg_chain_lightning 9%、mg_thunderstorm 7%、mg_fire_bolt 2%、mg_frost_bolt 1% |

## map_nidavellir_deeps（預設難度）

| 流派 | 局數 | 開局最大 HP | Lv.10 | Lv.20 | Lv.30 | 災主登場時 | 打倒災主的時間 | 擊殺 | 最低 HP | 閃避（預警／被包圍） | 神祇 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| sw_weapon | 3 | 467 | 2:32 | 5:44 | 10:33 | Lv.37、Lv.37、Lv.37 | 14:26、14:24、14:19 | 3363 | 63% | 24（3.0／21） | god_surtr、god_tyr |
| sw_fury | 3 | 467 | 2:31 | 5:34 | 9:56 | Lv.37、Lv.42、Lv.40 | 14:40、14:34、14:40 | 3394 | 68% | 30（8.3／21） | god_vidar、god_tyr |
| sw_guard | 3 | 513 | 2:35 | 5:35 | 10:04 | Lv.38、Lv.38、Lv.38 | 15:01、15:04、15:13 | 3423 | 71% | 62（7.0／55） | god_fenrir_blood、god_heimdall |
| mg_fire | 3 | 419 | 2:29 | 5:28 | 9:38 | Lv.41、Lv.40、Lv.38 | 14:15、14:25、14:23 | 3414 | 63% | 22（4.7／17） | god_baldr、god_muspel、god_loki |
| mg_frost | 3 | 488 | 2:33 | 5:42 | 10:26 | Lv.37、Lv.37、Lv.40 | 14:48、15:07、14:35 | 3407 | 59% | 43（4.7／39） | god_ymir、god_skadi |
| mg_arcane | 3 | 419 | 2:40 | 5:57 | 10:42 | Lv.36、Lv.37、Lv.38 | 14:18、14:18、14:14 | 3365 | 84% | 4（2.7／1） | god_odin |

等級時間是有到那一級的局的平均（括號內是到達的局數）。

### map_nidavellir_deeps 的傷害佔比（所有難度合計，前 6 名）

| 流派 | 來源（佔比） |
| --- | --- |
| sw_weapon | sw_flame_burst 41%、sw_sword_wave 27%、sw_spear_thrust 15%、sw_bash 13%、sw_basic 4% |
| sw_fury | sw_whirlwind 47%、sw_basic 36%、sw_blood_flurry 6%、sw_bash 6%、sw_provoke 5% |
| sw_guard | sw_provoke 51%、sw_whirlwind 27%、sw_shield_slam 13%、sw_basic 9% |
| mg_fire | mg_fire_ball 28%、mg_fire_wall 27%、mg_fire_orbit 20%、mg_fire_bolt 14%、mg_basic 11% |
| mg_frost | mg_blizzard 52%、mg_frost_bolt 15%、mg_frost_nova 14%、mg_basic 10%、mg_fire_bolt 9% |
| mg_arcane | mg_basic 51%、mg_einherjar_bolts 24%、mg_chain_lightning 12%、mg_thunderstorm 9%、mg_fire_bolt 3%、mg_frost_bolt 2% |

## 技能的選取與傷害

學到的局 = 結束時技能欄裡有它的局（含起手技能）；佔比只算學到的局。流派固定偏好自己分支的技能，沒被偏好的技能學到的局少，不代表沒有價值。

| 職業 | 地圖 | 技能 | 學到的局 | 平均等級 | 平均傷害佔比 |
| --- | --- | --- | ---: | ---: | ---: |
| swordsman | ashen_marches | sw_bash | 15／27 | 8.5 | 16.5% |
| swordsman | ashen_marches | sw_berserk_roar | 9／27 | 4.1 | 0.0% |
| swordsman | ashen_marches | sw_blood_flurry | 9／27 | 10.6 | 7.5% |
| swordsman | ashen_marches | sw_endure | 9／27 | 7.6 | 0.0% |
| swordsman | ashen_marches | sw_flame_burst | 9／27 | 10.4 | 34.2% |
| swordsman | ashen_marches | sw_provoke | 12／27 | 9.1 | 41.0% |
| swordsman | ashen_marches | sw_shield_slam | 9／27 | 15.0 | 10.8% |
| swordsman | ashen_marches | sw_spear_thrust | 0／27 | — | — |
| swordsman | ashen_marches | sw_sword_wave | 9／27 | 9.4 | 29.7% |
| swordsman | ashen_marches | sw_whirlwind | 27／27 | 6.4 | 24.5% |
| swordsman | nidavellir_deeps | sw_bash | 15／27 | 8.3 | 12.4% |
| swordsman | nidavellir_deeps | sw_berserk_roar | 9／27 | 6.1 | 0.0% |
| swordsman | nidavellir_deeps | sw_blood_flurry | 9／27 | 12.6 | 7.6% |
| swordsman | nidavellir_deeps | sw_endure | 9／27 | 9.2 | 0.0% |
| swordsman | nidavellir_deeps | sw_flame_burst | 9／27 | 9.1 | 39.2% |
| swordsman | nidavellir_deeps | sw_provoke | 12／27 | 11.6 | 41.0% |
| swordsman | nidavellir_deeps | sw_shield_slam | 9／27 | 17.7 | 14.7% |
| swordsman | nidavellir_deeps | sw_spear_thrust | 9／27 | 7.7 | 16.3% |
| swordsman | nidavellir_deeps | sw_sword_wave | 9／27 | 9.6 | 27.6% |
| swordsman | nidavellir_deeps | sw_whirlwind | 18／27 | 8.9 | 35.2% |
| mage | ashen_marches | mg_blizzard | 9／27 | 13.1 | 46.1% |
| mage | ashen_marches | mg_chain_lightning | 9／27 | 11.8 | 9.6% |
| mage | ashen_marches | mg_einherjar_bolts | 9／27 | 11.4 | 33.3% |
| mage | ashen_marches | mg_fire_ball | 9／27 | 12.4 | 43.0% |
| mage | ashen_marches | mg_fire_bolt | 21／27 | 7.2 | 9.6% |
| mage | ashen_marches | mg_fire_orbit | 0／27 | — | — |
| mage | ashen_marches | mg_fire_wall | 9／27 | 11.8 | 28.8% |
| mage | ashen_marches | mg_frost_bolt | 24／27 | 6.0 | 8.1% |
| mage | ashen_marches | mg_frost_nova | 9／27 | 13.1 | 16.9% |
| mage | ashen_marches | mg_thunderstorm | 9／27 | 4.9 | 6.9% |
| mage | nidavellir_deeps | mg_blizzard | 9／27 | 13.8 | 47.8% |
| mage | nidavellir_deeps | mg_chain_lightning | 9／27 | 12.0 | 12.3% |
| mage | nidavellir_deeps | mg_einherjar_bolts | 9／27 | 11.2 | 21.8% |
| mage | nidavellir_deeps | mg_fire_ball | 9／27 | 10.2 | 32.2% |
| mage | nidavellir_deeps | mg_fire_bolt | 21／27 | 7.0 | 11.9% |
| mage | nidavellir_deeps | mg_fire_orbit | 9／27 | 9.1 | 21.4% |
| mage | nidavellir_deeps | mg_fire_wall | 9／27 | 10.6 | 17.5% |
| mage | nidavellir_deeps | mg_frost_bolt | 15／27 | 7.2 | 11.0% |
| mage | nidavellir_deeps | mg_frost_nova | 9／27 | 13.1 | 13.4% |
| mage | nidavellir_deeps | mg_thunderstorm | 9／27 | 5.6 | 8.3% |

## 經驗

預設難度、所有流派的平均。局數 = 從起點練到該地圖範本的 Base／Job 等級，每局都拿這個平均（第一張地圖的新角色實際上前幾局拿得比較少，見 `balance-latest.md`）。

| 地圖 | 局數 | 本局經驗 | 結算 Base | 結算 Job | 起點 | 範本 | Base 要幾局 | Job 要幾局 |
| --- | ---: | ---: | ---: | ---: | --- | --- | ---: | ---: |
| map_ashen_marches | 18 | 8650 | 67 | 67 | Base 1／Job 0 | Base 15／Job 15 | 136.7 | 178.2 |
| map_nidavellir_deeps | 18 | 14061 | 1823 | 1823 | Base 15／Job 15 | Base 25／Job 35 | 13.1 | 45.0 |

