shader_type canvas_item;
// 物件脚下的地面：踏实的黄土、接地暗影，以及日光自左上来、投向右侧的影子。
// 画布比原图左宽 0.3、右宽 0.6、上高 0.1、下高 0.25。COLOR：r 为投影者的高（图宽之比），g 为黄土浓淡，b 为底座半深（图宽之比），a 为底座中心高（图高之比）。
#include "res://shaders/environs.gdshaderinc"
varying vec2 where;
varying flat vec4 kind;
const vec2 SUN = vec2(0.85, -0.12); // 每升高一分，影子在地上移开多少

void vertex() {
	where = world_of(VERTEX);
	kind = COLOR;
}

float cover(sampler2D t, vec2 uv, float lod) {
	vec2 e = smoothstep(vec2(-0.02), vec2(0.02), uv) * smoothstep(vec2(1.02), vec2(0.98), uv);
	return textureLod(t, clamp(uv, 0.0, 1.0), lod).a * e.x * e.y;
}

// 离底座中心多远：1 为底座边缘，介于菱形与椭圆之间
float reach(vec2 g, float deep) {
	return pow(pow(abs(g.x) / 0.5, 1.25) + pow(abs(g.y) / max(deep, 0.05), 1.25), 0.8);
}

void fragment() {
	vec2 uv = UV * vec2(1.9, 1.35) - vec2(0.3, 0.1);
	float tall = TEXTURE_PIXEL_SIZE.x / TEXTURE_PIXEL_SIZE.y;
	vec2 at = chart(where);
	vec4 r = texture(relief, at);
	float wet = texture(splat, at).b;
	float snow = smoothstep(0.3, 0.7, texture(trace, at).a);
	float n = grain(where), n2 = grain(where * 2.7 + 90.0);
	// 影：沿来光方向逐级上溯，看有没有东西挡着
	float shade = 0.0;
	for (int i = 1; i <= 9; i++) {
		float h = kind.r * float(i) / 9.0;
		vec2 q = uv - vec2(SUN.x * h, (SUN.y * h + h) / tall);
		vec2 from = vec2(uv.x - 0.5, (uv.y - kind.a) * tall) - SUN * h; // 挡光者立足之处须在底座之内
		shade = max(shade, smoothstep(1.12, 0.9, reach(from, kind.b)) * cover(TEXTURE, q, 1.5 + 2.5 * float(i) / 9.0) * (1.0 - 0.45 * float(i) / 9.0));
	}
	// 接地：离底座越近越暗
	vec2 g = vec2(uv.x - 0.5, (uv.y - kind.a) * tall);
	float d = reach(g, kind.b);
	float touch = smoothstep(1.22, 0.92, d) * step(0.01, kind.g);
	float dirt = smoothstep(1.5, 1.0, d + (n - 0.42) * 1.5 + (n2 - 0.42) * 0.5) * kind.g * (1.0 - smoothstep(0.22, 0.34, wet));
	vec3 g2 = texture(steppe, where / 860.0 + 0.37).rgb;
	vec3 soil = mix(vec3(lum(g2)), g2, 0.55) * vec3(1.12, 0.96, 0.76) * (0.8 + 0.5 * n);
	soil = mix(soil, vec3(0.72, 0.77, 0.84) * (0.7 + 0.7 * n), snow * 0.75);
	soil *= mix(vec3(1.0), r.rgb * 2.0, 0.45) * vec3(1.12, 1.1, 1.0);
	vec2 rim = smoothstep(vec2(0.0), vec2(0.06), UV) * smoothstep(vec2(1.0), vec2(0.94), UV);
	dirt *= rim.x * rim.y;
	touch *= rim.x * rim.y;
	float dark = 1.0 - (1.0 - 0.6 * shade) * (1.0 - 0.34 * touch);
	vec3 night = mix(vec3(0.05, 0.07, 0.03), vec3(0.1, 0.14, 0.24), snow);
	float a = dirt * 0.92 * (1.0 - dark);
	float all = a + dark;
	COLOR = vec4((soil * a + night * dark) / max(all, 0.001), all);
}
