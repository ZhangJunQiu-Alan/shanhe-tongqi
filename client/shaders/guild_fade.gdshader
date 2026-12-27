shader_type canvas_item;

// 上缘渐隐，页底画面与底色相接处不留边
void fragment() {
	COLOR.a *= smoothstep(0.0, 0.62, UV.y);
}
