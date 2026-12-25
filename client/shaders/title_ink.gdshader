shader_type canvas_item;

uniform float width = 920.0;
uniform float progress = 0.0;
varying vec2 lettering;

void vertex() {
	lettering = VERTEX;
}

void fragment() {
	float edge = mix(-45.0, width + 70.0, progress);
	float grain = sin(lettering.y * 0.071) * 12.0 + sin(lettering.y * 0.51) * 4.0;
	COLOR.a *= smoothstep(-8.0, 15.0, edge - lettering.x + (lettering.y - 90.0) * 0.32 + grain);
}
