shader_type spatial;
render_mode unshaded, cull_front, skip_vertex_transform;
// 怪群模型（VAT）的外框：先套用和主材質一樣的頂點位移，再往外推、只畫背面（VatAsset.mesh_with_outline）。

#include "res://game/enemies/enemy_vat_core.gdshaderinc"
#include "res://game/enemies/enemy_outline.gdshaderinc"
#include "res://game/enemies/model_outline.gdshaderinc"

varying flat int outline_flags;

void vertex() {
	outline_flags = int(INSTANCE_CUSTOM.y + 0.5);
	apply_vat_vertex(VERTEX, NORMAL, UV2, INSTANCE_CUSTOM.w);
	NORMAL = normalize(MODELVIEW_NORMAL_MATRIX * NORMAL);
	VERTEX = hull_vertex(
		(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz,
		NORMAL,
		outline_width(outline_flags),
		PROJECTION_MATRIX[3][3] > 0.5
	);
}

void fragment() {
	ALBEDO = outline_albedo(outline_flags);
}
