class_name Omen extends Control
## 引弓问天：下拉挽弓，松手放箭。天色预示此番最高的品第，仙鹤预示有新人。

const SKY := {
	"plain": [Color(0.045, 0.085, 0.115), Color(0.43, 0.42, 0.36), Color(0.93, 0.89, 0.76)],
	"red": [Color(0.17, 0.035, 0.03), Color(0.8, 0.33, 0.12), Color(1.0, 0.8, 0.45)],
	"violet": [Color(0.05, 0.03, 0.15), Color(0.52, 0.2, 0.36), Color(1.0, 0.84, 0.58)],
}
var best := "良"
var fresh := false
var skip := false
var _mat := ShaderMaterial.new()
var _clock := 0.0
var _pull := 0.0
var _drag := -1.0
var _loosed := false
var _fly := 0.0
var _shake := 0.0
var _bow: Control
var _now: Array

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	clip_contents = true
	_mat.shader = load("res://shaders/omen.gdshader")
	_mat.set_shader_parameter("grain", CutIn.grain())
	_mat.set_shader_parameter("size", size)
	# 半数时候天色先露端倪，余下的要等箭到才变
	var hint := randf() < 0.5
	_sky(SKY["red" if best == "绝" and hint else "violet" if best == "天" and hint else "plain"])
	_mat.set_shader_parameter("stars", 1.0 if best in ["天", "神"] and randf() < 0.7 else 0.0)
	var sheet := ColorRect.new()
	sheet.material = _mat
	sheet.mouse_filter = MOUSE_FILTER_IGNORE
	sheet.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(sheet)
	_bow = Control.new()
	_bow.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_bow.mouse_filter = MOUSE_FILTER_IGNORE
	_bow.draw.connect(_paint)
	add_child(_bow)

func _rgb(c: Color) -> Vector3:
	return Vector3(c.r, c.g, c.b)

func _sky(s: Array) -> void:
	_now = s
	for i in 3:
		_mat.set_shader_parameter(["high", "low", "orb"][i], _rgb(s[i]))

func _drive(what: String, a: float, b: float, t: float, trans := Tween.TRANS_QUART, ease_ := Tween.EASE_OUT) -> void:
	create_tween().tween_method(func(v): _mat.set_shader_parameter(what, v), a, b, t).set_trans(trans).set_ease(ease_)

func _process(d: float) -> void:
	_clock += d
	_shake = maxf(_shake - d * 2.4, 0)
	_mat.set_shader_parameter("clock", _clock)
	_mat.set_shader_parameter("pull", _pull)
	_bow.queue_redraw()

func _gui_input(e: InputEvent) -> void:
	if _loosed:
		return
	if e is InputEventMouseButton:
		if e.pressed:
			_drag = e.position.y - _pull * 420
			Sfx.play("nock", 0.03)
		else:
			_drag = -1
			if _pull > 0.45:
				_loosed = true
			else:
				create_tween().tween_property(self, "_pull", 0.0, 0.18)
	elif e is InputEventMouseMotion and _drag >= 0:
		var was := _pull
		_pull = clampf((e.position.y - _drag) / 420.0, 0, 1)
		if was < 0.98 and _pull >= 0.98:
			Sfx.buzz(20)

func _pause(t: float) -> void:
	var left := t
	while left > 0 and not skip and is_inside_tree():
		await get_tree().process_frame
		left -= get_process_delta_time()

func run() -> void:
	var tip := UI.title("下拉引弓", 46, Color("f3e3bd"))
	tip.add_theme_color_override("font_outline_color", Color(0.04, 0.03, 0.02, 0.9))
	tip.add_theme_constant_override("outline_size", 14)
	tip.size = Vector2(size.x, 70)
	tip.position = Vector2(0, size.y * 0.915)
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(tip)
	tip.create_tween().set_loops().tween_property(tip, "modulate:a", 0.35, 0.7).from(1.0).set_trans(Tween.TRANS_SINE)
	# 三秒无人引弓，便自行放箭
	var idle := 3.0
	while not _loosed and not skip and is_inside_tree():
		await get_tree().process_frame
		tip.self_modulate.a = clampf(1.0 - _pull * 5, 0, 1)
		if _drag < 0:
			idle -= get_process_delta_time()
		if idle <= 0:
			_drag = -1
			Sfx.play("nock", 0.03)
			create_tween().tween_property(self, "_pull", 1.0, 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			await _pause(0.85)
			_loosed = true
	if skip or not is_inside_tree():
		return
	tip.queue_free()
	Sfx.play("loose", 0.04)
	Sfx.play("omen", 0.0)
	Sfx.buzz(35)
	_shake = 1.0
	create_tween().tween_property(self, "_pull", 0.0, 0.07)
	create_tween().tween_property(self, "_fly", 1.0, 0.95).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_drive("rise", 0.0, 1.0, 1.05, Tween.TRANS_CUBIC, Tween.EASE_IN_OUT)
	await _pause(0.98)
	if skip or not is_inside_tree():
		return
	# 箭中天心
	Sfx.buzz(50 if best in ["良", "优"] else 100)
	_drive("flash", 1.15, 0.0, 0.9)
	_drive("ring", 0.0, 1800.0, 0.85, Tween.TRANS_QUAD)
	var to: Array = SKY["red" if best == "绝" else "violet" if best == "天" else "plain"]
	if to != _now:
		var from := _now
		create_tween().tween_method(func(k):
			for i in 3:
				_mat.set_shader_parameter(["high", "low", "orb"][i], _rgb(from[i].lerp(to[i], k))), 0.0, 1.0, 0.45)
	match best:
		"天":
			_drive("stars", 0.4, 1.4, 0.5)
			await _pause(0.35)
			_drive("crack", 0.0, 0.75, 0.5, Tween.TRANS_EXPO)
			Sfx.play("cut_slash", 0.0)
			await _pause(0.75)
		"神":
			await _pause(0.4)
			_drive("ink", 0.001, 1.0, 1.15, Tween.TRANS_QUAD, Tween.EASE_IN_OUT)
			await _pause(1.45)
		"绝":
			await _pause(0.9)
		_:
			await _pause(0.6)

func _paint() -> void:
	if fresh:
		_cranes()
	var o := Vector2(size.x / 2, size.y * 0.76 + _fly * size.y * 0.5 + sin(_clock * 1.6) * 5)
	o += Vector2(sin(_clock * 95) * 9 * _shake, 0)
	var nock := o + Vector2(0, 170 + _pull * 330)
	var tips := [Vector2(-440 + _pull * 46, 118 + _pull * 92), Vector2(440 - _pull * 46, 118 + _pull * 92)]
	# 弦
	for tip_ in tips:
		var t: Vector2 = tip_ + Vector2(signf(tip_.x) * 8, -34)
		_bow.draw_line(o + t, nock, Color(0.05, 0.035, 0.025, 0.7), 9, true)
		_bow.draw_line(o + t, nock, Color("cdb98f"), 4, true)
	# 弓臂：角弓，两梢反曲，由粗渐细
	for side in [-1.0, 1.0]:
		var pts := PackedVector2Array()
		for i in 25:
			var k := i / 24.0
			var tip: Vector2 = tips[0 if side < 0 else 1]
			var a := Vector2.ZERO
			var b := Vector2(side * 190, -96 - _pull * 14)
			var c := Vector2(tip.x * 0.94, 26 + _pull * 74)
			pts.append(a.bezier_interpolate(b, c, tip, k) + Vector2(side * 8, -34) * smoothstep(0.86, 1.0, k))
		for pass_ in 3:
			for i in 24:
				var k := i / 24.0
				var w := lerpf(40, 13, k)
				var shift := Vector2(0, [0.0, -w * 0.12, -w * 0.3][pass_])
				_bow.draw_line(o + pts[i] + shift, o + pts[i + 1] + shift, [Color("120b07"), Color("4a2415") if i % 6 != 5 else Color("a87a3c"), Color(0.86, 0.6, 0.34, 0.42)][pass_], [w, w * 0.72, w * 0.16][pass_], true)
				if pass_ < 2:
					_bow.draw_circle(o + pts[i] + shift, w * [0.5, 0.36][pass_], [Color("120b07"), Color("4a2415")][pass_])
	# 弓弣缠革
	for i in 7:
		_bow.draw_line(o + Vector2(-40 + i * 13, -21), o + Vector2(-34 + i * 13, 19), Color("1c100a") if i % 2 else Color("7c3324"), 13, true)
	if _fly < 1:
		_arrow(nock + Vector2(0, -_fly * size.y * 1.05 if _loosed else 0.0), 1.0 - _fly * 0.62)

func _arrow(at: Vector2, k: float) -> void:
	var tip := at + Vector2(0, -560 * k)
	if _loosed:
		for i in 5:
			_bow.draw_line(at, at + Vector2((i - 2) * 5 * k, 900 * _fly), Color(1, 0.86, 0.56, 0.2), (13 - i * 2) * k, true)
	_bow.draw_line(at, tip, Color("150d08"), 15 * k, true)
	_bow.draw_line(at + Vector2(-2, 0) * k, tip + Vector2(-2, 0) * k, Color("a98552"), 7 * k, true)
	_bow.draw_colored_polygon(PackedVector2Array([tip + Vector2(0, -74) * k, tip + Vector2(21, 0) * k, tip + Vector2(0, 14) * k, tip + Vector2(-21, 0) * k]), Color("1b1a1c"))
	_bow.draw_colored_polygon(PackedVector2Array([tip + Vector2(0, -66) * k, tip + Vector2(0, 8) * k, tip + Vector2(-15, 0) * k]), Color("b9b3a6"))
	for s in [-1, 1]:
		var f := PackedVector2Array([at + Vector2(s * 5, -20) * k, at + Vector2(s * 31, 14) * k, at + Vector2(s * 31, -74) * k, at + Vector2(s * 5, -128) * k])
		_bow.draw_colored_polygon(f, Color("7d2a1e"))
		for i in 4:
			_bow.draw_line(at + Vector2(s * 6, -40 - i * 24) * k, at + Vector2(s * 29, -10 - i * 20) * k, Color(0.1, 0.05, 0.04, 0.55), 2.5 * k, true)

## 五鹤成行，自左而右。
func _cranes() -> void:
	for i in 5:
		var lead := Vector2(-150 + fmod(_clock * 120, size.x + 500), size.y * (0.18 + _fly * 0.5) - _clock * 9)
		var at := lead + Vector2(-absf(i - 1) * 96, (i - 1) * 52)
		var z := 1.0 - i * 0.07
		var flap := sin(_clock * 5.2 - i * 0.7)
		var white := Color(0.95, 0.92, 0.85)
		for s in [-1.0, 1.0]:
			var elbow := at + Vector2(-6, -26 * flap - 6) * z + Vector2(-8, s * 5)
			var end := at + Vector2(-34, -62 * flap) * z + Vector2(0, s * 12)
			var shade := PackedColorArray([white.darkened(0.12 if s < 0 else 0.0)])
			for tri in [[at + Vector2(13, 0) * z, elbow, at + Vector2(-16, 3) * z], [elbow, end, at + Vector2(-16, 3) * z]]:
				_bow.draw_primitive(PackedVector2Array(tri), PackedColorArray([shade[0], shade[0], shade[0]]), PackedVector2Array())
			_bow.draw_line(elbow, end, Color(0.09, 0.08, 0.08), 6 * z, true)
		_bow.draw_line(at + Vector2(-20, 2) * z, at + Vector2(22, -2) * z, white, 12 * z, true)
		_bow.draw_line(at + Vector2(20, -2) * z, at + Vector2(52, -9) * z, Color(0.12, 0.1, 0.1), 4.5 * z, true)
		_bow.draw_circle(at + Vector2(53, -10) * z, 4.5 * z, Color("b3352a"))
		_bow.draw_line(at + Vector2(-20, 3) * z, at + Vector2(-54, 7) * z, Color(0.12, 0.1, 0.1), 3 * z, true)
