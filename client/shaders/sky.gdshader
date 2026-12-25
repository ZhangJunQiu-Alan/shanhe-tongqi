shader_type canvas_item;
render_mode blend_premul_alpha, unshaded;
// 天光：云影缓缓掠过山川，画面上方略淡略冷，如在高处远望。
uniform sampler2D cloud : filter_linear, repeat_enable;
uniform vec2 cam;
uniform vec2 view = vec2(1080.0, 1920.0);
uniform float zoom = 1.0;

void fragment() {
	vec2 p = (UV - 0.5) * view / zoom + cam + vec2(TIME * 16.0, TIME * 7.0);
	float shade = smoothstep(0.5, 0.74, texture(cloud, p / 5200.0).r + (texture(cloud, p / 1900.0).g - 0.5) * 0.22) * 0.2;
	float haze = smoothstep(0.5, 0.0, UV.y) * mix(0.3, 0.2, smoothstep(0.55, 1.1, zoom));
	COLOR = vec4(vec3(0.03, 0.05, 0.09) * shade * (1.0 - haze) + vec3(0.74, 0.82, 0.88) * haze, shade + haze - shade * haze);
}
