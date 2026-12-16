// 怪物 UV2 頂點動畫貼圖（VAT）共用頂點位移函式（供主材質與菁英外框共用）。
// UV2.x = (vertex_index + 0.5) / tex_width（不依賴 glTF/Godot 可能重排的 VERTEX_ID）。
// INSTANCE_CUSTOM.w = float(clip_id) + clamp(phase, 0.0, 0.9999)，其中：
//   0 = idle（循環）、1 = move（循環）、2 = attack（單次）、3 = death（單次定格於末幀）。

uniform sampler2D vat_pos_tex : filter_nearest, repeat_disable;
uniform sampler2D vat_nrm_tex : filter_nearest, repeat_disable;
// x = start_row, y = frame_count, z = loop (1.0 / 0.0)
uniform vec4 clip_info_0 = vec4(0.0, 1.0, 1.0, 0.0);
uniform vec4 clip_info_1 = vec4(0.0, 1.0, 1.0, 0.0);
uniform vec4 clip_info_2 = vec4(0.0, 1.0, 0.0, 0.0);
uniform vec4 clip_info_3 = vec4(0.0, 1.0, 0.0, 0.0);
uniform float vat_enabled = 1.0;

void apply_vat_vertex(inout vec3 v_pos, inout vec3 v_nrm, vec2 uv2, float custom_w) {
	if (vat_enabled <= 0.5) {
		return;
	}
	ivec2 tex_sz = textureSize(vat_pos_tex, 0);
	if (tex_sz.x <= 1 || tex_sz.y <= 1) {
		return;
	}
	int vid = clamp(int(floor(uv2.x * float(tex_sz.x))), 0, tex_sz.x - 1);
	float packed = max(custom_w, 0.0);
	int clip_id = int(floor(packed));
	float phase = fract(packed);
	vec4 cinfo = clip_info_0;
	if (clip_id == 1) {
		cinfo = clip_info_1;
	} else if (clip_id == 2) {
		cinfo = clip_info_2;
	} else if (clip_id >= 3) {
		cinfo = clip_info_3;
	}
	int start_row = int(cinfo.x + 0.5);
	int count = max(int(cinfo.y + 0.5), 1);
	bool is_loop = cinfo.z > 0.5;
	float f_pos = is_loop ? (phase * float(count)) : (phase * float(max(count - 1, 1)));
	int f0 = int(floor(f_pos));
	float frac = f_pos - float(f0);
	int f1 = f0 + 1;
	if (is_loop) {
		f0 = f0 % count;
		f1 = f1 % count;
	} else {
		f0 = clamp(f0, 0, count - 1);
		f1 = clamp(f1, 0, count - 1);
	}
	int row0 = clamp(start_row + f0, 0, tex_sz.y - 1);
	int row1 = clamp(start_row + f1, 0, tex_sz.y - 1);
	vec3 d0 = texelFetch(vat_pos_tex, ivec2(vid, row0), 0).xyz;
	vec3 d1 = texelFetch(vat_pos_tex, ivec2(vid, row1), 0).xyz;
	vec3 n0 = texelFetch(vat_nrm_tex, ivec2(vid, row0), 0).xyz;
	vec3 n1 = texelFetch(vat_nrm_tex, ivec2(vid, row1), 0).xyz;
	v_pos += mix(d0, d1, frac);
	vec3 n_interp = mix(n0, n1, frac);
	float n_len = length(n_interp);
	if (n_len > 0.001) {
		v_nrm = n_interp / n_len;
	}
}
