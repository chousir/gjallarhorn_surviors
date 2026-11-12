shader_type spatial;
// 灰盒怪物（MultiMesh）：整種怪共用一個顏色，每個實例以 custom data 傳入受擊閃白。
// INSTANCE_CUSTOM.x = 閃白程度（0 = 原色，1 = 全白；由 EnemyView 寫入，這裡再夾到 0～1）。
// 階段 7 換成頂點動畫貼圖時，動畫時間會放在 INSTANCE_CUSTOM 的其他分量。

uniform vec3 base_color : source_color = vec3(0.6, 0.6, 0.6);
uniform vec3 flash_color : source_color = vec3(1.0, 1.0, 1.0);
uniform float flash_emission = 0.9;

varying float flash;

void vertex() {
	flash = clamp(INSTANCE_CUSTOM.x, 0.0, 1.0);
}

void fragment() {
	ALBEDO = mix(base_color, flash_color, flash);
	EMISSION = flash_color * (flash * flash_emission);
	ROUGHNESS = 0.7;
}
