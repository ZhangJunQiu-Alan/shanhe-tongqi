shader_type canvas_item;
// 全场士卒、尘土、旗帜合为一批：INSTANCE_CUSTOM 为图集中的一格；透明度加二者为旗，随风起伏。

void vertex() {
	vec2 u = UV;
	UV = INSTANCE_CUSTOM.xy + u * INSTANCE_CUSTOM.zw;
	if (COLOR.a > 1.5) {
		COLOR.a -= 2.0;
		VERTEX.y += sin(TIME * 6.5 - u.x * 5.5 + INSTANCE_CUSTOM.x * 9.0 + float(INSTANCE_ID)) * u.x * 0.045;
	}
}
