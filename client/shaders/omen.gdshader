shader_type canvas_item;
// 引弓问天：远山、云海与一轮天象。sky 换天色，rise 随箭升空，ink 使天地化为水墨。
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec2 size = vec2(1080.0, 2340.0);
uniform vec3 high = vec3(0.05, 0.09, 0.12);
uniform vec3 low = vec3(0.42, 0.40, 0.34);
uniform vec3 orb = vec3(0.92, 0.88, 0.74);
uniform float clock = 0.0;
uniform float rise = 0.0;
uniform float pull = 0.0;
uniform float flash = 0.0;
uniform float ring = -1.0;   // 冲击波半径
uniform float stars = 0.0;
uniform float ink = 0.0;
uniform float crack = 0.0;

float n(vec2 p) { return texture(grain, p).r; }

float jag(float y, float seed) { return (textureLod(grain, vec2(seed, y / 5200.0), 0.0).r - 0.5) * 620.0; }

float jagged(float y, float seed) { return (textureLod(grain, vec2(seed, y / 5200.0), 4.5).r - 0.5) * 620.0; }

float ridge(float x, float seed, float base, float tall) {
	return base - (n(vec2(x * 0.22 + seed, seed)) - 0.32) * tall - (n(vec2(x * 1.3 + seed, seed * 3.1)) - 0.5) * tall * 0.16;
}

void fragment() {
	vec2 p = UV * size;
	float w = size.x;
	float y = p.y / size.y;
	float paper = n(p / 900.0);
	vec2 c = vec2(w * 0.5, size.y * (0.27 + 0.1 * rise));
	vec2 v = p - c;
	float r = length(v);
	float a = atan(v.y, v.x) * 0.15915;

	vec3 col = mix(high, low, smoothstep(0.0, 0.78, y - rise * 0.35));
	col *= 0.86 + 0.28 * paper;
	// 星
	vec2 g = p / 54.0;
	vec2 id = floor(g);
	float h = fract(sin(dot(id, vec2(127.1, 311.7))) * 43758.5);
	float dot_ = smoothstep(0.16, 0.0, length(fract(g) - 0.5 - (vec2(h, fract(h * 7.3)) - 0.5) * 0.6));
	col += vec3(1.0, 0.93, 0.78) * dot_ * step(0.86, h) * stars * (0.5 + 0.5 * sin(clock * (2.0 + h * 5.0) + h * 40.0)) * smoothstep(0.75, 0.2, y);
	// 天象：一轮日月，边缘带笔锋
	float R = w * (0.2 + 0.02 * pull);
	float brush = n(vec2(a * 4.0, r / 1400.0)) - 0.5;
	float disc = 1.0 - smoothstep(0.0, 10.0, r - R - brush * 22.0);
	col += orb * 0.5 * exp(-max(r - R, 0.0) / (w * 0.24)) * (0.7 + 0.5 * pull);
	col = mix(col, orb * (0.8 + 0.34 * paper), disc);
	// 云：两层横笔，随箭而下
	for (int i = 0; i < 3; i++) {
		float k = float(i);
		vec2 q = vec2(p.x / (4600.0 - k * 900.0) + clock * (0.006 + 0.006 * k) + k * 0.37, (p.y - rise * size.y * (0.5 + k * 0.6)) / (1500.0 - 260.0 * k) + k * 0.23);
		q += (vec2(textureLod(grain, q * 0.7 + 0.2, 3.0).r, textureLod(grain, q * 0.7 + 0.6, 3.0).r) - 0.5) * vec2(0.16, 0.05);
		float soft = textureLod(grain, q, 3.2).r;
		float wisp = textureLod(grain, q * vec2(1.6, 3.4), 1.6).r;
		float m = smoothstep(0.44, 0.86, soft * 0.72 + wisp * 0.28) * smoothstep(0.02, 0.4, y + 0.1 * k);
		// 云缘向天象一侧受光
		float edge = clamp(soft - textureLod(grain, q + normalize(v) * vec2(0.012, 0.03), 3.2).r, -0.12, 0.12) * 5.0;
		vec3 tint = mix(high * 1.3, low * 1.1, 0.3 + 0.3 * k) * (0.85 + edge) + orb * 0.16 * exp(-r / (w * 0.5));
		col = mix(col, tint, m * (0.8 - 0.62 * disc));
	}
	// 山：由远及近，愈近愈墨
	for (int i = 0; i < 4; i++) {
		float k = float(i);
		float top = ridge(p.x / w + k * 0.31, 0.13 + k * 0.217, size.y * (0.66 + 0.085 * k), size.y * (0.26 - 0.03 * k)) + rise * size.y * (0.5 + 0.35 * k);
		float s = smoothstep(0.0, 5.0, p.y - top);
		float mist = smoothstep(0.0, size.y * 0.2, p.y - top);
		vec3 tone = mix(low * 0.62, vec3(0.03, 0.026, 0.024), (k + 1.0) / 4.4);
		col = mix(col, mix(tone * (0.75 + 0.5 * n(vec2(p.x / 500.0, p.y / 160.0) + k)), low * 0.75, mist * (0.42 - 0.1 * k)), s);
	}
	// 天裂
	if (crack > 0.0) {
		float zig = jag(p.y, 0.31);
		float d = abs(p.x - c.x - zig) / sqrt(1.0 + pow((jag(p.y + 3.0, 0.31) - jag(p.y - 3.0, 0.31)) / 6.0, 2.0));
		float fork = jag(p.y * 1.3, 0.83) * 0.8 + (p.y - c.y) * 0.42;
		d = min(d, (abs(p.x - c.x - fork) + 2.0) * 1.5 + step(p.y, c.y) * 4000.0);
		float len = smoothstep(crack * size.y, crack * size.y - 80.0, abs(p.y - c.y));
		col += (vec3(1.0, 0.94, 0.8) * exp(-d / 7.0) * 2.4 + orb * exp(-abs(p.x - c.x - jagged(p.y, 0.31)) / 120.0) * 0.6) * len;
	}
	// 冲击波与放射光
	float ray = smoothstep(0.52, 0.72, n(vec2(a * 5.0, r / 4200.0 - clock * 0.25)));
	col += orb * ray * flash * 0.8 * smoothstep(1500.0, 100.0, r);
	col += orb * exp(-abs(r - ring) / 34.0) * step(0.0, ring) * 0.9 * smoothstep(1700.0, 500.0, ring);
	col = mix(col, vec3(1.0, 0.96, 0.87), clamp(flash, 0.0, 1.0) * exp(-r / (260.0 + 900.0 * flash)));
	col *= 1.0 - 0.45 * smoothstep(0.55, 1.05, length((UV - 0.5) * vec2(1.0, 1.05)) * 1.3);

	// 化墨：天光褪作宣纸，山影留为浓淡
	if (ink > 0.0) {
		float reach = ink * 2100.0 + (n(p / 700.0) - 0.5) * 760.0 + (n(p / 160.0) - 0.5) * 130.0;
		float on = smoothstep(0.0, 60.0, reach - r);
		float lum = dot(col, vec3(0.3, 0.55, 0.15));
		vec3 rice = vec3(0.9, 0.87, 0.8) * (0.93 + 0.12 * paper);
		float tone = smoothstep(0.42, 0.02, lum) * (0.7 + 0.5 * n(p / vec2(420.0, 150.0)));
		vec3 wash = mix(rice, vec3(0.06, 0.056, 0.055), clamp(tone, 0.0, 0.94));
		wash = mix(wash, vec3(0.66, 0.1, 0.06), disc * 0.88);
		col = mix(col, wash, on);
		col = mix(col, vec3(0.05), exp(-abs(reach - r) / 24.0) * 0.75 * step(ink, 0.99));
	}
	COLOR = vec4(col, 1.0);
}
