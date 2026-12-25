shader_type canvas_item;
render_mode blend_add;
// 引弓问天的光：星、天裂、冲击波。山云日月都是画，叠在其上。
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec2 size = vec2(1080.0, 2340.0);
uniform vec3 orb = vec3(0.92, 0.88, 0.74);
uniform float clock = 0.0;
uniform float pull = 0.0;
uniform float flash = 0.0;
uniform float ring = -1.0;   // 冲击波半径
uniform float stars = 0.0;
uniform float crack = 0.0;

float n(vec2 p) { return texture(grain, p).r; }

float jag(float y, float seed) { return (textureLod(grain, vec2(seed, y / 5200.0), 0.0).r - 0.5) * 620.0; }

float jagged(float y, float seed) { return (textureLod(grain, vec2(seed, y / 5200.0), 4.5).r - 0.5) * 620.0; }

void fragment() {
	vec2 p = UV * size;
	float w = size.x;
	float y = UV.y;
	vec2 c = vec2(w * 0.5, size.y * 0.21);
	vec2 v = p - c;
	float r = length(v);
	float a = atan(v.y, v.x) * 0.15915;
	vec3 glow = orb * 0.28 * pull * exp(-max(r - w * 0.3, 0.0) / (w * 0.2)) * smoothstep(w * 0.27, w * 0.34, r);
	// 星
	vec2 g = p / 54.0;
	vec2 id = floor(g);
	float h = fract(sin(dot(id, vec2(127.1, 311.7))) * 43758.5);
	float dot_ = smoothstep(0.16, 0.0, length(fract(g) - 0.5 - (vec2(h, fract(h * 7.3)) - 0.5) * 0.6));
	glow += vec3(1.0, 0.93, 0.78) * dot_ * step(0.86, h) * stars * (0.5 + 0.5 * sin(clock * (2.0 + h * 5.0) + h * 40.0)) * smoothstep(0.6, 0.15, y) * smoothstep(w * 0.32, w * 0.42, r);
	// 天裂
	if (crack > 0.0) {
		float zig = jag(p.y, 0.31);
		float d = abs(p.x - c.x - zig) / sqrt(1.0 + pow((jag(p.y + 3.0, 0.31) - jag(p.y - 3.0, 0.31)) / 6.0, 2.0));
		float fork = jag(p.y * 1.3, 0.83) * 0.8 + (p.y - c.y) * 0.42;
		d = min(d, (abs(p.x - c.x - fork) + 2.0) * 1.5 + step(p.y, c.y) * 4000.0);
		float len = smoothstep(crack * size.y, crack * size.y - 80.0, abs(p.y - c.y));
		glow += (vec3(1.0, 0.94, 0.8) * exp(-d / 7.0) * 2.4 + orb * exp(-abs(p.x - c.x - jagged(p.y, 0.31)) / 120.0) * 0.6) * len;
	}
	// 冲击波与放射光
	float ray = smoothstep(0.42, 0.78, n(vec2(a * 5.0, r / 4200.0 - clock * 0.25)));
	glow += orb * ray * flash * 0.7 * smoothstep(1500.0, 100.0, r);
	glow += orb * exp(-abs(r - ring) / 34.0) * step(0.0, ring) * 0.9 * smoothstep(1700.0, 500.0, ring);
	glow += vec3(1.0, 0.95, 0.84) * clamp(flash, 0.0, 1.0) * exp(-r / (260.0 + 700.0 * flash));
	COLOR = vec4(glow, 1.0);
}
