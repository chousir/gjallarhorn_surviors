// 異常狀態的染色與隱形的抖動圖案：灰盒（enemy_greybox）、怪群模型（enemy_vat）、頭目骨架（boss_surface）共用，
// 顏色、優先順序、層數深淺才不會各走各的。
// 輸入是 EnemyView 寫的一個整數：低 16 個位元是旗標（EnemyStatuses.FLAG_* 與 EnemyView.FLAG_*），
// 第 16 個位元起是顯示中的持續傷害的層數。同時有多種狀態時依下列優先順序取一種顏色：
//   凍結（冰藍）> 暈眩（黃，閃爍）> 燃燒（橘）> 凋零（綠）> 流血（暗紅）> 凍傷（霜白）> 緩速（淡藍）> 易傷（紫）。
//   燃燒、凋零、流血、凍傷的顏色從 1 層的 stack_min_mix 加深到滿層。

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

int unpack_flags(int packed) {
	return packed & ((1 << STACK_SHIFT) - 1);
}

float unpack_stacks(int packed) {
	return float(packed >> STACK_SHIFT);
}

// 回傳 (顏色, 是否有狀態)。
vec4 status_tint(int flags) {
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

// 顯示的是持續傷害的顏色時（沒有凍結、暈眩蓋過去），層數越多越深；其他狀態是 1。
float status_stack_scale(int flags, float stacks) {
	if ((flags & (FLAG_FREEZE | FLAG_STUN)) == 0 && (flags & DOT_MASK) != 0 && stacks > 0.0) {
		float t = clamp((stacks - 1.0) / max(1.0, max_stacks - 1.0), 0.0, 1.0);
		return mix(stack_min_mix, 1.0, t);
	}
	return 1.0;
}

// 暈眩閃爍，和其他狀態一眼就能分開。
float status_blink(int flags) {
	if ((flags & FLAG_STUN) != 0 && (flags & FLAG_FREEZE) == 0) {
		return 0.6 + 0.4 * sin(TIME * 12.0);
	}
	return 1.0;
}

// 隱形（level = 1）與在霧裡半透明（0.5）：螢幕上的 4×4 抖動圖案，回傳這個像素要不要挖掉
// （visible = 留下的比例）。coord 是 FRAGCOORD.xy。
bool dither_cut(vec2 coord, float visible) {
	int x = int(coord.x) % 4;
	int y = int(coord.y) % 4;
	return float((x * 4 + y * 7) % 16) / 16.0 > visible;
}
