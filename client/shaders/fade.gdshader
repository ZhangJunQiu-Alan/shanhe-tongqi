shader_type canvas_item;
// 未启之图：去色压暗
uniform float grey = 0.85;
uniform float light = 0.5;
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	c.rgb = mix(c.rgb, vec3(dot(c.rgb, vec3(0.3, 0.59, 0.11))) * vec3(1.05, 0.97, 0.87), grey) * light;
	COLOR = c;
}
