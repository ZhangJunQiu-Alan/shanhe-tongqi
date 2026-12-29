shader_type canvas_item;
// 活动外观的主城：mask.r 为瀑布与池水，水纹顺势下泻；mask.g 为花树，随风轻摆、花影开合。
#include "res://shaders/environs.gdshaderinc"
uniform float brow = 0.6; // 底座左右两角的高度
uniform vec2 spot; // 此城的世界坐标
uniform sampler2D mask : filter_linear, repeat_disable, hint_default_black;

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

varying vec3 under;
void vertex() {
	under = floor_tone(spot);
}

void fragment() {
	vec4 m = texture(mask, UV);
	vec2 sway = vec2(sin(TIME * 1.5 + UV.y * 16.0 + UV.x * 9.0), cos(TIME * 1.1 + UV.x * 21.0)) * 0.0035 * m.g;
	vec4 c = texture(TEXTURE, UV + sway);
	float a = c.a;
	// 竖长的水丝快落，宽缓的水头慢涌
	float thread = noise(vec2(UV.x * 90.0, UV.y * 13.0 - TIME * 4.2));
	float surge = noise(vec2(UV.x * 24.0, UV.y * 6.0 - TIME * 1.9));
	vec3 water = mix(c.rgb, vec3(0.9, 0.97, 1.0), smoothstep(0.52, 0.95, thread * 0.6 + surge * 0.55) * 0.75);
	water += (surge - 0.5) * 0.12;
	// 池面平缓，只有横向的细碎波光
	float ripple = noise(vec2(UV.x * 26.0 + sin(TIME * 0.7) * 0.6, UV.y * 95.0 - TIME * 1.1));
	vec3 pool = c.rgb + smoothstep(0.62, 0.95, ripple) * vec3(0.2, 0.24, 0.24) - 0.03;
	water = mix(water, pool, smoothstep(0.71, 0.76, UV.y));
	c.rgb = mix(c.rgb, water, m.r);
	// 花影自一处荡向另一处，像一阵阵开过去
	float bloom = 0.5 + 0.5 * sin(TIME * 0.9 - (UV.x + UV.y * 0.6) * 9.0 + noise(UV * 14.0) * 3.0);
	c.rgb *= 1.0 + m.g * (bloom * 0.34 - 0.06);
	c.rgb += m.g * bloom * vec3(0.07, 0.015, 0.04);
	float low = 0.0;
	float tall = TEXTURE_PIXEL_SIZE.x / TEXTURE_PIXEL_SIZE.y;
	if (UV.y > brow - 0.04) {
		float d = brink(TEXTURE, UV, tall, 0.06);
		low = 1.0 - d;
		a *= smoothstep(0.0, 0.3, d + (grain(spot + UV * 260.0) - 0.42) * 1.1);
	}
	COLOR = settle(vec4(c.rgb, a), spot, under, low);
}
