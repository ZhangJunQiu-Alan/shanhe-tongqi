shader_type canvas_item;
// 舆图上的城寨、资源与野怪。COLOR：r 1 为建筑、0.5 为活物、0 为已死的压暗；g 为底座左右两角的高度（图高之比）。
#include "res://shaders/environs.gdshaderinc"
varying vec2 where;
varying vec3 under;
varying flat vec4 kind;

void vertex() {
	where = world_of(VERTEX);
	under = floor_tone(where);
	kind = COLOR;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float tall = TEXTURE_PIXEL_SIZE.x / TEXTURE_PIXEL_SIZE.y;
	float low = 0.0;
	if (kind.r > 0.75 && UV.y > kind.g - 0.04) {
		float d = brink(TEXTURE, UV, tall, 0.075);
		float n = grain(where);
		low = 1.0 - d;
		c.a *= smoothstep(0.0, 0.3, d + (n - 0.42) * 1.1);
	}
	c = settle(c, where, under, low);
	if (kind.r < 0.25) {
		c.rgb *= vec3(0.46, 0.44, 0.42);
	}
	COLOR = c;
}
