shader_type spatial;
render_mode cull_disabled;
// 可穿戴部件（頭髮、上衣、下衣、鞋子、頭飾）共用著色器。
// cap_mask 搭配 hide_crown：戴帽時捨棄帽線以上的髮片，保留帽簷下垂落的長髮。
// dye_mask 搭配 tint 與 tint_strength：依亮度歸一化細節替換布料或髮色，保留髮絲層次與皮革金屬原色。

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_disable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap, repeat_disable;
uniform sampler2D dye_mask : hint_default_white, filter_linear, repeat_disable;
uniform sampler2D cap_mask : hint_default_black, filter_nearest, repeat_disable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float tint_strength : hint_range(0.0, 1.0) = 0.0;
uniform float tint_ref_luma : hint_range(0.05, 1.0) = 0.48;
uniform float hide_crown : hint_range(0.0, 1.0) = 0.0;
uniform float ao_strength : hint_range(0.0, 1.0) = 1.0;
// 頭髮立體感與絲光高光參數（預設關閉，維持服裝／頭飾／鞋履原貌）
uniform float hair_mode : hint_range(0.0, 1.0) = 0.0;
uniform float detail_contrast : hint_range(0.5, 2.5) = 1.0;
uniform float roughness_scale : hint_range(0.3, 1.5) = 1.0;
uniform float roughness_min : hint_range(0.05, 1.0) = 0.05;
uniform float roughness_max : hint_range(0.05, 1.0) = 1.0;
uniform float specular_level : hint_range(0.0, 1.0) = 0.5;
uniform float normal_depth : hint_range(0.2, 2.5) = 1.0;
uniform float hair_sheen : hint_range(0.0, 1.0) = 0.0;
uniform float hair_sheen_roughness : hint_range(0.1, 0.8) = 0.34;
uniform float hair_albedo_floor : hint_range(0.0, 0.1) = 0.0;

void fragment() {
	if (hide_crown > 0.5 && texture(cap_mask, UV).r > 0.5) {
		discard;
	}
	vec3 base = texture(albedo_tex, UV).rgb;
	vec3 orm = texture(orm_tex, UV).rgb;
	float dye = texture(dye_mask, UV).r * tint_strength;
	float detail = 1.0;
	if (dye > 0.001) {
		float lum = dot(base, vec3(0.299, 0.587, 0.114));
		detail = pow(clamp(lum / max(tint_ref_luma, 0.05), 0.25, 2.0), detail_contrast);
		base = mix(base, tint * detail, dye);
	}
	float rough = clamp(orm.g * roughness_scale, roughness_min, roughness_max);
	float ao = orm.r;
	float cc = 0.0;
	if (hair_mode > 0.5) {
		// 保留深黑髮色在 ACES 色調映射下的暗部層次，避免編髮溝槽與背光面糊成一團死黑
		float ridge = smoothstep(0.45, 0.92, orm.r);
		vec3 ref_col = mix(base, tint, dye);
		vec3 min_col = max(ref_col, vec3(hair_albedo_floor)) * clamp(detail, 0.55, 1.45);
		base = max(base, min_col * mix(0.65, 1.0, orm.r));
		rough = clamp(rough + (1.0 - ridge) * 0.10, roughness_min, roughness_max);
		ao = max(ao, 0.42);
		cc = hair_sheen * ridge;
	}
	ALBEDO = base;
	AO = mix(1.0, ao, ao_strength);
	ROUGHNESS = rough;
	SPECULAR = specular_level;
	METALLIC = orm.b;
	CLEARCOAT = cc;
	CLEARCOAT_ROUGHNESS = hair_sheen_roughness;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = normal_depth;
}
