shader_type canvas_item;
// 全场士卒、尘土、旗帜合为一批：INSTANCE_CUSTOM 为图集中的一格；透明度加二者为旗，随风起伏；另加 4 的倍数者为品阶甲色，见 crest.gdshaderinc。
#include "res://shaders/crest.gdshaderinc"
varying flat vec4 tone;
varying flat float look;
varying vec2 at;

void vertex() {
	vec2 u = UV;
	at = u;
	tone = COLOR;
	look = crest_look(tone);
	UV = INSTANCE_CUSTOM.xy + u * INSTANCE_CUSTOM.zw;
	if (tone.a > 1.5) {
		tone.a -= 2.0;
		VERTEX.y += sin(TIME * 6.5 - u.x * 5.5 + INSTANCE_CUSTOM.x * 9.0 + float(INSTANCE_ID)) * u.x * 0.045;
	}
}
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	COLOR = vec4(crest(c.rgb, look, at, 1.25), c.a) * tone;
}
