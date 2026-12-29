class_name WorldMap extends GameScreen
## 大地图底层：镜头、取数、绘制、行军列表。点选、按钮与各处详情在 world.gd。

const S := 74.0
const ACTS := {"gather": "采集", "garrison": "驻守", "siege": "攻城", "scout": "侦察", "raid": "攻击", "raze": "拆除", "relieve": "解围", "rally": "集结", "aid": "援助", "hunt": "狩猎"}
var cam := Vector2.ZERO
var zoom := 1.25
var arriving := false
var homes := {}
var names := {}
var seats := {} ## 主城所在格：等级、外观、同盟、战力
var nodes := {} ## 资源点
var friends := {}
var builds := {}
var camps := {}
var holds := {}
var bosses := {} ## 世界BOSS：本轮存活与已击杀者
var hunts := {} ## 同盟狩猎野怪
var wide: int = int(G.cfg.map.width)
var estate
var _plans := {}
var cities := {}
var marches := {}
var selected := Vector2i(-999, 0)
var canvas: Control
## 地貌画在这一层，四周多画一圈；拖动时只平移，移出那一圈才重画。
var land: Control
var soil: Control ## 地皮与画件，垫在城寨名牌之下
var _territory: Control
var _owners := {}
var _borders := {}
var _clans := {}
var _plots := {}
var _land_center := Vector2i(-999, 0)
var _land_radius := 0
var _radius := 14
const SPARE := 150.0
var _drawn := Vector3(0, 0, 1) ## 上次重画时的镜头与缩放
var _seen := [] ## 上一帧的镜头、缩放与画幅
var _still := 0.0
var over: Host
var aura: Aura
var march_box: VBoxContainer
var _press := Vector2.ZERO
var _moved := false
var _last_center := Vector2i(-999, 0)
var _touches := {}
var _pinch := 0.0
var ground: ColorRect
var sky: ColorRect ## 云影与远近，盖在地貌之上、部队之下

func setup() -> void:
	estate = preload("res://scripts/world/estate.gd").new()
	estate.world = self
	estate.main = main
	add_child(estate)
	ground = ColorRect.new()
	UI.cover(ground)
	ground.material = UI.shader("ground")
	for k in ["meadow", "steppe", "wood", "rock", "sand", "water"]:
		var fresh := UI.tex("res://art/terrain/%s2.jpg" % k)
		ground.material.set_shader_parameter(k, fresh if fresh != null else UI.tex("res://art/terrain/%s.jpg" % k))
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
	land.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	land.draw.connect(_paint)
	canvas.add_child(land)
	soil = Control.new()
	UI.cover(soil)
	soil.show_behind_parent = true
	soil.material = UI.shader("soil")
	soil.draw.connect(_paint_soil)
	land.add_child(soil)
	# 自下而上：脚下黄土与影子 → 山石草木 → 外观主城身后的物件 → 外观主城 → 其余物件 → 墙根草丛；名牌画在 land 自身，压在最上
	_footing = _layer("footing", _paint_footing)
	land.move_child(_footing, 0)
	_rear = _layer("prop", func(): _paint_props(_rear, _behind))
	_ring_layer = _layer("", func():
		for x in _rings:
			_ring_layer.draw_set_transform(x[0], 0, Vector2(1, 0.5))
			_ring_layer.draw_circle(Vector2.ZERO, x[1], x[2])
			if x[3].a > 0:
				_ring_layer.draw_arc(Vector2.ZERO, x[1], 0, TAU, 56, x[3], 5 * zoom, true))
	land.move_child(_ring_layer, _rear.get_index())
	_stage = _layer("prop", func(): _paint_props(_stage, _props))
	_fringe = _layer("soil", _paint_fringe)
	_territory = Control.new()
	UI.cover(_territory)
	_territory.draw.connect(_paint_territory)
	soil.add_child(_territory)
	add_child(ground)
	move_child(ground, 0)
	# 部队单独一层：只有它每帧重画，地貌仅在移动视角时重画
	over = Host.new()
	over.world = self
	UI.cover(over)
	add_child(over)
	move_child(over, 2)
	sky = ColorRect.new()
	UI.cover(sky)
	sky.material = UI.shader("sky")
	sky.material.set_shader_parameter("cloud", UI.tex("res://art/terrain/cloud.png"))
	add_child(sky)
	move_child(sky, 2)
	aura = Aura.new()
	aura.world = self
	add_child(aura)
	_frame_ui()
	G.pushed.connect(_on_push)
	G.alliance_changed.connect(_reset_view)
	G.connection_changed.connect(func(on):
		if on:
			_reset_view())
	var t := Timer.new()
	t.wait_time = 12
	t.autostart = true
	add_child(t)
	t.timeout.connect(func(): _last_center.x = -999)
	_enter()

func _reset_view() -> void:
	_last_center.x = -999
	_drop_menu()
	_plans = {}
	friends.clear()
	for h in holds.values():
		h.friend = false
	for n in nodes.values():
		n.erase("ally")
	for x in builds.values():
		x.foe = x.allianceId != G.player.allianceId
	land.queue_redraw()
	_territory.queue_redraw()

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
	var radius := 18 if size.y / (3.0 * S * zoom) > 10 else 14
	if _hexdist(c, _last_center) >= 4 or radius > _radius:
		_last_center = c
		_radius = radius
		_load(c)
	if _farm_redraw > 0 and G.now() >= _farm_redraw:
		_farm_redraw = 0
		land.queue_redraw()
	_shift(_d)
	if c != _here and not tile(c).is_empty():
		_here = c
		_where.text = "%s  %s州" % [G.xy(c.x, c.y), _region(int(tile(c).region)).name]
	_follow()

var _here := Vector2i(-999, 0)
var _hurt := false
var _farm_redraw := 0.0

## 镜头动了：地表随参数走，地貌层整体平移缩放；露出边缘或缩放走样时才重画。
func _shift(d: float) -> void:
	var now := [cam, zoom, size]
	if now == _seen:
		_still += d
		if _still > 0.12 and not is_equal_approx(zoom, _drawn.z): # Vector3 只存单精度，直接比永不相等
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
	# 不可设 land.scale：Control 一改缩放便自行重画，缩放时等于逐帧重画
	RenderingServer.canvas_item_set_transform(land.get_canvas_item(), Transform2D(0, Vector2.ONE * k, 0, (from - cam) * zoom + size / 2 * (1 - k)))
	var out := size / 2 / zoom + (cam - from).abs() - size / 2 / _drawn.z
	if fresh or maxf(out.x, out.y) > SPARE or k < 0.8 or k > 1.25:
		land.queue_redraw()

func _hexdist(a: Vector2i, b: Vector2i) -> int:
	var d := a - b
	return maxi(maxi(absi(d.x), absi(d.y)), absi(d.x + d.y))

func _view(c: Vector2i) -> Dictionary:
	var r := clampi(c.y, 0, wide - 1)
	var column := clampi(c.x + floori(c.y / 2.0), 0, wide - 1)
	return {"q": column - floori(r / 2.0), "r": r, "radius": _radius}

func view_at(h: Vector2i) -> Dictionary:
	var view := _view(_last_center)
	if _hexdist(h, Vector2i(view.q, view.r)) <= _radius:
		return view
	# 远处的集结目标不在视野内，单查后下一帧重订当前视野。
	_last_center.x = -999
	return {"q": h.x, "r": h.y, "radius": 0}

func _load(c: Vector2i) -> void:
	var view := _view(c)
	var center := Vector2i(view.q, view.r)
	var radius := _radius
	var d = await G.req("map.view", view, true)
	if d == null or not is_inside_tree() or c != _last_center or radius != _radius:
		return
	_set_territory(d.get("land", {}), d.get("clans", {}), center)
	for list in [builds, camps, holds, nodes, homes, names, seats, friends, bosses, hunts]:
		for k in list.keys():
			if _hexdist(k, center) <= radius and not over.at_war(k):
				list.erase(k)
	for x in d.get("nodes", []):
		nodes[Vector2i(int(x.q), int(x.r))] = x
	for t in d.tiles:
		var k := Vector2i(int(t.q), int(t.r))
		if over.at_war(k): # 胜负未分，先不露底
			continue
		homes[k] = t.get("home")
		names[k] = t.get("ownerName")
		seats[k] = t
		friends[k] = t.get("friend", false)
	for x in d.get("builds", []):
		builds[Vector2i(int(x.q), int(x.r))] = x
	for x in d.get("camps", []):
		camps[Vector2i(int(x.q), int(x.r))] = x
	for x in d.get("holds", []):
		holds[Vector2i(int(x.q), int(x.r))] = x
	for x in d.get("bosses", []):
		bosses[Vector2i(int(x.q), int(x.r))] = x
	for x in d.get("hunts", []):
		hunts[Vector2i(int(x.q), int(x.r))] = x
	for x in d.cities:
		if not over.at_war(Vector2i(int(x.q), int(x.r))):
			cities[Vector2i(int(x.q), int(x.r))] = x
	aura.sync(d.tiles)
	marches.clear()
	for m in d.marches:
		marches[m.id] = m
	_march_list()
	land.queue_redraw()

func _on_push(kind: String, data) -> void:
	if kind == "clash":
		over.clash(data)
	elif kind == "map.update":
		# 此地正在交锋，便等分出胜负再易主
		over.after(Vector2i(int(data.q), int(data.r)), _change.bind(data))
	elif kind in ["camps", "nodes", "sites", "land", "alliance.update"]:
		_last_center.x = -999
	elif kind in ["boss.cycle", "hunt.batch"]:
		(bosses if kind == "boss.cycle" else hunts).clear()
		if _menu_open() and not _something(selected):
			_drop_menu()
		_last_center.x = -999
		land.queue_redraw()
	elif kind == "boss.update":
		for k in bosses:
			if bosses[k].id == data.id:
				bosses[k].merge(data, true)
				if selected == k and _menu_open():
					_menu(k)
		land.queue_redraw()
	elif kind == "march.update":
		aura.march(marches.get(data.id, {}), data)
		marches[data.id] = data
		if data.status == "done":
			marches.erase(data.id)
		_march_list()

func _change(data: Dictionary) -> void:
	aura.hear(data)
	var k := Vector2i(int(data.q), int(data.r))
	if data.has("home"):
		homes[k] = data.home
		if data.home == null:
			seats.erase(k)
			names.erase(k)
			friends.erase(k)
			_last_center.x = -999
		else:
			if seats.get(k, {}).get("home") != data.home:
				seats.erase(k)
				friends.erase(k)
				_last_center.x = -999
			seats[k] = seats.get(k, {}).merged(data, true)
	for x in ["keep", "skin", "power", "alliance", "shield", "title", "frame"]:
		if data.has(x) and seats.has(k):
			seats[k][x] = data[x]
	if data.has("ownerName"):
		names[k] = data.ownerName
	for kind_ in [["build", builds], ["camp", camps], ["hold", holds], ["node", nodes], ["hunt", hunts]]:
		if data.has(kind_[0]):
			kind_[1].erase(k)
			if data[kind_[0]] != null:
				kind_[1][k] = data[kind_[0]]
	if data.get("build") != null:
		builds[k]["foe"] = data.build.allianceId != G.player.allianceId
	if data.get("hold") != null:
		holds[k]["friend"] = relation(data.hold.playerId) != "enemy"
	if data.has("cityId") and cities.has(k):
		var idle: bool = cities[k].get("idle", false)
		cities[k].merge(data, true)
		if selected == k and _menu_open() and idle != cities[k].get("idle", false):
			_menu(k)
	if data.has("hunt") and selected == k and _menu_open():
		if data.hunt == null:
			_drop_menu() # 野怪已被击败
		else:
			_menu(k)
	land.queue_redraw()

func refresh() -> void:
	if land != null:
		_march_list()
		land.queue_redraw()

## 左下队列：先报来袭之敌，再列自家各队；点一行便看到那队人马。
func _march_list() -> void:
	UI.clear(march_box)
	for m in marches.values():
		if m.status == "outbound" and m.action in ["siege", "raze", "gather"] and relation(m.playerId) == "enemy" and _under(m):
			var there: Dictionary = m.to
			var r := _line("red", func(): _center(there))
			var clock := UI.countdown(m.start, m.end, "敌军来袭 ", _march_due)
			clock.get_child(0).add_theme_color_override("font_color", Color("ffe9c8"))
			r.add_child(clock)
	var v = G.player.get("vassal")
	if v != null and float(v.until) > G.now():
		_line("red", func(): focus(at(pos(G.player.home.q, G.player.home.r)))).add_child(UI.label("臣服于 %s" % Lang.say(v.name), 26))
	var busy := 0
	for m in marches.values():
		if m.playerId != G.player.id or m.status == "done":
			continue
		busy += 1
		var r := _line("tab", _chase.bind(m.id))
		match m.status:
			"stationed": r.add_child(UI.label("%s队 驻守中" % m.teamId, 26))
			"working": r.add_child(UI.countdown(m.start, m.end, "%s队 %s中 " % [m.teamId, ACTS.get(m.action, "")], _march_due))
			_:
				if m.get("hush", false):
					r.add_child(UI.countdown(m.start - G.ms(3600), m.start, "%s队 待出发 " % m.teamId, _march_due))
				else:
					r.add_child(UI.countdown(m.start, m.end, "%s队 %s " % [m.teamId, "返程" if m.status == "returning" else "待命" if m.status == "waiting" else ACTS.get(m.action, "")], _march_due))
		UI.spacer(r)
		for x in [["haste", "加速"], ["recall", "回城"]]:
			# 回营之令只列在返程上，免得与「召回」并排误点
			if main.panels.bag.can(x[0], m) and (x[0] == "haste" or m.status == "returning"):
				r.add_child(_small(x[1], func(): await main.panels.bag.order(x[0], m)))
		if m.status != "returning":
			r.add_child(_small("召回", func():
				var d = await G.req("march.recall", {"marchId": m.id})
				if d != null:
					_on_push("march.update", d.march)))
	var all: int = G.player.teams.size()
	if all > 0 and busy > 0:
		var l := UI.label("空闲队伍 %d/%d" % [maxi(all - busy, 0), all], 28, Color("e6d6b2"))
		UI.outline(l, 5)
		march_box.add_child(l)
		march_box.move_child(l, 0)

func _march_due() -> void:
	_last_center.x = -999
	G.sync()

## 冲着我方来的：主城、城寨、工事，或正在采集的队伍。
func _under(m: Dictionary) -> bool:
	var h := Vector2i(int(m.to.q), int(m.to.r))
	return _rel(h) == "mine" or holds.get(h, {}).get("playerId") == G.player.id or nodes.get(h, {}).get("playerId") == G.player.id

func _line(skin: String, action: Callable) -> HBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UI.skin(skin, 10))
	p.gui_input.connect(func(e):
		if e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			action.call())
	march_box.add_child(p)
	return UI.row(p, 8)

func _small(text: String, action: Callable) -> Button:
	var b := UI.button(text, action)
	b.custom_minimum_size = Vector2(88, 54)
	b.add_theme_font_size_override("font_size", 24)
	return b

func _chase(id: String) -> void:
	var m: Dictionary = marches.get(id, {})
	if m.is_empty():
		return
	_drop_menu()
	var from := pos(m.from.q, m.from.r)
	var to := pos(m.to.q, m.to.r)
	var k := clampf((G.now() - float(m.start)) / maxf(float(m.end) - float(m.start), 1), 0, 1)
	cam = to if m.status in ["stationed", "working"] else from if m.status == "waiting" else from.lerp(to, k)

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
				_tap((e.position - size / 2) / zoom + cam)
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

func _sprite(id: String, o: Vector2, width: float, tone := Color.WHITE, solid := true) -> bool:
	var t := _pic(id)
	if t == null:
		return false
	var s := Vector2(width, width * t.get_height() / t.get_width()) * zoom
	var box := Rect2(o - Vector2(s.x / 2, s.y * 0.72), s)
	# 站在外观主城身后的，落到它下面一层去
	var back: bool = _coats.any(func(c): return c[0] > _cell.y and c[1].intersects(box))
	(_behind if back else _props).append([t, box, Color(1.0 if solid else 0.5 if tone == Color.WHITE else 0.0, _base(id).x, 0)])
	_footings.append([id, box, solid, _cell])
	_shown.append([_cell, id, box])
	return true

var _footing: Control
var _stage: Control
var _fringe: Control
var _footings := [] ## [图, 方框, 是否建筑, 格]
var _props := []
var _ring_layer: Control
var _rings := [] ## 脚下光圈：[中心, 半径, 填色, 边色]

func _layer(skin: String, paint: Callable) -> Control:
	var c := Control.new()
	UI.cover(c)
	c.show_behind_parent = true
	c.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if skin != "":
		c.material = UI.shader(skin)
		_environs(c.material)
	c.draw.connect(paint)
	land.add_child(c)
	return c

func _environs(m: ShaderMaterial) -> void:
	for k in ["splat", "relief", "trace", "meadow", "steppe", "rock"]:
		m.set_shader_parameter(k, ground.material.get_shader_parameter(k))

func _paint_props(on: Control, list: Array) -> void:
	for x in list:
		on.draw_texture_rect(x[0], x[1], false, x[2])

func _paint_footing() -> void:
	for x in _footings:
		var box: Rect2 = x[1]
		var b := _base(x[0])
		var room := Rect2(box.position - box.size * Vector2(0.3, 0.1), box.size * Vector2(1.9, 1.35))
		_footing.draw_texture_rect(_pic(x[0]), room, false, Color(b.z, 1.0 if x[2] else 0.0, b.y, b.x))

## 墙根的草丛灌木：取当地地貌里现成的细碎画件，沿底座前缘几处点缀，让开正中的城门。
func _paint_fringe() -> void:
	for x in _footings:
		var box: Rect2 = x[1]
		if not x[2] or box.size.x < S * 2.0 * zoom:
			continue
		var h: Vector2i = x[3]
		var b := _base(x[0])
		var c := box.position + box.size * Vector2(0.5, b.x)
		var seed_ := absi(h.x * 73 + h.y * 179)
		for i in 7:
			var t: float = [-0.97, -0.78, -0.12, 0.1, 0.42, 0.7, 0.96][i]
			var k := sin(float(seed_ + i * 37)) * 0.5 + 0.5
			var foot := c + Vector2(t * box.size.x * 0.5, (1 - absf(t)) * b.y * box.size.x) + Vector2(k - 0.5, k * 0.5) * S * 0.3 * zoom
			Terrain.tuft(_fringe, int(tile(h).get("region", 1)), seed_ + i * 7, foot, S * (0.34 + 0.26 * k) * zoom)

## 图中底座的样子，按自身轮廓量出，换图无需另配：x 左右两角的高（图高之比），y 底座半深、z 投影者的高（图宽之比）。
var _bases := {}
func _base(id: String) -> Vector3:
	if not _bases.has(id):
		var im := _pic(id).get_image()
		if im.is_compressed():
			im.decompress()
		var w := im.get_width()
		var tall := im.get_height()
		var low := func(from: float, to: float) -> float:
			var y := 0
			for i in 6:
				var px := int(lerpf(from, to, i / 5.0) * (w - 1))
				for j in range(tall - 1, -1, -1):
					if im.get_pixel(px, j).a > 0.5:
						y = maxi(y, j)
						break
			return float(y) / tall
		var side: float = (low.call(0.02, 0.06) + low.call(0.94, 0.98)) / 2
		var ratio := float(tall) / w
		var deep := clampf((low.call(0.3, 0.7) - side) * ratio, 0.1, 0.45)
		_bases[id] = Vector3(side, deep, clampf(ratio - deep * 1.7, 0.05, 0.3))
	return _bases[id]

## 外观主城单独成件，不与同层物件一起画；此处记下它们的行与方框，好分前后。
var _rear: Control
var _behind := []
var _coats := []

func _skin(h: Vector2i) -> String:
	if homes.get(h) == null:
		return ""
	var skin := str(G.player.get("skin", "")) if homes[h] == G.player.id else str(seats.get(h, {}).get("skin", ""))
	return skin if skin != "" and _pic("home_" + skin) != null else ""

func _coat(h: Vector2i) -> Rect2:
	var t := _pic("home_" + _skin(h))
	var w := _girth(20, homes[h] == G.player.id) * 1.16
	var s := Vector2(w, w * t.get_height() / t.get_width()) * zoom
	return Rect2(_screen(pos(h.x, h.y)) + Vector2(0, 14) * zoom - Vector2(s.x / 2, s.y * 0.72), s)

## 此刻画在屏上的物件，由远及近：[格, 图, 屏上方框]。点选与描边都以它为准，所见即所点。
var _shown := []
var _cell := Vector2i.ZERO ## 正在画的格
var _masks := {}

## 图上某点落在哪件东西上；先问最靠前的，透明处不算。都没点中则为 null。
func hit(at_: Vector2):
	# 拖动时整层平移、不重画，故按上次作画时的镜头折算
	var p := (at_ - Vector2(_drawn.x, _drawn.y)) * _drawn.z + size / 2
	for i in range(_shown.size() - 1, -1, -1):
		var x: Array = _shown[i]
		var box: Rect2 = x[2]
		if not box.has_point(p):
			continue
		if not _masks.has(x[1]):
			var im := _pic(x[1]).get_image()
			if im.is_compressed():
				im.decompress()
			var m := BitMap.new()
			m.create_from_image_alpha(im, 0.3)
			_masks[x[1]] = m
		var mask: BitMap = _masks[x[1]]
		if mask.get_bitv(Vector2i((p - box.position) / box.size * Vector2(mask.get_size())).clamp(Vector2i.ZERO, mask.get_size() - Vector2i.ONE)):
			return x[0]
	return null

## 选中的物件沿轮廓描金；空地才在地上画框。
var _halo: TextureRect
func _lift() -> void:
	var seen: Array = _shown.filter(func(x): return x[0] == selected)
	if seen.is_empty():
		if _halo != null:
			_halo.hide()
		return
	if _halo == null:
		_halo = UI.image(null)
		_halo.show_behind_parent = true
		_halo.mouse_filter = MOUSE_FILTER_IGNORE
		_halo.material = UI.shader("halo")
		land.add_child(_halo)
	var t := _pic(seen[0][1])
	var box: Rect2 = seen[0][2]
	var room := box.grow(26)
	_halo.show()
	_halo.texture = t
	_halo.position = room.position
	_halo.size = room.size
	_halo.material.set_shader_parameter("pad", Vector2(26, 26) / box.size)
	_halo.material.set_shader_parameter("texel", Vector2.ONE / box.size)
	land.move_child(_halo, _rear.get_index())

## 名牌压在地块、地级与选框之上，最后一并画出。
var _tags := []

func _paint() -> void:
	if _drawn != Vector3(cam.x, cam.y, zoom):
		_territory.queue_redraw()
	_drawn = Vector3(cam.x, cam.y, zoom)
	RenderingServer.canvas_item_set_transform(land.get_canvas_item(), Transform2D.IDENTITY)
	_hurt = cities.values().any(func(c): return c.get("hp") != null and float(c.hp) < float(_city(c.get("cityId", c.get("id", ""))).get("hp", 0)))
	soil.queue_redraw()
	var half := size / 2 / zoom + Vector2.ONE * SPARE
	var r0 := floori((cam.y - half.y) / (S * 1.5)) - 1
	var r1 := ceili((cam.y + half.y) / (S * 1.5)) + 2
	var c0 := floori((cam.x - half.x) / (S * sqrt(3.0))) - 1
	var c1 := ceili((cam.x + half.x) / (S * sqrt(3.0))) + 1
	_farm_redraw = 0
	_tags.clear()
	_shown.clear()
	if selected.x != -999 and not _something(selected):
		_pick_ring(_screen(pos(selected.x, selected.y)))
	var skins := {}
	for x in [_behind, _coats, _props, _footings, _rings]:
		x.clear()
	for h in homes:
		if _skin(h) != "" and not aura.hides(h):
			_coats.append([h.y, _coat(h)])
	# 由远及近一行行画，前排压住后排
	for r in range(maxi(r0, 0), mini(r1, wide - 1) + 1):
		for c in range(maxi(c0, 0), mini(c1, wide - 1) + 1):
			var h := Vector2i(c - floori(r / 2.0), r)
			if aura.hides(h):
				continue
			var o := _screen(pos(h.x, h.y))
			_cell = h
			var town = tile(h).cityId
			if homes.get(h) != null:
				if _seat(h, o):
					skins[h] = true
			elif town != null:
				_town(h, o, _city(town))
			elif bosses.has(h):
				_boss(h, o)
			elif hunts.has(h):
				_prey(h, o)
			elif nodes.has(h):
				_node(h, o)
			elif camps.has(h):
				_mob(h, o)
			elif builds.has(h):
				_works(h, o)
			elif holds.has(h):
				_hold(h, o)
	_dress(skins)
	for x in [_footing, _rear, _stage, _fringe]:
		x.material.set_shader_parameter("eye", _drawn)
		x.material.set_shader_parameter("half_view", size / 2)
		x.queue_redraw()
	_ring_layer.queue_redraw()
	_fringe.material.set_shader_parameter("zoom", 1.0)
	_lift()
	for x in _tags:
		if x[4] == selected and _menu_open():
			continue # 名称与等级已写在弹出的名牌上
		if over.fights.any(func(f): return not f.kind in ["land", "camp"] and x[0].distance_to(_screen(f.o + Vector2(0, 62))) < 14 * zoom):
			continue # 正被围攻的，名牌改由兵马层压在最上
		if x[3] != "":
			_lozenge(x[0] + Vector2(0, 2) * zoom, x[3], x[2])
		if x[1] != "":
			_plaque(x[0] + Vector2(0, 34 if x[3] != "" else 0) * zoom, x[1], x[2])

## 主城按等级分五档，另有外观的由着色器演活水与花树。返回是否须另挂活动外观。
func _seat(h: Vector2i, o: Vector2) -> bool:
	var mine: bool = homes[h] == G.player.id
	var t: Dictionary = seats.get(h, {})
	var tone: Color = REL[_rel(h)]
	var keep := G.keep() if mine else int(t.get("keep", 5))
	var live := _skin(h) != ""
	if not live:
		_sprite(home_art(keep), o + Vector2(0, 12) * zoom, _girth(keep, mine))
	var frame_id := str(G.player.get("frame", "")) if mine else str(t.get("frame", ""))
	if frame_id != "" and (mine or not t.get("frameUntil", 0) or G.now() < t.frameUntil):
		var frame := UI.cosmetic_art(frame_id)
		if frame != null:
			var fw := _girth(keep, mine) * 0.88 * zoom
			land.draw_texture_rect(frame, Rect2(o + Vector2(-fw / 2, -fw * 0.72), Vector2(fw, fw)), false)
	var who: String = G.player.name if mine else str(names[h]) if names.get(h) != null else "主城"
	var title := str(G.player.get("title", "")) if mine else str(t.get("title", ""))
	if title != "" and (mine or not t.get("titleUntil", 0) or G.now() < t.titleUntil):
		who += " · " + UI.cosmetic(title).get("name", "")
	var clan = t.get("alliance")
	_tags.append([o + Vector2(0, 62) * zoom, "[%s] %s" % [clan, who] if clan != null and str(clan) != "" else who, tone, str(keep), h])
	return live

static func home_art(keep: int) -> String:
	return "home%d" % (5 if keep >= 20 else clampi(floori(keep / 5.0) + 1, 1, 4))

func _girth(keep: int, mine: bool) -> float:
	return S * ((2.5 if mine else 2.3) + 0.08 * mini(keep / 5, 4))

func _town(h: Vector2i, o: Vector2, c: Dictionary) -> void:
	var st: Dictionary = cities.get(h, {})
	var ours: bool = st.get("allianceId") != null and st.get("allianceId") == G.player.allianceId
	var tone: Color = REL["ally"] if ours else REL["enemy"] if st.get("allianceId") != null else Color("d8c49a")
	_sprite(_town_art(c), o, _span(c))
	var art := _pic(_town_art(c))
	var y := maxf(_span(c) * art.get_height() / art.get_width() * 0.28 - 14, 62)
	_tags.append([o + Vector2(0, y) * zoom, c.name + (" · 我盟" if ours else " · " + st.holder if st.get("holder") != null else ""), tone, str(int(c.tier)), h])
	if st.get("allianceId") != null or float(st.get("hp", c.hp)) < float(c.hp):
		_gauge(o + Vector2(0, y + 42) * zoom, float(st.get("hp", c.hp)) / float(c.hp), tone)

const JADE := Color("4f7fa8")
func _node(h: Vector2i, o: Vector2) -> void:
	var x: Dictionary = nodes[h]
	_sprite(x.kind, o + Vector2(0, 20) * zoom, S * 1.7)
	var who = x.get("playerId")
	var tone: Color = JADE if who == null else REL["mine"] if who == G.player.id else REL["ally"] if x.get("ally", false) else REL["enemy"]
	_tags.append([o + Vector2(0, 44) * zoom, "" if who == null else str(x.get("name", "")), tone, str(int(x.level)), h])
	if float(x.left) < float(x.total):
		_gauge(o + Vector2(0, 68 if who == null else 86) * zoom, float(x.left) / maxf(float(x.total), 1), JADE)

func _mob(h: Vector2i, o: Vector2) -> void:
	var x: Dictionary = camps[h]
	_sprite(mob_art(x.kind), o + Vector2(0, 12) * zoom, S * 1.36, Color.WHITE, x.kind in ["camp", "bandit", "ruins"])
	_tags.append([o + Vector2(0, 46) * zoom, "", Color("a5482c"), str(int(x.level)), h])

## 世界BOSS：脚下金圈，比寻常物件大一号，中心那只最大；已击杀的压暗留在原处。
const BOSS := Color("e3b45a")
const PREY := {"normal": Color("8f9a62"), "elite": Color("5f86b5"), "chief": Color("b4553c")}
func boss_width(h: Vector2i) -> float:
	return S * (3.4 if bosses[h].spot == "center" else 2.7)

func _boss(h: Vector2i, o: Vector2) -> void:
	var x: Dictionary = bosses[h]
	var dead: bool = x.status != "alive"
	var big: bool = x.spot == "center"
	var r := S * (2.0 if big else 1.62) * zoom # 比画件底座宽，金圈才露得出来
	_rings.append([o + Vector2(0, 22) * zoom, r, Color(BOSS, 0.08 if dead else 0.28), Color(BOSS, 0.35 if dead else 0.9)])
	_sprite("boss_" + str(x.spot), o + Vector2(0, 16) * zoom, boss_width(h), Color(0.46, 0.44, 0.42) if dead else Color.WHITE, false)
	var y := 74 if big else 62
	_tags.append([o + Vector2(0, y) * zoom, "世界BOSS·%s%s" % [x.name, "（已击杀）" if x.status == "killed" else ""], BOSS, str(int(x.level)), h])
	if not dead:
		_gauge(o + Vector2(0, y + 54) * zoom, float(x.hp) / maxf(float(x.max), 1), Color("d0563c"))

## 同盟狩猎野怪：按档着色，首领最大，仍小于世界BOSS。
func _prey(h: Vector2i, o: Vector2) -> void:
	var x: Dictionary = hunts[h]
	var tone: Color = PREY.get(x.tier, PREY.normal)
	var k: float = {"normal": 1.0, "elite": 1.12, "chief": 1.28}.get(x.tier, 1.0) # 比寻常野怪大，首领仍小于世界BOSS
	_rings.append([o + Vector2(0, 16) * zoom, S * 1.1 * k * zoom, Color(tone, 0.3), Color(tone.lightened(0.2), 0.85)])
	_sprite("hunt_" + str(x.tier), o + Vector2(0, 14) * zoom, S * 1.6 * k, Color.WHITE, false)
	_tags.append([o + Vector2(0, 50 + 6 * k) * zoom, str(x.name), tone, str(int(x.level)), h])
	_gauge(o + Vector2(0, 104 + 6 * k) * zoom, float(x.hp) / maxf(float(x.max), 1), tone)

func mob_art(kind: String) -> String:
	return "m_" + kind if _pic("m_" + kind) != null else "c_" + kind if _pic("c_" + kind) != null else "m_camp"

## 菱形等级牌。
func _lozenge(o: Vector2, text: String, tone: Color) -> void:
	var k := maxf(zoom, 0.8)
	var pts := func(r: float) -> PackedVector2Array:
		return PackedVector2Array([o + Vector2(0, -r) * k, o + Vector2(r * 1.12, 0) * k, o + Vector2(0, r) * k, o + Vector2(-r * 1.12, 0) * k])
	land.draw_colored_polygon(pts.call(23.0), Color(0.06, 0.04, 0.03, 0.85))
	land.draw_colored_polygon(pts.call(20.5), Color("d9bd84"))
	land.draw_colored_polygon(pts.call(17.5), tone.darkened(0.25))
	var fs := int(25 * k)
	var w := UI.title_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	land.draw_string_outline(UI.title_font, o + Vector2(-w / 2, fs * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, Color(0.06, 0.04, 0.03, 0.8))
	land.draw_string(UI.title_font, o + Vector2(-w / 2, fs * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("fff3d6"))

## 选中空地时地上的方框。
func _pick_ring(o: Vector2) -> void:
	var r := S * 1.02 * zoom
	var pts := PackedVector2Array([o + Vector2(0, -r * 0.55), o + Vector2(r, 0), o + Vector2(0, r * 0.55), o + Vector2(-r, 0), o + Vector2(0, -r * 0.55)])
	land.draw_colored_polygon(pts.slice(0, 4), Color(1, 0.9, 0.6, 0.18))
	land.draw_polyline(pts, Color(0.1, 0.06, 0.03, 0.55), 9 * zoom, true)
	land.draw_polyline(pts, Color("ffe6a6"), 4.5 * zoom, true)

## 有外观的主城单独成件，好挂着色器；垫在名牌之下、地皮之上。
var _worn := {}
func _dress(skins: Dictionary) -> void:
	for h in _worn.keys():
		if not skins.has(h):
			_worn[h].queue_free()
			_worn.erase(h)
	for h in skins:
		var skin := _skin(h)
		var n: TextureRect = _worn.get(h)
		if n == null:
			n = UI.image(null)
			n.show_behind_parent = true
			n.mouse_filter = MOUSE_FILTER_IGNORE
			n.material = UI.shader("skin")
			_environs(n.material)
			land.add_child(n)
			_worn[h] = n
		n.texture = _pic("home_" + skin)
		n.material.set_shader_parameter("mask", _pic("home_%s_mask" % skin))
		var box := _coat(h)
		n.size = box.size
		n.position = box.position
		land.move_child(n, _stage.get_index() - (1 if n.get_index() < _stage.get_index() else 0))
		n.material.set_shader_parameter("brow", _base("home_" + skin).x)
		n.material.set_shader_parameter("spot", pos(h.x, h.y))
		_footings.append(["home_" + skin, box, true, h])
		var i := _shown.size()
		while i > 0 and _shown[i - 1][0].y > h.y:
			i -= 1
		_shown.insert(i, [h, "home_" + skin, box])

var _ground := []
const EDGE := [Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, -1), Vector2i(1, 0)]

func _paint_soil() -> void:
	Terrain.paint(soil, cam, zoom, size, size / 2 / zoom + Vector2.ONE * SPARE, _taken, _plots_of())

static func badge_color(clan: Dictionary) -> Color:
	var colors: Array = G.cfg.get("alliance", {}).get("badge", {}).get("colors", [])
	var i := int(clan.get("badge", {}).get("color", -1))
	return Color(colors[i]) if i >= 0 and i < colors.size() else Color("9a9288")

## 第 i、i+1 个顶点之间正对 EDGE[i]。
const DX := S * 0.866025403784
const CORNERS := [Vector2(DX, S / 2), Vector2(0, S), Vector2(-DX, S / 2), Vector2(-DX, -S / 2), Vector2(0, -S), Vector2(DX, -S / 2)]

func _set_territory(plots: Dictionary, clans: Dictionary, center: Vector2i) -> void:
	if clans != _clans:
		_clans = clans
		_territory.queue_redraw()
	if plots == _plots and center == _land_center and _land_radius == _radius:
		return
	_land_center = center
	_land_radius = _radius
	_plots = plots
	_owners.clear()
	_borders.clear()
	for id in plots:
		for index in plots[id]:
			var r := int(index) / wide
			_owners[Vector2i(int(index) % wide - floori(r / 2.0), r)] = id
	for h: Vector2i in _owners:
		var ends := PackedVector2Array()
		var o := pos(h.x, h.y)
		var rim := _hexdist(h, center) == _land_radius
		for i in 6:
			var near: Vector2i = h + EDGE[i]
			# 视野裁掉的邻格归属未知，不把取数范围画成国界。
			if rim and _hexdist(near, center) > _land_radius and not tile(near).is_empty():
				continue
			if _owners.get(near) != _owners[h]:
				ends.append(o + CORNERS[i])
				ends.append(o + CORNERS[(i + 1) % 6])
		if not ends.is_empty():
			_borders[h] = ends
	_territory.queue_redraw()

func _ours(id) -> bool:
	return id != null and id == G.player.allianceId

func _connected(h: Vector2i) -> bool:
	var rule: Dictionary = G.cfg.get("alliance", {}).get("territory", {})
	if not rule.get("connect", true):
		return true
	# 旗帜展开后的领土与已有领土相邻即可。
	var reach := int(rule.get("reach", {}).get("flag", 0)) + 1
	for q in range(-reach, reach + 1):
		for r in range(maxi(-reach, -reach - q), mini(reach, reach - q) + 1):
			if _ours(_owners.get(h + Vector2i(q, r))):
				return true
	return false

## 沿用地貌层的拖动余量。填色合成一批，边线按盟合画。
func _paint_territory() -> void:
	if _owners.is_empty():
		return
	var half := size / 2 / zoom + Vector2.ONE * SPARE
	var lo := cam - half
	var hi := cam + half
	var pts := PackedVector2Array()
	var tints := PackedColorArray()
	var indices := PackedInt32Array()
	var lines := {}
	var fills := {}
	for r in range(maxi(0, floori((lo.y - S) / (1.5 * S))), mini(wide, ceili((hi.y + S) / (1.5 * S)) + 1)):
		var q0 := ceili((lo.x - DX) / (2 * DX) - r / 2.0)
		var q1 := floori((hi.x + DX) / (2 * DX) - r / 2.0)
		for q in range(q0, q1 + 1):
			var h := Vector2i(q, r)
			var id = _owners.get(h)
			if id == null:
				continue
			if not fills.has(id):
				fills[id] = Color(badge_color(_clans.get(id, {})), 0.32 if _ours(id) else 0.19)
				lines[id] = PackedVector2Array()
			var o := pos(q, r)
			var base := pts.size()
			for p in CORNERS:
				pts.append(o + p)
				tints.append(fills[id])
			for i in [0, 1, 2, 0, 2, 3, 0, 3, 4, 0, 4, 5]:
				indices.append(base + i)
			if _borders.has(h):
				lines[id].append_array(_borders[h])
	if pts.is_empty():
		return
	_territory.draw_set_transform(size / 2 - cam * zoom, 0, Vector2.ONE * zoom)
	RenderingServer.canvas_item_add_triangle_array(_territory.get_canvas_item(), indices, pts, tints)
	for id in lines:
		if not lines[id].is_empty():
			var mine := _ours(id)
			_territory.draw_multiline(lines[id], Color(fills[id], 1.0 if mine else 0.84), 5.0 if mine else 3.0, true)

func _rel(h: Vector2i) -> String:
	if homes.get(h) == null:
		return ""
	if friends.get(h, false) and relation(homes.get(h)) == "enemy":
		return "ally"
	return relation(homes.get(h))

func _work_art(kind: String) -> String:
	match kind:
		"farm": return _any("b_farm", "food")
		"hq": return _any("b_hq", "b_keep")
		"flag": return _any("b_flag", _any("b_banner", "flag"))
	return "b_" + kind

## 同盟工事：营造中搭架，烽燧遇敌点火。
func _works(h: Vector2i, o: Vector2) -> void:
	var x: Dictionary = builds[h]
	var tone: Color = REL["enemy"] if x.get("foe", true) else REL["ally"]
	var raising: bool = float(x.end) > G.now()
	var art := _work_art(x.kind)
	if x.kind == "beacon" and not raising:
		for m in marches.values():
			if m.status == "outbound" and relation(m.playerId) == "enemy" and _hexdist(h, Vector2i(int(m.to.q), int(m.to.r))) <= 9:
				art = "b_alarm"
	_rings.append([o + Vector2(0, 12) * zoom, S * 0.95 * zoom, Color(tone, 0.34), Color.TRANSPARENT])
	_sprite("scaffold" if raising and x.kind != "farm" else art, o + Vector2(0, 8) * zoom, S * (1.7 if x.kind == "hq" else 1.5 if x.kind in ["fort", "works"] else 1.25), Color.WHITE)
	var kind := G.find(G.cfg.war.structures, x.kind)
	_tags.append([o + Vector2(0, 58) * zoom, kind.name, tone, "", h])
	if x.kind == "farm":
		if raising:
			var tick := minf(x.end, G.now() + maxf(500, (x.end - x.start) / 100.0))
			_farm_redraw = minf(_farm_redraw, tick) if _farm_redraw else tick
			var part := clampf((G.now() - x.start) / maxf(x.end - x.start, 1), 0.02, 1)
			var center := o + Vector2(0, 8) * zoom
			land.draw_arc(center, 46 * zoom, 0, TAU, 48, UI.INK, 9 * zoom, true)
			land.draw_arc(center, 46 * zoom, -PI / 2, TAU * part - PI / 2, 48, Color("ffcf6a"), 5 * zoom, true)
		return
	var full := float(kind.hp)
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
	_rings.append([o + Vector2(0, 12) * zoom, S * 0.95 * zoom, Color(tone, 0.34), Color.TRANSPARENT])
	var branch: bool = x.kind == "branch"
	_sprite("scaffold" if float(x.end) > G.now() else "b_keep" if branch else "camp", o + Vector2(0, 8) * zoom, S * (1.7 if branch else 1.35))
	_tags.append([o + Vector2(0, 58) * zoom, x.name, tone, "", h])
	var full: float = float(G.find(G.cfg.war.holds, x.kind).hp) * int(x.level)
	if float(x.hp) < full:
		_gauge(o + Vector2(0, 64) * zoom, float(x.hp) / full, tone)

func focus(h: Vector2i) -> void:
	selected = h
	_center({"q": h.x, "r": h.y})
	_last_center = h
	await _load(h)
	if is_inside_tree() and selected == h:
		_menu(h)

func focus_report(h: Vector2i, orders: bool) -> void:
	_drop_menu()
	selected = h
	_center({"q": h.x, "r": h.y})
	_last_center = h
	await _load(h)
	if is_inside_tree() and selected == h:
		_center({"q": h.x, "r": h.y})
		if orders:
			_menu(h)

## 此格有主城、工事、营寨、资源点或野怪，草木让位。
func _taken(c: Vector2i) -> bool:
	var h := Vector2i(c.x - floori(c.y / 2.0), c.y)
	if homes.get(h) != null or builds.has(h) or holds.has(h) or camps.has(h) or nodes.has(h) or bosses.has(h) or hunts.has(h):
		return true
	return false

## 视野内各物件的占地：[中心, 半宽, 半深]，菱形，按图上实际画多大算。山石草木凡是压在上面、
## 或立在前头挡住它的，一律让开；身后的照旧。
func _plots_of() -> Array:
	var half := size / 2 / zoom + Vector2.ONE * (SPARE + S * 5)
	var out := []
	var add := func(h: Vector2i, id: String, width: float, low: float) -> void:
		var o := pos(h.x, h.y)
		if absf(o.x - cam.x) < half.x and absf(o.y - cam.y) < half.y and _pic(id) != null:
			var b := _base(id)
			var tall := width * _pic(id).get_height() / _pic(id).get_width()
			out.append([o + Vector2(0, low + tall * (b.x - 0.72)), width * 0.5, width * b.y])
	for c in G.cfg.map.cities:
		add.call(Vector2i(int(c.q), int(c.r)), _town_art(c), _span(c), 0.0)
	for h in homes:
		if homes[h] != null:
			var mine: bool = homes[h] == G.player.id
			var keep := G.keep() if mine else int(seats.get(h, {}).get("keep", 5))
			if _skin(h) != "":
				add.call(h, "home_" + _skin(h), _girth(20, mine) * 1.16, 14.0)
			else:
				add.call(h, home_art(keep), _girth(keep, mine), 12.0)
	for h in bosses:
		add.call(h, "boss_" + str(bosses[h].spot), boss_width(h), 16.0)
	for h in hunts:
		add.call(h, "hunt_" + str(hunts[h].tier), S * 1.9, 14.0)
	for h in builds:
		add.call(h, _work_art(builds[h].kind), S * (1.7 if builds[h].kind == "hq" else 1.5), 8.0)
	for h in holds:
		add.call(h, "camp", S * 1.6, 8.0)
	for h in nodes:
		add.call(h, nodes[h].kind, S * 1.7, 20.0)
	for h in camps:
		add.call(h, mob_art(camps[h].kind), S * 1.36, 12.0)
	return out

func _town_art(c: Dictionary) -> String:
	return "pass" if c.kind == "gate" else "town%d" % clampi(int(c.tier), 1, 5)

func _span(c: Dictionary) -> float:
	return S * (2.9 if c.kind == "gate" else 2.8 + 0.42 * int(c.tier))

## 此处离别家城寨够不够远；与服务器 nodes.ts 的 crowded 同一规矩。
func roomy(h: Vector2i) -> bool:
	for x in homes:
		if homes[x] != null and homes[x] != G.player.id and _hexdist(x, h) <= 2:
			return false
	for x in holds.keys() + builds.keys() + bosses.keys() + hunts.keys():
		if _hexdist(x, h) <= 1:
			return false
	for c in G.cfg.map.cities:
		if _hexdist(Vector2i(int(c.q), int(c.r)), h) <= (3 if int(c.tier) > 3 else 2):
			return false
	return true

## 此格上有没有可选中的东西。
func _something(h: Vector2i) -> bool:
	return tile(h).get("cityId") != null or homes.get(h) != null or nodes.has(h) or camps.has(h) or builds.has(h) or holds.has(h) or bosses.has(h) or hunts.has(h)

func _any(id: String, spare: String) -> String:
	return id if _pic(id) != null else spare

var _pics := {}
func _pic(id: String) -> Texture2D:
	if not _pics.has(id):
		var fresh := UI.tex("res://art/map2/%s.png" % id)
		_pics[id] = fresh if fresh != null else UI.tex("res://art/map/%s.png" % id)
	return _pics[id]

func _plaque(o: Vector2, text: String, color: Color, on: CanvasItem = land) -> void:
	text = Lang.say(text)
	var fs := int(27 * maxf(zoom, 0.8))
	var w := UI.title_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var at_ := o + Vector2(-w / 2, 2 * zoom)
	on.draw_string_outline(UI.title_font, at_, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, int(9 * maxf(zoom, 0.8)), Color(0.07, 0.05, 0.03, 0.92))
	on.draw_string(UI.title_font, at_, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color.lightened(0.55))

## 初出城门：先看见群山大川，再缓缓落到自家城上。
func _arrive() -> void:
	arriving = true
	zoom = 0.55
	_center(G.player.home)
	cam += Vector2(-900, -1300)
	var to := pos(G.player.home.q, G.player.home.r)
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_method(func(v): cam = v, cam, to, 2.4)
	tw.tween_method(func(v): zoom = v, 0.55, 1.25, 2.4)
	tw.chain().tween_callback(func():
		UI.banner("%s州" % _region(int(tile(at(to)).region)).name, "主城已建立，新手保护期内不会被攻打", "level")
		await get_tree().create_timer(1.8).timeout
		arriving = false)

func _city(id: String) -> Dictionary:
	if _towns.is_empty():
		for c in G.cfg.map.cities:
			_towns[c.id] = c
	return _towns.get(id, {})

var _towns := {}

# ---- 以下由 world.gd 实作 ----
var _where: Label
func _frame_ui() -> void:
	pass
func _follow() -> void:
	pass
func _tap(_p: Vector2) -> void:
	pass
func _menu(_h: Vector2i) -> void:
	pass
func _drop_menu() -> void:
	pass
func _menu_open() -> bool:
	return false
func _region(id: int) -> Dictionary:
	var x := G.find(G.cfg.map.regions, id)
	return x if not x.is_empty() else {"name": ""}
