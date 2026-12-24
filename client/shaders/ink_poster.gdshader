shader_type canvas_item;
// 神话海报：宣纸上一滴墨落下，洇开成人。先淡后浓，墨气不停，最后只点一处朱色。
uniform sampler2D hero : filter_linear_mipmap;
uniform sampler2D mask : filter_linear_mipmap;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform bool painted = false; // 已是水墨原作
uniform vec2 size = vec2(1080.0, 2340.0);
uniform vec4 box = vec4(0.0, 400.0, 1080.0, 1620.0);
uniform float clock = 0.0;
uniform float drop = 0.0;    // 墨滴落纸，晕开
uniform float bloom = 0.0;   // 人物洇出
uniform float dark = 0.0;    // 浓墨压下
uniform float splash = 0.0;  // 泼墨
uniform float tint = 0.0;    // 朱砂与淡彩
uniform vec2 tilt = vec2(0.0);

float n(vec2 p) { return texture(grain, p).r; }

vec2 at(vec2 p) {
	vec2 c = vec2(box.x + box.z * 0.5, box.y + box.w);
	vec2 u = ((p - tilt * 14.0 - c) / (1.0 + clock * 0.003) + c - box.xy) / box.zw;
	float loose = smoothstep(0.12, 0.5, abs(u.x - 0.5)) * smoothstep(1.0, 0.7, u.y);
	u.x += sin(u.y * 8.0 - clock * 1.8 + u.x * 4.0) * 0.006 * loose;
	return u;
}

float body(vec2 u) {
	if (u.x < 0.0 || u.x > 1.0 || u.y < 0.0 || u.y > 1.0) return 0.0;
	return smoothstep(0.3, 0.7, textureLod(mask, u, 0.0).r) * smoothstep(0.0, 0.04, u.x) * smoothstep(0.0, 0.04, 1.0 - u.x);
}

float lum(vec2 u, float lod) { return dot(textureLod(hero, clamp(u, 0.0, 1.0), lod).rgb, vec3(0.3, 0.59, 0.11)); }

void fragment() {
	vec2 p = UV * size;
	vec2 focus = vec2(box.x + box.z * 0.5, box.y + box.w * 0.3);
	vec2 v = p - focus;
	float r = length(v);
	float turn = atan(v.y, v.x) * 0.1591549;
	float big = n(p / 760.0), mid = n(p / 210.0 + 0.3), fine = n(p / 60.0);
	float fibre = n(vec2(p.x / 90.0, p.y / 900.0)) * 0.5 + n(vec2(p.x / 900.0, p.y / 70.0)) * 0.5;
	vec3 rice = vec3(0.915, 0.885, 0.815) * (0.94 + 0.1 * big + 0.05 * (fibre - 0.5));
	vec3 black = vec3(0.05, 0.047, 0.048);

	vec2 u = at(p);
	float ink = 0.0;
	float m = 0.0;
	vec3 hue = vec3(0.0);
	// 墨自胸口外洇：同一时刻，暗处先出，亮处留白
	float reach = bloom * 1750.0 + (big - 0.5) * 900.0 * (1.0 - bloom * 0.5) + (mid - 0.5) * 240.0;
	float wet = smoothstep(0.0, 260.0, reach - r);
	if (painted) {
		float t = 1.0 - lum(u, 0.0);
		float soft = 1.0 - lum(u, 4.0);
		float frame = smoothstep(0.0, 0.04, u.x) * smoothstep(1.0, 0.96, u.x) * smoothstep(0.0, 0.05, u.y) * smoothstep(1.0, 0.92, u.y);
		t = smoothstep(0.13, 0.95, t) * frame;
		soft = smoothstep(0.13, 0.95, soft) * frame;
		ink = mix(soft * 0.55, t * 1.1, dark) * wet;
		hue = textureLod(hero, clamp(u, 0.0, 1.0), 0.0).rgb;
		m = frame;
	} else {
		m = body(u);
		float l = pow(lum(u, 1.3), 0.72), blur = pow(lum(u, 3.5), 0.72);
		vec2 e = vec2(2.2) / box.zw;
		float gx = lum(u + vec2(e.x, 0.0), 1.0) - lum(u - vec2(e.x, 0.0), 1.0);
		float gy = lum(u + vec2(0.0, e.y), 1.0) - lum(u - vec2(0.0, e.y), 1.0);
		float bone = smoothstep(0.035, 0.17, length(vec2(gx, gy)));
		// 五墨：把明暗收成几层，层间留笔痕
		float grainy = (big - 0.5) * 0.2 + (mid - 0.5) * 0.07;
		float tone = l + grainy;
		float steps = 0.14 * smoothstep(0.7, 0.55, tone) + 0.22 * smoothstep(0.5, 0.41, tone) + 0.28 * smoothstep(0.38, 0.29, tone) + 0.32 * smoothstep(0.27, 0.17, tone);
		float wash = smoothstep(0.62, 0.12, blur) * 0.5;
		// 衣甲用飞白，越往下越虚
		float dry = smoothstep(0.22, 0.6, textureLod(grain, vec2((p.x + p.y * 0.5) / 620.0, (p.y - p.x * 0.5) / 5200.0), 1.0).r + (0.75 - u.y) * 0.9);
		float leave = smoothstep(0.86, 0.52, u.y + (big - 0.5) * 0.34);
		ink = mix(wash, max(steps, bone * 0.62) * mix(0.35 + 0.65 * dry, 1.0, smoothstep(0.55, 0.3, u.y)), dark) * m * wet * leave;
		hue = textureLod(hero, clamp(u, 0.0, 1.0), 0.0).rgb;
		// 身后一片泼墨，衬出面目
		vec2 fog = p / vec2(2300.0, 3000.0) + vec2(clock * 0.004, 0.13);
		fog += (vec2(textureLod(grain, fog * 0.8 + 0.4, 3.0).r, textureLod(grain, fog * 0.8 + 0.9, 3.0).r) - 0.5) * 0.24;
		float cloud = textureLod(grain, fog, 2.6).r;
		float halo = smoothstep(820.0, 120.0, r + (cloud - 0.5) * 900.0);
		// 大笔横扫，枯笔收尾
		float sweep_ = length(vec2(v.x, (v.y + 60.0) * 1.12));
		float arc = smoothstep(120.0, 60.0, abs(sweep_ - 520.0 - (big - 0.5) * 60.0));
		float bristle = smoothstep(0.3, 0.62, textureLod(grain, vec2(turn * 1.0, sweep_ / 210.0), 0.5).r + 0.32 * smoothstep(0.5, -0.4, turn));
		float drawn = smoothstep(0.0, 0.06, splash * 1.25 - fract(turn + 0.62));
		float back = max(halo * smoothstep(0.34, 0.74, cloud) * 0.6, arc * bristle * drawn * 0.92);
		float edge = body(u + vec2(7.0, 4.0) / box.zw) * body(u - vec2(7.0, 4.0) / box.zw);
		ink = mix(back * smoothstep(0.0, 0.35, splash), ink, m * smoothstep(0.0, 0.2, leave));
		ink += m * (1.0 - edge) * 0.35 * dark * wet * leave;
	}
	// 落墨：一滴，水痕，向外退晕
	if (drop > 0.0 && drop < 1.0) {
		float R = 60.0 + 620.0 * drop + (mid - 0.5) * 200.0 * drop + (big - 0.5) * 420.0 * drop;
		float blot = smoothstep(50.0 + 190.0 * drop, 0.0, r - R) * (1.0 - drop);
		blot += exp(-abs(r - R) / (8.0 + 26.0 * drop)) * (1.0 - drop) * 0.7;
		ink = max(ink, blot * 0.95);
	}
	// 溅点
	vec2 g = p / 150.0;
	vec2 id = floor(g);
	float h = fract(sin(dot(id, vec2(41.3, 289.1))) * 43758.5);
	vec2 jit = vec2(fract(h * 13.7), fract(h * 57.1)) * 0.6 + 0.2;
	float speck = smoothstep(0.16 * fract(h * 91.0) + 0.02, 0.0, length(fract(g) - jit) - 0.02);
	ink = max(ink, speck * step(0.8, h) * smoothstep(0.0, 1.0, splash * 2.2 - h - r / 1500.0) * 0.85 * (1.0 - m));
	// 未干的墨气缓缓游走
	float mist = textureLod(grain, vec2(p.x / 3600.0 + clock * 0.008, p.y / 1700.0), 2.6).r;
	ink = max(ink, smoothstep(0.46, 0.85, mist) * 0.3 * bloom * smoothstep(0.5, 0.72, UV.y) * smoothstep(0.98, 0.8, UV.y));

	ink = clamp(ink * (0.86 + 0.3 * mid), 0.0, 1.0);
	vec3 col = mix(rice, black, ink);
	// 淡彩：红处化朱砂，其余只透一层极薄的本色
	float red = smoothstep(0.46, 0.68, (hue.r - max(hue.g, hue.b)) / max(hue.r, 0.05)) * smoothstep(0.1, 0.3, hue.r);
	col = mix(col, vec3(0.66, 0.11, 0.07) * (0.7 + 0.5 * mid), red * m * tint * wet * 0.7 * (painted ? 0.0 : smoothstep(0.86, 0.6, u.y)));
	if (!painted) col = mix(col, col * (0.72 + 0.75 * hue / max(dot(hue, vec3(0.33)), 0.06) * 0.36), m * tint * 0.55 * smoothstep(0.75, 0.35, u.y));
	// 原作自带的朱色，随 tint 透出
	if (painted) col = mix(col, hue, red * tint * wet);
	col *= 1.0 - 0.28 * smoothstep(0.55, 1.05, length((UV - 0.5) * vec2(1.0, 1.05)) * 1.3);
	COLOR = vec4(col, 1.0);
}
