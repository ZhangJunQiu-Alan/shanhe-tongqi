shader_type canvas_item;
// 立绘自暗处浮现：四缘融入厅堂
uniform float top = 0.07;
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec2 p = (UV - REGION_RECT.xy) / REGION_RECT.zw;
	float a = smoothstep(0.0, 0.14, p.x) * (1.0 - smoothstep(0.86, 1.0, p.x)) * smoothstep(0.0, top, p.y) * (1.0 - smoothstep(0.72, 0.98, p.y));
	COLOR = vec4(c.rgb, a) * COLOR;
}
