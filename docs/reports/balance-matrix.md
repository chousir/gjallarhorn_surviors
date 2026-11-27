# 平衡矩陣

> 由 `tools/balance_matrix.gd --merge=1` 產生，不要手改。bot 帶進度範本的角色（`tools/balance_profiles.json`）跑**現行資料**；分析在 `phase-06-balance.md`。

- 產生時間：2026-11-27 20:34:16；108 局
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
| sw_weapon | 3／3 | 0／3（陣亡 9:15） | 0／3（陣亡 4:47） | 1／3（陣亡 13:43） | 0／3（陣亡 12:17） | 0／3（陣亡 4:42） |
| sw_fury | 3／3 | 3／3 | 2／3（陣亡 7:33） | 3／3 | 2／3（陣亡 13:51） | 3／3 |
| sw_guard | 2／3（陣亡 13:26） | 1／3（陣亡 10:31） | 1／3（陣亡 4:14） | 2／3（陣亡 16:08） | 0／3（陣亡 11:25） | 0／3（陣亡 6:15） |
| mg_fire | 3／3 | 2／3（陣亡 7:54） | 0／3（陣亡 5:03） | 1／3（陣亡 10:22） | 0／3（陣亡 5:00） | 0／3（陣亡 3:53） |
| mg_frost | 2／3（陣亡 12:41） | 0／3（陣亡 6:50） | 0／3（陣亡 5:08） | 0／3（陣亡 13:22） | 0／3（陣亡 8:17） | 0／3（陣亡 3:58） |
| mg_arcane | 3／3 | 1／3（陣亡 10:35） | 0／3（陣亡 4:18） | 3／3 | 0／3（陣亡 10:18） | 0／3（陣亡 4:18） |

## map_ashen_marches（預設難度）

| 流派 | 局數 | 開局最大 HP | Lv.10 | Lv.20 | Lv.30 | 災主登場時 | 打倒災主的時間 | 擊殺 | 最低 HP | 神祇 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| sw_weapon | 3 | 238 | 2:13 | 5:46 | 10:48 | Lv.31、Lv.31、Lv.32 | 12:15、12:20、12:17 | 3890 | 63% | god_surtr、god_tyr |
| sw_fury | 3 | 238 | 2:13 | 5:46 | 10:24（2） | Lv.32、Lv.26、Lv.33 | 12:31、12:36、12:39 | 3447 | 48% | god_vidar、god_fenrir_blood |
| sw_guard | 3 | 310 | 2:19 | 5:52 | 11:04 | Lv.32、Lv.31、Lv.31 | 14:38、13:09 | 4059 | 16% | god_magni、god_tyr、god_vidar |
| mg_fire | 3 | 220 | 2:13 | 5:50 | 10:28 | Lv.31、Lv.32、Lv.34 | 12:22、12:25、12:13 | 3918 | 45% | god_muspel、god_baldr |
| mg_frost | 3 | 228 | 2:11 | 5:55 | 10:51 | Lv.31、Lv.31、Lv.31 | 12:20、12:22 | 3959 | 38% | god_skadi、god_ymir |
| mg_arcane | 3 | 220 | 2:15 | 5:55 | 10:51 | Lv.32、Lv.32、Lv.31 | 12:17、12:17、12:13 | 3944 | 56% | god_freyja、god_thor |

等級時間是有到那一級的局的平均（括號內是到達的局數）。

### map_ashen_marches 的傷害佔比（所有難度合計，前 6 名）

| 流派 | 來源（佔比） |
| --- | --- |
| sw_weapon | sw_flame_burst 34%、sw_sword_wave 25%、sw_bash 21%、sw_whirlwind 10%、sw_basic 6%、sw_provoke 4% |
| sw_fury | sw_basic 68%、sw_whirlwind 20%、sw_bash 7%、sw_blood_flurry 6% |
| sw_guard | sw_provoke 51%、sw_whirlwind 24%、sw_shield_slam 13%、sw_basic 11%、sw_bash 1% |
| mg_fire | mg_fire_ball 38%、mg_fire_wall 26%、mg_basic 12%、mg_einherjar_bolts 11%、mg_fire_bolt 11%、mg_frost_bolt 1% |
| mg_frost | mg_blizzard 36%、mg_frost_bolt 21%、mg_einherjar_bolts 15%、mg_basic 14%、mg_frost_nova 10%、mg_fire_bolt 3% |
| mg_arcane | mg_basic 48%、mg_einherjar_bolts 28%、mg_chain_lightning 14%、mg_thunderstorm 8%、mg_frost_bolt 2%、mg_fire_bolt 0% |

## map_nidavellir_deeps（預設難度）

| 流派 | 局數 | 開局最大 HP | Lv.10 | Lv.20 | Lv.30 | 災主登場時 | 打倒災主的時間 | 擊殺 | 最低 HP | 神祇 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| sw_weapon | 3 | 347 | 2:42 | 5:58 | 10:52（2） | Lv.36、Lv.35 | 15:07 | 2705 | 7% | god_tyr、god_vidar |
| sw_fury | 3 | 347 | 2:40 | 6:29 | 11:43 | Lv.34、Lv.32、Lv.35 | 14:36、14:35、14:46 | 2711 | 25% | god_tyr、god_fenrir_blood、god_vidar |
| sw_guard | 3 | 456 | 2:47 | 6:22 | 12:24 | Lv.28、Lv.37、Lv.34 | 15:25、15:02 | 2574 | 21% | god_vidar |
| mg_fire | 3 | 328 | 2:40 | 6:06 | 10:59（1） | Lv.36 | 14:24 | 2205 | 15% | god_muspel、god_loki |
| mg_frost | 3 | 379 | 2:43 | 6:05 | 12:32（2） | Lv.27、Lv.27 | — | 2280 | 8% | god_skadi、god_odin |
| mg_arcane | 3 | 328 | 2:41 | 6:19 | 11:15 | Lv.35、Lv.35、Lv.34 | 14:13、14:24、14:21 | 2901 | 35% | god_thor、god_odin |

等級時間是有到那一級的局的平均（括號內是到達的局數）。

### map_nidavellir_deeps 的傷害佔比（所有難度合計，前 6 名）

| 流派 | 來源（佔比） |
| --- | --- |
| sw_weapon | sw_sword_wave 26%、sw_flame_burst 26%、sw_spear_thrust 22%、sw_bash 16%、sw_whirlwind 6%、sw_basic 5% |
| sw_fury | sw_basic 43%、sw_whirlwind 40%、sw_bash 9%、sw_blood_flurry 7% |
| sw_guard | sw_provoke 37%、sw_shield_slam 21%、sw_basic 19%、sw_whirlwind 18%、sw_bash 5% |
| mg_fire | mg_fire_ball 24%、mg_basic 19%、mg_fire_wall 18%、mg_fire_orbit 14%、mg_fire_bolt 14%、mg_einherjar_bolts 6% |
| mg_frost | mg_blizzard 36%、mg_einherjar_bolts 22%、mg_frost_bolt 19%、mg_basic 16%、mg_frost_nova 4%、mg_fire_bolt 3% |
| mg_arcane | mg_basic 49%、mg_einherjar_bolts 23%、mg_chain_lightning 17%、mg_thunderstorm 8%、mg_frost_bolt 2%、mg_fire_bolt 1% |

## 技能的選取與傷害

學到的局 = 結束時技能欄裡有它的局（含起手技能）；佔比只算學到的局。流派固定偏好自己分支的技能，沒被偏好的技能學到的局少，不代表沒有價值。

| 職業 | 地圖 | 技能 | 學到的局 | 平均等級 | 平均傷害佔比 |
| --- | --- | --- | ---: | ---: | ---: |
| swordsman | ashen_marches | sw_bash | 21／27 | 6.0 | 14.3% |
| swordsman | ashen_marches | sw_berserk_roar | 9／27 | 4.7 | 0.0% |
| swordsman | ashen_marches | sw_blood_flurry | 9／27 | 11.1 | 7.1% |
| swordsman | ashen_marches | sw_endure | 9／27 | 6.6 | 0.0% |
| swordsman | ashen_marches | sw_flame_burst | 9／27 | 9.2 | 31.2% |
| swordsman | ashen_marches | sw_provoke | 12／27 | 7.7 | 43.3% |
| swordsman | ashen_marches | sw_shield_slam | 9／27 | 14.4 | 13.7% |
| swordsman | ashen_marches | sw_spear_thrust | 0／27 | — | — |
| swordsman | ashen_marches | sw_sword_wave | 9／27 | 6.9 | 23.7% |
| swordsman | ashen_marches | sw_whirlwind | 21／27 | 6.7 | 22.0% |
| swordsman | nidavellir_deeps | sw_bash | 21／27 | 5.6 | 13.9% |
| swordsman | nidavellir_deeps | sw_berserk_roar | 9／27 | 5.7 | 0.0% |
| swordsman | nidavellir_deeps | sw_blood_flurry | 9／27 | 13.1 | 8.9% |
| swordsman | nidavellir_deeps | sw_endure | 9／27 | 6.3 | 0.0% |
| swordsman | nidavellir_deeps | sw_flame_burst | 6／27 | 9.5 | 32.7% |
| swordsman | nidavellir_deeps | sw_provoke | 9／27 | 8.6 | 40.0% |
| swordsman | nidavellir_deeps | sw_shield_slam | 9／27 | 13.1 | 19.4% |
| swordsman | nidavellir_deeps | sw_spear_thrust | 9／27 | 7.6 | 23.0% |
| swordsman | nidavellir_deeps | sw_sword_wave | 9／27 | 7.8 | 28.0% |
| swordsman | nidavellir_deeps | sw_whirlwind | 18／27 | 8.2 | 30.5% |
| mage | ashen_marches | mg_blizzard | 9／27 | 8.1 | 38.2% |
| mage | ashen_marches | mg_chain_lightning | 9／27 | 12.1 | 14.7% |
| mage | ashen_marches | mg_einherjar_bolts | 21／27 | 6.9 | 24.1% |
| mage | ashen_marches | mg_fire_ball | 9／27 | 6.8 | 38.7% |
| mage | ashen_marches | mg_fire_bolt | 18／27 | 6.1 | 6.7% |
| mage | ashen_marches | mg_fire_orbit | 0／27 | — | — |
| mage | ashen_marches | mg_fire_wall | 9／27 | 10.1 | 25.6% |
| mage | ashen_marches | mg_frost_bolt | 15／27 | 6.8 | 12.6% |
| mage | ashen_marches | mg_frost_nova | 6／27 | 10.2 | 15.5% |
| mage | ashen_marches | mg_thunderstorm | 9／27 | 3.8 | 9.9% |
| mage | nidavellir_deeps | mg_blizzard | 9／27 | 7.4 | 37.2% |
| mage | nidavellir_deeps | mg_chain_lightning | 9／27 | 11.3 | 17.3% |
| mage | nidavellir_deeps | mg_einherjar_bolts | 18／27 | 6.3 | 22.5% |
| mage | nidavellir_deeps | mg_fire_ball | 6／27 | 5.7 | 40.0% |
| mage | nidavellir_deeps | mg_fire_bolt | 18／27 | 3.6 | 7.9% |
| mage | nidavellir_deeps | mg_fire_orbit | 6／27 | 6.3 | 20.5% |
| mage | nidavellir_deeps | mg_fire_wall | 9／27 | 7.1 | 16.1% |
| mage | nidavellir_deeps | mg_frost_bolt | 15／27 | 7.1 | 15.2% |
| mage | nidavellir_deeps | mg_frost_nova | 6／27 | 8.3 | 7.8% |
| mage | nidavellir_deeps | mg_thunderstorm | 9／27 | 4.1 | 10.0% |

## 經驗

預設難度、所有流派的平均。局數 = 從起點練到該地圖範本的 Base／Job 等級，每局都拿這個平均（第一張地圖的新角色實際上前幾局拿得比較少，見 `balance-latest.md`）。

| 地圖 | 局數 | 本局經驗 | 結算 Base | 結算 Job | 起點 | 範本 | Base 要幾局 | Job 要幾局 |
| --- | ---: | ---: | ---: | ---: | --- | --- | ---: | ---: |
| map_ashen_marches | 18 | 8403 | 3592 | 3592 | Base 1／Job 0 | Base 15／Job 15 | 2.5 | 3.3 |
| map_nidavellir_deeps | 18 | 9614 | 3882 | 3882 | Base 15／Job 15 | Base 25／Job 35 | 6.2 | 21.1 |

