class_name Signature extends Control
## 名将专属战法的战场演出。特写过后在阵前铺开，演到落招的一刻便交还战局，余韵自行散去。

const BEAT := {"skill1": 1.0, "skill4": 0.62, "skill6": 0.85, "skill7": 0.95, "skill8": 0.95, "skill14": 0.55, "skill25": 0.95, "skill26": 0.8, "skill27": 1.0, "skill28": 0.95, "skill30": 1.0, "skill53": 0.95, "skill89": 1.1}
const TAIL := 0.55
const NIGHT := Color(0.03, 0.025, 0.03)
var tactic := ""
var from := Vector2.ZERO
var foes: Array[Vector2] = []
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
	for p in foes:
		_mid += p / foes.size()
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
	draw_arc(Vector2.ZERO, maxf(r, 1), 0, TAU, 72, c, w, true)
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
	draw_circle(at, r * (0.35 + k * 0.4), Color(1.0, 0.5, 0.14, 0.75 * pow(1 - k, 1.5)))
	draw_circle(at, r * (0.2 + k * 0.2), Color(1.0, 0.9, 0.62, pow(1 - k, 2.2)))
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
		var at := Vector2(size.x * (0.1 + 0.2 * i), _mid.y - _up * (210 - absf(i - 2) * 44)) - Vector2(0, (1 - k * k) * 700)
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
	var glow := Color(0.55, 0.95, 0.88, 0.85)
	for r in [470.0, 440.0, 250.0]:
		_ring(_mid, r * open, glow, 5)
	const GUA := [7, 3, 5, 1, 6, 2, 4, 0]
	for i in 8:
		var a := i * TAU / 8 + _t * 0.5
		var out_ := Vector2(cos(a), sin(a))
		for b in 3:
			var c := out_ * (290 + b * 48) * open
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
		stones.append([_mid + Vector2(cos(a) * 480, sin(a) * 235), i])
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
		_puff(p, 96, Color(0.6, 0.62, 0.56, 0.5 * (1 - k)))
		_slab([p + Vector2(-w, 6), p + Vector2(-w * 0.8 + lean, -h * 0.93), p + Vector2(-w * 0.1 + lean, -h), p + Vector2(w * 0.12, 16)], "res://art/terrain/rock.jpg", Color(0.95, 1.05, 1.0), 330, Vector2(_s(i), _s(i + 3)))
		_slab([p + Vector2(w * 0.12, 16), p + Vector2(-w * 0.1 + lean, -h), p + Vector2(w * 0.75 + lean, -h * 0.88), p + Vector2(w, 4)], "res://art/terrain/rock.jpg", Color(0.36, 0.44, 0.46), 330, Vector2(_s(i), _s(i + 3)))
		draw_polyline([p + Vector2(-w * 0.8 + lean, -h * 0.93), p + Vector2(-w * 0.1 + lean, -h), p + Vector2(w * 0.75 + lean, -h * 0.88)], Color(0.72, 0.9, 0.84), 4)
		draw_line(p + Vector2(-w * 0.4 + lean * 0.6, -h * 0.7), p + Vector2(-w * 0.35 + lean * 0.3, -h * 0.3), Color(glow, 0.9 * k), 6)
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
	var bank := PackedVector2Array()
	for i in 28:
		bank.append(Vector2(-40 + i * (size.x + 80) / 27.0, y - 96 * open + sin(i * 0.7 + _t * 2) * 9))
	for i in range(27, -1, -1):
		bank.append(Vector2(-40 + i * (size.x + 80) / 27.0, y + 96 * open + sin(i * 0.6 + _t * 2 + 1) * 9))
	if open > 0.02:
		_slab(bank, "res://art/terrain/water.jpg", Color(0.62, 0.55, 0.68, open), 520, Vector2(-_t * 0.35, 0))
		draw_polyline(bank.slice(0, 28), Color(0.85, 0.95, 0.95, 0.5 * open), 5, true)
		draw_polyline(bank.slice(28), Color(0.85, 0.95, 0.95, 0.5 * open), 5, true)
	for i in 22:
		var x := fmod(_s(i) * size.x + _t * 160, size.x)
		draw_line(Vector2(x, y + (_s(i + 30) - 0.5) * 140 * open), Vector2(x + 46, y + (_s(i + 30) - 0.5) * 140 * open), Color(0.86, 0.96, 0.96, 0.28 * open), 3)
	var land := _k(0.08, 0.52)
	var at := from.lerp(Vector2(size.x / 2, y), land) - Vector2(0, absf(sin(land * PI * 2)) * 260 * (1 - land * 0.7))
	var m := _k(0.5, 1.3)
	for r in 3:
		for i in 7:
			if m > 0:
				var p := Vector2(size.x * (i + 0.5) / 7, lerpf(from.y, _mid.y, m) - _up * r * 92)
				_man("shield", p - Vector2(0, absf(sin(_t * 14 + i)) * 8), 138, Color(1.6, 1.05, 0.85, minf(m * 6, 0.95)))
				if absf(p.y - y) < 90:
					_ring(p, 58, Color(0.9, 1, 1, 0.7), 5)
	var spin := (1 - land) * 13
	var s := 74.0
	draw_set_transform(at + Vector2(0, 60 * (1 - land)), 0, Vector2(1, 0.4))
	draw_circle(Vector2.ZERO, s * 0.9, Color(0, 0, 0, 0.4))
	draw_set_transform(at, spin + 0.2, Vector2.ONE)
	draw_rect(Rect2(-s + 8, -s + 12, s * 2, s * 2), Color("6d5a41"))
	draw_polygon([Vector2(-s, -s), Vector2(s, -s), Vector2(s, s), Vector2(-s, s)], [Color("fff6df"), Color("efe0c0"), Color("c2ab82"), Color("e2d0ab")])
	draw_rect(Rect2(-s, -s, s * 2, s * 2), Color("a08a63"), false, 6)
	for px in [-0.48, 0.48]:
		for py in [-0.55, 0.0, 0.55]:
			draw_circle(Vector2(px, py) * s, 14, Color("7d1f14"))
	draw_set_transform(Vector2.ZERO)
	_ring(Vector2(size.x / 2, y), 420 * _k(0.52, 0.9), Color(1, 0.88, 0.6, 1 - _k(0.52, 0.9)), 16)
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
			var p := _mid + Vector2(s * cos(a) * 480, -_up * sin(a) * (from.distance_to(_mid) * 0.8 if a > 0 else 250.0))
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
