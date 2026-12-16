# 配樂 Prompt 規劃書（WP8.5，DEMO 9 首）

> 階段 8 WP8.5 用。依據：`docs/plans/phase-08-art-2d-audio.md` WP8.5（Gemini 生成；Claude 給提示詞）、`docs/design/05-art-direction.md` 第 8 節（原始檔 `%EG_ART_SOURCE%/audio/bgm_raw/`；Claude 用 ffmpeg 轉 OGG、統一響度、做循環接點，接點由使用者聽）與第 9 節（先做樣品）、`docs/design/03-formulas.md`（頭目 2:30／5:00／7:30／10:00 登場，災主在地圖指定時間登場）、`story.md`（永恆黃昏、加拉爾號角）、`map01_ashen_marches.md`（536 無夏之年、太陽熄滅、焦土領主厄斯克）。
> 2026-12-13：第一版 8 首，全部純演奏；灰燼邊疆先生 A（純民謠）、B（惆悵加人聲）兩版樣品比較。
> **2026-12-14 重新設計**（Steven 同意 4 點）：
> 1. 地圖曲分三段（殘燼、行軍、決死），越打越強，**用頭目戰當換段點**，不照固定時間換。
> 2. 頭目曲、災主曲每章各一首（後來第二章改沿用第一章，見下方補充）。
> 3. 古諾斯語歌詞只放災主曲和標題曲；地圖曲只在第三段用無歌詞人聲；頭目曲用男聲合唱喊短詞。
> 4. 舊的灰燼邊疆 A／B 樣品不用了（`bgm_ashen_marches`、`bgm_ashen_marches_b` 作廢）。
> **2026-12-14 補充**（Steven）：第二章尼達維勒深淵的音樂**全部沿用第一章**（三段、頭目、災主同 5 首），不另外生。DEMO 共 9 首。
> **要改專案規則**：`05-art-direction.md` 第 8 節寫「純演奏」，要改成「地圖曲第三段可有無歌詞人聲，頭目曲、災主曲、標題曲可有古諾斯語合唱」。這是 repo 文件，請 Claude Code 改。

> **做法：【音樂】**　Gemini 的音樂生成（Lyria 3 Pro），一次一首。每段 prompt 都是完整的，直接整段貼，不用另外貼共用段。

## 檔案存放位置

原始檔放 `%EG_ART_SOURCE%/audio/bgm_raw/<ID>_v1.mp3`；遊戲用的放 `assets/audio/bgm/<ID>.ogg`（Claude Code 轉）。下面的 ID 是【提案】，你同意後在 `02-naming.md` 登記。

| # | 曲目 | ID | 長度 | 循環 | 什麼時候播 | 狀態 |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | 標題 | `bgm_title` | 2～3 分 | 循環 | 標題、選角、創角 | 待改：要加古諾斯語（海姆達爾那句），之後一起改 |
| 2 | 主城 | `bgm_hub` | 2～3 分 | 循環 | 加拉爾堡（主城） | 可生 |
| 3-1 | 灰燼邊疆 第一段「殘燼」 | `bgm_ashen_marches_1` | 2～2.5 分 | 循環 | 開局到第 1 個頭目 | **可生** |
| 3-2 | 灰燼邊疆 第二段「行軍」 | `bgm_ashen_marches_2` | 2～2.5 分 | 循環 | 第 1 個頭目倒下到第 3 個頭目 | **可生** |
| 3-3 | 灰燼邊疆 第三段「決死」 | `bgm_ashen_marches_3` | 2～2.5 分 | 循環 | 第 3 個頭目倒下到災主 | **可生，最先生** |
| 3-4 | 灰燼邊疆 頭目 | `bgm_ashen_marches_boss` | 1.5～2 分 | 循環 | 第一章 4 個頭目 | **可生** |
| 3-5 | 灰燼邊疆 災主（厄斯克） | `bgm_ashen_marches_calamity` | 2.5～3 分 | 循環 | 厄斯克登場到被擊倒 | **可生** |
| — | 尼達維勒深淵（第二章） | 沿用 3-1～3-5 | — | — | 第二章照同一套換段規則播 | 不另外生 |
| 7 | 凱旋 | `bgm_victory` | 10～15 秒 | 不循環 | 通關結算 | 可生 |
| 8 | 陣亡 | `bgm_defeat` | 10～15 秒 | 不循環 | 陣亡結算 | 可生 |

> 作廢的 ID：`bgm_ashen_marches`、`bgm_ashen_marches_b`（舊樣品）、`bgm_nidavellir_deeps`、`bgm_boss`、`bgm_calamity`。
> 第二章沿用第一章 5 首：Claude Code 在第二章的地圖設定裡指到 `bgm_ashen_marches_1`～`_3`、`_boss`、`_calamity` 就好，不用複製檔案。
> 載入畫面不另外配樂：前一首淡出，下一首在進場後淡入。
> 重生的版本把 `v1` 改 `v2`，舊的留著。

## 一局怎麼播（給 Claude Code 做 AudioManager 用）

一局約 12 分鐘。每段地圖曲只播 2～3 分鐘、大約循環一次，所以不會膩；頭目戰本來就換歌，頭目倒下後接下一段，聽起來是「升級了」。

| 時間 | 播什麼 |
| --- | --- |
| 0:00～2:30 | 第一段「殘燼」 |
| 2:30 第 1 個頭目 | 頭目曲 |
| 頭目倒下後 | 第二段「行軍」 |
| 5:00 第 2 個頭目 | 頭目曲 |
| 頭目倒下後 | 第二段，從上次停的地方接著播 |
| 7:30 第 3 個頭目 | 頭目曲 |
| 頭目倒下後 | 第三段「決死」 |
| 10:00 第 4 個頭目 | 頭目曲 |
| 頭目倒下後 | 第三段，從上次停的地方接著播 |
| 災主登場（約 12:00） | 災主曲，到災主倒下 |
| 災主倒下 | 凱旋 |
| 玩家陣亡 | 陣亡 |

換歌規則：

- **地圖曲 → 頭目曲／災主曲**：地圖曲 1 秒淡出，頭目曲直接全音量進。
- **頭目倒下 → 下一段**：頭目曲 1.5 秒淡出，留約 2 秒只剩環境風聲，再進下一段（淡入 1 秒）。
- **同一段被頭目打斷又回來**：記住播放位置，從那裡接著播，不要從頭再聽一次前奏。
- **升級選卡、暫停**：音樂不停，壓低約 8 dB 並加低通濾波，回到戰鬥再恢復。
- **頭目比預定時間早死或晚死**：照實際事件換段，不看時鐘。
- **響度**：三段地圖曲比頭目曲小一點，頭目曲比災主曲小一點；人聲段落混音時再往後壓，不能蓋過技能音效。

## 生成方式

1. **先生 3-3 第三段「決死」**：它最完整，定第一章的主旋律、樂器、人聲和混音。聽過對了再生 3-1、3-2，最後頭目和災主。
2. **三段要聽起來是同一首**：AI 每次不一定生出同一段旋律，所以三段 prompt 都寫了同一句主旋律。生好後你聽三段像不像同一首；差太多就重生。
   - 如果改用 Suno：可以用它的 Cover 功能，把定稿的第三段上傳，貼 3-1 或 3-2 的 prompt 改成慢版，旋律最穩。Suno 免費方案不能商用，要用就付費方案。
3. **有歌詞的兩首（3-4、3-5）**：prompt 後面有「歌詞」段。
   - Gemini 只有一個輸入框：prompt 和歌詞一起貼。
   - Suno 分風格和歌詞兩欄：歌詞段貼歌詞欄，其餘貼風格欄。
   - 歌詞用的是**拼音寫法**（照英文字母念起來接近古諾斯語），AI 比較唱得出來；原文和意思列在下面「歌詞原文」。唱得太怪就多生幾版挑；還是不行，那段就改成無歌詞人聲（把歌詞段刪掉，prompt 裡的 Old Norse 改成 wordless）。
4. 長度：要用 **Lyria 3 Pro** 才能生到 3 分鐘（Google 說明這是付費方案的功能）。如果你的方案只能生 30 秒，先別生，告訴我，我改做法。
5. 一首可以多生幾次，挑最好的一版。**挑的時候注意**：開頭有沒有直接進主節奏、結尾有沒有收在同一個節奏上（沒有淡出、沒有放慢、沒有大結尾），這兩點決定能不能接成循環。
6. 不要在提示詞裡加任何現有遊戲、電影、作曲家或樂團的名字。
7. 生好後 Claude Code 會：轉成 OGG、統一響度、找循環接點（接點順不順要你聽）；7、8 兩首不循環，只修頭尾的空白。

## 音樂風格規則

| 項目 | 規則 |
| --- | --- |
| 世界觀 | 號角吹響後世界卡在「永恆黃昏」，灰燼不落、太陽黯淡。音樂惆悵、冷、壯闊，像一個已經失去的世界，但越打越有勇氣 |
| 樂器 | 北歐黑暗民謠加管弦：大提琴獨奏、鍵琴（nyckelharpa）、弓弦里拉琴、手搖弦琴（hurdy-gurdy）、弦樂、框鼓、戰鼓、低音長號角（lur）、低音銅管、木笛 |
| 人聲 | 地圖曲只有第三段有，無歌詞（啊、喔）；頭目曲男聲合唱喊短詞；災主曲、標題曲用古諾斯語歌詞；主城、凱旋、陣亡純演奏 |
| 調性 | 第一章 D 小調；頭目曲 C 小調；主城、凱旋可以大調或明亮的調式 |
| 混音 | 遊戲背景音樂：中低頻飽滿但不吵，留空間給技能和打擊音效；不要電影預告式的爆炸感 |
| 循環 | 開頭直接進主節奏（沒有長前奏、沒有淡入），結尾收在同一個節奏上（沒有淡出、沒有放慢、沒有大結尾） |
| 禁止 | 電子合成器、EDM、電吉他、現代流行或搖滾鼓組、流行唱腔、饒舌 |

## 兩個共用旋律

- **灰燼哀歌（第一章主旋律）**：3-1、3-2、3-3 唱同一句，3-4 頭目曲和 3-5 災主曲各引用一段。D 小調：從 A 起，往上 D、E、F，停在 F，再落回 E、D、C、D；第二句高一點回應，停在 A 不解決。
- **號角動機**（標題、各章災主、凱旋共用）：主音長音 → 往上跳五度、拉長 → 再上一個音 → 落回五度。D 小調是 D、A、B♭、A；凱旋改大調是 D、A、B、A。

AI 每次生出來不一定是同一組音，**生好後請你聽是不是同一句**；差太多就重生。

## 歌詞原文（古諾斯語）

全部取自《女巫的預言》（Völuspá）原文，約一千年前的詩，沒有版權。節次依 Codex Regius 版（有些版本是 46、57、41 節）。

| 用在 | 原文 | 拼音寫法（貼給 AI 的） | 意思 |
| --- | --- | --- | --- |
| 3-4 頭目 | Ragna rǫk | RAHG-na rok | 諸神的命運（諸神黃昏） |
| 3-5 災主 | Sól tér sortna, sígr fold í mar（55 節） | Sohl tyair sort-na, seegr fold ee mar | 太陽轉黑，大地沉入海 |
| 3-5 災主 | hverfa af himni heiðar stjǫrnur（55 節） | hwer-va av him-ni hay-thar styor-noor | 明亮的星辰從天上消失 |
| 3-5 災主 | geisar eimi við aldnara（55 節） | gay-sar ay-mi vith ald-na-ra | 灰煙火氣席捲大地 |
| 3-5 災主 | leikr hár hiti við himin sjálfan（55 節） | layk-r hahr hi-ti vith hi-min syahl-van | 烈焰高竄，直抵天穹 |
| 3-5 災主 | svǫrt verða sólskin of sumur eptir（40 節，H 本寫法） | svort ver-tha sohl-skin ov soo-moor ep-tir | 往後的夏天，陽光都是黑的（對到第一章的無夏之年） |
| 3-5 災主、之後標題 | hátt blæss Heimdallr, horn er á lopti（45 節） | haht blais haym-dahl-r, horn er ah lof-ti | 海姆達爾高聲吹響，號角舉向天空（就是加拉爾號角） |

---

## 1. 標題（`bgm_title`）【待改：之後加古諾斯語】

> 標題、選角、創角都放這首。從號角開始，讓玩家第一耳就聽到「加拉爾號角」。之後會加「hátt blæss Heimdallr」那句女聲吟唱，你說要做時我再改；現在要先試可以照這版生。

```text
Original instrumental background music for a dark-fantasy Norse action video game (not based on any existing game, film, composer or band).
Style: dark Nordic folk with a cinematic edge, played on acoustic and traditional instruments: frame drums, bowed lyre, nyckelharpa, hurdy-gurdy, long low wooden horns, wooden flute, and low strings. Realistic, warm, natural recorded sound with a sense of large space.
The world is trapped in an eternal twilight after a great war-horn was sounded: cold, ashen, vast and grim, with a stubborn heroic warmth.
Track: the main title theme, played on the title screen and character select.
About 70 BPM, in D minor, slow and solemn.
Signature motif: a four-note horn call played by a long low wooden horn: the root note held long, then a leap up a perfect fifth held long, then one step higher, then falling back to the fifth. In D minor this is D, A, B-flat, A. State this motif clearly and recognizably.
Structure: it opens directly with the signature horn call, distant and echoing across a vast cold landscape over a low string drone; then a sparse, beautiful bowed lyre melody enters, joined by soft frame drum and a quiet nyckelharpa counter-melody; in the middle the horn call returns, fuller, with low strings swelling; then it settles back to the lyre melody and drone.
Mood: vast, cold, lonely, but with a quiet hope, like the last light before a long journey.
Strictly instrumental: no vocals, no lyrics, no choir. No electronic synths, no electric guitars, no modern drum kit.
Loopable: the energy and instruments stay consistent; no fade-in, no fade-out, no big final ending; the end returns to the low drone and lyre so it can loop back to the horn call.
Length about 2 to 3 minutes.
```

## 2. 主城（`bgm_hub`）

> 加拉爾堡：黑色花崗岩山壁前的五層半環城、火盆、鐵匠鋪、盟誓廣場。玩家在這裡整裝、精煉、聽劇情，要能聽很久不累。

```text
Original instrumental background music for a dark-fantasy Norse action video game (not based on any existing game, film, composer or band).
Style: dark Nordic folk played on acoustic and traditional instruments, realistic, warm, natural recorded sound.
Track: the music of a fortress town carved into a black cliff, the last safe place in an ashen world under an eternal twilight; the player spends long stretches here preparing.
About 85 BPM, in a warm Dorian mode, calm and steady.
Plucked lyre and nyckelharpa carry a gentle, singable folk melody; soft hand drum and a light frame drum keep an easy walking pulse; a wooden flute answers the melody; quiet hurdy-gurdy drone underneath; occasional distant soft horn note far in the background.
Mood: warm hearth fires, people at work, safe and resilient, a little weary but not sad. Gentle enough to listen to for a long time without fatigue; no sudden loud moments.
Strictly instrumental: no vocals, no lyrics, no choir. No electronic synths, no electric guitars, no modern drum kit.
Mixed as game background music, leaving room for sound effects on top.
Loopable: consistent energy and instruments from start to end; no intro, no fade-in, no fade-out, no final ending; end on the same pulse it began with.
Length about 2 to 3 minutes.
```

---

## 3. 灰燼邊疆（第一章，5 首）

> 第一章：焦土荒原、燒毀的麥田、古墳、灰燼池，太陽熄滅三年的無夏之年，遠方是焦土領主厄斯克。
> 生的順序：**3-3 → 3-1 → 3-2 → 3-4 → 3-5**。

### 3-1. 第一段「殘燼」（`bgm_ashen_marches_1`）

> 開局到第 1 個頭目（0:00～2:30）。玩家還弱、怪還少。惆悵、孤單，但一直在前進；不能是安靜的氛圍音樂，要有節拍。不放人聲。

```text
Original background music for a dark-fantasy Norse action video game (not based on any existing game, film, composer or band).
Style: melancholic dark-fantasy music with Nordic folk colors, played on acoustic and orchestral instruments; realistic, warm, natural recorded sound with a sense of large cold space.
Track: the first part of the battle music for the first region, a cold heath of burned wheat fields, barrows and ash pools under a dead black sun, in a summer that never came. These are the first minutes of a long fight: the hero is still alone and weak, walking through the ash.
About 90 BPM, in D minor.
Main melody (the region's lament, keep it simple and memorable): it starts on A, climbs D, E, F, lingers on F, then falls back E, D, C and settles on D; the second phrase answers a little higher and ends unresolved on A.
A solo cello sings the main melody, slow and aching; a nyckelharpa answers each phrase; a soft but steady frame-drum pulse keeps moving from the very first beat; a low string drone and a quiet hurdy-gurdy like cold wind underneath; a sparse bowed lyre adds a second voice. No big war drums yet.
Mood: melancholy, lonely, the memory of a lost world, sad and beautiful, but always moving forward; not ambient, not sleepy.
Strictly instrumental: no vocals, no choir, no lyrics. No electronic synths, no electric guitars, no modern drum kit.
Mixed as game background music: quiet enough to leave clear room for combat sound effects on top.
Loopable: start directly on the drum pulse and cello with no intro and no fade-in; keep the same energy and instruments throughout; end on the same pulse it began with, with no fade-out, no slowing down and no big final ending.
Length about 2 to 2.5 minutes.
```

### 3-2. 第二段「行軍」（`bgm_ashen_marches_2`）

> 第 1 個頭目倒下到第 3 個頭目（中間有 5:00 那個）。同一段旋律交給弦樂，戰鼓加入，咬牙往前推。還不放人聲。

```text
Original background music for a dark-fantasy Norse action video game (not based on any existing game, film, composer or band).
Style: melancholic dark-fantasy music with Nordic folk colors, played on acoustic and orchestral instruments; realistic, warm, natural recorded sound with a sense of large cold space.
Track: the second part of the battle music for the first region, a cold heath of burned wheat fields, barrows and ash pools under a dead black sun. The fight has grown: more undead, the hero stronger, pushing deeper into the ash.
About 105 BPM, in D minor.
Main melody (the same lament as before): it starts on A, climbs D, E, F, lingers on F, then falls back E, D, C and settles on D; the second phrase answers a little higher and ends unresolved on A.
The string section now carries the main melody, warm and wide; the solo cello plays a counter-melody underneath; war drums join the frame drums in a steady marching rhythm from the first beat; long low horns answer the ends of phrases; a hurdy-gurdy adds grit; a fast plucked or hammered string line keeps the motion going.
Mood: grim determination, melancholy turning into resolve; tense and driving, but still sad at heart.
Strictly instrumental: no vocals, no choir, no lyrics. No electronic synths, no electric guitars, no modern drum kit.
Mixed as game background music: full low and mid range but not harsh, leaving room for combat sound effects on top.
Loopable: start immediately at full groove with no intro and no fade-in; keep the same energy and instruments throughout; end on the same drum pulse it began with, with no fade-out, no slowing down and no big final ending.
Length about 2 to 2.5 minutes.
```

### 3-3. 第三段「決死」（`bgm_ashen_marches_3`）【最先生】

> 第 3 個頭目倒下到災主（中間有 10:00 那個）。全編制，旋律最大，無歌詞女聲在上面飛、男聲合唱墊底。人聲有進有出，不要從頭唱到尾。

```text
Original background music for a dark-fantasy Norse action video game (not based on any existing game, film, composer or band).
Style: melancholic, emotional dark-fantasy orchestral music with Nordic folk colors: solo cello, nyckelharpa, bowed lyre, full strings, frame drums and big war drums, low brass and long low horns, hurdy-gurdy; realistic, natural recorded sound, rich and wide.
Track: the third and final part of the battle music for the first region, a cold heath of burned wheat fields, barrows and ash pools under a dead black sun. The hordes are endless now and the lord of this land is close; the hero fights on with desperate courage.
About 118 BPM, in D minor.
Main melody (the same lament as before, now at its biggest): it starts on A, climbs D, E, F, lingers on F, then falls back E, D, C and settles on D; the second phrase answers a little higher and ends unresolved on A.
War drums pound from the very first beat with a fast, relentless string ostinato; full strings and low horns play the main melody big and wide; the solo cello and nyckelharpa return between phrases.
Voices: only wordless vocals on open vowels like "ah" and "oh", no lyrics and no real words. A solo female voice, ethereal and aching, soars over the biggest phrases of the melody; a deep wordless male choir swells underneath. The voices come and go: they lead the climax, then drop out so the drums and strings drive alone, then return.
Mood: heartbreaking and heroic at once; melancholy turned into fierce, desperate courage.
No electronic synths, no EDM, no electric guitars, no modern drum kit, no pop vocals.
Mixed as game background music: rich and wide but not harsh, with the voices sitting slightly back, leaving room for combat sound effects on top.
Loopable: start immediately at full intensity with no intro and no fade-in; keep the same energy throughout; end on the same driving pulse it began with, with no fade-out, no slowing down and no big final ending.
Length about 2 to 2.5 minutes.
```

### 3-4. 頭目（`bgm_ashen_marches_boss`）

> 第一章 4 個頭目（2:30、5:00、7:30、10:00）都用這首，每場大約一分鐘。比地圖曲急、比災主曲小，要一聽就知道「大傢伙來了」。引用灰燼哀歌的前半句改快改狠，男聲合唱在幾個地方喊「Ragna rǫk」當戰吼。

```text
Original background music for a dark-fantasy Norse action video game (not based on any existing game, film, composer or band).
Style: aggressive dark-fantasy battle music with Nordic folk colors: pounding war drums and frame drums, fast bowed strings, low brass and long low horns, snarling hurdy-gurdy, deep male choir; realistic, natural recorded sound.
Track: the music for a powerful boss monster that appears in the middle of a long battle on a burned, ashen heath; it plays until the boss falls.
About 135 BPM, in C minor, urgent and aggressive.
Pounding war drums with fast frame-drum rolls from the very first beat; a fast, driving bowed-string ostinato; aggressive short stabs from low horns and low brass; the hurdy-gurdy adds a snarling edge.
Melody: a fast, harsh fragment of the region's lament, hammered out by low strings and horns: up D, E, F, then down E, D, C, repeated like a threat.
Voices: a deep male choir shouts a short Old Norse war chant, "Ragna rok", in strong rhythmic unison on the drum hits, like warriors chanting before a charge. Only short shouted chants at a few points, not sung all the time, no other words.
Mood: danger and adrenaline, a big threat has arrived; clearly more intense than the normal battle music, but smaller in scale than the final battle.
No electronic synths, no EDM, no electric guitars, no modern drum kit.
Mixed as game background music, leaving room for combat sound effects on top.
Loopable: start immediately at full intensity with no intro and no fade-in; keep the same energy throughout; end on the same driving pulse it began with, with no fade-out, no slowing down and no big final ending.
Length about 1.5 to 2 minutes.
```

歌詞（Gemini 貼在 prompt 後面；Suno 貼歌詞欄）：

```text
[Chant - deep male choir, shouted in unison on the drum hits]
RAHG-na rok! RAHG-na rok!

[Instrumental - drums, strings and horns]

[Chant - deep male choir]
RAHG-na rok! RAHG-na rok!

[Instrumental - drums, strings and horns, same driving pulse as the beginning]
```

### 3-5. 災主：焦土領主厄斯克（`bgm_ashen_marches_calamity`）

> 第一章最後的災主，全章最高潮。號角動機當英雄核心，灰燼哀歌變成大合唱。男聲合唱唱《女巫的預言》太陽轉黑那節，女聲獨唱「往後的夏天陽光都是黑的」，副歌全體合唱「海姆達爾高聲吹響，號角舉向天空」配號角動機。
> 厄斯克如果之後確定有第二階段（例如血量剩一半），可以再生一首加強版接在後半；現在先一首。

```text
Original background music for a dark-fantasy Norse action video game (not based on any existing game, film, composer or band).
Style: epic, tragic dark-fantasy orchestral music with Nordic folk colors: huge war drums and deep frame drums, fast bowed strings, low strings, hurdy-gurdy, long low wooden horns and low brass, bowed lyre and nyckelharpa, a deep male choir and a solo female voice; realistic, natural recorded sound with a vast space.
Track: the climactic battle against a giant demon lord of scorched earth, a five-meter titan in a molten iron crown dragging a burning sword, ruler of a land where the sun went black; the hardest and most important fight of the region.
About 140 BPM, in D minor, massive and fierce.
Signature motif: a four-note horn call played by long low wooden horns: the root note held long, then a leap up a perfect fifth held long, then one step higher, then falling back to the fifth. In D minor this is D, A, B-flat, A. It is the heroic core of the track; state it clearly and recognizably.
Second melody: the region's lament (it starts on A, climbs D, E, F, lingers on F, then falls back E, D, C and settles on D), now sung by the full choir, huge and tragic.
Structure:
Part 1: huge war drums and a relentless string ostinato from the very first beat; the horns blast the horn call.
Part 2: the deep male choir sings the first Old Norse verse in a dark, chanted unison over the driving rhythm.
Part 3: the solo female voice soars high and aching over the full orchestra, singing the Old Norse line about the black sunshine.
Part 4: the refrain: the full choir sings the Old Norse refrain on the horn-call melody while the horns play it with them, higher and stronger, like the great horn being sounded again in defiance.
Part 5: the voices drop out and the drums and strings drive at the same tempo as the beginning, ready to loop back to Part 1.
The vocals are sung in Old Norse, exactly as written in the lyrics.
Mood: overwhelming scale, doom and desperate courage; the hero facing a titan at the end of the world; fierce, epic and heartbreaking, the peak of the region, but still clean enough to hear the sound effects.
No electronic synths, no EDM, no electric guitars, no modern drum kit, no pop vocals.
Mixed as game background music: huge but not harsh, voices slightly back, leaving room for combat sound effects on top.
Loopable: no long intro, no fade-in, no fade-out, no slowing down and no big final ending; it ends on the same driving pulse it began with.
Length about 2.5 to 3 minutes.
```

歌詞（拼音寫法；Gemini 貼在 prompt 後面，Suno 貼歌詞欄）：

```text
[Intro - war drums, strings and the horn call, no vocals]

[Verse 1 - deep male choir, dark chanted unison]
Sohl tyair sort-na, seegr fold ee mar,
hwer-va av him-ni hay-thar styor-noor.

[Verse 2 - deep male choir]
Gay-sar ay-mi vith ald-na-ra,
layk-r hahr hi-ti vith hi-min syahl-van.

[Bridge - solo female voice, high and aching]
Svort ver-tha sohl-skin ov soo-moor ep-tir...

[Chorus - full choir, on the horn call melody, with the horns]
Haht blais haym-dahl-r, horn er ah lof-ti!
Haht blais haym-dahl-r, horn er ah lof-ti!

[Outro - instrumental, drums and strings, same driving pulse as the beginning]
```

---

## 4. 尼達維勒深淵（第二章）【沿用第一章】

> Steven 2026-12-14：第二章音樂全部沿用第一章的 3-1～3-5，不另外生。換段規則一樣（三段用頭目戰換段，災主登場播災主曲）。
> 舊的單首版（`bgm_nidavellir_deeps`）作廢。

---

## 7. 凱旋（`bgm_victory`）

> 通關結算時播一次，不循環。號角動機改大調。純演奏。

```text
Original instrumental music for a dark-fantasy Norse action video game (not based on any existing game, film, composer or band).
Style: dark Nordic folk with a cinematic edge, played on acoustic and traditional instruments; realistic, warm, natural recorded sound.
Track: a short victory fanfare after defeating the calamity lord, played once on the results screen; not a loop.
About 90 BPM, in D major, bright and proud.
It begins at once with a four-note horn call played boldly on long low wooden horns over strong war drum hits: the root note held long, then a leap up a perfect fifth held long, then one step higher, then falling back to the fifth (D, A, B, A). The strings and drums build to a bright, resolved major chord; then a short, gentle bowed lyre tail rings out over a soft drone.
Mood: triumph, relief and pride, with a warm glow, like a flame surviving in the ash.
Strictly instrumental: no vocals, no lyrics, no choir. No electronic synths, no electric guitars, no modern drum kit.
It has a real, clear ending (this one is allowed to end). No intro, no fade-in.
Length about 10 to 15 seconds.
```

## 8. 陣亡（`bgm_defeat`）

> 陣亡結算時播一次，不循環。純演奏。

```text
Original instrumental music for a dark-fantasy Norse action video game (not based on any existing game, film, composer or band).
Style: dark Nordic folk played on acoustic and traditional instruments; realistic, natural recorded sound.
Track: a short mournful sting when the hero falls in battle, played once on the results screen; not a loop.
About 60 BPM, in D minor, slow and heavy.
It begins at once with a single long low horn note, joined by a slow, sad bowed string line descending step by step, with one soft low drum hit; it ends on a dark, unresolved low chord that rings out and dies away into silence.
Mood: loss and exhaustion, the ash settling, but quiet rather than dramatic; it should make the player want to try again, not feel crushed.
Strictly instrumental: no vocals, no lyrics, no choir. No electronic synths, no electric guitars, no modern drum kit.
It has a clear ending and may die away naturally. No intro, no fade-in.
Length about 10 to 15 seconds.
```

---

## 不在這份

- **反轉後的主城曲**（`story.md`：據點陷入血紅黃昏，換成低沉單音豎琴）：第 8 章之後才發生，現在只做到第 2 章，先不做。
- **第 3 章以後的地圖曲**：要不要每章各自一套，之後再決定；要的話照第一章的寫法寫 5 首。
- **音效**：用 Sonniss GDC Bundle（`05-art-direction.md` 第 8 節），由 Claude Code 挑候選做試聽頁，你選；不寫 prompt。
- **事件或劇情的專屬短曲**（例如號角低鳴事件、密米爾之泉的記憶投影）：目前不做，用音效處理；之後需要再加。

## 檢查清單（生好後）

- [ ] 3-3 先生：主旋律記不記得住、人聲會不會蓋過音效、聽兩輪會不會膩。對了再生其他 4 首。
- [ ] 3-1、3-2、3-3 聽起來是同一首的三個強度；3-1 惆悵但有節拍，不是氛圍音樂。
- [ ] 3-1、3-2 沒有人聲；3-3 只有無歌詞人聲，而且有進有出。
- [ ] 3-4 的「Ragna rǫk」只喊幾次，聽起來像戰吼不像歌。
- [ ] 3-5 古諾斯語唱得出來、聽起來不怪；副歌和號角動機同一句。唱不好就改無歌詞版。
- [ ] 3-4 頭目比地圖曲急，3-5 災主又比頭目大。
- [ ] 1、3-5、7 聽得出同一句號角動機。
- [ ] 1～3-5 開頭直接進主節奏，結尾沒有淡出、沒有放慢、沒有大結尾（能接成循環）。
- [ ] 7、8 長度 10～15 秒，有清楚的結尾。
- [ ] 沒有任何現有遊戲、電影、作曲家的名字或明顯的旋律借用。
- [ ] Claude Code 做好循環接點和換段規則後，你實際打一局聽換段順不順。
