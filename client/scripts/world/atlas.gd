extends Control
## 舆图画面：由地图数据生成一张小图，叠加势力、城池、路线、作战任务与视野位置。
var world
var powers := {}
var bosses := []
var hunts := []
var s := {}
static var _paper: ImageTexture
static var _centers := {}
var _down := Vector2.ZERO
var _moved := false
var _pinch := 0.0
var _touches := {}
const RAMP := ["6f8a4a", "7f9450", "959d56", "ad9f58", "bd9250", "c17e48", "bb6540", "ad4b38"]
const INK := [Color("d2452f"), Color("e6b25a"), Color("7fa66b"), Color("6fa3b5"), Color("c58bb0")]
var _colors := {}

func _ready() -> void:
	size_flags_horizontal = SIZE_EXPAND_FILL
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	clip_contents = true
	resized.connect(func(): custom_minimum_size.y = size.x * 0.866; queue_redraw())
	var n: int = world.wide
	for a in powers.get("alliances", []):
		_colors[a.id] = WorldMap.badge_color(a)
	if s.mode == "power" and not s.has("territory"):
		var ink := Image.create(n * 2 + 1, n, false, Image.FORMAT_RGBA8)
		var plots: Dictionary = powers.get("land", {})
		for id in plots:
			var tone := Color(clan(id), 0.8)
			for index in plots[id]:
				var y := int(index) / n
				var x := (int(index) % n) * 2 + (y & 1)
				ink.set_pixel(x, y, tone)
				ink.set_pixel(x + 1, y, tone)
		s.territory = ImageTexture.create_from_image(ink)
	if _paper == null:
		# 奇数行错开半格，故横向取两倍精度
		var im := Image.create(n * 2 + 1, n, false, Image.FORMAT_RGB8)
		im.fill(Color("2b2622"))
		var i := 0
		for t in G.cfg.map.tiles:
			var c := Color("39322d")
			match t.terrain:
				"river": c = Color("4c6e78")
				"mountain": pass
				_: c = Color(RAMP[maxi(int(t.level), 1) - 1])
			if t.terrain == "forest":
				c = c.darkened(0.2)
			var y := i / n
			var x := (i % n) * 2 + (y & 1)
			im.set_pixel(x, y, c)
			im.set_pixel(x + 1, y, c)
			var m: Array = _centers.get_or_add(int(t.region), [Vector2.ZERO, 0])
			m[0] += Vector2(x / 2.0 / n, float(y) / n)
			m[1] += 1
			i += 1
		# 放大后柔化，像绢本设色而非色块
		im.resize(n * 10, roundi(n * 8.7), Image.INTERPOLATE_CUBIC)
		_paper = ImageTexture.create_from_image(im)

func clan(id: String) -> Color:
	return _colors.get(id, Color("9a9288"))

func legend(b: Node) -> void:
	var rows: Array = powers.get("alliances", []).duplicate()
	var towns: Array = powers.get("cities", {}).values()
	rows.sort_custom(func(x, y): return towns.count(x.id) > towns.count(y.id))
	if rows.is_empty():
		b.add_child(UI.label("当前暂无同盟。", 30, UI.DIM))
	for x in rows:
		var r := UI.row(UI.card(b), 16)
		var dot := ColorRect.new()
		dot.color = clan(x.id)
		dot.custom_minimum_size = Vector2(40, 40)
		dot.size_flags_vertical = SIZE_SHRINK_CENTER
		r.add_child(dot)
		var tag: String = x.get("tag", "")
		r.add_child(UI.label("[%s] %s" % [tag, x.name] if tag != "" else x.name, 32))
		UI.spacer(r)
		r.add_child(UI.label("城关 %d" % towns.count(x.id), 28, UI.DIM))

func _full() -> Vector2:
	return size * float(s.zoom)

func _at(q: float, r: float) -> Vector2:
	var n: float = world.wide
	return Vector2((q + r / 2.0 + 0.5) / (n + 0.5), (r + 0.5) / n) * _full() - s.off

func _hex(p: Vector2) -> Vector2i:
	var n: int = world.wide
	var u: Vector2 = (p + s.off) / _full()
	var r := clampi(int(u.y * n), 0, n - 1)
	var x := clampf(u.x * (n + 0.5) - 0.5 - (r & 1) * 0.5, 0, n - 1)
	return Vector2i(roundi(x) - floori(r / 2.0), r)

func _word(o: Vector2, text: String, fs: int, color: Color, center := true) -> void:
	var w := UI.title_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x if center else 0.0
	if center:
		o.x = clampf(o.x, w / 2 + 6, maxf(w / 2 + 6, size.x - w / 2 - 6)) if Rect2(Vector2.ZERO, size).has_point(o) else o.x
	draw_string_outline(UI.title_font, o - Vector2(w / 2, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 9, Color(0.08, 0.05, 0.03, 0.85))
	draw_string(UI.title_font, o - Vector2(w / 2, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)

func _line(points: Array, color: Color) -> void:
	var pts := PackedVector2Array(points.map(func(p): return _at(p.q, p.r)))
	for p in pts:
		draw_circle(p, 8, color)
	if pts.size() < 2:
		return
	draw_polyline(pts, Color(0.08, 0.05, 0.03, 0.7), 13, true)
	draw_polyline(pts, color, 7, true)
	var tip := pts[pts.size() - 1]
	var dir := (tip - pts[pts.size() - 2]).normalized()
	draw_colored_polygon(PackedVector2Array([tip + dir * 22, tip + dir.orthogonal() * 15, tip - dir.orthogonal() * 15]), color)

func _draw() -> void:
	var box := Rect2(-s.off, _full())
	draw_texture_rect(_paper, box, false, Color(0.62, 0.6, 0.58) if s.mode == "power" else Color.WHITE)
	if s.mode == "power":
		draw_texture_rect(s.territory, box, false)
	for g in G.cfg.map.regions:
		var m: Array = _centers.get(int(g.id), [Vector2.ZERO, 1])
		_word(m[0] / m[1] * _full() - s.off - Vector2(0, (28 if Lang.en else 46) if g.kind == "heart" else 0), Lang.say(g.name), 36 if Lang.en else 46, Color(0.94, 0.89, 0.75, 0.9))
	for c in G.cfg.map.cities:
		var o := _at(c.q, c.r)
		var own = powers.get("cities", {}).get(c.id)
		var tone := Color("d8c49a") if own == null else clan(own)
		var k := 5.0 + 2.6 * int(c.tier) * minf(s.zoom, 1.6)
		if c.kind == "gate":
			var d := PackedVector2Array([o + Vector2(0, -13), o + Vector2(13, 0), o + Vector2(0, 13), o + Vector2(-13, 0)])
			draw_colored_polygon(d, Color("1b120c"))
			draw_colored_polygon(PackedVector2Array(Array(d).map(func(p): return o + (p - o) * 0.62)), tone)
		else:
			draw_rect(Rect2(o - Vector2(k, k), Vector2(k, k) * 2), Color("1b120c"))
			draw_rect(Rect2(o - Vector2(k, k) * 0.68, Vector2(k, k) * 1.36), tone)
		if s.zoom >= 2 or int(c.tier) == 5:
			_word(o + Vector2(0, k + 28), Lang.say(c.name), 25, tone.lightened(0.35))
	var a: Dictionary = world.main.panels.guild.info.get("alliance", {}) if G.player.allianceId != null else {}
	for x in a.get("routes", []):
		if float(x.until) > G.now():
			_line(x.points, INK[int(x.color)])
			if x.text != "":
				_word(_at(x.points[0].q, x.points[0].r) + Vector2(0, -18), x.text, 26, INK[int(x.color)].lightened(0.35))
	for x in a.get("orders", []):
		if float(x.until) > G.now():
			var o := _at(x.q, x.r)
			draw_line(o, o + Vector2(0, -34), Color("1b120c"), 5)
			draw_colored_polygon(PackedVector2Array([o + Vector2(0, -36), o + Vector2(28, -27), o + Vector2(0, -16)]), Color("d2452f"))
	if s.draw != null:
		_line(s.draw, INK[int(s.color)])
	if s.get("hunt", false):
		for x in hunts:
			var o := _at(x.q, x.r)
			draw_circle(o, 9, Color("1b120c"))
			draw_circle(o, 6.5, WorldMap.PREY.get(x.tier, Color.WHITE))
	for x in bosses:
		if x.status == "expired":
			continue
		var o := _at(x.q, x.r)
		var k := 32.0 if x.spot == "center" else 25.0
		var dead: bool = x.status == "killed"
		draw_circle(o, k + 4, Color("1b120c"))
		draw_arc(o, k + 2, 0, TAU, 40, WorldMap.BOSS if not dead else Color("6d665e"), 4, true)
		var t: Texture2D = world._pic("boss_" + str(x.spot))
		if t != null:
			var hh := k * 2.2
			draw_texture_rect(t, Rect2(o - Vector2(hh * t.get_width() / t.get_height() / 2, hh * 0.62), Vector2(hh * t.get_width() / t.get_height(), hh)), false, Color(0.5, 0.48, 0.46) if dead else Color.WHITE)
		# 角上的BOSS与州名挨得近，名字垫一块深底
		var text: String = Lang.say(x.name) + ("·已击杀" if dead else "")
		var tw := UI.title_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x
		var at := o + Vector2(0, k + 34)
		draw_rect(Rect2(at - Vector2(tw / 2 + 10, 26), Vector2(tw + 20, 36)), Color(0.07, 0.05, 0.03, 0.82))
		_word(at, text, 25, WorldMap.BOSS.lightened(0.2) if not dead else Color("a49c92"))
	if G.player.home != null:
		var o := _at(G.player.home.q, G.player.home.r)
		draw_circle(o, 15, Color("1b120c"))
		draw_circle(o, 11, Color("d2452f"))
		_word(o + Vector2(0, 42), Lang.say("主城"), 28, Color("ffe6b0"))
	var h: Vector2i = world.at(world.cam)
	var n: float = world.wide
	var span: Vector2 = world.size / world.zoom / Vector2(world.S * sqrt(3.0) * (n + 0.5), world.S * 1.5 * n) * _full()
	draw_rect(Rect2(_at(h.x, h.y) - span / 2, span), Color("f2e3bd"), false, 4)

func _magnify(f: float, about: Vector2) -> void:
	var was: float = s.zoom
	s.zoom = clampf(was * f, 1.0, 5.0)
	_pan((s.off + about) * s.zoom / was - about)

func _pan(to: Vector2) -> void:
	s.off = to.clamp(Vector2.ZERO, _full() - size)
	queue_redraw()

func _gui_input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		if e.pressed:
			_touches[e.index] = e.position
		else:
			_touches.erase(e.index)
		_pinch = 0.0
	elif e is InputEventScreenDrag:
		_touches[e.index] = e.position
		if _touches.size() == 2:
			var v: Array = _touches.values()
			var d: float = v[0].distance_to(v[1])
			if _pinch > 0:
				_magnify(d / _pinch, (v[0] + v[1]) / 2)
			_pinch = d
			_moved = true
	elif e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_magnify(1.15 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 0.87, e.position)
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_down = e.position
			_moved = false
		elif not _moved:
			var h := _hex(e.position)
			if s.draw != null:
				if s.draw.size() < int(G.cfg.war.routes.points):
					s.draw.append({"q": h.x, "r": h.y})
					Sfx.play("tab")
					queue_redraw()
			else:
				UI.close_all()
				world._drop_menu()
				world._center({"q": h.x, "r": h.y})
	elif e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT and _touches.size() < 2:
		if e.position.distance_to(_down) > 14:
			_moved = true
		if _moved and s.zoom > 1:
			_pan(s.off - e.relative)
	else:
		return
	# 放大后拖动舆图；未放大时让弹窗照常滚动
	if s.zoom > 1 or not e is InputEventMouseMotion:
		accept_event()

func tools(b: Node) -> void:
	var r := UI.row(b, 8)
	for x in [["缩小", func(): _magnify(1 / 1.6, size / 2)], ["放大", func(): _magnify(1.6, size / 2)]]:
		r.add_child(UI.button(x[0], x[1]))
	r.add_child(UI.button("狩猎 %d" % hunts.size(), func():
		s.hunt = not s.get("hunt", false)
		world._show_hunt = s.hunt
		UI.refresh_modal(true), s.get("hunt", false)))
	UI.spacer(r)
	var g = world.main.panels.guild
	if G.player.allianceId == null:
		return
	var routes: Array = g.info.get("alliance", {}).get("routes", []).filter(func(x): return float(x.until) > G.now())
	if s.draw == null:
		if "route" in g.info.get("can", []):
			r.add_child(UI.button("绘制路线", func():
				s.draw = []
				UI.refresh_modal(true), true))
		for x in routes:
			var h := UI.row(b, 12)
			var dot := ColorRect.new()
			dot.color = INK[int(x.color)]
			dot.custom_minimum_size = Vector2(36, 12)
			dot.size_flags_vertical = SIZE_SHRINK_CENTER
			h.add_child(dot)
			h.add_child(UI.label("%s  %s 绘制" % [x.text if x.text != "" else "作战路线", x.name], 28, UI.TEXT, true))
			if g.rank() <= 1 or x.by == G.player.id:
				h.add_child(UI.button("清除", func(): await _send("route.erase", {"routeId": x.id})))
		return
	r.add_child(UI.button("撤销", func():
		s.draw.pop_back()
		queue_redraw()))
	r.add_child(UI.button("取消", func():
		s.draw = null
		UI.refresh_modal(true)))
	b.add_child(UI.label("在地图上依次点击设置路线，最多 %d 个点。放大地图后操作更精准。" % int(G.cfg.war.routes.points), 27, UI.DIM, true))
	var inks := UI.row(b, 12)
	for i in INK.size():
		var k := Button.new()
		k.custom_minimum_size = Vector2(96, 64)
		for st in ["normal", "hover", "pressed"]:
			k.add_theme_stylebox_override(st, UI.box(INK[i], Color("f2e3bd") if i == int(s.color) else UI.EDGE, 5 if i == int(s.color) else 2))
		k.pressed.connect(func():
			s.color = i
			UI.refresh_modal(true))
		UI.juice(k, "tab")
		inks.add_child(k)
	var e := UI.field("填写备注，如：先取关口", 24, 84)
	b.add_child(e)
	b.add_child(UI.button("发布至全盟", func():
		if s.draw.size() < 2:
			UI.toast("请至少选择2个点")
			return
		if await _send("route.draw", {"points": s.draw, "text": e.text.strip_edges(), "color": int(s.color)}):
			s.draw = null
			UI.refresh_modal(true), true))

func _send(type: String, args: Dictionary) -> bool:
	if await G.req(type, args) == null:
		return false
	await world.main.panels.guild._load()
	UI.refresh_modal(true)
	return true
