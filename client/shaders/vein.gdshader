shader_type canvas_item;
// 研习之树的铜渠：两唇一槽。通晓后金水长流，将启者只微微泛光。
uniform float state = 0.0; // 0 未通，1 前置已成，2 已通
uniform float fill = 1.0; // 金水漫到何处
uniform float len = 300.0;
void fragment() {
	float x = UV.x * len;
	float v = (UV.y - 0.5) * 2.0;
	float a = abs(v);
	float on = step(0.5, state);
	float flood = step(1.5, state) * (1.0 - smoothstep(fill - 14.0 / len, fill, UV.x));
	// 铜唇：上亮下暗，带锤痕
	float hammer = 0.5 + 0.5 * sin(x * 0.21 + sin(x * 0.067) * 2.0);
	vec3 lip = mix(vec3(0.27, 0.215, 0.155), vec3(0.56, 0.41, 0.22), on) * (0.78 + 0.16 * hammer - 0.34 * v);
	vec3 bed = mix(vec3(0.07, 0.052, 0.038), vec3(0.2, 0.115, 0.04), on);
	float run = pow(0.5 + 0.5 * sin(x * 0.045 - TIME * 3.6), 5.0);
	bed += vec3(0.62, 0.34, 0.1) * run * on * 0.75 * (1.0 - a);
	float wave = 0.5 + 0.5 * sin(x * 0.07 - TIME * 5.0 + sin(x * 0.031 - TIME * 2.1) * 2.0);
	vec3 gold = mix(vec3(0.86, 0.52, 0.14), vec3(1.0, 0.9, 0.58), wave) * (1.12 - 0.5 * a);
	bed = mix(bed, gold, flood);
	// 漫流的前锋最亮
	bed += vec3(1.0, 0.85, 0.5) * flood * step(fill, 0.999) * smoothstep(fill - 60.0 / len, fill, UV.x);
	vec3 c = mix(bed, lip, smoothstep(0.42, 0.54, a));
	COLOR = vec4(c, 1.0 - smoothstep(0.9, 1.0, a));
}
