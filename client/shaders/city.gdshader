shader_type canvas_item;
// 城池三种年景按建筑等级分区混合；mask.r 为旧貌、mask.g 为新貌，t 推进落成过程。
// 其上再按手机当地时辰调光：hour 0-24，夜里窗火独明，正午天光最亮。
uniform sampler2D low : filter_linear;
uniform sampler2D mid : filter_linear;
uniform sampler2D dress : filter_linear; // 所穿外观的整幅城内画
uniform sampler2D flow : filter_linear, hint_default_black; // r 为瀑布与流水，g 为花树
uniform float skin = 0.0;
uniform sampler2D high : filter_linear;
uniform sampler2D mask : filter_linear;
uniform float t = 1.0;
uniform float night = 0.0;
uniform float noon = 0.0;
uniform float dawn = 0.0;
uniform float clock = 0.0;
uniform sampler2D ruin : filter_linear, hint_default_black; // 战后残城；mask.b 为旧时残损，mask.a 为此刻残损
uniform vec4 halo = vec4(0.0); // 指引所指的建筑：中心、半幅宽，w 为强弱
uniform vec2 halo_size = vec2(0.15, 0.065);

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
// 高处的瀑布快而成丝，低处的水道缓而成波
vec3 dressed(vec2 uv) {
	vec4 m = texture(flow, uv);
	vec2 sway = vec2(sin(clock * 1.4 + uv.y * 40.0 + uv.x * 23.0), cos(clock * 1.1 + uv.x * 50.0)) * 0.0011 * m.g;
	vec3 c = texture(dress, uv + sway).rgb;
	float high_ = 1.0 - smoothstep(0.16, 0.26, uv.y);
	float thread = noise(vec2(uv.x * 260.0, uv.y * 60.0 - clock * 9.0));
	float surge = noise(vec2(uv.x * 80.0, uv.y * 26.0 - clock * 4.0));
	float wave = noise(vec2(uv.x * 90.0 + sin(clock * 0.6), uv.y * 120.0 - clock * 1.6));
	float white = mix(smoothstep(0.66, 0.95, wave) * 0.35, smoothstep(0.5, 0.95, thread * 0.6 + surge * 0.55) * 0.75, high_);
	c = mix(c, vec3(0.93, 0.98, 1.0), white * m.r);
	float bloom = 0.5 + 0.5 * sin(clock * 0.8 - (uv.x + uv.y) * 14.0 + noise(uv * 30.0) * 3.0);
	c *= 1.0 + m.g * (bloom * 0.26 - 0.05);
	return c + m.g * bloom * vec3(0.06, 0.012, 0.035);
}

void fragment() {
	vec4 m = texture(mask, UV);
	float v = mix(m.r, m.g, t);
	vec3 now = texture(mid, UV).rgb;
	vec3 c = v < 0.5 ? mix(texture(low, UV).rgb, now, smoothstep(0.12, 0.38, v))   : mix(now, texture(high, UV).rgb, smoothstep(0.62, 0.88, v));
	// 残损处修复：自碎处一片片翻新，接缝上金光一掠而过
	float mend = 0.0;
	if (m.b + m.a > 0.001) {
		float s = smoothstep(0.0, 0.4, t * 1.5 - noise(UV * vec2(210.0, 310.0)) * 0.55 - noise(UV * vec2(12.0, 17.0)) * 0.55);
		c = mix(c, texture(ruin, UV).rgb, smoothstep(0.3, 0.7, mix(m.b, m.a, s)));
		mend = s * (1.0 - s) * 4.0 * smoothstep(0.2, 0.6, m.b - m.a);
	}
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	// 窗火：亮而极暖的小块；天边霞光与城外麦田不算
	float lamp = smoothstep(0.58, 0.85, c.r) * smoothstep(0.4, 0.58, c.r - c.b) * smoothstep(0.1, 0.2, c.r - c.g) * smoothstep(0.075, 0.1, UV.y) * (1.0 - smoothstep(0.69, 0.72, UV.y));
	// 画本身是晴昼；晨昏只添一层暖色，入夜转为明亮的月色，不把城池压黑
	if (skin > 0.5) c = dressed(UV);
	vec3 dark = mix(vec3(l), c, 0.7) * vec3(0.6, 0.72, 1.0);
	float flick = 0.94 + 0.06 * sin(clock * 5.0 + floor(UV.x * 60.0) * 3.7 + floor(UV.y * 90.0) * 5.1);
	dark = mix(dark, c * vec3(1.35, 1.15, 0.85) * flick, lamp * 0.8);
	c = mix(c, c * vec3(1.08, 0.98, 0.9) + vec3(0.02, 0.0, 0.0), dawn);
	c = mix(c, dark, night * 0.55);
	c += mend * vec3(0.5, 0.33, 0.12);
	if (halo.w > 0.001) {
		// 沿画中的檐脊描金：取明暗交界，不按哪张图写死轮廓
		vec2 p = (UV - halo.xy) / halo_size;
		float near = 1.0 - smoothstep(0.55, 1.0, length(p));
		if (near > 0.0) {
			vec2 e = vec2(1.6 / 1024.0, 1.6 / 1536.0);
			vec3 w = vec3(0.3, 0.59, 0.11);
			float gx = dot(texture(ruin, UV + vec2(e.x, 0)).rgb - texture(ruin, UV - vec2(e.x, 0)).rgb, w);
			float gy = dot(texture(ruin, UV + vec2(0, e.y)).rgb - texture(ruin, UV - vec2(0, e.y)).rgb, w);
			float lx = dot(texture(low, UV + vec2(e.x, 0)).rgb - texture(low, UV - vec2(e.x, 0)).rgb, w);
			float ly = dot(texture(low, UV + vec2(0, e.y)).rgb - texture(low, UV - vec2(0, e.y)).rgb, w);
			float edge = m.a > 0.5 ? length(vec2(gx, gy)) : length(vec2(lx, ly));
			float pulse = 0.65 + 0.35 * sin(clock * 3.6);
			float run = pow(0.5 + 0.5 * sin(clock * 2.4 - (UV.x * 26.0 + UV.y * 18.0)), 6.0);
			c = mix(c, c * vec3(1.22, 1.12, 0.92), near * halo.w);
			c += vec3(1.0, 0.7, 0.28) * smoothstep(0.1, 0.36, edge) * near * halo.w * (0.5 * pulse + 0.7 * run);
		}
	}
	COLOR = vec4(c, 1.0);
}
