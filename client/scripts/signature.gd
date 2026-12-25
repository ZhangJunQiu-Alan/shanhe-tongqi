class_name Signature extends Control
## 名将专属战法的战场演出。特写过后在阵前铺开，演到落招的一刻便交还战局，余韵自行散去。

const BEAT := {"skill1": 1.0, "skill4": 0.62, "skill6": 0.85, "skill7": 0.95, "skill8": 0.95, "skill14": 0.55, "skill25": 0.95, "skill26": 0.8, "skill27": 1.0, "skill28": 0.95, "skill30": 1.0, "skill53": 0.95, "skill89": 1.1,
	"skill2": 1.0, "skill5": 0.75, "skill12": 0.9, "skill15": 1.0, "skill17": 0.85, "skill18": 1.0, "skill29": 1.05, "skill31": 1.0, "skill32": 1.05, "skill54": 0.95, "skill96": 1.05}
const TAIL := 0.55
const NIGHT := Color(0.03, 0.025, 0.03)
var tactic := ""
var from := Vector2.ZERO
var foes: Array[Vector2] = []
var allies: Array[Vector2] = [] ## 得救治、得护盾的友军
var top := false ## 出手一方在上
var speed := 1.0
var shake := Callable()
var _t := 0.0
var _mid := Vector2.ZERO
var _up := -1.0
var _rng := RandomNumberGenerator.new()
var _seeds := PackedFloat32Array()
var _done := {}

static func has(id: String) -> bool:
	return BEAT.has(id)

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	size = get_parent().size
	texture_repeat = TEXTURE_REPEAT_ENABLED
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if allies.is_empty():
		allies.append(from)
	# 救治之术没有敌军可落，便以友军为中心
	var aim := foes if foes.size() else allies
	for p in aim:
		_mid += p / aim.size()
	# 环阵铺满全宽，须居中方不出画
	if tactic in ["skill7", "skill30", "skill89"]:
		_mid.x = size.x / 2
	_up = 1.0 if top else -1.0
	for i in 200:
		_seeds.append(randf())

func run() -> void:
	while is_inside_tree() and _t < BEAT[tactic]:
		await get_tree().process_frame

func _process(d: float) -> void:
	_t += d * speed
	if _t > BEAT[tactic] + TAIL:
		queue_free()
	queue_redraw()

func _draw() -> void:
	draw_set_transform(Vector2.ZERO)
	var out := clampf((_t - BEAT[tactic]) / TAIL, 0, 1)
	modulate.a = 1.0 - out * out
	call("_" + tactic)

# ---- 画具 ----
func _k(a: float, b: float) -> float:
	return clampf((_t - a) / (b - a), 0, 1)

func _s(i: int) -> float:
	return _seeds[i % 200]

func _once(key: String, at: float, what: Callable) -> void:
	if _t >= at and not _done.has(key):
		_done[key] = true
		what.call()

func _boom(key: String, at: float, sound: String, amount := 0.03, where := Vector2.INF) -> void:
	_once(key, at, func():
		Sfx.play(sound, 0.08, -3.0)
		if shake.is_valid():
			shake.call(_mid if where == Vector2.INF else where, amount))

func _shade(c: Color, a: float) -> void:
	draw_rect(Rect2(-60, -60, size.x + 120, size.y + 120), Color(c, a))

func _man(troop: String, at: Vector2, tall: float, tint := Color.WHITE, act := true, face := 0.0) -> void:
	# face：朝上为 -1，朝下为 1，缺省随出手方向
	var side := "front" if (face if face != 0.0 else _up) > 0 else "back"
	var t := UI.tex("res://art/battle/%s_%s%s.png" % [troop, side, "_act" if act else ""])
	if t == null:
		return
	var w := tall * t.get_width() / t.get_height()
	draw_set_transform(at, 0, Vector2(1, 0.36))
	draw_circle(Vector2.ZERO, tall * 0.4, Color(0.03, 0.02, 0.015, 0.35 * tint.a))
	draw_set_transform(Vector2.ZERO)
	draw_texture_rect(t, Rect2(at - Vector2(w / 2, tall * 0.92), Vector2(w, tall)), false, tint)

func _puff(at: Vector2, r: float, c: Color) -> void:
	draw_texture_rect(UI.tex("res://art/ui/glow.png"), Rect2(at - Vector2(r, r) * 1.7, Vector2(r, r) * 3.4), false, c)

## 贴着画作质地填面，免得一片死色。
func _slab(pts: PackedVector2Array, art: String, c: Color, zoom := 420.0, shift := Vector2.ZERO) -> void:
	var uv := PackedVector2Array()
	for p in pts:
		uv.append(p / zoom + shift)
	draw_colored_polygon(pts, c, uv, UI.tex(art))

func _ring(at: Vector2, r: float, c: Color, w: float) -> void:
	draw_set_transform(at, 0, Vector2(1, 0.46))
	# 里实外虚，免得像一道描线
	for i in 4:
		draw_arc(Vector2.ZERO, maxf(r, 1), 0, TAU, 72, Color(c, c.a * [0.1, 0.16, 0.26, 0.5][i]), w * [3.6, 2.2, 1.2, 0.45][i], true)
	draw_set_transform(Vector2.ZERO)

func _streak(a: Vector2, b: Vector2, w: float, c: Color) -> void:
	var n := (b - a).orthogonal().normalized() * w
	if n == Vector2.ZERO:
		return
	draw_polygon([a, b + n, b + (b - a).normalized() * w * 1.6, b - n], [Color(c, 0), c, c, c])

func _crack(at: Vector2, dir: Vector2, length: float, k: float, c: Color, seed_: int) -> void:
	var p := at
	var line := PackedVector2Array([p])
	var n := 9
	for i in n:
		if float(i) / n > k:
			break
		p += dir * length / n + dir.orthogonal() * (_s(seed_ + i) - 0.5) * length * 0.14
		line.append(p)
	if line.size() > 1:
		draw_polyline(line, Color(0.03, 0.015, 0.01, 0.9), 16)
		draw_polyline(line, c, 6)

func _blast(at: Vector2, k: float, r: float, seed_ := 0) -> void:
	if k <= 0 or k >= 1:
		return
	for i in 6:
		var a := i * TAU / 6 + _s(seed_ + i) * 2
		_puff(at + Vector2(cos(a), sin(a) * 0.6) * r * 0.5 * k - Vector2(0, k * r * 0.4), r * (0.3 + k * 0.45), Color(0.2, 0.17, 0.15, 0.8 * (1 - k)))
	for i in 5:
		var a := i * TAU / 5 + _s(seed_ + 40 + i)
		_puff(at + Vector2(cos(a), sin(a) * 0.7) * r * 0.42 * sqrt(k), r * (0.3 + k * 0.3), Color(1.0, 0.45, 0.12, 0.85 * pow(1 - k, 1.4)))
	_puff(at, r * (0.55 + k * 0.4), Color(1.0, 0.82, 0.45, pow(1 - k, 1.6)))
	_puff(at, r * 0.32, Color(1.3, 1.2, 1.0, pow(1 - k, 3)))
	for i in 9:
		var a := _s(seed_ + 20 + i) * TAU
		var p := at + Vector2(cos(a), sin(a) * 0.7) * r * 1.4 * k + Vector2(0, k * k * 70)
		draw_circle(p, 6 * (1 - k) + 1, Color(1, 0.74, 0.35, 1 - k))
	_ring(at, r * 1.7 * sqrt(k), Color(1, 0.8, 0.5, 0.7 * (1 - k)), 14)

func _fire(at: Vector2, tall: float, a: float) -> void:
	var t := UI.tex("res://art/map/fire.png")
	var h := tall * (1.0 + sin(_t * 21 + at.x) * 0.08)
	var w := h * t.get_width() / t.get_height()
	draw_texture_rect(t, Rect2(at - Vector2(w / 2, h * 0.88), Vector2(w, h)), false, Color(1.25, 1.1, 1, a))

func _o(a: float, b: float) -> float:
	return 1 - pow(1 - _k(a, b), 3)

## 贴一张画，at 为脚下中心。
func _pic(art: String, at: Vector2, tall: float, tint := Color.WHITE, flip := false, spin := 0.0) -> void:
	var t := UI.tex("res://art/%s.png" % art)
	var w := tall * t.get_width() / t.get_height()
	draw_set_transform(at, spin, Vector2(-1 if flip else 1, 1))
	draw_texture_rect(t, Rect2(-w / 2, -tall, w, tall), false, tint)
	draw_set_transform(Vector2.ZERO)

## 单独一骑或一卒：取方阵图前排居中一人。
func _solo(troop: String, at: Vector2, tall: float, tint := Color.WHITE, face := 0.0) -> void:
	var t := UI.tex("res://art/battle/%s_%s.png" % [troop, "front" if (face if face != 0.0 else _up) > 0 else "back"])
	var part := Rect2(t.get_width() * 0.335, t.get_height() * 0.26, t.get_width() * 0.33, t.get_height() * 0.74)
	var w := tall * part.size.x / part.size.y
	draw_set_transform(at, 0, Vector2(1, 0.36))
	draw_circle(Vector2.ZERO, w * 0.55, Color(0.03, 0.02, 0.015, 0.45 * tint.a))
	draw_set_transform(Vector2.ZERO)
	draw_texture_rect_region(t, Rect2(at - Vector2(w / 2, tall * 0.95), Vector2(w, tall)), part, tint)

## 横贯战场的一带水土：贴质地，两缘起伏渐隐。
func _band(y: float, half: float, art: String, c: Color, shift := Vector2.ZERO, soft := 0.35, wave := 10.0) -> void:
	var rows := [-1.0, soft - 1.0, 1.0 - soft, 1.0]
	wave = minf(wave, half * soft * 0.4) # 初起时极窄，浪高随之收小，免得上下缘相交
	for r in 3:
		var pts := PackedVector2Array()
		var tint := PackedColorArray()
		var uv := PackedVector2Array()
		for i in 44:
			var row := r if i < 22 else r + 1
			var x := lerpf(-60, size.x + 60, (i if i < 22 else 43 - i) / 21.0)
			var p := Vector2(x, y + rows[row] * half + sin(x * 0.011 + row * 2 + _t * 2.4) * wave)
			pts.append(p)
			tint.append(Color(c, 0.0 if row in [0, 3] else c.a))
			uv.append(p / 520 + shift)
		draw_polygon(pts, tint, uv, UI.tex(art))

## 一条河：泥沙打底，水色半透其上，两岸渐隐入地。
func _river(y: float, half: float, mud: Color, a: float, flow: float, wave := 10.0) -> void:
	_band(y, half, "res://art/terrain/sand.jpg", Color(mud, a), Vector2(flow * 0.6, 0), 0.4, wave)
	_band(y, half * 0.94, "res://art/terrain/water.jpg", Color(0.75, 0.68, 0.7, 0.3 * a), Vector2(flow, 0), 0.45, wave)
	for i in 24:
		var x := fposmod(_s(i) * size.x - flow * 520, size.x + 120) - 60
		var at := Vector2(x, y + (_s(i + 30) - 0.5) * half * 1.3)
		var w := 24 + 50 * _s(i + 7)
		draw_polyline_colors([at, at + Vector2(w * 0.5, -3), at + Vector2(w, 0)], [Color(1, 0.94, 0.82, 0), Color(1, 0.94, 0.82, 0.3 * a), Color(1, 0.94, 0.82, 0)], 3, true)

## 光点自阵中升起。
func _motes(at: Vector2, k: float, c: Color, seed_: int, n := 14) -> void:
	for i in n:
		var z := clampf(k * 1.5 - _s(seed_ + i) * 0.5, 0, 1)
		if z > 0 and z < 1:
			var p := at + Vector2((_s(seed_ + i + 30) - 0.5) * 330 + sin(z * 6 + i) * 16, (_s(seed_ + i + 60) - 0.3) * 130 - z * 280)
			_puff(p, 24, Color(c, 0.6 * sin(z * PI)))
			draw_circle(p, 5, Color(c.lightened(0.6), sin(z * PI)), true, -1, true)

func _rays(at: Vector2, r: float, spin: float, c: Color) -> void:
	draw_set_transform(at, spin)
	draw_texture_rect(UI.tex("res://art/ui/rays.png"), Rect2(-r, -r, r * 2, r * 2), false, c)
	draw_set_transform(Vector2.ZERO)

# ---- 曹操 · 令行千军：令旗次第落地，万卒踏阵而过 ----
func _skill1() -> void:
	_shade(Color(0.16, 0.03, 0.02), 0.34 * _k(0, 0.2))
	for r in 4:
		for i in 9:
			var k := _k(0.22 + r * 0.07, 0.98 + r * 0.07)
			if k > 0:
				var at := Vector2(size.x * (i + 0.5 + 0.35 * (r % 2)) / 9.2, lerpf(from.y, _mid.y - _up * 40, k * k * (3 - 2 * k)) - _up * r * 78)
				at.y += absf(sin(_t * 17 + i + r)) * -9
				_man("spear", at, 122, Color(1.35, 0.92, 0.78, 0.85 * minf(k * 5, 1)))
	for i in 5:
		var k := _k(i * 0.06, i * 0.06 + 0.16)
		if k <= 0:
			continue
		var at := Vector2(size.x * (0.07 + 0.2 * i), _mid.y - _up * (210 - absf(i - 2) * 44)) - Vector2(0, (1 - k * k) * 700)
		draw_line(at, at - Vector2(0, 230), Color("20140d"), 13)
		draw_line(at - Vector2(2, 0), at - Vector2(2, 230), Color("a47b43"), 5)
		var flag := PackedVector2Array()
		for j in 8:
			flag.append(at + Vector2(j * 19, -222 + sin(_t * 11 - j * 0.8 + i) * j * 1.6))
		for j in range(7, -1, -1):
			flag.append(at + Vector2(j * 19, -118 - j * 5 + sin(_t * 11 - j * 0.8 + i) * j * 1.6))
		draw_colored_polygon(flag, Color("a82a18"))
		draw_polyline(flag.slice(0, 8), Color("f0c070"), 5)
		_ring(at, 120 * _k(i * 0.06 + 0.14, i * 0.06 + 0.4), Color(0.9, 0.7, 0.45, 0.8 * (1 - _k(i * 0.06 + 0.14, i * 0.06 + 0.4))), 9)
		_boom("f%d" % i, i * 0.06 + 0.15, "stamp", 0.012)

# ---- 关羽 · 单刀赴约：一轮青月劈下，地裂至敌阵 ----
func _skill4() -> void:
	_shade(Color(0.01, 0.05, 0.05), 0.5 * _k(0, 0.15))
	var goal := foes[0]
	var k := _k(0.12, 0.5)
	var e := k * k * k
	var at := from.lerp(goal, e)
	var dir := (goal - from).normalized()
	if k > 0:
		_crack(from + dir * 60, dir, from.distance_to(goal), e, Color(0.55, 1, 0.82, 0.9), 3)
		var tilt := dir.angle() + PI / 2
		for g in 4:
			var ghost := from.lerp(goal, maxf(e - g * 0.07, 0))
			var pts := PackedVector2Array()
			var reach := 420.0 - g * 20
			for i in 25:
				var a := lerpf(-1.25, 1.25, i / 24.0)
				pts.append(ghost + Vector2(sin(a) * reach, -cos(a) * reach * 0.62 + reach * 0.42).rotated(tilt))
			for i in range(24, -1, -1):
				var a := lerpf(-1.25, 1.25, i / 24.0)
				pts.append(ghost + Vector2(sin(a) * reach, -cos(a) * reach * 0.62 + reach * 0.42 + 92 * cos(a * 1.25)).rotated(tilt))
			# 刃口雪亮，向后渐隐
			var tint := PackedColorArray()
			for i in pts.size():
				var a := sin((i if i < 25 else 49 - i) / 24.0 * PI)
				tint.append(Color(0.9, 1, 0.95, (1.0 - g * 0.24) * minf(a * 3, 1)) if i < 25 else Color(0.2, 0.75, 0.6, 0.05))
			if g == 0:
				_puff(ghost + dir * 120, 420, Color(0.3, 0.9, 0.7, 0.34))
			draw_polygon(pts, tint)
	_boom("hit", 0.5, "cut_slash", 0.08, goal)
	var z := _k(0.5, 1.1)
	if z > 0:
		_ring(goal, 520 * sqrt(z), Color(0.6, 1, 0.85, 1 - z), 22)
		for i in 7:
			_crack(goal, Vector2.from_angle(i * TAU / 7 + 0.3) * Vector2(1, 0.55), 270, z * 4, Color(0.55, 1, 0.82, 1 - z), i * 11)

# ---- 赵云 · 长坂往还：一骑白影穿阵三折 ----
func _skill6() -> void:
	_shade(Color(0.06, 0.08, 0.12), 0.42 * _k(0, 0.12))
	var way: Array[Vector2] = [from]
	var order := foes.duplicate()
	order.sort_custom(func(a, b): return a.x < b.x)
	for i in order.size():
		way.append(order[i] + Vector2(-190, 50 * _up))
		way.append(order[i] + Vector2(190, -50 * _up))
	way.append(Vector2(size.x + 200, _mid.y))
	way.append(from + Vector2(260, 0))
	var full := 0.0
	for i in way.size() - 1:
		full += way[i].distance_to(way[i + 1])
	var spot := func(k: float) -> Vector2:
		var left: float = full * k
		for i in way.size() - 1:
			var step := way[i].distance_to(way[i + 1])
			if left <= step:
				return way[i].lerp(way[i + 1], left / maxf(step, 1))
			left -= step
		return way[-1]
	var k := _k(0.05, 0.9)
	for i in 26:
		var a: Vector2 = spot.call(maxf(k - i * 0.013, 0))
		var b: Vector2 = spot.call(maxf(k - (i + 1) * 0.013, 0))
		draw_line(a - Vector2(0, 44), b - Vector2(0, 44), Color(0.82, 0.92, 1, 0.5 * (1 - i / 26.0)), 46 * (1 - i / 26.0) + 2)
		draw_line(a - Vector2(0, 44), b - Vector2(0, 44), Color(1, 1, 1, 0.9 * (1 - i / 26.0)), 12 * (1 - i / 26.0) + 1)
	for i in 3:
		_man("horse", spot.call(maxf(k - i * 0.022, 0)), 190, Color(1.8, 1.9, 2.1, 1.0 - i * 0.36))
	for i in order.size():
		var hit := 0.05 + 0.85 * (0.2 + i * 0.19)
		_boom("p%d" % i, hit, "hit_horse", 0.025, order[i])
		var z := _k(hit, hit + 0.3)
		if z > 0 and z < 1:
			for j in 8:
				var d := Vector2.from_angle(j * TAU / 8 + i)
				_streak(order[i] + d * 40 * z, order[i] + d * (90 + 190 * z), 9 * (1 - z), Color(1, 1, 1, 1 - z))

# ---- 诸葛亮 · 石阵疑云：八卦铺地，巨石起于四周 ----
func _skill7() -> void:
	_shade(Color(0.01, 0.06, 0.07), 0.55 * _k(0, 0.25))
	var open := 1 - pow(1 - _k(0.05, 0.5), 3)
	var glow := Color(0.5, 0.64, 0.59, 0.55)
	_puff(_mid, 300 * open, Color(0.03, 0.08, 0.07, 0.4))
	for r in [440.0, 414.0, 236.0]:
		_ring(_mid, r * open, glow, 5)
	const GUA := [7, 3, 5, 1, 6, 2, 4, 0]
	for i in 8:
		var a := i * TAU / 8 + _t * 0.5
		var out_ := Vector2(cos(a), sin(a))
		for b in 3:
			var c := out_ * (272 + b * 45) * open
			var t := out_.orthogonal() * (62 + b * 10) * open
			var flat := Vector2(1, 0.46)
			if GUA[i] >> b & 1:
				draw_line(_mid + (c - t) * flat, _mid + (c + t) * flat, glow, 13)
			else:
				draw_line(_mid + (c - t) * flat, _mid + (c - t * 0.2) * flat, glow, 13)
				draw_line(_mid + (c + t * 0.2) * flat, _mid + (c + t) * flat, glow, 13)
	var stones := []
	for i in 12:
		var a := i * TAU / 12 + 0.2
		stones.append([_mid + Vector2(cos(a) * 440, sin(a) * 225), i])
	stones.sort_custom(func(x, y): return x[0].y < y[0].y)
	for x in stones:
		var i: int = x[1]
		var k := 1 - pow(1 - _k(0.25 + _s(i) * 0.3, 0.6 + _s(i) * 0.3), 3)
		if k <= 0:
			continue
		var p: Vector2 = x[0]
		var w := 44.0 + _s(i + 30) * 26
		var h := (170 + _s(i + 60) * 130) * k
		var lean := (_s(i + 90) - 0.5) * 30
		# 石根压影，破土扬尘
		draw_set_transform(p + Vector2(10, 8), 0, Vector2(1, 0.34))
		for j in 4:
			draw_circle(Vector2.ZERO, w * (1.75 - j * 0.24), Color(0.01, 0.015, 0.015, 0.2 * k), true, -1, true)
		draw_set_transform(Vector2.ZERO)
		for j in 3:
			_puff(p + Vector2((j - 1) * w * (0.6 + k), 8 - k * 26), 54 + 40 * k, Color(0.52, 0.5, 0.44, 0.5 * (1 - k)))
		_slab([p + Vector2(-w, 6), p + Vector2(-w * 0.8 + lean, -h * 0.93), p + Vector2(-w * 0.1 + lean, -h), p + Vector2(w * 0.12, 16)], "res://art/terrain/rock.jpg", Color(0.64, 0.7, 0.67), 330, Vector2(_s(i), _s(i + 3)))
		_slab([p + Vector2(w * 0.12, 16), p + Vector2(-w * 0.1 + lean, -h), p + Vector2(w * 0.75 + lean, -h * 0.88), p + Vector2(w, 4)], "res://art/terrain/rock.jpg", Color(0.24, 0.29, 0.29), 330, Vector2(_s(i), _s(i + 3)))
		draw_polyline([p + Vector2(-w * 0.8 + lean, -h * 0.93), p + Vector2(-w * 0.1 + lean, -h), p + Vector2(w * 0.75 + lean, -h * 0.88)], Color(0.6, 0.68, 0.63, 0.7), 3)
		draw_line(p + Vector2(-w * 0.4 + lean * 0.6, -h * 0.7), p + Vector2(-w * 0.35 + lean * 0.3, -h * 0.3), Color(glow, 0.6 * k), 5)
		_boom("s%d" % (i % 4), 0.4 + (i % 4) * 0.1, "stamp", 0.014)
	for i in 14:
		var x := fmod(_s(i) * 1500 + _t * 260 * (0.6 + _s(i + 9)), 1500) - 200
		_puff(Vector2(x, _mid.y + (_s(i + 40) - 0.4) * 420), 150 + _s(i + 5) * 90, Color(0.75, 0.86, 0.84, 0.2 * _k(0.2, 0.7)))

# ---- 周瑜 · 东风纵火：风自东来，火墙横扫 ----
func _skill8() -> void:
	_shade(Color(0.12, 0.03, 0.0), 0.45 * _k(0, 0.2))
	for i in 34:
		var k := fmod(_t * (1.5 + _s(i)) + _s(i + 50), 1.0)
		var y := _mid.y + (_s(i + 20) - 0.5) * 760
		var x := lerpf(size.x + 420, -420, k)
		draw_line(Vector2(x, y + sin(k * 5 + i) * 24), Vector2(x + 260 + _s(i) * 200, y + sin(k * 5 + i + 0.6) * 24), Color(1, 0.86, 0.66, 0.32 * sin(k * PI)), 3 + _s(i + 3) * 4)
	var front := lerpf(size.x + 160, -120, _k(0.25, 0.95))
	for r in 3:
		for i in 13:
			var x := size.x * (i + 0.5 * (r % 2)) / 12.0
			var y := _mid.y - 90 + r * 80 + (_s(i + r * 13) - 0.5) * 50
			var age := clampf((x - front) / 190, 0, 1)
			if age > 0:
				_puff(Vector2(x - 30, y - 190), 74, Color(0.1, 0.07, 0.06, 0.36 * age))
				_fire(Vector2(x, y), 150 + 150 * age * (0.7 + _s(i + r) * 0.6), age)
	for i in 40:
		var k := fmod(_t * 1.3 + _s(i), 1.0)
		if size.x * _s(i + 70) > front:
			draw_circle(Vector2(size.x * _s(i + 70) - k * 170, _mid.y + 130 - k * 620), 4 + 5 * _s(i + 11), Color(1, 0.66, 0.25, 1 - k))
	_boom("a", 0.3, "burn", 0.02)
	_boom("b", 0.65, "burn", 0.03)

# ---- 吕布 · 辕门画戟：巨戟自天而落 ----
func _skill14() -> void:
	_shade(Color(0.1, 0.0, 0.0), 0.55 * _k(0, 0.15))
	var goal := foes[0] + Vector2(0, 20)
	var k := _k(0.12, 0.4)
	var at := goal - Vector2(60, 1500) * (1 - k * k * k)
	for i in 3:
		draw_line(at - Vector2(0, 200), at - Vector2(30 + i * 16, 900), Color(1, 0.35, 0.16, 0.2 * (1 - _k(0.4, 0.6))), 60 - i * 18)
	if k > 0:
		draw_line(at - Vector2(0, 150), at - Vector2(20, 860), Color("1c100b"), 32)
		draw_line(at - Vector2(6, 150), at - Vector2(26, 860), Color("9a3a22"), 13)
		var steel := Color("d9d4c8")
		draw_colored_polygon([at, at + Vector2(-34, -130), at + Vector2(-8, -240), at + Vector2(24, -130)], steel)
		draw_colored_polygon([at, at + Vector2(-34, -130), at + Vector2(-8, -240)], Color("7c7a76"))
		for s in [-1.0, 1.0]:
			var pts := PackedVector2Array()
			for i in 13:
				var a := lerpf(-1.1, 1.1, i / 12.0)
				pts.append(at + Vector2(s * (62 + cos(a) * 76), -215 + sin(a) * 135))
			for i in range(12, -1, -1):
				var a := lerpf(-1.1, 1.1, i / 12.0)
				pts.append(at + Vector2(s * (60 + cos(a) * 34), -215 + sin(a) * 118))
			draw_colored_polygon(pts, steel if s < 0 else Color("a8a49a"))
			draw_line(at + Vector2(s * 98, -215), at + Vector2(-8, -230), Color("6d6a66"), 17)
		draw_line(at + Vector2(-10, -255), at + Vector2(-60, -330), Color("b52a16"), 26)
	_boom("hit", 0.4, "skill_force", 0.1, goal)
	var z := _k(0.4, 1.0)
	if z > 0:
		for i in 10:
			_crack(goal, Vector2.from_angle(i * TAU / 10) * Vector2(1, 0.5), 360, z * 5, Color(1, 0.4, 0.18, 1 - z * 0.6), i * 9)
		_ring(goal, 620 * sqrt(z), Color(1, 0.62, 0.35, 1 - z), 26)
		for i in 12:
			_puff(goal + Vector2(cos(i * 0.52), sin(i * 0.52) * 0.46) * 420 * sqrt(z), 80, Color(0.6, 0.47, 0.36, 0.7 * (1 - z)))

# ---- 织田信长 · 三段轮射：三列齐发，硝烟相接 ----
func _skill25() -> void:
	_shade(Color(0.05, 0.05, 0.07), 0.4 * _k(0, 0.15))
	for r in 3:
		var at := 0.14 + r * 0.26
		var y := from.y + _up * (90 + (r - 1) * 74)
		for i in 9:
			_man("bow", Vector2(size.x * (i + 0.5) / 9, y), 124, Color(0.75, 0.72, 0.85, _k(0, 0.12)), _t > at - 0.1 and _t < at + 0.12)
		var k := _k(at, at + 0.14)
		var z := _k(at, at + 0.75)
		if k > 0:
			for i in 9:
				var muzzle := Vector2(size.x * (i + 0.5) / 9, y + _up * 62 - 40)
				var goal: Vector2 = foes[i % foes.size()] + Vector2((_s(i + r * 9) - 0.5) * 240, (_s(i + r * 7) - 0.5) * 120)
				if k < 1:
					draw_circle(muzzle, 40 * (1 - k), Color(1, 0.88, 0.55, 1 - k))
					_streak(muzzle.lerp(goal, maxf(k - 0.45, 0)), muzzle.lerp(goal, k), 6, Color(1, 0.85, 0.5))
				else:
					var q := _k(at + 0.14, at + 0.34)
					draw_circle(goal, 26 * (1 - q), Color(1, 0.72, 0.35, 1 - q))
				_puff(muzzle + Vector2(z * 40, _up * z * 90), 46 + z * 92, Color(0.8, 0.78, 0.74, 0.5 * (1 - z)))
		_boom("v%d" % r, at, "hit_bow", 0.02)
		_boom("w%d" % r, at + 0.02, "stamp", 0.02)

# ---- 亚历山大 · 伙伴铁骑：楔形骑阵贯穿敌军 ----
func _skill26() -> void:
	_shade(Color(0.13, 0.09, 0.02), 0.34 * _k(0, 0.15))
	var k := _k(0.05, 1.15)
	var head := from.lerp(_mid + (_mid - from) * 0.75, k * k * 0.75 + k * 0.25)
	var dir := (_mid - from).normalized()
	var side := dir.orthogonal()
	var ranks := []
	for r in 5:
		for i in r + 1:
			ranks.append(head - dir * r * 112 + side * (i - r / 2.0) * 128)
	ranks.sort_custom(func(a, b): return a.y < b.y)
	for p in ranks:
		for i in 3:
			var z := fmod(_t * 2.4 + _s(int(absf(p.x)) + i * 7), 1.0)
			_puff(p - dir * (40 + z * 120) + side * (_s(i + 12) - 0.5) * 70, 30 + z * 54, Color(0.76, 0.63, 0.43, 0.42 * (1 - z)))
	for p in ranks:
		_man("horse", p - Vector2(0, absf(sin(_t * 15 + p.x)) * 16), 176, Color(1.65, 1.35, 0.95, minf(k * 8, 1)))
	for i in 3:
		_streak(head - dir * 620 + side * (i - 1) * 60, head + dir * 70, 26 - absf(i - 1) * 12, Color(1, 0.88, 0.5, 0.34))
	_boom("a", 0.12, "charge_horse", 0.015)
	_boom("b", 0.74, "hit_horse", 0.08)

# ---- 凯撒 · 临河一掷：骰子落定，军团踏河 ----
func _skill27() -> void:
	_shade(Color(0.03, 0.05, 0.1), 0.45 * _k(0, 0.2))
	var y := (from.y + _mid.y) / 2
	var open := 1 - pow(1 - _k(0, 0.35), 3)
	_river(y, 150 * open + 1, Color(0.46, 0.36, 0.25), open, -_t * 0.3)
	var land := _k(0.08, 0.52)
	var ground := from.lerp(Vector2(size.x / 2, y), land)
	var hop := _k(0.52, 0.78)
	var lift := absf(sin(land * PI * 2)) * 260 * (1 - land * 0.7) + absf(sin(hop * TAU)) * 40 * (1 - hop)
	var at := ground - Vector2(0, lift)
	var m := _k(0.5, 1.3)
	for r in 3:
		for i in 7:
			if m > 0:
				var p := Vector2(size.x * (i + 0.5) / 7, lerpf(from.y, _mid.y, m) - _up * r * 92)
				_man("shield", p - Vector2(0, absf(sin(_t * 14 + i)) * 8), 138, Color(1.6, 1.05, 0.85, minf(m * 6, 0.95)))
				if absf(p.y - y) < 90:
					for j in 4:
						_puff(p + Vector2((j - 1.5) * 30, 2 + sin(_t * 12 + i + j) * 5), 20, Color(0.8, 0.76, 0.66, 0.34))
	var spin := (1 - land) * 13
	var s := 74.0
	# 着地处影子最实，跃起则散
	draw_set_transform(ground + Vector2(6, s * 0.96), 0, Vector2(1, 0.3))
	for i in 5:
		draw_circle(Vector2.ZERO, s * (1.35 - i * 0.13) * (1 + lift / 400), Color(0.02, 0.015, 0.01, 0.2 * (1 - minf(lift / 330, 0.8))), true, -1, true)
	draw_set_transform(at, spin + 0.2, Vector2.ONE)
	draw_rect(Rect2(-s + 8, -s + 12, s * 2, s * 2), Color("6d5a41"))
	draw_polygon([Vector2(-s, -s), Vector2(s, -s), Vector2(s, s), Vector2(-s, s)], [Color("fff6df"), Color("efe0c0"), Color("c2ab82"), Color("e2d0ab")])
	draw_rect(Rect2(-s, -s, s * 2, s * 2), Color("a08a63"), false, 6)
	for px in [-0.48, 0.48]:
		for py in [-0.55, 0.0, 0.55]:
			draw_circle(Vector2(px, py) * s, 14, Color("7d1f14"))
	draw_set_transform(Vector2.ZERO)
	var thud := _k(0.52, 0.95)
	if thud > 0:
		for i in 12:
			_puff(Vector2(size.x / 2, y + s * 0.8) + Vector2.from_angle(i * TAU / 12) * Vector2(1, 0.36) * 240 * sqrt(thud), 46 + 30 * thud, Color(0.78, 0.7, 0.56, 0.42 * (1 - thud)))
	_boom("dice", 0.3, "stamp", 0.01)
	_boom("fall", 0.52, "stamp", 0.04, Vector2(size.x / 2, y))
	_boom("go", 0.62, "charge_foot", 0.01)

# ---- 拿破仑 · 集群炮火 ----
func _skill28() -> void:
	_shade(Color(0.05, 0.05, 0.08), 0.42 * _k(0, 0.15))
	for i in 9:
		var at := 0.04 + i * 0.065
		var gun := Vector2(size.x * (0.1 + 0.1 * i), from.y + _up * 40)
		var goal: Vector2 = foes[i % foes.size()] + Vector2((_s(i) - 0.5) * 250, (_s(i + 9) - 0.5) * 130)
		var k := _k(at, at + 0.34)
		var z := _k(at, at + 0.7)
		if k > 0:
			if z < 0.25:
				draw_circle(gun, 62 * (1 - z * 4), Color(1, 0.8, 0.45, 1 - z * 4))
			_puff(gun + Vector2(0, _up * 60 * z), 50 + 90 * z, Color(0.82, 0.8, 0.77, 0.55 * (1 - z)))
		if k > 0 and k < 1:
			for j in 5:
				var q := maxf(k - j * 0.035, 0)
				var p := gun.lerp(goal, q) - Vector2(0, sin(q * PI) * 420)
				draw_circle(p, 19 - j * 3, Color(0.07, 0.06, 0.06, 1 - j * 0.2) if j == 0 else Color(1, 0.6, 0.25, 0.4 - j * 0.07))
		_blast(goal, _k(at + 0.34, at + 0.86), 150, i * 5)
		_boom("g%d" % i, at + 0.34, "burn" if i % 2 else "stamp", 0.028, goal)

# ---- 汉尼拔 · 雪岭合围：两翼绕至敌后，雪幕合拢 ----
func _skill30() -> void:
	_shade(Color(0.1, 0.15, 0.22), 0.42 * _k(0, 0.25))
	for i in 70:
		var k := fmod(_t * (0.5 + _s(i)) + _s(i + 60), 1.0)
		draw_circle(Vector2(size.x * _s(i + 20) + sin(_t * 3 + i) * 40 - k * 120, size.y * k), 3 + 6 * _s(i + 90), Color(0.95, 0.98, 1, 0.85))
	var men := []
	for s in [-1.0, 1.0]:
		for i in 11:
			var k := _k(0.05 + i * 0.028, 0.72 + i * 0.028)
			if k <= 0:
				continue
			# 先沿侧翼外掠，再折向敌阵之后
			var a := lerpf(PI / 2, -PI / 2 + i * 0.12, k * k * (3 - 2 * k))
			var p := _mid + Vector2(s * cos(a) * 460, -_up * sin(a) * (from.distance_to(_mid) * 0.8 if a > 0 else 250.0))
			men.append([p, "horse" if i < 4 else "shield", minf(k * 5, 1), _up if a > 0 else -_up])
	men.sort_custom(func(a, b): return a[0].y < b[0].y)
	for x in men:
		_man(x[1], x[0] - Vector2(0, absf(sin(_t * 14 + x[0].x)) * 9), 138, Color(1.1, 1.25, 1.5, x[2]), true, x[3])
	var z := _k(0.8, 1.3)
	if z > 0:
		_ring(_mid, 560 * (1 - z * 0.75), Color(0.85, 0.95, 1, 1 - z), 24)
	_boom("a", 0.1, "charge_horse", 0.01)
	_boom("b", 0.95, "hit_shield", 0.07)

# ---- 司马懿 · 鹰视待时：天色骤暗，双目忽开，鹰影掠下 ----
func _skill53() -> void:
	_shade(NIGHT, 0.86 * _k(0, 0.22) * (1 - 0.6 * _k(0.8, 1.0)))
	var open := _k(0.2, 0.36) * (1 - _k(0.66, 0.76))
	var eye := Vector2(size.x / 2, _mid.y - 40)
	if open > 0:
		for s in [-1.0, 1.0]:
			var c := eye + Vector2(s * 190, 0)
			var pts := PackedVector2Array()
			for i in 17:
				var x := lerpf(-1, 1, i / 16.0)
				pts.append(c + Vector2(x * 135, (-(1 - x * x) * 58 - x * s * 26) * open - 2))
			for i in range(16, -1, -1):
				var x := lerpf(-1, 1, i / 16.0)
				pts.append(c + Vector2(x * 135, ((1 - x * x) * 36 - x * s * 26) * open + 2))
			_puff(c, 230, Color(0.8, 0.45, 0.1, 0.3 * open))
			var iris := PackedColorArray()
			for i in pts.size():
				iris.append(Color("fbd070") if i % 17 > 4 and i % 17 < 12 else Color("7a3208"))
			draw_polygon(pts, iris)
			draw_circle(c + Vector2(0, -8), 38 * open, Color("8a3c0c"))
			draw_circle(c + Vector2(0, -8), 32 * open, Color("4a1c06"))
			draw_circle(c + Vector2(0, -8), 18 * open, Color("120805"))
			draw_circle(c + Vector2(-12, -20), 7 * open, Color(1, 0.97, 0.86))
	var k := _k(0.62, 1.0)
	if k > 0:
		var p := Vector2(lerpf(-300, size.x + 200, k), _mid.y - 420 + sin(k * PI) * 430)
		var beat := sin(_t * 9) * 40
		var bird := Color(0.02, 0.015, 0.02, 0.95)
		for s in [-1.0, 1.0]:
			draw_colored_polygon([p + Vector2(60, 0), p + Vector2(-20, s * 130 - beat), p + Vector2(-190, s * 330 - beat), p + Vector2(-150, s * 210), p + Vector2(-170, s * 170), p + Vector2(-110, s * 90), p + Vector2(-90, 0)], bird)
		draw_colored_polygon([p + Vector2(130, 6), p + Vector2(70, -34), p + Vector2(-200, -40), p + Vector2(-250, 0), p + Vector2(-200, 40), p + Vector2(70, 34)], bird)
		for i in 3:
			var a := Vector2(p.x - 900, _mid.y + (i - 1) * 86 - 60)
			_streak(a, Vector2(p.x - 60, _mid.y + (i - 1) * 86 + 30), 11, Color(0.78, 0.62, 1, 0.9 * (1 - _k(1.0, 1.4))))
	_boom("eye", 0.22, "omen", 0.01)
	_boom("claw", 0.84, "cut_slash", 0.07)

# ---- 成吉思汗 · 苍狼合猎：骑射环阵，箭落如雨 ----
func _skill89() -> void:
	_shade(Color(0.1, 0.07, 0.02), 0.4 * _k(0, 0.2))
	var open := 1 - pow(1 - _k(0, 0.35), 3)
	var men := []
	for i in 14:
		var a := i * TAU / 14 + _t * 2.6
		men.append([_mid + Vector2(cos(a) * lerpf(900, 465, open), sin(a) * lerpf(620, 265, open)), a, i])
	men.sort_custom(func(a, b): return a[0].y < b[0].y)
	for x in men:
		var p: Vector2 = x[0]
		for j in 2:
			var z := fmod(_t * 2 + _s(x[2] * 3 + j), 1.0)
			_puff(p + Vector2(sin(x[1]), -cos(x[1]) * 0.5) * (30 + z * 90), 26 + z * 46, Color(0.78, 0.66, 0.45, 0.42 * (1 - z)))
	for x in men:
		_man("horse", x[0] - Vector2(0, absf(sin(_t * 16 + x[2])) * 14), 150, Color(1.5, 1.25, 1.0, open), true, 1.0 if cos(x[1]) > 0 else -1.0)
	for i in 36:
		var at := 0.3 + _s(i) * 0.62
		var k := _k(at, at + 0.22)
		if k <= 0:
			continue
		var a := _s(i + 40) * TAU
		var src := _mid + Vector2(cos(a) * 440, sin(a) * 250 - 60)
		var goal: Vector2 = foes[i % foes.size()] + Vector2((_s(i + 80) - 0.5) * 240, (_s(i + 110) - 0.5) * 130)
		var p := src.lerp(goal, k) - Vector2(0, sin(k * PI) * 130)
		var q := src.lerp(goal, minf(k + 0.05, 1.0)) - Vector2(0, sin(minf(k + 0.05, 1.0) * PI) * 130)
		var dir := (q - p).normalized() if k < 0.95 else (goal - src).normalized().lerp(Vector2.DOWN, 0.5)
		draw_line(p - dir * 66, p, Color(0.86, 0.74, 0.52), 3, true)
		draw_line(p - dir * 66, p - dir * 54, Color(0.75, 0.25, 0.14), 6, true)
	_boom("a", 0.05, "charge_horse", 0.01)
	_boom("b", 0.45, "loose", 0.01)
	_boom("c", 0.7, "loose", 0.02)
	_boom("d", 1.05, "hit_bow", 0.05)

# ---- 刘备 · 携民渡水：暮色涉水，灯火相随，盾卒断后 ----
func _skill2() -> void:
	_shade(Color(0.03, 0.05, 0.12), 0.5 * _k(0, 0.2))
	var y := from.y + _up * 350
	var open := _o(0, 0.3)
	_river(y, 200 * open + 1, Color(0.3, 0.3, 0.4), open, -_t * 0.16)
	var folk := []
	for i in 5:
		folk.append([Vector2(size.x * (i + 0.5) / 5, y + _up * (190 + 26 * absf(i - 2.0))), "wall", i])
	for i in 26:
		var k := _k(_s(i) * 0.28, 0.66 + _s(i) * 0.4)
		var goal := allies[i % allies.size()] + Vector2((_s(i + 40) - 0.5) * 300, (_s(i + 80) - 0.3) * 130)
		var a := Vector2(lerpf(size.x * _s(i + 20), goal.x, 0.3), y + _up * (150 + 90 * _s(i + 60)))
		folk.append([a.lerp(goal, k), "folk", i])
	for i in 4:
		var side := 1.0 if i % 2 else -1.0
		var k := _k(0.02 + i * 0.05, 1.15 + i * 0.05)
		var goal := allies[i % allies.size()] + Vector2(side * 40, _up * 40)
		folk.append([Vector2(size.x / 2 + side * (620 - i * 40), y + _up * (40 - i * 46)).lerp(goal, k), "cart", i])
	folk.sort_custom(func(a, b): return a[0].y < b[0].y)
	var seen := _k(0, 0.18)
	for f in folk:
		var at: Vector2 = f[0]
		var i: int = f[2]
		var wet := absf(at.y - y) < 150
		if f[1] == "wall":
			_man("shield", at, 176, Color(1.0, 0.95, 1.05, seen), false)
			continue
		if wet:
			_ring(at, 34 + fmod(_t * 60 + i * 9, 26), Color(1, 0.86, 0.62, 0.4 * seen), 3)
		if f[1] == "cart":
			_pic("map/" + ("b_convoy" if i > 1 else "cart"), at + Vector2(0, 10), 150, Color(1, 0.9, 0.86, seen), (i % 2 == 1) != (i > 1))
		else:
			_folk(at - Vector2(0, absf(sin(_t * 9 + i)) * 6), 78 + 16 * _s(i + 90), i, seen)
		if i % 3 == 0 or f[1] == "cart":
			var lamp := at + Vector2(30, -44)
			_puff(lamp, 66, Color(1, 0.58, 0.2, 0.55 * seen))
			draw_circle(lamp, 9, Color(1, 0.88, 0.6, seen), true, -1, true)
			if wet:
				for j in 4:
					draw_line(at + Vector2(22 - j * 2, 22 + j * 16), at + Vector2(40 + j * 2, 22 + j * 16), Color(1, 0.7, 0.32, (0.7 - j * 0.15) * seen), 6)
	for i in allies.size():
		_puff(allies[i] - Vector2(0, 40), 210, Color(1, 0.8, 0.42, 0.5 * _k(0.72, 1.0)))
		_motes(allies[i], _k(0.66, 1.5), Color(0.78, 0.95, 0.5), i * 14)
	_boom("walk", 0.05, "charge_foot", 0.0)
	_boom("safe", 0.95, "hit_shield", 0.02)

## 百姓：有画用画，无画则以宽袍与斗笠的剪影代之。
func _folk(at: Vector2, h: float, i: int, a: float) -> void:
	var p := "res://art/map/folk%d.png" % (i % 8 + (1 if _up < 0 else 9))
	if ResourceLoader.exists(p):
		_pic(p.trim_prefix("res://art/").trim_suffix(".png"), at, h * 1.15, Color(1, 0.88, 0.8, a))
		return
	var coat: Color = [Color("6b4c32"), Color("47545c"), Color("6e3a2b"), Color("7d6a4c"), Color("434f3b")][i % 5]
	var hem := coat.darkened(0.55)
	draw_polygon([at + Vector2(-h * 0.2, 0), at + Vector2(-h * 0.13, -h * 0.68), at + Vector2(h * 0.13, -h * 0.68), at + Vector2(h * 0.2, 0)], [Color(hem, a), Color(coat, a), Color(coat.lightened(0.25), a), Color(coat.darkened(0.3), a)])
	draw_circle(at + Vector2(0, -h * 0.78), h * 0.1, Color(0.7, 0.5, 0.36, a), true, -1, true)
	if i % 3:
		draw_polygon([at + Vector2(-h * 0.23, -h * 0.8), at + Vector2(0, -h * 1.03), at + Vector2(h * 0.23, -h * 0.8)], [Color(0.4, 0.3, 0.17, a), Color(0.72, 0.58, 0.34, a), Color(0.85, 0.66, 0.38, a)])
	else:
		draw_circle(at + Vector2(0, -h * 0.85), h * 0.09, Color(0.1, 0.07, 0.06, a), true, -1, true)
		draw_circle(at + Vector2(h * 0.02, -h * 0.5), h * 0.15, Color(coat.lightened(0.15), a), true, -1, true)

# ---- 张飞 · 当桥一喝：一骑立于桥头，声浪掀水断桥 ----
func _skill5() -> void:
	_shade(Color(0.03, 0.04, 0.06), 0.6 * _k(0, 0.16))
	var goal := foes[0]
	var dir := (goal - from).normalized()
	var side := dir.orthogonal()
	var far := from.distance_to(goal)
	var y := lerpf(from.y, goal.y, 0.48)
	var open := _o(0, 0.18)
	var roar := _k(0.34, 0.75)
	_river(y, 270 * open + 1, Color(0.27, 0.29, 0.3), open, -_t * 0.3, 10 + 26 * sin(roar * PI))
	# 桥板：近处稳如磐石，远处随声浪迸飞
	for i in 17:
		var d := far * 0.2 + i * far * 0.036
		var burst := _k(0.4 + i * 0.012, 1.15) if i > 6 else 0.0
		var c := from + dir * d + side * (_s(i) - 0.5) * 10
		c += (dir * (120 + 260 * _s(i + 5)) + side * (_s(i + 9) - 0.5) * 760) * burst - Vector2(0, sin(burst * PI) * (220 + 160 * _s(i + 3)))
		var across := side.rotated(burst * (6 + 6 * _s(i + 11)) * (1 if i % 2 else -1))
		var along := across.orthogonal() * far * 0.0155
		var a := open * (1 - burst * burst)
		var w := across * (124 + _s(i + 14) * 14)
		var slip := UI.tex("res://art/ui/slip.png")
		draw_polygon([c - w - along + Vector2(0, 12), c + w - along + Vector2(0, 12), c + w + along + Vector2(0, 12), c - w + along + Vector2(0, 12)], [Color(0.05, 0.03, 0.02, a)])
		draw_polygon([c - w - along, c + w - along, c + w + along, c - w + along], [Color(0.8, 0.66, 0.54, a), Color(0.62, 0.5, 0.42, a), Color(0.5, 0.4, 0.34, a), Color(0.72, 0.6, 0.5, a)], [Vector2(0.15, 0.03), Vector2(0.15, 0.97), Vector2(0.85, 0.97), Vector2(0.85, 0.03)], slip)
	var man := from + dir * far * 0.3
	# 屏息一瞬，尘气内敛
	var hush := _k(0.1, 0.34)
	if hush < 1:
		for i in 16:
			var a := i * TAU / 16 + _s(i)
			var q := fmod(hush * 1.6 + _s(i + 4), 1.0)
			_streak(man - Vector2(0, 90) + Vector2.from_angle(a) * (380 - 300 * q), man - Vector2(0, 90) + Vector2.from_angle(a) * (320 - 290 * q), 5, Color(0.9, 0.86, 0.78, 0.5 * sin(q * PI)))
	_puff(man - Vector2(0, 90), 190 + 120 * sin(roar * PI), Color(1, 0.72, 0.42, 0.3 * hush + 0.4 * sin(roar * PI)))
	# 声浪：一重重弧形气墙推向敌阵
	for w in 6:
		var k := _k(0.34 + w * 0.05, 0.66 + w * 0.05)
		if k <= 0 or k >= 1:
			continue
		var r := lerpf(90, far * 0.86, k)
		var thick := 60 + 90 * k
		var pts := PackedVector2Array()
		var tint := PackedColorArray()
		for i in 42:
			var t := (i if i < 21 else 41 - i) / 20.0
			var a := lerpf(-0.62, 0.62, t)
			var out_ := dir.rotated(a)
			pts.append(man - Vector2(0, 60) * (1 - k) + out_ * (r + (thick if i < 21 else 0.0) + sin(a * 17 + w * 2 + _t * 30) * 12))
			tint.append(Color(1, 0.95, 0.84, 0.75 * (1 - k * k) * sin(t * PI)) if i < 21 else Color(0.8, 0.86, 0.95, 0.0))
		draw_polygon(pts, tint)
	# 桥侧水柱
	for i in 10:
		var at := 0.38 + (i / 2) * 0.05
		var z := _k(at, at + 0.5)
		if z > 0 and z < 1:
			var p := man + dir * (90 + (i / 2) * 105) + side * (210 + _s(i) * 120) * (1 if i % 2 else -1)
			var h := sin(z * PI) * (230 + 150 * _s(i + 20))
			for j in 10:
				var u := j / 9.0
				_puff(p + Vector2((_s(i * 9 + j) - 0.5) * 90 * u, -h * u + z * z * 60), 44 - u * 22, Color(0.8, 0.88, 0.92, 0.5 * (1 - z * z)))
			for j in 9:
				var u := _s(i * 7 + j)
				draw_circle(p + Vector2((_s(i + j * 5) - 0.5) * 190 * z, -h * (0.5 + 0.75 * u)), 3 + 4 * u, Color(0.93, 0.98, 1, 0.85 * (1 - z)), true, -1, true)
			for j in 5:
				_puff(p + Vector2((j - 2) * 34 * (0.4 + z), 6), 28, Color(0.85, 0.92, 0.95, 0.4 * (1 - z)))
	_solo("horse", man, 210, Color(1.35, 1.2, 1.1, open))
	draw_line(man + Vector2(66, -10), man + Vector2(96, -290), Color("1d120c"), 11, true)
	draw_line(man + Vector2(65, -10), man + Vector2(95, -290), Color("8d6238"), 5, true)
	draw_polygon([man + Vector2(84, -286), man + Vector2(98, -372), man + Vector2(110, -288)], [Color("7d7c78"), Color("fff8ea"), Color("b9b4a6")])
	var z := _k(0.68, 1.2)
	if z > 0:
		for i in 12:
			var a := dir.rotated((i - 5.5) * 0.2)
			_puff(goal + a * 340 * sqrt(z) - dir * 100, 92, Color(0.72, 0.66, 0.58, 0.55 * (1 - z)))
	_boom("roar", 0.34, "skill_force", 0.05, man)
	_boom("hit", 0.7, "stamp", 0.09, goal)

# ---- 马超 · 西凉突骑：黄沙卷草，两队铁骑自左右对穿敌阵 ----
func _skill12() -> void:
	_shade(Color(0.24, 0.15, 0.04), 0.4 * _k(0, 0.2))
	_band(_mid.y + 20, 400 * _o(0, 0.3) + 1, "res://art/terrain/steppe.jpg", Color(0.8, 0.66, 0.48, 0.42 * _k(0, 0.25)), Vector2.ZERO, 0.6, 16)
	for i in 46:
		var k := fmod(_t * (1.4 + _s(i)) + _s(i + 50), 1.0)
		var s := 1.0 if i % 2 else -1.0
		var p := Vector2(size.x / 2 - s * lerpf(700, -700, k), _mid.y + (_s(i + 20) - 0.5) * 760 + sin(k * 7 + i) * 30)
		draw_line(p, p + Vector2(s * (24 + 40 * _s(i + 3)), 10 * sin(k * 9 + i)), Color(0.96, 0.82, 0.48, 0.65 * sin(k * PI)), 4)
	var packs := []
	for i in 12:
		var s := 1.0 if i % 2 else -1.0
		var goal := foes[(i % 2) % foes.size()]
		var lane := (i / 2 % 3 - 1) * 96.0
		var at := 0.08 + (i / 2) * 0.052
		var k := _k(at, at + 0.72)
		if k <= 0 or k >= 1:
			continue
		# 斜掠入阵，擦着敌军折出另一侧
		var x := lerpf(-s * 380 + size.x * (0.0 if s > 0 else 1.0), s * 380 + size.x * (1.0 if s > 0 else 0.0), k)
		var near := 1 - clampf(absf(x - goal.x) / (size.x * 0.75), 0, 1)
		packs.append([Vector2(x, goal.y + lane - _up * 300 * (1 - near * (2 - near))), s, i])
	packs.sort_custom(func(a, b): return a[0].y < b[0].y)
	for p in packs:
		for j in 5:
			var z := fmod(_t * 2.6 + _s(p[2] * 5 + j), 1.0)
			_puff(p[0] - Vector2(p[1] * (70 + z * 260), 20 + z * 90 * _s(j + p[2])), 52 + z * 110, Color(0.86, 0.68, 0.38, 0.46 * (1 - z)))
	for p in packs:
		var at: Vector2 = p[0] - Vector2(0, absf(sin(_t * 15 + p[2])) * 16)
		_pic("map/cavalry", at + Vector2(0, 20), 205, Color(1.25, 1.12, 0.96), p[1] < 0)
		_streak(at + Vector2(p[1] * -40, -96), at + Vector2(p[1] * 190, -76), 3.5, Color(1, 0.93, 0.76, 0.8))
	# 沙尘缠住敌军马脚
	var drag := _k(0.5, 0.95)
	for f in foes:
		for i in 12:
			var a := i * TAU / 12 + _t * 5
			_puff(f + Vector2(cos(a) * 200, sin(a) * 74 - 10), 74, Color(0.9, 0.72, 0.42, 0.3 * drag))
	for i in foes.size():
		_boom("h%d" % i, 0.46 + i * 0.12, "hit_horse", 0.04, foes[i])
	_boom("go", 0.06, "charge_horse", 0.01)

# ---- 郭嘉 · 遗策定北：帛图展开，墨线直指敌营，灯尽而计成 ----
func _skill15() -> void:
	_shade(Color(0.03, 0.03, 0.06), 0.7 * _k(0, 0.2))
	var goal := foes[0]
	var a := from.y + _up * 60
	var b := lerpf(a, goal.y - _up * 150, _o(0.05, 0.42))
	var top_ := minf(a, b)
	var tall := absf(b - a)
	var left := size.x * 0.09
	var wide := size.x * 0.82
	var silk := UI.tex("res://art/ui/silk.png")
	draw_rect(Rect2(left + 14, top_ + 18, wide, tall), Color(0, 0, 0, 0.45))
	draw_texture_rect_region(silk, Rect2(left, top_, wide, tall), Rect2(40, 40, 640, 340 * clampf(tall / 900, 0.05, 1)), Color(0.94, 0.84, 0.68))
	for i in 2:
		var w := Rect2(left + (0 if i == 0 else wide - 34), top_, 34, tall)
		draw_rect(w, Color(0.36, 0.13, 0.08, 0.75))
	# 图上山川
	for i in 8:
		var p := Vector2(left + wide * ([0.8, 0.22, 0.86, 0.58, 0.14, 0.4, 0.84, 0.72][i] + (_s(i * 3) - 0.5) * 0.08), lerpf(a, goal.y - _up * 150, 0.14 + i * 0.1))
		var k := _k(0.18 + i * 0.03, 0.34 + i * 0.03) if (p.y - b) * _up < -60 else 0.0
		if k > 0:
			_pic("map/" + ["mountain0", "forest0", "mountain3", "mountain2"][i % 4], p + Vector2(0, 40), 120, Color(0.42, 0.34, 0.28, 0.6 * k))
	for i in 2:
		var y := a if i == 0 else b
		draw_rect(Rect2(left - 34, y - 21, wide + 68, 42), Color("170d08"))
		draw_texture_rect(UI.tex("res://art/ui/slab.png"), Rect2(left - 30, y - 18, wide + 60, 36), false, Color(1.9, 1.3, 1.0))
		draw_line(Vector2(left, y - 10), Vector2(left + wide, y - 10), Color(1, 0.8, 0.55, 0.35), 4)
		for x in [left - 40, left + wide + 40]:
			draw_circle(Vector2(x, y), 20, Color("8d6a33"), true, -1, true)
			draw_circle(Vector2(x - 5, y - 6), 8, Color("f0d28c"), true, -1, true)
	# 行军墨线，蜿蜒至敌营
	var spot := func(k: float) -> Vector2:
		return Vector2(from.x, a + _up * 40).lerp(goal, k) + Vector2(sin(k * TAU * 1.25) * 230 * sin(k * PI), 0)
	var run_ := _k(0.3, 0.86)
	var e := run_ * run_ * (3 - 2 * run_)
	for i in 60:
		if i / 60.0 > e:
			break
		var p: Vector2 = spot.call(i / 60.0)
		var q: Vector2 = spot.call((i + 1) / 60.0)
		var w := 13 + 8 * _s(i)
		draw_line(p, q, Color(0.07, 0.04, 0.04, 0.95), w, true)
		draw_circle(q, w / 2, Color(0.07, 0.04, 0.04, 0.95), true, -1, true)
		if i % 4 == 0:
			_puff(p, 30, Color(0.86, 0.2, 0.1, 0.3))
	if run_ > 0:
		for i in 3:
			var z := maxf(e - i * 0.055, 0)
			var p: Vector2 = spot.call(z)
			var ahead: Vector2 = spot.call(z + 0.02)
			_puff(p - Vector2(0, 40), 90, Color(1, 0.66, 0.3, 0.34))
			_pic("map/rider", p + Vector2(0, 14), 130 - i * 12, Color(1.15, 1.0, 0.95, 1 - i * 0.15), ahead.x < p.x)
	# 朱笔一圈
	var ring := _k(0.8, 1.0)
	if ring > 0:
		for w in 3:
			var pts := PackedVector2Array()
			for i in 40:
				if i / 39.0 > ring:
					break
				var t := i / 39.0 * (TAU + 0.5) - 1.9
				pts.append(goal + Vector2(cos(t) * (210 + i * 0.7 + w * 5), sin(t) * (124 + i * 0.5 + w * 3) - 30))
			if pts.size() > 1:
				draw_polyline(pts, Color(0.86, 0.14, 0.07, 0.75), 17 - w * 4, true)
		_puff(goal, 260, Color(0.9, 0.16, 0.08, 0.3 * ring))
	# 案上双灯，计成而灭
	var live := 1 - _k(0.84, 0.94)
	for s in [-1.0, 1.0]:
		var p := Vector2(size.x / 2 + s * (wide / 2 + 6), a - _up * 20)
		draw_rect(Rect2(p - Vector2(13, 96), Vector2(26, 100)), Color("d9c49a"))
		draw_rect(Rect2(p - Vector2(13, 96), Vector2(9, 100)), Color("8d7450"))
		_puff(p - Vector2(0, 116), 210 + 12 * sin(_t * 31), Color(1, 0.6, 0.24, 0.55 * live))
		_fire(p - Vector2(0, 92), 62, live)
		if live < 1:
			for j in 6:
				_puff(p - Vector2(sin(j + _t * 5) * 14, 110 + j * 34 * (1 - live)), 18 + j * 5, Color(0.75, 0.75, 0.8, 0.3 * (1 - live)))
	_boom("open", 0.06, "page", 0.0)
	_boom("ride", 0.32, "charge_horse", 0.0)
	_boom("seal", 0.97, "stamp", 0.06, goal)

# ---- 张辽 · 逍遥突阵：破晓八百骑，凿穿重重盾墙 ----
func _skill17() -> void:
	var dawn := _k(0.1, 0.8)
	_shade(Color(0.04, 0.06, 0.16).lerp(Color(0.3, 0.13, 0.03), dawn), 0.6 * _k(0, 0.12) * (1 - dawn * 0.45))
	_rays(from - Vector2(0, 60 * _up), 1150, _t * 0.2, Color(1, 0.62, 0.26, 0.6 * dawn))
	_puff(from, 460, Color(1, 0.6, 0.26, 0.45 * dawn))
	var k := _k(0.06, 0.85)
	var e := k * k * (1.6 - 0.6 * k)
	var span := _mid.y - from.y
	var front := from.y + span * (e * 1.12)
	var things := []
	for r in 4:
		for i in 11:
			var home := Vector2(size.x * (i + 0.5) / 11, from.y + span * (0.34 + r * 0.14))
			# 骑锋过处，盾墙向两侧掀开
			var off := home.x - size.x / 2
			var push := clampf(((front - home.y) * _up + 70) / 300, 0, 1) * clampf(1.25 - absf(off) / 420, 0, 1)
			var s := signf(off) if absf(off) > 5 else (1.0 if r % 2 else -1.0)
			things.append([home + Vector2(s * push * 250, _up * push * 60 - sin(push * PI) * 170), "shield", s * push * 1.9, 1 - push * 0.75])
	for i in 10:
		var row := i / 2
		var s := 1.0 if i % 2 else -1.0
		var y := front - _up * row * 138
		var beyond := clampf((y - lerpf(from.y, _mid.y, 0.8)) * _up / absf(span * 0.3), 0, 1)
		# 穿过盾墙后分作两股，各取一军
		var goal := foes[(i % 2) % foes.size()]
		things.append([Vector2(lerpf(size.x / 2 + s * (52 + row * 22), goal.x, beyond), y), "horse", 0.0, minf(k * 8, 1)])
	things.sort_custom(func(a, b): return a[0].y < b[0].y)
	for x in things:
		if x[1] == "horse" and (x[0].y - from.y) * _up > 0:
			for j in 2:
				var z := fmod(_t * 2.4 + _s(j + int(absf(x[0].x))), 1.0)
				_puff(x[0] - Vector2(0, _up * (30 + z * 90)), 34 + z * 56, Color(0.95, 0.72, 0.48, 0.34 * (1 - z)))
	for x in things:
		if x[1] == "shield":
			_pic("battle/shield_%s" % ("back" if _up > 0 else "front"), x[0], 118, Color(0.72, 0.78, 1.0, x[3] * _k(0, 0.1) * (1 - _k(0.95, 1.2))), false, x[2])
		elif (x[0].y - from.y) * _up > -60:
			_man("horse", x[0] - Vector2(0, absf(sin(_t * 16 + x[0].x)) * 14), 158, Color(1.6, 1.28, 0.95, x[3]))
	# 锋尖迸火
	var tip := Vector2(size.x / 2, front + _up * 40)
	if k < 0.9:
		_puff(tip - Vector2(0, 50), 150, Color(1, 0.8, 0.45, 0.5 * minf(k * 5, 1)))
		for i in 12:
			var z := fmod(_t * 5 + _s(i), 1.0)
			var d := Vector2.from_angle(_s(i + 9) * TAU)
			_streak(tip + d * 30 * z, tip + d * (60 + 170 * z), 6 * (1 - z), Color(1, 0.88, 0.6, (1 - z) * minf(k * 4, 1)))
	for i in foes.size():
		var z := _k(0.76 + i * 0.05, 1.25)
		if z > 0:
			for j in 11:
				var d := Vector2.from_angle(j * TAU / 11 + i) * Vector2(1, 0.6)
				_puff(foes[i] + d * 250 * sqrt(z), 74, Color(0.95, 0.7, 0.45, 0.5 * (1 - z)))
				_streak(foes[i] + d * 200 * z, foes[i] + d * (90 + 280 * z), 5 * (1 - z), Color(1, 0.85, 0.55, 1 - z))
	_boom("go", 0.05, "charge_horse", 0.01)
	for i in 3:
		_boom("w%d" % i, 0.38 + i * 0.12, "hit_shield", 0.03, Vector2(size.x / 2, from.y + span * (0.34 + i * 0.16)))

# ---- 陆逊 · 连营火计：夜色里营寨相连，火头一营一营窜过去 ----
func _skill18() -> void:
	_shade(Color(0.015, 0.02, 0.05), 0.76 * _k(0, 0.2))
	var camps := []
	for i in 9:
		camps.append(Vector2(size.x * (0.1 + i * 0.1), _mid.y + (76 if i % 2 else -86) + sin(i * 1.9) * 26))
	var lit := func(i: int) -> float: return 0.3 + i * 0.075
	# 营间栅道，火舌循之而走
	for i in 8:
		var k := _k(lit.call(i), lit.call(i + 1))
		for j in 7:
			var p: Vector2 = camps[i].lerp(camps[i + 1], j / 7.0)
			draw_line(p, p - Vector2(0, 34), Color(0.2, 0.13, 0.08, _k(0, 0.2)), 9)
			draw_line(p - Vector2(2, 0), p - Vector2(2, 34), Color(0.45, 0.31, 0.19, _k(0, 0.2)), 3)
		draw_line(camps[i] - Vector2(0, 22), camps[i + 1] - Vector2(0, 22), Color(0.3, 0.2, 0.12, _k(0, 0.2)), 6, true)
		if k > 0:
			for j in 8:
				if j / 8.0 < k:
					var p: Vector2 = camps[i].lerp(camps[i + 1], j / 8.0)
					_puff(p, 50, Color(1, 0.45, 0.1, 0.3))
					_fire(p, 62 + 30 * _s(i * 8 + j), 1)
			_puff(camps[i].lerp(camps[i + 1], k) - Vector2(0, 20), 80, Color(1, 0.75, 0.36, 0.9 * (1 - _k(lit.call(i + 1), lit.call(i + 1) + 0.1))))
	var order := range(9)
	order.sort_custom(func(a, b): return camps[a].y < camps[b].y)
	for i in order:
		var at: Vector2 = camps[i]
		var k := _k(lit.call(i), lit.call(i) + 0.22)
		var ash := _k(lit.call(i) + 0.15, lit.call(i) + 0.75)
		if k > 0:
			_puff(at - Vector2(0, 60), 210, Color(1, 0.42, 0.08, 0.5 * k))
			for j in 4:
				var z := fmod(_t * 0.8 + _s(i * 4 + j), 1.0)
				_puff(at - Vector2(-z * 90, 130 + z * 330), 60 + z * 90, Color(0.09, 0.07, 0.08, 0.5 * k * (1 - z)))
		_pic("map/camp", at + Vector2(0, 52), 172, Color(0.5, 0.56, 0.8).lerp(Color(1.5, 0.95, 0.6), k).lerp(Color(0.2, 0.13, 0.11), ash) * Color(1, 1, 1, _k(0, 0.18)))
		if k > 0:
			for j in 4:
				_fire(at + Vector2((j - 1.5) * 44, 30 - (j % 2) * 44), (84 + 74 * _s(i + j * 9)) * k * (1 - ash * 0.25), k)
	# 暗处掷来的火把
	for i in 3:
		var at := 0.05 + i * 0.05
		var k := _k(at, at + 0.27)
		if k > 0 and k < 1:
			for j in 7:
				var q := maxf(k - j * 0.035, 0)
				var p := from.lerp(camps[0] - Vector2(i * 20, 30), q) - Vector2(0, sin(q * PI) * (260 + i * 70))
				_puff(p, 46 - j * 5, Color(1, 0.6 - j * 0.05, 0.2, 0.8 - j * 0.11))
	for i in 60:
		var z := fmod(_t * (0.7 + _s(i) * 0.6) + _s(i + 9), 1.0)
		var x := size.x * _s(i + 70)
		if _t > lit.call(clampi(int((x / size.x - 0.05) * 10), 0, 8)) + 0.1:
			draw_circle(Vector2(x + sin(z * 7 + i) * 40, _mid.y + 90 - z * 680), 3 + 5 * _s(i + 11), Color(1, 0.7, 0.3, 1 - z), true, -1, true)
	_boom("a", 0.3, "burn", 0.015, camps[0])
	_boom("b", 0.6, "burn", 0.025)
	_boom("c", 0.95, "burn", 0.05)

# ---- 贞德 · 白旗在前：白旗引路，立定处天光洒落 ----
func _skill29() -> void:
	_shade(Color(0.1, 0.1, 0.17), 0.5 * _k(0, 0.2))
	var go := _o(0.0, 0.66)
	var base := Vector2(size.x / 2 - 130, lerpf(_mid.y - _up * 160, _mid.y + (_up * 170 if _up < 0 else 450.0), go)) # 在上方时旗须下移，免得被武将牌遮住
	var land := _k(0.62, 0.74)
	base.y -= sin(_k(0.5, 0.66) * PI) * 70
	var pole := 640.0
	var tip := base - Vector2(0, pole)
	var heart := tip + Vector2(210, 170)
	# 天光
	for i in 5:
		var x := size.x * (0.1 + 0.2 * i)
		var c := Color(1, 0.94, 0.74, (0.12 + 0.2 * land) * (0.7 + 0.3 * sin(_t * 3 + i * 2)))
		draw_polygon([Vector2(x + 190, -40), Vector2(x + 260, -40), Vector2(x + 60, _mid.y + 240), Vector2(x - 130, _mid.y + 240)], [c, c, Color(c, 0), Color(c, 0)])
	_rays(heart, 760 + 240 * land, _t * 0.25, Color(1, 0.9, 0.62, 0.35 + 0.5 * land))
	_puff(heart, 430, Color(1, 0.95, 0.8, 0.34 + 0.3 * land))
	# 士卒循旗而进
	var men := []
	for r in 2:
		for i in 6:
			var k := _o(0.06 + r * 0.06 + _s(i) * 0.08, 0.8 + _s(i) * 0.12)
			men.append(Vector2(size.x * (i + 0.5) / 6 + (r - 0.5) * 50, lerpf(_mid.y - _up * (330 + r * 80), _mid.y + _up * (70 - r * 96), k)))
	men.sort_custom(func(a, b): return a.y < b.y)
	for p in men:
		if p.y <= base.y:
			_man("spear", p - Vector2(0, absf(sin(_t * 14 + p.x)) * 9 * (1 - land)), 142, Color(1.35, 1.3, 1.25, 0.95 * _k(0, 0.2)), land < 1)
	draw_line(base, tip - Vector2(0, 30), Color("2a1c12"), 20, true)
	draw_line(base - Vector2(3, 0), tip - Vector2(3, 30), Color("c9a262"), 9, true)
	draw_polygon([tip + Vector2(-17, -30), tip + Vector2(0, -100), tip + Vector2(17, -30), tip + Vector2(0, -14)], [Color("b98a3a"), Color("fff3c4"), Color("e0b45c"), Color("8a6426")])
	var cloth := func(u: float, v: float) -> Vector2:
		return tip + Vector2(u * 560 + sin(_t * 8 - v * 2) * u * 12, v * 330 + sin(_t * 9 - u * 6.5 + v) * 34 * u + u * 26 - u * v * 60)
	var silk := UI.tex("res://art/ui/silk.png")
	var cell := func(u0: float, u1: float, v0: Vector2, v1: Vector2) -> void:
		var pts := PackedVector2Array([cloth.call(u0, v0.x), cloth.call(u1, v1.x), cloth.call(u1, v1.y), cloth.call(u0, v0.y)])
		var tint := PackedColorArray()
		for q in [Vector2(u0, v0.x), Vector2(u1, v1.x), Vector2(u1, v1.y), Vector2(u0, v0.y)]:
			var l: float = 1.16 + 0.24 * cos(_t * 9 - q.x * 6.5 + q.y) - q.y * 0.12
			tint.append(Color(l, l * 1.03, l * 1.13))
		draw_polygon(pts, tint, PackedVector2Array([Vector2(0.1 + u0 * 0.8, 0.12 + v0.x * 0.7), Vector2(0.1 + u1 * 0.8, 0.12 + v1.x * 0.7), Vector2(0.1 + u1 * 0.8, 0.12 + v1.y * 0.7), Vector2(0.1 + u0 * 0.8, 0.12 + v0.y * 0.7)]), silk)
	for i in 16:
		var u0 := i / 16.0
		var u1 := (i + 1) / 16.0
		if i < 11:
			cell.call(u0, u1, Vector2(0, 0.5), Vector2(0, 0.5))
			cell.call(u0, u1, Vector2(0.5, 1), Vector2(0.5, 1))
		else: # 燕尾
			var a0 := (u0 - 0.6875) / 0.3125
			var a1 := (u1 - 0.6875) / 0.3125
			cell.call(u0, u1, Vector2(a0 * 0.14, 0.5 - a0 * 0.2), Vector2(a1 * 0.14, 0.5 - a1 * 0.2))
			cell.call(u0, u1, Vector2(0.5 + a0 * 0.2, 1 - a0 * 0.14), Vector2(0.5 + a1 * 0.2, 1 - a1 * 0.14))
	for v in [0.05, 0.95]:
		var hem := PackedVector2Array()
		for i in 12:
			hem.append(cloth.call(i / 16.0, v))
		draw_polyline(hem, Color("d6a445"), 9, true)
	# 金百合
	for spot in [Vector2(0.2, 0.5), Vector2(0.48, 0.32), Vector2(0.48, 0.7)]:
		for pass_ in 2:
			for s in [-1.0, 1.0, 0.0]:
				for i in 15:
					var t := i / 14.0
					var q := Vector2(0, 0.12 - t * 0.32) if s == 0 else Vector2(s * (0.006 + 0.062 * pow(t, 0.8)), 0.1 - 0.2 * sin(t * 2.5))
					var r := 1.5 + (13.0 if s == 0 else 9.0) * sin(clampf(t * 0.9 + 0.1, 0, 1) * PI)
					draw_circle(cloth.call(spot.x + q.x, spot.y + q.y), r + (3 if pass_ == 0 else 0), Color("8a5f18") if pass_ == 0 else Color("e6b64e").lightened(0.25 * t), true, -1, true)
		draw_line(cloth.call(spot.x - 0.05, spot.y + 0.06), cloth.call(spot.x + 0.05, spot.y + 0.06), Color("d99f38"), 9, true)
	for p in men:
		if p.y > base.y:
			_man("spear", p - Vector2(0, absf(sin(_t * 14 + p.x)) * 9 * (1 - land)), 142, Color(1.35, 1.3, 1.25, 0.95 * _k(0, 0.2)), land < 1)
	var z := _k(0.7, 1.3)
	if z > 0:
		_ring(base, 700 * sqrt(z), Color(1, 0.95, 0.75, 1 - z), 22)
	for i in allies.size():
		_puff(allies[i] - Vector2(0, 50), 220, Color(1, 0.93, 0.68, 0.4 * land))
		_motes(allies[i], _k(0.68, 1.5), Color(1, 0.92, 0.62), i * 17, 18)
	for i in 22: # 白羽
		var q := fmod(_t * (0.35 + _s(i) * 0.3) + _s(i + 7), 1.0)
		var p := Vector2(size.x * _s(i + 31) + sin(q * 8 + i) * 50, _mid.y - 640 + q * 900)
		var d := Vector2.from_angle(sin(q * 9 + i) * 0.9) * 17
		draw_polygon([p - d, p + d.orthogonal() * 0.28, p + d, p - d.orthogonal() * 0.28], [Color(1, 1, 1, 0.2 * sin(q * PI)), Color(1, 1, 1, sin(q * PI)), Color(1, 1, 1, sin(q * PI)), Color(0.8, 0.84, 0.95, sin(q * PI))])
	_boom("go", 0.03, "charge_foot", 0.0)
	_boom("plant", 0.68, "stamp", 0.035, base)

# ---- 萨拉丁 · 沙海仁心：沙丘如潮压向敌阵，身后涌出一泓清泉 ----
func _skill31() -> void:
	_shade(Color(0.03, 0.05, 0.14), 0.62 * _k(0, 0.2))
	var span := _mid.y - from.y
	var ridges := []
	for r in 4:
		var k := _k(0.04 + r * 0.05, 0.98 + r * 0.05)
		ridges.append([from.y + span * lerpf(0.16 - r * 0.05, 0.94 - r * 0.2, k * k * (3 - 2 * k)), r, k])
	ridges.sort_custom(func(a, b): return a[0] < b[0])
	var sand := UI.tex("res://art/terrain/sand.jpg")
	for x in ridges:
		var y: float = x[0]
		var r: int = x[1]
		var k: float = x[2]
		var h := (130 + 170 * sin(minf(k * 1.1, 1) * PI * 0.62)) * minf(k * 4, 1)
		var crest := PackedVector2Array()
		var ph := r * 1.7 + _t * 1.3
		for i in 25:
			var u := i / 24.0
			crest.append(Vector2(lerpf(-60, size.x + 60, u), y - h * (0.62 + 0.26 * sin(u * 5.2 + ph) + 0.12 * sin(u * 11 - ph))))
		# 受光的一坡在上，背光的一坡向下隐入夜色
		for side in 2:
			var pts := PackedVector2Array(crest)
			var tint := PackedColorArray()
			var uv := PackedVector2Array()
			for i in 25:
				tint.append(Color(1.12, 0.92, 0.66) if side == 0 else Color(0.62, 0.5, 0.46))
			for i in range(24, -1, -1):
				var low := crest[i] + Vector2(-54 if side else 0, h * (0.42 + 0.2 * sin(i * 0.8 + ph)) if side else h * 1.15 + 60)
				pts.append(low)
				tint.append(Color(0.78, 0.6, 0.44, 0.0) if side == 0 else Color(0.5, 0.4, 0.42, 0.1))
			for p in pts:
				uv.append(Vector2(p.x / 560 + r * 0.3, (p.y - y) / 420))
			draw_polygon(pts, tint, uv, sand)
		draw_polyline(crest, Color(1, 0.93, 0.74, 0.32), 3, true)
		for i in 16:
			var z := fmod(_t * 2 + _s(i + r * 16), 1.0)
			var c := crest[int(_s(i + r * 9) * 24)]
			_puff(c + Vector2(z * 80, _up * z * 60 - 14), 20 + z * 40, Color(1, 0.88, 0.62, 0.4 * (1 - z)))
		if r == 0:
			for i in 7:
				var c := crest[2 + i * 3 + (1 if i > 3 else 0)]
				_man("horse", c - Vector2(0, absf(sin(_t * 14 + i)) * 12 - 16), 138, Color(1.45, 1.35, 1.2, minf(k * 5, 1)))
	var z := _k(0.86, 1.4)
	if z > 0:
		for f in foes:
			for i in 12:
				var d := Vector2.from_angle(i * TAU / 12 + _s(i)) * Vector2(1, 0.55)
				_puff(f + d * 260 * sqrt(z) - Vector2(0, 90 * z), 100, Color(0.95, 0.78, 0.5, 0.6 * (1 - z)))
	# 清泉映着新月
	var pool := _o(0.42, 0.85)
	if pool > 0:
		var at := Vector2(clampf(allies[0].x, 280, size.x - 290), allies[0].y + 26)
		_puff(at, 330 * pool, Color(0.35, 0.95, 0.75, 0.4 * pool))
		var rim := PackedVector2Array()
		var inner := PackedVector2Array()
		for i in 36:
			var a := i * TAU / 36
			var w := 1 + 0.07 * sin(a * 3 + 1) + 0.05 * sin(a * 5)
			rim.append(at + Vector2(cos(a) * 236, sin(a) * 100) * w * pool)
			inner.append(at + Vector2(cos(a) * 208, sin(a) * 82) * w * pool)
		_slab(rim, "res://art/terrain/meadow.jpg", Color(0.42, 0.55, 0.45), 420)
		_slab(inner, "res://art/terrain/water.jpg", Color(0.6, 0.72, 0.9), 380, Vector2(_t * 0.1, 0))
		var moon := PackedVector2Array()
		for i in 21:
			var a := lerpf(-1.9, 1.9, i / 20.0) + PI
			moon.append(at + Vector2(cos(a) * 48 + sin(_t * 6 + i) * 2, sin(a) * 34) * pool)
		for i in range(19, 0, -1):
			var a := lerpf(-1.9, 1.9, i / 20.0) + PI
			moon.append(at + Vector2(cos(a) * 30 + 17, sin(a) * 30.0) * pool)
		_puff(at, 80, Color(1, 0.98, 0.8, 0.5 * pool))
		draw_colored_polygon(moon, Color(1, 0.98, 0.84))
		for i in 2:
			var q := fmod(_t * 1.1 + i * 0.5, 1.0)
			_ring(at, 190 * q * pool, Color(0.9, 1, 1, 0.5 * (1 - q)), 4)
		_palm(at + Vector2(-206, -12), 250 * pool, -1)
		_palm(at + Vector2(196, 8), 300 * pool, 1)
		_motes(at, _k(0.75, 1.5), Color(0.6, 1, 0.8), 40)
	_boom("go", 0.05, "charge_horse", 0.0)
	_boom("sand", 0.5, "rout", 0.015)
	_boom("fall", 0.94, "skill_force", 0.06)

func _palm(at: Vector2, h: float, s: float) -> void:
	if h < 5:
		return
	var p := at
	for i in 9:
		var q := at + Vector2(s * pow((i + 1) / 9.0, 2) * h * 0.2, -(i + 1) / 9.0 * h * 0.78)
		draw_line(p, q, Color(0.2, 0.13, 0.08), h * (0.075 - i * 0.003), true)
		draw_line(p - Vector2(h * 0.01, 0), q - Vector2(h * 0.01, 0), Color(0.62, 0.45, 0.28), h * 0.026, true)
		p = q
	for i in 9:
		var a := lerpf(-3.5, 0.36, i / 8.0)
		var sway := sin(_t * 3 + i) * 0.05
		var spine := PackedVector2Array()
		for j in 7:
			var t := j / 6.0
			spine.append(p + Vector2(cos(a + sway) * t, sin(a + sway) * t + t * t * 0.55) * h * 0.42)
		for j in range(1, 7):
			var d := (spine[j] - spine[j - 1]).normalized()
			var w := h * 0.1 * sin(j / 6.4 * PI)
			var c := Color(0.12, 0.26, 0.17) if i % 2 else Color(0.23, 0.4, 0.23)
			draw_polygon([spine[j - 1], spine[j] + (d.orthogonal() * w - d * w * 0.3), spine[j], spine[j] - (d.orthogonal() * w + d * w * 0.3)], [c.darkened(0.3), c, c.lightened(0.25), c])
		draw_polyline(spine, Color(0.55, 0.68, 0.42), 2, true)

# ---- 李舜臣 · 龟船截浪：铁甲龟船横截怒涛，舷炮齐鸣 ----
func _skill32() -> void:
	_shade(Color(0.02, 0.05, 0.09), 0.55 * _k(0, 0.2))
	var y := lerpf(from.y, _mid.y, 0.5)
	var open := _o(0, 0.3)
	_river(y, 500 * open + 1, Color(0.17, 0.23, 0.28), open, -_t * 0.25, 18)
	# 敌方涌来的浪头，撞船而碎
	for r in 4:
		var k := fmod(_t * 0.9 + r * 0.25, 1.0)
		var wy := lerpf(y + _up * 400, y + _up * 70, k)
		var pts := PackedVector2Array()
		var tint := PackedColorArray()
		for i in 25:
			var x := lerpf(-40, size.x + 40, i / 24.0)
			pts.append(Vector2(x, wy - (34 + 60 * k) * absf(sin(x * 0.0085 + r * 1.3)) - 10))
			tint.append(Color(0.86, 0.97, 1, 0.8 * sin(k * PI) * open))
		for i in range(24, -1, -1):
			var x := lerpf(-40, size.x + 40, i / 24.0)
			pts.append(Vector2(x, wy + 26 + 12 * sin(x * 0.02 + r)))
			tint.append(Color(0.08, 0.32, 0.4, 0.0))
		draw_polygon(pts, tint)
	var k := _o(0.0, 0.95)
	var main_ := Vector2(lerpf(-460, size.x * 0.46, k), y)
	for i in 2:
		_turtle(Vector2(main_.x - 330 + i * 640 - (1 - k) * 200, y - 210 + i * 26), 0.42, Color(0.62, 0.7, 0.8, open), i)
	_turtle(main_, 1.08, Color(1, 1, 1, open), 5)
	# 舷炮
	for i in 8:
		var at := 0.44 + i * 0.045
		var z := _k(at, at + 0.5)
		var gun := main_ + Vector2(-270 + i * 71, -60)
		if z > 0:
			if z < 0.3:
				_puff(gun, 100 * (1 - z * 3), Color(1, 0.75, 0.35, 1 - z * 3.3))
				draw_circle(gun, 26 * (1 - z * 3.3), Color(1, 0.95, 0.75), true, -1, true)
			_puff(gun + Vector2(20 * z, _up * 90 * z), 44 + 90 * z, Color(0.85, 0.87, 0.88, 0.5 * (1 - z)))
		var goal := foes[i % foes.size()] + Vector2((_s(i) - 0.5) * 230, (_s(i + 9) - 0.5) * 110)
		var fly := _k(at, at + 0.26)
		if fly > 0 and fly < 1:
			for j in 5:
				var q := maxf(fly - j * 0.05, 0)
				var p := gun.lerp(goal, q) - Vector2(0, sin(q * PI) * 150)
				if j:
					_puff(p, 26 - j * 3, Color(1, 0.62, 0.26, 0.6 - j * 0.1))
				else:
					draw_circle(p, 15, Color(0.08, 0.07, 0.07), true, -1, true)
		var hit := _k(at + 0.26, at + 0.72)
		_blast(goal, hit, 118, i * 5)
		_boom("g%d" % i, at + 0.26, "burn" if i % 2 else "stamp", 0.022, goal)
	# 本阵得水幕为盾
	var wall := _k(0.7, 1.05)
	if wall > 0:
		for i in 22:
			var a := i * TAU / 22 + _t
			var p := from + Vector2(cos(a) * 200, sin(a) * 84)
			for j in 5:
				var h := j / 4.0
				_puff(p - Vector2(0, h * (120 + 40 * _s(i)) * wall), 34 - h * 14, Color(0.66, 0.86, 0.95, 0.34 * wall * (1 - h * 0.6)))
		_ring(from, 200, Color(0.8, 0.96, 1, 0.8 * wall), 9)
	_boom("sea", 0.05, "rout", 0.01)

## 龟船侧影，船首向右；原点在船身水线中央。
func _turtle(at: Vector2, s: float, tint: Color, seed_: int) -> void:
	var tilt := sin(_t * 3.2 + seed_) * 0.035
	var o := at + Vector2(0, sin(_t * 4 + seed_) * 9 * s)
	draw_set_transform(o, tilt, Vector2(s, s))
	draw_colored_polygon([Vector2(-330, 40), Vector2(-220, 66), Vector2(220, 66), Vector2(330, 36), Vector2(220, 24), Vector2(-240, 24)], Color(0.01, 0.05, 0.08, 0.5 * tint.a))
	# 船帆在后
	var sail := Color(0.86, 0.68, 0.46) * tint
	draw_line(Vector2(-40, -150), Vector2(-40, -430), Color(0.2, 0.13, 0.08) * tint, 11)
	var silk := UI.tex("res://art/ui/silk.png")
	var fill := 18 * sin(_t * 3)
	draw_polygon([Vector2(-150, -400), Vector2(64 + fill, -420), Vector2(86 + fill, -300), Vector2(70 + fill, -190), Vector2(-140, -196)], [sail, sail.darkened(0.12), sail.lightened(0.15), sail.darkened(0.35), sail.darkened(0.45)], [Vector2(0.1, 0.1), Vector2(0.9, 0.1), Vector2(0.9, 0.5), Vector2(0.9, 0.9), Vector2(0.1, 0.9)], silk)
	for i in 6:
		var q := i / 6.0
		draw_line(Vector2(lerpf(-150, -140, q), lerpf(-398, -200, q)), Vector2(lerpf(66, 72, q) + sin(q * PI) * 16 + fill, lerpf(-418, -196, q)), Color(0.3, 0.18, 0.1, 0.8 * tint.a), 5)
	# 船身
	var wood := Color(0.62, 0.42, 0.3) * tint
	var hull := PackedVector2Array([Vector2(-318, -96), Vector2(-300, -80), Vector2(286, -80), Vector2(322, -104), Vector2(270, 30), Vector2(236, 46), Vector2(-250, 46), Vector2(-286, 20)])
	var uv := PackedVector2Array()
	for p in hull:
		uv.append(Vector2((p.y + 104) / 150, p.x / 640 + 0.5))
	draw_polygon(hull, [wood, wood, wood.lightened(0.2), wood.lightened(0.3), wood.darkened(0.5), wood.darkened(0.65), wood.darkened(0.65), wood.darkened(0.5)], uv, UI.tex("res://art/ui/slip.png"))
	for i in 3:
		draw_line(Vector2(-300 + i * 9, -46 + i * 28), Vector2(300 - i * 12, -46 + i * 28), Color(0.13, 0.07, 0.04, 0.7 * tint.a), 4)
	# 铁甲背
	var dome := PackedVector2Array()
	var shine := PackedColorArray()
	var iron := Color(0.55, 0.62, 0.62) * tint
	for i in 21:
		var u := i / 20.0
		dome.append(Vector2(lerpf(-306, 296, u), -80 - pow(sin(u * PI), 0.62) * 118))
		shine.append(iron.lightened(0.35).lerp(iron.darkened(0.25), absf(u - 0.62) * 1.5))
	for i in range(20, -1, -1):
		dome.append(Vector2(lerpf(-306, 296, i / 20.0), -74))
		shine.append(iron.darkened(0.6))
	var duv := PackedVector2Array()
	for p in dome:
		duv.append(p / 300)
	draw_polygon(dome, shine, duv, UI.tex("res://art/terrain/rock.jpg"))
	for r in 3:
		var line := PackedVector2Array()
		for i in 21:
			var u := i / 20.0
			line.append(Vector2(lerpf(-306, 296, u), -80 - pow(sin(u * PI), 0.62) * (30 + r * 32)))
		draw_polyline(line, Color(0.08, 0.1, 0.1, 0.75 * tint.a), 4, true)
		for i in range(1 + r % 2, 20, 2):
			var p := line[i]
			draw_line(p, p - Vector2(0, 30), Color(0.08, 0.1, 0.1, 0.6 * tint.a), 3)
			draw_polygon([p + Vector2(-6, 2), p + Vector2(1, -30), p + Vector2(7, 2)], [Color(0.35, 0.36, 0.35) * tint, Color(1, 0.97, 0.88) * tint, Color(0.55, 0.55, 0.52) * tint])
	# 炮门与桨
	for i in 8:
		var p := Vector2(-250 + i * 66, -56)
		draw_rect(Rect2(p - Vector2(15, 13), Vector2(30, 26)), Color(0.04, 0.02, 0.02, tint.a))
		draw_rect(Rect2(p - Vector2(15, 13), Vector2(30, 26)), Color(0.72, 0.5, 0.26, tint.a), false, 4)
		var row := sin(_t * 8 + i * 0.25)
		var end := Vector2(-268 + i * 66 + row * 42, 78 + 10 * absf(row))
		draw_line(Vector2(-240 + i * 66, 6), end, Color(0.22, 0.13, 0.08, tint.a), 10, true)
		draw_line(Vector2(-242 + i * 66, 6), end - Vector2(2, 0), Color(0.66, 0.46, 0.28, tint.a), 4, true)
	# 龙首
	var gold := Color(0.66, 0.46, 0.2) * tint
	draw_polygon([Vector2(262, -78), Vector2(318, -150), Vector2(330, -214), Vector2(366, -222), Vector2(376, -166), Vector2(330, -84)], [gold.darkened(0.55), gold.darkened(0.2), gold, gold.lightened(0.2), gold.darkened(0.1), gold.darkened(0.5)])
	draw_polygon([Vector2(322, -196), Vector2(334, -244), Vector2(388, -246), Vector2(462, -214), Vector2(456, -196), Vector2(392, -192), Vector2(368, -170)], [gold.darkened(0.3), gold.lightened(0.15), gold.lightened(0.35), gold, gold.darkened(0.3), gold.darkened(0.5), gold.darkened(0.4)])
	draw_polygon([Vector2(366, -172), Vector2(396, -182), Vector2(444, -172), Vector2(436, -156), Vector2(376, -150)], [gold.darkened(0.3), gold, gold.lightened(0.1), gold.darkened(0.2), gold.darkened(0.5)])
	for i in 4:
		draw_polygon([Vector2(398 + i * 14, -196), Vector2(403 + i * 14, -182), Vector2(408 + i * 14, -197)], [Color(1, 0.97, 0.88) * tint])
	for i in 3:
		draw_polyline([Vector2(338 - i * 6, -236 + i * 18), Vector2(306 - i * 8, -262 + i * 22), Vector2(280 - i * 6, -258 + i * 26)], [Color(0.72, 0.2, 0.12), Color(0.9, 0.42, 0.18), Color(0.55, 0.14, 0.1)][i] * tint, 11 - i * 2, true)
	draw_circle(Vector2(384, -224), 7, Color(0.1, 0.04, 0.03, tint.a), true, -1, true)
	draw_circle(Vector2(386, -225), 3.5, Color(1, 0.75, 0.25, tint.a), true, -1, true)
	for i in 7: # 颈鳞
		var c := Vector2(312 + i * 6, -104 - i * 15)
		draw_arc(c, 13, -0.4, 2.2, 8, gold.darkened(0.55), 3, true)
		draw_arc(c + Vector2(21, 4), 12, -0.4, 2.2, 8, gold.darkened(0.55), 3, true)
	for i in 7: # 龙口吐烟
		var z := fmod(_t * 1.6 + i / 7.0, 1.0)
		_puff(Vector2(450 + z * 150, -182 - z * 46 + sin(z * 6) * 10), 16 + z * 46, Color(0.95, 0.72, 0.5, 0.6 * (1 - z) * tint.a).lerp(Color(0.8, 0.8, 0.8, 0.3 * (1 - z) * tint.a), z))
	# 船首劈浪
	for i in 16:
		var z := fmod(_t * 2.2 + _s(i + seed_), 1.0)
		var p := Vector2(300 - z * 130 * (1 + _s(i + 3)), 34 - sin(z * PI) * (30 + 110 * _s(i + 40)))
		_puff(p, 20 + 26 * z, Color(0.93, 0.99, 1, 0.75 * (1 - z) * tint.a))
	for i in 18:
		_puff(Vector2(-300 + i * 35, 52 + 8 * sin(_t * 9 + i * 1.7)), 24, Color(0.9, 0.98, 1, 0.42 * tint.a))
	draw_set_transform(Vector2.ZERO)

# ---- 孙策 · 江东立帜：轻舟竞渡，大旗掷上对岸 ----
func _skill54() -> void:
	_shade(Color(0.07, 0.06, 0.08), 0.42 * _k(0, 0.2))
	var span := _mid.y - from.y
	var open := _o(0, 0.25)
	_river(from.y + span * 0.4, absf(span) * 0.34 * open + 1, Color(0.42, 0.36, 0.32), open, _t * 0.14, 14)
	var boats := []
	for i in 7:
		var off := i - 3
		var k := _k(0.02 + absf(off) * 0.05, 0.66 + absf(off) * 0.06)
		boats.append([Vector2(size.x / 2 + off * 150 + sin(_t * 3 + i) * 6, from.y + span * lerpf(0.0, 0.66 - absf(off) * 0.03, k * (1.5 - 0.5 * k))), k, i])
	boats.sort_custom(func(a, b): return a[0].y < b[0].y)
	for b in boats:
		_boat(b[0], b[1], b[2], _t < 0.66 + absf(b[2] - 3) * 0.05)
	# 抢滩
	for i in 7:
		var off := i - 3
		var m := _k(0.66 + absf(off) * 0.05, 1.3)
		if m > 0:
			var a := Vector2(size.x / 2 + off * 150, from.y + span * 0.7)
			var goal := foes[i % foes.size()] + Vector2(off * 34, -_up * 120)
			_man("spear", a.lerp(goal, m) - Vector2(0, absf(sin(_t * 15 + i)) * 12), 134, Color(1.5, 1.1, 0.95, minf(m * 6, 1)))
	# 大旗掷过江去
	var fly := _k(0.3, 0.7)
	var spot := Vector2(size.x / 2, _mid.y - _up * 190)
	if fly > 0:
		var at := from.lerp(spot, fly) - Vector2(0, sin(fly * PI) * 420)
		var shake_ := sin(_k(0.7, 1.1) * 30) * 0.07 * (1 - _k(0.7, 1.1))
		if fly < 1:
			for j in 5:
				var q := maxf(fly - 0.05 * j, 0)
				_puff(from.lerp(spot, q) - Vector2(0, sin(q * PI) * 420 + 200), 120 - j * 16, Color(1, 0.4, 0.16, 0.36 - j * 0.06))
		else:
			_puff(spot - Vector2(0, 210), 360, Color(1, 0.46, 0.2, 0.42))
			_rays(spot - Vector2(0, 230), 480, _t * 0.3, Color(1, 0.72, 0.4, 0.5))
		_pic("map/flag", at + Vector2(0, 30), 440, Color(1.35, 1.12, 1.0), false, (1 - fly) * -2.4 + shake_)
	var z := _k(0.7, 1.25)
	if z > 0:
		_ring(spot, 560 * sqrt(z), Color(1, 0.72, 0.42, 1 - z), 24)
		for i in 9:
			_puff(spot + Vector2.from_angle(i * TAU / 9) * Vector2(1, 0.46) * 330 * sqrt(z), 84, Color(0.72, 0.56, 0.42, 0.6 * (1 - z)))
		_motes(from, z, Color(1, 0.72, 0.36), 70)
	_boom("row", 0.04, "charge_foot", 0.0)
	_boom("flag", 0.7, "stamp", 0.06, spot)
	_boom("cry", 0.74, "cheer", 0.0)

## 轻舟俯瞰：船头朝敌，舟上立卒，身后拖着水痕。
func _boat(at: Vector2, k: float, i: int, laden: bool) -> void:
	var f := Vector2(0, _up)
	if k > 0 and k < 1:
		for s in [-1.0, 1.0]:
			var c := Color(0.95, 0.98, 1, 0.7 * minf(k * 5, 1))
			draw_polygon([at + f * 96, at + Vector2(s * 58, _up * 10), at + Vector2(s * 120, -_up * 210), at + Vector2(s * 78, -_up * 190)], [c, Color(c, 0.5), Color(c, 0), Color(c, 0)])
		for j in 5:
			var z := fmod(_t * 3 + _s(i * 5 + j), 1.0)
			_puff(at + Vector2((_s(j + i) - 0.5) * 70, _up * (86 - z * 60)), 18 + z * 26, Color(1, 1, 1, 0.6 * (1 - z)))
	var a := minf(k * 6, 1)
	var hull := PackedVector2Array()
	var deck := PackedVector2Array()
	for j in 24:
		var t := (j if j < 12 else 23 - j) / 11.0
		var w := pow(sin(lerpf(0.42, PI, t)), 0.7) * (1.0 if j < 12 else -1.0)
		hull.append(at + Vector2(w * 58, _up * lerpf(-92, 118, t) + 12))
		deck.append(at + Vector2(w * 46, _up * lerpf(-82, 102, t)))
	var slip := UI.tex("res://art/ui/slip.png")
	var uv := PackedVector2Array()
	for p in deck:
		uv.append(Vector2((p.x - at.x) / 110 + 0.5, (p.y - at.y) / 220 + 0.5))
	draw_colored_polygon(hull, Color(0.13, 0.08, 0.05, a))
	draw_colored_polygon(deck, Color(0.86, 0.66, 0.52, a), uv, slip)
	draw_polyline(deck, Color(0.95, 0.72, 0.44, 0.8 * a), 5, true)
	if k < 1:
		var row := sin(_t * 13 + i)
		for s in [-1.0, 1.0]:
			for j in 2:
				var o := at + Vector2(s * 48, _up * (30 - j * 60))
				draw_line(o, o + Vector2(s * 62, _up * row * 34), Color(0.4, 0.26, 0.16, a), 7, true)
	if laden:
		_man("spear", at + Vector2(0, 34), 126, Color(1.4, 1.05, 0.92, a), false)

# ---- 居鲁士 · 万邦来归：琉璃城门洞开，四方之民披光而出 ----
func _skill96() -> void:
	_shade(Color(0.1, 0.06, 0.12), 0.52 * _k(0, 0.2))
	# 我方在下，城门在友军身后，人自门中出迎；在上则城门立于阵前，四方之民向门而归
	var base := Vector2(size.x / 2, _mid.y + (-250 if _up < 0 else 720))
	var rise := _o(0, 0.36)
	var open := _o(0.34, 0.8)
	var gold := Color(1, 0.8, 0.42)
	var tall := 560.0
	_rays(base - Vector2(0, 260), 1000, _t * 0.16, Color(gold, 0.65 * open))
	_puff(base - Vector2(0, 260), 560, Color(gold, 0.4 * open))
	draw_set_transform(base + Vector2(0, (1 - rise) * 90), 0, Vector2(1, rise))
	var lapis := Color(0.26, 0.42, 0.88, rise)
	var rock := "res://art/terrain/rock.jpg"
	_slab([Vector2(-300, 0), Vector2(-300, -tall * 0.84), Vector2(300, -tall * 0.84), Vector2(300, 0)], rock, lapis, 380)
	for x in 8:
		_slab([Vector2(-292 + x * 76, -tall * 0.84), Vector2(-292 + x * 76, -tall * 0.92), Vector2(-240 + x * 76, -tall * 0.92), Vector2(-240 + x * 76, -tall * 0.84)], rock, lapis, 380)
	for s in [-1.0, 1.0]:
		var l: float = s * 390.0
		draw_polygon([Vector2(l - 118, 0), Vector2(l - 104, -tall), Vector2(l + 104, -tall), Vector2(l + 118, 0)], [lapis.darkened(0.45), lapis.lightened(0.15), lapis.darkened(0.1), lapis.darkened(0.6)] if s < 0 else [lapis.darkened(0.6), lapis.darkened(0.1), lapis.lightened(0.15), lapis.darkened(0.45)], [Vector2(0, 1.4), Vector2(0, 0), Vector2(0.6, 0), Vector2(0.6, 1.4)], UI.tex(rock))
		for x in 4:
			_slab([Vector2(l - 104 + x * 56, -tall), Vector2(l - 104 + x * 56, -tall - 44), Vector2(l - 64 + x * 56, -tall - 44), Vector2(l - 64 + x * 56, -tall)], rock, lapis, 380)
		for r in 3:
			_rosette(Vector2(l, -tall * (0.14 + r * 0.2)), 40, rise)
	# 琉璃砖缝与金带
	for r in 17:
		var y := -tall * 0.84 * r / 17.0
		draw_line(Vector2(-504, y), Vector2(504, y), Color(0.03, 0.06, 0.2, 0.4 * rise), 2)
		for x in 17:
			draw_line(Vector2(-490 + x * 60 + (r % 2) * 30, y), Vector2(-490 + x * 60 + (r % 2) * 30, y - tall * 0.049), Color(0.03, 0.06, 0.2, 0.32 * rise), 2)
	for y in [tall * 0.8, tall * 0.7]:
		draw_line(Vector2(-498, -y), Vector2(498, -y), Color(0.5, 0.32, 0.1, rise), 14)
		draw_line(Vector2(-498, -y - 2), Vector2(498, -y - 2), Color(1, 0.82, 0.42, rise), 6)
	for x in 9:
		_rosette(Vector2(-264 + x * 66, -tall * 0.75), 17, rise)
	# 门洞
	var arch := func(w: float, h: float) -> PackedVector2Array:
		var pts := PackedVector2Array([Vector2(-w, 0)])
		for i in 19:
			var a := PI + i * PI / 18
			pts.append(Vector2(cos(a) * w, -h + sin(a) * w))
		pts.append(Vector2(w, 0))
		return pts
	draw_colored_polygon(arch.call(176, 208), Color(0.86, 0.62, 0.26, rise))
	draw_colored_polygon(arch.call(162, 208), Color(0.32, 0.18, 0.08, rise))
	var hole: PackedVector2Array = arch.call(150, 208)
	var light := PackedColorArray()
	for p in hole:
		light.append(Color(0.1, 0.05, 0.05).lerp(Color(1, 0.72, 0.32) if p.y < -180 else Color(1, 0.96, 0.8), open))
	draw_polygon(hole, light)
	# 铜门向两侧转开
	for s in [-1.0, 1.0]:
		var w := 150 * (1 - open * 0.86)
		var leaf := PackedVector2Array()
		var tint := PackedColorArray()
		var uv := PackedVector2Array()
		for p in hole:
			if p.x * s >= -0.01:
				leaf.append(Vector2(s * (150 - (150 - absf(p.x)) * w / 150), p.y))
		leaf.append(Vector2(s * (150 - w), 0))
		if s > 0:
			leaf.insert(0, Vector2(150 - w, 0))
			leaf.remove_at(leaf.size() - 1)
		for p in leaf:
			tint.append(Color(0.95, 0.66, 0.4, rise).darkened(0.5 * open))
			uv.append(Vector2(absf(p.x) / 150, -p.y / 360))
		draw_polygon(leaf, tint, uv, UI.tex("res://art/ui/slip.png"))
		for r in 4:
			for c in 2:
				draw_circle(Vector2(s * (150 - w * (0.28 + c * 0.45)), -50 - r * 66), 9 * (1 - open * 0.7), Color(1, 0.84, 0.46, rise), true, -1, true)
	draw_set_transform(Vector2.ZERO)
	# 金光铺地
	var c := Color(gold, 0.55 * open)
	draw_polygon([base + Vector2(-140, 0), base + Vector2(140, 0), Vector2(size.x + 60, base.y + 510), Vector2(-60, base.y + 510)], [c, c, Color(c, 0), Color(c, 0)])
	# 四方来人
	var crowd := []
	for i in 20:
		var at := 0.44 + _s(i) * 0.3
		var k := _k(at, at + 0.75)
		if k <= 0:
			continue
		var goal := allies[i % allies.size()] + Vector2((_s(i + 30) - 0.5) * 340, (_s(i + 60) - 0.4) * 170)
		var door := base + Vector2((_s(i + 9) - 0.5) * 200, 6)
		if _up < 0:
			crowd.append([door.lerp(goal, k), i, minf(k * 6, 1), 0.72 + 0.28 * k])
		else:
			crowd.append([Vector2(size.x * _s(i + 30), base.y + 300 + 160 * _s(i + 60)).lerp(door, k), i, minf(minf(k * 6, (1 - k) * 5), 1), 1 - 0.28 * k])
	crowd.sort_custom(func(a, b): return a[0].y < b[0].y)
	for x in crowd:
		var i: int = x[1]
		var p: Vector2 = x[0] - Vector2(0, absf(sin(_t * 10 + i)) * 7)
		if i % 5 == 0:
			_man(["spear", "bow", "shield", "horse"][i / 5], p, 140 * x[3], [Color(1.5, 1.2, 0.8, x[2]), Color(1.1, 1.4, 1.1, x[2]), Color(1.4, 1.0, 1.0, x[2]), Color(1.2, 1.2, 1.6, x[2])][i / 5], true, -_up)
		else:
			_folk(p, 104 * x[3], i, x[2])
	for s in [-1.0, 1.0]: # 驼队自两翼来
		var k := _o(0.2, 1.0)
		_pic("map/c_caravan", Vector2(size.x / 2 + s * lerpf(820, 400, k), _mid.y + 70 if _up < 0 else base.y + 170), 210, Color(1.1, 1, 0.92, k), s > 0)
	# 旧日枷锁寸寸崩断
	var snap := _k(0.76, 1.3)
	for i in allies.size():
		_puff(allies[i] - Vector2(0, 40), 230, Color(gold, 0.45 * _k(0.7, 1.0)))
		for j in 16:
			var a := j * TAU / 16
			var d := Vector2(cos(a), sin(a) * 0.42)
			var p := allies[i] + d * (190 + 260 * snap) - Vector2(0, sin(snap * PI) * 160 * _s(j + i))
			draw_set_transform(p, a + PI / 2 + snap * 9 * (_s(j) - 0.5), Vector2(1, 0.62))
			draw_arc(Vector2.ZERO, 25, 0.5 * snap, TAU - 1.4 * snap, 18, Color(0.07, 0.06, 0.09, _k(0.1, 0.3) * (1 - snap)), 13, true)
			draw_arc(Vector2(-1, -2), 25, 0.5 * snap, TAU - 1.4 * snap, 18, Color(0.52, 0.5, 0.56, _k(0.1, 0.3) * (1 - snap)), 5, true)
		draw_set_transform(Vector2.ZERO)
		if snap > 0:
			_ring(allies[i], 330 * sqrt(snap), Color(1, 0.88, 0.55, 1 - snap), 16)
		_motes(allies[i], _k(0.76, 1.55), Color(1, 0.85, 0.5), i * 19, 16)
	_boom("gate", 0.36, "open", 0.02, base)
	_boom("walk", 0.5, "charge_foot", 0.0)
	_boom("free", 0.8, "hit_shield", 0.03)

## 琉璃墙上的菊纹。
func _rosette(at: Vector2, r: float, a: float) -> void:
	draw_circle(at, r, Color(0.08, 0.14, 0.4, a), true, -1, true)
	for i in 10:
		var d := Vector2.from_angle(i * TAU / 10)
		draw_line(at + d * r * 0.3, at + d * r * 0.82, Color(0.98, 0.95, 0.86, a), r * 0.24, true)
	draw_circle(at, r * 0.3, Color(1, 0.76, 0.3, a), true, -1, true)
	draw_arc(at, r, 0, TAU, 28, Color(0.95, 0.72, 0.34, a), maxf(r * 0.12, 2), true)
