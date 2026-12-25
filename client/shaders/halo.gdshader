shader_type canvas_item;
// 选中之物的描边与光晕：沿画件自身的轮廓向外扩，什么形状都贴合。画布比原图四周各宽出 pad（按原图比例）。
uniform vec2 pad = vec2(0.2);
uniform vec2 texel = vec2(0.01); // 屏上一点在原图中的跨度
uniform vec4 tone : source_color = vec4(1.0, 0.86, 0.5, 1.0);

float cover(sampler2D t, vec2 uv) {
	return (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) ? 0.0 : texture(t, uv).a;
}
void fragment() {
	vec2 uv = (UV - 0.5) * (1.0 + 2.0 * pad) + 0.5;
	float line = 0.0, glow = 0.0;
	for (int i = 0; i < 16; i++) {
		vec2 d = vec2(cos(float(i) * 0.3927), sin(float(i) * 0.3927));
		line = max(line, cover(TEXTURE, uv + d * texel * 4.0));
		glow += cover(TEXTURE, uv + d * texel * 9.0) + cover(TEXTURE, uv + d * texel * 16.0);
	}
	float pulse = 0.75 + 0.25 * sin(TIME * 4.0);
	COLOR = vec4(tone.rgb, max(smoothstep(0.35, 0.7, line), glow / 32.0 * 0.85 * pulse) * tone.a);
}
