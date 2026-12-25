shader_type canvas_item;
// 画中的火：亮而偏橙之处随风窜动、明灭，其余不动；haze 为整幅的热浪
uniform float clock = 0.0;
uniform float heat = 1.0;
varying vec4 tint; // COLOR 进片元时已乘过贴图，淡入淡出须另取
void vertex() { tint = COLOR; }
float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fire(vec3 c) { return smoothstep(0.42, 0.8, c.r) * smoothstep(0.24, 0.5, c.r - c.b); }
void fragment() {
	vec4 base = texture(TEXTURE, UV);
	float near = max(fire(base.rgb), max(fire(texture(TEXTURE, UV + vec2(0.0, 0.018)).rgb), fire(texture(TEXTURE, UV + vec2(0.006, 0.006)).rgb)));
	vec2 push = vec2(noise(vec2(UV.x * 34.0, UV.y * 26.0 + clock * 3.2)) - 0.5, (noise(vec2(UV.x * 40.0 + 7.0, UV.y * 20.0 + clock * 4.0)) - 0.5) * 1.6);
	vec4 c = texture(TEXTURE, UV + push * 0.011 * near * heat);
	float f = fire(c.rgb);
	c.rgb *= 1.0 + f * heat * (noise(vec2(clock * 5.0 + UV.x * 9.0, UV.y * 7.0)) - 0.35) * 0.75;
	COLOR = c * tint;
}
