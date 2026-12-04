# 階段 6H 頭目挑戰：公平性

## WP6H.1 公平性模型與閘門（2026-12-04）

模型在 `core/boss_fairness.gd`（純函式），向量在 `tests/unit/test_boss_fairness.gd`，閘門 `tests/gates/test_gate_boss_fairness.gd` 讀全部頭目與災主。參數來自資料：玩家移速 5.0、身體半徑 0.45（`classes/player.json`），比較弱的閃避 = 劍士衝刺 4 公尺、0.15 秒、冷卻 4 秒（`classes/swordsman.json`），反應餘裕 0.25 秒、連招空檔下限 0.3 秒、衝刺間隔餘裕 0.5 秒（`monsters/abilities.json` 的 `boss_ai.fairness_*`），貼身範圍 `boss_ai.close_reach` 1.2。

### 和規劃書字面不同的地方（【解讀】）

- **逃離距離都加玩家身體半徑**：命中判定是「身體碰到範圍」（`HazardField.touches`）。第 2 節的表沒加，所以這裡的距離比表多 0.45。
- **扇形**：字面的「離頭目最近處、往外與往側邊取近的」在頂點附近距離趨近 0，而頂點又被頭目的貼身範圍蓋住。改成沿中軸找最難逃的點（往外出半徑、往側邊出扇形取近的），側邊的落點要在貼身範圍（身體半徑 + 1.2）之外。
- **落石、毒池**：不只看玩家腳下那一個圓，算「所有圓的聯集之外」最近的點（候選點是各圓離原點最近／最遠的點與兩圓交點）。
- **環狀彈幕**（方向固定）：空隙在「從貼身開始、可用時間內往外走到的距離」上算，要放得下身體；多波轉角時換到下一個空隙要在波間隔內走得到。不靠衝刺。
- **扇形齊射**（出招時才瞄準玩家）：預備時間躲不了，只有飛行時間；在最近的施放距離算，離開扇形或鑽進空隙取近的。
- **衝刺間隔只查連招與重擊的 `count`**（規劃書第 4 點寫在「連招與連續技」下）。不同招之間的輪替間隔約為攻擊冷卻 × tempo + 收招 0.5 秒 + 下一招預備（約 3 秒），若也套「衝刺冷卻 + 0.5」幾乎每個頭目都會被擋，那是 6H.2、6H.5～6H.6 重做招式的範圍；先列為觀察項，由 6H.4 的對戰 bot 量。
- **法夫尼爾之影的第二階段 tempo 是 1.0**（資料），不是第 2 節表裡假設的 0.85；照資料算。

### 和第 2 節的表對照

表裡的六招自身重擊在模型裡都是「要衝刺」（不是不公平），和表一致（`test_live_slams_need_dash`）：

| 招式 | 逃離距離（含身體） | 可用時間（第一段／第二段） | 衝刺 + 步行 |
| --- | --- | --- | --- |
| 法夫尼爾之影 自身重擊 5.5 | 5.95 | 0.55／0.55 | 0.54 秒 |
| 霜鬃 自身重擊 4.5 | 4.95 | 0.45／0.345 | 0.34 秒（第二段剛好過） |
| 巨型岩蟲 自身重擊 4.5 | 4.95 | 0.45／0.345 | 0.34 秒（第二段剛好過） |
| 符文魔像 自身重擊 5.0 | 5.45 | 0.75／0.60 | 0.44 秒 |
| 雙頭沼巨魔 自身重擊 5.0 | 5.45 | 0.75／0.60 | 0.44 秒 |
| 巨牙野豬王 自身重擊 3.5 | 3.95 | 0.45／0.345 | 0.15 秒 |

霜鬃與巨型岩蟲第二段只差 0.005 秒，模型用 0.0001 的容忍值，測試逐招斷言分類，數值一動就會發現。

### 閘門擋下、已修掉的招

逐招改最少的一個數值（讓每一段走得掉，或拉開間隔）：

| 頭目 | 招式 | 問題 | 修正 |
| --- | --- | --- | --- |
| 巨牙野豬王 | 第二段 衝鋒連招 | 連招間隔 0.35 × 0.85 = 0.2975 秒 < 0.3 | `interval` 0.35 → 0.4 |
| 雙頭沼巨魔 | 第二段 打玩家的重擊連招（3.2） | 每段都要衝刺，落下間隔 1.19 秒 < 4.5 | `windup` 0.9 → 1.2（每段走得掉） |
| 霜鬃 | 第二段 撲擊連招（3.5） | 每段都要衝刺，落下間隔 1.02 秒 | `windup` 0.8 → 1.25 |
| 熔爐守衛 | 第二段 打玩家的重擊連招（2.8） | 每段都要衝刺，落下間隔 1.19 秒 | `windup` 0.9 → 1.1 |
| 符文魔像 | 第二段 打玩家的重擊 ×3（3.0，間隔 0.6） | 每個都要衝刺 | `windup` 1.0 → 1.15 |
| 墮落鍛匠 | 第二段 打玩家的重擊連招（3.0） | 每段都要衝刺，落下間隔 1.27 秒 | `windup` 1.0 → 1.15 |
| 法夫尼爾之影 | 第二段 扇形連招（12 公尺、60°） | 每段都要衝刺，落下間隔 2.0 秒 | `windup` 1.0 → 1.15 |
| 墮落鍛匠 | 兩段的扇形齊射（最近 4 公尺） | 飛行 4 ÷ 11 = 0.36 秒，扣反應只剩 0.11 秒，衝刺也來不及 | `projectile_speed` 11 → 9（技能庫的預設值；可用 0.19 秒，要衝刺） |

血量、傷害、範圍都沒動；頭目整體的難度與擊殺時間在 6H.3、6H.4 重訂。

### 全部招式的分類（修正後）

段 0 是登場時的招式表，段 1 是第二階段。分類：walk 走得掉、dash 要衝刺。環狀彈幕（barrage）的兩欄是「半個空隙」與「走到的距離」（公尺），要求半個空隙 ≥ 投射物半徑 + 身體半徑。

| 頭目 | 段 | 招 | 分類 | 逃離距離 | 可用時間 |
| --- | --- | --- | --- | ---: | ---: |
| mini_boar_king | 0 | line_charge | walk | 1.65 | 0.35 |
| mini_boar_king | 0 | slam | dash | 3.95 | 0.45 |
| mini_boar_king | 0 | cone | dash | 2.40 | 0.35 |
| mini_boar_king | 1 | slam | dash | 3.95 | 0.34 |
| mini_boar_king | 1 | cone | dash | 2.40 | 0.26 |
| mini_boar_king | 1 | line_charge | walk | 1.65 | 0.43 |
| mini_boar_king | 1 | rockfall | walk | 2.25 | 0.77 |
| mini_draugr_captain | 0 | cone | dash | 2.90 | 0.45 |
| mini_draugr_captain | 0 | line_charge | walk | 1.45 | 0.55 |
| mini_draugr_captain | 1 | cone | dash | 2.90 | 0.34 |
| mini_draugr_captain | 1 | line_charge | walk | 1.45 | 0.43 |
| mini_draugr_captain | 1 | slam | walk | 2.45 | 0.60 |
| mini_twin_troll | 0 | slam | walk | 3.65 | 0.85 |
| mini_twin_troll | 0 | slam | dash | 5.45 | 0.75 |
| mini_twin_troll | 0 | pool | walk | 2.45 | 0.55 |
| mini_twin_troll | 1 | slam | dash | 5.45 | 0.60 |
| mini_twin_troll | 1 | pool | dash | 2.45 | 0.43 |
| mini_twin_troll | 1 | slam | walk | 3.65 | 0.77 |
| mini_raven_witch | 0 | barrage | walk | 0.84 | 4.30 |
| mini_raven_witch | 0 | volley | dash | 2.62 | 0.25 |
| mini_raven_witch | 0 | blink | dash | 2.95 | 0.25 |
| mini_raven_witch | 1 | volley | dash | 2.62 | 0.25 |
| mini_raven_witch | 1 | blink | dash | 2.95 | 0.17 |
| mini_raven_witch | 1 | barrage | walk | 0.96 | 3.70 |
| boss_frostmane | 0 | pounce | dash | 3.95 | 0.75 |
| boss_frostmane | 0 | cone | walk | 3.36 | 0.95 |
| boss_frostmane | 0 | slam | dash | 4.95 | 0.45 |
| boss_frostmane | 1 | cone | walk | 3.36 | 0.77 |
| boss_frostmane | 1 | slam | dash | 4.95 | 0.34 |
| boss_frostmane | 1 | pounce | walk | 3.95 | 0.81 |
| boss_frostmane | 1 | rockfall | walk | 2.05 | 0.77 |
| mini_forge_warden | 0 | pool | walk | 2.65 | 0.55 |
| mini_forge_warden | 0 | slam | dash | 4.45 | 0.55 |
| mini_forge_warden | 0 | line_charge | walk | 1.55 | 0.55 |
| mini_forge_warden | 1 | slam | dash | 4.45 | 0.43 |
| mini_forge_warden | 1 | line_charge | walk | 1.55 | 0.43 |
| mini_forge_warden | 1 | pool | dash | 4.50 | 0.43 |
| mini_forge_warden | 1 | slam | walk | 3.25 | 0.69 |
| mini_great_worm | 0 | line_charge | walk | 1.75 | 0.35 |
| mini_great_worm | 0 | pounce | dash | 3.95 | 0.75 |
| mini_great_worm | 0 | slam | dash | 4.95 | 0.45 |
| mini_great_worm | 1 | slam | dash | 4.95 | 0.34 |
| mini_great_worm | 1 | pounce | dash | 3.95 | 0.60 |
| mini_great_worm | 1 | line_charge | walk | 1.75 | 0.43 |
| mini_great_worm | 1 | rockfall | walk | 2.25 | 0.77 |
| mini_rune_golem | 0 | slam | walk | 2.95 | 0.85 |
| mini_rune_golem | 0 | slam | dash | 5.45 | 0.75 |
| mini_rune_golem | 0 | barrage | walk | 1.35 | 5.20 |
| mini_rune_golem | 1 | slam | walk | 2.95 | 0.69 |
| mini_rune_golem | 1 | slam | dash | 5.45 | 0.60 |
| mini_rune_golem | 1 | slam | walk | 3.45 | 0.73 |
| mini_rune_golem | 1 | barrage | walk | 1.17 | 4.53 |
| mini_fallen_smith | 0 | volley | dash | 1.76 | 0.19 |
| mini_fallen_smith | 0 | cone | dash | 2.80 | 0.45 |
| mini_fallen_smith | 1 | cone | dash | 2.80 | 0.34 |
| mini_fallen_smith | 1 | volley | dash | 2.15 | 0.19 |
| mini_fallen_smith | 1 | slam | walk | 3.45 | 0.73 |
| boss_fafnir_shade | 0 | cone | walk | 3.78 | 1.05 |
| boss_fafnir_shade | 0 | slam | dash | 5.95 | 0.55 |
| boss_fafnir_shade | 0 | rockfall | walk | 2.25 | 0.95 |
| boss_fafnir_shade | 1 | slam | dash | 5.95 | 0.55 |
| boss_fafnir_shade | 1 | cone | walk | 4.45 | 0.90 |
| boss_fafnir_shade | 1 | rockfall | walk | 2.25 | 0.95 |
| boss_fafnir_shade | 1 | line_charge | walk | 1.95 | 0.65 |

### 觀察（不在本包處理）

- 要衝刺的招佔多數（自身重擊、近身扇形、撲擊、閃離、齊射）；輪替時兩招要衝刺的招可能相隔約 3 秒（< 衝刺冷卻 4 秒）。6H.4 的對戰 bot 量實際的命中率，6H.5～6H.6 重做招式時一起看。
- 可用時間最短的是渡鴉女巫第二段的閃離（0.175 秒，衝刺 0.15 秒剛好夠）。
