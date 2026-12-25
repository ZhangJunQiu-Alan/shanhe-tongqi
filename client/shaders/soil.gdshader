shader_type canvas_item;
// 地貌画件：记号为半透明的细碎草木，随缩放渐隐渐现，免得重画时忽有忽无。
uniform float zoom = 1.0;

void vertex() {
	if (abs(COLOR.a - 0.5) < 0.01) {
		COLOR.a = smoothstep(0.56, 0.8, zoom);
	}
}
