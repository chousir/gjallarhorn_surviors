shader_type spatial;
// 灰盒地面：底色 + 每 grid_step 單位一條格線 + 地圖邊界線，方便看出移動與地圖邊緣。
// 地圖外的區域（玩家靠邊時畫面會照到）畫成較暗的顏色，離邊界 outside_fade 公尺內逐漸淡成 fog_color
// （場景的背景色，由 Arena／Hub 設定）：淡出的部分改用自發光、不吃光照，才會和背景同色。

uniform vec3 base_color : source_color = vec3(0.34, 0.36, 0.31);
uniform vec3 line_color : source_color = vec3(0.27, 0.29, 0.25);
uniform vec3 edge_color : source_color = vec3(0.78, 0.52, 0.18);
uniform vec3 outside_color : source_color = vec3(0.16, 0.17, 0.16);
uniform vec3 fog_color : source_color = vec3(0.12, 0.13, 0.15);
uniform float outside_fade = 16.0;
uniform float grid_step = 5.0;
uniform float line_width = 0.05;
uniform float edge_width = 0.4;
uniform vec2 bounds_min = vec2(-100.0, -100.0);
uniform vec2 bounds_max = vec2(100.0, 100.0);

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_position.xz;
	vec2 to_line = abs(fract(p / grid_step + 0.5) - 0.5) * grid_step;
	float nearest = min(to_line.x, to_line.y);
	float line = 1.0 - smoothstep(line_width, line_width + fwidth(nearest), nearest);
	vec2 to_edge = min(p - bounds_min, bounds_max - p);
	float inside_distance = min(to_edge.x, to_edge.y);
	float edge = step(abs(inside_distance), edge_width * 0.5);
	vec3 color = mix(base_color, line_color, line);
	color = inside_distance < 0.0 ? outside_color : color;
	float fade = smoothstep(0.0, outside_fade, -inside_distance);
	ALBEDO = mix(color, edge_color, edge) * (1.0 - fade);
	EMISSION = fog_color * fade;
	SPECULAR = 0.5 * (1.0 - fade);
	ROUGHNESS = 0.95;
}
