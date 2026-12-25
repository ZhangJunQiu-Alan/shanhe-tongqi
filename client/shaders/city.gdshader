shader_type canvas_item;
// 城池三种年景按建筑等级分区混合；mask.r 为旧貌、mask.g 为新貌，t 推进落成过程。
// 其上再按手机当地时辰调光：hour 0-24，夜里窗火独明，正午天光最亮。
uniform sampler2D low : filter_linear;
uniform sampler2D high : filter_linear;
uniform sampler2D mask : filter_linear;
uniform float t = 1.0;
uniform float night = 0.0;
uniform float noon = 0.0;
uniform float dawn = 0.0;
uniform float clock = 0.0;

void fragment() {
	vec2 m = texture(mask, UV).rg;
	float v = mix(m.r, m.g, t);
	vec3 mid = texture(TEXTURE, UV).rgb;
	vec3 c = v < 0.5 ? mix(texture(low, UV).rgb, mid, smoothstep(0.12, 0.38, v)) : mix(mid, texture(high, UV).rgb, smoothstep(0.62, 0.88, v));
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	// 窗火：亮而极暖的小块；天边霞光与城外麦田不算
	float lamp = smoothstep(0.58, 0.85, c.r) * smoothstep(0.4, 0.58, c.r - c.b) * smoothstep(0.1, 0.2, c.r - c.g) * smoothstep(0.075, 0.1, UV.y) * (1.0 - smoothstep(0.69, 0.72, UV.y));
	vec3 day = mix(c, vec3(l), 0.16) * vec3(1.46, 1.55, 1.72) + vec3(0.02, 0.028, 0.045);
	day = mix(day, vec3(0.52, 0.66, 0.82) + (l - 0.3) * 0.5, 0.72 * (1.0 - smoothstep(0.05, 0.115, UV.y)));
	vec3 dark = mix(vec3(l), c, 0.45) * vec3(0.4, 0.52, 0.86);
	float flick = 0.92 + 0.08 * sin(clock * 5.0 + floor(UV.x * 60.0) * 3.7 + floor(UV.y * 90.0) * 5.1);
	dark = mix(dark, c * vec3(1.9, 1.5, 1.0) * flick, lamp);
	vec3 rise = mix(c, vec3(l), 0.42) * vec3(1.42, 1.3, 1.32) + vec3(0.02, 0.008, 0.016);
	rise = mix(rise, vec3(0.86, 0.74, 0.72), 0.34 * (1.0 - smoothstep(0.05, 0.26, UV.y)));
	c = mix(c, day, noon);
	c = mix(c, rise, dawn);
	c = mix(c, dark, night);
	COLOR = vec4(c, 1.0);
}
