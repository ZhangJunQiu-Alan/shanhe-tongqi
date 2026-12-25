class_name Aura extends Node
## 主城的护城之象与迁城、急行、回营、增产诸演出。
## 皆出一图一着色（art/fx/aura.png、aura.gdshader），护罩随着色器自动，只在增减时重排；无事不重画。

const S := 74.0
const GOLD := Color("ffdf9a")
const EVE := 3600.0 ## 余时不足此数（秒）便渐渐淡去
const PICS := {"ward": Rect2(6, 402, 116, 360), "trek": Rect2(145, 262, 413, 308), "dust": Rect2(670, 262, 260, 228), "c1": Rect2(134, 677, 288, 77), "c4": Rect2(446, 560, 268, 202), "c2": Rect2(746, 569, 268, 193)}
enum {PLAIN, NEAR, FAR, MOTES, RIPPLE, WAVE, GUST, HAZE}
const SPOTS := [Vector2(-0.8, -0.3), Vector2(0.8, -0.3), Vector2(-0.93, 0.19), Vector2(0.93, 0.19)] ## 四面旌旗所立之处
static var _sheet: Texture2D
static var _look: ShaderMaterial
var world
var shields := {} ## 格 → {until, born, gone, hit}
var acts := []
var _low: Node2D ## 地貌之下：穹顶远半
var _high: Node2D ## 城池之上：穹顶近半、旌旗、流金
var _stage: Node2D ## 兵马之下：一时的演出
var _veil: Control ## 兵马之上：自家迁城的烟岚
var _hid := {}
var _left := {}
var _came := {}
var _fast := {} ## 急行中的队伍
var _trip := {}
var _seen := []
var _next := 0
var _farms := []
var _busy := false

static func look() -> ShaderMaterial:
	if _look == null:
		_sheet = UI.tex("res://art/fx/aura.png")
		_look = UI.shader("aura")
		_look.set_shader_parameter("grain", CutIn.grain())
		var r: Rect2 = PICS.ward
		_look.set_shader_parameter("flag", Vector4(r.position.x, r.position.y, r.size.x, r.size.y) / Vector4(1024, 768, 1024, 768))
	return _look

# ── 画法 ──

## 着色所成之象：how 为画法，step 为 0 至 63 的相位或进度。
static func _glyph(on: CanvasItem, box: Rect2, how: int, step: int, tone: Color) -> void:
	on.draw_texture_rect_region(_sheet, box, Rect2((step + 0.02) * 1024, (how + 0.02) * 768, 0.96 * 1024, 0.96 * 768), tone, false, false)

## 图中之物：o 为脚下正中，high 只露上半几成（自地里升起）。
static func _pic(on: CanvasItem, id: String, o: Vector2, wide: float, tone := Color.WHITE, flip := false, high := 1.0, how := PLAIN, step := 0) -> void:
	var r: Rect2 = PICS[id]
	var h := wide * r.size.y / r.size.x * high
	on.draw_texture_rect_region(_sheet, Rect2(o - Vector2(wide / 2, h), Vector2(-wide if flip else wide, h)), Rect2(r.position + Vector2(step * 1024, how * 768), r.size * Vector2(1, high)), tone, false, false)

## 护城之象。on 须以 Aura.look() 为材质；o 为城脚中心，color.a 为强弱（1 为常，近尽则减，受撞可过 1）。
## part 取 1 近半、2 远半、3 两者。now 留给不便用着色器计时者，眼下不用。
static func draw_shield(on: CanvasItem, o: Vector2, zoom: float, _now: float, color: Color, part := 3, reach := 1.62, rise := 1.0) -> void:
	look()
	var r := S * reach * zoom
	var c := o + Vector2(0, 10) * zoom
	var seed_ := int(absf(o.x * 0.37 + o.y * 0.11)) % 61
	var box := Rect2(c - Vector2(1.12 * r, 1.2 * r), Vector2(2.24 * r, 1.863 * r))
	var cloth := Color(Color.WHITE.lerp(color, 0.12), minf(color.a * 1.2, 1.0))
	for k in [2, 1]:
		if part & k == 0:
			continue
		_glyph(on, box, FAR if k == 2 else NEAR, seed_, color)
		for i in ([0, 1] if k == 2 else [2, 3]):
			var up := clampf(rise * 1.6 - i * 0.2, 0, 1)
			if up > 0:
				_pic(on, "ward", c + SPOTS[i] * r, r * 0.34, cloth, i % 2 == 1, up, WAVE, (seed_ + i * 5) % 64)

# ── 接线 ──

func _ready() -> void:
	for x in [["_low", 1], ["_high", 3], ["_stage", 4], ["_veil", 7]]:
		# 前三层随舆图平移缩放，须用 Node2D：Control 挪出屏外便整件不画
		var c: CanvasItem = Node2D.new() if x[0] != "_veil" else Control.new()
		if c is Control:
			UI.cover(c)
		c.material = look()
		world.add_child(c)
		world.move_child(c, x[1])
		set(x[0], c)
	_low.draw.connect(_paint.bind(_low, 2))
	_high.draw.connect(_paint.bind(_high, 1))
	_stage.draw.connect(_act)
	_veil.draw.connect(_journey)
	_veil.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and _trip.size():
			_trip.rush = true)
	G.player_changed.connect(_tend)
	_tend()

func hides(h: Vector2i) -> bool:
	return _hid.has(h)

## 一屏地块到手：初次得知的护罩径直立着，不演。
func sync(tiles: Array) -> void:
	for t in tiles:
		_note(Vector2i(int(t.q), int(t.r)), float(t.get("shield", 0)) if t.get("home") != null else 0.0, false)

## 地图推送，须在改动 homes 之前告知。
func hear(d: Dictionary) -> void:
	var h := Vector2i(int(d.q), int(d.r))
	if d.has("home") and world.homes.get(h) != d.home:
		if world.homes.get(h) != null:
			_left[world.homes[h]] = h
		if d.home != null and not world.arriving:
			_came[d.home] = h
			_hid[h] = true
		_match.call_deferred()
	if d.has("shield"):
		_note(h, float(d.shield), true)
	elif d.has("home") and d.home == null:
		_note(h, 0.0, true)

## 一去一来合为一次迁城。
func _match() -> void:
	for id in _left:
		if _came.has(id):
			_go(_left[id], _came[id], id == G.player.id)
		else:
			_begin("leave", _left[id], {"mine": id == G.player.id, "id": id})
	for id in _came:
		if _left.has(id):
			continue
		# 去来两讯偶尔不在同一帧到
		var gone := acts.filter(func(a): return a.get("id") == id and a.kind == "leave")
		if gone.size():
			acts.erase(gone[0])
			_go(gone[0].h, _came[id], id == G.player.id)
		else:
			_begin("land", _came[id], {"mine": id == G.player.id})
	_left.clear()
	_came.clear()

func march(was: Dictionary, m: Dictionary) -> void:
	if was.is_empty():
		return
	var now := G.now()
	if m.status == "done":
		_fast.erase(m.id)
		# 路上忽然没了踪影，便是即刻回营
		if was.status in ["stationed", "working", "waiting"] or now < was.end - 1500:
			_begin("vanish", Vector2i(int(was.to.q), int(was.to.r)), {"o": _spot(was), "dir": (_spot(was) - _spot(was, -0.05)).normalized(), "loud": m.playerId == G.player.id})
	elif was.status == m.status and m.status in ["outbound", "returning"] and m.end < was.end - 1000 and not _fast.has(m.id):
		_fast[m.id] = Time.get_ticks_msec()
		if _shown(_spot(m)):
			Sfx.play("haste", 0.04, -3.0)
		_wake()
	elif was.status == "outbound" and m.status == "returning":
		_fast.erase(m.id)
		var h := Vector2i(int(was.to.q), int(was.to.r))
		if was.action == "siege" and now >= was.end - 1500 and guarded(h):
			strike(h, (_spot(was, -0.05) - _at(h)).normalized())

func guarded(h: Vector2i) -> bool:
	return shields.has(h) and shields[h].gone < 0 and shields[h].until > G.now()

func _note(h: Vector2i, until: float, live: bool) -> void:
	var s: Dictionary = shields.get(h, {})
	var t := Time.get_ticks_msec()
	if until > G.now():
		if s.is_empty() or s.gone >= 0:
			shields[h] = {"until": until, "born": t if live else -9999, "gone": -1, "hit": -9999}
			if live and _shown(_at(h)) and not hides(h):
				Sfx.play("ward_up", 0.03)
			_wake()
		elif s.until != until:
			s.until = until
			_wake()
	elif s.size() and s.gone < 0:
		_drop(h, s)

func _drop(h: Vector2i, s: Dictionary) -> void:
	s.gone = Time.get_ticks_msec()
	if _shown(_at(h)) and not hides(h):
		Sfx.play("ward_down", 0.03, -3.0)
	_wake()

## 敌军撞在护罩上：来向处金纹荡开，云气翻卷，兵锋退去。
func strike(h: Vector2i, from: Vector2) -> void:
	if shields.has(h):
		shields[h].hit = Time.get_ticks_msec()
	_begin("strike", h, {"dir": from})

## 迁城：起营、云路、落地。自家的镜头随行，点按可略过；他人的只在两头各演一段。
static func leap(world_: Node, from: Vector2i, to: Vector2i, mine := true) -> void:
	world_.aura._go(from, to, mine)

func _go(from: Vector2i, to: Vector2i, mine: bool) -> void:
	_hid[to] = true
	if not mine:
		var d := (_at(to) - _at(from)).normalized()
		_begin("leave", from, {"mine": false, "dir": d})
		_begin("land", to, {"mine": false}, 1100)
		return
	UI.close_all()
	world.selected = Vector2i(-999, 0)
	_begin("leave", from, {"mine": true})
	_trip = {"from": _at(from), "to": _at(to), "cell": to, "t": 0.0, "rush": false, "down": false, "cam": world.cam, "zoom": world.zoom}
	_veil.mouse_filter = Control.MOUSE_FILTER_STOP
	Sfx.play("trek", 0.02)
	_wake()

# ── 时序 ──

func _at(h: Vector2i) -> Vector2:
	return world.pos(h.x, h.y)

func _shown(o: Vector2) -> bool:
	return Rect2(Vector2.ZERO, world.size).grow(160).has_point(world._screen(o))

## 队伍此刻所在；shift 可往前后挪几成路。
func _spot(m: Dictionary, shift := 0.0) -> Vector2:
	var pts: Array = m.get("path", []).map(func(p): return world.pos(p[0], p[1]))
	if m.status in ["stationed", "working"]:
		return world.pos(m.to.q, m.to.r)
	if pts.size() < 2:
		pts = [world.pos(m.from.q, m.from.r), world.pos(m.to.q, m.to.r)]
	if m.status == "waiting":
		return pts[0]
	var full := 0.0
	for i in range(1, pts.size()):
		full += pts[i].distance_to(pts[i - 1])
	var gone := clampf((G.now() - m.start) / maxf(m.end - m.start, 1) + shift, 0, 1) * full
	for i in range(1, pts.size()):
		var gap: float = pts[i].distance_to(pts[i - 1])
		if gone <= gap:
			return pts[i - 1].lerp(pts[i], gone / maxf(gap, 1))
		gone -= gap
	return pts[-1]

func _begin(kind: String, h: Vector2i, more := {}, wait := 0) -> void:
	var a := {"kind": kind, "h": h, "o": _at(h), "at": Time.get_ticks_msec() + wait, "said": false, "last": {"leave": 1300, "land": 1900, "strike": 1100, "vanish": 1300}[kind]}
	a.merge(more, true)
	acts.append(a)
	_wake()

func _wake() -> void:
	_busy = true
	_next = 0

func _tend() -> void:
	var on: bool = float(G.player.get("buffs", {}).get("yield", 0)) > G.now()
	var list := []
	if on:
		for l in G.player.get("lands", []):
			if int(world.tile(Vector2i(int(l.q), int(l.r))).get("level", 0)) > 0:
				list.append(Vector2i(int(l.q), int(l.r)))
	if list == _farms:
		return
	if _farms.is_empty() and _seen.size():
		Sfx.play("yield", 0.02, -4.0)
	_farms = list
	_wake()

func _process(d: float) -> void:
	if _trip.size():
		_ride(d)
	var look_ := [world.cam, world.zoom, world.size]
	if look_ != _seen:
		_seen = look_
		for c in [_low, _high, _stage]:
			c.scale = Vector2.ONE * world.zoom
			c.position = world.size / 2 - world.cam * world.zoom
	var t := Time.get_ticks_msec()
	# 半秒一查：到期的收起，将尽的淡一分
	var due := t >= _next
	if due:
		_next = t + 500
		for h in shields.keys():
			var s: Dictionary = shields[h]
			if s.gone < 0 and s.until <= G.now():
				_drop(h, s)
			elif s.gone >= 0 and t - s.gone > 1000:
				shields.erase(h)
		if _farms.size() and float(G.player.get("buffs", {}).get("yield", 0)) <= G.now():
			_tend()
	var live := false
	var fading := false
	for s in shields.values():
		live = live or t - s.born < 1100 or t - s.hit < 700 or s.gone >= 0
		fading = fading or s.until - G.now() < G.ms(EVE)
	if live or _busy or (due and fading):
		_low.queue_redraw()
		_high.queue_redraw()
	for a in acts.duplicate():
		if t > a.at + a.last:
			acts.erase(a)
		elif t >= a.at and not a.said:
			_enter(a)
		if a.kind == "land" and t > a.at + 620 and _hid.has(a.h):
			_hid.erase(a.h)
			if shields.has(a.h):
				shields[a.h].born = t
			world.land.queue_redraw()
	for id in _fast.keys():
		if not world.marches.has(id):
			_fast.erase(id)
	var play := acts.size() > 0 or _fast.size() > 0
	if play or _busy or _stage.has_meta("on"):
		_stage.queue_redraw()
	if play:
		_stage.set_meta("on", true)
	else:
		_stage.remove_meta("on")
	if _trip.size() or _busy:
		_veil.queue_redraw()
	_busy = live

func _enter(a: Dictionary) -> void:
	a.said = true
	if not _shown(a.o):
		return
	match a.kind:
		"leave":
			if not a.mine:
				Sfx.play("trek", 0.03, -7.0)
		"land":
			Sfx.play("settle", 0.03, 0.0 if a.mine else -7.0)
			if a.mine:
				Sfx.buzz(40)
		"strike":
			Sfx.play("ward_hit", 0.03, -2.0)
			if a.h == Vector2i(int(G.player.home.q), int(G.player.home.r)):
				Sfx.buzz(50)
		"vanish":
			Sfx.play("recall", 0.02, -3.0 if a.loud else -9.0)

const AWAY := 0.7 ## 起营之后上路
const DOWN := 1.75 ## 抵达
const HOP := 820.0
func _ride(d: float) -> void:
	var p := _trip
	p.t += d
	var far: bool = p.from.distance_to(p.to) > HOP * 2.4
	var way: Vector2 = (p.to - p.from).normalized()
	if p.rush:
		p.t = maxf(p.t, DOWN)
	if p.t < AWAY:
		if p.cam.distance_to(p.from) > 1500:
			world.cam = p.from
		else:
			world.cam = p.cam.lerp(p.from, smoothstep(0.0, 0.3, p.t))
		world.zoom = lerpf(p.zoom, 1.0, smoothstep(0.0, 0.4, p.t))
	else:
		var k := clampf((p.t - AWAY) / (DOWN - AWAY), 0, 1)
		world.zoom = 1.0 - 0.2 * sin(k * PI)
		if far:
			world.cam = p.from + way * HOP * pow(k * 2, 2) if k < 0.5 else p.to - way * HOP * pow(2 - k * 2, 2)
		else:
			world.cam = p.from.lerp(p.to, smoothstep(0.0, 1.0, k))
	p.far = far
	if not p.down and p.t > DOWN - 0.12:
		p.down = true
		acts = acts.filter(func(a): return a.kind != "leave" or not a.mine)
		_begin("land", p.cell, {"mine": true})
	if p.t > DOWN + 0.45 or p.rush:
		world.cam = p.to
		world.zoom = 1.0
		_trip = {}
		_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_busy = true

# ── 描绘（_low、_high、_stage 用舆图坐标，_veil 用屏上坐标）──

func _paint(on: Node2D, part: int) -> void:
	var t := Time.get_ticks_msec()
	if part == 1:
		for i in _farms.size():
			var o := _at(_farms[i])
			_glyph(on, Rect2(o - Vector2(S * 0.8, S * 1.0), Vector2(S, S) * 1.6), MOTES, (_farms[i].x * 7 + _farms[i].y * 13) & 63, Color(1, 1, 1, 0.9))
	var list := shields.keys().filter(func(h): return not _hid.has(h))
	list.sort_custom(func(a, b): return a.y < b.y)
	for h in list:
		var s: Dictionary = shields[h]
		var full := clampf((t - s.born) / 1000.0, 0, 1)
		var force := lerpf(0.4, 1.0, clampf((s.until - G.now()) / maxf(G.ms(EVE), 1), 0, 1))
		var rise := 1.0
		if s.gone >= 0:
			rise = 1 - clampf((t - s.gone) / 900.0, 0, 1)
			force *= rise
		else:
			rise = 1 - pow(1 - full, 3)
			force *= smoothstep(0.0, 1.0, full)
		force += 0.7 * maxf(0, 1 - (t - s.hit) / 650.0)
		var mine: bool = world.homes.get(h) == G.player.id
		draw_shield(on, _at(h), 1.0, t, Color(world.REL.get(world._rel(h), GOLD).lightened(0.25), force), part, 1.62 if mine else 1.32, rise)

func _city(on: CanvasItem, a: Dictionary, high: float, fade: float) -> void:
	var img: Texture2D = world._pic("home%d" % (clampi(ceili(G.keep() / 5.0), 1, 4) if a.mine else 2))
	var w := S * (2.7 if a.mine else 2.1)
	var s := Vector2(w, w * img.get_height() / img.get_width())
	# 脚跟不动，自地里长起
	on.draw_texture_rect(img, Rect2(a.o + Vector2(-s.x / 2, s.y * (0.28 - high)), Vector2(s.x, s.y * high)), false, Color(1, 1, 1, fade))

func _act() -> void:
	var t := Time.get_ticks_msec()
	for a in acts:
		var k: float = (t - a.at) / float(a.last)
		if k < 0 or k > 1 or not _shown(a.o):
			continue
		var o: Vector2 = a.o
		match a.kind:
			"leave": _leave(a, o, k)
			"land": _land(a, o, k)
			"strike": _strike(a, o, k)
			"vanish": _vanish(o, a.dir, k)
	for id in _fast:
		var m: Dictionary = world.marches.get(id, {})
		if m.is_empty() or not m.status in ["outbound", "returning"]:
			continue
		var p := _spot(m)
		if _shown(p):
			_dash(m, p, (p - _spot(m, -0.03)).normalized(), t, clampf((t - _fast[id]) / 500.0, 0, 1))

static func _bell(k: float, a: float, b: float, c: float, d: float) -> float:
	return smoothstep(a, b, k) * (1 - smoothstep(c, d, k))

## 云自四面卷来，裹城而起。
func _leave(a: Dictionary, o: Vector2, k: float) -> void:
	var big := 1.0 if a.mine else 0.78
	_ring_of_clouds(o, k, big, true)
	_city(_stage, a, 1.0 - 0.3 * smoothstep(0.2, 0.62, k), 1 - smoothstep(0.32, 0.62, k))
	_ring_of_clouds(o, k, big, false)
	for i in 4:
		var s := i - 1.5
		_pic(_stage, "dust", o + Vector2(s * S * (0.5 + k * 0.7), 44 - absf(s) * 10) * big, S * (0.9 + k * 0.9) * big, Color(1, 1, 1, 0.75 * _bell(k, 0.05, 0.25, 0.45, 1.0)), i % 2 == 1)
	if a.has("dir") and k > 0.4:
		var g: float = (k - 0.4) / 0.6
		_trek(_stage, o + a.dir * S * (0.4 + g * 2.6) + Vector2(0, 30), S * 1.5, a.dir, _bell(g, 0.0, 0.2, 0.6, 1.0), g * 9)

func _ring_of_clouds(o: Vector2, k: float, big: float, back: bool) -> void:
	for i in 7:
		var a := i * TAU / 7 + k * 3.2
		if (sin(a) < 0) != back:
			continue
		var r := S * lerpf(2.5, 0.95, smoothstep(0.0, 0.45, k)) * big
		var p := o + Vector2(cos(a) * r, sin(a) * r * 0.5 + 44 - S * 1.5 * smoothstep(0.35, 1.0, k) * (0.6 + 0.12 * (i % 4)))
		_pic(_stage, ["c4", "c2", "c1"][i % 3], p, S * (1.25 + 0.5 * k) * big, Color(1, 1, 1, 0.94 * _bell(k, 0.0, 0.25, 0.6, 0.95)), i % 2 == 1)

## 尘起、城现、旗张。
func _land(a: Dictionary, o: Vector2, k: float) -> void:
	var big := 1.0 if a.mine else 0.78
	var up := clampf(k / 0.3, 0, 1)
	var hit := clampf(k / 0.5, 0, 1)
	_glyph(_stage, Rect2(o + Vector2(-S * 2.4, -S * 1.0) * big, Vector2(S * 4.8, S * 2.4) * big), RIPPLE, int(hit * 63), Color(1, 1, 1, 0.8))
	for i in 5:
		var s := i - 2.0
		_pic(_stage, "dust", o + Vector2(s * S * (0.2 + 0.62 * (1 - pow(1 - hit, 3))), -14 - 26 * hit) * big, S * (1.0 + hit * 0.8) * big, Color(1, 1, 1, 0.8 * _bell(k, 0.0, 0.08, 0.3, 0.75)), i % 2 == 0)
	if _hid.has(a.h) or k < 0.4:
		var c := 1.9
		var v := up - 1
		_city(_stage, a, maxf(0.05, 1 + (c + 1) * v * v * v + c * v * v), smoothstep(0.0, 0.35, up))
	for i in 4:
		var s := [-1.0, 1.0, -0.45, 0.5][i] as float
		_pic(_stage, "dust", o + Vector2(s * S * (0.7 + hit * 1.15), 62 - absf(s) * 16) * big, S * (0.9 + hit * 1.0) * big, Color(1, 1, 1, _bell(k, 0.0, 0.1, 0.28, 0.72)), s > 0)
	for s in [-1.0, 1.0]:
		var rise := smoothstep(0.26, 0.46, k)
		if rise > 0:
			_pic(_stage, "ward", o + Vector2(s * S * 1.42, 32) * big, S * 0.42 * big, Color(1, 1, 1, 1 - smoothstep(0.82, 1.0, k)), s > 0, rise, WAVE, 9 if s > 0 else 3)

func _strike(a: Dictionary, o: Vector2, k: float) -> void:
	var r: float = S * (1.62 if world.homes.get(a.h) == G.player.id else 1.32)
	var p: Vector2 = o + Vector2(0, -r * 0.18) + a.dir * Vector2(r * 0.86, r * 0.52)
	_glyph(_stage, Rect2(p - Vector2(r, r) * 0.95, Vector2(r, r) * 1.9), RIPPLE, int(minf(k * 1.1, 1) * 63), Color.WHITE)
	# 兵锋所及，云气倒卷而出
	for i in 5:
		var d: Vector2 = a.dir.rotated((i - 2) * 0.42)
		_pic(_stage, ["c1", "dust", "c4"][i % 3], p + d * Vector2(1, 0.6) * S * (0.15 + 1.1 * (1 - pow(1 - k, 2))) + Vector2(0, 26), S * (0.55 + 0.5 * k), Color(1, 1, 1, 0.9 * _bell(k, 0.0, 0.12, 0.35, 0.95)), d.x < 0)
	for i in 9:
		var d: Vector2 = a.dir.rotated((i - 4) * 0.3 + sin(i * 9.0) * 0.1)
		var at := p + d * S * (0.2 + 1.3 * k * (0.6 + 0.4 * absf(sin(i * 5.0))))
		_streak(at, d, S * 0.42 * (1 - k), 5, Color(GOLD, 1 - k))

## 烟起人散。
func _vanish(o: Vector2, d: Vector2, k: float) -> void:
	for i in 12:
		var a := i * 2.4
		var late := clampf(k * 1.25 - (i / 4) * 0.09, 0, 1) # 自前队卷到后队
		var out := S * (0.15 + 0.5 * (1 - pow(1 - late, 3)))
		_pic(_stage, "dust" if i % 4 else "c4", o - d * S * (i / 4) * 1.25 + Vector2(cos(a) * out, sin(a) * out * 0.45 + 40 - late * 34 * (1 + i % 3)), S * (0.7 + late * 0.7), Color(1, 1, 1, 0.92 * _bell(late, 0.0, 0.08, 0.3, 0.95)), i % 2 == 1)

func _streak(o: Vector2, d: Vector2, long: float, wide: float, tone: Color, on := _stage) -> void:
	on.draw_set_transform(o, d.angle())
	_glyph(on, Rect2(-long, -wide / 2, long, wide), GUST, 0, tone)
	on.draw_set_transform(Vector2.ZERO)

## 队伍后的风尘与云缕。
func _dash(m: Dictionary, p: Vector2, d: Vector2, t: int, k: float) -> void:
	var side := Vector2(-d.y, d.x * 0.6)
	# 尘随来路拐弯，不从弯处直飞出去
	var pts: Array = m.get("path", []).map(func(x): return world.pos(x[0], x[1]))
	var full := 0.0
	for i in range(1, pts.size()):
		full += pts[i].distance_to(pts[i - 1])
	full = maxf(full if pts.size() > 1 else world.pos(m.from.q, m.from.r).distance_to(world.pos(m.to.q, m.to.r)), 1)
	var gone := clampf((G.now() - m.start) / maxf(m.end - m.start, 1), 0, 1) * full
	# 队伍拖得长，风尘须越出队尾与两侧才看得见
	for i in 14:
		var life := fmod(t / 1100.0 + i / 14.0, 1.0)
		var lane := (1.0 if i % 2 else -1.0) * (22 + 34 * life + 12 * absf(sin(i * 7.3)))
		var back := S * (0.2 + life * 5.6)
		if back > gone:
			continue
		var o := _spot(m, -back / full)
		var e := (o - _spot(m, -(back + 12) / full)).normalized()
		_pic(_stage, "dust", o + Vector2(-e.y, e.x * 0.6) * lane + Vector2(0, 40 - life * 10), S * (0.7 + life * 0.8), Color(1, 1, 1, 0.85 * k * _bell(life, 0.0, 0.12, 0.5, 1.0)), d.x < 0)
	for i in 8:
		var life := fmod(t / 520.0 + i * 0.37, 1.0)
		var lane := (1.0 if i % 2 else -1.0) * (44 + (i / 2) * 11)
		_streak(p + d * S * (1.2 - life * 4.2) + side * lane + Vector2(0, -8), d, S * 2.0, 6, Color(1.0, 0.97, 0.86, 0.9 * k * sin(life * PI)))

func _trek(on: CanvasItem, o: Vector2, wide: float, d: Vector2, fade: float, beat: float) -> void:
	_pic(on, "trek", o + Vector2(0, -absf(sin(beat * 2.6)) * wide * 0.012), wide, Color(1, 1, 1, fade), d.x < 0)

func _journey() -> void:
	if _trip.is_empty():
		return
	var at: Vector2 = world.size
	var k := clampf((_trip.t - AWAY + 0.25) / (DOWN - AWAY + 0.45), 0, 1)
	if k <= 0:
		return
	var d: Vector2 = (_trip.to - _trip.from).normalized()
	var u := at.x / 1080.0
	# 天光一暗一明，云海自前路涌来
	var thick := _bell(k, 0.12, 0.42, 0.55, 0.92) * (1.0 if _trip.far else 0.55)
	_glyph(_veil, Rect2(Vector2(-20, -20), at + Vector2(40, 40)), HAZE, 0, Color(1, 1, 1, thick))
	var mid := at * Vector2(0.5, 0.47)
	for i in 14:
		var pace := 0.9 + (i % 4) * 0.35
		var lane := (fmod(i * 0.381, 1.0) - 0.5) * 1.25
		var run := (0.5 - k) * 2.6 * pace + (fmod(i * 0.618, 1.0) - 0.5) * 0.9
		var p := mid + d * run * at.x + Vector2(-d.y, d.x) * lane * at.y * (0.6 if absf(d.x) > 0.5 else 0.45) + Vector2(0, at.y * 0.08)
		if i == 9:
			_carriage(mid, d, k, u)
		_pic(_veil, ["c4", "c2", "c1"][i % 3], p, at.x * (0.42 + 0.14 * (i % 4)), Color(1, 1, 1, 0.92 * _bell(k, 0.08, 0.3, 0.68, 0.95)), d.x > 0)

func _carriage(mid: Vector2, d: Vector2, k: float, u: float) -> void:
	var fade := _bell(k, 0.05, 0.2, 0.78, 0.95)
	var p := mid + d * (k - 0.5) * 260 * u + Vector2(0, 120 * u)
	for i in 5:
		var life := fmod(k * 4.0 + i / 5.0, 1.0)
		_pic(_veil, "dust", p - Vector2(signf(d.x if d.x != 0 else 1.0) * (120 + life * 300), 4 - life * 20) * u, (150 + life * 170) * u, Color(1, 1, 1, fade * 0.8 * _bell(life, 0.0, 0.2, 0.5, 1.0)), i % 2 == 1)
	_trek(_veil, p, 460 * u, d, fade, k * 14)
