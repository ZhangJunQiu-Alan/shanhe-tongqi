shader_type canvas_item;
// 取立绘头肩部，四边淡入墨带
void fragment() {
	COLOR = texture(TEXTURE, vec2(0.12, 0.03) + UV * vec2(0.76, 0.331)) * COLOR.a;
	COLOR.a = smoothstep(0.0, 0.3, UV.x) * (1.0 - smoothstep(0.7, 1.0, UV.x)) * smoothstep(0.0, 0.2, UV.y) * (1.0 - smoothstep(0.72, 1.0, UV.y));
}
