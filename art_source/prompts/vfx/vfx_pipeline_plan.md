# 特效管線執行規劃書（WP8.4）第 2 版

> 狀態：**規劃書已同意（2026-12-13 Steven：「好先這樣」），還沒改 repo 任何檔案**。下一步先產出首批貼圖 prompt，之後交給 Claude Code 在 worktree 分支建置。
> 依據：repo `origin/main` 1b1f9c7、`phase07-scene` 分支的管線寫法、Steven 的特效草稿（階段 1～6 與輸出要求），以及第 12 節的外部查證。
> 日期：2026-12-13

---

## 0. 一句話結論

草稿的方向保留：共用貼圖庫優先、網格侵蝕加 GPU 粒子、地面貼花、JSON 規格、參數全部可調、自動截圖檢查、自動修正規則。
骨架要換：草稿是「技能用 AnimationPlayer 帶時序、每次施放生成一個場景、裡面放 Area3D 判定命中」。本案要改成「**邏輯事件觸發、固定池播放、特效只看不打**」。

---

## 1. 專案現況與既有管線對接盤點

### 1.1 決定特效怎麼做的事實

| # | 事實 | 出處 | 對特效的影響 |
| --- | --- | --- | --- |
| 1 | 引擎 Godot 4.7、Forward+ | `project.godot` | 原生 `Decal`、近距淡出（Proximity Fade）、GPU 粒子碰撞都能用 |
| 2 | 戰鬥在 XZ 平面用 Vector2 算，3D 只讀邏輯狀態；命中走空間雜湊格、`EnemyManager.damage`、`HitLog.strike` | `04-architecture` §41、`add-skill` SKILL | 特效不能有 Area3D 或任何判定 |
| 3 | 技能自動施放，時序在資料裡；施法表現已有環形緩衝 `SkillEffects`（容量 48，種類 LINE、RING、LIGHT） | `game/skills/skill_effects.gd` | 沿用「邏輯寫事件、畫面讀事件」，不在戰鬥中生成場景 |
| 4 | 小怪每種一個 MultiMesh、VAT 動畫，執行期沒有骨架；死亡進 96 格屍體池下沉，刻意不用 discard | 怪物管線、敵人 shader | 小怪不能逐隻溶解，也沒有 BoneAttachment3D |
| 5 | 頭目有骨架（BossView），AnimationPlayer 已有 `on_attack_windup`、`on_hitbox_enable`、`on_hitbox_disable` 三個事件，只管畫面和聲音 | `boss_view.gd` | 頭目特效直接掛這三個事件 |
| 6 | 怪物招式全在資料裡，含 `windup`、半徑、角度；例如焦木行者 `cone` 蓄力 1.2 秒、半徑 3、100 度 | `data/monsters/*.json` | 預警特效照資料的形狀和蓄力時間畫，不自己定 |
| 7 | 戰鬥鏡頭俯角 55°、距離 40、FOV 30；1080p 約每公尺 50 像素，人形約 49 像素高 | `05-art-direction` | 看得出的是輪廓、亮度對比、發光；碎石細節和法線幾乎看不出 |
| 8 | 地面預警己方金、敵方紅橘；頭目外框刻意偏洋紅，和紅橘預警分開 | `05-art-direction` §3、§7 | 敵方預警不能改成暗猩紅，會和頭目外框、暗色地面混在一起 |
| 9 | 效能門檻 `stress_600` 最低 45 FPS；RTX 4060 目前 600 隻 94.4 FPS、GPU 1.83 ms；動態光池 6 盞無陰影 | `stress_600`、`skill_view.gd` | 特效要有分級預算和自動降級 |
| 10 | `battle.gd` 已 982/1000 行 | `docs/STATUS.md` | 特效系統全做成獨立 helper，`battle.gd` 只加一行接線 |

### 1.2 現有特效和灰盒（要升級，不是從零開始）

| 檔案 | 現在做什麼 | 升級方向 |
| --- | --- | --- |
| `game/skills/skill_effects.gd` | 技能事件環形緩衝 | 照同樣寫法另建 `VfxEvents`，事件種類變多 |
| `game/skills/skill_view.gd` | 施法金色預警、範圍、火球、火牆、光源池 6 盞 | 換成特效池；光源池沿用 |
| `game/enemies/threat_view.gd` | 敵方投射物、地面預警（外圈＋長大的內圈，紅橘）、號角、火盆、石碑 | 預警換成可動畫的投影貼花 |
| `game/enemies/hazard_field.gd` | 圓、扇形、長方形預警 | 形狀資料沿用 |
| `game/player/dodge_view.gd` | 劍士衝刺殘影（12 個池）、法師瞬移起點和落點光柱，叫 `AudioManager.cue` | 案例 A 的起點 |
| `game/combat/dot_effects.gd` | 異常疊層爆發 | 爆發換成共用粒子池 |
| `game/enemies/enemy_greybox.gdshader` | 異常狀態染色（凍結冰藍、暈眩黃、燃燒橙、中毒綠、流血暗紅、緩速淡藍、易傷紫） | 正式怪物 shader 沿用這組色 |
| `game/arena/fog_patch.gdshader` | 霧區 | 保留 |

### 1.3 測試與工具現況

- `autotest` 已能注入輸入（`press_action`、`click`）、等遊戲時間（受 `Engine.time_scale` 影響）、截圖（`screenshot`）、斷言（`check`）。
- 已有情境：`sw_skills`、`mg_skills`（11 個技能逐一施放截圖、檢查光源）、`skills_showcase`、`status_showcase`、`dodge_basic`、`proving_grounds`（試煉場，可叫出火山灰巨像在預警填一半時截圖）、`stress_600`。
- 所以草稿要的「MCP 啟動場景、注入輸入、截圖」，現有 autotest 都做得到，不用另裝截圖 MCP。
- 管線文件寫法照 `phase07-scene` 分支：`pipelines/<類別>/Core_<X>_Pipeline.md`、`Godot_<X>_QA.json`、`<X>_Fix_Rules.json`，加一份 `.claude/skills/<類別>-pipeline/SKILL.md`，閘門 G1～G6，在 worktree 做、不碰 main。
- Blender 腳本放 `tools/blender/`，無頭執行；blender-mcp 維持不啟用（你之前決定）。
- 音效來源是 Sonniss，播放走 `AudioManager.cue` 池。

### 1.4 Antigravity 能不能直接叫 Nano Banana 3

- 查到的：Antigravity 內建生圖，代理自己決定何時生圖（官方部落格寫的是 Nano Banana Pro 逐步開放，Nano Banana 3 發表時也把 Antigravity 列為可用的開發介面）。
- 查不到的：Antigravity 生圖能不能出透明背景、會不會直接存進專案資料夾、額度怎麼算。
- 做法：預設走**人工回填**，Antigravity 能直接生就當加速。
  - Claude Code 把要生的貼圖寫成一份清單和 prompt，放 `%EG_ART_SOURCE%/vfx/inbox/<id>.prompt.md`。
  - 你在 Gemini 或 Flow 生好，存成 `%EG_ART_SOURCE%/vfx/inbox/<id>.png`。
  - Claude Code 檢查尺寸、透明度、灰階後，轉成正式貼圖放進 `assets/vfx/textures/`。
  - 第一件樣品時，請你在 Antigravity 試生一張遮罩，確認能不能省掉回填。

---

## 2. 草稿逐條修正（階段 1～6）

### 階段 1、2：規格與素材分流

| # | 草稿 | 問題 | 修正 |
| --- | --- | --- | --- |
| 1 | `ability_spec.json`，6 層含「動作」 | 玩家動作走 AnimationTree 的施法 OneShot；怪物動作在怪物管線 | 改名 `data/vfx/<id>.json`；6 層改成：預警、網格、粒子、碎塊、地面、光與音（動作不在特效規格裡） |
| 2 | 毫秒時間軸對動畫 | 時序以邏輯事件為準 | `offset_ms` 相對邏輯事件 |
| 3 | 網格侵蝕 70%、粒子 20% | 比例是猜的 | 改成「8 個共用基礎網格＋參數化 shader」，比例照 21 個技能實排 |
| 4 | 3D 實物 Tripo 或 Blender，2,000 面以內 | 特效網格用程式產生比 Tripo 好控制 | 特效網格一律 bpy 產生、2,000 三角形以內；每顆碎塊 50 三角形以內 |
| 5 | Cell Fracture `noise=0.2` | Blender 4.2 起改成擴充套件要另裝 | 只用一次離線產出 3～4 組通用碎塊；不想裝就用 bpy 自己切 |
| 6 | 地裂補 Normal、Height、Roughness（Materialize） | 每公尺 50 像素看不出法線 | 一般貼花只用顏色和遮罩；法線只留頭目大招（可選） |
| 7 | Nano Banana 3 透明 PNG、分層、HEX 鎖色、SVG、4K/8K | 透明、分層、SVG 在 Google Flow 網頁版；Gemini app 清單沒有；原生 1K/2K，4K/8K 是放大；HEX 換色入口不明 | 貼圖一律灰階，顏色由 shader 上；要透明或 SVG 去 Flow；尺寸 256～1024 就夠 |
| 8 | Veo 黑底短片轉序列幀 | 可行；可見浮水印能在 Gemini 設定關掉，隱形 SynthID 還在，不影響使用 | 保留，限 3～5 組流體（爆炸煙、火團、霜霧） |
| 9 | 免費素材（Textures for VFX Database、LeLu、JangaFX） | 授權各包不同 | 每個檔案在 `assets/vfx/LICENSES.md` 記來源和授權，沒寫清楚的不收 |

### 階段 3：動作

| # | 草稿 | 問題 | 修正 |
| --- | --- | --- | --- |
| 10 | 每個技能一套玩家動作（Kimodo 或 Rigsmith） | 自動施放、移動中上半身施法，逐技能動作看不出差別；Rigsmith 查不到可靠專案 | 先確認現有動作夠不夠，不夠才用 Kimodo 試做 4～6 個共用動作（已定案）。Kimodo 輸出 30 關節骨架，要另外重定向到玩家骨架 |
| 11 | 怪物 video2rig 或 GVHMR，加 BoneAttachment3D | 怪物動作已在怪物管線；小怪沒骨架；GVHMR 依賴 SMPL，商用授權有疑慮 | 特效管線不碰怪物動作。小怪發射點＝邏輯位置加固定高度；頭目才用 BoneAttachment3D |

### 階段 4：組裝

| # | 草稿 | 問題 | 修正 |
| --- | --- | --- | --- |
| 12 | `AbilityRoot` 場景，施放時生成 | 自動施放頻率高（例如英靈箭），生成場景會卡 | 戰鬥載入時建好固定池；每個技能是一份資料，不是一個場景 |
| 13 | `ability_controller.gd` 全參數 `@export` | 方向對 | 改成 `VfxPreset` 資源類別（`.tres`），所有手感數值都是 `@export`，可在編輯器調、也能由腳本產生 |
| 14 | `AnimationPlayer` 統一時間軸 | 時序跟邏輯走 | 一般技能用規格裡的 `offset_ms` 加曲線（Curve 資源）；頭目大招才用池化的 AnimationPlayer 場景 |
| 15 | `Telegraph_Layer` 怪物專用 | 玩家長詠唱技能（暴風雪 4.5 秒、雷霆風暴 5 秒）也有金色預警 | 預警層兩邊都有：己方金、敵方紅橘 |
| 16 | `Particle_Core` 路徑跟隨、近距淡出 | 可行 | 發射器位置由 Director 依邏輯位置或曲線移動；`local_coords` 關閉才留得下拖尾 |
| 17 | `Debris_Rigid` 碎塊＋`GPUParticlesCollisionBox3D`（摩擦 0.8、彈跳 0.3） | 摩擦和彈跳設在 `ParticleProcessMaterial`（`collision_mode` 設 Rigid、`collision_friction`、`collision_bounce`），碰撞盒沒有這兩個值；GPU 粒子不是真的剛體；一個發射器的每個 `draw_pass` 會畫在每顆粒子上 | 數值改設在材質；每種碎塊一個小發射器；場上只放一個貼地的共用碰撞盒 |
| 18 | `Decal_Ground` PBR 貼花，Y 軸漸進浮現 | 原生 `Decal` 不能掛自訂 shader，只能換貼圖、調顏色和淡出；Y 軸移動是影片裡的小技巧 | 分兩種：靜態痕跡（焦痕、霜斑）用原生 `Decal`；要動畫的（裂痕蔓延、霜往外長、預警填滿）用自訂 shader 的投影方塊，靠遮罩閾值控制浮現 |
| 19 | Fake Decal Shader 當跨平台備援 | 本案只用 Forward+，不需要跨平台備援 | 不當備援；它的寫法正好拿來做第 18 條的動畫投影貼花 |
| 20 | `DynamicLight` 小怪停用 | 對 | 沿用既有 6 盞光源池 |
| 21 | `Audio_SFX` 每個技能一個 `AudioStreamPlayer3D`，Freesound＋FFmpeg | 音效來源是 Sonniss，播放走 `AudioManager.cue` | 規格只寫音效 id；FFmpeg 正規化保留給音效管線 |
| 22 | `Hitbox_Trigger` Area3D | 命中在核心邏輯 | 刪除 |
| 23 | 新 shader 註冊 `prewarm_registry.tres` 開機預熱 | Godot 4.4 起有 ubershader，載入時會預先編譯；官方建議是載入時就把會用到的特效放進場景 | 不另做註冊表：特效池在戰鬥載入時建好、掛在場景裡，就等於預熱。改用 Godot 內建的管線編譯計數做檢查（第 7 節）；匯出時開 Shader Baker |
| 24 | 三級預算 `mob_trash`、`elite_or_player`、`boss_ultimate` | 方向對；小怪攻擊是共用池畫的，預算要算「每次事件」 | 保留三級，見第 4 節 |

### 階段 5：截圖檢查

| # | 草稿 | 問題 | 修正 |
| --- | --- | --- | --- |
| 25 | 北歐暗灰雪地測試場景 | 兩張地圖是灰燼荒原和地下熔爐，沒有雪地；預警看不看得清楚要看實際地面 | 用 `map_proving_grounds` 試煉場做基準，再到兩張正式地圖各拍一次 |
| 26 | 固定視角 | 戰鬥鏡頭已定 | 一律用戰鬥鏡頭（55°、40、FOV 30），另拍一張放大圖給你看細節 |
| 27 | `mcp-server-godot-editor` 觸發、`take_screenshot` | 這個名稱查不到；實際的 `@fernforestgames/mcp-server-godot` 沒寫有輸入注入 | 用 autotest：放慢 `Engine.time_scale`，在預警（蓄力一半）、峰值、消散三個時間點截圖 |
| 28 | FPS ≥ 60 | 單一特效測 FPS 沒意義 | 單一特效：同時放 20 份量 GPU 時間；總量：`stress_600` |
| 29 | one_shot 結束零殘留節點 | 用池之後節點數本來就固定 | 斷言：特效播完後節點數和池的使用中數量都回到原值 |
| 30 | 冷啟動首幀不超過 33 ms | 對 | 再加：戰鬥中管線編譯計數（Surface、Draw）不增加 |
| 31 | 影像模型逐幀檢查 | Claude Code 能看截圖；但色票在 AgX 色調映射和發光後會偏 | 自動檢查只當初篩，抓黑框、過曝、硬切線；配色和質感由你在審查包確認 |

### 階段 6：自動修正

| # | 草稿 | 問題 | 修正 |
| --- | --- | --- | --- |
| 32 | 全過自動 git commit | 本案規定在 worktree 分支做、不碰 main，首件要你鎖定 | 只在 worktree 分支自動 commit；不合併、不推 main；鎖定和合併由你決定 |
| 33 | 局部重試最多 3 次 | 對 | 3 次還不過就停下來，寫進審查包等你看 |
| 34 | 8 條規則 | 其中 4 條要改 | 見第 8 節 |

### 工具名稱

| # | 草稿 | 查證結果 |
| --- | --- | --- |
| 35 | `fernforestgames/mcp-server-godot-editor` | 查不到；實際是 npm `@fernforestgames/mcp-server-godot`，能跑專案、截圖，沒寫輸入注入 |
| 36 | `alexmeckes/godot-claude-skills` 的 `godot-shader`、`godot-scene-design` | 專案存在，這兩個技能名查不到 |
| 37 | GodotPrompter 用 `agy plugin install` | 官方文件寫 `npx skills add`；`agy` 安裝方式查不到 |

**保留的好點子**：貼圖庫優先、RGBA 打包、NoiseTexture2D 烘焙、bpy 無頭腳本、Veo 黑底轉序列幀、小怪不開光、參數全部可調、三級預算、自動截圖初篩、修正規則回寫、先規劃再建置。

---

## 3. 架構：邏輯事件 → 特效池

```text
核心邏輯（XZ Vector2）
  技能施放 / 投射物生成 / 命中 / 消失 / 異常上身 / 疊滿爆發 / 死亡 / 預警開始 / 閃避
        │ 寫入（純資料，不碰場景樹）
        ▼
VfxEvents（RefCounted 環形緩衝，比照 SkillEffects）
        │ 每幀讀
        ▼
VfxDirector（新 helper，battle.gd 只加一行）
  ├─ 查 data/vfx/<id>.json → 要播哪些 VfxPreset、各自延遲多久
  ├─ 依效能等級和 LOD 刪減
  └─ 交給各池
        ▼
固定池（戰鬥載入時建好，同時完成預熱）
  網格池（侵蝕網格）｜粒子池（one_shot 重播）｜原生 Decal 池｜動畫投影貼花池
  序列幀池｜既有光源池（6 盞）｜AudioManager.cue
```

- 投射物本體：沿用現有投射物 MultiMesh，只換材質和拖尾。
- 異常狀態：顏色和邊光走敵人 shader 既有的 custom data（狀態旗標），不給 600 隻各掛粒子；只有疊滿爆發和死亡爆發用共用池。
- 預警：形狀和蓄力時間照 `HazardField`、`ThreatView` 現有資料。
- 頭目：BossView 的三個事件當特效掛點；大招可用池化的 AnimationPlayer 場景。
- 小怪死亡：屍體池下沉＋共用灰燼或元素爆散（已定案）。菁英、小頭目、頭目才做侵蝕溶解。

### 特效規格 `data/vfx/<id>.json`

三種 profile：`player_ability`、`monster_attack`、`monster_lifecycle`。

```json
{
  "id": "mg_frost_nova",
  "profile": "player_ability",
  "tier": "elite_or_player",
  "element": "frost",
  "events": {
    "cast":   [{"preset": "cast_ring_frost", "offset_ms": 0}],
    "impact": [
      {"preset": "ice_spikes_ring", "offset_ms": 0, "scale_from": "radius"},
      {"preset": "frost_spread_decal", "offset_ms": 40, "life_s": 1.2},
      {"preset": "ice_shards", "offset_ms": 90, "lod_drop": 1}
    ]
  },
  "light": {"color": "frost", "energy": 2.0, "life_s": 0.4},
  "sfx": {"cast": "cast_frost", "impact": "hit_frost_nova"}
}
```

- `sfx` 的 ID 和每個特效配哪些聲音，照 `vfx_textures.md` 第五節（2026-12-14 加）。
- `preset` 指向 `assets/vfx/presets/<preset>.tres`（`VfxPreset`，手感數值都是 `@export`：大小、過衝量、錯位間隔、震顫幅度、壽命、顏色代號、粒子數）。
- `lod_drop`：降到第幾級時拿掉這一層。
- Schema 放 `docs/schema/vfx.schema.json`，比照現有做法。

---

## 4. 效能預算（提議值，第一件樣品實測後回填）

### 三級預算（每次事件）

| 等級 | 動態光 | 粒子 | 繪製批次 | 碎塊碰撞 | 用在哪 |
| --- | --- | --- | --- | --- | --- |
| `mob_trash` | 0 | 24 以內 | 3 以內 | 不開 | 小怪攻擊、命中、死亡 |
| `elite_or_player` | 1（從光源池借） | 300 以內 | 8 以內 | 不開 | 玩家技能、閃避、菁英、小頭目 |
| `boss_ultimate` | 2 | 1,500 以內 | 16 以內 | 可開 | 頭目、災主大招 |

### 總量（`stress_600` 開滿技能）

| 項目 | 上限 |
| --- | --- |
| 最低 FPS | 45（既有門檻，不能退步） |
| 特效額外 GPU 時間（RTX 4060） | 2.5 ms |
| 同時 GPU 粒子 | 20,000 |
| 動態光 | 6 盞，無陰影 |
| 同時貼花 | 32 |
| 透明疊層 | 不做全螢幕大片加法混色 |

### 自動降級（看最近 1 秒平均幀時間）

- LOD 0：全開。
- LOD 1（超過 12 ms）：粒子數減半、碎塊和子發射器關閉。
- LOD 2（超過 16 ms）：粒子剩四分之一，只留預警、命中閃光和光源；頭目特效不降，預警永遠不降。

---

## 5. Skill、MCP 與免費貼圖庫導入方案

### 5.1 工具

| 工具 | 查證結果 | 方案 |
| --- | --- | --- |
| GodotPrompter（jame581，MIT） | 存在，支援 Godot 4.3+；`particles-vfx` 涵蓋 GPU 粒子、子發射器、拖尾、碰撞；效能交給 `godot-optimization` | 裝這兩個技能（已定案），由你在自己電腦執行：`npx skills add https://github.com/jame581/godotprompter --skill particles-vfx`，另一個同樣方式 |
| alexmeckes/godot-claude-skills（MIT） | 技能名查不到 | 不裝 |
| francosae/maneki-vfx（MIT，需 Godot 4.7+） | JSON 轉 shader、粒子在 shader 裡算；專案新、範例偏卡通 | 當參考，不當依賴 |
| Coding-Solo/godot-mcp（MIT） | 能開編輯器、跑專案、讀錯誤輸出 | 不裝；Claude Code 已能無頭跑 Godot 和 autotest |
| `@fernforestgames/mcp-server-godot` | 能跑專案、截圖 | 不裝；autotest 已涵蓋 |
| blender-mcp | 你之前決定不啟用 | 維持；用 bpy 腳本 |
| Cell Fracture | Blender 4.2 起為擴充套件 | 需要時再裝，只用一次 |
| Kimodo（NVIDIA） | 程式碼 Apache-2.0，權重可商用；30 關節骨架，沒有內建重定向 | 動作不夠時才試 |
| GVHMR、Rigsmith | 授權疑慮、查不到可靠專案 | 不用 |
| Effekseer、anyvfx、scenario 類、EmberGen、Krita、OpenToonz | 你已排除 | 同意排除 |

### 5.2 共用貼圖庫

位置 `assets/vfx/textures/`（不另開 `res://vfx/`，跟本案 `assets/` 慣例一致）：

| 子資料夾 | 內容 | 來源 |
| --- | --- | --- |
| `noise/` | 無縫雜訊（Perlin、Cellular、Value）各 2～3 種 | Godot `NoiseTexture2D` 烘焙，`seamless` 開啟 |
| `masks/` | 徑向、環形、扇形、條狀漸層 | 腳本產生 |
| `packed/` | RGBA 打包貼圖 | 打包腳本 |
| `shapes/` | 冰晶、火星、符文、裂痕、霜花 | 免費 CC0 或 Nano Banana 3 |
| `flipbooks/` | 爆炸煙、火團、霜霧序列幀（8×8） | CC0 或 Veo |

規則：

- 打包順序 R 侵蝕、G 細節、B 徑向或邊緣遮罩、A 扭曲。
- 遮罩和打包貼圖在 shader 裡**不加** `source_color`（以線性讀）；只有彩色貼圖才加。
- 尺寸 256～512，大型貼花 1024。
- 每張貼圖在 `assets/vfx/LICENSES.md` 記來源和授權。

### 5.3 腳本設計

| 腳本 | 做什麼 | 輸入 → 輸出 |
| --- | --- | --- |
| `tools/vfx/bake_noise.gd` | Godot 無頭執行，把 `NoiseTexture2D` 存成 PNG | `pipelines/vfx/noise_presets.json` → `noise/*.png` |
| `tools/vfx/pack_channels.py` | Pillow＋NumPy 把 4 張灰階打包成 1 張 RGBA | 打包表 → `packed/*.png` |
| `tools/vfx/video_to_flipbook.py` | OpenCV：黑底影片 → 亮度轉透明、預乘、裁切、取 64 格、檢查首尾接得上 | `%EG_ART_SOURCE%/vfx/video/*.mp4` → `flipbooks/*.png` |
| `tools/vfx/import_inbox.py` | 檢查回填的貼圖（尺寸、灰階、透明、檔名） | `%EG_ART_SOURCE%/vfx/inbox/` → `shapes/` |
| `tools/blender/vfx_meshes.py` | bpy 無頭產生 8 個基礎網格：劍氣弧、衝擊環、冰刺、柱、錐、半球殼、拖尾帶、閃避殘影用的外殼 | `pipelines/vfx/meshes.json` → `assets/vfx/meshes/*.glb` |
| `tools/blender/vfx_debris.py` | 切出 3～4 組通用碎塊，清掉 N 邊形轉三角形 | → `assets/vfx/meshes/debris_*.glb` |

---

## 6. 目錄、色票與 Skill 封裝藍圖

### 6.1 目錄（照本案現有慣例，不另開 `res://vfx/` 和 `scripts/`）

```text
pipelines/vfx/
  Core_VFX_Pipeline.md        本規劃書定稿
  Godot_VFX_QA.json           自動檢查項目
  VFX_Fix_Rules.json          自動修正規則（草稿叫 VFX_Patch_Rules.json，改名配合慣例）
  noise_presets.json  meshes.json  palette.json
.claude/skills/vfx-pipeline/SKILL.md
docs/schema/vfx.schema.json
data/vfx/<id>.json            每個技能或怪物招式一份
game/vfx/                     vfx_events.gd  vfx_director.gd  vfx_pools.gd  vfx_lod.gd  vfx_preset.gd
game/vfx/shaders/             erosion  flipbook  projected_decal  soft_particle
assets/vfx/                   textures/  meshes/  presets/  LICENSES.md
%EG_ART_SOURCE%/vfx/               inbox/  video/  （原始檔，不進遊戲）
tools/vfx/  tools/blender/    第 5.3 節的腳本
autotest/vfx_lab.gd           特效截圖與斷言情境
```

### 6.2 色票（已同意 2026-12-13；元素色 2026-12-13 對齊 repo `data/combat/elements.json`）

元素色和傷害數字、異常顏色共用 `elements.json`，特效直接讀那裡，不另訂。基底色只定色相；亮度和發光強度在 shader 另外調，因為加了發光、經過 AgX 後畫面上的顏色會偏亮。

| 用途 | 名稱 | HEX |
| --- | --- | --- |
| 玩家 | 霜白 | `#E8F1F5` |
| 玩家（水、冰） | 冰青（= elements.json water） | `#7FD0FF` |
| 玩家 | 古金（與號角同色系） | `#D9A840` |
| 玩家火焰 | 白熱核心 → 火橙（= fire） | `#FFF2D0` → `#FF7A2A`，外緣古金 |
| 玩家雷電（風元素） | 冷白電弧 → 薄荷青（= wind） | `#E6F0FF` → `#B8F0D8` |
| 神聖、暗 | 淡金、紫（= holy、dark） | `#FFF0A0`、`#A060FF` |
| 玩家血、狂怒 | 深紅帶金邊 | `#A3121E`，邊 `#D9A840` |
| 己方預警 | 金（沿用現值） | `#FFCC40` |
| 怪物 | 暗猩紅 | `#8E1B1B` |
| 怪物 | 焦炭琥珀 | `#C2611F` |
| 怪物 | 幽暗灰紫 | `#5A4A6B` |
| 怪物煙 | 焦黑 | `#2B2626` |
| 敵方預警（沿用現值） | 紅橘外圈、填滿 | `#FF261A`、`#FF401A` |
| 異常狀態 | 沿用敵人 shader 現有 7 色 | — |

暗猩紅、焦炭琥珀、幽暗灰紫用在怪物招式本體和腐化效果；敵方地面預警維持紅橘，才看得清楚、也和頭目洋紅外框分開。

### 6.3 Skill 封裝：`.claude/skills/vfx-pipeline/SKILL.md`

Claude Code 照這個流程做每一件特效：

1. 讀 `data/vfx/<id>.json`，沒有就照技能資料或怪物招式資料起草，過 Schema。
2. 先查共用庫（網格、貼圖、preset），能重用就不做新的。
3. 缺貼圖：先試 `NoiseTexture2D` 烘焙或遮罩腳本；還不夠才寫進 `%EG_ART_SOURCE%/vfx/inbox/`，交給你生。
4. 組 `VfxPreset`（`.tres`），只用池，不生成場景，不加 Area3D。
5. 跑 `autotest/vfx_lab`：三個時間點截圖＋斷言。
6. 失敗就照 `VFX_Fix_Rules.json` 修，最多 3 次。
7. 出五合一審查包到 `.artifacts/asset_review/`。
8. 首件等你 `LOCKED`；之後每件你看審查包。

### 6.4 閘門

| 閘 | 內容 | 通過條件 |
| --- | --- | --- |
| G1 規格 | `data/vfx/<id>.json` | 過 Schema、三段齊全（施放、飛行或持續、命中）、等級標好 |
| G2 共用素材 | 網格、貼圖、序列幀 | 匯入設定對、尺寸合規、授權有記錄 |
| G3 建置 | preset、材質、池 | 不生成場景、沒有 Area3D、參數都在 `@export` |
| G4 截圖 | `vfx_lab` 加兩張地圖 | 自動初篩過，審查包你看過 |
| G5 效能 | 單件 20 份＋`stress_600` | 第 4 節預算內 |
| G6 鎖定 | 首件 | 你標 `LOCKED`，修正規則回寫 |

---

## 7. 實機截圖檢查（階段 5 修正版）

情境 `autotest/vfx_lab.gd`：

- 地圖：`map_proving_grounds` 試煉場做基準；首件和每批完成時，在灰燼邊疆、尼達維勒深淵各補拍一次。
- 鏡頭：戰鬥鏡頭；另拍一張放大圖。
- 觸發：用 `press_action` 施放或閃避；怪物招式用試煉場叫怪。
- 時間點：`Engine.time_scale` 放慢，在預警或蓄力一半、峰值、消散三個時間點各拍一張。

程式斷言：

| 項目 | 條件 |
| --- | --- |
| 錯誤輸出 | 0 |
| 單件 GPU 時間 | 同時 20 份，符合等級預算 |
| 光源、粒子、繪製批次 | 符合等級預算 |
| 播完後 | 節點數和池使用中數量回到原值 |
| 首次播放 | 幀時間不超過 33 ms |
| 管線編譯 | 戰鬥開始後 Surface、Draw 兩個計數不增加 |
| 怪物預警覆蓋率 | 資料裡每個有 `windup` 的招式都有預警 preset |

截圖初篩（Claude Code 看圖）：透明邊黑框、過曝死白、地面硬切線、雜訊接縫、發射點有沒有對準、己方金和敵方紅橘分不分得出來。
配色和質感：由你在審查包確認。

---

## 8. 自動修正規則（`VFX_Fix_Rules.json`）

| 規則 | 草稿 | 修正後 |
| --- | --- | --- |
| VFX_FIX_01 序列幀黑框 | 換透明 PNG 或加法混色＋亮度轉透明 | 保留；黑底素材一律預乘處理 |
| VFX_FIX_02 過曝 | 壓低發光，純白面積少於 20% | 保留；只改特效本身的發光強度，不動全域環境的 glow |
| VFX_FIX_03 穿地 | Y 軸抬 0.03 m＋近距淡出 | 保留；貼花不適用（本來就貼地） |
| VFX_FIX_04 色調 | 對齊色票、飽和度 0.65 以下、混冰霧 | 只套在氛圍層（煙、塵、霧）；預警、異常色、暴擊、金色不套，否則看不清楚 |
| VFX_FIX_05 首發卡頓 | 補登預熱清單 | 改成：把該特效加進戰鬥載入時建的池；檢查管線編譯計數 |
| VFX_FIX_06 小怪預算與預警 | 超預算自動降級；缺預警自動補貼花 | 降級保留。預警由資料的 `windup` 決定，只補「資料有蓄力、畫面沒預警」的；沒有蓄力的招式不能自己加預警，那是玩法設計 |
| VFX_FIX_07 動作和碎塊 | 偵測機械等速就補過衝；碎塊誤用高模就換低模 | 過衝和錯位改成網格 preset 的預設曲線，檢查有沒有設，不靠看圖判斷；碎塊替換保留 |
| VFX_FIX_08 打包與接縫 | 超過 2 張灰階雜訊就合併；有接縫就開 `seamless` 重烘 | 保留；彩色貼圖不合併 |

共通：每條最多重試 3 次；只在 worktree 分支 commit；不合併、不推 main。

---

## 9. 三軌最小驗證計畫

順序：B → A → C。B 是已定的首件。

### 案例 B：玩家技能＋3D 實體衝擊 —— 冰霜新星 `mg_frost_nova`

草稿的「寒冰地刺突襲」用現有的冰霜新星來驗證。

- 施放：腳下霜白冰青法陣（動畫投影貼花）。
- 命中：冰刺從中心往外一圈圈錯位冒出，帶過衝回彈和微震，停留後縮回；冰晶碎塊噴出落地（這件開碰撞來驗證功能，量完成本再決定玩家技能要不要保留碰撞）；霜往外長的地面痕跡（投影貼花）。
- 光：冰青動態光 0.4 秒。
- 驗證：過衝和錯位曲線、往外移動的發射位置、碎塊碰撞、漸進霜痕、`elite_or_player` 預算。

### 案例 A：玩家閃現 —— 法師瞬移（blink）

法師瞬移已存在（SX-37，`dodge_view.gd` 目前是起點和落點兩道光柱）。

- 起點：玩家當下姿勢的殘影，用侵蝕 shader 化成冰塵消散（池裡 2 份，凍結當下骨架姿勢）。
- 途中：一道淡冰青拖尾。
- 落點：冰塵爆散＋霜花貼花（原生 `Decal`，貼圖由 Nano Banana 3 生，只要顏色和透明，不做法線）。
- 驗證：RGBA 打包的侵蝕、殘影池、回填貼圖流程、Antigravity 能不能直接生圖。
- 之後劍士衝刺殘影沿用同一套。

### 案例 C：怪物規範

**C1 小怪：焦木行者 `mob_charwood_walker` 的扇形重擊**

- 資料：`cone`，蓄力 1.2 秒、半徑 3、100 度。
- 預警：紅橘扇形，外框加隨蓄力長大的填滿。
- 出招：土塵揮擊（焦炭琥珀、焦黑）。
- 死亡：屍體池下沉＋共用灰燼爆散（不溶解，已定案）。
- 驗證：`mob_trash` 預算（0 光、粒子 24 以內），同時 40 隻一起出招時的成本。

**C2 溶解：火山灰巨像 `mini_ash_colossus` 死亡**

- 試煉場本來就能叫出它。
- 死亡：侵蝕溶解，邊緣焦炭琥珀發光，灰燼往上飄。
- 驗證：溶解 shader、`boss_ultimate` 預算。

---

## 10. 人機協作交接點與待拍板清單

### 需要你介入的節點

| 時機 | 你要做的 |
| --- | --- |
| 建置開始前 | 審這份規劃書 |
| 建置開始前 | 在自己電腦裝 GodotPrompter 兩個技能 |
| 案例 A | 在 Antigravity 試生一張遮罩；不行就照清單在 Gemini 或 Flow 生，存進 `%EG_ART_SOURCE%/vfx/inbox/` |
| 需要流體時 | 用 Veo 生黑底短片（3～5 組），存進 `%EG_ART_SOURCE%/vfx/video/` |
| 每件 G4 | 看審查包（配色、質感、看不看得清楚） |
| 首件 G6 | 標 `LOCKED` |
| 每批完成 | 決定要不要合併回 main |
| 動作不夠時 | 決定要不要用 Kimodo 補施法動作 |

### 待拍板

| 項目 | 狀態 |
| --- | --- |
| 鏡頭視角 | 已定（`05-art-direction`：55°、距離 40、FOV 30），不用再拍板 |
| 色票 HEX | 第 6.2 節，已同意（2026-12-13） |
| 效能上限 | 第 4 節是提議值，首件實測後回填給你確認 |
| 案例 C 拆成 C1 小怪和 C2 溶解 | 已同意（2026-12-13） |

---

## 11. 已定案（2026-12-13）

1. 火、雷、血系配色：依元素上色，玩家側加古金邊，怪物側暗紅帶煙。
2. 小怪死亡：屍體池下沉＋共用灰燼或元素爆散；溶解只給菁英、小頭目、頭目。
3. 玩家施法動作：先確認現有動作夠不夠，不夠才用 Kimodo 試做 4～6 個共用動作。
4. 工具：只裝 GodotPrompter 的 `particles-vfx`、`godot-optimization`，其他 MCP 不裝。
5. 首件：`mg_frost_nova`。
6. 整份規劃書、6.2 色票、案例 C 拆兩段：同意（Steven：「好先這樣」）。

---

## 12. 來源

- Le Lu，[Godot 3D VFX - Stunning Earth Effects Tutorial](https://www.youtube.com/watch?v=fe1bjORXeBg)
- Le Lu，[VFX Texture Creation: The ULTIMATE guide](https://www.youtube.com/watch?v=dMthnzpR-eU)
- 第三支影片 `peHi4w1SKEA` 兩次都讀不到（抓取服務被擋），內容未納入
- [Godot 4.7 文件：減少 shader 管線編譯卡頓](https://docs.godotengine.org/en/4.7/tutorials/performance/pipeline_compilations.html)
- [Antigravity 部落格：Nano Banana Pro](https://antigravity.google/blog/nano-banana-pro)
- [Gemini 浮水印設定](https://support.google.com/gemini/answer/17405358?hl=en)
- [Cell Fracture 擴充套件](https://extensions.blender.org/add-ons/cell-fracture/)
- GitHub：jame581/godotprompter、alexmeckes/godot-claude-skills、francosae/maneki-vfx、Coding-Solo/godot-mcp、nv-tlabs/kimodo、zju3dv/GVHMR
- npm：@fernforestgames/mcp-server-godot
