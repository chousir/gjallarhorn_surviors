shader_type spatial;
render_mode unshaded, cull_front;
// 菁英、頭目、災主的外框（灰盒）：把模型沿法線往外推一點、只畫背面，所以只在輪廓外圍露出一圈。
// 當成怪物材質的 next_pass 使用（EnemyView）；顏色、寬度、脈動來自 data/engine/appearance.json。
// INSTANCE_CUSTOM.y 是 EnemyView 寫入的狀態旗標；其中 FLAG_WINDUP（EnemyView.FLAG_WINDUP）= 正在出招預備，
// 外框往 windup_color 混、變粗；FLAG_TRANSITION（EnemyView.FLAG_TRANSITION）= 頭目換階段的站定演出，
// 外框在原色與 transition_color 之間以 transition_period 秒為週期閃爍、寬度乘 transition_width_scale。

const int FLAG_WINDUP = 512;
const int FLAG_TRANSITION = 1024;

uniform vec3 outline_color : source_color = vec3(1.0, 0.82, 0.1);
uniform float width = 0.12;
// 脈動：亮度在 pulse_min～1 之間、週期 pulse_period 秒；pulse_period = 0 不脈動。
uniform float pulse_min = 1.0;
uniform float pulse_period = 0.0;
uniform vec3 windup_color : source_color = vec3(1.0, 1.0, 1.0);
uniform float windup_mix = 0.0;
uniform float windup_width_scale = 1.0;
uniform vec3 transition_color : source_color = vec3(1.0, 1.0, 1.0);
uniform float transition_period = 0.0;
uniform float transition_width_scale = 1.0;

varying flat int windup;
varying flat int transition;

void vertex() {
	int flags = int(INSTANCE_CUSTOM.y + 0.5);
	windup = (flags & FLAG_WINDUP) != 0 ? 1 : 0;
	transition = (flags & FLAG_TRANSITION) != 0 ? 1 : 0;
	float scale = windup != 0 ? windup_width_scale : 1.0;
	if (transition != 0) {
		scale = transition_width_scale;
	}
	VERTEX += NORMAL * width * scale;
}

void fragment() {
	float brightness = 1.0;
	if (pulse_period > 0.0) {
		brightness = mix(pulse_min, 1.0, 0.5 + 0.5 * sin(TAU * TIME / pulse_period));
	}
	vec3 color = outline_color * brightness;
	if (windup != 0) {
		color = mix(color, windup_color, windup_mix);
	}
	if (transition != 0 && transition_period > 0.0) {
		color = mix(outline_color, transition_color, 0.5 + 0.5 * sin(TAU * TIME / transition_period));
	}
	ALBEDO = color;
}
