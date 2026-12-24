class_name Volley extends Control
## 一阵箭雨：抛物飞出，钉入地面后淡去。
var from := Vector2.ZERO
var to := Vector2.ZERO
var time := 0.55
var fire := false
var _t := 0.0
var _arrows := []

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	for i in 26:
		_arrows.append([Vector2(randf_range(-150, 150), randf_range(-40, 40)), Vector2(randf_range(-160, 160), randf_range(-70, 60)), randf_range(0, 0.3), randf_range(180, 330)])

func _process(d: float) -> void:
	_t += d / time
	if _t > 2.4:
		queue_free()
	queue_redraw()

func _at(a: Array, k: float) -> Vector2:
	return (from + a[0]).lerp(to + a[1], k) - Vector2(0, sin(k * PI) * a[3])

func _draw() -> void:
	for a in _arrows:
		var k := clampf((_t - a[2]) / 0.95, 0, 1)
		if k <= 0:
			continue
		var p := _at(a, k)
		var dir := (_at(a, minf(k + 0.02, 1.0)) - _at(a, minf(k + 0.02, 1.0) - 0.04)).normalized()
		var fade := 1.0 if k < 1 else clampf(2.4 - _t, 0, 1)
		draw_line(p - dir * 64, p, Color(0.62, 0.5, 0.34, fade), 4)
		draw_line(p - dir * 64, p - dir * 50, Color(0.62, 0.2, 0.15, fade), 9)
		draw_line(p - dir * 8, p, Color(0.85, 0.8, 0.7, fade), 6)
		if fire and k < 1:
			draw_line(p, p - dir * 30, Color(1, 0.5, 0.12, 0.45), 16)
			draw_circle(p, 8, Color(1, 0.72, 0.3, 0.9))
