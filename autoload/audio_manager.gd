extends Node
## AudioManager：音效池與音樂。
## 還沒有任何音效資產：cue 只記下被呼叫的音效 ID 與次數（情境檢查呼叫點用），不發出聲音。

## 音效 ID → 被呼叫的次數。
var cues: Dictionary[StringName, int] = {}


## 播放一個音效（目前只記錄）。
func cue(id: StringName) -> void:
	cues[id] = cues.get(id, 0) + 1
