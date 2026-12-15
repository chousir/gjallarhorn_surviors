// 正式模型的外框怎麼往外推（enemy_vat_outline、boss_outline 共用；視圖空間，寬度是公尺，不受模型縮放影響）。
// 模型有破布、護甲這類薄片，只沿法線推會讓它們的背面跑到身體前面；所以再沿視線往後退寬度的 PUSH_BACK 倍：
// 透視投影下沿視線移動不改變畫面上的位置，只改變前後，外框就只露在輪廓外圍。

const float PUSH_BACK = 1.5;

vec3 hull_vertex(vec3 view_pos, vec3 view_normal, float grow, bool orthogonal) {
	vec3 pos = view_pos + view_normal * grow;
	if (orthogonal) {
		// 平行投影（太陽的陰影圖）：視線就是 -Z。
		return pos - vec3(0.0, 0.0, grow * PUSH_BACK);
	}
	return pos * (1.0 + grow * PUSH_BACK / max(length(pos), 0.001));
}
