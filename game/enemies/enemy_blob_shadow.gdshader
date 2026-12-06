shader_type spatial;
render_mode unshaded, depth_draw_never, cull_back;
// 怪群接地圓影（Shadow Strategy B：MultiMesh 貼地柔和陰影，替代 600 隻實時 CSM 投射）。

uniform vec3 shadow_color : source_color = vec3(0.03, 0.03, 0.04);
uniform float shadow_opacity : hint_range(0.0, 1.0) = 0.46;

void fragment() {
	float dist = length(UV - vec2(0.5)) * 2.0;
	float mask = smoothstep(1.0, 0.22, dist);
	ALBEDO = shadow_color;
	ALPHA = mask * shadow_opacity;
}
