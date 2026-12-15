# 平衡矩陣

> 由 `tools/balance_matrix.gd --merge=1` 產生，不要手改。bot 帶進度範本的角色（`tools/balance_profiles.json`）跑**現行資料**；分析在 `phase-06-balance.md`。

- 產生時間：2026-12-15 21:53:46；108 局
- 每局跑到打倒災主、陣亡或災主登場後 300 秒；五個難度滑桿都放在同一個位置（0 = 預設難度）。

## 角色

| 流派 | 地圖 | Base | Job | 天賦點 | 金框 | GS | 起手技能 |
| --- | --- | ---: | ---: | ---: | --- | ---: | --- |
| sw_weapon | map_ashen_marches | 10 | 10 | 10 | — | 180 | sw_bash |
| sw_fury | map_ashen_marches | 10 | 10 | 10 | — | 180 | sw_whirlwind |
| sw_guard | map_ashen_marches | 10 | 10 | 10 | — | 180 | sw_endure |
| mg_fire | map_ashen_marches | 10 | 10 | 10 | — | 158 | mg_fire_bolt |
| mg_frost | map_ashen_marches | 10 | 10 | 10 | — | 158 | mg_frost_bolt |
| mg_arcane | map_ashen_marches | 10 | 10 | 10 | — | 158 | mg_einherjar_bolts |
| sw_weapon | map_nidavellir_deeps | 20 | 20 | 20 | — | 336 | sw_bash |
| sw_fury | map_nidavellir_deeps | 20 | 20 | 20 | — | 336 | sw_whirlwind |
| sw_guard | map_nidavellir_deeps | 20 | 20 | 20 | — | 336 | sw_endure |
| mg_fire | map_nidavellir_deeps | 20 | 20 | 20 | — | 294 | mg_fire_bolt |
| mg_frost | map_nidavellir_deeps | 20 | 20 | 20 | — | 294 | mg_frost_bolt |
| mg_arcane | map_nidavellir_deeps | 20 | 20 | 20 | — | 294 | mg_einherjar_bolts |

## 通關率

每格：打倒災主／局數（活到上限 n、陣亡的平均時間）。

| 流派 | ashen_marches 滑桿 0.0 | ashen_marches 滑桿 0.5 | ashen_marches 滑桿 1.0 | nidavellir_deeps 滑桿 0.0 | nidavellir_deeps 滑桿 0.5 | nidavellir_deeps 滑桿 1.0 |
| --- | --- | --- | --- | --- | --- | --- |
| sw_weapon | 3／3 | 2／3（陣亡 11:14） | 0／3（陣亡 5:29） | 3／3 | 0／3（陣亡 11:52） | 0／3（陣亡 7:07） |
| sw_fury | 3／3 | 1／3（陣亡 8:54） | 1／3（陣亡 6:45） | 1／3（陣亡 10:56） | 0／3（陣亡 7:19） | 0／3（陣亡 5:07） |
| sw_guard | 3／3 | 3／3 | 2／3（陣亡 15:42） | 2／3（活到上限 1） | 3／3 | 3／3 |
| mg_fire | 2／3（陣亡 5:48） | 0／3（陣亡 4:55） | 0／3（陣亡 3:14） | 2／3（陣亡 10:27） | 0／3（陣亡 7:09） | 0／3（陣亡 4:06） |
| mg_frost | 3／3 | 1／3（陣亡 4:17） | 0／3（陣亡 2:55） | 3／3 | 1／3（陣亡 5:58） | 0／3（陣亡 3:02） |
| mg_arcane | 3／3 | 0／3（陣亡 3:18） | 0／3（陣亡 1:35） | 3／3 | 0／3（陣亡 10:06） | 0／3（陣亡 3:40） |

## map_ashen_marches（預設難度）

| 流派 | 局數 | 開局最大 HP | Lv.10 | Lv.20 | Lv.30 | 災主登場時 | 打倒災主的時間 | 擊殺 | 最低 HP | 閃避（預警／被包圍） | 神祇 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| sw_weapon | 3 | 278 | 1:08 | 4:22 | 9:28 | Lv.33、Lv.34、Lv.34 | 13:05、12:57、13:14 | 3934 | 67% | 53（9.3／44） | god_ullr、god_fenrir_blood |
| sw_fury | 3 | 278 | 1:13 | 4:04 | 9:12 | Lv.33、Lv.38、Lv.33 | 13:42、13:46、13:42 | 3909 | 46% | 74（26.7／47） | god_heimdall、god_tyr、god_fenrir_blood |
| sw_guard | 3 | 248 | 1:05 | 4:13 | 9:28 | Lv.32、Lv.35、Lv.35 | 14:23、13:42、13:24 | 3960 | 72% | 45（23.0／22） | god_fenrir_blood |
| mg_fire | 3 | 249 | 1:24 | 4:26 | 9:35（2） | Lv.34、Lv.34 | 13:11、14:21 | 3060 | 26% | 69（5.3／63） | god_baldr |
| mg_frost | 3 | 249 | 1:09 | 4:35 | 9:29 | Lv.34、Lv.33、Lv.36 | 13:47、13:24、14:06 | 4026 | 57% | 43（9.0／34） | god_ymir、god_odin |
| mg_arcane | 3 | 249 | 1:15 | 4:27 | 8:43 | Lv.37、Lv.37、Lv.35 | 13:38、13:45、13:17 | 3987 | 32% | 43（10.3／33） | god_odin |

等級時間是有到那一級的局的平均（括號內是到達的局數）。

### map_ashen_marches 的傷害佔比（所有難度合計，前 6 名）

| 流派 | 來源（佔比） |
| --- | --- |
| sw_weapon | sw_sword_wave 46%、sw_bash 24%、sw_flame_burst 16%、sw_whirlwind 10%、sw_basic 4%、ia_powder_keg 0% |
| sw_fury | sw_whirlwind 37%、sw_basic 35%、sw_bash 18%、sw_provoke 10%、ia_powder_keg 0%、ia_sulfur_vent 0% |
| sw_guard | sw_endure 58%、sw_bash 16%、sw_whirlwind 12%、sw_provoke 10%、sw_basic 4%、ia_powder_keg 0% |
| mg_fire | mg_fire_ball 44%、mg_basic 18%、mg_fire_wall 15%、mg_fire_bolt 12%、mg_frost_bolt 10%、ia_powder_keg 1% |
| mg_frost | mg_frost_nova 52%、mg_einherjar_bolts 17%、mg_frost_bolt 14%、mg_basic 10%、mg_fire_bolt 8%、ia_sulfur_vent 0% |
| mg_arcane | mg_basic 41%、mg_einherjar_bolts 36%、mg_chain_lightning 11%、mg_frost_bolt 7%、mg_fire_bolt 5%、ia_sulfur_vent 0% |

## map_nidavellir_deeps（預設難度）

| 流派 | 局數 | 開局最大 HP | Lv.10 | Lv.20 | Lv.30 | 災主登場時 | 打倒災主的時間 | 擊殺 | 最低 HP | 閃避（預警／被包圍） | 神祇 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| sw_weapon | 3 | 388 | 0:57 | 4:09 | 9:46 | Lv.36、Lv.38、Lv.41 | 15:08、15:12、14:52 | 3404 | 47% | 20（10.0／10） | god_tyr、god_ullr |
| sw_fury | 3 | 388 | 1:05 | 4:34 | 10:24 | Lv.36 | 18:51 | 2567 | 2% | 48（27.0／21） | god_surtr、god_fenrir_blood |
| sw_guard | 3 | 510 | 1:03 | 4:35 | 10:05 | Lv.38、Lv.36、Lv.37 | 17:06、16:56 | 3533 | 71% | 59（36.3／22） | god_heimdall、god_fenrir_blood |
| mg_fire | 3 | 342 | 1:06 | 4:32 | 10:11 | Lv.39、Lv.36 | 14:41、15:11 | 2941 | 28% | 20（11.0／9） | god_loki、god_baldr |
| mg_frost | 3 | 355 | 1:06 | 4:57 | 10:34 | Lv.36、Lv.36、Lv.37 | 16:02、15:58、16:12 | 3454 | 48% | 30（14.0／16） | god_ymir、god_skadi |
| mg_arcane | 3 | 342 | 1:13 | 5:05 | 10:26 | Lv.36、Lv.36、Lv.36 | 15:49、16:02、16:06 | 3446 | 46% | 22（16.7／5） | god_thor、god_odin |

等級時間是有到那一級的局的平均（括號內是到達的局數）。

### map_nidavellir_deeps 的傷害佔比（所有難度合計，前 6 名）

| 流派 | 來源（佔比） |
| --- | --- |
| sw_weapon | sw_sword_wave 34%、sw_flame_burst 32%、sw_bash 18%、sw_whirlwind 12%、sw_basic 4%、ia_magma_vent 0% |
| sw_fury | sw_basic 39%、sw_whirlwind 30%、sw_blood_flurry 14%、sw_bash 12%、sw_provoke 6%、ia_magma_vent 0% |
| sw_guard | sw_shield_slam 82%、sw_endure 10%、sw_provoke 3%、sw_whirlwind 3%、sw_basic 1%、ia_magma_vent 0% |
| mg_fire | mg_fire_ball 27%、mg_fire_orbit 24%、mg_fire_bolt 22%、mg_basic 16%、mg_fire_wall 10%、ia_magma_vent 0% |
| mg_frost | mg_blizzard 46%、mg_frost_nova 17%、mg_frost_bolt 16%、mg_basic 11%、mg_fire_bolt 9%、ia_magma_vent 0% |
| mg_arcane | mg_basic 48%、mg_einherjar_bolts 34%、mg_chain_lightning 7%、mg_thunderstorm 5%、mg_frost_bolt 4%、mg_fire_bolt 3% |

## 技能的選取與傷害

學到的局 = 結束時技能欄裡有它的局（含起手技能）；佔比只算學到的局。流派固定偏好自己分支的技能，沒被偏好的技能學到的局少，不代表沒有價值。

| 職業 | 地圖 | 技能 | 學到的局 | 平均等級 | 平均傷害佔比 |
| --- | --- | --- | ---: | ---: | ---: |
| swordsman | ashen_marches | sw_bash | 27／27 | 8.2 | 21.1% |
| swordsman | ashen_marches | sw_berserk_roar | 9／27 | 7.8 | 0.0% |
| swordsman | ashen_marches | sw_blood_flurry | 0／27 | — | — |
| swordsman | ashen_marches | sw_endure | 9／27 | 13.2 | 54.7% |
| swordsman | ashen_marches | sw_flame_burst | 9／27 | 11.4 | 18.2% |
| swordsman | ashen_marches | sw_provoke | 18／27 | 10.2 | 10.7% |
| swordsman | ashen_marches | sw_shield_slam | 0／27 | — | — |
| swordsman | ashen_marches | sw_sword_wave | 9／27 | 9.6 | 40.8% |
| swordsman | ashen_marches | sw_whirlwind | 27／27 | 8.6 | 17.5% |
| swordsman | nidavellir_deeps | sw_bash | 15／27 | 8.4 | 20.3% |
| swordsman | nidavellir_deeps | sw_berserk_roar | 9／27 | 2.6 | 0.0% |
| swordsman | nidavellir_deeps | sw_blood_flurry | 9／27 | 10.6 | 11.6% |
| swordsman | nidavellir_deeps | sw_endure | 9／27 | 8.8 | 21.4% |
| swordsman | nidavellir_deeps | sw_flame_burst | 9／27 | 14.0 | 29.6% |
| swordsman | nidavellir_deeps | sw_provoke | 12／27 | 13.9 | 8.7% |
| swordsman | nidavellir_deeps | sw_shield_slam | 9／27 | 18.0 | 59.5% |
| swordsman | nidavellir_deeps | sw_sword_wave | 9／27 | 9.8 | 35.4% |
| swordsman | nidavellir_deeps | sw_whirlwind | 27／27 | 6.7 | 17.0% |
| mage | ashen_marches | mg_blizzard | 0／27 | — | — |
| mage | ashen_marches | mg_chain_lightning | 9／27 | 7.2 | 14.3% |
| mage | ashen_marches | mg_einherjar_bolts | 18／27 | 7.2 | 26.3% |
| mage | ashen_marches | mg_fire_ball | 9／27 | 7.4 | 44.3% |
| mage | ashen_marches | mg_fire_bolt | 27／27 | 4.3 | 7.1% |
| mage | ashen_marches | mg_fire_orbit | 0／27 | — | — |
| mage | ashen_marches | mg_fire_wall | 9／27 | 6.6 | 18.3% |
| mage | ashen_marches | mg_frost_bolt | 25／27 | 5.2 | 8.8% |
| mage | ashen_marches | mg_frost_nova | 9／27 | 10.0 | 51.5% |
| mage | ashen_marches | mg_thunderstorm | 0／27 | — | — |
| mage | nidavellir_deeps | mg_blizzard | 9／27 | 9.1 | 39.5% |
| mage | nidavellir_deeps | mg_chain_lightning | 9／27 | 9.9 | 7.1% |
| mage | nidavellir_deeps | mg_einherjar_bolts | 9／27 | 11.1 | 32.9% |
| mage | nidavellir_deeps | mg_fire_ball | 9／27 | 8.6 | 26.2% |
| mage | nidavellir_deeps | mg_fire_bolt | 21／27 | 5.6 | 15.0% |
| mage | nidavellir_deeps | mg_fire_orbit | 9／27 | 6.6 | 24.4% |
| mage | nidavellir_deeps | mg_fire_wall | 9／27 | 7.2 | 11.1% |
| mage | nidavellir_deeps | mg_frost_bolt | 15／27 | 6.0 | 11.2% |
| mage | nidavellir_deeps | mg_frost_nova | 9／27 | 9.3 | 20.1% |
| mage | nidavellir_deeps | mg_thunderstorm | 9／27 | 5.3 | 6.1% |

## 經驗

預設難度、所有流派的平均。局數 = 從起點練到該地圖範本的 Base／Job 等級，每局都拿這個平均（第一張地圖的新角色實際上前幾局拿得比較少，見 `balance-latest.md`）。

| 地圖 | 局數 | 本局經驗 | 結算 Base | 結算 Job | 起點 | 範本 | Base 要幾局 | Job 要幾局 |
| --- | ---: | ---: | ---: | ---: | --- | --- | ---: | ---: |
| map_ashen_marches | 18 | 10096 | 3762 | 4325 | Base 1／Job 0 | Base 10／Job 10 | 0.9 | 1.1 |
| map_nidavellir_deeps | 18 | 12395 | 7516 | 8642 | Base 10／Job 10 | Base 20／Job 20 | 2.0 | 2.1 |

