shader_type canvas_item;
// 天下地表：按烘好的分布混合草原、荒草、林冠、山岩、沙岸、江水与田畴。
uniform sampler2D splat : filter_linear, repeat_disable;
uniform sampler2D relief : filter_linear, repeat_disable;
uniform sampler2D meadow : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D steppe : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D wood : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D sand : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D water : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D field : source_color, filter_linear_mipmap, repeat_enable;
uniform vec2 cam;
uniform vec2 view = vec2(1080.0, 1920.0);
uniform float zoom = 1.0;
uniform vec2 span = vec2(22489.85, 19850.0);
uniform float pad = 1600.0;
uniform float cell = 74.0;
uniform float grid = 0.1;

float lum(vec3 c) { return dot(c, vec3(0.33, 0.45, 0.22)); }
// 高处先露：以亮度作高低，过渡处犬牙交错
float over(float w, float h) { return smoothstep(0.34, 0.66, w + (h - 0.45) * 0.55); }

void fragment() {
	vec2 p = (UV - 0.5) * view / zoom + cam;
	vec2 at = (p + pad) / span;
	vec4 s = texture(splat, at);
	vec4 r = texture(relief, at);
	vec3 g1 = texture(meadow, p / 940.0).rgb;
	vec3 g2 = texture(steppe, p / 860.0 + 0.37).rgb;
	vec3 c = mix(g1, g2, over(r.a, lum(g2) * 0.9));
	vec3 f = texture(field, p / 760.0 + 0.21).rgb;
	c = mix(c, f, smoothstep(0.38, 0.62, s.a) * 0.92);
	vec3 w = texture(wood, p / 620.0).rgb * 0.95;
	c = mix(c, w, over(s.r, lum(w) + 0.12));
	vec3 k = texture(rock, p / 900.0).rgb;
	k = pow(k, vec3(1.25)) * vec3(0.74, 0.72, 0.66);
	c = mix(c, k, over(s.g, 1.0 - lum(k)));
	// 岸：由沙入浅，由浅入深
	float b = s.b + (lum(g1) - 0.42) * 0.12;
	c = mix(c, texture(sand, p / 700.0).rgb * 0.82, smoothstep(0.2, 0.34, b));
	vec2 flow = vec2(TIME * 9.0, TIME * 5.0);
	vec3 w1 = texture(water, (p + flow) / 640.0).rgb;
	vec3 w2 = texture(water, (p.yx * 1.13 - flow) / 540.0).rgb;
	vec3 deep = mix(vec3(lum((w1 + w2) * 0.5)), (w1 + w2) * 0.5, 0.62) * vec3(1.05, 1.0, 1.08);
	deep = mix(deep + vec3(0.13, 0.15, 0.11), deep, smoothstep(0.4, 0.72, b));
	float lap = smoothstep(0.036, 0.0, abs(b - 0.4 - 0.012 * sin(TIME * 0.9 + p.x * 0.01 + p.y * 0.013)));
	c = mix(c, deep, smoothstep(0.36, 0.42, b));
	c += lap * 0.22;
	// 起伏明暗与各州底色；整体收一分艳气，与木石界面相合
	c *= r.rgb * 2.0;
	c = mix(vec3(lum(c)), c, 0.74) * vec3(1.0, 0.965, 0.9);
	// 极淡的六角格线，只作落子的参照
	vec2 q = vec2(p.x / (cell * 1.7320508), p.y / (cell * 1.5));
	vec2 a = p - vec2(cell * 1.7320508 * round(q.x - 0.5 * mod(round(q.y), 2.0)) + cell * 0.8660254 * mod(round(q.y), 2.0), cell * 1.5 * round(q.y));
	a = abs(a);
	float edge = cell * 0.8660254 - max(a.x, a.x * 0.5 + a.y * 0.8660254);
	c *= 1.0 - grid * smoothstep(2.4 / zoom + 0.6, 0.0, abs(edge));
	COLOR = vec4(c, 1.0);
}
