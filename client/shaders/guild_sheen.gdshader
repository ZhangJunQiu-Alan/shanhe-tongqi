shader_type canvas_item;
render_mode blend_add;

void fragment() {
	float at = fract(TIME * 0.42) * 1.9 - 0.45;
	float d = UV.x - at - (UV.y - 0.5) * 0.06;
	COLOR = vec4(1.0, 0.86, 0.55, exp(-d * d * 70.0) * 0.5 * smoothstep(0.0, 0.25, UV.y) * smoothstep(1.0, 0.75, UV.y));
}
