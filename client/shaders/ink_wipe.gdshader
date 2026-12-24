shader_type canvas_item;
// 墨迹转场：progress 0→1 墨自左铺满，1→2 向右褪尽
uniform float progress = 0.0;
uniform sampler2D grain : repeat_enable;
void fragment() {
	float n = texture(grain, vec2(UV.x * 0.35, UV.y * 2.4)).r * 0.45 + texture(grain, UV * vec2(1.2, 5.0)).r * 0.18;
	float x = UV.x + n;
	float a = progress <= 1.0 ? 1.0 - smoothstep(progress * 1.75 - 0.12, progress * 1.75, x) : smoothstep((progress - 1.0) * 1.75 - 0.12, (progress - 1.0) * 1.75, x);
	COLOR = vec4(0.045, 0.034, 0.026, a);
}
