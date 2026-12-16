shader_type spatial;
render_mode unshaded, cull_front, skip_vertex_transform;
// 頭目與災主骨架模型的外框（BossView，boss_surface 的 next_pass）：旗標由 status_flags 傳入（和主材質同一個值）。

#include "res://game/enemies/enemy_outline.gdshaderinc"
#include "res://game/enemies/model_outline.gdshaderinc"

uniform int status_flags = 0;

void vertex() {
	NORMAL = normalize(MODELVIEW_NORMAL_MATRIX * NORMAL);
	VERTEX = hull_vertex(
		(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz,
		NORMAL,
		outline_width(status_flags),
		PROJECTION_MATRIX[3][3] > 0.5
	);
}

void fragment() {
	ALBEDO = outline_albedo(status_flags);
}
