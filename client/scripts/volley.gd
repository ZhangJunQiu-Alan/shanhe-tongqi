class_name Volley extends Control
## 一阵箭雨：抛物飞出，钉入地面后淡去。整阵并作数笔画完。
var from := Vector2.ZERO
var to := Vector2.ZERO
var time := 0.55
var many := 26
var fire := false
var army: Army ## 落地的箭交与战场留存
var _t := 0.0
var _arrows := []

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	for i in many:
		_arrows.append([Vector2(randf_range(-150, 150), randf_range(-70, 70)), Vector2(randf_range(-160, 160), randf_range(-110, 110)), randf_range(0, 0.3), randf_range(180, 330)])

func _process(d: float) -> void:
	var was := _t
	_t += d / time
	if was < 1.3 and _t >= 1.3 and army != null:
		for i in range(0, many, 5):
			army.litter("stuck", to + _arrows[i][1], randf_range(-0.3, 0.3), 1.0)
	if _t > 2.4:
		queue_free()
	queue_redraw()

func _at(a: Array, k: float) -> Vector2:
	return (from + a[0]).lerp(to + a[1], k) - Vector2(0, sin(k * PI) * a[3])

func _draw() -> void:
	var fade := clampf(2.4 - _t, 0, 1)
	var shaft := PackedVector2Array()
	var plume := PackedVector2Array()
	var tip := PackedVector2Array()
	for a in _arrows:
		var k := clampf((_t - a[2]) / 0.95, 0, 1)
		if k <= 0:
			continue
		var p := _at(a, k)
		var q := minf(k + 0.02, 1.0)
		var dir := (_at(a, q) - _at(a, q - 0.04)).normalized()
		shaft.append_array([p - dir * 64, p])
		plume.append_array([p - dir * 64, p - dir * 50])
		tip.append_array([p - dir * (30 if fire and k < 1 else 8), p])
	if shaft.is_empty():
		return
	draw_multiline(shaft, Color(0.62, 0.5, 0.34, fade), 4)
	draw_multiline(plume, Color(0.62, 0.2, 0.15, fade), 9)
	if fire:
		draw_multiline(tip, Color(1, 0.5, 0.12, 0.45 * fade), 18)
	draw_multiline(tip, Color(1, 0.72, 0.3, fade) if fire else Color(0.85, 0.8, 0.7, fade), 7)
