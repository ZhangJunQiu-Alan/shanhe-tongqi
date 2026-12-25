class_name Dragon extends Control
## 群龙问天：箭落天心，天色成金；龙自日边盘绕而下，穿峰破云，迎面一瞥，随即化作云气，让出来者。
## 龙身是沿三维曲线铺开的一条鳞带，近大远小；首、爪、尾、须各自挂在脊线上。

const LOOK := {
	# 深、浅、线、天之暗中亮、远气
	"绝": [Color("04474c"), Color("2fb5a0"), Color("ffdc6e"), Color("7a3508"), Color("eda826"), Color("fff0a0")],
	"天": [Color("5c0d10"), Color("e2502c"), Color("ffe08a"), Color("100a2c"), Color("3d3486"), Color("ffc98c")],
	"神": [Color("8a5410"), Color("ffd768"), Color("fff8dc"), Color("060507"), Color("26201c"), Color("ffe6a8")],
}
# 脊线控制点：横、纵（皆以屏宽、屏高计）、大小
const MAIN := [Vector3(1.5, 0.05, 0.42), Vector3(0.92, 0.09, 0.5), Vector3(0.4, 0.11, 0.58), Vector3(0.12, 0.23, 0.68), Vector3(0.44, 0.34, 0.78), Vector3(0.88, 0.28, 0.88),
	Vector3(0.76, 0.15, 0.96), Vector3(0.34, 0.21, 1.05), Vector3(0.12, 0.4, 1.2), Vector3(0.46, 0.55, 1.4), Vector3(0.92, 0.6, 1.62), Vector3(0.8, 0.78, 1.9), Vector3(0.2, 0.84, 2.2), Vector3(-0.6, 0.7, 2.6), Vector3(-1.9, 0.6, 3.0)]
const REST := [
	[Vector3(-0.4, 0.3, 0.2), Vector3(0.05, 0.2, 0.26), Vector3(0.34, 0.27, 0.32), Vector3(0.2, 0.42, 0.4), Vector3(-0.02, 0.36, 0.46), Vector3(0.14, 0.22, 0.5), Vector3(0.62, 0.22, 0.56), Vector3(1.4, 0.4, 0.66), Vector3(2.2, 0.5, 0.7)],
	[Vector3(1.4, 0.55, 0.3), Vector3(0.95, 0.47, 0.34), Vector3(0.7, 0.55, 0.4), Vector3(0.86, 0.68, 0.46), Vector3(1.05, 0.56, 0.5), Vector3(0.8, 0.42, 0.55), Vector3(0.3, 0.5, 0.62), Vector3(-0.6, 0.6, 0.7), Vector3(-1.4, 0.6, 0.7)],
	[Vector3(-0.5, 0.72, 0.34), Vector3(0.1, 0.62, 0.4), Vector3(0.4, 0.7, 0.46), Vector3(0.24, 0.84, 0.52), Vector3(-0.02, 0.74, 0.56), Vector3(0.3, 0.58, 0.6), Vector3(0.9, 0.7, 0.68), Vector3(1.8, 0.8, 0.8), Vector3(2.6, 0.8, 0.8)],
	[Vector3(0.6, -0.2, 0.2), Vector3(0.78, 0.05, 0.24), Vector3(0.6, 0.15, 0.28), Vector3(0.4, 0.06, 0.32), Vector3(0.62, -0.02, 0.36), Vector3(0.95, 0.1, 0.4), Vector3(1.5, 0.2, 0.46), Vector3(2.2, 0.2, 0.5)]]
var quality := "绝"
var _clock := 0.0
var _rush := false
var _sky: TextureRect
var _back: Control
var _front: Control
var _mats := []
var _worms := []
var _hills := []
var _banks := []
var _flecks := []
var _face: Control
var _pace := 1.0

## 一条龙：脊线、行程、长短。hand 为背鳍所在的一侧。
class Worm:
	var path := []
	var at := 0.0 ## 首已行至
	var speed := 1.0
	var length := 1.0
	var hand := 1.0
	var delay := 0.0
	var drawn := -1
	var pts := []
	var spine := []

static var _held := []
## 进招贤馆便在后台备好画与着色，引弓时不致一顿。
static func warm(on: Control) -> void:
	if _held.size():
		return
	var all := ["sky.jpg"] + ["body", "head", "tail", "claw", "face", "bow", "arrow", "crane1", "crane2", "crane3", "peak1", "peak2", "peak3", "peak4", "cloud1", "cloud2", "cloud3", "cloud4"].map(func(n): return n + ".png")
	_held.append(null)
	for n in all:
		ResourceLoader.load_threaded_request("res://art/dragon/" + n)
	for n in all:
		var path: String = "res://art/dragon/" + n
		while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await on.get_tree().process_frame
			if not is_instance_valid(on) or not on.is_inside_tree():
				_held.clear()
				return
		_held.append(ResourceLoader.load_threaded_get(path))
	# 每帧画一小点，把着色器先编好
	for n in ["gilt", "leaf", "omen"]:
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/%s.gdshader" % n)
		m.set_shader_parameter("grain", CutIn.grain())
		var p := TextureRect.new()
		p.texture = _held[1]
		p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		p.size = Vector2(2, 2)
		p.modulate.a = 0.02
		p.material = m
		p.mouse_filter = MOUSE_FILTER_IGNORE
		on.add_child(p)
		_held.append(m)
		for i in 3:
			await on.get_tree().process_frame
			if not is_instance_valid(on) or not on.is_inside_tree():
				return
		p.queue_free()

static func pic(id: String) -> Texture2D:
	return UI.tex("res://art/dragon/%s.png" % id)

## 泥金着色：k 依次为深、浅、线、天之暗中亮。
static func gilt(k: Array, haze := 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/gilt.gdshader")
	for x in [["grain", CutIn.grain()], ["deep", k[0]], ["pale", k[1]], ["line", k[2]], ["air", k[4]], ["haze", haze]]:
		m.set_shader_parameter(x[0], x[1])
	return m

static func heaven(k: Array, at: Vector2) -> TextureRect:
	var t := UI.picture("res://art/dragon/sky.jpg", Vector2.ZERO)
	t.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.material = ShaderMaterial.new()
	t.material.shader = load("res://shaders/leaf.gdshader")
	for x in [["grain", CutIn.grain()], ["dark", k[3]], ["mid", k[4]], ["high", k[5]], ["ratio", at.y / at.x]]:
		t.material.set_shader_parameter(x[0], x[1])
	return t

## 一峰一云：x 为 [画名, 横位, 脚位, 宽, 远气]，返回 [节点, 本位, 远近]。
static func scenery(x: Array, k: Array, at: Vector2) -> Array:
	var t := pic(x[0])
	var p := UI.picture("", Vector2.ZERO)
	var w: float = at.x * x[3]
	var peak: bool = x[0].begins_with("peak")
	p.texture = t
	p.size = Vector2(w, w * t.get_height() / t.get_width())
	p.material = gilt(k, x[4])
	if peak:
		p.material.set_shader_parameter("root", 1.0)
	p.position = Vector2(at.x * x[1] - w / 2, at.y * x[2] - p.size.y * (0.8 if peak else 0.62))
	return [p, p.position, x[3]]

func _gilt(haze := 0.0) -> ShaderMaterial:
	var m := gilt(LOOK[quality], haze)
	_mats.append(m)
	return m

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	clip_contents = true
	_sky = heaven(LOOK[quality], size)
	_sky.material.set_shader_parameter("show", 0.0)
	_mats.append(_sky.material)
	add_child(_sky)
	# 山与云由远及近；龙在前后两层之间穿行
	for x in [["peak4", 0.2, 0.60, 0.5, 0.55], ["peak2", 0.84, 0.64, 0.56, 0.5], ["cloud1", 0.45, 0.62, 1.1, 0.5]]:
		_prop(x)
	_back = _layer(0.12)
	for x in [["peak1", 0.03, 0.80, 0.86, 0.12], ["peak3", 1.0, 0.86, 0.92, 0.1], ["cloud3", 0.8, 0.8, 0.95, 0.22], ["cloud1", 0.12, 0.84, 1.1, 0.3]]:
		_prop(x)
	_front = _layer(0.0)
	for x in [["cloud2", 0.02, 0.99, 1.0, 0.0], ["cloud4", 0.98, 1.0, 0.95, 0.0], ["cloud1", 0.5, 1.03, 1.3, 0.0]]:
		_prop(x)
	_worms.append(_worm(MAIN, 1.0, 1.0))
	for i in {"绝": 0, "天": 2, "神": 4}[quality]:
		var w := _worm(REST[i], -1.0 if i in [0, 2, 3] else 1.0, 0.62)
		w.delay = 0.12 + i * 0.13
		_worms.append(w)
	for i in 46:
		_flecks.append([Vector2(randf(), randf()), randf_range(5, 17), randf() * TAU, randf_range(0.4, 1.3)])

func _layer(haze: float) -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	c.mouse_filter = MOUSE_FILTER_IGNORE
	c.texture_repeat = TEXTURE_REPEAT_ENABLED
	c.material = _gilt(haze)
	c.draw.connect(_paint.bind(c))
	add_child(c)
	return c

func _prop(x: Array) -> void:
	var it := scenery(x, LOOK[quality], size)
	_mats.append(it[0].material)
	add_child(it[0])
	(_hills if x[0].begins_with("peak") else _banks).append(it)

func _worm(path: Array, hand: float, speed: float) -> Worm:
	var w := Worm.new()
	w.hand = hand
	w.speed = speed
	# 沿曲线匀细取点，按大小折算步长，近处不会忽然变快
	for i in path.size() - 1:
		var a: Vector3 = path[maxi(i - 1, 0)]
		var b: Vector3 = path[i]
		var c: Vector3 = path[i + 1]
		var d: Vector3 = path[mini(i + 2, path.size() - 1)]
		for j in 24:
			w.path.append(_at(b.cubic_interpolate(c, a, d, j / 24.0)))
	var total := 0.0
	var out := [[w.path[0], 0.0]]
	for i in range(1, w.path.size()):
		var p: Vector3 = w.path[i]
		var q: Vector3 = w.path[i - 1]
		total += Vector2(p.x - q.x, p.y - q.y).length() / maxf((p.z + q.z) / 2, 0.05)
		out.append([p, total])
	w.path = out
	w.length = total
	return w

func _at(v: Vector3) -> Vector3:
	return Vector3(v.x * size.x, v.y * size.y, v.z * size.x / 1080.0)

func _spot(w: Worm, s: float) -> Vector3:
	var lo := 0
	var hi := w.path.size() - 1
	s = clampf(s, 0, w.length)
	while hi - lo > 1:
		var m := (lo + hi) / 2
		if w.path[m][1] <= s:
			lo = m
		else:
			hi = m
	var span: float = w.path[hi][1] - w.path[lo][1]
	return (w.path[lo][0] as Vector3).lerp(w.path[hi][0], (s - w.path[lo][1]) / maxf(span, 0.001))

func _process(d: float) -> void:
	_clock += d * _pace
	for m in _mats:
		m.set_shader_parameter("clock", _clock)
	for w in _worms:
		if _clock > w.delay:
			w.at += d * w.speed * 2050.0 * size.x / 1080.0 / maxf(_spot(w, w.at).z, 0.1)
	for x in _hills:
		x[0].position = x[1] + Vector2(sin(_clock * 0.5) * 6, 0) * x[2] - Vector2(0, _clock * 26 * x[2])
	for i in _banks.size():
		var x: Array = _banks[i]
		x[0].position = x[1] + Vector2((_clock * 46 - 60) * (1 if i % 2 else -1), sin(_clock * 1.3 + i) * 12) * x[2]
	_back.queue_redraw()
	_front.queue_redraw()

const STEP := 34.0
const COUNT := 74
const WIDE := 178.0

func _paint(on: Control) -> void:
	for i in range(_worms.size() - 1, -1, -1):
		_wind(on, _worms[i])
	if on == _front:
		for f in _flecks:
			var p := Vector2(f[0].x * size.x + sin(_clock * f[3] * 2 + f[2]) * 40, fposmod(f[0].y * size.y - _clock * 150 * f[3], size.y))
			var r: float = f[1]
			var a: float = f[2] + _clock * 2.4 * f[3]
			var u := Vector2.from_angle(a) * r
			var v := Vector2(-u.y, u.x) * (0.25 + 0.5 * absf(sin(_clock * 3 * f[3] + f[2])))
			on.draw_colored_polygon(PackedVector2Array([p - u, p + v, p + u * 0.8, p - v]), Color(1, 1, 1, 0.85))

func _trace(w: Worm, head: float) -> void:
	var pts := []
	for i in COUNT:
		var s := head - i * STEP
		var p := _spot(w, s)
		pts.append([p, s])
	var spine := []
	for i in COUNT:
		var p: Vector3 = pts[i][0]
		var q: Vector3 = pts[maxi(i - 1, 0)][0]
		var r: Vector3 = pts[mini(i + 1, COUNT - 1)][0]
		var t := Vector2(q.x - r.x, q.y - r.y).normalized()
		if t == Vector2.ZERO:
			t = Vector2.LEFT
		var n := Vector2(-t.y, t.x) * w.hand
		var k := float(i) / (COUNT - 1)
		var wave := sin(pts[i][1] / 150.0 - _clock * 5.0) * 26.0 * smoothstep(0.02, 0.3, k)
		spine.append([Vector2(p.x, p.y) + n * wave * p.z, n, t, p.z, k])
	w.pts = pts
	w.spine = spine

## 前后两层各画脊线的一段：小于 0.8 倍者在山后。
func _wind(on: Control, w: Worm) -> void:
	var head := w.at
	if head <= 0:
		return
	var dim := 1.0
	if w.drawn != Engine.get_process_frames():
		w.drawn = Engine.get_process_frames()
		_trace(w, head)
	var pts: Array = w.pts
	var spine: Array = w.spine
	var near := on == _front
	var line := size.x / 1080.0 * 0.8
	var run := []
	# 自尾至首，身子交叠时首在上
	for i in range(COUNT - 1, -1, -1):
		var x: Array = spine[i]
		var here: bool = (x[3] >= line) == near
		# 两层在交界处各多画一节，免得露缝
		if (here or (i > 0 and (spine[i - 1][3] >= line) == near) or (i < COUNT - 1 and (spine[i + 1][3] >= line) == near)) and pts[i][1] > 0 and pts[i][1] < w.length:
			run.append(i)
		elif run.size():
			_strip(on, spine, run)
			run = []
	if run.size():
		_strip(on, spine, run)
	# 尾
	var e: Array = spine[COUNT - 1]
	if (e[3] >= line) == near and pts[COUNT - 1][1] > 0:
		_part(on, "tail", e[0], (-e[2]).angle(), 300 * e[3], Vector2(0.1, 0.66), w.hand, dim)
	# 爪
	for j in [15, 23, 44, 51]:
		var c: Array = spine[j]
		if (c[3] >= line) == near and pts[j][1] > 0:
			var beat := sin(_clock * 4.2 + j) * 0.32
			_part(on, "claw", c[0] - c[1] * 34 * c[3], (-c[2]).angle() + (beat - 0.25) * w.hand, 250 * c[3], Vector2(0.88, 0.14), w.hand, 0.82 if j in [23, 51] else 1.0)
	# 首与须
	var h: Array = spine[1]
	if (h[3] >= line) == near and head < w.length + 200:
		var a: float = (-h[2]).angle()
		# 掉头时翻一翻颈，始终角上颔下；翻转处藏在鬃里
		var x: float = -h[2].x
		var roll := (1.0 if x < 0 else -1.0) * maxf(0.42, smoothstep(0.0, 0.55, absf(x)))
		_part(on, "head", h[0] + h[2] * 40 * h[3], a, 620 * h[3], Vector2(0.64, 0.6), -roll, dim)
		var crown := Vector2(h[2].y, -h[2].x) * -roll
		for s in [0, 1]:
			var from: Vector2 = h[0] + h[2] * 300 * h[3] + crown * (s * 26 - 20) * h[3]
			_whisker(on, from, -h[2], -crown, h[3], s, 13.0)

func _strip(on: Control, spine: Array, run: Array, step := STEP, slide := 0.0) -> void:
	if run.size() < 2:
		return
	var v := PackedVector2Array()
	var uv := PackedVector2Array()
	var col := PackedColorArray()
	var idx := PackedInt32Array()
	for j in run.size():
		var x: Array = spine[run[j]]
		var k: float = x[4]
		var w: float = WIDE * x[3] * lerpf(0.86, 1.0, smoothstep(0.0, 0.1, k)) * lerpf(1.0, 0.24, smoothstep(0.45, 1.0, k))
		v.append(x[0] + x[1] * w * 0.56)
		v.append(x[0] - x[1] * w * 0.44)
		var u: float = (run[j] * step + slide) / 482.0
		uv.append(Vector2(u, 0.0))
		uv.append(Vector2(u, 1.0))
		# 翻到背光一侧的身段略暗
		var lit := 1.12 + 0.3 * clampf(-x[1].y, -0.7, 0.6)
		col.append(Color(lit, lit, lit))
		col.append(Color(lit * 0.94, lit * 0.94, lit * 0.94))
		if j:
			var b := j * 2
			idx.append_array([b - 2, b - 1, b, b, b - 1, b + 1])
	RenderingServer.canvas_item_add_triangle_array(on.get_canvas_item(), idx, v, col, uv, PackedInt32Array(), PackedFloat32Array(), pic("body").get_rid())

## 首尾爪皆以朝左、背在上为正；hand 为负则上下翻转。
func _part(on: Control, id: String, at: Vector2, angle: float, width: float, pin: Vector2, hand: float, dim: float) -> void:
	var t := pic(id)
	var s := Vector2(width, width * t.get_height() / t.get_width())
	on.draw_set_transform(at, angle, Vector2(1, hand))
	on.draw_texture_rect(t, Rect2(-s * pin, s), false, Color(dim, dim, dim))
	on.draw_set_transform(Vector2.ZERO)

## 长须：根粗梢细，拖在身后起伏。
func _whisker(on: Control, from: Vector2, back: Vector2, up: Vector2, z: float, s: int, wide: float) -> void:
	var v := PackedVector2Array()
	var col := PackedColorArray()
	var idx := PackedInt32Array()
	var last := from
	for i in 22:
		var k := i / 21.0
		var p := from + back * k * 560 * z + up * (sin(_clock * 4.4 - k * 6.5 + s * 1.1) * 74 * k + (60 - s * 130) * sin(k * PI) - 30 * k) * z
		var t := (p - last).normalized() if i else -back
		var n := Vector2(-t.y, t.x) * wide * z * (1.0 - k * 0.92) * 0.5
		v.append(p + n)
		v.append(p - n)
		col.append(Color.WHITE)
		col.append(Color.WHITE)
		if i:
			idx.append_array([i * 2 - 2, i * 2 - 1, i * 2, i * 2, i * 2 - 1, i * 2 + 1])
		last = p
	RenderingServer.canvas_item_add_triangle_array(on.get_canvas_item(), idx, v, col, PackedVector2Array(), PackedInt32Array(), PackedFloat32Array(), _teal().get_rid())

static var _dot: Texture2D
## 须子无贴图，给它一小块青绿，走同一着色。
static func _teal() -> Texture2D:
	if _dot == null:
		var i := Image.create(4, 4, false, Image.FORMAT_RGBA8)
		i.fill(Color(0.1, 0.42, 0.42))
		_dot = ImageTexture.create_from_image(i)
	return _dot

func skip() -> void:
	_rush = true

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and _clock > 0.5:
		_rush = true

func _pause(t: float) -> void:
	var left := t
	while left > 0 and not _rush and is_inside_tree():
		await get_tree().process_frame
		left -= get_process_delta_time()

func _ramp(m: ShaderMaterial, what: String, a: float, b: float, t: float, trans := Tween.TRANS_CUBIC, ease_ := Tween.EASE_OUT) -> void:
	create_tween().tween_method(func(v): m.set_shader_parameter(what, v), a, b, t).set_trans(trans).set_ease(ease_)

func run() -> void:
	Sfx.play("dragon", 0.0)
	_ramp(_sky.material, "show", 0.0, 1.0, 0.6, Tween.TRANS_SINE)
	_ramp(_sky.material, "zoom", 1.25, 1.0, 2.6, Tween.TRANS_SINE)
	# 群峰拔地而起
	for i in _hills.size():
		var x: Array = _hills[i]
		var home: Vector2 = x[1]
		x[1] = home + Vector2(0, size.y * 0.6)
		create_tween().tween_method(func(v): x[1] = v, x[1], home, 0.75 + i * 0.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for i in _banks.size():
		var x: Array = _banks[i]
		x[0].modulate.a = 0
		x[0].create_tween().tween_property(x[0], "modulate:a", 1.0, 0.7).set_delay(0.15 + i * 0.05)
	await _pause(2.35 if quality == "绝" else 2.6)
	if not is_inside_tree():
		return
	if not _rush:
		await _stare()

## 迎面一瞥：龙首自深处推到眼前，长须飘摆，目中金光一闪，而后化云。
func _stare() -> void:
	Sfx.buzz(90)
	_face = Control.new()
	_face.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_face.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_face)
	var t := pic("face")
	var p := UI.picture("", Vector2.ZERO)
	p.texture = t
	var w := size.x * 1.32
	p.size = Vector2(w, w * t.get_height() / t.get_width())
	p.position = Vector2((size.x - w) / 2, size.y * 0.86 - p.size.y)
	p.pivot_offset = p.size * Vector2(0.5, 0.7)
	var m := _gilt()
	m.set_shader_parameter("sway", 0.02)
	p.material = m
	var beard := Control.new()
	beard.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	beard.mouse_filter = MOUSE_FILTER_IGNORE
	var bm := _gilt()
	beard.material = bm
	var coil := _layer(0.18)
	coil.draw.disconnect(_paint.bind(coil))
	coil.reparent(_face)
	coil.draw.connect(_coil.bind(coil))
	_face.add_child(beard)
	_face.add_child(p)
	beard.draw.connect(func():
		for s in [-1.0, 1.0]:
			_feeler(beard, p.position + p.pivot_offset + (p.size * Vector2(0.5 + s * 0.075, 0.845) - p.pivot_offset) * p.scale, s, p.scale.x))
	p.modulate.a = 0
	var tw := p.create_tween().set_parallel()
	tw.tween_property(p, "modulate:a", 1.0, 0.12)
	tw.tween_method(func(v):
		p.scale = Vector2.ONE * v
		beard.queue_redraw(), 0.35, 1.0, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain().tween_method(func(v):
		p.scale = Vector2.ONE * v
		p.rotation = sin(_clock * 1.7) * 0.016
		m.set_shader_parameter("nod", Vector2(sin(_clock * 1.9) * 0.016, sin(_clock * 2.6) * 0.01))
		coil.queue_redraw()
		beard.queue_redraw(), 1.0, 1.09, 1.5)
	# 破云而出：两团云自中间分向两侧，掠过眼前
	for i in 2:
		var veil := UI.picture("", Vector2.ZERO)
		veil.texture = pic(["cloud2", "cloud4"][i])
		veil.size = Vector2(size.x, size.x * veil.texture.get_height() / veil.texture.get_width())
		veil.pivot_offset = veil.size / 2
		veil.position = Vector2((i - 0.5) * size.x * 0.5, size.y * (0.52 - i * 0.16))
		veil.material = _gilt()
		_face.add_child(veil)
		var part := veil.create_tween().set_parallel()
		part.tween_property(veil, "position:x", (i * 2 - 1) * size.x * 1.9, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		part.tween_property(veil, "scale", Vector2.ONE * 2.6, 0.6).from(Vector2.ONE * 1.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		part.tween_property(veil, "modulate:a", 1.0, 0.1).from(0.0)
	# 山退云淡，只留金天与近处两团云
	for x in [_back, _front] + _hills.map(func(h): return h[0]) + _banks.slice(0, _banks.size() - 3).map(func(h): return h[0]):
		x.create_tween().tween_property(x, "modulate:a", 0.0, 0.3)
	for x in _banks.slice(_banks.size() - 3):
		x[0].create_tween().tween_property(x[0], "modulate:a", 0.45, 0.3)
	await _pause(0.42)
	_ramp(m, "gleam", 0.0, 1.0, 0.18)
	_ramp(m, "sweep", -0.3, 1.7, 0.8, Tween.TRANS_SINE, Tween.EASE_IN_OUT)
	Sfx.play("legend", 0.0, -4.0)
	await _pause(0.75)
	if not is_inside_tree():
		return
	_ramp(m, "melt", 0.0, 1.0, 0.75, Tween.TRANS_SINE, Tween.EASE_IN)
	for x in [beard, coil, _sky] + _banks.map(func(b): return b[0]):
		x.create_tween().tween_property(x, "modulate:a", 0.0, 0.6)
	await _pause(0.08)

## 首后盘着的龙身，自右上绕到左下，缓缓游动。
func _coil(on: Control) -> void:
	var c := [Vector2(1.25, -0.1), Vector2(1.3, 0.62), Vector2(0.75, 1.12), Vector2(-0.3, 0.72)]
	var spine := []
	for i in 60:
		var k := i / 59.0
		var p: Vector2 = c[0].bezier_interpolate(c[1], c[2], c[3], k) * size
		var q: Vector2 = c[0].bezier_interpolate(c[1], c[2], c[3], k + 0.01) * size
		var t := (p - q).normalized()
		var n := Vector2(-t.y, t.x)
		spine.append([p + n * sin(k * 9 - _clock * 3.2) * 36, n, t, 2.1 * size.x / 1080.0, 0.3])
	_strip(on, spine, range(59, -1, -1), 30.0, _clock * 300)

## 正面的两根长须：自吻侧垂出，向外扬起再落下。
func _feeler(on: Control, from: Vector2, s: float, z: float) -> void:
	var v := PackedVector2Array()
	var col := PackedColorArray()
	var idx := PackedInt32Array()
	var last := from
	for i in 34:
		var k := i / 33.0
		var u := size.x / 1080.0 * z
		var p := from + Vector2(s * (sin(k * 2.5) * 430 + sin(_clock * 2.6 - k * 5) * 34 * k), -330 * sin(k * PI * 0.9) + 620 * k * k * k + cos(_clock * 2.2 - k * 6 + s) * 40 * k) * u
		var t := (p - last).normalized() if i else Vector2(s, -0.6).normalized()
		var n := Vector2(-t.y, t.x) * 30 * u * (1.0 - k * 0.93) * 0.5
		v.append(p + n)
		v.append(p - n)
		col.append(Color.WHITE)
		col.append(Color.WHITE)
		if i:
			idx.append_array([i * 2 - 2, i * 2 - 1, i * 2, i * 2, i * 2 - 1, i * 2 + 1])
		last = p
	RenderingServer.canvas_item_add_triangle_array(on.get_canvas_item(), idx, v, col, PackedVector2Array(), PackedInt32Array(), PackedFloat32Array(), _teal().get_rid())
