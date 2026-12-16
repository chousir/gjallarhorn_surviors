shader_type spatial;
render_mode unshaded, cull_front;
// 菁英、頭目、災主的外框（灰盒）：把模型沿法線往外推一點、只畫背面，所以只在輪廓外圍露出一圈。
// 當成怪物材質的 next_pass 使用（EnemyView）。INSTANCE_CUSTOM.y 是 EnemyView 寫入的狀態旗標。

#include "res://game/enemies/enemy_outline.gdshaderinc"

varying flat int outline_flags;

void vertex() {
	outline_flags = int(INSTANCE_CUSTOM.y + 0.5);
	VERTEX += NORMAL * outline_width(outline_flags);
}

void fragment() {
	ALBEDO = outline_albedo(outline_flags);
}
