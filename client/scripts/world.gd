extends GameScreen
## 六边形大地图。静态地形取自配置，归属与行军取自服务器。

const S := 74.0
const ACTS := {"gather": "采集", "garrison": "驻守", "siege": "攻城", "scout": "侦察", "raid": "攻击", "raze": "拆除", "relieve": "解围", "rally": "集结"}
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
	estate = preload("res://scripts/estate.gd").new()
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
	if c != _here and not tile(c).is_empty():
		_here = c
		_where.text = "%s  %s州" % [G.xy(c.x, c.y), _region(int(tile(c).region)).name]
	_follow()

var _here := Vector2i(-999, 0)
var _hurt := false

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

func _load(c: Vector2i) -> void:
	var r := clampi(c.y, 0, wide - 1)
	var column := clampi(c.x + floori(c.y / 2.0), 0, wide - 1)
	var d = await G.req("map.view", {"q": column - floori(r / 2.0), "r": r, "radius": 14}, true)
	if d == null or not is_inside_tree():
		return
	for list in [builds, camps, holds, nodes, homes]:
		for k in list.keys():
			if _hexdist(k, c) <= 14 and not over.at_war(k):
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
	elif kind in ["camps", "nodes", "sites"]:
		_last_center.x = -999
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
			_last_center.x = -999
		else:
			seats[k] = seats.get(k, {}).merged(data, true)
	for x in ["keep", "skin", "power", "alliance", "shield"]:
		if data.has(x) and seats.has(k):
			seats[k][x] = data[x]
	if data.has("ownerName"):
		names[k] = data.ownerName
	for kind_ in [["build", builds], ["camp", camps], ["hold", holds], ["node", nodes]]:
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
			var clock := UI.countdown(m.start, m.end, "敌军来袭 ")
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
			"working": r.add_child(UI.countdown(m.start, m.end, "%s队 %s中 " % [m.teamId, ACTS.get(m.action, "")]))
			_:
				if m.get("hush", false):
					r.add_child(UI.countdown(m.start - G.ms(3600), m.start, "%s队 待出发 " % m.teamId))
				else:
					r.add_child(UI.countdown(m.start, m.end, "%s队 %s " % [m.teamId, "返程" if m.status == "returning" else "待命" if m.status == "waiting" else ACTS.get(m.action, "")]))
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
		var l := UI.label("空闲队伍 %d/%d" % [maxi(all - busy, 0), all], 25, Color("e6d6b2"))
		UI.outline(l, 8)
		march_box.add_child(l)
		march_box.move_child(l, 0)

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
	RenderingServer.canvas_item_set_transform(land.get_canvas_item(), Transform2D.IDENTITY)
	_hurt = cities.values().any(func(c): return c.get("hp") != null and float(c.hp) < float(_city(c.get("cityId", c.get("id", ""))).get("hp", 0)))
	soil.queue_redraw()
	var half := size / 2 / zoom + Vector2.ONE * SPARE
	var r0 := floori((cam.y - half.y) / (S * 1.5)) - 1
	var r1 := ceili((cam.y + half.y) / (S * 1.5)) + 2
	var c0 := floori((cam.x - half.x) / (S * sqrt(3.0))) - 1
	var c1 := ceili((cam.x + half.x) / (S * sqrt(3.0))) + 1
	_tags.clear()
	if selected.x != -999:
		_pick_ring(_screen(pos(selected.x, selected.y)))
	var skins := {}
	# 由远及近一行行画，前排压住后排
	for r in range(maxi(r0, 0), mini(r1, wide - 1) + 1):
		for c in range(maxi(c0, 0), mini(c1, wide - 1) + 1):
			var h := Vector2i(c - floori(r / 2.0), r)
			if aura.hides(h):
				continue
			var o := _screen(pos(h.x, h.y))
			var town = tile(h).cityId
			if homes.get(h) != null:
				if _seat(h, o):
					skins[h] = true
			elif town != null:
				_town(h, o, _city(town))
			elif nodes.has(h):
				_node(h, o)
			elif camps.has(h):
				_mob(h, o)
			elif builds.has(h):
				_works(h, o)
			elif holds.has(h):
				_hold(h, o)
	_dress(skins)
	for x in _tags:
		if over.fights.any(func(f): return not f.kind in ["land", "camp"] and x[0].distance_to(_screen(f.o + Vector2(0, 62))) < 14 * zoom):
			continue # 正被围攻的，名牌改由兵马层压在最上
		if x.size() > 3:
			_lozenge(x[0] + Vector2(0, 2) * zoom, x[3], x[2])
		if x[1] != "":
			_plaque(x[0] + Vector2(0, 34 if x.size() > 3 else 0) * zoom, x[1], x[2])

## 主城按等级分五档，另有外观的由着色器演活水与花树。返回是否须另挂活动外观。
func _seat(h: Vector2i, o: Vector2) -> bool:
	var mine: bool = homes[h] == G.player.id
	var t: Dictionary = seats.get(h, {})
	var tone: Color = REL[_rel(h)]
	var keep := G.keep() if mine else int(t.get("keep", 5))
	var skin: String = str(G.player.get("skin", "")) if mine else str(t.get("skin", ""))
	var live := skin != "" and _pic("home_" + skin) != null
	if not live:
		_sprite(home_art(keep), o + Vector2(0, 12) * zoom, _girth(keep, mine))
	var who: String = G.player.name if mine else str(names[h]) if names.get(h) != null else "主城"
	var clan = t.get("alliance")
	_tags.append([o + Vector2(0, 62) * zoom, "[%s] %s" % [clan, who] if clan != null and str(clan) != "" else who, tone, str(keep)])
	return live

static func home_art(keep: int) -> String:
	return "home%d" % (5 if keep >= 20 else clampi(floori(keep / 5.0) + 1, 1, 4))

func _girth(keep: int, mine: bool) -> float:
	return S * ((2.5 if mine else 2.3) + 0.08 * mini(keep / 5, 4))

func _town(h: Vector2i, o: Vector2, c: Dictionary) -> void:
	var st: Dictionary = cities.get(h, {})
	var ours: bool = st.get("allianceId") != null and st.get("allianceId") == G.player.allianceId
	var tone: Color = REL["ally"] if ours else REL["enemy"] if st.get("allianceId") != null else Color("d8c49a")
	var gate: bool = c.kind == "gate"
	_sprite("pass" if gate else _any("town%d" % clampi(int(c.tier) - 1, 1, 4), "city%d" % mini(int(c.tier), 3)), o, S * (2.9 if gate else 2.8 + 0.42 * int(c.tier)))
	_tags.append([o + Vector2(0, 70) * zoom, c.name + (" · 我盟" if ours else " · " + st.holder if st.get("holder") != null else ""), tone, str(int(c.tier))])
	if st.get("allianceId") != null or float(st.get("hp", c.hp)) < float(c.hp):
		_gauge(o + Vector2(0, 112) * zoom, float(st.get("hp", c.hp)) / float(c.hp), tone)

const JADE := Color("4f7fa8")
func _node(h: Vector2i, o: Vector2) -> void:
	var x: Dictionary = nodes[h]
	_sprite(x.kind, o + Vector2(0, 24) * zoom, S * 1.74)
	var who = x.get("playerId")
	var tone: Color = JADE if who == null else REL["mine"] if who == G.player.id else REL["ally"] if x.get("ally", false) else REL["enemy"]
	_tags.append([o + Vector2(0, 44) * zoom, "" if who == null else str(x.get("name", "")), tone, str(int(x.level))])
	if float(x.left) < float(x.total):
		_gauge(o + Vector2(0, 68 if who == null else 86) * zoom, float(x.left) / maxf(float(x.total), 1), JADE)

func _mob(h: Vector2i, o: Vector2) -> void:
	var x: Dictionary = camps[h]
	_sprite(mob_art(x.kind), o + Vector2(0, 12) * zoom, S * 1.36)
	_tags.append([o + Vector2(0, 46) * zoom, "", Color("a5482c"), str(int(x.level))])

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

## 选中之物脚下的方框。
func _pick_ring(o: Vector2) -> void:
	var r := S * (1.5 if homes.get(selected) != null or tile(selected).get("cityId") != null else 1.02) * zoom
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
		var mine: bool = homes[h] == G.player.id
		var skin: String = str(G.player.get("skin", "")) if mine else str(seats[h].get("skin", ""))
		var t := _pic("home_" + skin)
		var n: TextureRect = _worn.get(h)
		if n == null:
			n = UI.image(t)
			n.show_behind_parent = true
			n.mouse_filter = MOUSE_FILTER_IGNORE
			n.material = UI.shader("skin")
			land.add_child(n)
			_worn[h] = n
		n.texture = t
		n.material.set_shader_parameter("mask", _pic("home_%s_mask" % skin))
		var w := _girth(20, mine) * 1.16
		var s := Vector2(w, w * t.get_height() / t.get_width()) * zoom
		n.size = s
		n.position = _screen(pos(h.x, h.y)) + Vector2(0, 14) * zoom - Vector2(s.x / 2, s.y * 0.72)

var _ground := []
const EDGE := [Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, -1), Vector2i(1, 0)]

func _paint_soil() -> void:
	Terrain.paint(soil, cam, zoom, size, size / 2 / zoom + Vector2.ONE * SPARE, _taken)

func _rel(h: Vector2i) -> String:
	if homes.get(h) == null:
		return ""
	if friends.get(h, false) and relation(homes.get(h)) == "enemy":
		return "ally"
	return relation(homes.get(h))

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
	return homes.get(h) != null or builds.has(h) or holds.has(h) or camps.has(h) or nodes.has(h)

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


var _want := {"kind": "food", "mob": false, "lv": 1}

## 搜索：选好种类与等级，直接带到最近的一处。
func _seek() -> void:
	_drop_menu()
	var top := int(G.player.get("mobTop", G.player.stats.get("mobTop", 0))) + 1
	UI.sheet("搜索", func(b):
		UI.tabs(b, [["", "资源"], ["mob", "野怪"]], "mob" if _want.mob else "", func(k): _want.mob = k == "mob")
		if not _want.mob:
			var g := UI.grid(b, 5, 10)
			for k in ["food", "wood", "stone", "iron", "coin"]:
				var c := Hud.medal(k, UI.nm(k), func():
					_want.kind = k
					UI.refresh_modal(true), _pic(k), _want.kind == k)
				c.size_flags_horizontal = SIZE_EXPAND | SIZE_SHRINK_CENTER
				g.add_child(c)
		_want.lv = clampi(_want.lv, 1, mini(top, 8) if _want.mob else 8)
		var r := UI.row(b, 18)
		var l := UI.title("%d 级" % _want.lv, 38)
		l.custom_minimum_size.x = 130
		UI.center(l)
		var step := func(d: int):
			_want.lv = clampi(_want.lv + d, 1, 8)
			UI.refresh_modal(true)
		r.add_child(UI.button("－", step.bind(-1), false, _want.lv > 1))
		r.add_child(l)
		r.add_child(UI.button("＋", step.bind(1), false, _want.lv < (mini(top, 8) if _want.mob else 8)))
		var go := UI.button("前往", find.bind("mob" if _want.mob else _want.kind, _want.lv), true)
		go.size_flags_horizontal = SIZE_EXPAND_FILL
		go.add_to_group("g_seek")
		r.add_child(go)
		b.add_child(UI.label("打败 %d 级野怪后，可挑战下一级。" % top if _want.mob else "资源点每小时刷新一次，采完即消失。越靠近中央，等级越高。", 27, UI.DIM, true)), 0.4)

func find(kind: String, level: int) -> void:
	var d = await G.req("map.search", {"kind": kind, "level": level})
	if d == null:
		return
	UI.close_all()
	focus(Vector2i(int(d.q), int(d.r)))

func _siege_state(b: Node, city: Dictionary, st: Dictionary) -> bool:
	var tier := int(city.tier)
	var open: bool = tier <= int(main.panels.trend.tier)
	var need := int(G.cfg.war.get("cityMembers", [0, 0, 0, 0, 0, 0])[tier])
	var have := maxi(main.panels.members.size(), 1) if G.player.allianceId != null else 0
	var waves: int = city.waves.size()
	var broken := int(st.get("broken", 0))
	for x in [[open, "天下大势已达成，此城已开放" if open else "天下大势未达成，暂不可攻打"],
			[have >= need, "同盟人数 %d / %d" % [have, need]],
			[broken >= waves, "守军：已击败 %d / %d 队（%d 分钟后恢复）" % [broken, waves, int(G.cfg.war.waveMinutes)]],
			[false, "城防：%s / %s（每小时恢复 %d%%）" % [UI.num(st.get("hp", city.hp)), UI.num(city.hp), int(G.cfg.war.cityRegen)]]]:
		b.add_child(UI.label(("✓ " if x[0] else "· ") + x[1], 29, UI.GREEN.lightened(0.2) if x[0] else UI.TEXT, true))
	b.add_child(UI.bar(float(st.get("hp", city.hp)), float(city.hp), 14))
	return open and have >= need

## 详情页：城池、主城、城寨、工事的底细，由环形按钮的「详情」打开。
func _tile_panel() -> void:
	_plans = {}
	var h := selected
	var t := tile(h)
	if t.is_empty():
		return
	_drop_menu()
	var city := _city(t.cityId) if t.cityId != null else {}
	var seat := {}
	if homes.get(h) != null:
		var got = await G.req("map.home", {"q": h.x, "r": h.y})
		if got == null or selected != h:
			return
		seat = got
	var here := {"q": h.x, "r": h.y}
	var s := {}
	UI.sheet(_brief(h).title, func(b):
		var rel := _rel(h)
		b.add_child(UI.label("%s  %s州" % [G.xy(h.x, h.y), _region(int(t.region)).name], 28, UI.DIM))
		var acts := []
		if not city.is_empty():
			acts = _town_panel(b, h, here, city)
		elif not seat.is_empty():
			if rel != "mine":
				_plan(b, here, rel)
			acts = estate.home(b, here, rel, seat)
		elif nodes.has(h):
			_node_note(b, nodes[h])
			_plan(b, here, "")
			acts = _acts(h).filter(func(x): return x[1] != "详情")
		elif camps.has(h):
			_mob_note(b, camps[h])
			_plan(b, here, "")
			acts = _acts(h).filter(func(x): return x[1] != "详情")
		elif builds.has(h):
			acts = _build_panel(b, h, here)
		elif holds.has(h):
			acts = estate.hold(b, holds[h], here, _hold_rel(h))
		UI.acts(b, acts + _tools(here), s), 0.62)

func _hold_rel(h: Vector2i) -> String:
	return "mine" if holds[h].playerId == G.player.id else "ally" if holds[h].get("friend", false) else "enemy"

func _node_note(b: Node, x: Dictionary) -> void:
	var r := UI.row(UI.card(b, UI.BRONZE), 20)
	r.add_child(UI.image_of(_pic(x.kind), 190))
	var c := UI.col(r, 6)
	c.add_child(UI.label("剩余 %s / %s" % [UI.num(x.left), UI.num(x.total)], 34, Color("f3dfae")))
	c.add_child(UI.bar(float(x.left), float(x.total), 14))
	c.add_child(UI.label("带兵越多，一次能运回的越多。每次只能有一支队伍采集。", 28, UI.DIM, true))
	c.add_child(UI.label("每小时整点刷新，没人采的会换到别处。", 28, UI.DIM, true))
	if x.get("playerId") != null:
		b.add_child(UI.label("正在采集：%s" % x.get("name", ""), 30, REL["mine" if x.playerId == G.player.id else "ally" if x.get("ally", false) else "enemy"].lightened(0.35)))

func _mob_note(b: Node, x: Dictionary) -> void:
	var kind := G.find(G.cfg.war.camps, x.kind)
	var r := UI.row(UI.card(b, UI.BRONZE), 20)
	r.add_child(UI.image_of(_pic(mob_art(x.kind)), 180))
	var c := UI.col(r, 6)
	c.add_child(UI.label(kind.get("note", ""), 28, UI.DIM, true))
	c.add_child(UI.label("可得：%s" % "、".join(kind.get("loot", {}).keys().map(func(k): return UI.nm(k))), 29, UI.BRONZE, true))
	c.add_child(UI.label("每队消耗体力 %d。首次打败该等级另有奖励。" % int(G.cfg.war.campStamina), 28, UI.DIM, true))
	_guard(b, x.get("enemy", G.cfg.map.guards[clampi(int(x.level), 1, 8) - 1].enemy))

func _town_panel(b: Node, h: Vector2i, here: Dictionary, city: Dictionary) -> Array:
	var st: Dictionary = cities.get(h, {})
	var gate: bool = city.kind == "gate"
	if st.get("holder") != null:
		b.add_child(UI.label("归属：「%s」" % st.holder, 32, REL["ally" if st.allianceId == G.player.allianceId else "enemy"].lightened(0.35)))
	b.add_child(UI.label(("%d 档关隘。占领后，全盟行军速度 +5%%，最多叠加 5 处。" if gate else "%d 档城池。") % int(city.tier), 32))
	b.add_child(UI.label("攻占后全盟%s +%d%%，每小时产出积分 %d、贡赋 %d。需由同盟官员发起集结，至少2名成员参加。" % [UI.nm(city.perk.stat), int(city.perk.value), int(G.cfg.war.pointsHour[int(city.tier)]), int(G.cfg.war.tributeHour[int(city.tier)])], 28, UI.DIM, true))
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
		b.add_child(UI.label("已预约：第%s队。同盟发起攻打此城的集结时将自动加入。" % "、".join(set_), 28, UI.GREEN.lightened(0.2), true))
	return [["occupy", "发起集结", func(): _engine(here, city.name), true, ready and _officer()], ["hour", "预约" if set_.is_empty() else "修改预约", func(): _book(city), false, open], ["scout", "侦察", func(): _march(here, "scout")]]

## 军令与传书：每块地都可下令、可把坐标发给别人。
func _tools(here: Dictionary) -> Array:
	var out := _command(here)
	out.append(["share", "分享", func(): main.panels.letters.share({"kind": "pos", "q": here.q, "r": here.r})])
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
	l.text = "无法通行" if d.seconds == null else "从主城行军 %s    武将体力 -%d" % [UI.duration(G.ms(d.seconds)), int(d.cost)]
	if int(d.hunger):
		l.text += "    " + "粮道过长，战力 -%d%%" % int(d.hunger)
		l.add_theme_color_override("font_color", Color("e0a552"))
	var g := G.find(G.cfg.grounds.list, d.ground)
	v.add_child(UI.label("战场 · %s    %s" % [g.name, g.note], 28, UI.BRONZE, true))
	if g.rules.size():
		_edges(v, d.ground, 1 if rel in ["mine", "ally"] else 0)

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

# ---- 预约攻城 ----
func _booked(city: String) -> Array:
	var aims: Dictionary = G.player.get("aims", {})
	return aims.keys().filter(func(k): return aims[k] == city)

func _book(city: Dictionary) -> void:
	var s := {"on": _booked(city.id)}
	UI.modal("预约 · %s" % city.name, func(b):
		b.add_child(UI.label("选定队伍预约此城。同盟发起攻打此城的集结时自动补兵加入，离线生效。", 30, UI.TEXT, true))
		b.add_child(UI.label("需在主城且体力充足，每次集结最多派出一队。攻占城池后预约自动取消。", 28, UI.DIM, true))
		for t in G.player.teams.values():
			var on: bool = t.teamId in s.on
			var r := UI.row(UI.card(b, UI.BRONZE if on else UI.EDGE), 14)
			for id in t.heroIds:
				r.add_child(UI.face(id, Vector2(110, 124)))
			var aim: String = G.player.get("aims", {}).get(t.teamId, "")
			var note := UI.label("" if aim in ["", city.id] else "原预约：%s" % _city(aim).name, 28, UI.DIM, true)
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
				UI.toast("已取消预约" if s.on.is_empty() else "当前已有集结，已立即加入" if d.joined else "已预约，等待集结"), true)), 0.7)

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
		v.add_child(UI.countdown(x.start, x.end, "建造中 "))
	if foe:
		return [["occupy", "拆除", func(): _march(here, "raze"), true, G.keep() >= 8]]
	return [["abandon", "拆除", func():
		if await G.req("build.remove", here) != null:
			UI.close_all()]] if _officer() else []

func _raise(here: Dictionary) -> void:
	if not await main.panels.guild._load():
		return
	var a: Dictionary = main.panels.guild.info.alliance
	UI.modal("建造工事", func(b):
		b.add_child(UI.label("同盟资金 %s" % UI.num(a.funds), 32, UI.BRONZE))
		for k in G.cfg.war.structures:
			var n: int = main.panels.guild.war.builds.filter(func(x): return x.kind == k.id).size()
			var r := UI.row(UI.card(b), 16)
			r.add_child(UI.art("res://art/map/b_%s.png" % k.id, 140))
			var v := UI.col(r, 4)
			v.add_child(UI.label("%s   %d / %d" % [k.name, n, int(k.limit)], 34))
			v.add_child(UI.label(k.note, 26, UI.DIM, true))
			v.add_child(UI.label("工期 %s" % UI.duration(G.ms(k.seconds)), 25, UI.DIM))
			r.add_child(UI.button("建造 %s" % UI.num(k.cost), func():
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
	return [["order", "发布军令", func():
		var s := {"type": "attack", "group": "" if g.rank() <= 2 else led[0].id, "text": "", "strike": 0.0}
		UI.modal("军令 %s" % G.xy(here.q, here.r), func(m):
			UI.tabs(m, G.cfg.war.orders.map(func(x): return [x.id, x.name]), s.type, func(k): s.type = k)
			var to := [] if g.rank() > 2 else [["", "全盟"]]
			for x in g.info.alliance.groups if g.rank() <= 2 else led:
				to.append([x.id, x.name])
			UI.tabs(m, to, s.group, func(k): s.group = k)
			m.add_child(UI.label("设置统一抵达时间，盟友出征时可一键同步。", 27, UI.DIM, true))
			_times(m, s, "strike", "不定时")
			var e := UI.field("备注", 48, 84, s.text)
			e.text_changed.connect(func(t): s.text = t)
			m.add_child(e)
			m.add_child(UI.button("发布", func():
				if await G.req("order.issue", here.merged({"type": s.type, "group": null if s.group == "" else s.group, "text": s.text.strip_edges()}).merged({"strike": int(s.strike)} if s.strike > 0 else {})) != null:
					UI.close_all()
					UI.toast("军令已发布"), true)), 0.72)]]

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
		b.add_child(UI.label("设置集结等待时间，时间越长，远处盟友越容易赶到。", 28, UI.DIM, true))
		UI.tabs(b, G.cfg.map.rallyWaits.map(func(x): return [str(int(x)), UI.duration(G.ms(x))]), s.wait, func(k): s.wait = k)
		b.add_child(UI.label("选择攻城器械，消耗同盟资金。", 28, UI.DIM, true))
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
	Power.facing(c, int(e.get("power", 0)), false, int(e.get("rank", 1)))

func _sum(list: Array) -> int:
	return list.reduce(func(a, x): return a + int(x), 0)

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
	UI.modal("世界地图", func(b):
		UI.tabs(b, [["land", "地形"], ["power", "势力"]], s.mode, func(k): s.mode = k)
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
		b.add_child(UI.label("越靠近正中，资源点和野怪的等级越高：最外圈 1 级，正中 8 级。", 28, UI.DIM, true))
		var towns: Array = G.cfg.map.cities.duplicate()
		towns.sort_custom(func(x, y): return _hexdist(Vector2i(int(x.q), int(x.r)), at(cam)) < _hexdist(Vector2i(int(y.q), int(y.r)), at(cam)))
		b.add_child(UI.title("附近城关", 38))
		for c in towns.slice(0, 16):
			var r := UI.row(UI.card(b))
			r.add_child(UI.label(("%s  %d 档关隘 · %s州" if c.kind == "gate" else "%s  %d 档 · %s州") % [c.name, int(c.tier), _region(int(tile(Vector2i(int(c.q), int(c.r))).region)).name], 30))
			UI.spacer(r)
			r.add_child(UI.button("前往", func():
				UI.close_all()
				focus(Vector2i(int(c.q), int(c.r))))), 0.92)

# ---- 界面 ----
var _where: Label
var _back: Button

## 左上坐标、左下队列、右下搜索，其余都留给地图。
func _frame_ui() -> void:
	var top := UI.row(body, 10)
	top.mouse_filter = MOUSE_FILTER_IGNORE
	var pill := UI.button("", _jump)
	pill.custom_minimum_size = Vector2(300, 58)
	for k in ["normal", "hover", "pressed"]:
		pill.add_theme_stylebox_override(k, UI.skin("tab", 8))
	_where = UI.label("", 28, Color("f0ddb2"))
	_where.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	UI.center(_where)
	pill.add_child(_where)
	top.add_child(pill)
	UI.spacer(body)
	var low := UI.row(body, 10)
	low.mouse_filter = MOUSE_FILTER_IGNORE
	march_box = UI.col(low, 6)
	march_box.mouse_filter = MOUSE_FILTER_IGNORE
	march_box.size_flags_horizontal = SIZE_SHRINK_BEGIN
	march_box.size_flags_vertical = SIZE_SHRINK_END
	march_box.custom_minimum_size.x = 470
	UI.spacer(low)
	var right := UI.col(low, 6)
	right.mouse_filter = MOUSE_FILTER_IGNORE
	right.size_flags_horizontal = SIZE_SHRINK_END
	right.size_flags_vertical = SIZE_SHRINK_END
	right.add_child(Hud.medal("atlas", "地图", _atlas))
	var find_ := Hud.medal("search", "搜索", _seek)
	find_.add_to_group("g_find")
	right.add_child(find_)
	# 主城出了画面，便在屏边指路
	_back = Button.new()
	_back.size = Vector2(120, 120)
	for k in ["normal", "hover", "pressed", "focus"]:
		_back.add_theme_stylebox_override(k, StyleBoxEmpty.new())
	_back.pressed.connect(func():
		_drop_menu()
		var to := pos(G.player.home.q, G.player.home.r)
		if cam.distance_to(to) > 4000:
			cam = to
		else:
			create_tween().tween_method(func(v): cam = v, cam, to, 0.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT))
	_back.draw.connect(func():
		var c := _back.size / 2
		var d: Vector2 = _back.get_meta("dir", Vector2.UP)
		_back.draw_colored_polygon(PackedVector2Array([c + d * 56, c + d.rotated(0.55) * 40, c + d.rotated(-0.55) * 40]), Color("e6c98a"))
		_back.draw_circle(c, 40, Color("241912"), true, -1, true)
		_back.draw_arc(c, 39, 0, TAU, 40, Color("c79a4b"), 3, true)
		_back.draw_texture_rect(_pic(home_art(G.keep())), Rect2(c - Vector2(30, 28), Vector2(60, 52)), false)
		var text: String = _back.get_meta("far", "")
		var w := UI.body_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x
		_back.draw_string_outline(UI.body_font, c + Vector2(-w / 2, 40), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 23, 7, Color.BLACK)
		_back.draw_string(UI.body_font, c + Vector2(-w / 2, 40), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 23, Color("f4e2b8")))
	add_child(_back)

func _follow() -> void:
	var home := Vector2i(int(G.player.home.q), int(G.player.home.r))
	var o := _screen(pos(home.x, home.y))
	var i: Vector2 = main.insets()
	var room := Rect2(70, i.x + 150, size.x - 140, size.y - i.x - i.y - 420)
	_back.visible = not Rect2(Vector2.ZERO, size).has_point(o) and not arriving
	if _back.visible:
		var d := (o - room.get_center()).normalized()
		var k := minf(room.size.x / 2 / maxf(absf(d.x), 0.001), room.size.y / 2 / maxf(absf(d.y), 0.001))
		_back.position = room.get_center() + d * k - _back.size / 2
		var far := str(_hexdist(home, at(cam)))
		if _back.get_meta("far", "") != far or not d.is_equal_approx(_back.get_meta("dir", Vector2.ZERO)):
			_back.set_meta("far", far)
			_back.set_meta("dir", d)
			_back.queue_redraw()
	if is_instance_valid(_round):
		_round.position = _screen(pos(_round_at.x, _round_at.y)) + Vector2(0, -8) * zoom

## 输入坐标直接过去。
func _jump() -> void:
	UI.modal("前往坐标", func(b):
		var now := at(cam)
		var r := UI.row(b, 14)
		var edits := []
		for x in [["X", now.x + floori(now.y / 2.0)], ["Y", now.y]]:
			r.add_child(UI.title(x[0], 36))
			var e := UI.field("", 3, 84, str(x[1]), true)
			e.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
			r.add_child(e)
			edits.append(e)
		b.add_child(UI.button("前往", func():
			var x := clampi(int(edits[0].text), 0, wide - 1)
			var y := clampi(int(edits[1].text), 0, wide - 1)
			UI.close_all()
			focus(Vector2i(x - floori(y / 2.0), y)), true))
		b.add_child(UI.label("横向 0–%d，纵向 0–%d。" % [wide - 1, wide - 1], 27, UI.DIM)), 0.34)

# ---- 点选与环形按钮 ----
var _round: Control
var _round_at := Vector2i.ZERO

func _something(h: Vector2i) -> bool:
	return homes.get(h) != null or nodes.has(h) or camps.has(h) or builds.has(h) or holds.has(h) or tile(h).get("cityId") != null

## 画件比格子高，点在屋顶也算点中：先找手指附近的物件，再论空地。
func _tap(p: Vector2) -> void:
	var h := at(p)
	var best := 1.0
	var hit := h
	for dr in range(-1, 3):
		for dq in range(-2, 3):
			var n := h + Vector2i(dq, dr)
			if tile(n).is_empty() or not _something(n):
				continue
			var big: bool = homes.get(n) != null or tile(n).cityId != null
			var d := (p - pos(n.x, n.y) + Vector2(0, S * (0.5 if big else 0.2))).length() / (S * (1.25 if big else 0.85))
			if d < best:
				best = d
				hit = n
	var open := is_instance_valid(_round)
	if tile(hit).is_empty() or open and not _something(hit):
		_drop_menu()
		return
	Sfx.play("tap")
	selected = hit
	land.queue_redraw()
	_menu(hit)

func _drop_menu() -> void:
	if is_instance_valid(_round):
		var r := _round
		_round = null
		r.queue_free()
	selected = Vector2i(-999, 0)
	if land != null:
		land.queue_redraw()

## 一处的名称与一两句要紧话。
func _brief(h: Vector2i) -> Dictionary:
	var t := tile(h)
	if t.get("cityId") != null:
		var c := _city(t.cityId)
		var st: Dictionary = cities.get(h, {})
		return {"title": c.name, "line": ("%d 档关隘" if c.kind == "gate" else "%d 档城池") % int(c.tier) + ("" if st.get("holder") == null else " · 归属「%s」" % st.holder)}
	if homes.get(h) != null:
		var x: Dictionary = seats.get(h, {})
		var mine: bool = homes[h] == G.player.id
		var clan = x.get("alliance")
		var force = G.player.power.total if mine else x.get("power")
		return {"title": G.player.name if mine else str(names.get(h, "主城")), "line": "主城 %d 级%s%s" % [G.keep() if mine else int(x.get("keep", 1)), "" if force == null else " · 战力 %s" % UI.num(force), "" if clan == null or str(clan) == "" else " · %s" % clan]}
	if nodes.has(h):
		var x: Dictionary = nodes[h]
		return {"title": "%d 级%s" % [int(x.level), SITES[x.kind]], "line": "剩余 %s" % UI.num(x.left) + ("" if x.get("playerId") == null else " · %s采集中" % x.get("name", ""))}
	if camps.has(h):
		var foe: Dictionary = camps[h].get("enemy", G.cfg.map.guards[clampi(int(camps[h].level), 1, 8) - 1].enemy)
		return {"title": "%d 级%s" % [int(camps[h].level), G.find(G.cfg.war.camps, camps[h].kind).get("name", "野怪")], "line": "战力 %s · 体力 -%d" % [UI.num(foe.get("power", 0)), int(G.cfg.war.campStamina)]}
	if builds.has(h):
		return {"title": G.find(G.cfg.war.structures, builds[h].kind).name, "line": str(builds[h].get("allianceName", "敌盟" if builds[h].get("foe", true) else "我盟"))}
	if holds.has(h):
		return {"title": holds[h].name, "line": "%s · %d级" % [holds[h].ownerName, int(holds[h].level)]}
	return {"title": G.find(G.cfg.map.terrain, t.terrain).get("name", "空地"), "line": ""}

const SITES := {"food": "农田", "wood": "林场", "stone": "石矿", "iron": "铁矿", "coin": "钱庄"}

## 每项 [图, 字, 行动, 主次, 可用]，与 UI.acts 同一写法。
func _acts(h: Vector2i) -> Array:
	var here := {"q": h.x, "r": h.y}
	var rel := _rel(h)
	var more := ["info", "详情", _tile_panel]
	if tile(h).get("cityId") != null:
		var st: Dictionary = cities.get(h, {})
		if st.get("allianceId") != null and st.allianceId == G.player.allianceId:
			return [more, ["garrison", "驻守", func(): _march(here, "garrison"), true]]
		return [more, ["attack", "攻城", _tile_panel, true], ["scout", "侦察", func(): _march(here, "scout")]]
	if homes.get(h) != null:
		var id: String = homes[h]
		if rel == "mine":
			return [["gohome", "进城", func(): main.go("city"), true], more] + _tools(here)
		var who := ["info", "名片", func(): main.panels.card.open(id) if main.panels.get("card") != null else _tile_panel()]
		if rel == "ally":
			return [who, ["garrison", "协防", func(): _march(here, "garrison"), true], ["info", "详情", _tile_panel]]
		return [who, ["attack", "攻城", _tile_panel, true], ["scout", "侦察", func(): _march(here, "scout")]]
	if nodes.has(h):
		var x: Dictionary = nodes[h]
		var who = x.get("playerId")
		if who == null:
			return [more, ["gather", "采集", func(): _march(here, "gather"), true]]
		var card := ["alliance", "名片", func(): main.panels.card.open(who) if main.panels.get("card") != null else _tile_panel()]
		if who == G.player.id:
			return [more, ["abandon", "召回", func():
				for m in marches.values():
					if m.playerId == who and m.status == "working" and int(m.to.q) == h.x and int(m.to.r) == h.y:
						var d = await G.req("march.recall", {"marchId": m.id})
						if d != null:
							_on_push("march.update", d.march)
							_drop_menu(), true]]
		if x.get("ally", false):
			return [more, card]
		return [more, ["attack", "抢占", func(): _march(here, "gather"), true], ["scout", "侦察", func(): _march(here, "scout")], card]
	if camps.has(h):
		return [more, ["attack", "攻击", func(): _march(here, "raid"), true]]
	if builds.has(h) or holds.has(h):
		return [["info", "详情", _tile_panel, true]]
	var out := []
	if tile(h).terrain in ["mountain", "river"]:
		return out
	out.append(["raise", "筑城", func(): estate.raise(here)])
	if main.panels.bag.fits(self, h):
		out.append(["move", "迁城", func(): main.panels.bag.preview("move_any", here), true])
	else:
		out.append(["move", "迁城", func(): estate.move(here), true])
	if _officer():
		out.append(["build", "工事", func(): _raise(here)])
	return out

## 环形按钮：上方名牌，下方一圈去处；随地图一起移动。
func _menu(h: Vector2i) -> void:
	if is_instance_valid(_round):
		_round.queue_free()
	selected = h
	land.queue_redraw()
	_round_at = h
	var here := {"q": h.x, "r": h.y}
	var x := _brief(h)
	var list := _acts(h)
	if homes.get(h) != G.player.id:
		list += _tools(here)
	if list.size() > 6:
		var rest := list.slice(5)
		list = list.slice(0, 5)
		list.append(["more", "更多", func(): UI.sheet(x.title, func(b): UI.acts(b, rest, {"more": true}), 0.3)])
	var ring := Control.new()
	ring.mouse_filter = MOUSE_FILTER_IGNORE
	_round = ring
	add_child(ring)
	move_child(ring, _back.get_index())
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UI.skin("slab_hot", 16))
	p.mouse_filter = MOUSE_FILTER_IGNORE
	ring.add_child(p)
	var v := UI.col(p, 0)
	for l in [UI.title(x.title, 36, Color("f3dfae")), UI.label(x.line, 27, UI.TEXT) if x.line != "" else null, UI.label("%s · %s州" % [G.xy(h.x, h.y), _region(int(tile(h).region)).name], 24, UI.DIM)]:
		if l != null:
			UI.center(l)
			v.add_child(l)
	p.reset_size()
	var tall: bool = homes.get(h) != null or tile(h).cityId != null
	p.position = Vector2(-p.size.x / 2, -p.size.y - (150 if tall else 96))
	var n := list.size()
	var gap := minf(deg_to_rad(44), PI * 1.15 / maxf(n - 1, 1))
	for i in n:
		var a: Array = list[i]
		var b := Hud.medal(a[0], a[1], func():
			if a.size() > 4 and not a[4]:
				return
			await a[2].call(), null, a.size() > 3 and a[3])
		b.add_to_group("g_" + str(UI.GUIDE.get(a[1], a[0])))
		ring.add_child(b)
		var to := Vector2.from_angle(PI / 2 + (n - 1) * gap / 2 - i * gap) * Vector2(232, 214) - Vector2(61, 54)
		b.position = to * 0.4 - Vector2(36, 32)
		b.modulate.a = 0
		var tw := b.create_tween().set_parallel()
		tw.tween_property(b, "position", to, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(i * 0.02)
		tw.tween_property(b, "modulate:a", 1.0, 0.12).set_delay(i * 0.02)
	_follow()
	# 离屏边太近时把镜头挪开，名牌与按钮都要看得全
	var i: Vector2 = main.insets()
	var o := _screen(pos(h.x, h.y))
	var ok := o.clamp(Vector2(330, i.x + p.size.y + 260), Vector2(size.x - 330, size.y - i.y - 330))
	if ok != o:
		create_tween().tween_method(func(c: Vector2): cam = c, cam, cam + (o - ok) / zoom, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
