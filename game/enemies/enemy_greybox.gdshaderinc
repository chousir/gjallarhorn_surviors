// 灰盒怪物（MultiMesh）：整種怪共用一個顏色，每個實例以 custom data 傳入受擊閃白與異常狀態。
// INSTANCE_CUSTOM.x = 閃白程度（0 = 原色，1 = 全白；由 EnemyView 寫入，這裡再夾到 0～1）。
// INSTANCE_CUSTOM.y = 異常狀態旗標與層數（enemy_status.gdshaderinc）。
// INSTANCE_CUSTOM.z = 隱形中（1）、在霧裡半透明（0.5，特性 fog_veil）；只有定義 CONCEAL 的隱形版 shader 會讀。

#include "res://game/enemies/enemy_status.gdshaderinc"

uniform vec3 base_color : source_color = vec3(0.6, 0.6, 0.6);
uniform vec3 flash_color : source_color = vec3(1.0, 1.0, 1.0);
uniform float flash_emission = 0.9;
uniform float status_mix = 0.85;
uniform float status_emission = 0.45;

varying float flash;
varying flat int status;
varying float stack_level;
#ifdef CONCEAL
uniform float conceal_visible = 0.2;
uniform float veil_visible = 0.5;
varying float concealed;
#endif

void vertex() {
	flash = clamp(INSTANCE_CUSTOM.x, 0.0, 1.0);
	int packed = int(INSTANCE_CUSTOM.y + 0.5);
	status = unpack_flags(packed);
	stack_level = unpack_stacks(packed);
#ifdef CONCEAL
	concealed = INSTANCE_CUSTOM.z;
#endif
}

void fragment() {
#ifdef CONCEAL
	// 隱形中挖掉大部分像素，只剩淡淡的輪廓；在霧裡挖掉約一半，看起來半透明。
	if (concealed > 0.25) {
		if (dither_cut(FRAGCOORD.xy, concealed > 0.75 ? conceal_visible : veil_visible)) {
			discard;
		}
	}
#endif
	vec4 tint = status_tint(status);
	float stack_scale = status_stack_scale(status, stack_level);
	float amount = tint.a * status_mix * stack_scale * status_blink(status);
	vec3 color = mix(base_color, tint.rgb, amount);
	ALBEDO = mix(color, flash_color, flash);
	EMISSION = tint.rgb * (tint.a * status_emission * stack_scale * stack_scale) + flash_color * (flash * flash_emission);
	ROUGHNESS = 0.7;
}
