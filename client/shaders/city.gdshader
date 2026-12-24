shader_type canvas_item;
// 城池三种年景按建筑等级分区混合；mask.r 为旧貌、mask.g 为新貌，t 推进落成过程
uniform sampler2D low : filter_linear;
uniform sampler2D high : filter_linear;
uniform sampler2D mask : filter_linear;
uniform float t = 1.0;
void fragment() {
	vec2 m = texture(mask, UV).rg;
	float v = mix(m.r, m.g, t);
	vec3 mid = texture(TEXTURE, UV).rgb;
	vec3 c = v < 0.5 ? mix(texture(low, UV).rgb, mid, smoothstep(0.12, 0.38, v)) : mix(mid, texture(high, UV).rgb, smoothstep(0.62, 0.88, v));
	COLOR = vec4(c, 1.0);
}
