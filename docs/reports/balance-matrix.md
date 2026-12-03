# 平衡矩陣

> 由 `tools/balance_matrix.gd --merge=1` 產生，不要手改。bot 帶進度範本的角色（`tools/balance_profiles.json`）跑**現行資料**；分析在 `phase-06-balance.md`。

- 產生時間：2026-12-03 21:18:54；108 局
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
| sw_weapon | 3／3 | 0／3（陣亡 10:15） | 1／3（陣亡 7:17） | 3／3 | 0／3（陣亡 9:12） | 0／3（陣亡 7:21） |
| sw_fury | 3／3 | 2／3（陣亡 8:01） | 0／3（陣亡 8:00） | 2／3（陣亡 10:31） | 1／3（陣亡 10:21） | 0／3（陣亡 7:00） |
| sw_guard | 3／3 | 2／3（陣亡 10:10） | 1／3（陣亡 7:02） | 3／3 | 3／3 | 0／3（陣亡 11:01） |
| mg_fire | 3／3 | 2／3（陣亡 7:46） | 1／3（陣亡 4:12） | 3／3 | 1／3（陣亡 8:18） | 0／3（陣亡 4:40） |
| mg_frost | 3／3 | 2／3（陣亡 4:47） | 0／3（陣亡 4:45） | 3／3 | 1／3（陣亡 9:50） | 0／3（陣亡 5:34） |
| mg_arcane | 3／3 | 3／3 | 0／3（陣亡 8:16） | 3／3 | 2／3（陣亡 10:18） | 0／3（陣亡 6:44） |

## map_ashen_marches（預設難度）

| 流派 | 局數 | 開局最大 HP | Lv.10 | Lv.20 | Lv.30 | 災主登場時 | 打倒災主的時間 | 擊殺 | 最低 HP | 閃避（預警／被包圍） | 神祇 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| sw_weapon | 3 | 238 | 2:13 | 5:36 | 10:29 | Lv.31、Lv.32、Lv.33 | 12:29、12:17、12:33 | 3915 | 63% | 38（2.0／36） | god_surtr、god_fenrir_blood |
| sw_fury | 3 | 238 | 2:24 | 5:45 | 10:35 | Lv.31、Lv.34、Lv.32 | 12:48、12:52、12:32 | 3719 | 58% | 68（6.0／62） | god_vidar、god_fenrir_blood |
| sw_guard | 3 | 310 | 2:17 | 5:41 | 10:36 | Lv.32、Lv.33、Lv.32 | 12:37、12:53、12:38 | 4014 | 73% | 70（5.0／65） | god_heimdall |
| mg_fire | 3 | 220 | 2:11 | 5:36 | 10:27 | Lv.31、Lv.34、Lv.33 | 12:24、12:17、12:15 | 3974 | 45% | 49（0.3／49） | god_baldr、god_muspel |
| mg_frost | 3 | 228 | 2:13 | 5:47 | 10:37 | Lv.33、Lv.33、Lv.32 | 12:18、12:32、12:23 | 3990 | 53% | 62（1.7／60） | god_ymir |
| mg_arcane | 3 | 220 | 2:21 | 6:00 | 10:32 | Lv.32、Lv.33、Lv.32 | 12:23、12:14、12:11 | 3919 | 84% | 4（0.3／4） | god_freyja、god_thor |

等級時間是有到那一級的局的平均（括號內是到達的局數）。

### map_ashen_marches 的傷害佔比（所有難度合計，前 6 名）

| 流派 | 來源（佔比） |
| --- | --- |
| sw_weapon | sw_flame_burst 32%、sw_sword_wave 29%、sw_bash 16%、sw_whirlwind 15%、sw_basic 7% |
| sw_fury | sw_basic 45%、sw_whirlwind 32%、sw_provoke 11%、sw_bash 6%、sw_blood_flurry 6% |
| sw_guard | sw_provoke 46%、sw_whirlwind 27%、sw_basic 16%、sw_shield_slam 10% |
| mg_fire | mg_fire_ball 37%、mg_fire_wall 33%、mg_basic 15%、mg_fire_bolt 10%、mg_frost_bolt 5% |
| mg_frost | mg_blizzard 43%、mg_frost_bolt 18%、mg_frost_nova 16%、mg_basic 15%、mg_fire_bolt 8% |
| mg_arcane | mg_basic 43%、mg_einherjar_bolts 32%、mg_chain_lightning 13%、mg_thunderstorm 10%、mg_fire_bolt 2%、mg_frost_bolt 1% |

## map_nidavellir_deeps（預設難度）

| 流派 | 局數 | 開局最大 HP | Lv.10 | Lv.20 | Lv.30 | 災主登場時 | 打倒災主的時間 | 擊殺 | 最低 HP | 閃避（預警／被包圍） | 神祇 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| sw_weapon | 3 | 347 | 2:34 | 5:46 | 10:26 | Lv.38、Lv.37、Lv.38 | 14:23、14:20、14:23 | 3388 | 66% | 18（5.0／13） | god_surtr、god_ullr |
| sw_fury | 3 | 347 | 2:36 | 5:42 | 10:18 | Lv.37、Lv.38 | 14:39、14:25 | 2929 | 26% | 36（6.7／30） | god_fenrir_blood、god_heimdall、god_tyr |
| sw_guard | 3 | 456 | 2:37 | 5:45 | 10:34 | Lv.37、Lv.37、Lv.37 | 15:10、15:15、14:59 | 3455 | 72% | 62（6.7／56） | god_fenrir_blood、god_heimdall |
| mg_fire | 3 | 328 | 2:32 | 5:45 | 10:32 | Lv.37、Lv.37、Lv.36 | 14:20、14:15、14:19 | 3378 | 44% | 21（4.3／17） | god_muspel、god_baldr |
| mg_frost | 3 | 379 | 2:33 | 5:31 | 10:06 | Lv.40、Lv.37、Lv.40 | 14:24、14:31、14:42 | 3409 | 63% | 38（5.3／32） | god_ymir |
| mg_arcane | 3 | 328 | 2:43 | 5:54 | 10:29 | Lv.37、Lv.37、Lv.38 | 14:23、14:25、14:26 | 3388 | 79% | 5（2.7／3） | god_odin |

等級時間是有到那一級的局的平均（括號內是到達的局數）。

### map_nidavellir_deeps 的傷害佔比（所有難度合計，前 6 名）

| 流派 | 來源（佔比） |
| --- | --- |
| sw_weapon | sw_flame_burst 34%、sw_sword_wave 28%、sw_spear_thrust 17%、sw_bash 14%、sw_basic 7% |
| sw_fury | sw_whirlwind 48%、sw_basic 29%、sw_bash 10%、sw_blood_flurry 7%、sw_provoke 5% |
| sw_guard | sw_provoke 47%、sw_whirlwind 27%、sw_shield_slam 14%、sw_basic 12% |
| mg_fire | mg_fire_ball 30%、mg_fire_wall 19%、mg_fire_orbit 18%、mg_fire_bolt 17%、mg_basic 16% |
| mg_frost | mg_blizzard 43%、mg_frost_bolt 19%、mg_frost_nova 15%、mg_basic 14%、mg_fire_bolt 9% |
| mg_arcane | mg_basic 48%、mg_einherjar_bolts 24%、mg_chain_lightning 13%、mg_thunderstorm 9%、mg_fire_bolt 4%、mg_frost_bolt 2% |

## 技能的選取與傷害

學到的局 = 結束時技能欄裡有它的局（含起手技能）；佔比只算學到的局。流派固定偏好自己分支的技能，沒被偏好的技能學到的局少，不代表沒有價值。

| 職業 | 地圖 | 技能 | 學到的局 | 平均等級 | 平均傷害佔比 |
| --- | --- | --- | ---: | ---: | ---: |
| swordsman | ashen_marches | sw_bash | 15／27 | 8.2 | 15.2% |
| swordsman | ashen_marches | sw_berserk_roar | 9／27 | 4.0 | 0.0% |
| swordsman | ashen_marches | sw_blood_flurry | 9／27 | 10.2 | 6.2% |
| swordsman | ashen_marches | sw_endure | 9／27 | 6.3 | 0.0% |
| swordsman | ashen_marches | sw_flame_burst | 9／27 | 11.7 | 29.9% |
| swordsman | ashen_marches | sw_provoke | 12／27 | 8.3 | 42.0% |
| swordsman | ashen_marches | sw_shield_slam | 9／27 | 15.0 | 11.4% |
| swordsman | ashen_marches | sw_spear_thrust | 0／27 | — | — |
| swordsman | ashen_marches | sw_sword_wave | 9／27 | 9.1 | 30.2% |
| swordsman | ashen_marches | sw_whirlwind | 27／27 | 6.2 | 24.2% |
| swordsman | nidavellir_deeps | sw_bash | 15／27 | 7.9 | 14.2% |
| swordsman | nidavellir_deeps | sw_berserk_roar | 9／27 | 3.8 | 0.0% |
| swordsman | nidavellir_deeps | sw_blood_flurry | 9／27 | 10.7 | 8.3% |
| swordsman | nidavellir_deeps | sw_endure | 9／27 | 8.9 | 0.0% |
| swordsman | nidavellir_deeps | sw_flame_burst | 9／27 | 9.4 | 34.4% |
| swordsman | nidavellir_deeps | sw_provoke | 12／27 | 10.3 | 39.8% |
| swordsman | nidavellir_deeps | sw_shield_slam | 9／27 | 17.3 | 15.1% |
| swordsman | nidavellir_deeps | sw_spear_thrust | 9／27 | 7.3 | 17.4% |
| swordsman | nidavellir_deeps | sw_sword_wave | 9／27 | 9.4 | 28.3% |
| swordsman | nidavellir_deeps | sw_whirlwind | 18／27 | 7.6 | 34.5% |
| mage | ashen_marches | mg_blizzard | 9／27 | 9.2 | 45.0% |
| mage | ashen_marches | mg_chain_lightning | 9／27 | 11.6 | 12.7% |
| mage | ashen_marches | mg_einherjar_bolts | 9／27 | 11.3 | 29.3% |
| mage | ashen_marches | mg_fire_ball | 9／27 | 9.6 | 40.7% |
| mage | ashen_marches | mg_fire_bolt | 21／27 | 6.2 | 9.5% |
| mage | ashen_marches | mg_fire_orbit | 0／27 | — | — |
| mage | ashen_marches | mg_fire_wall | 9／27 | 9.4 | 26.4% |
| mage | ashen_marches | mg_frost_bolt | 24／27 | 5.1 | 8.3% |
| mage | ashen_marches | mg_frost_nova | 9／27 | 9.9 | 13.6% |
| mage | ashen_marches | mg_thunderstorm | 9／27 | 4.9 | 7.9% |
| mage | nidavellir_deeps | mg_blizzard | 9／27 | 12.1 | 44.0% |
| mage | nidavellir_deeps | mg_chain_lightning | 9／27 | 12.0 | 14.7% |
| mage | nidavellir_deeps | mg_einherjar_bolts | 9／27 | 11.7 | 21.7% |
| mage | nidavellir_deeps | mg_fire_ball | 9／27 | 8.1 | 31.3% |
| mage | nidavellir_deeps | mg_fire_bolt | 21／27 | 5.8 | 11.5% |
| mage | nidavellir_deeps | mg_fire_orbit | 9／27 | 6.7 | 19.8% |
| mage | nidavellir_deeps | mg_fire_wall | 9／27 | 8.7 | 17.7% |
| mage | nidavellir_deeps | mg_frost_bolt | 15／27 | 6.7 | 12.0% |
| mage | nidavellir_deeps | mg_frost_nova | 9／27 | 11.0 | 14.0% |
| mage | nidavellir_deeps | mg_thunderstorm | 9／27 | 5.7 | 9.6% |

## 經驗

預設難度、所有流派的平均。局數 = 從起點練到該地圖範本的 Base／Job 等級，每局都拿這個平均（第一張地圖的新角色實際上前幾局拿得比較少，見 `balance-latest.md`）。

| 地圖 | 局數 | 本局經驗 | 結算 Base | 結算 Job | 起點 | 範本 | Base 要幾局 | Job 要幾局 |
| --- | ---: | ---: | ---: | ---: | --- | --- | ---: | ---: |
| map_ashen_marches | 18 | 8833 | 67 | 67 | Base 1／Job 0 | Base 15／Job 15 | 135.6 | 176.7 |
| map_nidavellir_deeps | 18 | 12910 | 1743 | 1743 | Base 15／Job 15 | Base 25／Job 35 | 13.7 | 47.1 |

