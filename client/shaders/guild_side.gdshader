shader_type canvas_item;

// 左缘渐隐：小景从右侧淡入，叠在行内不留硬边
uniform float light = 0.7;
void fragment() {
	COLOR.a *= smoothstep(0.0, 0.75, UV.x) * light;
}
