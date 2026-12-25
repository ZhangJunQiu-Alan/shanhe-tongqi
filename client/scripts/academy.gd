extends Node
## 书院：四枝研习之树。图上看脉络，底栏看详情；成一卷则金水沿渠而下。
var main
const BRANCHES := [["farm", "农政", "tech21"], ["works", "营造", "tech12"], ["arts", "兵法", "tech18"], ["field", "征战", "tech20"]]
const PITCH := 250.0
const R := 82.0
const RED := Color("e08a72")
var pick := ""
var branch := "farm"
var page: Control
var info: Label
var bar: HBoxContainer
var view: ScrollContainer
var canvas: Control
var dock: VBoxContainer
var nodes := {}
var veins := []
var _known := []
var _who := ""
var _sign := ""
var _tick := 0.0

func open(id := "") -> void:
	if G.keep() < 4:
		UI.toast("书院需主城 4 级")
		return
	if _who != G.player.id:
		_who = G.player.id
		_known = G.player.techs.duplicate()
	# 离开期间学成的，回来先演一遍
	var fresh := _fresh()
	pick = id if id != "" else fresh.back() if fresh.size() else _next()
	branch = _cfg(pick).branch
	_sign = ""
	canvas = null
	page = UI.page("书院", "p_academy", func(_b): _sync(), 0.085)
	_frame()
	_sync()
	_reach.call_deferred(pick, false)

# ---- 判断 ----
func _cfg(id: String) -> Dictionary:
	return G.get_cfg("techs", id)

func _has(id: String) -> bool:
	return id in G.player.techs

func _fresh() -> Array:
	return G.player.techs.filter(func(x): return not x in _known)

func _job() -> Dictionary:
	for j in G.player.queues:
		if j.kind == "research":
			return j
	return {}

func _lack(t: Dictionary) -> Array:
	return t.needs.filter(func(x): return not _has(x))

func _low(t: Dictionary) -> bool:
	return int(G.player.buildings.academy) < int(t.level)

func _state(t: Dictionary) -> String:
	if _has(t.id):
		return "done"
	if _job().get("target", "") == t.id:
		return "busy"
	return "shut" if _low(t) or _lack(t).size() else "open"

## 正研习的一卷；没有则取可研者中付得起、等级低的；再没有便取最近的一卷。
func _next() -> String:
	var j := _job()
	if not j.is_empty():
		return j.target
	var best := ""
	var least := INF
	for i in G.cfg.techs.size():
		var t: Dictionary = G.cfg.techs[i]
		if _has(t.id):
			continue
		var w: float = float(t.level) + i * 0.01 + _lack(t).size() * 500
		if _low(t):
			w += 1000
		elif not UI.affordable(t.cost):
			w += 100
		if w < least:
			least = w
			best = t.id
	return best if best != "" else G.cfg.techs.back().id

func _stat(t: Dictionary) -> String:
	return main.panels.EFFECTS.get(t.stat, UI.nm(t.stat))

# ---- 页面 ----
func _frame() -> void:
	var v: VBoxContainer = page.get_child(2).get_child(0)
	page.get_meta("body").get_parent().visible = false
	v.add_theme_constant_override("separation", 14)
	info = UI.label("", 28, UI.TEXT)
	info.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.02, 0.9))
	info.add_theme_constant_override("outline_size", 10)
	v.add_child(info)
	bar = UI.row(v, 6)
	var hold := Control.new()
	hold.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hold.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(hold)
	var ground := TextureRect.new()
	ground.texture = _shade([Color(0.045, 0.032, 0.024, 0.35), Color(0.045, 0.032, 0.024, 0.78), Color(0.045, 0.032, 0.024, 0.78), Color(0.045, 0.032, 0.024, 0.35)], [0.0, 0.12, 0.88, 1.0], Vector2(1, 0))
	ground.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ground.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ground.offset_left = -44
	ground.offset_right = 44
	hold.add_child(ground)
	view = ScrollContainer.new()
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# 放宽到屏边，光芒不被裁断
	view.offset_left = -44
	view.offset_right = 44
	view.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	view.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	view.scroll_deadzone = 16
	hold.add_child(view)
	# 上下缘渐隐，树不似被一刀裁断
	for top in [true, false]:
		var f := TextureRect.new()
		f.texture = _shade([Color(0.045, 0.032, 0.024, 0.95), Color(0.045, 0.032, 0.024, 0)], [0.0, 1.0], Vector2(0, 1))
		f.flip_v = not top
		f.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		f.mouse_filter = Control.MOUSE_FILTER_IGNORE
		f.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE if top else Control.PRESET_BOTTOM_WIDE)
		f.offset_left = -44
		f.offset_right = 44
		if top:
			f.offset_bottom = 54
		else:
			f.offset_top = -54
		hold.add_child(f)
		var rule := UI.picture("res://art/orn/rule.png", Vector2.ZERO)
		rule.stretch_mode = TextureRect.STRETCH_SCALE
		rule.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE if top else Control.PRESET_BOTTOM_WIDE)
		rule.offset_top = -9 if top else -9
		rule.offset_bottom = 9
		hold.add_child(rule)
	canvas = Control.new()
	canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	canvas.mouse_filter = Control.MOUSE_FILTER_PASS
	view.add_child(canvas)
	dock = UI.card(v, UI.BRONZE)
	dock.add_theme_constant_override("separation", 14)
	dock.get_parent().size_flags_vertical = Control.SIZE_SHRINK_END
	var dust := UI.motes(page, Color(1, 0.78, 0.45, 0.4), 22, 34)
	page.move_child(dust, 2)

func _shade(colors: Array, offsets: Array, to: Vector2) -> GradientTexture2D:
	var g := Gradient.new()
	g.colors = PackedColorArray(colors)
	g.offsets = PackedFloat32Array(offsets)
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill_to = to
	return t

func _sync() -> void:
	if canvas == null or not is_instance_valid(canvas):
		return
	var fresh := _fresh()
	_known = G.player.techs.duplicate()
	var level := int(G.player.buildings.academy)
	info.text = "书院 %d 级　已通晓 %d / %d　研习提速 %d%%" % [level, G.player.techs.size(), G.cfg.techs.size(), int(G.effect("academy").researchBonus)]
	if pick in fresh:
		branch = _cfg(pick).branch
	var now := str(G.player.techs, _job().get("id", ""), level, branch)
	if now != _sign:
		_sign = now
		_tree()
	_tabs()
	_dock()
	for id in fresh:
		if nodes.has(id):
			_light(id)

func _tabs() -> void:
	UI.clear(bar)
	for x in BRANCHES:
		var on: bool = x[0] == branch
		var all: Array = G.cfg.techs.filter(func(t): return t.branch == x[0])
		var got: int = all.filter(func(t): return _has(t.id)).size()
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, 112)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for k in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(k, UI.skin("tab_on" if on else "tab", 8))
		var i := UI.picture("res://art/techs/%s.png" % x[2], Vector2(84, 84))
		i.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		i.position = Vector2(8, 14)
		i.modulate = Color.WHITE if on else Color(0.66, 0.62, 0.57)
		b.add_child(i)
		var l := UI.title(x[1], 28 if Lang.en else 36, Color("f8e6bd") if on else UI.DIM)
		l.position = Vector2(96, 14)
		b.add_child(UI.fit(l, 136))
		var n := UI.label("%d / %d" % [got, all.size()], 28, Color("f0cf90") if on else UI.BRONZE)
		n.position = Vector2(96, 60)
		b.add_child(n)
		# 书院闲着而此枝有卷可研，点一粒红点
		UI.badge(b, -1 if not on and _job().is_empty() and all.any(func(t): return _state(t) == "open" and UI.affordable(t.cost)) else 0)
		UI.juice(b, "tab")
		b.pressed.connect(func():
			if branch != x[0]:
				_show(_first(x[0])))
		bar.add_child(b)

## 某枝中最该看的一卷。
func _first(k: String) -> String:
	var list: Array = G.cfg.techs.filter(func(t): return t.branch == k)
	for s in ["busy", "open", "shut"]:
		var hit := list.filter(func(t): return _state(t) == s)
		hit.sort_custom(func(a, b): return a.at[1] < b.at[1] or a.at[1] == b.at[1] and a.level < b.level)
		if hit.size():
			return hit[0].id
	return list[0].id

func _show(id: String) -> void:
	var turn: bool = _cfg(id).branch != branch
	pick = id
	branch = _cfg(id).branch
	_sync()
	_mark()
	if turn:
		canvas.modulate.a = 0
		canvas.create_tween().tween_property(canvas, "modulate:a", 1.0, 0.25)
	_reach.call_deferred(id, not turn)

func _reach(id: String, glide := true) -> void:
	if not is_instance_valid(view) or not nodes.has(id):
		return
	# 等版面排定，方知可视之高
	for i in 2:
		await get_tree().process_frame
	if not is_instance_valid(view) or not nodes.has(id):
		return
	var y: float = clampf(_at(_cfg(id)).y + 30 - view.size.y / 2, 0, maxf(canvas.custom_minimum_size.y - view.size.y, 0))
	if glide:
		view.create_tween().tween_property(view, "scroll_vertical", int(y), 0.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		view.scroll_vertical = int(y)

# ---- 树 ----
func _wide() -> float:
	return UI.root.size.x * 0.92

func _spot(x: float, y: float) -> Vector2:
	return Vector2(44 + lerpf(124, _wide() - 124, x / 3.0), 118 + y * PITCH)

func _at(t: Dictionary) -> Vector2:
	return _spot(t.at[0], t.at[1])

func _tree() -> void:
	UI.clear(canvas)
	nodes.clear()
	veins.clear()
	var list: Array = G.cfg.techs.filter(func(t): return t.branch == branch)
	var deep := 0.0
	for t in list:
		deep = maxf(deep, t.at[1])
	canvas.custom_minimum_size.y = 118 + deep * PITCH + 232
	var asides := []
	for t in list:
		for id in t.needs:
			var from := _cfg(id)
			var s := 0 if not _has(id) else 2 if _has(t.id) else 1
			if from.branch == branch:
				veins.append({"from": id, "to": t.id, "state": s, "path": _path(from, t, list)})
			else:
				var c := _at(t) + Vector2(104 if t.at[0] < 2 else -104, -104)
				asides.append([from, c])
				veins.append({"from": id, "to": t.id, "state": s, "path": PackedVector2Array([c, _at(t)])})
	# 先铺墨影，再铺铜渠；已通者压在上层
	for v in veins:
		var ink := _line(v.path, 27)
		ink.default_color = Color(0.03, 0.02, 0.015, 0.85)
		canvas.add_child(ink)
	veins.sort_custom(func(a, b): return a.state < b.state)
	for v in veins:
		var l := _line(v.path, 18)
		var len := 0.0
		for i in v.path.size() - 1:
			len += v.path[i].distance_to(v.path[i + 1])
		l.material = _mat("vein", {"state": float(v.state), "len": len})
		canvas.add_child(l)
		v.line = l
	for a in asides:
		canvas.add_child(_aside(a[0], a[1]))
	for t in list:
		var n := _node(t)
		canvas.add_child(n)
		nodes[t.id] = n
	_mark()

func _line(path: PackedVector2Array, width: float) -> Line2D:
	var l := Line2D.new()
	l.points = path
	l.width = width
	l.joint_mode = Line2D.LINE_JOINT_ROUND
	l.texture_mode = Line2D.LINE_TEXTURE_STRETCH
	return l

func _mat(shader: String, set: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % shader)
	for k in set:
		m.set_shader_parameter(k, set[k])
	return m

## 同列直下；异列先横后竖，若途中压着别的节点，则先竖后横，自侧面入。
func _path(a: Dictionary, b: Dictionary, list: Array) -> PackedVector2Array:
	var p := _at(a)
	var q := _at(b)
	if is_equal_approx(p.x, q.x):
		return PackedVector2Array([p, q])
	var clear := true
	for t in list:
		if t.id != a.id and t.id != b.id:
			var c := _at(t)
			if absf(c.x - q.x) < 100 and c.y > p.y - 90 and c.y < q.y or absf(c.y - p.y) < 90 and c.x > minf(p.x, q.x) - 20 and c.x < maxf(p.x, q.x) + 20:
				clear = false
	var turn := Vector2(q.x, p.y) if clear else Vector2(p.x, q.y)
	var out := PackedVector2Array([p])
	var bend := 34.0
	var u := turn + (p - turn).normalized() * bend
	var after := turn + (q - turn).normalized() * bend
	for i in 13:
		var k := i / 12.0
		out.append(u.lerp(turn, k).lerp(turn.lerp(after, k), k))
	out.append(q)
	return out

## 铜盘托图。
func _medal(t: Dictionary, d: float, lit: bool) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(d, d)
	c.size = Vector2(d, d)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var disc := UI.picture("res://art/orn/boss.png", Vector2.ZERO)
	disc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.add_child(disc)
	var well := Control.new()
	well.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	well.mouse_filter = Control.MOUSE_FILTER_IGNORE
	well.draw.connect(func():
		var m := Vector2(d, d) / 2
		well.draw_circle(m, d * 0.405, Color("1a0f08"), true, -1, true)
		for i in 7:
			well.draw_circle(m + Vector2(0, d * 0.02 * i), d * (0.385 - i * 0.045), Color(0.52, 0.3, 0.14, 0.13) if lit else Color(0.4, 0.36, 0.3, 0.06), true, -1, true)
		well.draw_arc(m, d * 0.405, 0, TAU, 64, Color(0.05, 0.03, 0.02, 0.9), d * 0.02, true))
	c.add_child(well)
	var i := UI.picture("res://art/techs/%s.png" % t.icon, Vector2.ZERO)
	i.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	i.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, int(d * 0.15))
	c.add_child(i)
	if not lit:
		disc.material = _mat("fade", {"grey": 0.55, "light": 0.62})
		i.material = _mat("fade", {"grey": 0.62, "light": 0.7})
	return c

func _node(t: Dictionary) -> Button:
	var s := _state(t)
	var w := 242.0 if Lang.en else 204.0
	var b := Button.new()
	b.size = Vector2(w, R * 2 + 74)
	b.position = _at(t) - Vector2(w / 2, R)
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	for k in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(k, StyleBoxEmpty.new())
	var o := ColorRect.new()
	o.size = Vector2(284, 284)
	o.position = Vector2(w / 2, R) - o.size / 2
	o.mouse_filter = Control.MOUSE_FILTER_IGNORE
	o.material = _mat("orb", {"state": {"done": 3.0, "busy": 2.0, "open": 1.0, "shut": 0.0}[s], "rim": R, "size": 284.0})
	b.add_child(o)
	b.set_meta("orb", o)
	var m := _medal(t, R * 2, s != "shut")
	m.position = Vector2(w / 2 - R, 0)
	b.add_child(m)
	b.set_meta("medal", m)
	if s == "done":
		var k := UI.picture("res://art/ui/seal.png", Vector2(50, 50))
		k.position = Vector2(w / 2 + 30, 94)
		k.size = Vector2(50, 50)
		k.rotation = -0.12
		var y := UI.title("成", 32, Color("ffeccb"))
		y.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		y.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		y.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		k.add_child(y)
		b.add_child(k)
	var p := Panel.new()
	p.add_theme_stylebox_override("panel", UI.skin("tab_on" if s in ["open", "busy"] else "slab_hot" if s == "done" else "tab", 0))
	p.position = Vector2(0, R * 2 - 6)
	p.size = Vector2(w, 80)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(p)
	var name_l := UI.title(t.name, 27 if Lang.en else 32, {"done": Color("f6dda0"), "shut": Color("b3a68f")}.get(s, Color("fff0cf")))
	var low := UI.label("", 24, {"done": Color("d9b36c"), "shut": Color("a08f76")}.get(s, Color("ffd9a0")))
	low.add_theme_font_size_override("font_size", 25)
	low.text = "%s +%d%%" % [_stat(t), int(t.bonus)]
	if s == "shut":
		low.text = "书院%d级" % int(t.level) if _low(t) else "前置未成"
	for x in [[name_l, 3, 42], [low, 41, 34]]:
		x[0].position = Vector2(8, x[1])
		x[0].size = Vector2(w - 16, x[2])
		x[0].horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		x[0].vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		p.add_child(UI.fit(x[0], w - 20))
	b.set_meta("low", low)
	UI.juice(b, "tab")
	b.pivot_offset = Vector2(w / 2, R)
	b.pressed.connect(func():
		pick = t.id
		_mark()
		_dock())
	return b

## 他枝的前置：一枚小铜牌附在肩上，点之转去那一枝。
func _aside(t: Dictionary, c: Vector2) -> Button:
	var b := Button.new()
	b.size = Vector2(80, 80)
	b.position = c - b.size / 2
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	for k in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(k, StyleBoxEmpty.new())
	b.add_child(_medal(t, 80, _has(t.id)))
	UI.juice(b, "tab")
	b.pressed.connect(func(): _show(t.id))
	return b

func _mark() -> void:
	for id in nodes:
		nodes[id].get_meta("orb").material.set_shader_parameter("picked", 1.0 if id == pick else 0.0)

func _process(delta: float) -> void:
	_tick -= delta
	if _tick > 0 or page == null or not is_instance_valid(page):
		return
	_tick = 0.2
	var j := _job()
	if nodes.has(j.get("target", "")) and is_instance_valid(nodes[j.target]):
		var n: Button = nodes[j.target]
		n.get_meta("orb").material.set_shader_parameter("progress", clampf((G.now() - j.start) / maxf(j.end - j.start, 1), 0, 1))
		n.get_meta("low").text = UI.duration(j.end - G.now())

## 学成：金水自前置漫来，抵节点而亮，再探向下一卷。
func _light(id: String) -> void:
	var t := _cfg(id)
	var n: Button = nodes[id]
	var tree := canvas
	var mark := _sign
	UI.toast("「%s」已通晓，%s +%d%%" % [t.name, _stat(t), int(t.bonus)])
	n.get_meta("medal").modulate = Color(0.55, 0.5, 0.45)
	n.get_meta("orb").modulate.a = 0
	n.get_meta("orb").visible = false
	_reach.call_deferred(id, true)
	var into := veins.filter(func(v): return v.to == id)
	var onto := veins.filter(func(v): return v.from == id)
	for v in into:
		v.line.material.set_shader_parameter("fill", 0.0)
	for v in onto:
		v.line.material.set_shader_parameter("state", 0.0)
	var tw := n.create_tween()
	tw.tween_interval(0.45)
	if into.size():
		tw.tween_callback(func(): Sfx.play("page"))
		tw.tween_method(func(k: float):
			for v in into:
				if is_instance_valid(v.line):
					v.line.material.set_shader_parameter("fill", k), 0.0, 1.0, 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		Sfx.play("level", 0)
		Sfx.buzz(35)
		n.get_meta("orb").visible = true
		n.get_meta("orb").modulate.a = 1
		_burst(n)
		for v in onto:
			if is_instance_valid(v.line):
				v.line.material.set_shader_parameter("state", float(v.state)))
	tw.tween_property(n.get_meta("medal"), "modulate", Color(2.2, 1.9, 1.4), 0.08)
	tw.parallel().tween_property(n, "scale", Vector2.ONE * 1.22, 0.1).set_ease(Tween.EASE_OUT)
	tw.tween_property(n.get_meta("medal"), "modulate", Color.WHITE, 0.6)
	tw.parallel().tween_property(n, "scale", Vector2.ONE, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.5)
	tw.tween_callback(func():
		if pick == id and tree == canvas and mark == _sign:
			var next := _first(branch)
			if _state(_cfg(next)) == "open":
				_show(next))

func _burst(n: Button) -> void:
	for x in [["rays", 520.0, 0.9], ["glow", 420.0, 0.6]]:
		var r := UI.picture("res://art/ui/%s.png" % x[0], Vector2.ZERO)
		r.size = Vector2(x[1], x[1])
		r.position = Vector2(n.size.x / 2, R) - r.size / 2
		r.pivot_offset = r.size / 2
		r.modulate = Color(1.0, 0.78, 0.4)
		r.show_behind_parent = true
		r.material = CanvasItemMaterial.new()
		r.material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		n.add_child(r)
		var t := r.create_tween().set_parallel()
		t.tween_property(r, "scale", Vector2.ONE * 1.25, x[2]).from(Vector2.ONE * 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		t.tween_property(r, "rotation", 0.5, x[2])
		t.tween_property(r, "modulate:a", 0.0, x[2]).set_ease(Tween.EASE_IN)
		t.chain().tween_callback(r.queue_free)
	UI.sparks(n.get_global_transform() * Vector2(n.size.x / 2, R))

# ---- 底栏 ----
func _dock() -> void:
	UI.clear(dock)
	var t := _cfg(pick)
	var s := _state(t)
	var j := _job()
	if not j.is_empty():
		main.panels.haste.line(dock, j, "研习 %s  " % _cfg(j.target).name)
	var h := UI.row(dock, 24)
	h.add_child(_medal(t, 164, s != "shut"))
	var v := UI.col(h, 8)
	var top := UI.row(v)
	top.add_child(UI.fit(UI.title(t.name, 44, Color("f3dfae")), 480))
	UI.spacer(top)
	if s == "done":
		top.add_child(UI.label("已通晓", 30, UI.GREEN.lightened(0.2)))
	var sum := 0
	for id in G.player.techs:
		if _cfg(id).stat == t.stat:
			sum += int(_cfg(id).bonus)
	var e := UI.row(v, 14)
	e.add_child(UI.label(_stat(t), 32, UI.BRONZE.lightened(0.2)))
	if s == "done":
		e.add_child(UI.label("+%d%%" % int(t.bonus), 32, Color("f3dfae")))
		e.add_child(UI.label("书院合计 +%d%%" % sum, 28, UI.DIM))
	else:
		e.add_child(UI.label("+%d%%" % sum, 32, UI.DIM))
		e.add_child(UI.label("→", 32, UI.BRONZE))
		e.add_child(UI.label("+%d%%" % (sum + int(t.bonus)), 36, UI.GREEN.lightened(0.3)))
	# 所需：书院等级与前置，点之可去
	var need := HFlowContainer.new()
	need.add_theme_constant_override("h_separation", 10)
	need.add_theme_constant_override("v_separation", 8)
	v.add_child(need)
	need.add_child(_chip(("Lv.%d" if Lang.en else "书院%d级") % int(t.level), UI.tex("res://art/map/scaffold.png"), not _low(t), _raise))
	for id in t.needs:
		need.add_child(_chip(_cfg(id).name, UI.tex("res://art/techs/%s.png" % _cfg(id).icon), _has(id), func(): _show(id)))
	var f := UI.row(dock, 20)
	f.custom_minimum_size.y = 104
	if s in ["done", "busy"]:
		var after: Array = G.cfg.techs.filter(func(x): return t.id in x.needs)
		f.add_child(UI.label("由此可启" if after.size() else "此枝至此大成", 28, UI.DIM))
		var g := HFlowContainer.new()
		g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		f.add_child(g)
		for x in after.slice(0, 2 if Lang.en else 3):
			g.add_child(_chip(x.name, UI.tex("res://art/techs/%s.png" % x.icon), _has(x.id), func(): _show(x.id), false))
		return
	var c := UI.col(f, 6)
	c.add_child(UI.amounts(t.cost, true))
	c.add_child(UI.label("工期 %s" % UI.duration(G.ms(t.seconds * 100.0 / (100 + int(G.effect("academy").researchBonus)))), 28, UI.DIM))
	var go: Button
	var lack := _lack(t)
	if lack.size():
		go = UI.button("看前置", func(): _show(lack[0]))
	elif s == "shut":
		go = UI.button("去升书院", _raise)
	else:
		if not j.is_empty():
			c.add_child(UI.label("待此卷研毕，方可开新卷", 28, RED))
		go = UI.button("研习", func(): await G.req("tech.research", {"techId": t.id}), true, j.is_empty() and UI.affordable(t.cost))
	go.custom_minimum_size = Vector2(250, 104)
	go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	f.add_child(go)

func _raise() -> void:
	main.panels.building("academy")

func _chip(text: String, icon: Texture2D, ok: bool, action: Callable, mark := true) -> Button:
	var b := UI.button(text, action)
	b.custom_minimum_size = Vector2(0, 60)
	b.icon = icon
	b.add_theme_constant_override("icon_max_width", 40)
	b.add_theme_font_size_override("font_size", 28 if not Lang.en else 24)
	for k in ["normal", "hover", "pressed"]:
		var st := UI.skin("tab", 10)
		st.content_margin_right = 46 if mark else 14
		b.add_theme_stylebox_override(k, st)
	for k in ["font_color", "font_hover_color", "font_focus_color"]:
		b.add_theme_color_override(k, UI.GREEN.lightened(0.25) if ok else RED if mark else UI.TEXT)
	if not mark:
		return b
	b.draw.connect(func():
		var o := Vector2(b.size.x - 42, b.size.y / 2 - 14)
		if ok:
			b.draw_polyline(PackedVector2Array([o + Vector2(2, 14), o + Vector2(11, 24), o + Vector2(27, 4)]), UI.GREEN.lightened(0.25), 5, true)
		else:
			for x in [[Vector2(5, 5), Vector2(23, 23)], [Vector2(23, 5), Vector2(5, 23)]]:
				b.draw_line(o + x[0], o + x[1], RED, 5, true))
	return b
