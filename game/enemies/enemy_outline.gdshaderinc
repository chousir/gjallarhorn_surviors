// 菁英、頭目、災主的外框：灰盒（enemy_outline）、怪群模型（enemy_vat_outline）、頭目骨架（boss_outline）共用。
// 顏色、寬度、脈動來自 data/engine/appearance.json 的 enemy_outline（EnemyView.make_outline）。
// 旗標 FLAG_WINDUP（EnemyView.FLAG_WINDUP）= 正在出招預備，外框往 windup_color 混、變粗；
// FLAG_TRANSITION（EnemyView.FLAG_TRANSITION）= 頭目換階段的站定演出，外框在原色與 transition_color 之間
// 以 transition_period 秒為週期閃爍、寬度乘 transition_width_scale。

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

// 外框的寬度（公尺）。
float outline_width(int flags) {
	if ((flags & FLAG_TRANSITION) != 0) {
		return width * transition_width_scale;
	}
	return (flags & FLAG_WINDUP) != 0 ? width * windup_width_scale : width;
}

vec3 outline_albedo(int flags) {
	if ((flags & FLAG_TRANSITION) != 0 && transition_period > 0.0) {
		return mix(
			outline_color, transition_color, 0.5 + 0.5 * sin(TAU * TIME / transition_period)
		);
	}
	float brightness = 1.0;
	if (pulse_period > 0.0) {
		brightness = mix(pulse_min, 1.0, 0.5 + 0.5 * sin(TAU * TIME / pulse_period));
	}
	vec3 color = outline_color * brightness;
	return (flags & FLAG_WINDUP) != 0 ? mix(color, windup_color, windup_mix) : color;
}
