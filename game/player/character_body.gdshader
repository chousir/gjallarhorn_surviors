shader_type spatial;
// 模組化角色的基底身體（08 4.2、4.4）：穿上的衣服各有一張隱藏遮罩（身體 UV，白 = 被這件衣服蓋住），
// 取最大值超過一半就捨棄這個像素；沒穿的那件不設遮罩（預設黑 = 不隱藏）。
// 頭皮遮罩的區域染成髮色，補頭髮沒蓋滿的縫。
// 貼圖：BaseColor、法線（OpenGL +Y，和 Godot 相同）、ORM（R 遮蔽、G 粗糙、B 金屬）。
// 眼睛（tools/blender/pilot_eyes.py 的遮罩：R = 範圍、G = 上下 0～1、B = 左右 0～1）：Tripo 的眼睛是畫在臉上的，
// 沒有濕潤的反光、眼皮的陰影，眼白太亮，看起來空洞（2026-11-29 使用者）。這裡補：眼白壓暗、上眼皮的陰影與睫毛線、
// 低粗糙度（濕潤）、固定在眼睛上方偏一側的眼神光（自發光，兩眼同一個方向），以及從上往下蓋的眨眼（blink 0～1）。
// 粗糙度下限：Tripo 烘出來的皮膚粗糙度只有 0.34 左右，看起來像抹了油（2026-11-29 試作）；下限 0.55（使用者 2026-11-29 同意）。

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_disable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap, repeat_disable;
uniform sampler2D hide_top : hint_default_black, filter_nearest, repeat_disable;
uniform sampler2D hide_bottom : hint_default_black, filter_nearest, repeat_disable;
uniform sampler2D hide_shoes : hint_default_black, filter_nearest, repeat_disable;
uniform sampler2D scalp_mask : hint_default_black, filter_linear, repeat_disable;
uniform vec3 hair_color : source_color = vec3(0.5);
uniform float roughness_min : hint_range(0.0, 1.0) = 0.55;
uniform float ao_strength : hint_range(0.0, 1.0) = 1.0;
uniform sampler2D eye_mask : hint_default_black, filter_linear, repeat_disable;
uniform vec3 eyelid_color : source_color = vec3(0.8, 0.6, 0.5);
uniform float eye_aspect = 2.6;
uniform float blink : hint_range(0.0, 1.0) = 0.0;
uniform vec3 sclera_tint : source_color = vec3(0.82, 0.8, 0.78);
uniform float lid_shadow : hint_range(0.0, 1.0) = 0.55;
uniform float lid_shadow_depth : hint_range(0.0, 1.0) = 0.5;
uniform float lash_width : hint_range(0.0, 0.5) = 0.12;
uniform vec2 catchlight_pos = vec2(0.42, 0.38);
uniform float catchlight_radius = 0.13;
uniform float catchlight_strength = 1.4;
uniform float eye_roughness : hint_range(0.0, 1.0) = 0.12;

void fragment() {
	float hide = max(max(texture(hide_top, UV).r, texture(hide_bottom, UV).r), texture(hide_shoes, UV).r);
	if (hide > 0.5) {
		discard;
	}
	vec3 base = texture(albedo_tex, UV).rgb;
	base = mix(base, hair_color, step(0.5, texture(scalp_mask, UV).r));
	vec3 orm = texture(orm_tex, UV).rgb;
	float roughness = max(orm.g, roughness_min);
	vec3 normal_map = texture(normal_tex, UV).rgb;
	float ao = orm.r;
	vec3 eye = texture(eye_mask, UV).rgb;
	float e = eye.r;
	if (e > 0.001) {
		float lum = dot(base, vec3(0.299, 0.587, 0.114));
		float sclera = smoothstep(0.55, 0.8, lum) * e;
		base = mix(base, base * sclera_tint, sclera);
		float lid = (1.0 - smoothstep(0.0, lid_shadow_depth, eye.g)) * e;
		base *= 1.0 - lid_shadow * lid;
		float lash = (1.0 - smoothstep(0.0, lash_width, eye.g)) * e;
		base *= 1.0 - 0.6 * lash;
		vec2 d = vec2((eye.b - catchlight_pos.x) * eye_aspect, eye.g - catchlight_pos.y);
		float catchlight = (1.0 - smoothstep(catchlight_radius * 0.5, catchlight_radius, length(d))) * e;
		// 眨眼：上眼皮蓋到 G = blink 為止，邊緣一條睫毛線
		float covered = (1.0 - smoothstep(blink - 0.05, blink + 0.02, eye.g)) * step(0.001, blink) * e;
		float lid_edge = (1.0 - smoothstep(0.0, 0.08, abs(eye.g - blink))) * step(0.001, blink) * e;
		base = mix(base, eyelid_color, covered);
		// 眼皮蓋住的地方不要再看到眼球的凹凸與 AO（閉眼時會像皺紋）
		normal_map = mix(normal_map, vec3(0.5, 0.5, 1.0), covered);
		ao = mix(ao, 1.0, covered);
		base *= 1.0 - 0.5 * lid_edge;
		EMISSION = vec3(catchlight * catchlight_strength * (1.0 - covered));
		roughness = mix(roughness, eye_roughness, e * (1.0 - covered));
	}
	ALBEDO = base;
	AO = mix(1.0, ao, ao_strength);
	ROUGHNESS = roughness;
	METALLIC = orm.b;
	NORMAL_MAP = normal_map;
}
