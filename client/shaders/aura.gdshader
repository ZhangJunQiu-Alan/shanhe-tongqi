shader_type canvas_item;
render_mode unshaded;
// 护城与迁城诸象同图一批：UV 的整数部分作标记，y 为画法，x 为各城错开的相位（或进度）。
// 0 照图；1 穹顶近半；2 穹顶远半与地上金圈；3 流金；4 涟漪；5 旌旗随风；6 风痕；7 满幅烟岚
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec4 flag = vec4(0.0);  // 旌旗在图中的方位
varying flat vec2 mark;
varying vec4 tone;
const vec3 GOLD = vec3(0.96, 0.78, 0.4);
const vec3 PALE = vec3(0.87, 0.93, 0.9);

void vertex() {
	mark = floor(UV);
	tone = COLOR;
}

vec4 over(vec4 a, vec4 b) {
	float k = a.a + b.a * (1.0 - a.a);
	return vec4((a.rgb * a.a + b.rgb * b.a * (1.0 - a.a)) / max(k, 0.001), k);
}

// 云带绕城缓转：经纬换算到带子上
vec4 band(sampler2D t, float lon, float h) {
	vec2 q = vec2(lon / 3.14159 + TIME * 0.022 + mark.x * 0.137, 1.0 - h / 0.86);
	vec4 c = textureGrad(t, vec2(fract(q.x), clamp(q.y, 0.01, 0.99) / 3.0), dFdx(q) * vec2(1.0, 0.333), dFdy(q) * vec2(1.0, 0.333));
	c.a *= step(0.01, q.y) * step(q.y, 0.99);
	return c;
}

void fragment() {
	vec2 f = UV - mark;
	vec2 l = (f - 0.02) / 0.96;
	float s = tone.a;
	if (mark.y == 0.0) {
		COLOR = texture(TEXTURE, f) * tone;
	} else if (mark.y == 5.0) {
		vec2 u = (f - flag.xy) / flag.zw;
		// 只动旗面，旗杆不动
		float cloth = smoothstep(0.16, 0.3, u.y) * smoothstep(0.8, 0.7, u.y);
		float w = sin(u.y * 9.0 - TIME * 3.4 + mark.x * 1.7) * cloth;
		vec4 c = texture(TEXTURE, f + vec2(w * 0.05 * flag.z, 0.0));
		COLOR = vec4(min(c.rgb * tone.rgb * (1.25 + w * 0.2), 1.0), c.a * s);
	} else if (mark.y == 1.0 || mark.y == 2.0) {
		bool near = mark.y == 1.0;
		vec2 p = vec2((l.x * 2.0 - 1.0) * 1.12, mix(1.12, -0.62, l.y));
		float n = texture(grain, p * 0.21 + vec2(TIME * 0.012 + mark.x * 0.31, mark.x * 0.17)).r;
		float r = length(p) + (n - 0.5) * 0.05;
		float z = sqrt(max(1.0 - r * r, 0.0)) * (near ? 1.0 : -1.0);
		float h = p.y * 0.866 + z * 0.5;
		float d = z * 0.866 - p.y * 0.5;
		vec4 o = vec4(0.0);
		vec3 mist = mix(PALE, tone.rgb, 0.2);
		vec3 line = mix(GOLD, tone.rgb * 1.3, 0.2);
		if (r < 1.0 && h > 0.0) {
			float rim = pow(1.0 - abs(z), 2.4);
			vec4 c = band(TEXTURE, atan(p.x, d), h);
			float edge = smoothstep(0.0, 0.03, 1.0 - r) * smoothstep(0.0, 0.05, h);
			if (near) {
				// 城门与名牌之前让开；不勾边，免得像个琉璃罩
				float gate = smoothstep(0.42, 0.7, abs(p.x) + max(p.y + 0.12, 0.0) * 0.8) * smoothstep(-0.3, -0.22, p.y + 0.6 * max(abs(p.x) - 0.72, 0.0));
				c.a *= mix(0.0, 0.3, gate) * edge; // 近处的云气只留一层薄影，城貌要看得清
				o = vec4(mist, clamp(rim * rim * (1.5 * n - 0.32) + exp(-h * 7.0) * 0.3 * n, 0.0, 0.6) * edge * gate);
			} else {
				c.rgb *= 0.9;
				c.a *= 0.8 * edge;
			}
			o = over(c, o);
		}
		if (!near) {
			float g = length(vec2(p.x, p.y * 2.0));
			float ink = smoothstep(0.3, 0.55, texture(grain, vec2(atan(p.y * 2.0, p.x) * 0.48 + TIME * 0.01, mark.x * 0.27)).r);
			float ring = smoothstep(0.035, 0.012, abs(g - 0.99)) * (0.35 + 0.65 * ink) + smoothstep(0.014, 0.004, abs(g - 0.91)) * 0.6;
			vec4 floor_ = vec4(mist, smoothstep(1.0, 0.8, g) * (0.12 + 0.2 * smoothstep(0.55, 0.98, g)));
			o = over(o, over(vec4(line, ring * 0.9), floor_));
		}
		// 将尽之时云气一处处破散；受撞则一亮
		float worn = min(s, 1.0);
		o.a *= smoothstep(-0.12, 0.12, worn * 1.1 - 0.05 - n * (1.0 - worn) * 1.9) * mix(0.55, 1.0, worn);
		o.rgb = mix(o.rgb, line * 1.15, clamp((s - 1.0) * 0.75, 0.0, 0.55));
		o.a = min(o.a * max(s, 1.0), 1.0);
		COLOR = o;
	} else if (mark.y == 3.0) {
		// 田庄流金：几点谷屑自垄间浮起
		vec2 p = l * 2.0 - 1.0;
		float a = exp(-dot(p * vec2(1.0, 2.0) - vec2(0.0, 0.9), p * vec2(1.0, 2.0) - vec2(0.0, 0.9)) * 2.4) * (0.3 + 0.08 * sin(TIME * 1.3 + mark.x));
		for (int i = 0; i < 7; i++) {
			float k = float(i) * 7.31 + mark.x * 3.7;
			float t = fract(TIME * (0.13 + 0.05 * fract(k * 0.37)) + fract(k * 0.618));
			vec2 q = vec2((fract(k * 0.419) - 0.5) * 1.4 + sin(TIME + k) * 0.06, 0.62 - t * 1.25);
			a += (smoothstep(0.055, 0.025, length(p - q)) + 0.4 * smoothstep(0.17, 0.0, length(p - q))) * sin(t * 3.1416) * (0.65 + 0.35 * sin(TIME * 5.0 + k));
		}
		COLOR = vec4(mix(GOLD, vec3(1.0, 0.95, 0.72), 0.4), min(a, 1.0) * s);
	} else if (mark.y == 4.0) {
		vec2 p = l * 2.0 - 1.0;
		float t = mark.x / 63.0, r = length(p);
		float n = texture(grain, vec2(atan(p.y, p.x) * 0.48, 0.3 + t * 0.2)).r;
		float a = 0.0;
		for (int i = 0; i < 2; i++) {
			float at = t * 1.15 - float(i) * 0.17;
			a += smoothstep(0.055 * n + 0.012, 0.0, abs(r - at + (n - 0.5) * 0.08)) * step(0.0, at) * smoothstep(0.38, 0.6, n) * (1.0 - float(i) * 0.4);
		}
		COLOR = vec4(mix(GOLD, vec3(1.0, 0.97, 0.85), 0.35) * tone.rgb, min(a * 1.3, 1.0) * (1.0 - t * t) * s * smoothstep(1.0, 0.85, r));
	} else if (mark.y == 6.0) {
		float v = 1.0 - abs(l.y * 2.0 - 1.0);
		COLOR = vec4(tone.rgb, s * l.x * l.x * v * v * smoothstep(1.0, 0.9, l.x));
	} else {
		float n = texture(grain, l * vec2(0.5, 0.9) + vec2(TIME * 0.05, mark.x * 0.1)).r;
		COLOR = vec4(mix(mix(vec3(0.72, 0.82, 0.82), vec3(0.93, 0.9, 0.79), l.y), vec3(0.96, 0.95, 0.89), smoothstep(0.2, 0.85, n) * 0.75), smoothstep(-0.2, 0.2, s * 1.4 - 0.2 - n * (1.0 - s)));
	}
}
