shader_type spatial;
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

void fragment() {
	if (hide_crown > 0.5 && texture(cap_mask, UV).r > 0.5) {
		discard;
	}
	vec3 base = texture(albedo_tex, UV).rgb;
	float dye = texture(dye_mask, UV).r * tint_strength;
	if (dye > 0.001) {
		float lum = dot(base, vec3(0.299, 0.587, 0.114));
		float detail = clamp(lum / max(tint_ref_luma, 0.05), 0.25, 1.85);
		base = mix(base, tint * detail, dye);
	}
	vec3 orm = texture(orm_tex, UV).rgb;
	ALBEDO = base;
	AO = mix(1.0, orm.r, ao_strength);
	ROUGHNESS = orm.g;
	METALLIC = orm.b;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
}
