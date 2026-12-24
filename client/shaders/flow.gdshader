shader_type canvas_item;
// 绝品卡面流光
uniform float strength = 0.5;
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float d = fract((UV.x + UV.y * 0.55) * 0.6 - TIME * 0.22);
	float band = smoothstep(0.42, 0.5, d) * (1.0 - smoothstep(0.5, 0.58, d));
	COLOR = vec4(c.rgb + vec3(1.0, 0.82, 0.5) * band * strength * (0.35 + dot(c.rgb, vec3(0.33))), c.a) ;
}
