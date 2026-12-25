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
## 转身后所见的一面：退回本阵与溃逃时用
var _turn: Texture2D
var clash := false
var turned := false
var speed := 1.0
var _hit := -9999.0
var _hard := false
var _rout := -1.0
var _fleeing := 0
var _vel := Vector2.ZERO ## 冲阵的速度：各小队起步有先后，跑起来便拉开
var _was := Vector2.INF
## 倒地与奔逃的单人画，未备时以列阵图拆开代替
var _fall: Texture2D
var _down: Texture2D
var _run: Texture2D

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var side := "front" if foe else "back"
	_idle = UI.tex("res://art/battle/%s_%s.png" % [troop, side])
	_act = UI.tex("res://art/battle/%s_%s_act.png" % [troop, side])
	_turn = UI.tex("res://art/battle/%s_%s_act.png" % [troop, "back" if foe else "front"])
	_fall = _spare("fall")
	_down = _spare("down")
	_run = _spare("run_back" if foe else "run_front")

func _spare(kind: String) -> Texture2D:
	var p := "res://art/battle/%s_%s%s.png" % [troop, kind, "_foe" if foe else ""]
	return UI.tex(p) if ResourceLoader.exists(p) else null

## 按剩余兵力减员；倒下处留下残兵断戟。
func thin(left: float, full: float) -> void:
	var n := ceili(6.0 * left / maxf(full, 1)) if left > 0 else 0
	var gone := _shown - n
	# 全军覆没时约半数倒下，余者弃阵而逃
	if n == 0 and _shown > 0 and _rout < 0:
		_rout = Time.get_ticks_msec()
		_fleeing = maxi(_shown / 2, 1)
		gone = _shown - _fleeing
	for i in gone:
		_shown -= 1
		_fallen.append({"at": _slot(_shown), "t": Time.get_ticks_msec() + i * 70 / speed, "spin": randf_range(0.8, 1.25) * (1 if randf() > 0.5 else -1), "far": randf_range(26, 60)})
	_shown = n

## 受击：全队一晃，吃重时前排二人被掀翻再爬起。
func hit(hard: bool) -> void:
	_hit = Time.get_ticks_msec()
	_hard = hard

func _slot(i: int) -> Vector2:
	# 后排先补前排：越靠近敌军的位置越后减员
	var p: Vector2 = SLOTS[i]
	return Vector2(p.x, -p.y) if foe else p

func _process(d: float) -> void:
	if _was != Vector2.INF and d > 0:
		_vel = _vel.lerp((position - _was) / d, 1.0 - exp(-d * 16))
	_was = position
	queue_redraw()

func _tint(front: bool) -> Color:
	return (Color(1.2, 1.38, 1.75) if foe else Color(1.55, 1.4, 1.3)) * (1.0 if front else 0.85) + Color(0, 0, 0, 1)

func _figure(t: Texture2D, at: Vector2, angle: float, tint: Color, tall := 128.0) -> void:
	var s := Vector2(tall * t.get_width() / t.get_height(), tall)
	draw_set_transform(at + Vector2(0, 30), angle)
	draw_texture_rect(t, Rect2(Vector2(-s.x / 2, -s.y), s), false, tint)
	draw_set_transform(Vector2.ZERO)

## 一格画了三名士卒；倒地、受创与溃逃须各自动作，故拆开来画。
func _each(t: Texture2D, at: Vector2, tint: Color, pose: Callable, solo: Texture2D = null, tall := 128.0) -> void:
	var w := t.get_width() / 3.0
	var h := float(t.get_height())
	var k := 128.0 / h
	for m in 3:
		var p: Array = pose.call(m)
		if p[2] <= 0.0:
			continue
		draw_set_transform(at + Vector2((m - 1) * w * k, 30) + p[0], p[1])
		if solo != null:
			var s := Vector2(tall * solo.get_width() / solo.get_height(), tall)
			draw_texture_rect(solo, Rect2(Vector2(-s.x / 2, -s.y), s), false, Color(tint, tint.a * p[2]))
			continue
		draw_texture_rect_region(t, Rect2(-w * k / 2, -128, w * k, 128), Rect2(m * w, 0, w, h), Color(tint, tint.a * p[2]))
	draw_set_transform(Vector2.ZERO)

## 倒地：先被掀起，再仰面落下，片刻后只剩残兵断戟。
func _drop(f: Dictionary, now: float) -> void:
	var age: float = (now - f.t) * speed / 1000.0
	if age < 0:
		_figure(_idle, f.at, 0, _tint(f.at.y > 0))
		return
	var back := -1.0 if foe else 1.0
	var k := clampf(age / 0.42, 0, 1)
	var at: Vector2 = f.at + Vector2(f.spin * 22 * k, back * f.far * k - sin(k * PI) * 46)
	var fade := clampf(1.0 - (age - 1.6) / 1.2, 0, 1)
	if fade > 0:
		if k >= 1 and _down != null:
			_each(_idle, f.at, Color(_tint(false) * 0.8, fade), func(m): return [Vector2(f.spin * 26 * (1.0 if (m + int(f.far)) % 2 else -1.0), back * f.far * (0.6 + m * 0.3)), 0.0, 1.0], _down, 70.0)
		else:
			_each(_act if _act != null else _idle, f.at, Color(_tint(false) * lerpf(1.0, 0.7, k), fade), func(m):
				var q := clampf(age / 0.42 - m * 0.16, 0, 1)
				var way: float = f.spin * (1.0 if (m + int(f.far)) % 2 else -1.0)
				return [Vector2(way * 26 * q, back * f.far * q * (0.6 + m * 0.3) - sin(q * PI) * 52), way * (0.35 if _fall != null else 1.5) * q * q, 1.0], _fall, 122.0)
	if k >= 1 and age < 0.9:
		var z := (age - 0.42) / 0.48
		for i in 5:
			draw_circle(at + Vector2((i - 2) * 26 * (1 + z), 24), 12 + z * 22, Color(0.62, 0.52, 0.4, 0.4 * (1 - z)))
	var rest := clampf(1.0 - (age - 1.4) / 8.0, 0, 1) if age > 1.4 else 0.0
	if rest > 0:
		var b := UI.tex("res://art/map/broken.png")
		draw_texture_rect(b, Rect2(at + Vector2(-46, -20), Vector2(92, 92.0 * b.get_height() / b.get_width())), false, Color(0.75, 0.7, 0.65, rest * 0.8))

## 溃退：残部丢下旗帜，散乱奔向本阵。
func _flee(now: float) -> void:
	var age := (now - _rout) * speed / 1000.0 - 0.25
	var tone := Color("4f8fc4") if foe else Color("d8562f")
	var at := Vector2(-168, -40 if foe else 30)
	var fall := clampf((age + 0.25) / 0.5, 0, 1)
	if age < 2.4:
		draw_set_transform(at + Vector2(0, 40), fall * fall * 1.5)
		_cloth(Vector2(0, -40), Color(tone.darkened(0.2), 1.0 - clampf((age - 1.6) / 0.8, 0, 1)), int(now))
		draw_set_transform(Vector2.ZERO)
	var back := -1.0 if foe else 1.0
	for i in _fleeing:
		var run := maxf(age - i * 0.09, 0)
		var p := _slot(i) + Vector2(sin(i * 2.4 + 1) * 90 * run + sin(run * 6 + i) * 10, back * run * run * 260 + back * run * 60)
		var a := 1.0 - clampf((run - 0.7) / 0.6, 0, 1)
		if a <= 0:
			continue
		for j in 3:
			var z := fmod(run * 2.6 + j * 0.33, 1.0)
			draw_circle(p + Vector2(sin(j * 9.0) * 24, 24 - back * z * 50), 9 + z * 20, Color(0.62, 0.52, 0.4, 0.36 * (1 - z) * a))
		_each(_turn, p, Color(_tint(false), a), func(m): return [Vector2((m - 1) * run * 60, back * run * (m * 37 % 50) - absf(sin(run * 17 + i + m * 2)) * 15), sin(run * 13 + i + m) * (0.06 if _run != null else 0.16), 1.0], _run, 118.0)

func _draw() -> void:
	var now := Time.get_ticks_msec()
	if _idle == null:
		return
	for f in _fallen:
		_drop(f, now)
	if _rout >= 0:
		_flee(now)
	if _shown == 0:
		return
	var order := range(_shown)
	order.sort_custom(func(a, b): return _slot(a).y < _slot(b).y)
	var t := _turn if turned else _act if acting and _act != null else _idle
	# 我赤敌青，与衣甲同色：脚下一圈色晕，阵后一面旗
	var tone := Color("4f8fc4") if foe else Color("d8562f")
	draw_set_transform(Vector2(0, 14), 0, Vector2(1, 0.5))
	draw_circle(Vector2.ZERO, 196, Color(tone, 0.13))
	draw_arc(Vector2.ZERO, 196, 0, TAU, 56, Color(tone, 0.4), 4, true)
	draw_set_transform(Vector2.ZERO)
	_flag(Vector2(-168, -40 if foe else 30), tone, now)
	var back := -1.0 if foe else 1.0
	var hurt := (now - _hit) * speed / 1000.0
	for i in order:
		var p := _slot(i)
		var lean := 0.0
		var pace := _vel.length()
		if pace > 60:
			# 先后参差，马身起伏，向冲处倾身
			p -= _vel * (0.012 + 0.05 * fmod(i * 0.618, 1.0))
			p += _vel.orthogonal().normalized() * sin(now * speed / 130.0 + i * 2.3) * 7
			lean = clampf(_vel.x / 9000.0, -0.16, 0.16) + sin(now * speed / (70.0 if troop == "horse" else 55.0) + i * 1.9) * (0.05 if troop == "horse" else 0.03)
			for j in 3:
				var z := fmod(now * speed / 420.0 + j * 0.33 + i * 0.17, 1.0)
				draw_circle(p - _vel * 0.05 * (0.4 + z) + Vector2(sin(j * 9.0 + i) * 40, 26), 10 + z * 26, Color(0.6, 0.5, 0.38, 0.34 * (1 - z) * minf(pace / 700, 1)))
		if clash:
			# 近身：前后排轮番突刺
			var j := pow(maxf(sin(now * speed / 62.0 + i * 2.1), 0), 3)
			p += Vector2(sin(i * 5.0) * 8 * j, -back * 44 * j)
			lean = sin(i * 3.7) * 0.12 * j
		draw_set_transform(p + Vector2(0, 6), 0, Vector2(1, 0.34))
		draw_circle(Vector2.ZERO, 62, Color(0.04, 0.03, 0.02, 0.3))
		draw_circle(Vector2.ZERO, 50, Color(0.04, 0.03, 0.02, 0.3))
		draw_set_transform(Vector2.ZERO)
		var step := absf(sin(now / (75.0 if acting else 420.0) + _phase + i * 1.3))
		p.y -= step * (9 if acting else 2)
		if hurt < 0.75:
			_each(t, p, _tint(p.y > 0), func(m):
				var one: int = i * 3 + m
				var k := maxf(hurt - (one * 7 % 9) * 0.02, 0)
				var kick := sin(clampf(k / 0.34, 0, 1) * PI) * (1.0 if _hard else 0.6)
				var tip := sin(clampf(k / 0.6, 0, 1) * PI) if _hard and one % 4 == 1 else 0.0
				var way := 1.0 if one % 2 else -1.0
				return [Vector2(sin(one * 7.3) * 14, back * 26) * kick, way * (0.24 * kick + 1.15 * tip), 1.0])
		else:
			_figure(t, p, lean, _tint(p.y > 0))
	if dust > 0:
		for i in 14:
			var life := fmod(now / 620.0 + i * 0.137, 1.0)
			draw_circle(Vector2(sin(i * 7.7) * 150, back * (30 + life * 90)), 14 + life * 34, Color(0.6, 0.5, 0.38, 0.32 * (1 - life) * dust))

## 阵侧军旗，随风而动。
func _flag(at: Vector2, tone: Color, now: int) -> void:
	_cloth(at, tone, now)

func _cloth(at: Vector2, tone: Color, now: int) -> void:
	draw_line(at + Vector2(0, 40), at + Vector2(0, -104), Color(Color("2a1c12"), tone.a), 7, true)
	draw_line(at + Vector2(-1, 38), at + Vector2(-1, -102), Color(Color("8a6a40"), tone.a), 3, true)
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
