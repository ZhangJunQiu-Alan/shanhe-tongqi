shader_type canvas_item;
render_mode blend_premul_alpha, unshaded;
// 兵马烟火同图一批：INSTANCE_CUSTOM 为图中方位，正负号兼作标记
// x 负：原色，不换衣；y 负：叠亮；w 负：旗面随风
#include "res://shaders/crest.gdshaderinc"
varying flat vec4 area;
varying flat vec3 mode;
varying flat vec4 tone;
varying flat float look;
varying vec2 at;
void vertex() {
	area = abs(INSTANCE_CUSTOM);
	mode = vec3(lessThan(INSTANCE_CUSTOM.xyw, vec3(0.0)));
	tone = COLOR;
	look = crest_look(tone);
	at = UV;
	UV = area.xy + UV * area.zw;
}
void fragment() {
	vec2 uv = UV;
	if (mode.z > 0.5) {
		float far = smoothstep(0.06, 1.0, at.x);
		uv.y = clamp(uv.y + sin(at.x * 9.0 - TIME * 7.0 + tone.b * 40.0) * 0.035 * far * area.w, area.y, area.y + area.w);
	}
	vec4 c = texture(TEXTURE, uv);
	if (mode.x > 0.5) {
		c *= tone;
	} else {
		// 赤衣换作敌我之色，肤色与马色不动
		float top = max(max(c.r, max(c.g, c.b)), 0.01);
		float cloth = smoothstep(0.42, 0.58, (c.r - max(c.g, c.b)) / top) * (1.0 - smoothstep(0.08, 0.17, abs(c.g - c.b) / top));
		c.rgb = crest(c.rgb, look, at, 2.7);
		c.rgb = mix(c.rgb, tone.rgb * (c.r * 1.3 + 0.06), cloth) * 1.22;
		c.a *= tone.a;
	}
	c.a = min(c.a, 1.0);
	COLOR = vec4(c.rgb * c.a, mode.y > 0.5 ? 0.0 : c.a);
}
