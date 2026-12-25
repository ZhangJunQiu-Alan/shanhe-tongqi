class_name Squad extends Control
## 战场上的一队士卒：六个小方阵，随伤亡减员，可冲锋、挽弓。原点在方阵脚下中心。

const SLOTS := [Vector2(-112, -56), Vector2(0, -60), Vector2(112, -56), Vector2(-112, 52), Vector2(0, 48), Vector2(112, 52)]
var troop := "spear"
var foe := false
var acting := false
var dust := 0.0
var _shown := 6
var _fallen := []
var _phase := randf() * TAU
var _idle: Texture2D
var _act: Texture2D

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var side := "front" if foe else "back"
	_idle = UI.tex("res://art/battle/%s_%s.png" % [troop, side])
	_act = UI.tex("res://art/battle/%s_%s_act.png" % [troop, side])

## 按剩余兵力减员；倒下处留下残兵断戟。
func thin(left: float, full: float) -> void:
	var n := ceili(6.0 * left / maxf(full, 1)) if left > 0 else 0
	while _shown > n:
		_shown -= 1
		_fallen.append({"at": _slot(_shown), "t": Time.get_ticks_msec()})

func _slot(i: int) -> Vector2:
	# 后排先补前排：越靠近敌军的位置越后减员
	var p: Vector2 = SLOTS[i]
	return Vector2(p.x, -p.y) if foe else p

func _process(_d: float) -> void:
	queue_redraw()

func _draw() -> void:
	var now := Time.get_ticks_msec()
	for f in _fallen:
		var a: float = 1.0 - (now - f.t) / 9000.0
		if a > 0:
			var b := UI.tex("res://art/map/broken.png")
			draw_texture_rect(b, Rect2(f.at + Vector2(-46, -30), Vector2(92, 92.0 * b.get_height() / b.get_width())), false, Color(0.75, 0.7, 0.65, a * 0.8))
	var order := range(_shown)
	order.sort_custom(func(a, b): return _slot(a).y < _slot(b).y)
	var t := _act if acting and _act != null else _idle
	if t == null:
		return
	# 我赤敌青，与衣甲同色：脚下一圈色晕，阵后一面旗
	var tone := Color("4f8fc4") if foe else Color("d8562f")
	draw_set_transform(Vector2(0, 14), 0, Vector2(1, 0.5))
	draw_circle(Vector2.ZERO, 196, Color(tone, 0.13))
	draw_arc(Vector2.ZERO, 196, 0, TAU, 56, Color(tone, 0.4), 4, true)
	draw_set_transform(Vector2.ZERO)
	if _shown > 0:
		_flag(Vector2(-168, -40 if foe else 30), tone, now)
	for i in order:
		var p := _slot(i)
		draw_set_transform(p + Vector2(0, 6), 0, Vector2(1, 0.34))
		draw_circle(Vector2.ZERO, 62, Color(0.04, 0.03, 0.02, 0.3))
		draw_circle(Vector2.ZERO, 50, Color(0.04, 0.03, 0.02, 0.3))
		var step := absf(sin(now / (75.0 if acting else 420.0) + _phase + i * 1.3))
		draw_set_transform(p - Vector2(0, step * (9 if acting else 2)))
		var s := Vector2(128.0 * t.get_width() / t.get_height(), 128)
		draw_texture_rect(t, Rect2(Vector2(-s.x / 2, 30 - s.y), s), false, (Color(1.2, 1.38, 1.75) if foe else Color(1.55, 1.4, 1.3)) * (1.0 if p.y > 0 else 0.85) + Color(0, 0, 0, 1))
	draw_set_transform(Vector2.ZERO)
	if dust > 0:
		for i in 14:
			var life := fmod(now / 620.0 + i * 0.137, 1.0)
			var back := -1.0 if foe else 1.0
			draw_circle(Vector2(sin(i * 7.7) * 150, back * (30 + life * 90)), 14 + life * 34, Color(0.6, 0.5, 0.38, 0.32 * (1 - life) * dust))

## 阵侧军旗，随风而动。
func _flag(at: Vector2, tone: Color, now: int) -> void:
	draw_line(at + Vector2(0, 40), at + Vector2(0, -104), Color("2a1c12"), 7, true)
	draw_line(at + Vector2(-1, 38), at + Vector2(-1, -102), Color("8a6a40"), 3, true)
	var top := PackedVector2Array()
	var low := PackedVector2Array()
	for i in 7:
		var x := i * 11.0
		var w := sin(now / 210.0 + _phase - i * 0.8) * i * 1.1
		top.append(at + Vector2(x, -98 + w))
		low.append(at + Vector2(x, -44 + w + i * 1.5))
	low.reverse()
	draw_colored_polygon(top + low, tone.darkened(0.12))
	draw_polyline(top, tone.lightened(0.35), 3, true)
