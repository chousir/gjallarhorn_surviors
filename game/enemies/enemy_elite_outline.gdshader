shader_type spatial;
render_mode unshaded, cull_front;
// 菁英的黃色外框（灰盒）：把模型沿法線往外推一點、只畫背面，所以只在輪廓外圍露出一圈。
// 當成怪物材質的 next_pass 使用（EnemyView）。

uniform vec3 outline_color : source_color = vec3(1.0, 0.82, 0.1);
uniform float width = 0.12;

void vertex() {
	VERTEX += NORMAL * width;
}

void fragment() {
	ALBEDO = outline_color;
}
