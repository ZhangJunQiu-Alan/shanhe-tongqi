// 小卒甲色随品阶：甲片处素铁换作玄漆、亮钢或鎏金，衣色、肤色不动，不添贴图也不添绘制。
// look：0 素甲；1 玄甲、2 亮钢（五至七阶两支）；3 玄甲鎏金、4 银甲鎏金（八阶两支）；骑兵另加 4，坐骑换乌骓、白马，马头朝左的再加 4。
// 由 Crest.mark() 记进实例颜色的透明度：透明度 + 4 × look。
float crest_look(inout vec4 tone) {
	float k = floor(tone.a / 4.0 + 0.001);
	tone.a -= k * 4.0;
	return k;
}
// gain：原图甲色深浅不一，图上小卒偏暗，须多提些
vec3 crest(vec3 c, float look, vec2 at, float gain) {
	if (look < 0.5) {
		return c;
	}
	float rider = step(4.5, look);
	float head = step(8.5, look) * -2.0 + 1.0; // 马头所向
	look = mod(look - 1.0, 4.0) + 1.0;
	float top = step(2.5, look);
	float b = step(1.5, look - top * 2.0);
	float r = max(c.r, 0.01);
	float l = dot(c, vec3(0.4, 0.45, 0.15));
	// 甲：近灰或微黄绿；刃口亮处与蓝衣赤衣不算
	float mail = smoothstep(0.74, 0.86, c.g / r) * (1.0 - smoothstep(0.03, 0.14, c.b - c.r)) * (1.0 - smoothstep(0.62, 0.78, l));
	float t = clamp(l * gain, 0.0, 1.0);
	vec3 dark = mix(vec3(0.035, 0.04, 0.065), vec3(0.4, 0.45, 0.56), t * t);
	vec3 pale = mix(vec3(0.1, 0.115, 0.15), vec3(0.84, 0.89, 0.95), pow(t, 0.85));
	vec3 gold = mix(vec3(0.24, 0.13, 0.04), vec3(0.98, 0.76, 0.38), t);
	vec3 m = mix(dark, pale, b);
	m = mix(m, gold, top * smoothstep(mix(0.3, 0.27, b), mix(0.72, 0.6, b), t) * 0.9);
	c = mix(c, m, mail);
	// 马身在下半，马头马尾在两侧稍高处：栗色换毛色
	float down = at.y + 0.24 * smoothstep(0.03, 0.14, (at.x - 0.5) * head) + 0.1 * smoothstep(0.52, 0.6, c.g / r);
	float coat = rider * smoothstep(0.4, 0.5, down) * smoothstep(0.24, 0.36, (r - c.b) / r) * smoothstep(0.21, 0.31, c.g / r) * (1.0 - mail);
	return mix(c, mix(vec3(l * 0.5, l * 0.47, l * 0.52), vec3(0.2, 0.19, 0.19) + l * vec3(1.15, 1.13, 1.1), b), coat * 0.92);
}
