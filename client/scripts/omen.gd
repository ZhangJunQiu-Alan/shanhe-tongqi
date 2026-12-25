class_name Omen extends Control
## 引弓问天：下拉挽弓，松手放箭。天色预示此番最高的品第，仙鹤预示有新人。

# 深、浅、线、天之暗中亮
const SKY := {
	"plain": [Color("051b24"), Color("2a6f74"), Color("d9b565"), Color("06141c"), Color("1d5160"), Color("f2e6bf")],
	"red": [Color("2a0a0a"), Color("9c3a22"), Color("ffcf7a"), Color("210807"), Color("8c2c17"), Color("ffd88f")],
	"violet": [Color("150a2e"), Color("5f3f93"), Color("f2c987"), Color("0b0720"), Color("452a78"), Color("ffdcb0")],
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
var _heaven: TextureRect
var _scene := []
var _scare := 0.0 ## 箭响鹤惊
var _rise := 0.0 ## 视线随箭升空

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
	_heaven = Dragon.heaven(_now, size)
	add_child(_heaven)
	for x in [["peak4", 0.24, 0.62, 0.46, 0.55], ["peak2", 0.8, 0.66, 0.6, 0.45], ["cloud1", 0.42, 0.62, 1.0, 0.5], ["peak1", 0.05, 0.84, 0.8, 0.15], ["cloud3", 0.75, 0.74, 0.9, 0.3], ["peak3", 0.98, 0.92, 0.9, 0.1],
			["cloud1", 0.15, 0.88, 1.15, 0.2], ["cloud4", 0.96, 1.02, 0.9, 0.0], ["cloud2", 0.04, 1.02, 0.95, 0.0]]:
		var it := Dragon.scenery(x, _now, size)
		add_child(it[0])
		_scene.append(it)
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
	_mat.set_shader_parameter("orb", _rgb(s[5]))
	if _heaven == null:
		return
	for i in 3:
		_heaven.material.set_shader_parameter(["dark", "mid", "high"][i], s[3 + i])
	for it in _scene:
		for x in [["deep", 0], ["pale", 1], ["line", 2], ["air", 4]]:
			it[0].material.set_shader_parameter(x[0], s[x[1]])

func _drive(what: String, a: float, b: float, t: float, trans := Tween.TRANS_QUART, ease_ := Tween.EASE_OUT) -> void:
	create_tween().tween_method(func(v): _mat.set_shader_parameter(what, v), a, b, t).set_trans(trans).set_ease(ease_)

func _process(d: float) -> void:
	_clock += d
	_shake = maxf(_shake - d * 2.4, 0)
	_mat.set_shader_parameter("clock", _clock)
	_mat.set_shader_parameter("pull", _pull)
	_heaven.material.set_shader_parameter("clock", _clock)
	_heaven.material.set_shader_parameter("zoom", 1.0 + 0.04 * _pull + 0.25 * _rise)
	for i in _scene.size():
		var it: Array = _scene[i]
		var near: float = it[2]
		it[0].position = it[1] + Vector2(sin(_clock * 0.35 + i * 1.7) * 26 * near, _rise * size.y * (0.25 + near * 0.6 if i in [0, 1, 3, 5] else 0.05 + near * 0.12) - _pull * 26 * near)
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
	create_tween().tween_property(self, "_rise", 1.0, 1.05).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await _pause(0.98)
	if skip or not is_inside_tree():
		return
	# 箭中天心
	Sfx.buzz(50 if best in ["良", "优"] else 100)
	create_tween().tween_property(self, "_scare", 1.0, 1.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_drive("flash", 1.15, 0.0, 0.9)
	_drive("ring", 0.0, 1800.0, 0.85, Tween.TRANS_QUAD)
	var to: Array = SKY["violet"] if best == "天" else _now
	if to != _now:
		var from := _now
		create_tween().tween_method(func(k): _sky(range(6).map(func(i): return from[i].lerp(to[i], k))), 0.0, 1.0, 0.4)
	# 绝世以上，龙自天心而出；其余云散月明
	match best:
		"天", "神":
			_drive("stars", 0.4, 1.4, 0.5)
			await _pause(0.3)
			_drive("crack", 0.0, 0.75, 0.4, Tween.TRANS_EXPO)
			Sfx.play("cut_slash", 0.0)
			await _pause(0.5)
		"绝":
			await _pause(0.45)
		_:
			await _pause(0.7)

## 弓为一幅画，沿横向分段弯折：越近两梢，随弦退得越多。
func _paint() -> void:
	if fresh:
		_cranes()
	var o := Vector2(size.x / 2, size.y * 0.71 + _fly * size.y * 0.5 + sin(_clock * 1.6) * 5)
	o += Vector2(sin(_clock * 95) * 9 * _shake, 0)
	var bow := Dragon.pic("bow")
	var w := 1010.0
	var h := w * bow.get_height() / bow.get_width()
	var bend := func(u: float, v: float) -> Vector2:
		var k := (u - 0.5) * 2
		return o + Vector2(k * w / 2 * (1 - 0.13 * _pull * absf(k)), v * h + _pull * 150 * pow(absf(k), 1.8))
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	var col := PackedColorArray()
	for i in 33:
		var u := i / 32.0
		for v in [0.0, 1.0]:
			pts.append(bend.call(u, v))
			uvs.append(Vector2(u, v))
			col.append(Color.WHITE)
		if i:
			idx.append_array([i * 2 - 2, i * 2 - 1, i * 2, i * 2, i * 2 - 1, i * 2 + 1])
	var nock := Vector2(o.x, bend.call(0.07, 0.96).y + 6 + _pull * 290)
	for u in [0.07, 0.93]:
		var t: Vector2 = bend.call(u, 0.96)
		_bow.draw_line(t, nock, Color(0.04, 0.03, 0.02, 0.6), 9, true)
		_bow.draw_line(t, nock, Color("f0d9a0"), 4, true)
	RenderingServer.canvas_item_add_triangle_array(_bow.get_canvas_item(), idx, pts, col, uvs, PackedInt32Array(), PackedFloat32Array(), bow.get_rid())
	if _fly < 1:
		# 箭直取天心
		var k := 1.0 - _fly * 0.72
		_arrow(Vector2(o.x, lerpf(nock.y, size.y * 0.21 + 330 * k, _fly)) if _loosed else nock, k)

func _arrow(at: Vector2, k: float) -> void:
	var t := Dragon.pic("arrow")
	var h := 620.0 * k
	var w := h * t.get_width() / t.get_height()
	if _loosed:
		for i in 6:
			var half := (26 - i * 4) * k
			var end := at + Vector2(0, 1100 * _fly * (1 - i * 0.12))
			_bow.draw_primitive(PackedVector2Array([at + Vector2(-half, -h * 0.4), at + Vector2(half, -h * 0.4), end]), PackedColorArray([Color(1, 0.86, 0.5, 0.2), Color(1, 0.86, 0.5, 0.2), Color(1, 0.7, 0.3, 0)]), PackedVector2Array())
	_bow.draw_texture_rect(t, Rect2(at + Vector2(-w / 2, -h + 8 * k), Vector2(w, h)), false)

## 五鹤成行，自左而右。
func _cranes() -> void:
	for i in 5:
		var z := 0.62 - i * 0.045
		var at := Vector2(120 + fmod(_clock * 135, size.x + 800) - absf(i - 1) * 150, size.y * (0.2 + _rise * 0.12) + (i - 1) * 92 - _clock * 11) + Vector2(1100, -420 + i * 60) * _scare
		# 扬、平、落、平，交叠过渡
		var beat := fposmod(_clock * 5.0 + _scare * 5 - i * 0.6, 4.0)
		var now := int(beat)
		var mix := smoothstep(0.55, 1.0, beat - now)
		at.y += sin(beat * PI / 2) * 9
		for x in [[[0, 1, 2, 1][now], 1.0 if mix < 0.5 else 1 - (mix - 0.5) * 2], [[0, 1, 2, 1][(now + 1) % 4], minf(mix * 2, 1)]]:
			var t := Dragon.pic("crane%d" % (x[0] + 1))
			# 以喙为准对齐
			var beak: Vector2 = [Vector2(1, 0.6), Vector2(1, 0.13), Vector2(1, 0.07)][x[0]]
			var s := Vector2(300, 300.0 * t.get_height() / t.get_width()) * z
			_bow.draw_texture_rect(t, Rect2(at - s * beak, s), false, Color(1, 1, 1, x[1]))
