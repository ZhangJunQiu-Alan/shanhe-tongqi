shader_type canvas_item;
// 立绘自暗处浮现：四缘融入厅堂
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float a = smoothstep(0.0, 0.14, UV.x) * (1.0 - smoothstep(0.86, 1.0, UV.x)) * smoothstep(0.0, 0.1, UV.y) * (1.0 - smoothstep(0.72, 0.98, UV.y));
	COLOR = vec4(c.rgb, a) * COLOR;
}
