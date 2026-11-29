shader_type spatial;
// 模組化角色的基底身體（08 4.2、4.4）：穿上的衣服各有一張隱藏遮罩（身體 UV，白 = 被這件衣服蓋住），
// 取最大值超過一半就捨棄這個像素；沒穿的那件不設遮罩（預設黑 = 不隱藏）。
// 頭皮遮罩的區域染成髮色，補頭髮沒蓋滿的縫。
// 貼圖：BaseColor、法線（OpenGL +Y，和 Godot 相同）、ORM（R 遮蔽、G 粗糙、B 金屬）。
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

void fragment() {
	float hide = max(max(texture(hide_top, UV).r, texture(hide_bottom, UV).r), texture(hide_shoes, UV).r);
	if (hide > 0.5) {
		discard;
	}
	vec3 base = texture(albedo_tex, UV).rgb;
	ALBEDO = mix(base, hair_color, step(0.5, texture(scalp_mask, UV).r));
	vec3 orm = texture(orm_tex, UV).rgb;
	AO = mix(1.0, orm.r, ao_strength);
	ROUGHNESS = max(orm.g, roughness_min);
	METALLIC = orm.b;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
}
