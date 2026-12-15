shader_type spatial;
// 頭目／災主獨立骨架材質（render_mode = skeleton_node）：2048^2 單圖集 PBR/ORM +
// 冰藍／餘燼自發光色域 + 異常狀態染色 + 受擊閃白 + 蓄力紅圈脈動與頭目微邊光。
// status_flags 是 EnemyView 寫給這隻怪的整數（旗標與層數，enemy_status.gdshaderinc）；
// veil > 0 = 在霧裡（特性 fog_veil），用抖動圖案畫成半透明。

#include "res://game/enemies/enemy_status.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;

uniform float normal_scale : hint_range(0.0, 2.0) = 1.0;
uniform float ao_strength : hint_range(0.0, 1.0) = 0.72;
uniform int emissive_mode = 2;
uniform float eye_glow_strength : hint_range(0.0, 4.0) = 1.8;
uniform vec3 eye_glow_color : source_color = vec3(1.0, 0.42, 0.08);
uniform vec3 rim_color : source_color = vec3(0.95, 0.74, 0.42);
uniform float rim_strength : hint_range(0.0, 1.0) = 0.24;
uniform float rim_power : hint_range(1.0, 6.0) = 2.8;

uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
uniform int status_flags = 0;
uniform float veil : hint_range(0.0, 1.0) = 0.0;
uniform float veil_visible = 0.5;
uniform float telegraph_glow : hint_range(0.0, 1.0) = 0.0;
uniform vec3 telegraph_color : source_color = vec3(1.0, 0.24, 0.08);

uniform vec3 flash_color : source_color = vec3(1.0, 1.0, 1.0);
uniform float flash_emission = 1.05;
uniform float status_mix = 0.68;
uniform float status_emission = 0.42;

void fragment() {
	if (veil > 0.0 && dither_cut(FRAGCOORD.xy, veil_visible)) {
		discard;
	}
	vec3 alb = texture(albedo_tex, UV).rgb;
	vec3 orm = texture(orm_tex, UV).rgb;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = normal_scale;

	AO = mix(1.0, orm.r, ao_strength);
	ROUGHNESS = clamp(orm.g, 0.08, 1.0);
	METALLIC = clamp(orm.b, 0.0, 1.0);

	int status = unpack_flags(status_flags);
	vec4 tint = status_tint(status);
	float stack_scale = status_stack_scale(status, unpack_stacks(status_flags));
	vec3 color = mix(alb, tint.rgb, tint.a * status_mix * stack_scale * status_blink(status));
	ALBEDO = mix(color, flash_color, flash_amount);

	float eye_mask = 0.0;
	if (eye_glow_strength > 0.001) {
		if (emissive_mode == 1) {
			eye_mask =
				smoothstep(0.06, 0.20, alb.b - alb.r) *
				smoothstep(0.02, 0.11, alb.g - alb.r) *
				smoothstep(0.08, 0.24, alb.b);
		} else if (emissive_mode == 2) {
			eye_mask =
				smoothstep(0.14, 0.36, alb.r - alb.b) *
				smoothstep(0.05, 0.22, alb.r - alb.g) *
				smoothstep(0.16, 0.40, alb.r);
		}
	}
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power);
	float rim = fresnel * rim_strength;
	float tele = fresnel * telegraph_glow * 0.85;
	EMISSION =
		eye_glow_color * (eye_mask * eye_glow_strength) +
		rim_color * rim +
		telegraph_color * tele +
		tint.rgb * (tint.a * status_emission * stack_scale * stack_scale) +
		flash_color * (flash_amount * flash_emission);
}
