# 平衡矩陣

> 由 `tools/balance_matrix.gd --merge=1` 產生，不要手改。bot 帶進度範本的角色（`tools/balance_profiles.json`）跑**現行資料**；分析在 `phase-06-balance.md`。

- 產生時間：2026-12-02 19:14:42；108 局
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
| sw_weapon | 3／3 | 1／3（陣亡 10:23） | 0／3（陣亡 6:47） | 3／3 | 1／3（陣亡 10:07） | 0／3（陣亡 7:15） |
| sw_fury | 3／3 | 1／3（陣亡 8:51） | 0／3（陣亡 7:11） | 3／3 | 1／3（陣亡 11:48） | 1／3（陣亡 9:19） |
| sw_guard | 3／3 | 3／3 | 2／3（陣亡 7:12） | 3／3 | 2／3（陣亡 13:16） | 1／3（陣亡 10:30） |
| mg_fire | 3／3 | 1／3（陣亡 8:17） | 0／3（陣亡 3:32） | 3／3 | 0／3（陣亡 7:52） | 0／3（陣亡 2:56） |
| mg_frost | 3／3 | 0／3（陣亡 8:25） | 0／3（陣亡 4:44） | 3／3 | 1／3（陣亡 6:49） | 0／3（陣亡 3:19） |
| mg_arcane | 3／3 | 3／3 | 0／3（陣亡 5:49） | 3／3 | 1／3（陣亡 10:37） | 0／3（陣亡 6:00） |

## map_ashen_marches（預設難度）

| 流派 | 局數 | 開局最大 HP | Lv.10 | Lv.20 | Lv.30 | 災主登場時 | 打倒災主的時間 | 擊殺 | 最低 HP | 神祇 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| sw_weapon | 3 | 238 | 2:11 | 5:37 | 10:22 | Lv.33、Lv.33、Lv.32 | 12:18、12:16、12:20 | 3969 | 67% | god_vidar、god_surtr、god_ullr |
| sw_fury | 3 | 238 | 2:19 | 5:41 | 10:37（2） | Lv.32、Lv.28、Lv.32 | 12:33、14:42、12:26 | 3570 | 47% | god_fenrir_blood、god_vidar |
| sw_guard | 3 | 310 | 2:14 | 5:33 | 10:04 | Lv.32、Lv.32、Lv.35 | 13:55、12:50、12:38 | 4021 | 68% | god_magni、god_heimdall、god_fenrir_blood |
| mg_fire | 3 | 220 | 2:12 | 5:43 | 10:34 | Lv.31、Lv.34、Lv.32 | 12:19、12:20、12:15 | 3951 | 56% | god_muspel、god_baldr |
| mg_frost | 3 | 228 | 2:14 | 5:42 | 10:36 | Lv.32、Lv.32、Lv.32 | 12:28、12:50、12:28 | 3974 | 41% | god_skadi、god_ymir |
| mg_arcane | 3 | 220 | 2:21 | 5:51 | 10:39 | Lv.32、Lv.33、Lv.31 | 12:18、12:14、12:16 | 3928 | 76% | god_freyja、god_thor |

等級時間是有到那一級的局的平均（括號內是到達的局數）。

### map_ashen_marches 的傷害佔比（所有難度合計，前 6 名）

| 流派 | 來源（佔比） |
| --- | --- |
| sw_weapon | sw_flame_burst 31%、sw_sword_wave 30%、sw_bash 18%、sw_whirlwind 15%、sw_basic 6% |
| sw_fury | sw_basic 46%、sw_whirlwind 33%、sw_bash 8%、sw_provoke 6%、sw_blood_flurry 6% |
| sw_guard | sw_provoke 47%、sw_whirlwind 27%、sw_basic 15%、sw_shield_slam 11% |
| mg_fire | mg_fire_ball 46%、mg_fire_wall 20%、mg_basic 16%、mg_fire_bolt 11%、mg_frost_bolt 6% |
| mg_frost | mg_blizzard 42%、mg_frost_nova 18%、mg_frost_bolt 16%、mg_basic 15%、mg_fire_bolt 8% |
| mg_arcane | mg_basic 46%、mg_einherjar_bolts 32%、mg_chain_lightning 12%、mg_thunderstorm 6%、mg_fire_bolt 2%、mg_frost_bolt 1% |

## map_nidavellir_deeps（預設難度）

| 流派 | 局數 | 開局最大 HP | Lv.10 | Lv.20 | Lv.30 | 災主登場時 | 打倒災主的時間 | 擊殺 | 最低 HP | 神祇 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| sw_weapon | 3 | 347 | 2:35 | 5:45 | 10:32 | Lv.38、Lv.37、Lv.37 | 14:29、14:20、14:27 | 3364 | 46% | god_ullr |
| sw_fury | 3 | 347 | 2:31 | 5:41 | 10:20 | Lv.37、Lv.37、Lv.40 | 14:43、14:30、14:49 | 3383 | 41% | god_fenrir_blood、god_vidar |
| sw_guard | 3 | 456 | 2:32 | 5:29 | 10:02 | Lv.37、Lv.38、Lv.42 | 15:02、16:02、14:42 | 3426 | 59% | god_fenrir_blood、god_magni |
| mg_fire | 3 | 328 | 2:36 | 5:48 | 10:37 | Lv.37、Lv.36、Lv.37 | 14:25、14:08、14:19 | 3350 | 57% | god_baldr、god_muspel、god_loki |
| mg_frost | 3 | 379 | 2:35 | 5:32 | 10:03 | Lv.39、Lv.37、Lv.39 | 14:23、14:35、14:32 | 3395 | 57% | god_ymir |
| mg_arcane | 3 | 328 | 2:41 | 5:43 | 10:15 | Lv.38、Lv.38、Lv.39 | 14:17、14:13、14:35 | 3383 | 68% | god_freyja |

等級時間是有到那一級的局的平均（括號內是到達的局數）。

### map_nidavellir_deeps 的傷害佔比（所有難度合計，前 6 名）

| 流派 | 來源（佔比） |
| --- | --- |
| sw_weapon | sw_flame_burst 36%、sw_sword_wave 32%、sw_spear_thrust 15%、sw_bash 14%、sw_basic 3% |
| sw_fury | sw_whirlwind 43%、sw_basic 38%、sw_bash 7%、sw_blood_flurry 7%、sw_provoke 5% |
| sw_guard | sw_provoke 49%、sw_whirlwind 29%、sw_shield_slam 14%、sw_basic 7% |
| mg_fire | mg_fire_ball 31%、mg_basic 20%、mg_fire_orbit 19%、mg_fire_bolt 19%、mg_fire_wall 12% |
| mg_frost | mg_blizzard 38%、mg_frost_bolt 19%、mg_frost_nova 17%、mg_basic 16%、mg_fire_bolt 11% |
| mg_arcane | mg_basic 49%、mg_einherjar_bolts 23%、mg_chain_lightning 14%、mg_thunderstorm 9%、mg_fire_bolt 3%、mg_frost_bolt 1% |

## 技能的選取與傷害

學到的局 = 結束時技能欄裡有它的局（含起手技能）；佔比只算學到的局。流派固定偏好自己分支的技能，沒被偏好的技能學到的局少，不代表沒有價值。

| 職業 | 地圖 | 技能 | 學到的局 | 平均等級 | 平均傷害佔比 |
| --- | --- | --- | ---: | ---: | ---: |
| swordsman | ashen_marches | sw_bash | 15／27 | 7.8 | 16.6% |
| swordsman | ashen_marches | sw_berserk_roar | 9／27 | 3.3 | 0.0% |
| swordsman | ashen_marches | sw_blood_flurry | 9／27 | 9.6 | 7.1% |
| swordsman | ashen_marches | sw_endure | 9／27 | 7.6 | 0.0% |
| swordsman | ashen_marches | sw_flame_burst | 9／27 | 10.6 | 27.5% |
| swordsman | ashen_marches | sw_provoke | 12／27 | 9.1 | 40.7% |
| swordsman | ashen_marches | sw_shield_slam | 9／27 | 16.2 | 12.0% |
| swordsman | ashen_marches | sw_spear_thrust | 0／27 | — | — |
| swordsman | ashen_marches | sw_sword_wave | 9／27 | 9.2 | 32.9% |
| swordsman | ashen_marches | sw_whirlwind | 27／27 | 6.1 | 25.0% |
| swordsman | nidavellir_deeps | sw_bash | 15／27 | 8.3 | 13.5% |
| swordsman | nidavellir_deeps | sw_berserk_roar | 9／27 | 5.8 | 0.0% |
| swordsman | nidavellir_deeps | sw_blood_flurry | 9／27 | 12.1 | 7.4% |
| swordsman | nidavellir_deeps | sw_endure | 9／27 | 8.9 | 0.0% |
| swordsman | nidavellir_deeps | sw_flame_burst | 9／27 | 9.6 | 33.4% |
| swordsman | nidavellir_deeps | sw_provoke | 12／27 | 10.7 | 39.7% |
| swordsman | nidavellir_deeps | sw_shield_slam | 9／27 | 17.6 | 15.9% |
| swordsman | nidavellir_deeps | sw_spear_thrust | 9／27 | 7.7 | 15.8% |
| swordsman | nidavellir_deeps | sw_sword_wave | 9／27 | 10.3 | 32.7% |
| swordsman | nidavellir_deeps | sw_whirlwind | 18／27 | 8.7 | 34.0% |
| mage | ashen_marches | mg_blizzard | 9／27 | 9.6 | 44.4% |
| mage | ashen_marches | mg_chain_lightning | 9／27 | 10.7 | 12.6% |
| mage | ashen_marches | mg_einherjar_bolts | 9／27 | 10.1 | 28.7% |
| mage | ashen_marches | mg_fire_ball | 9／27 | 8.8 | 49.8% |
| mage | ashen_marches | mg_fire_bolt | 21／27 | 5.5 | 9.0% |
| mage | ashen_marches | mg_fire_orbit | 0／27 | — | — |
| mage | ashen_marches | mg_fire_wall | 9／27 | 7.8 | 18.5% |
| mage | ashen_marches | mg_frost_bolt | 24／27 | 5.0 | 8.3% |
| mage | ashen_marches | mg_frost_nova | 9／27 | 9.8 | 17.0% |
| mage | ashen_marches | mg_thunderstorm | 9／27 | 4.8 | 7.3% |
| mage | nidavellir_deeps | mg_blizzard | 9／27 | 9.2 | 39.2% |
| mage | nidavellir_deeps | mg_chain_lightning | 9／27 | 11.6 | 14.4% |
| mage | nidavellir_deeps | mg_einherjar_bolts | 9／27 | 11.6 | 22.1% |
| mage | nidavellir_deeps | mg_fire_ball | 9／27 | 7.0 | 32.2% |
| mage | nidavellir_deeps | mg_fire_bolt | 21／27 | 5.1 | 11.6% |
| mage | nidavellir_deeps | mg_fire_orbit | 9／27 | 5.3 | 20.2% |
| mage | nidavellir_deeps | mg_fire_wall | 9／27 | 7.4 | 13.9% |
| mage | nidavellir_deeps | mg_frost_bolt | 15／27 | 5.7 | 12.0% |
| mage | nidavellir_deeps | mg_frost_nova | 9／27 | 9.8 | 14.1% |
| mage | nidavellir_deeps | mg_thunderstorm | 9／27 | 5.1 | 10.1% |

## 經驗

預設難度、所有流派的平均。局數 = 從起點練到該地圖範本的 Base／Job 等級，每局都拿這個平均（第一張地圖的新角色實際上前幾局拿得比較少，見 `balance-latest.md`）。

| 地圖 | 局數 | 本局經驗 | 結算 Base | 結算 Job | 起點 | 範本 | Base 要幾局 | Job 要幾局 |
| --- | ---: | ---: | ---: | ---: | --- | --- | ---: | ---: |
| map_ashen_marches | 18 | 8715 | 67 | 67 | Base 1／Job 0 | Base 15／Job 15 | 135.8 | 177.0 |
| map_nidavellir_deeps | 18 | 13686 | 1825 | 1825 | Base 15／Job 15 | Base 25／Job 35 | 13.1 | 45.0 |

