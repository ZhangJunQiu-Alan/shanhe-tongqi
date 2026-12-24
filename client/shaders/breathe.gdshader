shader_type canvas_item;
// 立绘呼吸：上半身微幅起伏，脚下不动
uniform float amount = 0.006;
void fragment() {
	float k = smoothstep(1.0, 0.25, UV.y);
	vec2 uv = UV;
	uv.y += sin(TIME * 1.35) * amount * k;
	uv.x += (uv.x - 0.5) * sin(TIME * 1.35) * amount * 0.6 * k;
	COLOR = texture(TEXTURE, uv);
}
