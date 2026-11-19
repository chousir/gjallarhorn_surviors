shader_type canvas_item;
// 白底 Logo（JPG）的底色換成標題畫面的背景色：接近白色的像素（含壓縮雜訊）漸變成背景色，
// 金色與黑字不受影響。

uniform vec3 background : source_color = vec3(1.0);
// 三個色版的最小值高於 low 開始混入背景色，到 high 完全是背景色。
uniform float low = 0.86;
uniform float high = 0.96;

void fragment() {
	vec4 color = texture(TEXTURE, UV);
	float whiteness = min(color.r, min(color.g, color.b));
	float t = smoothstep(low, high, whiteness);
	COLOR = vec4(mix(color.rgb, background, t), color.a);
}
