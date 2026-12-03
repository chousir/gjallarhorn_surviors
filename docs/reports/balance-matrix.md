# 平衡矩陣

> 由 `tools/balance_matrix.gd --merge=1` 產生，不要手改。bot 帶進度範本的角色（`tools/balance_profiles.json`）跑**現行資料**；分析在 `phase-06-balance.md`。

- 產生時間：2026-12-04 03:24:45；108 局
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
| sw_weapon | 3／3 | 2／3（陣亡 9:15） | 1／3（陣亡 5:47） | 3／3 | 0／3（陣亡 10:04） | 1／3（陣亡 5:21） |
| sw_fury | 2／3（陣亡 12:35） | 2／3（陣亡 10:34） | 1／3（陣亡 8:23） | 3／3 | 1／3（陣亡 9:54） | 1／3（陣亡 10:01） |
| sw_guard | 3／3 | 3／3 | 0／3（陣亡 9:16） | 3／3 | 3／3 | 1／3（陣亡 10:05） |
| mg_fire | 3／3 | 2／3（陣亡 10:25） | 1／3（陣亡 2:36） | 3／3 | 0／3（陣亡 11:24） | 0／3（陣亡 6:01） |
| mg_frost | 3／3 | 2／3（陣亡 9:22） | 0／3（陣亡 6:58） | 3／3 | 2／3（陣亡 10:27） | 0／3（陣亡 4:46） |
| mg_arcane | 3／3 | 1／3（陣亡 10:41） | 0／3（陣亡 8:18） | 3／3 | 3／3 | 0／3（陣亡 3:14） |

## map_ashen_marches（預設難度）

| 流派 | 局數 | 開局最大 HP | Lv.10 | Lv.20 | Lv.30 | 災主登場時 | 打倒災主的時間 | 擊殺 | 最低 HP | 閃避（預警／被包圍） | 神祇 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| sw_weapon | 3 | 238 | 2:13 | 5:33 | 10:25 | Lv.32、Lv.33、Lv.32 | 12:21、12:18、12:33 | 3928 | 57% | 37（0.3／36） | god_surtr |
| sw_fury | 3 | 238 | 2:24 | 5:54 | 10:25（2） | Lv.32、Lv.28、Lv.33 | 12:24、12:26 | 3324 | 43% | 61（3.3／57） | god_vidar、god_fenrir_blood |
| sw_guard | 3 | 310 | 2:17 | 5:47 | 10:40 | Lv.33、Lv.32、Lv.31 | 12:40、12:45、12:44 | 3984 | 71% | 78（4.3／73） | god_heimdall |
| mg_fire | 3 | 220 | 2:11 | 5:31 | 9:56 | Lv.33、Lv.34、Lv.32 | 12:25、12:19、12:26 | 3964 | 50% | 49（0.7／48） | god_baldr |
| mg_frost | 3 | 228 | 2:12 | 5:36 | 10:15 | Lv.32、Lv.32、Lv.35 | 12:35、12:37、12:23 | 3970 | 53% | 65（1.3／64） | god_ymir、god_skadi |
| mg_arcane | 3 | 220 | 2:16 | 5:49 | 10:39 | Lv.32、Lv.31、Lv.34 | 12:15、12:17、12:15 | 3908 | 82% | 5（0.3／5） | god_freyja、god_odin |

等級時間是有到那一級的局的平均（括號內是到達的局數）。

### map_ashen_marches 的傷害佔比（所有難度合計，前 6 名）

| 流派 | 來源（佔比） |
| --- | --- |
| sw_weapon | sw_flame_burst 35%、sw_sword_wave 31%、sw_bash 16%、sw_whirlwind 14%、sw_basic 4% |
| sw_fury | sw_basic 46%、sw_whirlwind 32%、sw_provoke 11%、sw_bash 5%、sw_blood_flurry 5% |
| sw_guard | sw_provoke 47%、sw_whirlwind 28%、sw_basic 14%、sw_shield_slam 11% |
| mg_fire | mg_fire_ball 40%、mg_fire_wall 34%、mg_basic 11%、mg_fire_bolt 10%、mg_frost_bolt 4% |
| mg_frost | mg_blizzard 42%、mg_frost_nova 20%、mg_frost_bolt 16%、mg_basic 13%、mg_fire_bolt 9% |
| mg_arcane | mg_basic 43%、mg_einherjar_bolts 39%、mg_chain_lightning 9%、mg_thunderstorm 6%、mg_fire_bolt 2%、mg_frost_bolt 1% |

## map_nidavellir_deeps（預設難度）

| 流派 | 局數 | 開局最大 HP | Lv.10 | Lv.20 | Lv.30 | 災主登場時 | 打倒災主的時間 | 擊殺 | 最低 HP | 閃避（預警／被包圍） | 神祇 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| sw_weapon | 3 | 347 | 2:32 | 5:48 | 10:30 | Lv.37、Lv.37、Lv.36 | 14:21、14:21、14:31 | 3398 | 57% | 30（5.3／25） | god_tyr、god_ullr |
| sw_fury | 3 | 347 | 2:36 | 5:41 | 10:32 | Lv.37、Lv.36、Lv.39 | 14:41、14:24、14:47 | 3348 | 46% | 41（9.3／31） | god_fenrir_blood、god_vidar |
| sw_guard | 3 | 456 | 2:37 | 5:45 | 10:33 | Lv.37、Lv.37、Lv.37 | 14:44、15:51、14:50 | 3438 | 76% | 69（9.0／60） | god_heimdall、god_fenrir_blood、god_magni |
| mg_fire | 3 | 328 | 2:33 | 5:43 | 10:25 | Lv.37、Lv.38、Lv.37 | 14:25、14:19、14:17 | 3395 | 60% | 17（4.0／13） | god_baldr、god_muspel |
| mg_frost | 3 | 379 | 2:37 | 5:36 | 10:10 | Lv.37、Lv.36、Lv.41 | 14:28、14:52、14:58 | 3408 | 60% | 41（5.0／36） | god_ymir、god_skadi |
| mg_arcane | 3 | 328 | 2:36 | 5:48 | 10:12 | Lv.39、Lv.38、Lv.38 | 14:30、14:14、14:18 | 3409 | 71% | 7（5.0／2） | god_thor、god_odin |

等級時間是有到那一級的局的平均（括號內是到達的局數）。

### map_nidavellir_deeps 的傷害佔比（所有難度合計，前 6 名）

| 流派 | 來源（佔比） |
| --- | --- |
| sw_weapon | sw_flame_burst 45%、sw_sword_wave 25%、sw_spear_thrust 13%、sw_bash 13%、sw_basic 4% |
| sw_fury | sw_basic 41%、sw_whirlwind 39%、sw_provoke 10%、sw_blood_flurry 6%、sw_bash 4% |
| sw_guard | sw_provoke 48%、sw_whirlwind 27%、sw_shield_slam 15%、sw_basic 11% |
| mg_fire | mg_fire_ball 33%、mg_fire_orbit 21%、mg_fire_bolt 18%、mg_basic 15%、mg_fire_wall 14% |
| mg_frost | mg_blizzard 45%、mg_frost_bolt 17%、mg_frost_nova 16%、mg_basic 12%、mg_fire_bolt 11% |
| mg_arcane | mg_basic 51%、mg_einherjar_bolts 25%、mg_chain_lightning 12%、mg_thunderstorm 8%、mg_fire_bolt 3%、mg_frost_bolt 2% |

## 技能的選取與傷害

學到的局 = 結束時技能欄裡有它的局（含起手技能）；佔比只算學到的局。流派固定偏好自己分支的技能，沒被偏好的技能學到的局少，不代表沒有價值。

| 職業 | 地圖 | 技能 | 學到的局 | 平均等級 | 平均傷害佔比 |
| --- | --- | --- | ---: | ---: | ---: |
| swordsman | ashen_marches | sw_bash | 15／27 | 7.9 | 15.2% |
| swordsman | ashen_marches | sw_berserk_roar | 9／27 | 4.4 | 0.0% |
| swordsman | ashen_marches | sw_blood_flurry | 9／27 | 10.6 | 6.4% |
| swordsman | ashen_marches | sw_endure | 9／27 | 6.7 | 0.0% |
| swordsman | ashen_marches | sw_flame_burst | 9／27 | 11.0 | 30.7% |
| swordsman | ashen_marches | sw_provoke | 12／27 | 9.1 | 42.3% |
| swordsman | ashen_marches | sw_shield_slam | 9／27 | 15.3 | 11.5% |
| swordsman | ashen_marches | sw_spear_thrust | 0／27 | — | — |
| swordsman | ashen_marches | sw_sword_wave | 9／27 | 9.2 | 32.4% |
| swordsman | ashen_marches | sw_whirlwind | 27／27 | 6.3 | 24.1% |
| swordsman | nidavellir_deeps | sw_bash | 15／27 | 8.4 | 13.0% |
| swordsman | nidavellir_deeps | sw_berserk_roar | 9／27 | 5.6 | 0.0% |
| swordsman | nidavellir_deeps | sw_blood_flurry | 9／27 | 11.7 | 7.3% |
| swordsman | nidavellir_deeps | sw_endure | 9／27 | 8.7 | 0.0% |
| swordsman | nidavellir_deeps | sw_flame_burst | 9／27 | 9.3 | 38.0% |
| swordsman | nidavellir_deeps | sw_provoke | 12／27 | 11.0 | 40.7% |
| swordsman | nidavellir_deeps | sw_shield_slam | 9／27 | 17.3 | 15.3% |
| swordsman | nidavellir_deeps | sw_spear_thrust | 9／27 | 7.6 | 15.7% |
| swordsman | nidavellir_deeps | sw_sword_wave | 9／27 | 9.7 | 27.2% |
| swordsman | nidavellir_deeps | sw_whirlwind | 18／27 | 8.5 | 31.5% |
| mage | ashen_marches | mg_blizzard | 9／27 | 11.6 | 41.5% |
| mage | ashen_marches | mg_chain_lightning | 9／27 | 11.8 | 9.7% |
| mage | ashen_marches | mg_einherjar_bolts | 9／27 | 11.4 | 34.4% |
| mage | ashen_marches | mg_fire_ball | 9／27 | 9.8 | 45.5% |
| mage | ashen_marches | mg_fire_bolt | 21／27 | 6.2 | 10.2% |
| mage | ashen_marches | mg_fire_orbit | 0／27 | — | — |
| mage | ashen_marches | mg_fire_wall | 9／27 | 9.2 | 24.5% |
| mage | ashen_marches | mg_frost_bolt | 24／27 | 5.0 | 8.2% |
| mage | ashen_marches | mg_frost_nova | 9／27 | 11.6 | 18.1% |
| mage | ashen_marches | mg_thunderstorm | 9／27 | 4.9 | 5.9% |
| mage | nidavellir_deeps | mg_blizzard | 9／27 | 12.0 | 44.8% |
| mage | nidavellir_deeps | mg_chain_lightning | 9／27 | 11.3 | 13.4% |
| mage | nidavellir_deeps | mg_einherjar_bolts | 9／27 | 11.1 | 22.4% |
| mage | nidavellir_deeps | mg_fire_ball | 9／27 | 8.7 | 33.1% |
| mage | nidavellir_deeps | mg_fire_bolt | 21／27 | 6.2 | 13.0% |
| mage | nidavellir_deeps | mg_fire_orbit | 9／27 | 7.4 | 20.8% |
| mage | nidavellir_deeps | mg_fire_wall | 9／27 | 9.6 | 14.5% |
| mage | nidavellir_deeps | mg_frost_bolt | 14／27 | 6.9 | 11.8% |
| mage | nidavellir_deeps | mg_frost_nova | 9／27 | 11.3 | 14.3% |
| mage | nidavellir_deeps | mg_thunderstorm | 9／27 | 5.6 | 7.4% |

## 經驗

預設難度、所有流派的平均。局數 = 從起點練到該地圖範本的 Base／Job 等級，每局都拿這個平均（第一張地圖的新角色實際上前幾局拿得比較少，見 `balance-latest.md`）。

| 地圖 | 局數 | 本局經驗 | 結算 Base | 結算 Job | 起點 | 範本 | Base 要幾局 | Job 要幾局 |
| --- | ---: | ---: | ---: | ---: | --- | --- | ---: | ---: |
| map_ashen_marches | 18 | 8810 | 66 | 66 | Base 1／Job 0 | Base 15／Job 15 | 138.1 | 180.0 |
| map_nidavellir_deeps | 18 | 13547 | 1870 | 1870 | Base 15／Job 15 | Base 25／Job 35 | 12.8 | 43.9 |

