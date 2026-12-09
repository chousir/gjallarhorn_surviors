// 灰盒怪物（MultiMesh）：整種怪共用一個顏色，每個實例以 custom data 傳入受擊閃白與異常狀態。
// INSTANCE_CUSTOM.x = 閃白程度（0 = 原色，1 = 全白；由 EnemyView 寫入，這裡再夾到 0～1）。
// INSTANCE_CUSTOM.y = 異常狀態旗標（EnemyStatuses.FLAG_*）。同時有多種狀態時依下列優先順序取一種顏色：
//   凍結（冰藍）> 暈眩（黃，閃爍）> 燃燒（橘）> 凋零（綠）> 流血（暗紅）> 凍傷（霜白）> 緩速（淡藍）> 易傷（紫）。
//   第 16 個位元起是顯示中的持續傷害的層數：燃燒、凋零、流血、凍傷的顏色從 1 層的 stack_min_mix 加深到滿層。
// INSTANCE_CUSTOM.z = 隱形中（1）、在霧裡半透明（0.5，特性 fog_veil）；只有定義 CONCEAL 的隱形版 shader 會讀。
// 階段 7 換成頂點動畫貼圖時，動畫時間會放在 INSTANCE_CUSTOM 的其他分量。

uniform vec3 base_color : source_color = vec3(0.6, 0.6, 0.6);
uniform vec3 flash_color : source_color = vec3(1.0, 1.0, 1.0);
uniform float flash_emission = 0.9;
uniform float status_mix = 0.85;
uniform float status_emission = 0.45;
uniform float max_stacks = 10.0;
uniform float stack_min_mix = 0.3;

const int FLAG_BURN = 1;
const int FLAG_BLEED = 2;
const int FLAG_POISON = 4;
const int FLAG_SLOW = 8;
const int FLAG_FREEZE = 16;
const int FLAG_STUN = 32;
const int FLAG_VULNERABLE = 64;
const int FLAG_FROSTBITE = 2048;
const int DOT_MASK = FLAG_BURN | FLAG_BLEED | FLAG_POISON | FLAG_FROSTBITE;
const int STACK_SHIFT = 16;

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
	status = packed & ((1 << STACK_SHIFT) - 1);
	stack_level = float(packed >> STACK_SHIFT);
#ifdef CONCEAL
	concealed = INSTANCE_CUSTOM.z;
#endif
}

vec4 status_tint(int flags) {
	// 回傳 (顏色, 是否有狀態)。
	if ((flags & FLAG_FREEZE) != 0) return vec4(0.55, 0.9, 1.0, 1.0);
	if ((flags & FLAG_STUN) != 0) return vec4(1.0, 0.9, 0.2, 1.0);
	if ((flags & FLAG_BURN) != 0) return vec4(1.0, 0.45, 0.1, 1.0);
	if ((flags & FLAG_POISON) != 0) return vec4(0.35, 0.85, 0.2, 1.0);
	if ((flags & FLAG_BLEED) != 0) return vec4(0.65, 0.05, 0.08, 1.0);
	if ((flags & FLAG_FROSTBITE) != 0) return vec4(0.8, 0.95, 1.0, 1.0);
	if ((flags & FLAG_SLOW) != 0) return vec4(0.45, 0.6, 0.95, 1.0);
	if ((flags & FLAG_VULNERABLE) != 0) return vec4(0.7, 0.3, 0.9, 1.0);
	return vec4(0.0);
}

void fragment() {
#ifdef CONCEAL
	// 隱形中（INSTANCE_CUSTOM.z = 1）：用螢幕上的 4×4 抖動圖案挖掉大部分像素，只剩淡淡的輪廓；
	// 在霧裡（0.5）挖掉約一半，看起來半透明。
	if (concealed > 0.25) {
		float visible = concealed > 0.75 ? conceal_visible : veil_visible;
		int x = int(FRAGCOORD.x) % 4;
		int y = int(FRAGCOORD.y) % 4;
		float threshold = float((x * 4 + y * 7) % 16) / 16.0;
		if (threshold > visible) {
			discard;
		}
	}
#endif
	vec4 tint = status_tint(status);
	// 顯示的是持續傷害的顏色時（沒有凍結、暈眩蓋過去），層數越多越深。
	float stack_scale = 1.0;
	if ((status & (FLAG_FREEZE | FLAG_STUN)) == 0 && (status & DOT_MASK) != 0 && stack_level > 0.0) {
		float t = clamp((stack_level - 1.0) / max(1.0, max_stacks - 1.0), 0.0, 1.0);
		stack_scale = mix(stack_min_mix, 1.0, t);
	}
	float amount = tint.a * status_mix * stack_scale;
	// 暈眩閃爍，和其他狀態一眼就能分開。
	if ((status & FLAG_STUN) != 0 && (status & FLAG_FREEZE) == 0) {
		amount *= 0.6 + 0.4 * sin(TIME * 12.0);
	}
	vec3 color = mix(base_color, tint.rgb, amount);
	ALBEDO = mix(color, flash_color, flash);
	EMISSION = tint.rgb * (tint.a * status_emission * stack_scale * stack_scale) + flash_color * (flash * flash_emission);
	ROUGHNESS = 0.7;
}
