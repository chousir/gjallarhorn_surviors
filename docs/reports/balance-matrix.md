# 平衡矩陣

> 由 `tools/balance_matrix.gd --merge=1` 產生，不要手改。bot 帶進度範本的角色（`tools/balance_profiles.json`）跑**現行資料**；分析在 `phase-06-balance.md`。

- 產生時間：2026-11-29 16:58:25；108 局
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
| sw_weapon | 3／3 | 1／3（陣亡 8:08） | 0／3（陣亡 6:42） | 3／3 | 1／3（陣亡 10:55） | 1／3（陣亡 9:34） |
| sw_fury | 2／3（陣亡 12:53） | 2／3（陣亡 8:15） | 0／3（陣亡 6:15） | 3／3 | 1／3（陣亡 5:18） | 0／3（陣亡 12:03） |
| sw_guard | 3／3 | 2／3（陣亡 8:54） | 1／3（陣亡 8:07） | 3／3 | 2／3（陣亡 11:28） | 1／3（陣亡 10:00） |
| mg_fire | 3／3 | 2／3（陣亡 7:58） | 1／3（陣亡 6:40） | 3／3 | 0／3（陣亡 8:07） | 0／3（陣亡 4:21） |
| mg_frost | 3／3 | 0／3（陣亡 9:29） | 0／3（陣亡 4:26） | 3／3 | 1／3（陣亡 8:52） | 0／3（陣亡 5:49） |
| mg_arcane | 3／3 | 2／3（陣亡 8:58） | 0／3（陣亡 5:02） | 3／3 | 1／3（陣亡 11:17） | 0／3（陣亡 4:15） |

## map_ashen_marches（預設難度）

| 流派 | 局數 | 開局最大 HP | Lv.10 | Lv.20 | Lv.30 | 災主登場時 | 打倒災主的時間 | 擊殺 | 最低 HP | 神祇 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| sw_weapon | 3 | 238 | 2:13 | 5:40 | 10:16 | Lv.32、Lv.32、Lv.33 | 12:16、12:22、12:13 | 3875 | 61% | god_ullr、god_surtr、god_tyr |
| sw_fury | 3 | 238 | 2:21 | 5:38 | 10:28（2） | Lv.32、Lv.28、Lv.32 | 12:30、12:36 | 3400 | 41% | god_fenrir_blood |
| sw_guard | 3 | 310 | 2:14 | 5:36 | 10:22 | Lv.33、Lv.32、Lv.33 | 12:39、13:27、12:31 | 3937 | 67% | god_magni、god_heimdall、god_vidar |
| mg_fire | 3 | 220 | 2:12 | 5:36 | 10:10 | Lv.34、Lv.33、Lv.33 | 12:17、12:25、12:22 | 3942 | 46% | god_muspel、god_baldr |
| mg_frost | 3 | 228 | 2:14 | 5:45 | 10:23 | Lv.32、Lv.32、Lv.32 | 12:24、12:25、12:47 | 3884 | 54% | god_ymir、god_skadi |
| mg_arcane | 3 | 220 | 2:18 | 5:40 | 10:25 | Lv.32、Lv.33、Lv.32 | 12:22、12:15、12:15 | 3891 | 36% | god_freyja、god_thor |

等級時間是有到那一級的局的平均（括號內是到達的局數）。

### map_ashen_marches 的傷害佔比（所有難度合計，前 6 名）

| 流派 | 來源（佔比） |
| --- | --- |
| sw_weapon | sw_sword_wave 41%、sw_flame_burst 21%、sw_bash 17%、sw_whirlwind 11%、sw_basic 10% |
| sw_fury | sw_basic 38%、sw_whirlwind 37%、sw_provoke 10%、sw_bash 8%、sw_blood_flurry 7% |
| sw_guard | sw_provoke 47%、sw_whirlwind 30%、sw_basic 11%、sw_shield_slam 11% |
| mg_fire | mg_fire_ball 38%、mg_fire_wall 35%、mg_basic 12%、mg_fire_bolt 10%、mg_frost_bolt 4% |
| mg_frost | mg_blizzard 43%、mg_frost_nova 18%、mg_frost_bolt 16%、mg_basic 15%、mg_fire_bolt 8% |
| mg_arcane | mg_basic 42%、mg_einherjar_bolts 38%、mg_chain_lightning 10%、mg_thunderstorm 6%、mg_fire_bolt 2%、mg_frost_bolt 1% |

## map_nidavellir_deeps（預設難度）

| 流派 | 局數 | 開局最大 HP | Lv.10 | Lv.20 | Lv.30 | 災主登場時 | 打倒災主的時間 | 擊殺 | 最低 HP | 神祇 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| sw_weapon | 3 | 347 | 2:33 | 5:46 | 10:25 | Lv.37、Lv.37、Lv.37 | 14:20、14:15、14:14 | 3347 | 60% | god_surtr、god_vidar、god_ullr |
| sw_fury | 3 | 347 | 2:39 | 5:39 | 10:12 | Lv.40、Lv.37、Lv.38 | 14:24、14:58、14:34 | 3352 | 31% | god_fenrir_blood、god_heimdall、god_vidar |
| sw_guard | 3 | 456 | 2:39 | 5:37 | 10:24 | Lv.38、Lv.37、Lv.38 | 14:48、15:40、14:54 | 3381 | 57% | god_fenrir_blood、god_magni、god_heimdall |
| mg_fire | 3 | 328 | 2:32 | 5:54 | 10:31 | Lv.37、Lv.38、Lv.37 | 14:28、14:10、14:19 | 3364 | 45% | god_muspel、god_baldr |
| mg_frost | 3 | 379 | 2:34 | 5:45 | 10:13 | Lv.38、Lv.37、Lv.39 | 14:36、15:14、14:43 | 3372 | 48% | god_ymir、god_skadi |
| mg_arcane | 3 | 328 | 2:44 | 5:54 | 10:31 | Lv.37、Lv.37、Lv.37 | 14:13、14:07、14:37 | 3358 | 39% | god_freyja、god_thor |

等級時間是有到那一級的局的平均（括號內是到達的局數）。

### map_nidavellir_deeps 的傷害佔比（所有難度合計，前 6 名）

| 流派 | 來源（佔比） |
| --- | --- |
| sw_weapon | sw_flame_burst 48%、sw_sword_wave 25%、sw_spear_thrust 12%、sw_bash 11%、sw_basic 4% |
| sw_fury | sw_whirlwind 46%、sw_basic 35%、sw_provoke 6%、sw_blood_flurry 6%、sw_bash 6% |
| sw_guard | sw_provoke 42%、sw_whirlwind 27%、sw_basic 16%、sw_shield_slam 15% |
| mg_fire | mg_fire_ball 32%、mg_fire_bolt 18%、mg_fire_orbit 18%、mg_basic 16%、mg_fire_wall 16% |
| mg_frost | mg_blizzard 47%、mg_frost_bolt 18%、mg_frost_nova 13%、mg_basic 12%、mg_fire_bolt 10% |
| mg_arcane | mg_basic 46%、mg_einherjar_bolts 29%、mg_chain_lightning 14%、mg_thunderstorm 7%、mg_fire_bolt 2%、mg_frost_bolt 2% |

## 技能的選取與傷害

學到的局 = 結束時技能欄裡有它的局（含起手技能）；佔比只算學到的局。流派固定偏好自己分支的技能，沒被偏好的技能學到的局少，不代表沒有價值。

| 職業 | 地圖 | 技能 | 學到的局 | 平均等級 | 平均傷害佔比 |
| --- | --- | --- | ---: | ---: | ---: |
| swordsman | ashen_marches | sw_bash | 15／27 | 7.3 | 17.2% |
| swordsman | ashen_marches | sw_berserk_roar | 9／27 | 3.3 | 0.0% |
| swordsman | ashen_marches | sw_blood_flurry | 9／27 | 9.9 | 7.5% |
| swordsman | ashen_marches | sw_endure | 9／27 | 7.1 | 0.0% |
| swordsman | ashen_marches | sw_flame_burst | 9／27 | 10.1 | 23.5% |
| swordsman | ashen_marches | sw_provoke | 12／27 | 8.3 | 39.9% |
| swordsman | ashen_marches | sw_shield_slam | 9／27 | 15.3 | 11.8% |
| swordsman | ashen_marches | sw_spear_thrust | 0／27 | — | — |
| swordsman | ashen_marches | sw_sword_wave | 9／27 | 8.9 | 37.3% |
| swordsman | ashen_marches | sw_whirlwind | 27／27 | 6.1 | 25.5% |
| swordsman | nidavellir_deeps | sw_bash | 15／27 | 9.5 | 12.5% |
| swordsman | nidavellir_deeps | sw_berserk_roar | 9／27 | 5.0 | 0.0% |
| swordsman | nidavellir_deeps | sw_blood_flurry | 9／27 | 11.1 | 7.7% |
| swordsman | nidavellir_deeps | sw_endure | 9／27 | 8.4 | 0.0% |
| swordsman | nidavellir_deeps | sw_flame_burst | 9／27 | 10.4 | 38.9% |
| swordsman | nidavellir_deeps | sw_provoke | 12／27 | 10.2 | 36.8% |
| swordsman | nidavellir_deeps | sw_shield_slam | 9／27 | 17.3 | 16.2% |
| swordsman | nidavellir_deeps | sw_spear_thrust | 9／27 | 8.7 | 13.9% |
| swordsman | nidavellir_deeps | sw_sword_wave | 9／27 | 10.9 | 29.1% |
| swordsman | nidavellir_deeps | sw_whirlwind | 18／27 | 7.9 | 32.1% |
| mage | ashen_marches | mg_blizzard | 9／27 | 9.4 | 45.4% |
| mage | ashen_marches | mg_chain_lightning | 9／27 | 10.1 | 11.7% |
| mage | ashen_marches | mg_einherjar_bolts | 9／27 | 9.6 | 31.9% |
| mage | ashen_marches | mg_fire_ball | 9／27 | 10.9 | 36.4% |
| mage | ashen_marches | mg_fire_bolt | 21／27 | 6.0 | 8.8% |
| mage | ashen_marches | mg_fire_orbit | 0／27 | — | — |
| mage | ashen_marches | mg_fire_wall | 9／27 | 10.6 | 32.5% |
| mage | ashen_marches | mg_frost_bolt | 24／27 | 5.2 | 8.2% |
| mage | ashen_marches | mg_frost_nova | 9／27 | 9.8 | 16.5% |
| mage | ashen_marches | mg_thunderstorm | 9／27 | 4.8 | 7.9% |
| mage | nidavellir_deeps | mg_blizzard | 9／27 | 11.8 | 49.0% |
| mage | nidavellir_deeps | mg_chain_lightning | 9／27 | 10.3 | 14.7% |
| mage | nidavellir_deeps | mg_einherjar_bolts | 9／27 | 10.6 | 22.6% |
| mage | nidavellir_deeps | mg_fire_ball | 9／27 | 7.1 | 33.1% |
| mage | nidavellir_deeps | mg_fire_bolt | 21／27 | 5.6 | 12.1% |
| mage | nidavellir_deeps | mg_fire_orbit | 9／27 | 6.0 | 16.9% |
| mage | nidavellir_deeps | mg_fire_wall | 9／27 | 8.0 | 17.4% |
| mage | nidavellir_deeps | mg_frost_bolt | 15／27 | 6.3 | 11.0% |
| mage | nidavellir_deeps | mg_frost_nova | 9／27 | 10.9 | 11.4% |
| mage | nidavellir_deeps | mg_thunderstorm | 9／27 | 4.9 | 7.8% |

## 經驗

預設難度、所有流派的平均。局數 = 從起點練到該地圖範本的 Base／Job 等級，每局都拿這個平均（第一張地圖的新角色實際上前幾局拿得比較少，見 `balance-latest.md`）。

| 地圖 | 局數 | 本局經驗 | 結算 Base | 結算 Job | 起點 | 範本 | Base 要幾局 | Job 要幾局 |
| --- | ---: | ---: | ---: | ---: | --- | --- | ---: | ---: |
| map_ashen_marches | 18 | 8763 | 66 | 66 | Base 1／Job 0 | Base 15／Job 15 | 137.3 | 178.9 |
| map_nidavellir_deeps | 18 | 13298 | 1850 | 1850 | Base 15／Job 15 | Base 25／Job 35 | 12.9 | 44.4 |

