shader_type spatial;
// 會隱形的怪（特性 stealth）：隱形中只畫抖動圖案的一部分像素。只有這種怪用，其他怪不必走 discard。

#define CONCEAL
#include "res://game/enemies/enemy_greybox.gdshaderinc"
