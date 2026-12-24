shader_type canvas_item;
render_mode blend_add;
// 一弯刀光：两头尖、中段厚，progress 0→1 自尾扫到头，随后消散
uniform float progress = 0.0;
uniform vec3 tint = vec3(1.0, 0.62, 0.28);
void fragment() {
	vec2 p = (UV - vec2(0.5, 0.75)) * vec2(2.0, 1.6);
	float r = length(p * vec2(1.0, 1.25));
	float x = atan(p.x, -p.y) / 1.45;            // -1..1 沿弧
	float belly = pow(max(1.0 - x * x, 0.0), 1.4);
	float head = mix(-1.1, 2.2, progress);
	float trail = smoothstep(head - 1.5, head, x) * (1.0 - smoothstep(head - 0.02, head + 0.02, x));
	float d = 0.93 - r;                             // 离外刃的距离，向内为正
	float width = 0.3 * belly * trail + 0.001;
	float veil = smoothstep(0.0, 0.012, d) * (1.0 - smoothstep(0.0, width, d));
	float core = smoothstep(0.0, 0.01, d) * (1.0 - smoothstep(0.0, width * 0.28, d));
	float a = trail * step(0.01, belly);
	COLOR = vec4((tint * veil * veil * 0.95 + vec3(1.0, 0.94, 0.82) * core * 1.2) * a, 1.0);
}
