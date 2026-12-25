shader_type canvas_item;
// 泥金重彩：画里只有青绿敷色与金线两样，这里按品第换色，鬃毛随风，流光过体，终化云气。
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec3 deep : source_color = vec3(0.02, 0.25, 0.27);
uniform vec3 pale : source_color = vec3(0.16, 0.66, 0.6);
uniform vec3 line : source_color = vec3(1.0, 0.82, 0.34);
uniform float clock = 0.0;
uniform float sway = 0.0;                 // 鬃毛摆幅
uniform vec2 core = vec2(0.5, 0.78);      // 不动之处（吻部）
uniform vec2 nod = vec2(0.0);             // 吻部前探，与鬃角错动
uniform float melt = 0.0;                 // 0→1 化作云气
uniform float gleam = 0.0;                // 眼中神光
uniform float sweep = -1.0;               // 流光所至
uniform float root = 0.0;                 // 山脚没入云气
uniform float haze = 0.0;                 // 远则淡入天色
uniform vec3 air : source_color = vec3(0.95, 0.75, 0.32);
varying vec4 tone;

void vertex() { tone = COLOR; }

void fragment() {
	vec2 uv = UV;
	float far = 0.0;
	uv -= nod * exp(-dot(UV - core, UV - core) * 7.0);
	if (sway > 0.0) {
		vec2 d = uv - core;
		far = smoothstep(0.16, 0.75, length(d * vec2(1.0, 0.8)));
		float w = sin(clock * 2.6 - length(d) * 15.0 + d.x * 5.0) + 0.55 * sin(clock * 4.1 + d.x * 19.0 - d.y * 9.0);
		uv += vec2(w, 0.45 * cos(clock * 2.2 + d.x * 12.0)) * sway * far;
	}
	vec4 c;
	float mist = 0.0;
	if (melt > 0.0) {
		// 向上拖曳成烟：逐点拖长不一，先发梢后眉目
		float m = texture(grain, UV * vec2(0.9, 0.35) + vec2(0.0, clock * 0.04)).r;
		float f = texture(grain, UV * vec2(3.2, 0.5) + vec2(0.0, clock * 0.09)).r;
		float pull = melt * melt * (0.12 + 0.6 * f);
		uv.x += (m - 0.5) * 0.16 * melt * melt;
		float dust = fract(sin(dot(floor(FRAGCOORD.xy), vec2(12.99, 78.23))) * 43758.5);
		vec4 sum = vec4(0.0);
		for (int i = 0; i < 10; i++) {
			float k = (float(i) + dust) / 10.0;
			vec4 t = texture(TEXTURE, uv + vec2(0.0, k * pull));
			sum += vec4(t.rgb * t.a, t.a) * (1.3 - k);
		}
		c = vec4(sum.rgb / max(sum.a, 0.001), sum.a / 8.0);
		mist = clamp(melt * 1.9 - m * 0.75 - 0.35 * UV.y, 0.0, 1.0);
	} else {
		c = texture(TEXTURE, uv);
	}
	float gold = smoothstep(0.02, 0.28, c.r - c.b);
	float lum = dot(c.rgb, vec3(0.3, 0.55, 0.15));
	vec3 fill = mix(deep, pale, smoothstep(0.12, 0.72, lum));
	vec3 gilt = line * mix(0.5, 1.02, smoothstep(0.3, 0.98, lum));
	float shine = exp(-pow((UV.x + UV.y * 0.35 - sweep) * 7.0, 2.0));
	gilt += line * shine * 0.7;
	fill += pale * shine * 0.3;
	vec3 o = mix(fill, gilt, gold);
	if (gleam > 0.0) {
		vec2 e = (UV - vec2(0.5, 0.615)) * vec2(1.0, 1.5);
		e.x = abs(e.x) - 0.125;
		o += line * gleam * gold * exp(-dot(e, e) * 520.0) * 0.9;
	}
	float foot = root * smoothstep(0.5, 0.95, UV.y);
	o = mix(o * tone.rgb, air, clamp(haze + foot * 0.6, 0.0, 1.0));
	o = mix(o, mix(line, vec3(1.0), 0.45), mist * 0.75);
	COLOR = vec4(o, c.a * tone.a * (1.0 - mist) * (1.0 - foot));
}
