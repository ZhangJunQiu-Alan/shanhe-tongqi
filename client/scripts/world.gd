extends GameScreen
## 六边形大地图。静态地形取自配置，归属与行军取自服务器。

const S := 74.0
const LIT := Color(1.45, 1.38, 1.28)
const ACTS := {"occupy": "占领", "contest": "争夺", "garrison": "驻守", "sweep": "扫荡", "siege": "攻城", "scout": "侦察", "raid": "清剿", "raze": "拔寨", "farm": "屯田", "drill": "练兵", "relieve": "解围"}
var cam := Vector2.ZERO
var zoom := 1.0
var arriving := false
var owners := {}
var homes := {}
var names := {}
var truces := {}
var friends := {}
var builds := {}
var camps := {}
var holds := {}
var wide: int = int(G.cfg.map.width)
var estate
var _plans := {}
var place: Label
var cities := {}
var marches := {}
var selected := Vector2i(-999, 0)
var canvas: Control
## 地貌画在这一层，四周多画一圈；拖动时只平移，移出那一圈才重画。
var land: Control
var soil: Control ## 地皮与画件，垫在城寨名牌之下
const SPARE := 150.0
var _drawn := Vector3(0, 0, 1) ## 上次重画时的镜头与缩放
var _seen := [] ## 上一帧的镜头、缩放与画幅
var _still := 0.0
var over: Control
var bursts := []
var march_box: VBoxContainer
var info: Label
var _press := Vector2.ZERO
var _moved := false
var _last_center := Vector2i(-999, 0)
var _touches := {}
var _pinch := 0.0
var ground: ColorRect
var sky: ColorRect ## 云影与远近，盖在地貌之上、部队之下
var _hex := PackedVector2Array()
var _near_mine := {}
var trail: Array[Vector2i] = [] ## 铺路预览：依次要占的格子
var _stale := true ## 自家近旁待重算

func setup() -> void:
	estate = preload("res://scripts/estate.gd").new()
	estate.world = self
	estate.main = main
	add_child(estate)
	for i in 6:
		_hex.append(Vector2.from_angle(PI / 6 + i * PI / 3) * S)
	ground = ColorRect.new()
	UI.cover(ground)
	ground.material = UI.shader("ground")
	for k in ["meadow", "steppe", "wood", "rock", "sand", "water", "field"]:
		ground.material.set_shader_parameter(k, UI.tex("res://art/terrain/%s.jpg" % k))
	for k in ["splat", "relief", "trace"]:
		ground.material.set_shader_parameter(k, UI.tex("res://art/terrain/%s.png" % k))
	canvas = Control.new()
	canvas.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	canvas.clip_contents = true
	canvas.mouse_filter = MOUSE_FILTER_STOP
	canvas.gui_input.connect(_input_map)
	add_child(canvas)
	move_child(canvas, 0)
	land = Control.new()
	UI.cover(land)
	land.draw.connect(_paint)
	canvas.add_child(land)
	soil = Control.new()
	UI.cover(soil)
	soil.show_behind_parent = true
	soil.material = UI.shader("soil")
	soil.draw.connect(_paint_soil)
	land.add_child(soil)
	add_child(ground)
	move_child(ground, 0)
	# 部队单独一层：只有它每帧重画，地貌仅在移动视角时重画
	over = Control.new()
	UI.cover(over)
	over.clip_contents = true
	over.draw.connect(_paint_over)
	add_child(over)
	move_child(over, 2)
	sky = ColorRect.new()
	UI.cover(sky)
	sky.material = UI.shader("sky")
	sky.material.set_shader_parameter("cloud", UI.tex("res://art/terrain/cloud.png"))
	add_child(sky)
	move_child(sky, 2)
	var top := UI.row(body)
	info = UI.label("", 26, UI.TEXT)
	info.add_theme_stylebox_override("normal", UI.skin("tab", 16))
	UI.outline(info, 8, Color.BLACK)
	UI.spacer(top)
	for x in [["回城", func(): _center(G.player.home)], ["寻地", _seek], ["舆图", _atlas], ["大势", main.panels.trend.open]]:
		var tb := UI.button(x[0], x[1])
		tb.add_theme_font_size_override("font_size", 26 if Lang.en else 32)
		top.add_child(tb)
	place = UI.label("", 26, UI.BRONZE)
	place.size_flags_horizontal = SIZE_SHRINK_BEGIN
	place.add_theme_stylebox_override("normal", UI.skin("tab", 16))
	var where := UI.row(body, 8)
	where.add_child(info)
	where.add_child(place)
	march_box = UI.col(body, 6)
	march_box.size_flags_horizontal = SIZE_SHRINK_BEGIN
	march_box.custom_minimum_size.x = 480
	G.pushed.connect(_on_push)
	var t := Timer.new()
	t.wait_time = 12
	t.autostart = true
	add_child(t)
	t.timeout.connect(func(): _last_center.x = -999)
	_enter()

func _enter() -> void:
	main.panels.trend.load_()
	if G.player.allianceId != null:
		main.panels.guild._load()
	if G.player.home == null:
		var d = await G.req("map.enter")
		if d == null:
			main.go("city")
			return
		_arrive()
	elif G.quest().get("metric", "") == "enter":
		await G.req("map.enter")
		if is_inside_tree():
			_center(G.player.home)
	elif is_inside_tree():
		_center(G.player.home)

func pos(q: float, r: float) -> Vector2:
	return Vector2(S * sqrt(3.0) * (q + r / 2.0), S * 1.5 * r)

func at(p: Vector2) -> Vector2i:
	var q := (sqrt(3.0) / 3.0 * p.x - p.y / 3.0) / S
	var r := (2.0 / 3.0 * p.y) / S
	var x := roundf(q)
	var z := roundf(r)
	var y := roundf(-q - r)
	if absf(x - q) > absf(y + q + r) and absf(x - q) > absf(z - r):
		x = -y - z
	elif absf(z - r) >= absf(y + q + r):
		z = -x - y
	return Vector2i(int(x), int(z))

func tile(h: Vector2i) -> Dictionary:
	var c := h.x + floori(h.y / 2.0)
	if h.y < 0 or h.y >= wide or c < 0 or c >= wide:
		return {}
	return G.cfg.map.tiles[h.y * wide + c]

func _center(p) -> void:
	if p != null:
		cam = pos(p.q, p.r)

func _screen(p: Vector2) -> Vector2:
	return (p - cam) * zoom + size / 2

func _process(_d: float) -> void:
	if canvas == null or G.player.is_empty() or G.player.home == null:
		return
	var c := at(cam)
	if _hexdist(c, _last_center) >= 4:
		_last_center = c
		_load(c)
	_shift(_d)
	var t := tile(c)
	if place != null and not t.is_empty() and int(t.region) != _here:
		_here = int(t.region)
		var g := _region(_here)
		place.text = "%s州 · %s" % [g.name, {"birth": "出生州", "middle": "中州", "heart": "王畿"}.get(g.get("kind", ""), "")]
	# 图上没有动静时，部队层也歇着
	var live: bool = marches.size() > 0 or bursts.size() > 0 or _hurt or main.panels.guild.info.get("alliance", {}).get("orders", []).size() > 0
	if live or _lively:
		over.queue_redraw()
	_lively = live

var _here := -1
var _hurt := false
var _lively := true

## 镜头动了：地表随参数走，地貌层整体平移缩放；露出边缘或缩放走样时才重画。
func _shift(d: float) -> void:
	var now := [cam, zoom, size]
	if now == _seen:
		_still += d
		if _still > 0.12 and zoom != _drawn.z:
			land.queue_redraw()
		return
	_still = 0.0
	var fresh: bool = _seen.is_empty() or _seen[2] != size
	_seen = now
	for k in [[&"cam", cam], [&"zoom", zoom], [&"view", size]]:
		ground.material.set_shader_parameter(k[0], k[1])
		sky.material.set_shader_parameter(k[0], k[1])
	soil.material.set_shader_parameter("zoom", zoom)
	var from := Vector2(_drawn.x, _drawn.y)
	var k := zoom / _drawn.z
	land.scale = Vector2.ONE * k
	land.position = (from - cam) * zoom + size / 2 * (1 - k)
	var out := size / 2 / zoom + (cam - from).abs() - size / 2 / _drawn.z
	_perch()
	if fresh or maxf(out.x, out.y) > SPARE or k < 0.8 or k > 1.25:
		land.queue_redraw()

func _hexdist(a: Vector2i, b: Vector2i) -> int:
	var d := a - b
	return maxi(maxi(absi(d.x), absi(d.y)), absi(d.x + d.y))

func _load(c: Vector2i) -> void:
	var r := clampi(c.y, 0, wide - 1)
	var column := clampi(c.x + floori(c.y / 2.0), 0, wide - 1)
	var d = await G.req("map.view", {"q": column - floori(r / 2.0), "r": r, "radius": 14}, true)
	if d == null or not is_inside_tree():
		return
	for t in d.tiles:
		var k := Vector2i(int(t.q), int(t.r))
		owners[k] = t.owner
		homes[k] = t.home
		names[k] = t.get("ownerName")
		truces[k] = float(t.get("truce", 0))
		friends[k] = t.get("friend", false)
		builds.erase(k)
		camps.erase(k)
		holds.erase(k)
	for x in d.get("builds", []):
		builds[Vector2i(int(x.q), int(x.r))] = x
	for x in d.get("camps", []):
		camps[Vector2i(int(x.q), int(x.r))] = x
	for x in d.get("holds", []):
		holds[Vector2i(int(x.q), int(x.r))] = x
	for x in d.cities:
		cities[Vector2i(int(x.q), int(x.r))] = x
	marches.clear()
	for m in d.marches:
		marches[m.id] = m
	_march_list()
	land.queue_redraw()

func _on_push(kind: String, data) -> void:
	if kind == "map.update":
		var k := Vector2i(int(data.q), int(data.r))
		if data.has("owner"):
			if data.owner == G.player.id and owners.get(k) != data.owner and tile(k).get("level", 0) > 0:
				_planted(k)
			owners[k] = data.owner
		if data.has("home"):
			homes[k] = data.home
		if data.has("ownerName"):
			names[k] = data.ownerName
		if data.has("truce"):
			truces[k] = float(data.truce)
		for kind_ in [["build", builds], ["camp", camps], ["hold", holds]]:
			if data.has(kind_[0]):
				kind_[1].erase(k)
				if data[kind_[0]] != null:
					kind_[1][k] = data[kind_[0]]
		if data.get("build") != null:
			builds[k]["foe"] = data.build.allianceId != G.player.allianceId
		if data.get("hold") != null:
			holds[k]["friend"] = relation(data.hold.playerId) != "enemy"
		if data.has("cityId") and cities.has(k):
			cities[k].merge(data, true)
		land.queue_redraw()
	elif kind == "camps":
		camps.clear()
		_last_center.x = -999
	elif kind == "march.update":
		var was: Dictionary = marches.get(data.id, {})
		if was.get("status", "") == "outbound" and data.status == "returning" and was.action in ["occupy", "contest", "sweep", "siege", "raid", "raze"] and G.now() >= was.end - 1500:
			_burst(Vector2i(int(was.to.q), int(was.to.r)), was.action in ["siege", "raze"], data.playerId == G.player.id)
		if was.has("pave") or data.has("pave"):
			land.queue_redraw()
		marches[data.id] = data
		if data.status == "done":
			marches.erase(data.id)
		_march_list()

func refresh() -> void:
	if info == null:
		return
	_stale = true
	var v = G.player.get("vassal")
	info.text = "领地 %d/%d  第 %d 天 · %s" % [G.player.lands.size(), int(G.player.get("caps", {}).get("land", G.effect("keep").landCap)), int(G.season.get("day", 1)), G.season.get("phase", "")]
	if v != null and float(v.until) > G.now():
		info.text += "   " + "臣服于 %s" % Lang.say(v.name)
	land.queue_redraw()

func _march_list() -> void:
	UI.clear(march_box)
	for m in marches.values():
		# 冲着我方领地或主城来的敌军，先报警
		if m.status == "outbound" and m.action in ["contest", "siege", "raze"] and relation(m.playerId) == "enemy" and _rel(Vector2i(int(m.to.q), int(m.to.r))) == "mine":
			var a := PanelContainer.new()
			a.add_theme_stylebox_override("panel", UI.skin("red", 16))
			march_box.add_child(a)
			var line := UI.row(a)
			var clock := UI.countdown(m.start, m.end, "敌军来袭 ")
			clock.get_child(0).add_theme_color_override("font_color", Color("ffe9c8"))
			line.add_child(clock)
			var there: Dictionary = m.to
			var go := UI.button("查看", func(): _center(there))
			go.custom_minimum_size = Vector2(110, 64)
			go.add_theme_font_size_override("font_size", 26)
			line.add_child(go)
		if m.playerId != G.player.id or m.status == "done":
			continue
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", UI.skin("tab", 16))
		march_box.add_child(p)
		var h := UI.row(p)
		var what: String = "铺路 %d/%d" % [int(m.pave.leg) + 1, m.pave.cells.size()] if m.get("pave") != null else ACTS[m.action]
		if m.status == "stationed":
			h.add_child(UI.label("%s队 驻守中" % m.teamId, 26))
			UI.spacer(h)
			var there: Dictionary = m.to
			var go := UI.button("查看", func(): _center(there))
			go.custom_minimum_size = Vector2(110, 64)
			go.add_theme_font_size_override("font_size", 26)
			h.add_child(go)
		elif m.status == "working":
			h.add_child(UI.countdown(m.start, m.end, "%s队 %s " % [m.teamId, "屯田中" if m.action == "farm" else "练兵中"]))
		elif m.get("hush", false):
			h.add_child(UI.countdown(m.start - G.ms(3600), m.start, "%s队 定于 %s 抵达，出发尚余 " % [m.teamId, G.hour(m.end)]))
		else:
			h.add_child(UI.countdown(m.start, m.end, "%s队 %s " % [m.teamId, "返程" if m.status == "returning" else "待发" if m.status == "waiting" else what]))
		if m.status != "returning":
			var b := UI.button("召回", func():
				var d = await G.req("march.recall", {"marchId": m.id})
				if d != null:
					_on_push("march.update", d.march))
			b.custom_minimum_size = Vector2(110, 64)
			b.add_theme_font_size_override("font_size", 26)
			h.add_child(b)

func _input_map(e: InputEvent) -> void:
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
				_zoom(d / _pinch)
			_pinch = d
			_moved = true
	elif e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed:
			_zoom(1.08)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed:
			_zoom(0.92)
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				_press = e.position
				_moved = false
			elif not _moved:
				var h := at((e.position - size / 2) / zoom + cam)
				if not tile(h).is_empty():
					selected = h
					land.queue_redraw()
					_tile_panel()
	elif e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT and _touches.size() < 2:
		if e.position.distance_to(_press) > 16:
			_moved = true
		if _moved:
			cam -= e.relative / zoom
			var edge := pos(0, wide - 1)
			cam = cam.clamp(Vector2.ZERO, Vector2(S * sqrt(3.0) * wide, edge.y))

func _zoom(f: float) -> void:
	zoom = clampf(zoom * f, 0.55, 1.6)

func relation(id) -> String:
	if id == null or id == "":
		return ""
	if id == G.player.id:
		return "mine"
	var a = G.player.allianceId
	if a != null and main.panels.members.has(id):
		return "ally"
	return "enemy"

const REL := {"mine": Color("c79a4b"), "ally": Color("6f8f62"), "enemy": Color("a13a2e")}

func _sprite(id: String, o: Vector2, width: float, tone := Color.WHITE) -> bool:
	var t := _pic(id)
	if t == null:
		return false
	var s := Vector2(width, width * t.get_height() / t.get_width()) * zoom
	land.draw_texture_rect(t, Rect2(o - Vector2(s.x / 2, s.y * 0.72), s), false, tone)
	return true

## 名牌压在地块、地级与选框之上，最后一并画出。
var _tags := []

func _paint() -> void:
	_drawn = Vector3(cam.x, cam.y, zoom)
	land.scale = Vector2.ONE
	land.position = Vector2.ZERO
	_perch()
	_hurt = cities.values().any(func(c): return c.get("hp") != null and float(c.hp) < float(_city(c.get("cityId", c.get("id", ""))).get("hp", 0)))
	var half := size / 2 / zoom + Vector2.ONE * SPARE
	var r0 := floori((cam.y - half.y) / (S * 1.5)) - 1
	var r1 := ceili((cam.y + half.y) / (S * 1.5)) + 2
	var c0 := floori((cam.x - half.x) / (S * sqrt(3.0))) - 1
	var c1 := ceili((cam.x + half.x) / (S * sqrt(3.0))) + 1
	var cells := []
	for r in range(r0, r1 + 1):
		for c in range(c0, c1 + 1):
			var h := Vector2i(c - floori(r / 2.0), r)
			if r >= 0 and r < wide and c >= 0 and c < wide:
				cells.append([h, tile(h), _screen(pos(h.x, h.y))])
	_ground = cells
	soil.queue_redraw()
	# 城池最后画，城名不被邻格遮住
	var wild := []
	var towns := []
	for x in cells:
		(wild if x[1].cityId == null and homes.get(x[0]) == null else towns).append(x)
	_tags.clear()
	for x in wild + towns:
		var h: Vector2i = x[0]
		var t: Dictionary = x[1]
		var o: Vector2 = x[2]
		if homes.get(h) != null:
			var mine: bool = homes[h] == G.player.id
			_ring(o, 1.25 if mine else 1.0, REL[_rel(h)])
			_sprite("home%d" % (clampi(ceili(G.keep() / 5.0), 1, 4) if mine else 2), o, S * (2.7 if mine else 2.1))
			_tags.append([o + Vector2(0, 62) * zoom, G.player.name if mine else names[h] if names.get(h) != null else "主城", REL[_rel(h)]])
		elif t.cityId != null:
			var ct: Dictionary = cities.get(h, {})
			var info_: Dictionary = _city(t.cityId)
			var ours: bool = ct.get("allianceId") != null and ct.get("allianceId") == G.player.allianceId
			var tone: Color = REL["ally"] if ours else REL["enemy"] if ct.get("allianceId") != null else Color("d8c49a")
			if ct.get("allianceId") != null:
				# 已有归属的城池：脚下敌我光圈
				_ring(o, 1.5, tone)
			var gate: bool = info_.kind == "gate"
			_sprite("pass" if gate else _any("town%d" % clampi(int(info_.tier) - 1, 1, 4), "city%d" % mini(int(info_.tier), 3)), o, S * (2.7 if gate else 2.5 + 0.42 * int(info_.tier)))
			_tags.append([o + Vector2(0, 66) * zoom, info_.name + (" · 我盟" if ours else " · " + ct.holder if ct.get("holder") != null else ""), tone])
			if ct.get("allianceId") != null or float(ct.get("hp", info_.hp)) < float(info_.hp):
				_gauge(o + Vector2(0, 74) * zoom, float(ct.get("hp", info_.hp)) / float(info_.hp), tone)
		elif t.terrain != "mountain":
			if camps.has(h):
				_sprite("c_" + camps[h].kind, o + Vector2(0, 6) * zoom, S * 1.35)
			if builds.has(h):
				_works(h, o)
			if holds.has(h):
				_hold(h, o)
			if truces.get(h, 0.0) > G.now() and owners.get(h) != null:
				_sprite("flag", o + Vector2(-30, 16) * zoom, S * 0.85)
	if selected.x != -999:
		var s := PackedVector2Array()
		for v in _hex:
			s.append(_screen(pos(selected.x, selected.y)) + v * zoom)
		s.append(s[0])
		land.draw_polyline(s, Color(0.1, 0.06, 0.03, 0.6), 9, true)
		land.draw_polyline(s, Color("ffe6a6"), 5, true)
	for x in _tags:
		_plaque(x[0], x[1], x[2])
	_paint_trail()

## 铺路的格子：预览时编号俱全；进行中只标还没占下的。
func _paint_trail() -> void:
	var lines := [[trail, 0]]
	if trail.is_empty():
		for m in marches.values():
			if m.get("pave") != null:
				lines.append([m.pave.cells.map(func(x): return Vector2i(int(x.q), int(x.r))), int(m.pave.leg)])
	for line in lines:
		var list: Array = line[0]
		var run := PackedVector2Array()
		for i in range(line[1], list.size()):
			var o := _screen(pos(list[i].x, list[i].y))
			run.append(o)
			var pts := PackedVector2Array()
			for v in _hex:
				pts.append(o + v * zoom * 0.93)
			land.draw_colored_polygon(pts, Color(1.0, 0.8, 0.36, 0.3))
			pts.append(pts[0])
			land.draw_polyline(pts, Color(0.12, 0.07, 0.03, 0.7), 9 * zoom, true)
			land.draw_polyline(pts, Color("ffd98a"), 4 * zoom, true)
		if run.size() > 1:
			land.draw_polyline(run, Color(0.12, 0.07, 0.03, 0.75), 13 * zoom, true)
			land.draw_polyline(run, Color("ffe6a6"), 6 * zoom, true)
		for i in run.size():
			var o := run[i]
			var end: bool = i == run.size() - 1
			land.draw_circle(o, 29 * zoom, Color("1c120b"), true, -1, true)
			land.draw_circle(o, 25 * zoom, Color("8f2f22") if end else Color("c79a4b"), true, -1, true)
			var text := str(line[1] + i + 1)
			var fs := int(31 * zoom)
			var w := UI.title_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			land.draw_string(UI.title_font, o + Vector2(-w / 2, fs * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("fff1cf") if end else Color("24170d"))

var _ground := []
const EDGE := [Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, -1), Vector2i(1, 0)]
const OPEN := Color(1, 0.93, 0.7)

## 地皮：领地连片染色、只描外缘；紧邻自家的可占之地泛一层微光。其上铺画件。
func _paint_soil() -> void:
	if _stale:
		_near_mine.clear()
		for l in G.player.lands + ([G.player.home] if G.player.home != null else []):
			for d in EDGE:
				_near_mine[Vector2i(int(l.q), int(l.r)) + d] = true
	_stale = false
	for x in _ground:
		var h: Vector2i = x[0]
		var rel := _rel(h)
		var open := _open(h)
		if rel == "" and not open:
			continue
		var pts := PackedVector2Array()
		for v in _hex:
			pts.append(x[2] + v * zoom)
		var tone: Color = OPEN if open else REL[rel]
		soil.draw_colored_polygon(pts, Color(tone, 0.07 if open else 0.2))
		for i in 6:
			var n: Vector2i = h + EDGE[i]
			if open and not _open(n) and _rel(n) == "":
				soil.draw_line(pts[i], pts[(i + 1) % 6], Color(tone, 0.3), 2.5 * zoom, true)
			elif not open and _rel(n) != rel:
				soil.draw_line(pts[i], pts[(i + 1) % 6], Color(tone.lightened(0.15), 0.8), 4 * zoom, true)
	Terrain.paint(soil, cam, zoom, size, size / 2 / zoom + Vector2.ONE * SPARE, _taken)

## 紧邻自家、无主而可占。
func _open(h: Vector2i) -> bool:
	return _near_mine.has(h) and _rel(h) == "" and int(tile(h).get("level", 0)) > 0

func _rel(h: Vector2i) -> String:
	if homes.get(h) == null and owners.get(h) == null:
		return ""
	if friends.get(h, false) and relation(homes.get(h) if homes.get(h) != null else owners.get(h)) == "enemy":
		return "ally"
	return relation(homes.get(h) if homes.get(h) != null else owners.get(h))

## 同盟工事：营造中搭架，烽燧遇敌点火。
func _works(h: Vector2i, o: Vector2) -> void:
	var x: Dictionary = builds[h]
	var tone: Color = REL["enemy"] if x.get("foe", true) else REL["ally"]
	var raising: bool = float(x.end) > G.now()
	var art: String = "b_" + x.kind
	if x.kind == "beacon" and not raising:
		for m in marches.values():
			if m.status == "outbound" and relation(m.playerId) == "enemy" and _hexdist(h, Vector2i(int(m.to.q), int(m.to.r))) <= 9:
				art = "b_alarm"
	land.draw_set_transform(o + Vector2(0, 12) * zoom, 0, Vector2(1, 0.5))
	land.draw_circle(Vector2.ZERO, S * 0.95 * zoom, Color(tone, 0.34))
	land.draw_set_transform(Vector2.ZERO)
	_sprite("scaffold" if raising else art, o + Vector2(0, 8) * zoom, S * (1.5 if x.kind in ["fort", "works"] else 1.25), Color.WHITE)
	var full := float(G.find(G.cfg.war.structures, x.kind).hp)
	_tags.append([o + Vector2(0, 58) * zoom, G.find(G.cfg.war.structures, x.kind).name, tone])
	if x.hp < full:
		_gauge(o + Vector2(0, 64) * zoom, x.hp / full, tone)

func _gauge(o: Vector2, part: float, tone: Color) -> void:
	var w := 90 * zoom
	land.draw_rect(Rect2(o + Vector2(-w / 2 - 2, -2), Vector2(w + 4, 7 * zoom + 4)), Color(0.08, 0.05, 0.04))
	land.draw_rect(Rect2(o + Vector2(-w / 2, 0), Vector2(w * clampf(part, 0, 1), 7 * zoom)), tone.lightened(0.2))

## 分城与营寨：完工前搭架。
func _hold(h: Vector2i, o: Vector2) -> void:
	var x: Dictionary = holds[h]
	var tone: Color = REL["mine"] if x.playerId == G.player.id else REL["ally"] if x.get("friend", false) else REL["enemy"]
	land.draw_set_transform(o + Vector2(0, 12) * zoom, 0, Vector2(1, 0.5))
	land.draw_circle(Vector2.ZERO, S * 0.95 * zoom, Color(tone, 0.34))
	land.draw_set_transform(Vector2.ZERO)
	var branch: bool = x.kind == "branch"
	_sprite("scaffold" if float(x.end) > G.now() else "b_keep" if branch else "camp", o + Vector2(0, 8) * zoom, S * (1.7 if branch else 1.35))
	_tags.append([o + Vector2(0, 58) * zoom, x.name, tone])
	var full: float = float(G.find(G.cfg.war.holds, x.kind).hp) * int(x.level)
	if float(x.hp) < full:
		_gauge(o + Vector2(0, 64) * zoom, float(x.hp) / full, tone)

func focus(h: Vector2i) -> void:
	selected = h
	_center({"q": h.x, "r": h.y})
	_tile_panel()

## 此格有主城、工事、营寨或野营，草木田舍让位。
func _taken(c: Vector2i) -> bool:
	var h := Vector2i(c.x - floori(c.y / 2.0), c.y)
	return homes.get(h) != null or builds.has(h) or holds.has(h) or camps.has(h)

func _any(id: String, spare: String) -> String:
	return id if _pic(id) != null else spare

var _pics := {}
func _pic(id: String) -> Texture2D:
	if not _pics.has(id):
		_pics[id] = UI.tex("res://art/map/%s.png" % id)
	return _pics[id]

func _ring(o: Vector2, r: float, tone: Color) -> void:
	land.draw_set_transform(o + Vector2(0, 14) * zoom, 0, Vector2(1, 0.52))
	land.draw_circle(Vector2.ZERO, S * r * zoom, Color(tone, 0.3))
	land.draw_arc(Vector2.ZERO, S * r * zoom, 0, TAU, 48, tone.lightened(0.2), 5 * zoom, true)
	land.draw_set_transform(Vector2.ZERO)

func _plaque(o: Vector2, text: String, color: Color, on: CanvasItem = land) -> void:
	text = Lang.say(text)
	var fs := int(28 * zoom)
	var w := UI.title_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var r := Rect2(o + Vector2(-w / 2 - 16 * zoom, -28 * zoom), Vector2(w + 32 * zoom, 40 * zoom))
	on.draw_rect(r, Color(0.09, 0.06, 0.045, 0.92))
	on.draw_rect(Rect2(r.position, Vector2(r.size.x, 3 * zoom)), color)
	on.draw_string(UI.title_font, o + Vector2(-w / 2, 2 * zoom), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color.lightened(0.45))

## 交锋：金铁声、烟尘与火星，数秒后散去。
func _burst(h: Vector2i, big: bool, mine: bool) -> void:
	bursts.append({"h": h, "at": Time.get_ticks_msec(), "big": big})
	var p := _screen(pos(h.x, h.y))
	if Rect2(Vector2.ZERO, size).has_point(p):
		Sfx.play("hit_horse" if big else "hit_spear", 0.06, -5.0)
		UI.sparks(p, Color("f0a04a"), 60 if big else 30)
		if mine:
			Sfx.buzz(30)

## 夺得一地：插旗声、火星与产出飘字；头一块地隆重些。
func _planted(h: Vector2i) -> void:
	var t := tile(h)
	var hourly := int(G.cfg.map.guards[int(t.level) - 1].hourly)
	Sfx.buzz(40)
	UI.sparks(_screen(pos(h.x, h.y)), Color("ffd98a"), 50)
	var gain := "%s每小时 +%d" % [UI.nm(t.resource), hourly]
	if G.player.stats.get("occupy", 0) <= 1:
		UI.banner("第一块疆土", gain, "build")
	elif not paving():
		UI.toast("新得一地，%s每小时 +%d" % [UI.nm(t.resource), hourly])

## 初出城门：先看见群山大川，再缓缓落到自家城上。
func _arrive() -> void:
	arriving = true
	zoom = 0.55
	_center(G.player.home)
	cam += Vector2(-900, -1300)
	var to := pos(G.player.home.q, G.player.home.r)
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_method(func(v): cam = v, cam, to, 2.4)
	tw.tween_method(func(v): zoom = v, 0.55, 1.0, 2.4)
	tw.chain().tween_callback(func():
		UI.banner(place.text.get_slice(" ", 0) if place.text != "" else "天下", "已在此地立下基业，新手保护期内主城不会被攻打", "level")
		await get_tree().create_timer(1.8).timeout
		arriving = false)

func _put(id: String, o: Vector2, width: float, flip := false, tone := Color.WHITE) -> bool:
	var t := _pic(id)
	if t == null:
		return false
	var s := Vector2(width, width * t.get_height() / t.get_width()) * zoom
	over.draw_set_transform(o, 0, Vector2(-1 if flip else 1, 1))
	over.draw_texture_rect(t, Rect2(Vector2(-s.x / 2, -s.y * 0.8), s), false, tone)
	over.draw_set_transform(Vector2.ZERO)
	return true

## 队旗：颜色分敌我，字为主将姓氏或行动。
func _banner(o: Vector2, text: String, color: Color) -> void:
	text = Lang.say(text).left(1)
	var z := zoom
	var sway := sin(Time.get_ticks_msec() / 260.0 + o.x) * 4 * z
	over.draw_line(o, o + Vector2(0, -92) * z, Color("2a1d13"), 5 * z)
	var pts := PackedVector2Array([o + Vector2(0, -92) * z, o + Vector2(44 * z + sway, -88 * z), o + Vector2(38 * z + sway, -66 * z), o + Vector2(46 * z + sway, -46 * z), o + Vector2(0, -44) * z])
	over.draw_colored_polygon(pts, color.darkened(0.25))
	over.draw_polyline(pts, color.lightened(0.35), 2 * z)
	over.draw_string(UI.title_font, o + Vector2(8 * z + sway * 0.5, -57 * z), text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(27 * z), Color("f4e6c6"))

func _unit_art(m: Dictionary) -> String:
	if m.action == "scout":
		return "rider"
	if m.action in ["siege", "raze"]:
		return "tower"
	if m.playerId == G.player.id and G.player.teams.has(m.teamId):
		return {"spear": "foot", "shield": "foot", "bow": "archers", "horse": "cavalry"}.get(G.get_cfg("heroes", G.player.teams[m.teamId].heroIds[0]).troop, "foot")
	return "foot"

## 军令落在图上：插旗为号，盟友一眼可见。
func _orders() -> void:
	var g: Dictionary = main.panels.guild.info
	if g.is_empty() or G.player.allianceId == null:
		return
	for x in g.alliance.orders:
		if float(x.until) < G.now():
			continue
		var o := _screen(pos(x.q, x.r))
		if not Rect2(-120, -120, size.x + 240, size.y + 240).has_point(o):
			continue
		var lift := sin(Time.get_ticks_msec() * 0.003) * 6 * zoom
		_put("b_banner", o + Vector2(0, -20 * zoom + lift), S * 1.1)
		_plaque(o + Vector2(0, -92 * zoom + lift), G.find(G.cfg.war.orders, x.type).name, Color("e6b25a"), over)

func _paint_over() -> void:
	_orders()
	var now := Time.get_ticks_msec()
	for m in marches.values():
		if m.status == "done":
			continue
		var color: Color = REL[relation(m.playerId)]
		var mark: String = {"scout": "斥", "siege": "攻", "garrison": "守", "occupy": "拓", "contest": "夺", "sweep": "肃", "raid": "剿", "raze": "拔", "farm": "屯", "drill": "练", "relieve": "援"}[m.action]
		if m.playerId == G.player.id and m.action != "scout" and G.player.teams.has(m.teamId):
			mark = G.get_cfg("heroes", G.player.teams[m.teamId].heroIds[0]).name
		var a := _screen(pos(m.from.q, m.from.r))
		var b := _screen(pos(m.to.q, m.to.r))
		if m.status == "stationed":
			_put("post", b + Vector2(34, 12) * zoom, S * 0.9)
			_banner(b + Vector2(-30, 18) * zoom, mark, color)
			continue
		if m.status == "working":
			_put("cart" if m.action == "farm" else "b_drum", b + Vector2(34, 12) * zoom, S * 0.9)
			_banner(b + Vector2(-30, 18) * zoom, mark, color)
			continue
		if m.status == "waiting" or m.get("hush", false):
			_put("camp", a + Vector2(70, 26) * zoom, S * 1.2)
			_banner(a + Vector2(70, 10) * zoom, mark, color)
			continue
		var k := clampf((G.now() - m.start) / maxf(m.end - m.start, 1), 0, 1)
		var p := a.lerp(b, k)
		# 未走完的路：流动的箭羽
		var dir := (b - a).normalized()
		var left := p.distance_to(b)
		var gap := 34.0 * zoom
		var off := fmod(now * 0.045 * zoom, gap)
		while off < left:
			var c := p + dir * off
			var fade := minf(1.0, minf(off, left - off) / (40 * zoom))
			over.draw_polyline(PackedVector2Array([c - dir * 9 * zoom + dir.orthogonal() * 8 * zoom, c, c - dir * 9 * zoom - dir.orthogonal() * 8 * zoom]), Color(color.lightened(0.3), fade), 5 * zoom)
			off += gap
		# 马蹄扬尘
		for i in 5:
			var life := fmod(now / 900.0 + i * 0.2, 1.0)
			over.draw_circle(p - dir * (20 + life * 46) * zoom + Vector2(sin(i * 9.1) * 12, 10 - life * 14) * zoom, (6 + life * 15) * zoom, Color(0.62, 0.53, 0.4, 0.3 * (1 - life)))
		var bob := Vector2(0, -absf(sin(now / 130.0)) * 4 * zoom)
		var art := _unit_art(m)
		# 脚下的暗影与敌我色圈，让部队从地貌里跳出来
		over.draw_set_transform(p + Vector2(0, 26) * zoom, 0, Vector2(1, 0.42))
		over.draw_circle(Vector2.ZERO, 74 * zoom, Color(0.05, 0.03, 0.02, 0.5))
		over.draw_arc(Vector2.ZERO, 74 * zoom, 0, TAU, 40, Color(color.lightened(0.15), 0.85), 5 * zoom, true)
		over.draw_set_transform(Vector2.ZERO)
		if m.action == "siege" and m.status == "outbound":
			# 攻城纵队：投石车殿后，冲车与楼车在前
			_put("catapult", p + bob - dir * 118 * zoom + Vector2(0, 14) * zoom, S * 1.3, dir.x < 0, LIT)
			_put("ram", p - bob + dir * 112 * zoom + Vector2(0, 18) * zoom, S * 1.4, dir.x < 0, LIT)
		elif m.status == "returning" and m.action in ["occupy", "contest", "sweep"]:
			_put("cart", p - bob - dir * 100 * zoom + Vector2(0, 16) * zoom, S * 1.2, dir.x < 0, LIT)
		if not _put(art, p + bob + Vector2(0, 16) * zoom, S * (1.5 if art in ["tower", "rider"] else 2.0), dir.x < 0, LIT):
			_put_token(p + bob, art, color)
		_banner(p + bob + Vector2(-8, -56) * zoom, mark, color)
	for x in bursts.duplicate():
		var age: float = (now - x.at) / (5000.0 if x.big else 2600.0)
		if age > 1:
			bursts.erase(x)
			continue
		var o := _screen(pos(x.h.x, x.h.y))
		var fade := 1 - age
		if not _put("smoke", o + Vector2(0, 10 - age * 40) * zoom, S * (1.1 + age * 0.5), false, Color(1, 1, 1, fade)):
			for i in 9:
				var v := Vector2.from_angle(i * 2.4) * (14 + age * 46)
				over.draw_circle(o + (v * Vector2(1, 0.6) - Vector2(0, age * 70)) * zoom, (16 + age * 26) * zoom, Color(0.2, 0.17, 0.15, 0.42 * fade))
		if x.big and age < 0.8:
			for i in 3:
				var lick := 0.85 + 0.15 * sin(now / 90.0 + i * 2)
				_put("fire", o + Vector2(-52 + i * 52, 14 + (i % 2) * 14) * zoom, S * (0.55 + 0.12 * (i % 2)) * lick, i == 1, Color(1, 1, 1, minf(1, (0.8 - age) * 4)))
		if age < 0.7:
			_put("broken", o + Vector2(0, 30) * zoom, S * 0.9, false, Color(1, 1, 1, 1 - age))
	# 城防受损的城池起烟
	for h in cities:
		var c: Dictionary = cities[h]
		if c.get("hp") != null and float(c.hp) < float(_city(c.get("cityId", c.get("id", ""))).get("hp", 0)):
			_put("fire", _screen(pos(h.x, h.y)) + Vector2(30, -10) * zoom, S * 0.7)

func _put_token(o: Vector2, art: String, color: Color) -> void:
	over.draw_circle(o, 31 * zoom, Color("1a120c"))
	over.draw_arc(o, 30 * zoom, 0, TAU, 32, color, 5 * zoom, true)
	var t := UI.tex("res://art/icons/%s.png" % {"cavalry": "horse", "rider": "horse", "archers": "bow", "tower": "shield"}.get(art, "spear"))
	if t != null:
		var s := Vector2(46, 46 * float(t.get_height()) / t.get_width()) * zoom
		over.draw_texture_rect(t, Rect2(o - s / 2, s), false)

func _city(id: String) -> Dictionary:
	if _towns.is_empty():
		for c in G.cfg.map.cities:
			_towns[c.id] = c
	return _towns.get(id, {})

var _towns := {}

func _adjacent(h: Vector2i) -> bool:
	for d in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, -1)]:
		var n: Vector2i = h + d
		if relation(owners.get(n)) in ["mine", "ally"] or relation(homes.get(n)) in ["mine", "ally"]:
			return true
		var c: Dictionary = cities.get(n, {})
		if c.get("allianceId") != null and c.allianceId == G.player.allianceId:
			return true
	return false

var _want := {"kind": "", "lv": 0}

## 合于所求的空地，由近及远；不限等级时先列相连而易取的。held 为天下已占之格。
func _lands(held: Dictionary) -> Array:
	var out := []
	if G.player.home == null:
		return out
	var home := Vector2i(int(G.player.home.q), int(G.player.home.r))
	var mine: Array = [home] + G.player.lands.map(func(l): return Vector2i(int(l.q), int(l.r)))
	var here := int(tile(home).region)
	for i in G.cfg.map.tiles.size():
		var t: Dictionary = G.cfg.map.tiles[i]
		var lv := int(t.level)
		if lv == 0 or held.has(i) or _want.lv > 0 and lv != _want.lv or t.resource != _want.kind and (_want.kind != "" or t.resource == "coin"):
			continue
		var h := Vector2i(int(t.q), int(t.r))
		if owners.get(h) != null or homes.get(h) != null or builds.has(h) or _hexdist(h, home) > 40 and int(t.region) != here:
			continue
		var far := 999
		for m in mine:
			far = mini(far, _hexdist(h, m))
		# 隔州有山，须绕关隘，排在本州之后
		out.append([far + (0 if int(t.region) == here else 200) + (0 if _want.lv > 0 else 0 if far == 1 else 400) + (0.0 if _want.lv > 0 else lv * 30.0), h, far, t])
	out.sort_custom(func(a, b): return a[0] < b[0])
	return out

func _held() -> Dictionary:
	var d = await G.req("map.powers", {}, true)
	var held := {}
	for id in d.lands if d != null else {}:
		for i in d.lands[id]:
			held[int(i)] = true
	return held

func _find_land() -> void:
	_want = {"kind": "", "lv": 0}
	var list := _lands(await _held())
	if list.is_empty():
		UI.toast("附近没有可占领的空地")
	else:
		focus(list[0][1])

## 寻地：挑物产与等级，由近及远列出空地，点按即达。
func _seek() -> void:
	var held: Dictionary = await _held()
	UI.modal("寻地", func(b):
		UI.tabs(b, [["", "不限"]] + ["food", "wood", "stone", "iron", "coin"].map(func(k): return [k, UI.nm(k)]), _want.kind, func(k): _want.kind = k)
		var levels := UI.tabs(b, [["0", "不限"]] + range(1, 9).map(func(i): return [str(i), "%d级" % i]), str(_want.lv), func(k): _want.lv = int(k))
		if levels is GridContainer:
			levels.columns = 5
		var list := _lands(held)
		if list.is_empty():
			b.add_child(UI.label("近处没有这样的空地，换个等级或物产再寻。", 30, UI.DIM, true))
			return
		var go := func(h: Vector2i):
			UI.close_all()
			focus(h)
		b.add_child(UI.button("寻地：去最近的一处", go.bind(list[0][1]), true))
		for x in list.slice(0, 8):
			var r := UI.row(UI.card(b), 16)
			r.add_child(Terrain.sample(x[3].resource, int(x[3].level), 110))
			var c := UI.col(r, 2)
			c.size_flags_horizontal = SIZE_EXPAND_FILL
			c.add_child(UI.label("%d 级%s地" % [int(x[3].level), UI.nm(x[3].resource)], 32))
			c.add_child(UI.label("与领地相连，可直接占领" if x[2] == 1 else "距领地 %d 格 · %s州" % [x[2], _region(int(x[3].region)).name], 26, UI.GREEN.lightened(0.2) if x[2] == 1 else UI.DIM))
			r.add_child(UI.button("前往", go.bind(x[1])))
	, 0.8)

func _siege_state(b: Node, city: Dictionary, st: Dictionary) -> bool:
	var tier := int(city.tier)
	var open: bool = tier <= int(main.panels.trend.tier)
	var gate: bool = city.kind == "gate"
	var need := int(G.cfg.war.suburbs[tier])
	var have := int(st.get("suburbs", 0))
	var near := _adjacent(selected) if gate else have >= need
	var waves: int = city.waves.size()
	var broken := int(st.get("broken", 0))
	var steps := [
		[open, "天下大势已至，此城开放" if open else "天下大势未到，尚不可攻"],
		[near, ("已占得关前之地" if near else "须先占得与关隘相接的领地") if gate else "城郊：本盟已占 %d / %d 块" % [have, need]],
		[broken >= waves, "守军：已破 %d / %d 阵（%d 分钟后重整）" % [broken, waves, int(G.cfg.war.waveMinutes)]],
		[false, "城防：%s / %s（每时自复 %d%%）" % [UI.num(st.get("hp", city.hp)), UI.num(city.hp), int(G.cfg.war.cityRegen)]]]
	var v := UI.card(b)
	for i in steps.size():
		var r := UI.row(v, 14)
		var n := UI.title(["一", "二", "三", "四"][i], 34, UI.GREEN if steps[i][0] else UI.BRONZE)
		n.custom_minimum_size.x = 48
		r.add_child(n)
		r.add_child(UI.label(steps[i][1], 29, UI.GREEN.lightened(0.2) if steps[i][0] else UI.TEXT, true))
	v.add_child(UI.bar(float(st.get("hp", city.hp)), float(city.hp), 14))
	return open and near

func _tile_panel() -> void:
	_plans = {}
	var h := selected
	var t := tile(h)
	if t.is_empty():
		return
	var terrain: String = G.find(G.cfg.map.terrain, t.terrain).get("name", "")
	var region: String = _region(int(t.region)).name
	var city := _city(t.cityId) if t.cityId != null else {}
	var seat := {}
	if homes.get(h) != null:
		var got = await G.req("map.home", {"q": h.x, "r": h.y})
		if got == null or selected != h:
			return
		seat = got
	var heading: String = seat.name if not seat.is_empty() else city.name if not city.is_empty() else "%s · %s" % [region, terrain]
	var here := {"q": h.x, "r": h.y}
	var s := {}
	_reveal(h)
	_tab(h)
	UI.sheet(heading, func(b):
		var owner = homes.get(h) if homes.get(h) != null else owners.get(h)
		var rel := _rel(h)
		var top := UI.row(b, 20)
		top.add_child(UI.label("（%d，%d）  %s州" % [h.x, h.y, region], 28, UI.DIM))
		if rel != "":
			top.add_child(UI.label({"mine": "归属：我方", "ally": "归属：盟友", "enemy": "归属：%s" % (names[h] if names.get(h) != null else "其他城主")}[rel], 30, REL[rel].lightened(0.35)))
		if t.terrain == "mountain":
			b.add_child(UI.label("山势险绝，部队无法通行。", 32, UI.TEXT))
			return
		var acts := []
		if not city.is_empty():
			acts = _town_panel(b, h, here, city)
		elif not seat.is_empty():
			if rel != "mine":
				_plan(b, here, rel)
			acts = estate.home(b, here, rel, seat)
		else:
			_plan(b, here, rel)
			acts = _land_panel(b, h, here, t, rel)
		UI.acts(b, acts + _tools(here), s), 0.62)

## 选中的地块若会被半页遮住，镜头上移，让它留在眼前。
func _reveal(h: Vector2i) -> void:
	var y := _screen(pos(h.x, h.y)).y
	if y > size.y * 0.33:
		var to := cam + Vector2(0, (y - size.y * 0.27) / zoom)
		create_tween().tween_method(func(v: Vector2):
			cam = v, cam, to, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _town_panel(b: Node, h: Vector2i, here: Dictionary, city: Dictionary) -> Array:
	var st: Dictionary = cities.get(h, {})
	var gate: bool = city.kind == "gate"
	if st.get("holder") != null:
		b.add_child(UI.label("现归「%s」" % st.holder, 32, REL["ally" if st.allianceId == G.player.allianceId else "enemy"].lightened(0.35)))
	b.add_child(UI.label(("%d 档关隘。占领后，只有本盟与友盟可以通行。" if gate else "%d 档城池。") % int(city.tier), 32))
	b.add_child(UI.label("攻占后全盟%s +%d%%，每时得积分 %d、贡赋 %d。需由同盟官员发起集结，至少两名成员参加。" % [UI.nm(city.perk.stat), int(city.perk.value), int(G.cfg.war.pointsHour[int(city.tier)]), int(G.cfg.war.tributeHour[int(city.tier)])], 28, UI.DIM, true))
	var ours: bool = st.get("allianceId") != null and st.allianceId == G.player.allianceId
	_plan(b, here, "ally" if ours else "enemy")
	if st.get("allianceId") != null and st.allianceId == G.player.allianceId:
		b.add_child(UI.label("城防 %s / %s" % [UI.num(st.get("hp", city.hp)), UI.num(city.hp)], 30, UI.BRONZE))
		return [["garrison", "驻守城池", func(): _march(here, "garrison"), true]]
	var ready := _siege_state(b, city, st)
	_guard(b, city.waves[mini(int(st.get("broken", 0)), city.waves.size() - 1)])
	var open: bool = G.player.allianceId != null and int(city.tier) <= int(main.panels.trend.tier)
	var set_ := _booked(city.id)
	if not set_.is_empty():
		b.add_child(UI.label("已预约：第%s队。盟中一有攻打此城的集结，便自动加入。" % "、".join(set_), 28, UI.GREEN.lightened(0.2), true))
	return [["occupy", "发起集结", func(): _engine(here, city.name), true, ready and _officer()], ["hour", "预约" if set_.is_empty() else "改约", func(): _book(city), false, open], ["scout", "侦察", func(): _march(here, "scout")]]

func _land_panel(b: Node, h: Vector2i, here: Dictionary, t: Dictionary, rel: String) -> Array:
	var acts := []
	var free: bool = not builds.has(h) and not holds.has(h)
	if camps.has(h):
		var kind := G.find(G.cfg.war.camps, camps[h].kind)
		var cv := UI.row(UI.card(b, UI.BRONZE), 18)
		cv.add_child(UI.art("res://art/map/c_%s.png" % kind.id, 170))
		var cc := UI.col(cv, 4)
		cc.add_child(UI.label("%s · %d级" % [kind.name, int(camps[h].level)], 36, Color("f3dfae")))
		cc.add_child(UI.label(kind.note, 28, UI.DIM, true))
		cc.add_child(UI.label("可得：%s" % "、".join(kind.loot.keys().map(func(k): return UI.nm(k))), 28, UI.BRONZE, true))
		acts.append(["sweep", "清剿（体力 %d）" % int(G.cfg.war.campStamina), func(): _march(here, "raid"), true])
	if builds.has(h):
		acts += _build_panel(b, h, here)
	if holds.has(h):
		acts += estate.hold(b, holds[h], here, rel)
	if t.get("suburb") != null:
		b.add_child(UI.label("%s的城郊。同盟占够城郊，城门方可攻打。" % _city(t.suburb).name, 28, UI.BRONZE, true))
	if int(t.level) > 0:
		var g: Dictionary = G.cfg.map.guards[int(t.level) - 1]
		var foe := _foe(h)
		var yield_ := UI.row(b, 14)
		yield_.add_child(UI.icon(t.resource, 52))
		yield_.add_child(UI.label("%d 级%s地，每小时产出 %d" % [int(t.level), UI.nm(t.resource), int(g.hourly)], 34))
		var adj := _adjacent(h)
		if rel == "":
			_guard(b, foe)
			if not adj:
				b.add_child(UI.label("此地与己方不相连。可令一队铺路而来，沿途逐格占下，至多 %d 格。" % int(G.cfg.war.pave.max), 28, UI.BRONZE, true))
			acts.append(["occupy", "占领", func(): _march(here, "occupy"), true] if adj else ["compass", "铺路", func(): _pave(here), true])
		elif rel == "enemy":
			b.add_child(UI.label("守地者：驻军及相邻驻军先迎战，其后是当地乡勇。", 28, UI.DIM, true))
			_guard(b, foe)
			var calm: float = truces.get(h, 0.0)
			if calm > G.now():
				b.add_child(UI.countdown(calm - float(G.cfg.map.truceSeconds) * 1000 / float(G.season.get("timeScale", 1)), calm, "安民期内不可争夺 "))
			elif not adj:
				b.add_child(UI.label("须先连接己方或盟友领地，才能争夺。", 28, Color("e08a72"), true))
			elif G.keep() < 8:
				b.add_child(UI.label("主城 8 级后可争夺他人领地。", 28, Color("e08a72"), true))
			elif float(G.player.protectedUntil) > G.now():
				b.add_child(UI.label("主动争夺会立即解除你的新手保护。", 28, Color("e08a72"), true))
			if free:
				acts.append(["occupy", "争夺", func(): _march(here, "contest"), true, adj and calm <= G.now() and G.keep() >= 8])
	if rel != "mine":
		acts.append(["scout", "侦察", func(): _march(here, "scout")])
	if rel == "ally":
		acts.push_front(["garrison", "协防驻守", func(): _march(here, "garrison"), true])
	if rel == "mine":
		b.add_child(UI.label("在此驻守，可护住本地与相邻的六块领地，迎战时统率 +%d%%。" % int(G.cfg.map.garrisonBonus), 28, UI.DIM, true))
		acts += [["farm", "屯田", func(): estate.work(here, "farm"), true], ["garrison", "驻守", func(): _march(here, "garrison")], ["drill", "练兵", func(): estate.work(here, "drill")], ["sweep", "扫荡游骑", func(): _march(here, "sweep")]]
		if free and t.get("suburb") == null:
			acts += [["raise", "筑城寨", func(): estate.raise(here, int(t.level))], ["move", "迁主城", func(): estate.move(here)]]
		acts.append(["abandon", "放弃", func():
			if await G.req("map.abandon", here) != null:
				UI.close_all()])
	if rel in ["mine", "ally"] and free and int(t.level) > 0 and _officer():
		acts.append(["build", "筹建工事", func(): _raise(here)])
	return acts

## 军令与传书：每块地都可下令、可把坐标发给别人。
func _tools(here: Dictionary) -> Array:
	var out := _command(here)
	out.append(["share", "传告", func(): main.panels.letters.share({"kind": "pos", "q": here.q, "r": here.r})])
	return out

func _officer() -> bool:
	return G.player.allianceId != null and main.panels.guild.rank() <= 2

## 出征前先看路程、粮道与地利。
func _plan(b: Node, here: Dictionary, rel := "") -> void:
	var v := UI.col(b, 4)
	var l := UI.label("", 27, UI.DIM, true)
	v.add_child(l)
	var key := "%d,%d" % [here.q, here.r]
	if _plans.get("key") != key:
		_plans = {"key": key, "d": await G.req("march.plan", here, true)}
	var d = _plans.d
	if d == null or not is_instance_valid(l):
		return
	l.text = "无路可通" if d.seconds == null else "自主城行军 %s    武将体力 -%d" % [UI.duration(G.ms(d.seconds)), int(d.cost)]
	if int(d.hunger):
		l.text += "    " + "粮道过长，战力 -%d%%" % int(d.hunger)
		l.add_theme_color_override("font_color", Color("e0a552"))
	var g := G.find(G.cfg.grounds.list, d.ground)
	v.add_child(UI.label("战场 · %s    %s" % [g.name, g.note], 28, UI.BRONZE, true))
	if g.rules.size():
		_edges(v, d.ground, 1 if rel in ["mine", "ally"] else 0)
	var toil := float(G.cfg.grounds.step.get(tile(Vector2i(int(here.q), int(here.r))).terrain, 1))
	if toil > 1:
		v.add_child(UI.label("此地难行，过境用时 +%d%%" % roundi((toil - 1) * 100), 28, UI.DIM))

## 此地地利逐条列出：利我为绿，不利为红。side 为我方攻（0）守（1）；ids 为上阵武将，给出时略去与己无关的兵种。
func _edges(b: Node, ground: String, side: int, ids := []) -> void:
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 22)
	f.size_flags_horizontal = SIZE_EXPAND_FILL
	b.add_child(f)
	var arms := ids.map(func(i): return G.get_cfg("heroes", i).troop)
	for r in G.find(G.cfg.grounds.list, ground).rules:
		if r.has("troop") and not ids.is_empty() and not r.troop in arms:
			continue
		var gain: bool = float(r.mods.values()[0]) > 0
		var tone: Color = UI.BRONZE
		if r.has("side") or not ids.is_empty():
			tone = UI.GREEN.lightened(0.25) if gain == (int(r.get("side", side)) == side) else Color("e08a72")
		f.add_child(UI.label(r.text, 28, tone))

# ---- 铺路 ----
## 先看路线与各格守军，再点将看把握，确认后一队逐格连占。
func _pave(here: Dictionary) -> void:
	var d = await G.req("pave.plan", here)
	if d == null or not is_inside_tree():
		return
	UI.close_all()
	var cells: Array = d.cells
	trail.clear()
	for x in cells:
		trail.append(Vector2i(int(x.q), int(x.r)))
	_frame(trail)
	var s := {"team": "", "stay": false, "d": d}
	for t in G.player.teams.values():
		if s.team == "" and _posted(t.teamId) != null and G.team_vigor(t) >= _toll():
			s.team = t.teamId
	if s.team == "" and G.player.teams.size():
		s.team = G.player.teams.keys()[0]
	var sheet := UI.sheet("铺路 · %d 格" % cells.size(), func(b): _pave_body(b, s, here), 0.6)
	# 队伍恰在此时归来，页上随即可点
	var heard := func(kind: String, data):
		if kind == "march.update" and data.playerId == G.player.id and data.teamId == s.team and not s.d.has("odds"):
			_rehearse(s, here, sheet)
	G.pushed.connect(heard)
	sheet.tree_exiting.connect(func():
		G.pushed.disconnect(heard)
		trail.clear()
		land.queue_redraw())
	_rehearse(s, here, sheet)

## 有队伍正在铺路：逐格的捷报不必一一弹出。
func paving() -> bool:
	return marches.values().any(func(m): return m.get("pave") != null)

func _toll() -> int:
	return int(G.cfg.rules.vigor.rookie if float(G.player.protectedUntil) > G.now() else G.cfg.rules.vigor.cost)

## 这一队现在能否听令：在家为空字典，驻在野外为其行军，正忙则为 null。
func _posted(id: String):
	for m in marches.values():
		if m.playerId == G.player.id and m.teamId == id and m.status != "done":
			return m if m.status == "stationed" else null
	return {}

func _rehearse(s: Dictionary, here: Dictionary, sheet: Control) -> void:
	var id: String = s.team
	s.d.erase("odds")
	if id == "" or _posted(id) == null:
		return
	# 在主城者先补满兵员，把握才算得准
	if _posted(id).is_empty() and not await G.refill(id):
		return
	var d = await G.req("pave.plan", here.merged({"teamId": id}))
	if d == null or s.team != id or not is_instance_valid(sheet) or UI.top_modal() != sheet:
		return
	s.d = d
	trail.clear()
	for x in d.cells:
		trail.append(Vector2i(int(x.q), int(x.r)))
	land.queue_redraw()
	UI.refresh_modal(true)

func _pave_body(b: Node, s: Dictionary, here: Dictionary) -> void:
	var d: Dictionary = s.d
	var odds: Array = d.get("odds", [])
	if G.player.teams.is_empty():
		b.add_child(UI.label("尚未编成队伍。", 32, UI.DIM))
		b.add_child(UI.button("前往编队", func(): main.panels.team("1"), true))
		return
	UI.tabs(b, G.player.teams.keys().map(func(k): return [k, "第%s队" % k]), s.team, func(k):
		s.team = k
		_rehearse(s, here, UI.top_modal()))
	var t: Dictionary = G.player.teams[s.team]
	var idle: bool = _posted(s.team) != null
	var top := UI.row(b, 14)
	for id in t.heroIds:
		top.add_child(UI.face(id, Vector2(116, 130)))
	var v := UI.col(top, 4)
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	if not idle:
		v.add_child(UI.label("此队在外有事，另选一队。", 32, Color("e08a72"), true))
	elif odds.is_empty():
		v.add_child(UI.label("斥候推算中…", 32, UI.DIM))
	else:
		var sure := float(odds.back())
		var stop = d.stop
		if stop != null:
			v.add_child(UI.title("只能铺到第 %d 格" % int(stop.at) if int(stop.at) > 0 else "无法起程", 38, Color("e0a552")))
			v.add_child(UI.label(stop.text, 28, Color("e0a552"), true))
		else:
			v.add_child(UI.title("可全部拿下" if sure >= 0.95 else "全程把握 %d%%" % roundi(sure * 100), 38, UI.GREEN.lightened(0.25) if sure >= 0.8 else Color("e0a552") if sure >= 0.4 else Color("e08a72")))
		v.add_child(UI.label("体力 %d / %d   用时 %s   余兵约 %d%%" % [int(d.cost), int(d.have), UI.duration(G.ms(d.seconds)), roundi(float(d.left) * 100)], 28, UI.DIM, true))
	# 逐格：序号、守军等级、拿下的把握
	var g := UI.grid(b, 6, 8)
	for i in d.cells.size():
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", UI.skin("tab", 8))
		p.size_flags_horizontal = SIZE_EXPAND_FILL
		g.add_child(p)
		var c := UI.col(p, 0)
		var head := UI.label("%d · %d级" % [i + 1, int(d.cells[i].level)], 28, UI.TEXT)
		UI.center(head)
		c.add_child(head)
		var part := float(odds[i]) if i < odds.size() else -1.0
		var tail := UI.label("…" if part < 0 else "%d%%" % roundi(part * 100), 28, UI.DIM if part < 0 else UI.GREEN.lightened(0.25) if part >= 0.8 else Color("e0a552") if part >= 0.4 else Color("e08a72"))
		UI.center(tail)
		c.add_child(tail)
	b.add_child(UI.label("每格各耗一次体力，战败、兵疲、粮尽或路断便止步并来信说明。离线照常进行，随时可召回。", 28, UI.DIM, true))
	UI.share(b, [UI.button("事毕：留驻原地" if s.stay else "事毕：返回营地", func():
		s.stay = not s.stay
		UI.refresh_modal(true)), UI.button("开拔", func():
			var r = await G.req("pave.start", {"teamId": s.team, "cells": d.cells.map(func(x): return {"q": int(x.q), "r": int(x.r)}), "stay": s.stay})
			if r != null:
				UI.close_all()
				_on_push("march.update", r.march), true, idle and not odds.is_empty() and float(odds[0]) > 0)])

## 让这些格子都落在半页之上的空处。
func _frame(list: Array) -> void:
	var box := Rect2(pos(list[0].x, list[0].y), Vector2.ZERO)
	for h in list:
		box = box.expand(pos(h.x, h.y))
	box = box.grow(S * 1.6)
	var room := Vector2(size.x, size.y * 0.36)
	zoom = clampf(minf(room.x / box.size.x, room.y / box.size.y), 0.55, 1.0)
	cam = box.get_center() + Vector2(0, (size.y * 0.5 - size.y * 0.4) / zoom)
	land.queue_redraw()

# ---- 预约攻城 ----
func _booked(city: String) -> Array:
	var aims: Dictionary = G.player.get("aims", {})
	return aims.keys().filter(func(k): return aims[k] == city)

func _book(city: Dictionary) -> void:
	var s := {"on": _booked(city.id)}
	UI.modal("预约 · %s" % city.name, func(b):
		b.add_child(UI.label("选定队伍专候此城。盟中一有攻打此城的集结，便补满兵员自动加入，离线也不误。", 30, UI.TEXT, true))
		b.add_child(UI.label("须在主城、体力充足；每次集结至多出一队。得城之后，预约自行作罢。", 28, UI.DIM, true))
		for t in G.player.teams.values():
			var on: bool = t.teamId in s.on
			var r := UI.row(UI.card(b, UI.BRONZE if on else UI.EDGE), 14)
			for id in t.heroIds:
				r.add_child(UI.face(id, Vector2(110, 124)))
			var aim: String = G.player.get("aims", {}).get(t.teamId, "")
			var note := UI.label("" if aim in ["", city.id] else "原约：%s" % _city(aim).name, 28, UI.DIM, true)
			r.add_child(note)
			r.add_child(UI.button("第%s队\n已选" % t.teamId if on else "第%s队" % t.teamId, func():
				if on:
					s.on.erase(t.teamId)
				else:
					s.on.append(t.teamId)
				UI.refresh_modal(true), on))
		b.add_child(UI.button("确定", func():
			var d = await G.req("troop.muster", {"teamIds": s.on, "cityId": city.id})
			if d != null:
				UI.close_all()
				UI.toast("预约已撤" if s.on.is_empty() else "正有集结，已即刻入列" if d.joined else "已预约，静候集结"), true)), 0.7)

func _build_panel(b: Node, h: Vector2i, here: Dictionary) -> Array:
	var x: Dictionary = builds[h]
	var k := G.find(G.cfg.war.structures, x.kind)
	var foe: bool = x.get("foe", true)
	var r := UI.row(UI.card(b, UI.RED if foe else UI.GREEN), 18)
	r.add_child(UI.art("res://art/map/b_%s.png" % x.kind, 170))
	var v := UI.col(r, 4)
	v.add_child(UI.label("%s · %s" % [k.name, x.get("allianceName", "敌盟" if foe else "我盟")], 36, Color("f3dfae")))
	v.add_child(UI.label(k.note, 27, UI.DIM, true))
	v.add_child(UI.label("耐久 %s / %s" % [UI.num(x.hp), UI.num(k.hp)], 28, UI.BRONZE))
	if float(x.end) > G.now():
		v.add_child(UI.countdown(x.start, x.end, "营造中 "))
	if foe:
		return [["occupy", "拔寨", func(): _march(here, "raze"), true, G.keep() >= 8]]
	return [["abandon", "拆除", func():
		if await G.req("build.remove", here) != null:
			UI.close_all()]] if _officer() else []

func _raise(here: Dictionary) -> void:
	if not await main.panels.guild._load():
		return
	var a: Dictionary = main.panels.guild.info.alliance
	UI.modal("筹建工事", func(b):
		b.add_child(UI.label("同盟资金 %s" % UI.num(a.funds), 32, UI.BRONZE))
		for k in G.cfg.war.structures:
			var n: int = main.panels.guild.war.builds.filter(func(x): return x.kind == k.id).size()
			var r := UI.row(UI.card(b), 16)
			r.add_child(UI.art("res://art/map/b_%s.png" % k.id, 140))
			var v := UI.col(r, 4)
			v.add_child(UI.label("%s   %d / %d" % [k.name, n, int(k.limit)], 34))
			v.add_child(UI.label(k.note, 26, UI.DIM, true))
			v.add_child(UI.label("工期 %s" % UI.duration(G.ms(k.seconds)), 25, UI.DIM))
			r.add_child(UI.button("营造 %s" % UI.num(k.cost), func():
				if await G.req("build.raise", here.merged({"kind": k.id})) != null:
					UI.close_all()
					UI.toast("工队已出发"), true, a.funds >= k.cost and n < int(k.limit))), 0.8)

## 军令：选令、选组、附言。
func _command(here: Dictionary) -> Array:
	var g = main.panels.guild
	if G.player.allianceId == null or g.info.is_empty():
		return []
	var led: Array = g.info.alliance.groups.filter(func(x): return x.leader == G.player.id)
	if g.rank() > 2 and led.is_empty():
		return []
	return [["order", "下军令", func():
		var s := {"type": "attack", "group": "" if g.rank() <= 2 else led[0].id, "text": "", "strike": 0.0}
		UI.modal("军令（%d，%d）" % [here.q, here.r], func(m):
			UI.tabs(m, G.cfg.war.orders.map(func(x): return [x.id, x.name]), s.type, func(k): s.type = k)
			var to := [] if g.rank() > 2 else [["", "全盟"]]
			for x in g.info.alliance.groups if g.rank() <= 2 else led:
				to.append([x.id, x.name])
			UI.tabs(m, to, s.group, func(k): s.group = k)
			m.add_child(UI.label("约定同时抵达的时刻，领命者出征时可一键照此行事。", 27, UI.DIM, true))
			_times(m, s, "strike", "不定时")
			var e := UI.field("附言", 48, 84, s.text)
			e.text_changed.connect(func(t): s.text = t)
			m.add_child(e)
			m.add_child(UI.button("下令", func():
				if await G.req("order.issue", here.merged({"type": s.type, "group": null if s.group == "" else s.group, "text": s.text.strip_edges()}).merged({"strike": int(s.strike)} if s.strike > 0 else {})) != null:
					UI.close_all()
					UI.toast("军令已传下"), true)), 0.72)]]

## 一排可选的整点半点时刻；选中的存入 s[key]，0 为不定时。
func _times(b: Node, s: Dictionary, key: String, none: String, extra := []) -> void:
	var step := G.ms(1800)
	var first := ceilf(G.now() / step) * step
	var list := [[0.0, none]] + extra
	for i in range(1, 8):
		list.append([first + i * step, G.hour(first + i * step)])
	var g := UI.grid(b, 4, 6)
	for x in list:
		var on: bool = absf(float(s[key]) - float(x[0])) < 1
		var k := UI.button(x[1], func():
			s[key] = x[0]
			UI.refresh_modal(true))
		k.custom_minimum_size = Vector2(0, 72)
		k.size_flags_horizontal = SIZE_EXPAND_FILL
		k.add_theme_font_size_override("font_size", 27)
		for st in ["normal", "hover"]:
			k.add_theme_stylebox_override(st, UI.skin("tab_on" if on else "tab", 8))
		g.add_child(k)

## 发起集结：先定时限与器械，再点将。
func _engine(here: Dictionary, title_: String) -> void:
	var s := {"wait": str(int(G.cfg.map.rallyWaits[0]))}
	UI.modal("集结 · %s" % title_, func(b):
		b.add_child(UI.label("等候多久后出发。时限越长，远方的盟友越赶得上。", 28, UI.DIM, true))
		UI.tabs(b, G.cfg.map.rallyWaits.map(func(x): return [str(int(x)), UI.duration(G.ms(x))]), s.wait, func(k): s.wait = k)
		b.add_child(UI.label("选定攻城器械，由同盟资金置办。", 28, UI.DIM, true))
		for k in G.cfg.war.engines:
			var r := UI.row(UI.card(b), 16)
			r.add_child(UI.art("res://art/map/%s.png" % {"none": "foot", "ram": "ram", "ladder": "tower", "catapult": "catapult"}[k.id], 130))
			var v := UI.col(r, 4)
			v.add_child(UI.label(k.name, 34))
			v.add_child(UI.label(k.note, 27, UI.DIM, true))
			r.add_child(UI.button("选用 %s" % UI.num(k.cost) if k.cost else "选用", func(): _rally(here, title_, k.id, int(s.wait)), true)), 0.78)

func _rally(here: Dictionary, title_: String, engine: String, wait: int) -> void:
	main.panels.pick_team("集结 · %s" % title_, func(id, _o):
		if await G.req("rally.create", here.merged({"teamId": id, "engine": engine, "wait": wait})) != null:
			UI.close_all()
			UI.toast("集结令已发出，请盟友在同盟界面加入"), {"at": here, "action": "rally"})

func _guard(b: Node, e: Dictionary) -> void:
	var c := UI.card(b)
	var top := UI.row(c, 20)
	top.add_child(UI.label("守军 %d 级" % int(e.level), 32, UI.BRONZE))
	top.add_child(UI.label("兵力 %s" % UI.num(_sum(e.troops)), 30))
	if e.get("power") != null:
		top.add_child(UI.label("战力 %s" % UI.num(e.power), 30, Color("ffd27a")))
	var r := UI.row(c, 18)
	for i in e.heroIds.size():
		var hero := G.get_cfg("heroes", e.heroIds[i])
		var one := UI.row(r, 10)
		one.add_child(UI.face(e.heroIds[i], Vector2(100, 112)))
		var t := UI.col(one, 0)
		t.size_flags_vertical = SIZE_SHRINK_CENTER
		t.add_child(UI.label(hero.name, 28))
		t.add_child(UI.label(G.get_cfg("troops", hero.troop).name, 26, UI.DIM))
		t.add_child(UI.label(UI.num(e.troops[i]), 26, UI.DIM))

func _sum(list: Array) -> int:
	return list.reduce(func(a, x): return a + int(x), 0)

## 此地的守军：同级数种阵容，由坐标而定，与服务器同一算法。
func _foe(h: Vector2i) -> Dictionary:
	var g: Dictionary = G.cfg.map.guards[int(tile(h).level) - 1]
	return g.foes[absi(h.x * 7 + h.y * 13) % g.foes.size()]

## 守军与我最强一队相较。双方都有战力便比战力，否则以兵力乘等级粗估。
func _odds(foe: Dictionary) -> Array:
	var best := 0.0
	for t in G.player.teams.values():
		if t.heroIds.is_empty():
			continue
		if foe.get("power") != null and t.get("power") != null:
			best = maxf(best, float(t.power))
		elif foe.get("power") == null:
			var lv: float = t.heroIds.reduce(func(a, id): return a + float(G.player.heroes[id].level), 0.0) / t.heroIds.size()
			best = maxf(best, _sum(t.troops) * (30 + lv))
	if best == 0:
		return ["守军虚实未知", UI.DIM]
	var k: float = (float(foe.power) if foe.get("power") != null else _sum(foe.troops) * (30.0 + float(foe.level))) / best
	return ["守军孱弱", Color("8fc27a")] if k < 0.7 else ["守军相当", Color("e6c46a")] if k < 1.15 else ["守军强悍", Color("e08a5a")] if k < 2 else ["守军难敌", Color("e0604a")]

## 选中一格时，格上浮出的小签：物产、几级、守军强弱。随地貌层一同平移缩放。
var _chip: Control
func _tab(h: Vector2i) -> void:
	if is_instance_valid(_chip):
		_chip.queue_free()
	_chip = null
	var t := tile(h)
	if int(t.get("level", 0)) == 0 or homes.get(h) != null:
		return
	var p := PanelContainer.new()
	p.mouse_filter = MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", UI.skin("tab", 14))
	var r := UI.row(p, 10)
	r.add_child(UI.icon(t.resource, 40))
	r.add_child(UI.label("%d 级%s地" % [int(t.level), UI.nm(t.resource)], 28))
	if _rel(h) in ["", "enemy"]:
		var odds := _odds(_foe(h))
		r.add_child(UI.label(odds[0], 28, odds[1]))
	p.set_meta("at", h)
	_chip = p
	land.add_child(p)
	_perch()
	p.modulate.a = 0
	p.offset_transform_enabled = true
	var tw := p.create_tween().set_parallel()
	tw.tween_property(p, "modulate:a", 1.0, 0.16)
	tw.tween_property(p, "offset_transform_position:y", 0.0, 0.26).from(26.0).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## 小签落在格子上方，字号不随地貌缩放。
func _perch() -> void:
	if is_instance_valid(_chip):
		var h: Vector2i = _chip.get_meta("at")
		_chip.reset_size()
		_chip.scale = Vector2.ONE / land.scale
		_chip.position = _screen_drawn(pos(h.x, h.y) - Vector2(0, S * 1.05)) - Vector2(_chip.size.x / 2, _chip.size.y) * _chip.scale

func _screen_drawn(p: Vector2) -> Vector2:
	return (p - Vector2(_drawn.x, _drawn.y)) * _drawn.z + size / 2

func _march(here: Dictionary, action: String, times := 1) -> void:
	main.panels.pick_team("%s · 选择队伍" % ACTS[action], func(id, o):
		var args := here.merged({"teamId": id, "action": action})
		if o.stay:
			args.stay = true
		if o.arrive > 0:
			args.arrive = int(o.arrive)
		if times > 1:
			args.times = times
		var d = await G.req("march.start", args)
		if d != null:
			UI.close_all()
			marches[d.march.id] = d.march
			_march_list(), {"at": here, "action": action, "times": times})

func _region(id: int) -> Dictionary:
	for x in G.cfg.map.regions:
		if int(x.id) == id:
			return x
	return {"name": ""}

## 天下舆图：州界、江河、势力与路线，点按即达。
func _atlas() -> void:
	var d = await G.req("map.powers")
	if d == null:
		return
	if G.player.allianceId != null:
		await main.panels.guild._load()
	var s := {"mode": "land", "zoom": 1.0, "off": Vector2.ZERO, "draw": null, "color": 0}
	UI.modal("天下舆图", func(b):
		UI.tabs(b, [["land", "地势"], ["power", "势力"]], s.mode, func(k): s.mode = k)
		var view := preload("res://scripts/atlas.gd").new()
		view.world = self
		view.powers = d
		view.s = s
		b.add_child(view)
		view.tools(b)
		if s.draw != null:
			return
		if s.mode == "power":
			view.legend(b)
			return
		b.add_child(UI.label("四角为出生州，地多而薄；四边为中州；正中王畿最为丰饶。各州以群山相隔，仅关隘相通。", 28, UI.DIM, true))
		var towns: Array = G.cfg.map.cities.duplicate()
		towns.sort_custom(func(x, y): return _hexdist(Vector2i(int(x.q), int(x.r)), at(cam)) < _hexdist(Vector2i(int(y.q), int(y.r)), at(cam)))
		b.add_child(UI.title("左近城关", 38))
		for c in towns.slice(0, 16):
			var r := UI.row(UI.card(b))
			r.add_child(UI.label(("%s  %d 档关隘 · %s州" if c.kind == "gate" else "%s  %d 档 · %s州") % [c.name, int(c.tier), _region(int(tile(Vector2i(int(c.q), int(c.r))).region)).name], 30))
			UI.spacer(r)
			r.add_child(UI.button("前往", func():
				UI.close_all()
				_center(c)
				selected = Vector2i(int(c.q), int(c.r))
				_tile_panel())), 0.92)
