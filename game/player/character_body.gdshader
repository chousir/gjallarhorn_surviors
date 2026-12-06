shader_type spatial;
// 模組化角色的基底身體：依穿著部件的身體 UV 隱藏遮罩捨棄被蓋住的像素，頭皮遮罩染成髮色。
// 貼圖：BaseColor、法線（OpenGL +Y）、ORM（R 遮蔽、G 粗糙、B 金屬）。
// 眼睛（gen_eyes.py 輸出 R=眼裂範圍、G=上下 0～1、B=左右 0～1）：
// 以視角驅動凸面角膜濕潤高光、深色角膜緣、深邃瞳孔、下半虹膜焦散、眼角暖灰球面陰影、
// 接縫保護微眼動偏移與非線性眨眼，消除貼圖眼的人偶感。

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
uniform vec2 iris_center = vec2(0.49, 0.40);
uniform float iris_radius = 0.58;
uniform vec2 eye_gaze_offset = vec2(0.0, 0.0);
uniform float blink : hint_range(0.0, 1.0) = 0.0;
uniform vec3 sclera_tint : source_color = vec3(0.76, 0.73, 0.71);
uniform vec3 corner_tint : source_color = vec3(0.62, 0.50, 0.48);
uniform float lid_shadow : hint_range(0.0, 1.0) = 0.62;
uniform float lid_shadow_depth : hint_range(0.0, 1.0) = 0.52;
uniform float lash_width : hint_range(0.0, 0.5) = 0.14;
uniform float limbal_strength : hint_range(0.0, 1.0) = 0.78;
uniform float pupil_darken : hint_range(0.0, 1.0) = 0.86;
uniform float caustic_strength : hint_range(0.0, 1.5) = 0.55;
uniform float cornea_bulge : hint_range(0.0, 1.6) = 0.95;
uniform float catchlight_strength : hint_range(0.0, 3.0) = 1.65;
uniform float eye_roughness : hint_range(0.0, 1.0) = 0.06;

void fragment() {
	float hide = max(max(texture(hide_top, UV).r, texture(hide_bottom, UV).r), texture(hide_shoes, UV).r);
	if (hide > 0.5) {
		discard;
	}
	vec3 eye = texture(eye_mask, UV).rgb;
	// 在統一控制流先算螢幕空間導數，供跨 UV 島接縫保護與微眼動局部座標轉換使用
	vec2 eye_coord = vec2(eye.b, eye.g);
	vec2 de_dx = dFdx(eye_coord);
	vec2 de_dy = dFdy(eye_coord);
	vec2 du_dx = dFdx(UV);
	vec2 du_dy = dFdy(UV);

	float e = eye.r;
	vec2 sample_uv = UV;
	if (e > 0.001 && length(eye_gaze_offset) > 0.0001) {
		float det = de_dx.x * de_dy.y - de_dy.x * de_dx.y;
		float seam_ok = step(length(du_dx), 0.015) * step(length(du_dy), 0.015) * step(1e-7, abs(det));
		float edge_fade = smoothstep(0.18, 0.65, e) * (1.0 - smoothstep(0.68, 0.96, abs(eye.b - 0.5) * 2.0));
		if (seam_ok > 0.5 && edge_fade > 0.001) {
			vec2 inv_row0 = vec2(de_dy.y, -de_dy.x) / det;
			vec2 inv_row1 = vec2(-de_dx.y, de_dx.x) / det;
			vec2 scr_delta = vec2(dot(inv_row0, eye_gaze_offset), dot(inv_row1, eye_gaze_offset));
			vec2 uv_delta = (du_dx * scr_delta.x + du_dy * scr_delta.y) * edge_fade;
			float delta_len = length(uv_delta);
			if (delta_len > 0.007) {
				uv_delta *= 0.007 / delta_len;
			}
			sample_uv = UV - uv_delta;
		}
	}

	vec3 base = texture(albedo_tex, sample_uv).rgb;
	// 髮際線以內頭皮壓暗並過渡為接近髮根的深黑／深灰，防止極端視角從髮縫透出膚色
	vec3 scalp_dark = min(hair_color * 0.72, vec3(0.055, 0.055, 0.065));
	base = mix(base, scalp_dark, smoothstep(0.15, 0.75, texture(scalp_mask, UV).r));
	vec3 orm = texture(orm_tex, UV).rgb;
	float roughness = max(orm.g, roughness_min);
	vec3 normal_map = texture(normal_tex, UV).rgb;
	float ao = orm.r;
	float spec_val = 0.5;

	if (e > 0.001) {
		vec2 iris_c = iris_center + eye_gaze_offset;
		vec2 p_iris = vec2((eye.b - iris_c.x) * eye_aspect, eye.g - iris_c.y);
		float r_iris = length(p_iris) / max(iris_radius, 0.1);
		float lum = dot(base, vec3(0.299, 0.587, 0.114));

		// 眼白微壓暗、球面曲率陰影與內外眼角暖灰紅壓暗
		float sclera = smoothstep(0.42, 0.72, lum) * smoothstep(0.86, 1.15, r_iris) * e;
		base = mix(base, base * sclera_tint, sclera);
		float corner = smoothstep(0.46, 1.0, abs(eye.b - 0.5) * 2.0) * e;
		base = mix(base, base * corner_tint, corner * 0.78);
		float sphere_edge = smoothstep(0.55, 1.0, length(vec2((eye.b - 0.5) * 2.0, (eye.g - 0.5) * 2.0))) * e;
		base *= 1.0 - 0.18 * sphere_edge;
		float lower_rim = smoothstep(0.76, 1.0, eye.g) * e;
		base *= 1.0 - 0.24 * lower_rim;

		// 深色角膜緣（Limbal Ring）、深邃瞳孔與下半虹膜焦散提亮（純 ALBEDO，不污染自發光）
		float limbal = exp(-pow((r_iris - 0.92) / 0.14, 2.0)) * e;
		base = mix(base, base * vec3(0.18, 0.15, 0.13), limbal * limbal_strength);
		float pupil = (1.0 - smoothstep(0.24, 0.44, r_iris)) * e;
		base *= 1.0 - pupil_darken * pupil;
		float iris_ring = smoothstep(0.36, 0.52, r_iris) * (1.0 - smoothstep(0.76, 0.94, r_iris)) * e;
		float lower_iris = smoothstep(-0.02, 0.58, p_iris.y / max(iris_radius, 0.1));
		float caustic = iris_ring * lower_iris;
		vec3 iris_glow = max(base * vec3(1.35, 1.18, 0.85), vec3(0.06, 0.04, 0.015));
		base += iris_glow * caustic * caustic_strength;

		// 上眼皮投影與上睫毛線
		float lid = (1.0 - smoothstep(0.0, lid_shadow_depth, eye.g)) * e;
		base *= 1.0 - lid_shadow * lid;
		float lash = (1.0 - smoothstep(0.0, lash_width, eye.g)) * e;
		base *= 1.0 - 0.68 * lash;

		// 視角驅動凸面角膜濕潤高光（僅限清脆角膜反光點，不讓眼白整片發光）
		vec3 up_vs = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
		vec3 up_proj = up_vs - NORMAL * dot(up_vs, NORMAL);
		vec3 eye_up = length(up_proj) > 0.001 ? normalize(up_proj) : vec3(0.0, 1.0, 0.0);
		vec3 eye_left = normalize(cross(eye_up, NORMAL));
		vec2 dome = vec2((eye.b - iris_c.x) * eye_aspect, -(eye.g - iris_c.y));
		vec3 cornea_n = normalize(NORMAL + (eye_left * dome.x + eye_up * dome.y) * cornea_bulge);

		// 雙光源角膜鏡面反射：前上方主光清脆高光點 + 另一側極微弱次反光點
		vec3 l_key = normalize(NORMAL * 0.88 + eye_up * 0.34 - eye_left * 0.34);
		vec3 l_fill = normalize(NORMAL * 0.84 - eye_up * 0.28 + eye_left * 0.46);
		vec3 h_key = normalize(l_key + VIEW);
		vec3 h_fill = normalize(l_fill + VIEW);
		float spec_key = pow(max(dot(cornea_n, h_key), 0.0), 420.0);
		float spec_fill = pow(max(dot(cornea_n, h_fill), 0.0), 260.0) * 0.25;
		float cornea_zone = (1.0 - smoothstep(0.85, 1.35, r_iris)) * smoothstep(0.10, 0.40, e) * (1.0 - lid * 0.45);
		vec3 catchlight_col = vec3(1.0, 0.98, 0.94) * (spec_key * catchlight_strength)
			+ vec3(0.82, 0.90, 1.0) * (spec_fill * catchlight_strength);

		// 眨眼：上眼皮蓋到 G = blink 為止，邊緣一條睫毛線
		float covered = (1.0 - smoothstep(blink - 0.05, blink + 0.02, eye.g)) * step(0.001, blink) * e;
		float lid_edge = (1.0 - smoothstep(0.0, 0.08, abs(eye.g - blink))) * step(0.001, blink) * e;
		base = mix(base, eyelid_color * 0.88, covered);
		normal_map = mix(normal_map, vec3(0.5, 0.5, 1.0), covered);
		ao = mix(ao, max(ao, 0.82), covered);
		base *= 1.0 - 0.55 * lid_edge;
		EMISSION = catchlight_col * cornea_zone * (1.0 - covered);
		roughness = mix(roughness, eye_roughness, e * (1.0 - covered));
		spec_val = mix(spec_val, 0.78, e * (1.0 - covered));
	}
	ALBEDO = base;
	AO = mix(1.0, ao, ao_strength);
	ROUGHNESS = roughness;
	SPECULAR = spec_val;
	METALLIC = orm.b;
	NORMAL_MAP = normal_map;
}
