// 物件与舆图同处一片天光之下：世界坐标、当地明暗底色与地面反光，供画件、地影共用。
uniform sampler2D splat : filter_linear, repeat_disable;
uniform sampler2D relief : filter_linear, repeat_disable;
uniform sampler2D trace : filter_linear, repeat_disable;
uniform sampler2D meadow : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D steppe : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 eye = vec3(0.0, 0.0, 1.0); // 作画时的镜头：世界坐标与缩放
uniform vec2 half_view = vec2(540.0, 960.0);
const vec2 SPAN = vec2(22489.85, 19850.0);
const float PAD = 1600.0;

float lum(vec3 c) { return dot(c, vec3(0.33, 0.45, 0.22)); }
vec2 world_of(vec2 v) { return (v - half_view) / eye.z + eye.xy; }
vec2 chart(vec2 p) { return (p + PAD) / SPAN; }
float grain(vec2 p) { return lum(texture(rock, p / 420.0).rgb); }

// 脚下大致是什么颜色：草、荒草、岩、雪按当地分布相混，取其均色
vec3 floor_tone(vec2 p) {
	vec2 at = chart(p);
	vec4 s = textureLod(splat, at, 0.0);
	vec4 r = textureLod(relief, at, 0.0);
	vec3 c = mix(textureLod(meadow, p / 940.0, 7.0).rgb, textureLod(steppe, p / 860.0, 7.0).rgb, r.a * 0.5);
	c = mix(c, vec3(0.42, 0.4, 0.36), s.g);
	return mix(c, vec3(0.8, 0.86, 0.94), smoothstep(0.3, 0.7, textureLod(trace, at, 0.0).a) * 0.8);
}

// 入画：随当地明暗与州色，近地处受地面反光与接地暗影；cut 为画件底缘没入尘土的程度
vec4 settle(vec4 c, vec2 p, vec3 under, float low) {
	vec3 r = texture(relief, chart(p)).rgb;
	c.rgb *= mix(vec3(1.0), r * 2.0, 0.42) * vec3(1.08, 1.06, 1.01);
	vec3 bounce = under / max(lum(under), 0.05);
	c.rgb = mix(c.rgb, c.rgb * bounce, 0.1 + 0.3 * low);
	c.rgb *= 1.0 - 0.2 * low;
	return c;
}

// 自此处往下多远便到轮廓之外（以图宽计，至多 most）；1 为尚远
float brink(sampler2D t, vec2 uv, float tall, float most) {
	for (int i = 1; i <= 7; i++) {
		float d = float(i) / 7.0;
		vec2 q = uv + vec2(0.0, d * most / tall);
		if (q.y > 1.0 || textureLod(t, q, 1.0).a < 0.5) {
			return d - 1.0 / 7.0;
		}
	}
	return 1.0;
}
