shader_type canvas_item;
// 指引聚光：四周压暗，目标处留出柔边窗口
uniform vec4 hole; // 像素：x y w h
uniform vec2 screen;
uniform float dark = 0.0;
void fragment() {
	vec2 p = UV * screen;
	vec2 d = abs(p - hole.xy - hole.zw * 0.5) - hole.zw * 0.5;
	float k = smoothstep(0.0, 46.0, length(max(d, 0.0)));
	COLOR = vec4(0.03, 0.022, 0.016, dark * k);
}
