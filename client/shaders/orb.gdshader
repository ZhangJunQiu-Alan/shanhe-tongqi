shader_type canvas_item;
render_mode blend_add;
// 研习节点外圈：可研者呼吸，研习中走环，已通晓有余辉，选中者四弧环绕。
uniform float state = 0.0; // 0 暗，1 可研，2 研习中，3 已通晓
uniform float progress = 0.0;
uniform float picked = 0.0;
uniform float size = 260.0;
uniform float rim = 75.0;
float band(float r, float at, float w) {
	return 1.0 - smoothstep(w - 1.0, w + 1.0, abs(r - at));
}
void fragment() {
	vec2 p = (UV - 0.5) * size;
	float r = length(p);
	float turn = fract(atan(p.x, -p.y) / TAU + 1.0);
	float edge = size * 0.5;
	vec3 c = vec3(0.0);
	float out_glow = step(rim - 6.0, r) * pow(clamp(1.0 - (r - rim) / (edge - rim), 0.0, 1.0), 2.4);
	if (state > 2.5) {
		c += vec3(0.95, 0.58, 0.2) * out_glow * 0.5;
	} else if (state > 1.5) {
		c += vec3(0.95, 0.55, 0.18) * out_glow * 0.4;
		float ring = band(r, rim + 11.0, 5.5);
		c += vec3(0.2, 0.13, 0.06) * ring;
		c += vec3(1.0, 0.74, 0.3) * ring * step(turn, progress);
		vec2 tip = vec2(sin(progress * TAU), -cos(progress * TAU)) * (rim + 11.0);
		c += vec3(1.0, 0.85, 0.55) * smoothstep(17.0, 0.0, length(p - tip));
	} else if (state > 0.5) {
		float beat = 0.5 + 0.5 * sin(TIME * 3.0);
		c += vec3(1.0, 0.62, 0.22) * out_glow * (0.45 + 0.55 * beat);
		float w = fract(TIME * 0.48);
		c += vec3(1.0, 0.76, 0.4) * band(r, rim + w * (edge - rim - 4.0), 2.4) * (1.0 - w);
	}
	if (picked > 0.5) {
		float q = abs(fract((turn + TIME * 0.035) * 4.0) - 0.5);
		c += vec3(1.0, 0.9, 0.66) * band(r, rim + 25.0, 3.2) * (1.0 - smoothstep(0.24, 0.26, q));
	}
	COLOR = vec4(c, 1.0);
}
