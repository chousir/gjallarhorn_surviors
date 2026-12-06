shader_type spatial;
render_mode unshaded, cull_front;
// VAT 菁英怪的黃色外框：先套用與主材質一致的 VAT 頂點位移，再沿法線外擴繪製背面。

#include "res://game/enemies/enemy_vat_core.gdshaderinc"

uniform vec3 outline_color : source_color = vec3(1.0, 0.82, 0.12);
uniform float width = 0.018;

void vertex() {
	apply_vat_vertex(VERTEX, NORMAL, UV2, INSTANCE_CUSTOM.w);
	VERTEX += NORMAL * width;
}

void fragment() {
	ALBEDO = outline_color;
}
