# 平衡矩陣

> 由 `tools/balance_matrix.gd --merge=1` 產生，不要手改。bot 帶進度範本的角色（`tools/balance_profiles.json`）跑**現行資料**；分析在 `phase-06-balance.md`。

- 產生時間：2026-12-08 11:17:50；108 局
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
| sw_weapon | 3／3 | 2／3（陣亡 8:39） | 0／3（陣亡 7:41） | 3／3 | 1／3（陣亡 8:55） | 0／3（陣亡 7:47） |
| sw_fury | 2／3（活到上限 1） | 1／3（陣亡 11:36） | 0／3（陣亡 7:42） | 3／3 | 2／3（陣亡 9:53） | 0／3（陣亡 7:07） |
| sw_guard | 2／3（活到上限 1） | 0／3（活到上限 2、陣亡 10:04） | 1／3（活到上限 1、陣亡 5:24） | 1／3（活到上限 2） | 1／3（活到上限 1、陣亡 12:25） | 0／3（陣亡 9:17） |
| mg_fire | 3／3 | 1／3（陣亡 9:18） | 0／3（陣亡 3:45） | 3／3 | 0／3（陣亡 7:54） | 0／3（陣亡 4:26） |
| mg_frost | 3／3 | 0／3（陣亡 7:46） | 0／3（陣亡 5:43） | 3／3 | 0／3（陣亡 11:26） | 0／3（陣亡 7:55） |
| mg_arcane | 3／3 | 3／3 | 0／3（陣亡 5:54） | 3／3 | 2／3（陣亡 10:31） | 0／3（陣亡 6:43） |

## map_ashen_marches（預設難度）

| 流派 | 局數 | 開局最大 HP | Lv.10 | Lv.20 | Lv.30 | 災主登場時 | 打倒災主的時間 | 擊殺 | 最低 HP | 閃避（預警／被包圍） | 神祇 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| sw_weapon | 3 | 335 | 2:10 | 5:35 | 10:03 | Lv.33、Lv.35、Lv.33 | 13:33、12:51、13:19 | 3988 | 53% | 49（11.3／38） | god_vidar、god_tyr、god_surtr |
| sw_fury | 3 | 335 | 2:13 | 6:03 | 11:48 | Lv.28、Lv.31、Lv.35 | 15:56、14:26 | 3776 | 62% | 78（31.7／47） | god_tyr、god_vidar、god_fenrir_blood |
| sw_guard | 3 | 352 | 2:14 | 5:52 | 10:42 | Lv.31、Lv.32、Lv.32 | 15:46、15:50 | 4169 | 69% | 100（36.7／63） | god_heimdall、god_vidar、god_fenrir_blood |
| mg_fire | 3 | 298 | 2:11 | 5:46 | 10:21 | Lv.34、Lv.33、Lv.31 | 12:57、13:07、13:13 | 4019 | 56% | 59（5.7／53） | god_baldr |
| mg_frost | 3 | 309 | 2:11 | 5:39 | 9:58 | Lv.32、Lv.34、Lv.35 | 13:23、16:16、15:07 | 4120 | 43% | 68（12.7／56） | god_skadi、god_ymir |
| mg_arcane | 3 | 298 | 2:15 | 6:04 | 10:48 | Lv.32、Lv.33、Lv.32 | 13:22、12:48、13:02 | 4003 | 58% | 15（5.0／10） | god_thor |

等級時間是有到那一級的局的平均（括號內是到達的局數）。

### map_ashen_marches 的傷害佔比（所有難度合計，前 6 名）

| 流派 | 來源（佔比） |
| --- | --- |
| sw_weapon | sw_sword_wave 35%、sw_flame_burst 28%、sw_bash 18%、sw_whirlwind 13%、sw_basic 6% |
| sw_fury | sw_whirlwind 37%、sw_basic 34%、sw_provoke 10%、sw_blood_flurry 10%、sw_bash 8% |
| sw_guard | sw_provoke 52%、sw_whirlwind 27%、sw_shield_slam 11%、sw_basic 11% |
| mg_fire | mg_fire_ball 48%、mg_fire_wall 18%、mg_basic 16%、mg_fire_bolt 12%、mg_frost_bolt 6% |
| mg_frost | mg_blizzard 37%、mg_frost_bolt 19%、mg_frost_nova 18%、mg_basic 14%、mg_fire_bolt 12% |
| mg_arcane | mg_basic 48%、mg_einherjar_bolts 30%、mg_chain_lightning 11%、mg_thunderstorm 7%、mg_fire_bolt 3%、mg_frost_bolt 2% |

## map_nidavellir_deeps（預設難度）

| 流派 | 局數 | 開局最大 HP | Lv.10 | Lv.20 | Lv.30 | 災主登場時 | 打倒災主的時間 | 擊殺 | 最低 HP | 閃避（預警／被包圍） | 神祇 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| sw_weapon | 3 | 467 | 2:29 | 6:02 | 11:02 | Lv.35、Lv.35、Lv.36 | 15:38、15:46、15:56 | 3464 | 55% | 27（14.7／12） | god_ullr、god_surtr |
| sw_fury | 3 | 467 | 2:31 | 6:01 | 10:57 | Lv.36、Lv.36、Lv.35 | 18:25、16:39、16:28 | 3603 | 36% | 57（34.3／23） | god_vidar、god_heimdall |
| sw_guard | 3 | 513 | 2:29 | 6:13 | 10:54 | Lv.34、Lv.38、Lv.35 | 17:42 | 3604 | 61% | 96（45.3／51） | god_fenrir_blood、god_heimdall |
| mg_fire | 3 | 419 | 2:36 | 5:48 | 10:40 | Lv.36、Lv.37、Lv.36 | 15:45、15:36、15:33 | 3496 | 53% | 23（16.0／7） | god_muspel |
| mg_frost | 3 | 488 | 2:35 | 6:14 | 10:52 | Lv.35、Lv.39、Lv.35 | 17:38、16:37、16:18 | 3571 | 43% | 40（21.0／19） | god_skadi、god_ymir |
| mg_arcane | 3 | 419 | 2:43 | 6:12 | 11:09 | Lv.35、Lv.36、Lv.34 | 15:20、15:15、15:42 | 3436 | 67% | 14（11.3／3） | god_odin、god_thor |

等級時間是有到那一級的局的平均（括號內是到達的局數）。

### map_nidavellir_deeps 的傷害佔比（所有難度合計，前 6 名）

| 流派 | 來源（佔比） |
| --- | --- |
| sw_weapon | sw_flame_burst 40%、sw_sword_wave 34%、sw_spear_thrust 13%、sw_bash 11%、sw_basic 3% |
| sw_fury | sw_whirlwind 40%、sw_basic 33%、sw_provoke 11%、sw_blood_flurry 11%、sw_bash 5% |
| sw_guard | sw_provoke 54%、sw_whirlwind 19%、sw_shield_slam 15%、sw_basic 12% |
| mg_fire | mg_fire_ball 34%、mg_fire_orbit 21%、mg_fire_bolt 18%、mg_basic 15%、mg_fire_wall 12% |
| mg_frost | mg_blizzard 41%、mg_frost_bolt 20%、mg_frost_nova 14%、mg_basic 13%、mg_fire_bolt 12% |
| mg_arcane | mg_basic 47%、mg_einherjar_bolts 30%、mg_chain_lightning 10%、mg_thunderstorm 8%、mg_fire_bolt 2%、mg_frost_bolt 2% |

## 技能的選取與傷害

學到的局 = 結束時技能欄裡有它的局（含起手技能）；佔比只算學到的局。流派固定偏好自己分支的技能，沒被偏好的技能學到的局少，不代表沒有價值。

| 職業 | 地圖 | 技能 | 學到的局 | 平均等級 | 平均傷害佔比 |
| --- | --- | --- | ---: | ---: | ---: |
| swordsman | ashen_marches | sw_bash | 15／27 | 8.3 | 17.0% |
| swordsman | ashen_marches | sw_berserk_roar | 9／27 | 3.7 | 0.0% |
| swordsman | ashen_marches | sw_blood_flurry | 9／27 | 10.6 | 10.0% |
| swordsman | ashen_marches | sw_endure | 9／27 | 7.4 | 0.0% |
| swordsman | ashen_marches | sw_flame_burst | 9／27 | 11.2 | 27.3% |
| swordsman | ashen_marches | sw_provoke | 12／27 | 8.8 | 43.3% |
| swordsman | ashen_marches | sw_shield_slam | 9／27 | 15.6 | 11.7% |
| swordsman | ashen_marches | sw_spear_thrust | 0／27 | — | — |
| swordsman | ashen_marches | sw_sword_wave | 9／27 | 9.3 | 35.1% |
| swordsman | ashen_marches | sw_whirlwind | 27／27 | 6.3 | 25.3% |
| swordsman | nidavellir_deeps | sw_bash | 15／27 | 8.2 | 10.9% |
| swordsman | nidavellir_deeps | sw_berserk_roar | 9／27 | 4.4 | 0.0% |
| swordsman | nidavellir_deeps | sw_blood_flurry | 9／27 | 11.0 | 11.1% |
| swordsman | nidavellir_deeps | sw_endure | 9／27 | 7.9 | 0.0% |
| swordsman | nidavellir_deeps | sw_flame_burst | 9／27 | 8.8 | 39.5% |
| swordsman | nidavellir_deeps | sw_provoke | 12／27 | 9.4 | 45.0% |
| swordsman | nidavellir_deeps | sw_shield_slam | 9／27 | 16.7 | 14.7% |
| swordsman | nidavellir_deeps | sw_spear_thrust | 9／27 | 7.3 | 13.9% |
| swordsman | nidavellir_deeps | sw_sword_wave | 9／27 | 9.6 | 32.3% |
| swordsman | nidavellir_deeps | sw_whirlwind | 18／27 | 7.6 | 30.6% |
| mage | ashen_marches | mg_blizzard | 9／27 | 9.7 | 38.3% |
| mage | ashen_marches | mg_chain_lightning | 9／27 | 11.1 | 11.6% |
| mage | ashen_marches | mg_einherjar_bolts | 9／27 | 10.9 | 28.6% |
| mage | ashen_marches | mg_fire_ball | 9／27 | 9.0 | 49.9% |
| mage | ashen_marches | mg_fire_bolt | 21／27 | 5.6 | 10.5% |
| mage | ashen_marches | mg_fire_orbit | 0／27 | — | — |
| mage | ashen_marches | mg_fire_wall | 9／27 | 8.4 | 17.5% |
| mage | ashen_marches | mg_frost_bolt | 24／27 | 4.9 | 9.9% |
| mage | ashen_marches | mg_frost_nova | 9／27 | 10.3 | 15.7% |
| mage | ashen_marches | mg_thunderstorm | 9／27 | 5.2 | 7.0% |
| mage | nidavellir_deeps | mg_blizzard | 9／27 | 12.1 | 41.9% |
| mage | nidavellir_deeps | mg_chain_lightning | 9／27 | 11.4 | 10.1% |
| mage | nidavellir_deeps | mg_einherjar_bolts | 9／27 | 10.7 | 26.3% |
| mage | nidavellir_deeps | mg_fire_ball | 9／27 | 7.1 | 34.3% |
| mage | nidavellir_deeps | mg_fire_bolt | 21／27 | 5.7 | 13.3% |
| mage | nidavellir_deeps | mg_fire_orbit | 9／27 | 6.3 | 21.9% |
| mage | nidavellir_deeps | mg_fire_wall | 9／27 | 8.0 | 12.2% |
| mage | nidavellir_deeps | mg_frost_bolt | 15／27 | 6.3 | 12.8% |
| mage | nidavellir_deeps | mg_frost_nova | 9／27 | 11.8 | 13.8% |
| mage | nidavellir_deeps | mg_thunderstorm | 9／27 | 5.2 | 8.8% |

## 經驗

預設難度、所有流派的平均。局數 = 從起點練到該地圖範本的 Base／Job 等級，每局都拿這個平均（第一張地圖的新角色實際上前幾局拿得比較少，見 `balance-latest.md`）。

| 地圖 | 局數 | 本局經驗 | 結算 Base | 結算 Job | 起點 | 範本 | Base 要幾局 | Job 要幾局 |
| --- | ---: | ---: | ---: | ---: | --- | --- | ---: | ---: |
| map_ashen_marches | 18 | 10479 | 72 | 72 | Base 1／Job 0 | Base 15／Job 15 | 126.9 | 165.4 |
| map_nidavellir_deeps | 18 | 13639 | 1656 | 1656 | Base 15／Job 15 | Base 25／Job 35 | 14.5 | 49.6 |

