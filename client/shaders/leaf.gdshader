shader_type canvas_item;
// 金箔天：把画中明暗映到三段天色，日轮自内而外照开。
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec3 dark : source_color = vec3(0.45, 0.2, 0.04);
uniform vec3 mid : source_color = vec3(0.95, 0.68, 0.16);
uniform vec3 high : source_color = vec3(1.0, 0.95, 0.62);
uniform float show = 1.0;
uniform float clock = 0.0;
uniform float zoom = 1.0;
uniform vec2 sun = vec2(0.5, 0.21);
uniform float ratio = 2.16;

void fragment() {
	vec2 uv = (UV - sun) / zoom + sun;
	uv.x = (uv.x - 0.5) * 1.5 / ratio + 0.5;
	vec3 c = texture(TEXTURE, uv).rgb;
	float l = smoothstep(0.18, 0.95, dot(c, vec3(0.35, 0.55, 0.1)));
	vec2 d = (UV - sun) * vec2(1.0, ratio);
	float a = atan(d.y, d.x), r = length(d);
	float ray = texture(grain, vec2(a / 6.2832 * 2.0 + clock * 0.012, 0.37)).r * texture(grain, vec2(a / 6.2832 * 3.0 - clock * 0.018, 0.81)).r;
	l += smoothstep(0.1, 0.6, ray) * exp(-r * 1.1) * smoothstep(0.24, 0.5, r) * 0.36;
	l *= 0.93 - 0.42 * smoothstep(0.35, 1.5, r);
	vec3 o = l < 0.55 ? mix(dark, mid, l / 0.55) : mix(mid, high, min((l - 0.55) / 0.45, 1.15));
	float edge = texture(grain, UV * vec2(1.1, 2.0)).r * 0.55;
	COLOR = vec4(o, smoothstep(0.0, 0.22, show * 2.7 - r - edge));
}
