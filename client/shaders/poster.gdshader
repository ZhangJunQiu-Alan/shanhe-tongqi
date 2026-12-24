shader_type canvas_item;
// 结识海报（良才、英杰、绝世、天命）：笔触放射的地子、剪影、揭面、流云与微动。
uniform sampler2D hero : filter_linear_mipmap;
uniform sampler2D mask : filter_linear_mipmap;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform bool painted = false; // 整幅画作，不抠像
uniform vec2 size = vec2(1080.0, 2340.0);
uniform vec4 box = vec4(0.0, 400.0, 1080.0, 1620.0);
uniform vec3 key = vec3(0.2, 0.26, 0.3);
uniform vec3 sun = vec3(0.7, 0.75, 0.75);
uniform int tier = 0;
uniform float clock = 0.0;
uniform float show = 0.0;  // 剪影撞入
uniform float lit = 0.0;   // 揭面
uniform float flash = 0.0;
uniform float bolt = 0.0;  // 天命：电光
uniform vec2 tilt = vec2(0.0);

float n(vec2 p) { return texture(grain, p).r; }

vec2 at(vec2 p, float grow) {
	vec2 c = vec2(box.x + box.z * 0.5, box.y + box.w);
	vec2 u = ((p - tilt * 16.0 - c) / grow + c - box.xy) / box.zw;
	// 衣袂与鬓发随风微动，头面与脚下不动
	float loose = smoothstep(0.12, 0.5, abs(u.x - 0.5)) * smoothstep(0.1, 0.4, u.y) * smoothstep(1.0, 0.7, u.y);
	u.x += sin(u.y * 9.0 - clock * 2.1 + u.x * 5.0) * 0.006 * loose;
	u.y += sin(clock * 1.35) * 0.0035 * smoothstep(1.0, 0.25, u.y);
	return u;
}

float cover(vec2 p, float grow) {
	vec2 u = at(p, grow);
	if (u.x < 0.0 || u.x > 1.0 || u.y < 0.0 || u.y > 1.0) return 0.0;
	return smoothstep(0.35, 0.65, textureLod(mask, u, 0.0).r) * smoothstep(0.0, 0.03, u.x) * smoothstep(0.0, 0.03, 1.0 - u.x) * smoothstep(1.0, 0.9, u.y);
}

float jag(float y, float seed) { return (textureLod(grain, vec2(seed, y / 5200.0), 0.0).r - 0.5) * 760.0; }

float jagged(float y, float seed) { return (textureLod(grain, vec2(seed, y / 5200.0), 4.5).r - 0.5) * 760.0; }

float line(float d, float w) { return smoothstep(w, 0.0, abs(d)); }

void fragment() {
	vec2 p = UV * size;
	vec2 focus = vec2(box.x + box.z * 0.5, box.y + box.w * 0.29);
	vec2 v = p - focus + tilt * 22.0;
	float r = length(v);
	float a = atan(v.y, v.x);
	float turn = a * 0.1591549;
	float paper = n(p / 900.0);
	float power = float(tier);

	// 地子
	vec3 bg = key * (0.7 + 0.6 * paper) * mix(1.35, 0.22, smoothstep(120.0, 1500.0, r));
	float flow = clock * (0.05 + 0.05 * power);
	float s1 = n(vec2(turn * 3.0, r / 3600.0 - flow));
	float s2 = n(vec2(turn * 5.0 + 0.4, r / 2600.0 - flow * 1.7));
	float far = smoothstep(200.0, 900.0, r);
	float bold = tier == 0 ? 0.35 : 0.75 + 0.1 * power;
	bg = mix(bg, vec3(0.028, 0.02, 0.018), smoothstep(0.5, 0.68, s1) * far * bold);
	bg += (key * 1.1 + sun * 0.3) * smoothstep(0.58, 0.74, s2) * smoothstep(150.0, 700.0, r) * bold * 0.75;
	bg += sun * 0.34 * exp(-r / (260.0 + 60.0 * power));
	// 绝世：一轮金日；天命：璇玑
	if (tier == 2) {
		float edge = n(vec2(turn * 4.0, r / 1500.0)) - 0.5;
		float disc = 1.0 - smoothstep(0.0, 14.0, r - 430.0 * (0.55 + 0.45 * show) - edge * 44.0);
		bg = mix(bg, sun * (0.66 + 0.36 * paper) * (1.0 - 0.25 * smoothstep(100.0, 430.0, r)), disc * 0.92);
	}
	if (tier == 3) {
		vec3 gold = sun * 1.25;
		float grow = 0.4 + 0.6 * show;
		float ring = 0.0;
		for (int i = 0; i < 4; i++) {
			float k = float(i);
			float R = (330.0 + 118.0 * k) * grow;
			float spin = clock * (0.05 + 0.03 * k) * (mod(k, 2.0) < 1.0 ? 1.0 : -1.0);
			float wear = 0.45 + 0.75 * n(vec2(turn * 6.0 + spin, k * 0.3));
			ring += line(r - R, 3.5) * wear;
			float count = 28.0 * (k < 2.0 ? 1.0 : 2.0);
			float cell = abs(fract((turn + spin * 0.159) * count) - 0.5) * 6.28318 * R / count;
			ring += smoothstep(4.0, 1.0, cell) * step(abs(r - R + 13.0), 12.0) * 0.7 * wear;
			// 星宿：环上明珠，时明时暗
			float seat = floor((turn + spin * 0.159) * 12.0);
			float pearl = length(vec2((fract((turn + spin * 0.159) * 12.0) - 0.5) * 6.28318 * R / 12.0, r - R));
			ring += (smoothstep(11.0, 5.0, pearl) + 0.35 * exp(-pearl / 22.0)) * (0.5 + 0.5 * sin(clock * 2.0 + seat * 2.4 + k));
		}
		bg += gold * ring * (0.35 + 0.65 * show);
		vec2 g = p / 60.0;
		float h = fract(sin(dot(floor(g), vec2(127.1, 311.7))) * 43758.5);
		bg += vec3(1.0, 0.9, 0.75) * step(0.88, h) * smoothstep(0.13, 0.0, length(fract(g) - 0.5)) * (0.5 + 0.5 * sin(clock * 3.0 + h * 60.0));
	}

	float grow = mix(1.45, 1.0, show) + clock * 0.004;
	vec2 u = at(p, min(grow, 1.5));
	vec3 col;
	float m = 0.0;
	if (painted) {
		vec3 art = textureLod(hero, clamp(u, 0.0, 1.0), 0.0).rgb;
		float lum = dot(art, vec3(0.3, 0.59, 0.11));
		m = 1.0;
		vec3 shade = mix(vec3(0.02, 0.014, 0.012), key * 0.9 + sun * 0.25, smoothstep(0.12, 0.7, lum));
		float edge = smoothstep(0.0, 0.05, u.y) * smoothstep(1.0, 0.93, u.y);
		float open = tier == 3 ? lit * 2300.0 - 330.0 - r : lit * 3600.0 - 1500.0 - (p.x * 0.9 + (p.y - focus.y) * 0.4);
		open += (n(p / 420.0) - 0.5) * 420.0;
		float on = smoothstep(0.0, 26.0, open);
		col = mix(shade, art * 1.12, on);
		col += sun * exp(-abs(open) / 46.0) * step(0.001, lit) * step(lit, 0.999) * 1.3;
		// 画中之光：一道流光缓缓掠过亮处
		float d = fract((p.x + p.y * 0.55) / 2600.0 - clock * 0.16);
		col += sun * smoothstep(0.4, 0.5, d) * smoothstep(0.6, 0.5, d) * lum * 0.7 * on;
		col = mix(bg, col, edge);
	} else {
		m = cover(p, grow);
		vec2 lamp = vec2(-0.72, -0.7);
		float rim = clamp(m - cover(p + lamp * 9.0, grow), 0.0, 1.0);
		float back = clamp(m - cover(p - lamp * 8.0, grow), 0.0, 1.0);
		vec3 skin = textureLod(hero, clamp(u, 0.0, 1.0), 0.0).rgb;
		skin = pow(skin, vec3(0.8)) * (1.2 + 0.05 * power);
		vec3 face = skin + (sun * (0.5 + 0.2 * power) * rim + key * 1.1 * back) * smoothstep(0.9, 0.5, u.y);
		vec3 shade = vec3(0.022, 0.016, 0.014) + sun * rim * (0.35 + 0.2 * power);
		float open;
		if (tier == 3) open = lit * 2300.0 - 330.0 - r;
		else open = lit * 3600.0 - 1500.0 - (p.x * 0.9 + (p.y - focus.y) * 0.4);
		open += (n(p / 420.0) - 0.5) * 420.0;
		float on = smoothstep(0.0, 26.0, open);
		vec3 body = mix(shade, face, on);
		col = mix(bg * mix(0.62, 1.0, on), body, m * smoothstep(0.0, 0.25, show));
		col += sun * exp(-abs(open) / (24.0 + 16.0 * power)) * step(0.001, lit) * step(lit, 0.999) * (0.5 + 0.3 * power);
		float d = fract((u.x + u.y * 0.55) * 0.55 - clock * 0.15);
		col += sun * smoothstep(0.42, 0.5, d) * smoothstep(0.58, 0.5, d) * m * on * dot(skin, vec3(0.33)) * (0.15 + 0.2 * power);
	}
	// 前景：贴地流云，压住画脚
	float mist = n(vec2(p.x / 1300.0 - clock * 0.035, p.y / 420.0)) * 0.7 + n(vec2(p.x / 520.0 + clock * 0.05, p.y / 200.0)) * 0.3;
	col = mix(col, key * 0.55 + sun * 0.06, smoothstep(0.42, 0.75, mist) * smoothstep(0.56, 0.78, UV.y) * 0.6);
	col = mix(col, vec3(0.022, 0.016, 0.013), smoothstep(0.64, 0.84, UV.y) * 0.95);
	if (bolt > 0.0) {
		float seed = 0.13 + floor(clock * 2.6) * 0.17;
		float side = mod(floor(clock * 2.6), 2.0) * 640.0 - 320.0;
		float d = abs(p.x - focus.x - side - jag(p.y, seed)) / sqrt(1.0 + pow((jag(p.y + 3.0, seed) - jag(p.y - 3.0, seed)) / 6.0, 2.0));
		col += (vec3(1.0, 0.95, 0.85) * exp(-d / 6.0) * 2.0 + sun * exp(-abs(p.x - focus.x - side - jagged(p.y, seed)) / 150.0) * 0.55) * bolt * (1.0 - m) * smoothstep(0.72, 0.5, UV.y);
		col += sun * bolt * 0.12 * (1.0 - m);
	}
	col *= 1.0 - 0.5 * smoothstep(0.6, 1.05, length((UV - 0.5) * vec2(1.0, 1.05)) * 1.3);
	col += (sun + 0.12) * flash * (0.25 + 1.5 * exp(-r / 520.0)) * (0.4 + 0.6 * smoothstep(0.35, 0.7, s2));
	col = mix(col, sun + 0.2, clamp(flash - 0.75, 0.0, 1.0) * 3.0);
	COLOR = vec4(col, 1.0);
}
