class_name CityLife extends Control
## 城中生气：炊烟、行人、巡卒、灯火与飞鸟，随各建筑等级一样样添上。坐标以城池画为 0-1。

class Bubble extends Control:
	const SIDE := 144.0
	const SCALE := SIDE / 104.0
	var count: Label
	var full := false
	var number := -1

	func build(resource: String, show_count := true) -> void:
		size = Vector2.ONE * SIDE
		pivot_offset = size / 2
		mouse_filter = MOUSE_FILTER_IGNORE
		var icon := UI.icon(resource, 68 if show_count else 80)
		icon.size = icon.custom_minimum_size
		icon.position = size / 2 - icon.size / 2 - Vector2(0, 16 if show_count else 0)
		add_child(icon)
		if show_count:
			count = UI.label("", 32, UI.TEXT)
			count.size = Vector2(SIDE, 44)
			count.position.y = 80
			UI.center(count)
			add_child(count)

	## 互助的气泡：图标下写字，常亮。
	func plea(text: String) -> void:
		size = Vector2.ONE * SIDE
		pivot_offset = size / 2
		full = true
		var icon := UI.image(UI.tex("res://art/guild/i_help.png"), TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
		icon.size = Vector2(88, 88)
		icon.position = Vector2(SIDE / 2 - 44, 8)
		add_child(icon)
		count = UI.label(text, 30, Color("ffe9b8"))
		count.size = Vector2(SIDE, 44)
		count.position.y = 86
		UI.center(count)
		UI.outline(count, 7)
		add_child(count)

	func fill(amount: float, near_full: bool) -> void:
		var n := floori(amount)
		if number != n:
			number = n
			count.text = UI.num(n)
		if full != near_full:
			full = near_full
			queue_redraw()

	func _draw() -> void:
		var p := size / 2
		var metal := Color("dca748") if full else Color("978064")
		draw_set_transform(p - p * SCALE, 0, Vector2.ONE * SCALE)
		draw_circle(p + Vector2(0, 3), 51, Color(0.07, 0.04, 0.02, 0.55), true, -1, true)
		draw_circle(p, 49, Color("65471f") if full else Color("5a4632"), true, -1, true)
		draw_arc(p, 48, 0, TAU, 40, metal, 3.0, true)
		draw_arc(p, 43, PI * 1.13, PI * 1.76, 14, metal.lightened(0.24), 2.0, true)

## 御道与街巷：行人沿此往来
const ROADS := [
	[Vector2(0.545, 0.245), Vector2(0.535, 0.35), Vector2(0.515, 0.46), Vector2(0.49, 0.56), Vector2(0.455, 0.625)],
	[Vector2(0.535, 0.345), Vector2(0.62, 0.335), Vector2(0.72, 0.325)],
	[Vector2(0.52, 0.355), Vector2(0.43, 0.35), Vector2(0.36, 0.345)],
	[Vector2(0.49, 0.61), Vector2(0.4, 0.6), Vector2(0.3, 0.63), Vector2(0.2, 0.655)],
	[Vector2(0.42, 0.775), Vector2(0.33, 0.81), Vector2(0.2, 0.87), Vector2(0.09, 0.97)],
	[Vector2(0.34, 0.415), Vector2(0.26, 0.42), Vector2(0.18, 0.415)]]
## 烟囱：建筑、所需等级、位置、大小
const CHIMNEYS := [["forge", 1, Vector2(0.852, 0.383), 1.5], ["houses", 1, Vector2(0.13, 0.5), 0.8], ["houses", 4, Vector2(0.27, 0.515), 0.7], ["houses", 8, Vector2(0.06, 0.555), 0.8], ["houses", 13, Vector2(0.36, 0.5), 0.7], ["store", 3, Vector2(0.72, 0.232), 0.6], ["hall", 5, Vector2(0.69, 0.35), 0.7], ["barracks", 3, Vector2(0.05, 0.375), 0.8], ["clinic", 2, Vector2(0.87, 0.49), 0.7], ["mine", 3, Vector2(0.95, 0.2), 0.8], ["keep", 9, Vector2(0.4, 0.158), 0.6]]
## 每升一级，院前多挂一盏灯；满十二盏后换成更大的宫灯
const LAMPS := {"keep": [Vector2(0.555, 0.182), 0.24], "academy": [Vector2(0.31, 0.25), 0.2], "store": [Vector2(0.77, 0.292), 0.2], "barracks": [Vector2(0.28, 0.392), 0.22], "hall": [Vector2(0.71, 0.383), 0.18], "drill": [Vector2(0.2, 0.457), 0.2], "forge": [Vector2(0.81, 0.443), 0.2], "houses": [Vector2(0.22, 0.572), 0.24], "clinic": [Vector2(0.75, 0.537), 0.18], "embassy": [Vector2(0.8, 0.617), 0.18], "wall": [Vector2(0.42, 0.672), 0.26], "stable": [Vector2(0.06, 0.427), 0.1], "range": [Vector2(0.17, 0.487), 0.14], "levy": [Vector2(0.4, 0.43), 0.08], "workshop": [Vector2(0.635, 0.483), 0.12]}
const COATS := [Color("7b5a3a"), Color("5b6b73"), Color("8a3b2a"), Color("a58d63"), Color("4d5a42"), Color("6a4a5c")]
var night := 0.0
var levels := {}
var _people := []
var _t := 0.0
var _birds := -8.0
var _glow: Texture2D
var _folk := []

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_glow = UI.tex("res://art/ui/glow.png")
	for i in range(1, 17):
		var p := "res://art/map/folk%d.png" % i
		_folk.append(UI.tex(p) if ResourceLoader.exists(p) else null)

func _level(id: String) -> int:
	return int(levels.get(id, 1))

## 按民居与主城等级定人数：草创时三两行人，鼎盛时满街熙攘。
func settle(now: Dictionary) -> void:
	levels = now
	var want := clampi(5 + _level("houses") * 2 + _level("keep"), 6, 54)
	while _people.size() < want:
		var i := _people.size()
		_people.append({"road": [0, 0, 3, 1, 0, 4, 2, 0, 5, 3][i % 10], "at": randf(), "dir": 1 if i % 2 else -1, "pace": randf_range(0.7, 1.3), "side": randf_range(-1, 1), "coat": COATS[i % 6], "kind": randi() % 8, "phase": randf() * TAU})
	while _people.size() > want:
		_people.pop_back()

var _lag := 0.0
var _view := Rect2() ## 画中此刻露在屏上的部分

func _process(d: float) -> void:
	# 小人与炊烟每秒走三十步已足够顺；被遮住时歇着
	_lag += d
	if _lag < 0.03 or not is_visible_in_tree():
		return
	d = minf(_lag, 0.2)
	_lag = 0.0
	_view = Rect2(-global_position, get_viewport_rect().size).grow(60)
	_t += d
	for p in _people:
		var road: Array = ROADS[p.road]
		# 夜里行人多已归家，只余巡夜的
		p.at += p.dir * p.pace * d * 0.028 * (4.0 / road.size())
		if p.at > 1.0 or p.at < 0.0:
			p.dir = -p.dir
			p.at = clampf(p.at, 0, 1)
	queue_redraw()

func _on_road(road: Array, at: float) -> Vector2:
	var f := at * (road.size() - 1)
	var i := mini(int(f), road.size() - 2)
	return road[i].lerp(road[i + 1], f - i)

func _draw() -> void:
	if levels.is_empty():
		return
	_lamps()
	_walk()
	_smoke()
	if night < 0.5:
		_flock()

func _lamps() -> void:
	for id in LAMPS:
		var lv := _level(id)
		var n := mini(lv, 12)
		var spot: Vector2 = LAMPS[id][0] * size
		var wide: float = LAMPS[id][1] * size.x
		if not _view.intersects(Rect2(spot, Vector2.ZERO).grow(wide)):
			continue
		var big := 1.0 + maxf(lv - 12, 0) * 0.09
		if night > 0.05:
			var pool := Vector2(wide * (0.5 + n / 16.0), size.y * 0.075)
			draw_texture_rect(_glow, Rect2(spot - pool / 2 + Vector2(0, pool.y * 0.2), pool), false, Color(1, 0.52, 0.18, 0.5 * night * minf(n / 6.0, 1)))
		for i in n:
			var x := (i + 0.5) / n - 0.5
			var p := spot + Vector2(x * wide, x * x * 4 * -16 + sin(_t * 1.3 + i * 1.7) * 1.2)
			var r := 5.2 * big
			if i < n - 1:
				var x2 := (i + 1.5) / n - 0.5
				draw_line(p - Vector2(0, r * 1.5), spot + Vector2(x2 * wide, x2 * x2 * 4 * -16 - r * 1.5), Color(0.1, 0.06, 0.04, 0.8), 2)
			var a := lerpf(0.14, 0.5, night) * (0.9 + 0.1 * sin(_t * 6 + i * 2.3))
			var g := r * lerpf(7, 13, night)
			draw_texture_rect(_glow, Rect2(p - Vector2(g, g) / 2, Vector2(g, g)), false, Color(1, 0.6, 0.24, a))
			draw_set_transform(p, 0, Vector2(1, 1.15))
			draw_circle(Vector2.ZERO, r, Color("b52c18").lerp(Color("e2521e"), night), true, -1, true)
			draw_circle(Vector2.ZERO, r * 0.55, Color("d9552e").lerp(Color("ffd27a"), night), true, -1, true)
			draw_rect(Rect2(-r * 0.5, -r * 1.12, r, r * 0.26), Color("3a2415"))
			draw_rect(Rect2(-r * 0.5, r * 0.86, r, r * 0.26), Color("3a2415"))
			draw_set_transform(Vector2.ZERO)
			draw_line(p + Vector2(0, r * 1.2), p + Vector2(0, r * 2.3), Color("e0a552"), 1.6)

func _walk() -> void:
	var out := []
	for i in _people.size():
		if night > 0.6 and i % 3:
			continue
		var p: Dictionary = _people[i]
		var a := _on_road(ROADS[p.road], p.at)
		if not _view.has_point(a * size):
			continue
		var b := _on_road(ROADS[p.road], clampf(p.at + p.dir * 0.02, 0, 1))
		var tall := lerpf(20, 46, clampf((a.y - 0.24) / 0.6, 0, 1)) * size.y / 2400.0
		out.append([a * size + Vector2(p.side * tall * 1.1, 0), tall, (b - a) * size, p])
	out.sort_custom(func(x, y): return x[0].y < y[0].y)
	var shade := Color.WHITE.lerp(Color(0.5, 0.56, 0.8), night)
	for x in out:
		var at: Vector2 = x[0]
		var h: float = x[1]
		var p: Dictionary = x[3]
		var bob := absf(sin(_t * 6 * p.pace + p.phase)) * h * 0.06
		draw_set_transform(at, 0, Vector2(1, 0.4))
		draw_circle(Vector2.ZERO, h * 0.26, Color(0.03, 0.02, 0.01, 0.4))
		draw_set_transform(Vector2.ZERO)
		var away: bool = x[2].y < 0
		var t: Texture2D = _folk[p.kind + (8 if away else 0)]
		if t != null:
			var w := h * 1.15 * t.get_width() / t.get_height()
			draw_texture_rect(t, Rect2(at - Vector2(w / 2, h * 1.12 + bob), Vector2(w, h * 1.15)), false, shade)
		else:
			_robe(at - Vector2(0, bob), h, p.coat * shade, shade, signf(x[2].x), p)
		if night > 0.3 and p.kind % 2 == 0:
			var g := at + Vector2(h * 0.3, -h * 0.4)
			draw_texture_rect(_glow, Rect2(g - Vector2(h, h), Vector2(h, h) * 2), false, Color(1, 0.62, 0.26, 0.7 * night))
			draw_circle(g, h * 0.07, Color("ffd07a"))

## 尚无画作时的行人：宽袖长袍、束发或戴笠。
func _robe(at: Vector2, h: float, coat: Color, shade: Color, face: float, p: Dictionary) -> void:
	var sway := sin(_t * 6 * p.pace + p.phase) * h * 0.05
	draw_colored_polygon([at + Vector2(-h * 0.17 + sway, 0), at + Vector2(-h * 0.13, -h * 0.68), at + Vector2(h * 0.13, -h * 0.68), at + Vector2(h * 0.17 + sway, 0)], coat)
	draw_colored_polygon([at + Vector2(0, 0), at + Vector2(h * 0.02, -h * 0.68), at + Vector2(h * 0.13, -h * 0.68), at + Vector2(h * 0.17 + sway, 0)], coat.darkened(0.3))
	draw_line(at + Vector2(-h * 0.14, -h * 0.42), at + Vector2(h * 0.14, -h * 0.42), coat.darkened(0.5), h * 0.05)
	draw_circle(at + Vector2(face * h * 0.02, -h * 0.79), h * 0.1, Color("b98a66") * shade)
	if p.kind % 3 == 0:
		draw_colored_polygon([at + Vector2(-h * 0.21, -h * 0.82), at + Vector2(0, -h * 1.02), at + Vector2(h * 0.21, -h * 0.82)], Color("a98a54") * shade)
	else:
		draw_circle(at + Vector2(0, -h * 0.85), h * 0.09, Color("1d1512"))
	if p.kind == 2:
		draw_line(at + Vector2(-h * 0.42, -h * 0.66), at + Vector2(h * 0.42, -h * 0.66), Color("6b4a2a") * shade, h * 0.05)
		for s in [-1.0, 1.0]:
			draw_rect(Rect2(at + Vector2(s * h * 0.42 - h * 0.1, -h * 0.42 + sway * s), Vector2(h * 0.2, h * 0.17)), Color("8d6a3c") * shade)

func _smoke() -> void:
	for i in CHIMNEYS.size():
		var c: Array = CHIMNEYS[i]
		if _level(c[0]) < c[1]:
			continue
		var at: Vector2 = c[2] * size
		var big: float = c[3] * size.y / 2400.0
		if not _view.intersects(Rect2(at + Vector2(0, -105) * big, Vector2.ZERO).grow(230 * big)):
			continue
		for j in 9:
			var k := fmod(_t * 0.085 + j / 9.0 + i * 0.37, 1.0)
			var p := at + Vector2(sin(_t * 0.5 + i + k * 4) * 16 * k + k * k * 80, -k * 210) * big
			var r := (16 + k * 74) * big
			draw_texture_rect(_glow, Rect2(p - Vector2(r, r), Vector2(r, r) * 2), false, Color(Color(0.72, 0.7, 0.68).lerp(Color(0.3, 0.34, 0.45), night), 0.4 * sin(minf(k * 5, 1) * PI / 2) * (1 - k)))

## 群鸟不时掠过城头。
func _flock() -> void:
	_birds = fmod(_t, 38.0) / 15.0
	if _birds > 1:
		return
	for i in 9:
		var row := (i + 1) / 2
		var p := Vector2(lerpf(-0.1, 1.15, _birds) - row * 0.02, 0.155 - _birds * 0.07 + (row if i % 2 else -row) * 0.0065) * size
		var f := sin(_t * 8 + i * 0.9) * 7
		draw_polyline([p + Vector2(-13, -f), p, p + Vector2(13, -f)], Color(0.07, 0.05, 0.05, 0.85), 3, true)
