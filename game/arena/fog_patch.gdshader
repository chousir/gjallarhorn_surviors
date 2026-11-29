shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// 局部濃霧的一層（FogPatchView）：霧區上方的水平圓片，中心濃、邊緣淡，加上緩慢飄動的雜訊。
// 玩家身邊 reveal_radius 以內挖空（和 FogPatches.conceals 的「離玩家近的怪看得見」一致）。
// 只有顯示；怪物是不是看得見由 EnemyView 決定（藏住的怪不畫）。

uniform vec4 fog_color : source_color = vec4(0.55, 0.52, 0.5, 1.0);
uniform float opacity = 0.3;
uniform float strength = 1.0;
uniform vec2 center = vec2(0.0);
uniform float radius = 6.0;
uniform vec2 player = vec2(0.0);
uniform float reveal_radius = 3.0;
uniform float seed = 0.0;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x);
	float b = mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x);
	return mix(a, b, u.y);
}

void fragment() {
	vec2 p = world_pos.xz;
	float d = length(p - center) / max(radius, 0.001);
	// 藏怪的範圍（d ≤ 1）幾乎全濃，往外 0.25 倍半徑淡掉。
	float edge = 1.0 - smoothstep(0.85, 1.25, d);
	vec2 drift = vec2(TIME * 0.12, TIME * 0.08);
	float n = value_noise(p * 0.3 + drift + seed) * 0.6 + value_noise(p * 0.8 - drift * 1.5 + seed) * 0.4;
	float hole = smoothstep(reveal_radius * 0.7, reveal_radius + 1.0, length(p - player));
	ALBEDO = fog_color.rgb;
	ALPHA = clamp(opacity * strength * edge * hole * (0.6 + 0.4 * n), 0.0, 1.0);
}
