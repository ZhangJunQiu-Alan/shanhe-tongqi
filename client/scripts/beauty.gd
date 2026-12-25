class_name Beauty extends Control

const ART := "res://art/beauty/"
const ACTIONS := {
	"h13": "bow", "h103": "bow",
	"h53": "fans", "h54": "qin", "h102": "qin",
	"h104": "fans", "h105": "fans", "h106": "wave",
	"h32": "arms", "h60": "arms", "h64": "arms", "h79": "arms",
	"h81": "arms", "h85": "arms", "h98": "arms", "h100": "arms",
}
var hero := ""
var length := 1.65
var _time := 0.0
var _poses: Array[Texture2D] = []
var _actor: Control
var _sleeve: Line2D
var _petal: Texture2D
var _prop: Texture2D
var _action := ""
var _gesture: Texture2D
var _box := Rect2()
var _frame := 0.0
var _fall: Beauty
var _moon: Control

static func petals() -> Beauty:
	var fx := Beauty.new()
	UI.cover(fx)
	return fx

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_petal = UI.tex(ART + "petal.png")
	if hero.is_empty():
		return
	var backdrop := UI.picture("res://art/scenes/beauty_reveal.jpg", Vector2.ZERO)
	if backdrop.texture == null:
		backdrop.texture = UI.tex("res://art/scenes/beauty.jpg")
	UI.cover(backdrop)
	add_child(backdrop)
	_moon = Control.new()
	_moon.mouse_filter = MOUSE_FILTER_IGNORE
	UI.cover(_moon)
	_moon.draw.connect(func():
		var f := ease(clampf(_time / 1.1, 0.0, 1.0), 0.32)
		var at := size * Vector2(0.22, lerpf(0.29, 0.14, f))
		var r := size.x * 0.054
		for i in range(3, 0, -1):
			_moon.draw_circle(at, r * (1.0 + i * 0.28), Color(0.88, 0.78, 0.58, 0.045 * f), true, -1.0, true)
		_moon.draw_circle(at, r, Color(0.92, 0.85, 0.67, 0.95 * f), true, -1.0, true))
	add_child(_moon)
	_fall = petals()
	add_child(_fall)
	_actor = Control.new()
	UI.cover(_actor)
	_actor.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_actor)
	_actor.draw.connect(_paint_actor)
	if hero == "h101":
		length = 4.0
		for i in range(1, 7):
			var pose := UI.tex(ART + "dance%d.webp" % i)
			if pose != null:
				_poses.append(pose)
		_sleeve = Line2D.new()
		_sleeve.width = 18.0
		_sleeve.antialiased = true
		_sleeve.texture = UI.tex(ART + "ribbon.png")
		_sleeve.texture_mode = Line2D.LINE_TEXTURE_STRETCH
		_sleeve.default_color = Color("ead4b6")
		var taper := Curve.new()
		taper.add_point(Vector2(0, 0.65))
		taper.add_point(Vector2(0.4, 1))
		taper.add_point(Vector2(1, 0))
		_sleeve.width_curve = taper
		add_child(_sleeve)
	else:
		_action = ACTIONS.get(hero, "arms")
		_gesture = UI.tex(ART + "act_%s.webp" % hero)
	if _poses.is_empty():
		var portrait := UI.tex(ART + hero + ".webp")
		if portrait == null:
			portrait = UI.tex("res://art/heroes/%s.jpg" % hero)
		_poses.append(portrait)
	if _action == "wave":
		_prop = UI.tex("res://art/fx/wave1.png")

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_time += delta
	if hero.is_empty():
		queue_redraw()
		return
	var beat := _beat()
	var move := Vector2.ZERO
	if hero == "h101":
		move = Vector2(sin(_time * 1.7) * 0.052, -sin(_time * 2.5) * 0.013) * (1.0 - smoothstep(3.1, 4.0, _time))
	else:
		var direction: Vector2 = {"qin": Vector2(0.0, 0.025), "bow": Vector2(-0.06, -0.015), "fan": Vector2(0.04, -0.025), "wave": Vector2(0.13, -0.05)}.get(_action, Vector2(0.05, -0.02))
		move = direction * beat
	var w := minf(size.x * (1.15 if hero == "h101" else 1.02), size.y * 0.52)
	var at := size * (Vector2(0.5, 0.79) + move)
	_box = Rect2(at - Vector2(w * 0.5, w * 1.5), Vector2(w, w * 1.5))
	_frame = smoothstep(0.3, 3.68, _time) * (_poses.size() - 1)
	_actor.queue_redraw()
	_moon.queue_redraw()
	if _sleeve != null:
		var path := PackedVector2Array()
		var wrists: Array[Vector2] = [Vector2(0.48, 0.47), Vector2(0.75, 0.39), Vector2(0.83, 0.34), Vector2(0.82, 0.33), Vector2(0.21, 0.37), Vector2(0.85, 0.10)]
		var i := mini(floori(_frame), wrists.size() - 1)
		var anchor := _box.position + _box.size * wrists[i].lerp(wrists[mini(i + 1, wrists.size() - 1)], fposmod(_frame, 1.0))
		var a := _time * 2.6
		for j in 16:
			var run := float(j) / 15.0
			var trailing := Vector2(cos(a - run * 2.5) * 0.34, sin(a - run * 3.0) * 0.08 + 0.17)
			path.append(anchor + _box.size * trailing * run)
		_sleeve.points = path
		_sleeve.modulate.a = smoothstep(0.25, 0.9, _time) * (1.0 - smoothstep(3.15, 3.85, _time)) * 0.70

func _beat() -> float:
	return sin(PI * smoothstep(0.25, 1.55, _time))

func finish() -> void:
	_time = length
	_process(0.0)
	set_process(false)
	_fall.set_process(false)

func _paint_actor() -> void:
	var appear := ease(clampf(_time / 0.46, 0.0, 1.0), 0.45)
	var beat := _beat()
	var w := _box.size.x
	var at := _box.end - Vector2(w / 2, 0)
	var first := floori(_frame)
	var after := _gesture if _gesture != null else _poses[mini(first + 1, _poses.size() - 1)]
	var blend := smoothstep(0.28, 0.87, beat) if _gesture != null else smoothstep(0.42, 1.0, _frame - first)
	if _action == "wave" and beat > 0.0:
		# 浪从身后涌起，不遮人
		var span := size.x * 1.25
		var extent := Vector2(span, span / _prop.get_size().aspect())
		_actor.draw_texture_rect(_prop, Rect2(at - Vector2(extent.x * 0.5, w * 0.16 + extent.y * (0.35 + beat * 0.45)), extent), false, Color(0.86, 0.9, 1, beat * 0.8))
	if _poses[first] != null:
		_figure(_poses[first], appear * (1.0 - blend))
		if after != null and blend > 0.0:
			_figure(after, appear * blend)
	if _action in ["qin", "wave"]:
		for i in 3:
			var f := clampf((_time - 0.45 - i * 0.16) / 0.65, 0.0, 1.0)
			_actor.draw_arc(at - Vector2(0, w * (0.21 if _action == "wave" else 0.56)), w * (0.13 + f * 0.48), 0.3, PI - 0.3, 24, Color(0.78, 0.85, 0.80, sin(PI * f) * 0.42), 3.0, true)
	elif _action == "bow":
		# 三支箭先后掠过
		for i in 3:
			var f := clampf((_time - 0.5 - i * 0.18) / 0.42, 0.0, 1.0)
			var tip := size * Vector2(lerpf(1.1, -0.35, f), 0.30 + i * 0.07 + f * 0.05)
			_actor.draw_line(tip, tip + Vector2(size.x * 0.24, -size.y * 0.008), Color(1, 0.86, 0.6, sin(PI * f) * 0.75), 5.0, true)

## 全身舞姿照原图画；半身像下缘渐隐，免得齐齐截断。
func _figure(tex: Texture2D, a: float) -> void:
	if hero == "h101":
		_actor.draw_texture_rect(tex, _box, false, Color(1, 1, 1, a))
		return
	var solid := Color(1, 1, 1, a)
	for part in [[0.0, 0.74, solid, solid], [0.74, 0.985, solid, Color(1, 1, 1, 0)]]:
		var y0 := _box.position.y + _box.size.y * float(part[0])
		var y1 := _box.position.y + _box.size.y * float(part[1])
		_actor.draw_polygon([Vector2(_box.position.x, y0), Vector2(_box.end.x, y0), Vector2(_box.end.x, y1), Vector2(_box.position.x, y1)],
			[part[2], part[2], part[3], part[3]], [Vector2(0, part[0]), Vector2(1, part[0]), Vector2(1, part[1]), Vector2(0, part[1])], tex)

func _draw() -> void:
	if not hero.is_empty() or _petal == null:
		return
	for i in 18:
		var f := fposmod(_time * (0.055 + i % 5 * 0.014) + i * 0.236, 1.0)
		var x := fposmod(i * 0.618 + 0.28 * f + sin(f * TAU + i) * 0.052, 1.0)
		draw_set_transform(size * Vector2(x, f), _time * (0.8 + i % 4 * 0.16) + i)
		var w := 12.0 + i % 4 * 6.0
		draw_texture_rect(_petal, Rect2(-w / 2, -w / 3, w, w * 0.66), false, Color(1, 0.88, 0.85, 0.68 * sin(PI * f)))
