shader_type canvas_item;
// 战法特写，一遍画完：朱地金日、武将剪影 → 刀光斜劈，揭出真容 → 画面沿刀口裂开。
uniform sampler2D hero : filter_linear_mipmap;
uniform sampler2D mask : filter_linear_mipmap;
uniform sampler2D army : filter_linear_mipmap;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec2 size = vec2(1080.0, 2340.0);
uniform vec4 box = vec4(0.0, 500.0, 1080.0, 1620.0); // 立绘位置与大小
uniform vec3 key = vec3(0.62, 0.09, 0.05);
uniform vec3 sun = vec3(0.95, 0.74, 0.42);
uniform float side = 1.0;   // 1 我方，-1 敌方
uniform float slam = 1.0;   // 0→1 剪影撞入
uniform float wipe = 0.0;   // 0→1 刀光扫过
uniform float split = 0.0;  // 0→1 裂开
uniform float band = 4000.0; // 斜幅半高；极大即全屏
uniform float knife = 0.36; // 刀口落在立绘的高度
uniform float clock = 0.0;
uniform float push = 0.0;   // 0→1 镜头缓推
uniform float pillar = 0.0; // 题字所在竖列，0 为无

float cover(vec2 p, float grow) {
	vec2 c = vec2(box.x + box.z * 0.5, box.y + box.w);
	vec2 u = ((p - c) / grow + c - box.xy) / box.zw;
	if (u.x < 0.0 || u.x > 1.0 || u.y < 0.0 || u.y > 1.0) return 0.0;
	return smoothstep(0.35, 0.65, textureLod(mask, u, 0.0).r) * smoothstep(0.0, 0.03, u.x) * smoothstep(0.0, 0.03, 1.0 - u.x);
}

void fragment() {
	vec2 p = UV * size;
	vec2 d = normalize(vec2(1.0, -0.42 * side));
	vec2 n = vec2(-d.y, d.x);
	vec2 mid = vec2(size.x * 0.5, box.y + box.w * knife);
	float line = dot(p - mid, n);
	float rough = texture(grain, vec2(dot(p, d) / 900.0, line / 5000.0)).r - 0.5;
	// 裂开：两半沿刀口错开，中间露出战场
	float s = line >= 0.0 ? 1.0 : -1.0;
	float gap = split * split * size.y * 0.75;
	float open = abs(line) - gap - rough * 26.0 * step(0.001, split);
	p -= n * s * gap + d * s * split * 420.0;
	line = dot(p - mid, n);

	// 刀光所到之处
	float along = dot(p - mid, d);
	float front = mix(-1600.0, 1600.0, wipe) + line * 0.35;
	float shown = wipe >= 1.0 ? 1.0 : smoothstep(0.0, 14.0, front - along + rough * 90.0);

	// 朱地：自胸口迸出的墨线与一轮金日
	vec2 focus = vec2(box.x + box.z * 0.5, box.y + box.w * 0.27);
	vec2 v = p - focus;
	float r = length(v);
	float a = atan(v.y, v.x);
	float ray = texture(grain, vec2(a * 0.95493, floor(clock * 14.0) * 0.137)).r;
	ray = smoothstep(0.56, 0.7, ray) * smoothstep(380.0, 1100.0, r);
	float paper = texture(grain, p / 900.0).r;
	vec3 flat_ = key * (0.72 + 0.55 * paper) * mix(1.25, 0.5, smoothstep(200.0, 1500.0, r));
	float brush = texture(grain, vec2(a * 0.6366, r / 1500.0)).r - 0.5;
	float disc = 1.0 - smoothstep(0.0, 16.0, r - 400.0 * (0.6 + 0.4 * slam) - brush * 34.0);
	flat_ = mix(flat_, sun * (0.82 + 0.3 * paper), disc);
	flat_ = mix(flat_, vec3(0.035, 0.022, 0.016), ray * 0.88);

	// 揭开之后：暗场、余烬色的烟
	float smoke = texture(grain, p / 1500.0 + vec2(clock * 0.12 * side, clock * 0.05)).r;
	vec3 dark = mix(vec3(0.03, 0.022, 0.018), key * 0.7, smoothstep(0.35, 0.95, smoke) * 0.6);
	dark += key * 1.1 * exp(-r / 420.0) + sun * 0.5 * (1.0 - smoothstep(0.0, 60.0, abs(r - 400.0 - brush * 34.0))) * 0.22;
	dark = mix(dark, vec3(0.02, 0.014, 0.01), ray * 0.6);

	// 人物：剪影边缘受日光勾勒；真容提亮并带一道轮廓光
	float grow = mix(1.5, 1.0, slam) + push * 0.07;
	float m = cover(p, grow);
	vec2 lamp = normalize(vec2(-side, -0.7));
	float rim = clamp(m - cover(p - lamp * 9.0, grow), 0.0, 1.0);
	float edge = clamp(m - cover(p + lamp * 9.0, grow), 0.0, 1.0);
	vec2 u = ((p - vec2(box.x + box.z * 0.5, box.y + box.w)) / grow + vec2(box.z * 0.5, box.w)) / box.zw;
	vec3 skin = textureLod(hero, clamp(u, 0.0, 1.0), 0.0).rgb;
	skin = pow(skin, vec3(0.78)) * 1.32;
	skin = mix(vec3(0.025, 0.016, 0.012), skin, smoothstep(0.0, 0.05, u.x) * smoothstep(0.0, 0.05, 1.0 - u.x));
	vec3 lit = skin + (sun * 0.9 * edge + key * 0.8 * rim) * (1.0 - smoothstep(0.55, 0.85, u.y));
	vec3 shade = vec3(0.03, 0.018, 0.013) + sun * edge * 0.55;

	vec3 before = flat_;
	// 撞入时的残影
	if (slam < 1.0) {
		for (int i = 1; i < 4; i++) {
			float g = cover(p - vec2(-side * float(i) * 150.0 * (1.0 - slam), 0.0), grow);
			before = mix(before, key * 0.22, g * (0.5 - 0.12 * float(i)));
		}
	}
	before = mix(before, shade, m);
	vec3 after = mix(dark, lit, m);
	vec3 col = mix(before, after, shown);

	// 题字身后一笔浓墨
	if (pillar > 0.0) {
		float ink = 1.0 - smoothstep(70.0, 190.0, abs(p.x - pillar) + (texture(grain, vec2(p.x / 260.0, p.y / 3200.0)).r - 0.5) * 220.0);
		ink *= smoothstep(0.17, 0.27, UV.y) * (1.0 - smoothstep(0.66, 0.78, UV.y));
		col = mix(col, vec3(0.025, 0.016, 0.012), ink * 0.72 * shown);
	}

	// 阵前军士的黑影，两层错行
	for (int i = 0; i < 2; i++) {
		float h = 230.0 + 90.0 * float(i);
		float top = size.y - h * (1.5 - 0.62 * float(i));
		float w = h * 1.12;
		float x = p.x + side * clock * (90.0 + 130.0 * float(i)) + float(i) * w * 0.5 + 4000.0;
		float hop = abs(sin(clock * 11.0 + floor(x / w) * 1.7)) * 12.0;
		vec2 q = vec2(fract(x / w), (p.y - top + hop) / h);
		float solid = q.y > 1.0 ? 1.0 : (q.y > 0.0 ? textureLod(army, q, 0.0).a : 0.0);
		vec3 tone = mix(mix(key * 0.3, key * 0.16, shown), vec3(0.02, 0.014, 0.01), float(i));
		col = mix(col, tone, solid);
	}
	col = mix(col, vec3(0.02, 0.014, 0.01), smoothstep(size.y - 230.0, size.y - 90.0, p.y));
	col *= 1.0 - 0.5 * smoothstep(0.55, 1.0, length((UV - 0.5) * vec2(1.0, 1.05)) * 1.35);

	// 刀光本身：白热的芯，外裹金色
	float blade = (front - along) / 1.0;
	float on = step(0.001, wipe) * (1.0 - step(1.0, wipe));
	col += on * (vec3(1.0, 0.95, 0.85) * exp(-abs(blade) / 16.0) * 1.6 + sun * exp(-abs(blade) / 70.0) * 0.7);

	// 刀口与幅边
	float alpha = split > 0.0 ? smoothstep(0.0, 5.0, open) : 1.0;
	col += sun * exp(-max(open, 0.0) / 16.0) * step(0.001, split) * 1.2;
	float strip = band - abs(line) + rough * 60.0;
	alpha *= smoothstep(0.0, 10.0, strip);
	col = mix(vec3(0.02, 0.014, 0.01), col, smoothstep(10.0, 34.0, strip));
	COLOR = vec4(col, alpha);
}
