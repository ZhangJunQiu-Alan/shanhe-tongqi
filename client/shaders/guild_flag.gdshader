shader_type canvas_item;

uniform vec4 dye : source_color;
uniform float wind = 0.0;
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	float hang = smoothstep(0.13, 0.95, UV.y);
	vec2 at = UV + vec2(sin(TIME * 1.4 + UV.y * 4.0) * 0.006, sin(TIME * 1.9 + UV.x * 7.0) * 0.004) * hang * wind;
	vec4 src = texture(TEXTURE, at);
	float hi = max(src.r, max(src.g, src.b));
	float lo = min(src.r, min(src.g, src.b));
	float sat = (hi - lo) / max(hi, 0.001);
	float cloth = (1.0 - smoothstep(0.09, 0.29, sat)) * step(0.18, UV.x) *
		step(UV.x, 0.82) * smoothstep(0.113, 0.133, UV.y);
	float light = dot(src.rgb, vec3(0.299, 0.587, 0.114));
	// 布面偏暗、褶皱加深，近似旧绸
	vec3 tinted = dye.rgb * 0.88 * pow(light / 0.68, 2.2);
	// 风过布面：只动明暗与极轻的波纹，字不跟着糊
	float gust = sin(UV.x * 9.0 - TIME * 1.7 + UV.y * 3.5) * smoothstep(0.12, 0.7, UV.y);
	tinted *= 1.0 + 0.13 * wind * gust;
	COLOR = vec4(mix(src.rgb, tinted, cloth), src.a) * tint;
}
