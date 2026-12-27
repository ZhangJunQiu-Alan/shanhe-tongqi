class_name Host extends Control
## 大地图上的兵马：行军、扎营、野战、攻城、驻守与作战任务。
## 全部画件同出一图（art/build_host.py），按远近排好装进一个 MultiMesh，一次绘制画完；字另画在上。
## 兵马每秒重排约三十次，镜头平移只改变换；图上没有动静便歇着。

const S := 74.0
const STEP := 8.0 ## 路径每隔多少取一点
const FOOT := 60.0 ## 步卒身高
const NEUTRAL := Color("5a6672") ## 守土乡勇与无主之城的衣色
const GROUND := -200000.0
const AIR := 200000.0
const PLAIN := 1
const GLOW := 2
const WAVE := 4
## 战车在图上所用之件：行、战、高
const ENGINES := {"cart": ["cart", "cart", 58.0], "ram": ["ram", "ram", 68.0], "catapult": ["cat0", "cat1", 74.0]}
const MARKS := {"scout": "斥", "siege": "攻", "garrison": "守", "gather": "采", "raid": "剿", "raze": "拔", "relieve": "援", "aid": "运", "hunt": "猎"}
const LAST := {"land": 6.5, "camp": 5.5, "hold": 11.0, "home": 13.0, "city": 14.5} ## 各类交锋演多久（秒）
var world
var fights := []
var count := 0 ## 上次所排画件数
var armies := 0
var cost := 0.0 ## 上次排布耗时（毫秒）
var _runs := {}
var _table := {}
var _men := {} ## 兵种 → 十二格：行军、厮杀各三向两步
var _mesh: MultiMesh
var _sheet: Texture2D
var _buf := PackedFloat32Array()
var _keys := PackedInt64Array()
var _text := []
var _next := 0
var _view := Rect2()
var _t := 0.0
var _busy := true
var _seen := []
var _pen: Control
var _said := 0.0
var _foot := FOOT
var _corps := {} ## 正在排布的这一军各兵种品阶：兵种 → 级数，空键为全军最高

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true
	material = UI.shader("host")
	_sheet = UI.tex("res://art/map/host.png")
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://host.json"))
	var wide := float(d.size[0])
	var high := float(d.size[1])
	for k in d:
		if k != "size":
			var x: Array = d[k]
			# 方位四数、落脚点占比、宽高比
			_table[k] = PackedFloat32Array([x[0] / wide, x[1] / high, x[2] / wide, x[3] / high, x[4] / x[2], x[5] / x[3], x[2] / x[3], x[3]])
	for t in ["spear", "shield", "bow", "horse"]:
		_men[t] = []
		for k in ["we", "ws", "wn", "fe", "fs", "fn"]:
			for i in 2:
				_men[t].append(_table["%s_%s%d" % [t, k, i]])
	_men.crossbow = _men.bow
	_men.horsebow = _men.horse
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN])
	a[Mesh.ARRAY_TEX_UV] = a[Mesh.ARRAY_VERTEX]
	a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var quad := ArrayMesh.new()
	quad.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	_mesh = MultiMesh.new()
	_mesh.use_colors = true
	_mesh.use_custom_data = true
	_mesh.mesh = quad
	draw.connect(_paint)
	_pen = Control.new()
	UI.cover(_pen)
	_pen.mouse_filter = MOUSE_FILTER_IGNORE
	_pen.draw.connect(_write)
	add_child(_pen)

func _process(_d: float) -> void:
	var live: bool = world.marches.size() > 0 or fights.size() > 0 or world._hurt or world.main.panels.guild.info.get("alliance", {}).get("orders", []).size() > 0
	if not live and not _busy:
		return
	var now := Time.get_ticks_msec()
	var look := [world.cam, world.zoom, size]
	var moved := look != _seen
	_seen = look
	if now >= _next or not live:
		var from := Time.get_ticks_usec()
		_build()
		cost = (Time.get_ticks_usec() - from) / 1000.0
		_next = now + maxi(30, int(cost * 6)) # 慢机上排得稀些，免得拖住整帧
		moved = true
	if moved:
		queue_redraw()
		_pen.queue_redraw()
	_busy = live

func _paint() -> void:
	if count == 0:
		return
	draw_set_transform(size / 2 - world.cam * world.zoom, 0, Vector2.ONE * world.zoom)
	draw_multimesh(_mesh, _sheet)

## 旗号与任务牌：画在兵马之上，字号随缩放取整，免得发虚。
func _write() -> void:
	var z: float = world.zoom
	var fs := int(23 * z)
	# 先描边后填字，同色同页才并得成一批
	for pass_ in 2:
		for x in _text:
			if x.size() > 3:
				continue
			var o: Vector2 = (x[0] - world.cam) * z + size / 2
			if pass_ == 0:
				_pen.draw_string_outline(UI.title_font, o, x[1], HORIZONTAL_ALIGNMENT_CENTER, 30 * z, fs, maxi(2, int(5 * z)), Color(0.08, 0.05, 0.03, 0.8))
			else:
				_pen.draw_string(UI.title_font, o, x[1], HORIZONTAL_ALIGNMENT_CENTER, 30 * z, fs, Color("fff1cf"))
	for x in _text:
		if x.size() > 3:
			world._plaque((x[0] - world.cam) * z + size / 2, x[1], x[2], _pen)

# ── 排布 ──

## 落一个画件：o 为落脚处，high 为高（按图中原高折算），z 为远近次序。
func _put(id: String, o: Vector2, high: float, tint: Color, flip := false, z := INF, mode := 0) -> void:
	_lay(_table[id], o, high, tint, flip, z, mode)

func _lay(p: PackedFloat32Array, o: Vector2, high: float, tint: Color, flip: bool, z: float, mode: int) -> void:
	var w := high * p[6]
	var x := o.x + (w * p[4] if flip else -w * p[4])
	var c := p[0]
	var d := p[1]
	var h := p[3]
	if mode:
		if mode & PLAIN: c = -c
		if mode & GLOW: d = -d
		if mode & WAVE: h = -h
	_keys.append((int(((o.y if z == INF else z) + 1000000.0) * 8.0) << 14) | _keys.size())
	_buf.append_array([-w if flip else w, 0.0, 0.0, x, 0.0, high, 0.0, o.y - high * p[5], tint.r, tint.g, tint.b, tint.a, c, d, p[2], h])

## 转着放的小件：箭、路标、枪火。以中心为轴。
func _spin(id: String, o: Vector2, wide: float, high: float, angle: float, tint: Color, z: float, mode := PLAIN) -> void:
	var p: PackedFloat32Array = _table[id]
	var u := Vector2.from_angle(angle) * wide
	var v := Vector2.from_angle(angle + PI / 2) * high
	var at := o - (u + v) / 2
	_keys.append((int((z + 1000000.0) * 8.0) << 14) | _keys.size())
	_buf.append_array([u.x, v.x, 0.0, at.x, u.y, v.y, 0.0, at.y, tint.r, tint.g, tint.b, tint.a, -p[0] if mode & PLAIN else p[0], -p[1] if mode & GLOW else p[1], p[2], p[3]])

func _build() -> void:
	_buf.clear()
	_keys.clear()
	_text.clear()
	_foot = FOOT * (1.4 if world.zoom < 0.74 else 1.0) # 远看人少，画大些
	_t = Time.get_ticks_msec() / 1000.0
	_view = Rect2(world.cam - size / 2 / world.zoom, size / world.zoom).grow(S * 2.4)
	var hidden := {}
	for f in fights.duplicate():
		var age: float = (_t - f.at) / f.last
		if age > 0.86 and f.then.size():
			for x in f.then:
				x.call()
			f.then.clear()
		if age > 1.35:
			fights.erase(f)
			world.land.queue_redraw()
			for id in f.ids:
				if _runs.has(id):
					_runs[id].shown = G.now() if world.marches.get(id, {}).get("status", "") == "returning" else 0.0
			continue
		for id in f.ids:
			hidden[id] = true
		if _view.has_point(f.o):
			if f.kind in ["land", "camp"]:
				_field(f, age)
			else:
				_siege(f, age)
	var list := []
	for m in world.marches.values():
		if m.status == "done" or hidden.has(m.id):
			continue
		if m.status in ["stationed", "working"] or m.status == "waiting" or m.get("hush", false):
			var h: Dictionary = m.from if m.status == "waiting" or m.get("hush", false) else m.to
			var o: Vector2 = world.pos(h.q, h.r)
			if _view.has_point(o):
				list.append([m, o])
		else:
			var r := _run(m)
			if r.box.intersects(_view):
				list.append([m, r])
	for id in _runs.keys():
		if not world.marches.has(id):
			_runs.erase(id)
	armies = list.size()
	# 同屏队伍越多，每队画得越省
	var room: float = clampf(16.0 / maxf(armies, 1), 0.34, 1.0)
	for x in list:
		_corps = _class(x[0])
		if x[1] is Vector2:
			_camp(x[0], x[1], room)
		else:
			_march(x[0], x[1], room)
	_corps = {}
	_orders()
	if world._hurt:
		for h in world.cities:
			var c: Dictionary = world.cities[h]
			if c.get("hp") != null and float(c.hp) < float(world._city(c.get("cityId", c.get("id", ""))).get("hp", 0)):
				var o: Vector2 = world.pos(h.x, h.y)
				if _view.has_point(o):
					_blaze(o + Vector2(34, -14), 44, 1.0, h.x)
					_smoke(o + Vector2(38, -40), 3, 0.5, h.y)
	# 由远及近
	_keys.sort()
	count = _keys.size()
	var out := PackedFloat32Array()
	for k in _keys:
		var i := (k & 16383) * 16
		out.append_array(_buf.slice(i, i + 16))
	if count > _mesh.instance_count:
		_mesh.instance_count = 0
		_mesh.instance_count = count + 128
	if _mesh.instance_count:
		_mesh.visible_instance_count = count
		out.resize(_mesh.instance_count * 16)
		_mesh.buffer = out

static func _roll(i: int, k := 0) -> float:
	return fposmod(sin(i * 127.1 + k * 311.7) * 43758.5453, 1.0)

## 朝向 → 右、右下、右上；向左者翻面。
static func _way(d: Vector2) -> int:
	return 1 if d.y > absf(d.x) * 0.42 else 2 if d.y < -absf(d.x) * 0.42 else 0

## nth 为队中次序，高阶之军按次序有人负背旗；不给则不负。
func _man(troop: String, kind: String, d: Vector2, frame: int, o: Vector2, tint: Color, lift := 0.0, nth := -1) -> void:
	if ENGINES.has(troop):
		# 车大，三人之位只走一辆
		if nth < 0 or nth % 3 == 1:
			var e: Array = ENGINES[troop]
			var on := kind == "f" and frame == 1
			_put(e[1] if on else e[0], o + Vector2(0, 6), e[2] * (1.25 if on and troop == "catapult" else 1.0) * _foot / FOOT, tint, d.x < 0)
		return
	var p: PackedFloat32Array = _men[troop][(6 if kind == "f" else 0) + _way(d) * 2 + frame]
	var c := int(_corps.get(troop, _corps.get("", 1)))
	if nth >= 0 and c >= 5:
		var id := Crest.back(troop, c, nth)
		if id != "":
			# 面朝外者旗在身后，背向者旗在身前
			_put(id, o - Vector2(signf(d.x) * _foot * 0.08, lift + _foot * (0.62 if troop in Crest.RIDERS else 0.36)), _foot * 0.8, tint, d.x < 0, o.y + (0.3 if _way(d) == 2 else -0.3))
	# 画件高矮不一，按同一比例折算，人马才一般大
	_lay(p, o - Vector2(0, lift), _foot * p[7] / 108.0, Color(tint, tint.a + Crest.mark(troop, c)), d.x < 0, o.y, 0)

static func _fallen(troop: String) -> String:
	return "wreck" if troop in Crest.ENGINES else Crest.kin(troop) + "_down"

func _flag(o: Vector2, tone: Color, mark: String, left := false, high := 124.0, z := INF) -> void:
	var rank := int(_corps.get("", 1))
	high *= Crest.flag_high(rank)
	_put(Crest.flag("banner", rank), o, high, tone.lightened(0.08), left, z, WAVE)
	if mark != "" and world.zoom > 0.5:
		var k := high / 124.0
		_text.append([o + Vector2((-38 if left else 6) * k, -84 * k), mark, tone])

## 一军各兵种的级数：自家照编队，旁人只知最高一级。
func _class(m: Dictionary) -> Dictionary:
	var out := {"": int(m.get("rank", 1))}
	var team: Dictionary = G.player.teams.get(m.get("teamId", ""), {}) if m.playerId == G.player.id else {}
	for i in team.get("arms", []).size():
		out[team.arms[i]] = Corps.level(team.mix[i])
	return out

func _tone(m: Dictionary) -> Color:
	return _hue(world.relation(m.playerId))

static func _hue(rel: String) -> Color:
	return {"mine": Color("d9962a"), "ally": Color("4a9450"), "enemy": Color("c5281c")}.get(rel, NEUTRAL)

func _mark(m: Dictionary) -> String:
	if m.playerId == G.player.id and m.action != "scout" and G.player.teams.has(m.teamId):
		return Lang.say(G.get_cfg("heroes", G.player.teams[m.teamId].heroIds[0]).name).left(1)
	return Lang.say(MARKS[m.action]).left(1)

func _arms(m: Dictionary) -> Array:
	if m.action == "scout":
		return ["horse"]
	var t: Array = m.get("troops", [])
	if t.is_empty() and m.playerId == G.player.id and G.player.teams.has(m.teamId):
		t = G.player.teams[m.teamId].arms
	return t if t.size() else ["spear", "shield", "bow"]

## 兵力档次 → 图上人数。
static func _heads(n: float) -> int:
	return 6 if n < 600 else 9 if n < 1500 else 12 if n < 3000 else 18 if n < 5000 else 24 if n < 9000 else 30

# ── 行军 ──

## 把转折点磨圆、匀取成点，此后按里程直接取位置。
func _run(m: Dictionary) -> Dictionary:
	var key := [m.start, m.end, m.status]
	var r: Dictionary = _runs.get(m.id, {})
	if r.get("key") == key:
		return r
	var raw := PackedVector2Array()
	for p in m.get("path", []):
		raw.append(world.pos(p[0], p[1]))
	if raw.size() < 2:
		raw = PackedVector2Array([world.pos(m.from.q, m.from.r), world.pos(m.to.q, m.to.r)])
	# 折角处以六成格距为半径走弧线
	var pts := PackedVector2Array([raw[0]])
	for i in range(1, raw.size() - 1):
		var a := raw[i].move_toward(raw[i - 1], minf(S * 1.1, raw[i].distance_to(raw[i - 1]) * 0.5))
		var b := raw[i].move_toward(raw[i + 1], minf(S * 1.1, raw[i].distance_to(raw[i + 1]) * 0.5))
		for k in 7:
			pts.append(a.lerp(raw[i], k / 6.0).lerp(raw[i].lerp(b, k / 6.0), k / 6.0))
	pts.append(raw[-1])
	var out := PackedVector2Array()
	var carry := 0.0
	var box := Rect2(pts[0], Vector2.ZERO)
	for i in range(1, pts.size()):
		var a := pts[i - 1]
		var gap := a.distance_to(pts[i])
		box = box.expand(pts[i])
		while carry < gap:
			out.append(a.lerp(pts[i], carry / gap))
			carry += STEP
		carry -= gap
	out.append(raw[-1])
	r = {"key": key, "pts": out, "far": (out.size() - 1) * STEP, "box": box.grow(S), "shown": 0.0}
	_runs[m.id] = r
	return r

func _march(m: Dictionary, r: Dictionary, room: float) -> void:
	var pts: PackedVector2Array = r.pts
	var last := pts.size() - 1
	var begin: float = maxf(m.start, r.shown) if r.shown < m.end else m.start
	var gone: float = clampf((G.now() - begin) / maxf(m.end - begin, 1), 0, 1) * r.far
	var tone := _tone(m)
	var arms := _arms(m)
	var z: float = world.zoom
	# 前路：流动的箭羽，看得见的才画
	var off := fmod(_t * 26.0, 44.0) + 40.0
	while gone + off < r.far:
		var i := int((gone + off) / STEP)
		if _view.has_point(pts[i]):
			var d := pts[mini(i + 1, last)] - pts[i]
			_spin("chev", pts[i], 24, 24, d.angle(), Color(tone.lightened(0.45), minf(0.85, off / 90.0)), GROUND + 10)
		off += 44.0
	var head := pts[mini(int(gone / STEP), last)]
	if not _view.grow(260).has_point(head):
		return
	var ahead := _dir(pts, int(gone / STEP), last)
	_spin("ring", head - ahead * 26, 116, 56, 0, Color(tone.lightened(0.25), 0.8), GROUND + 20)
	var mark := _mark(m)
	var left := ahead.x > 0 # 旗向后飘
	if z < 0.74 or room < 0.4:
		# 远看：一面大旗，前后数骑
		for i in 3:
			var s: float = gone - i * 52.0
			if s < -20:
				break
			var k := clampi(int(s / STEP), 0, last)
			var d := _dir(pts, k, last)
			var t: String = arms[i % arms.size()]
			_man(t, "w", d, int(_t * 4.0 + i * 0.5) % 2, pts[k] + Vector2((_roll(i) - 0.5) * 10, 10 + (i % 2) * 14), tone, absf(sin(_t * 9 + i)) * 2.5, i)
			_puff(pts[k] - d * 16, i, d, 0.7)
		_flag(head - ahead * 22 + Vector2(0, 6), tone, mark, left, 190 if z < 0.74 else 130)
		return
	if m.action == "scout":
		for i in 2:
			var k := clampi(int((gone - i * 58.0) / STEP), 0, last)
			var d := _dir(pts, k, last)
			_man("horse", "f" if int(_t * 5 + i) % 2 else "w", d, 1, pts[k] + Vector2(0, 8 + i * 12), tone, absf(sin(_t * 11 + i)) * 4)
			_puff(pts[k] - d * 24, i, d, 1.0)
		_flag(head - ahead * 30, tone, mark, left, 92)
		return
	var back := gone
	# 领军一骑当先，旗手随后
	_man("horse", "w", ahead, int(_t * 4.4) % 2, head + Vector2(0, 8), tone, absf(sin(_t * 13.8)) * 3)
	back -= 46.0
	var gear := []
	if m.action in ["siege", "raze"] and m.status == "outbound":
		gear = ["ram", "cat0"]
	elif m.status == "returning" and m.action in ["gather", "raid"] or m.status == "outbound" and m.action == "aid":
		gear = ["cart"]
	var n := maxi(3, int(_heads(float(m.get("size", 2400))) * room))
	var files := 2 if n < 9 else 3
	var row := 0
	var planted := false
	for b in arms.size():
		var troop: String = arms[b]
		var gap := 52.0 if troop in Crest.RIDERS else 56.0 if troop in Crest.ENGINES else 33.0
		for i in ceili(float(n) / arms.size() / files):
			if back < 0:
				break
			var k := mini(int(back / STEP), last)
			var d := _dir(pts, k, last)
			var side := Vector2(-d.y, d.x * 0.62) # 俯看，横列压扁
			var o := pts[k] + Vector2(0, 8)
			_put("dark", o + Vector2(0, 20), 40, Color(1, 1, 1, 0.42), false, GROUND + 30, PLAIN)
			var wide := 33.0 if troop in Crest.RIDERS else 25.0
			for j in files:
				var s := row * 7 + j
				var lag := (_roll(s) - 0.5) * 9.0
				var beat := _t * (3.6 if troop in Crest.RIDERS else 2.7) + _roll(s, 1) * 0.35 + row * 0.12
				_man(troop, "w", d, int(beat * 2) % 2, o + side * (j - (files - 1) / 2.0) * wide + d * lag, tone, absf(sin(beat * TAU)) * (2.6 if troop in Crest.RIDERS else 0.0 if troop in Crest.ENGINES else 1.6), 1 + 3 * row if troop in Crest.ENGINES and j == 0 else 0 if troop in Crest.ENGINES else s)
			if row % 2 == 0 or troop in Crest.RIDERS:
				_puff(o - d * 12, row, d, 1.0 if troop in Crest.RIDERS else 0.6)
			if not planted:
				planted = true
				_flag(o - side * wide * 0.5 + Vector2(0, -1), tone, mark, left)
			elif row == 4:
				_flag(o + side * wide * 0.5, tone, "", left, 84)
			row += 1
			back -= gap
		if gear.size() > b and back > -20:
			back -= 34
			var k := clampi(int(back / STEP), 0, last)
			var d := _dir(pts, k, last)
			_put(gear[b], pts[k] + Vector2(0, 12 - absf(sin(_t * 5 + b)) * 1.2), {"ram": 74, "cat0": 80, "cart": 62}[gear[b]], tone, d.x < 0)
			_puff(pts[k] - d * 20, b + 9, d, 0.9)
			back -= 78
	if not planted:
		_flag(head - ahead * 24, tone, mark, left)

func _dir(pts: PackedVector2Array, i: int, last: int) -> Vector2:
	var d := pts[clampi(i + 2, 0, last)] - pts[clampi(i - 3, 0, last)]
	return d.normalized() if d != Vector2.ZERO else Vector2.RIGHT

## 脚下扬尘：起于足下，向后散开。
func _puff(o: Vector2, i: int, d: Vector2, k: float) -> void:
	for j in 2:
		var life := fposmod(_t * 0.8 + j * 0.5 + i * 0.37, 1.0)
		var s := (26 + life * 50) * k
		_spin("puff", o - d * (10 + life * 34) + Vector2(sin(i * 9.1 + j) * 12, 4 - life * 12), s, s * 0.8, i * 2.1 + j + life * 0.5, Color(0.88, 0.78, 0.6, 1.15 * (1 - life) * minf(1, life * 6)), o.y + (6 if j else -9))

# ── 扎营、驻守、采集 ──

func _camp(m: Dictionary, o: Vector2, room: float) -> void:
	var tone := _tone(m)
	var arms := _arms(m)
	var mark := _mark(m)
	var far: bool = world.zoom < 0.74 or room < 0.4
	if m.status == "waiting" or m.get("hush", false):
		_muster(m, o + Vector2(150, 56), o, tone, arms, mark, far)
		var h := Vector2i(int(m.from.q), int(m.from.r))
		if world.homes.get(h) != null:
			_text.append([o + Vector2(0, 66), _name(h, "home"), tone, true])
		return
	if far:
		_put("tent", o + Vector2(38, 22), 52, tone)
		_man(arms[0], "w", Vector2.RIGHT, 0, o + Vector2(4, 30), tone)
		_flag(o + Vector2(-24, 24), tone, mark, false, 130)
		return
	if m.status == "stationed":
		_put("post", o + Vector2(62, 2), 104, tone)
		_put("tent", o + Vector2(-44, 4), 66, tone)
		_put("campfire", o + Vector2(2, 40), 52, tone)
		_glim(o + Vector2(2, 28), 56)
		for i in 2:
			# 两卒绕营巡哨
			var a := _t * 0.22 + i * PI + _roll(int(o.x)) * TAU
			var p := o + Vector2(cos(a) * 88, 16 + sin(a) * 44)
			_man(arms[i % arms.size()], "w", Vector2(-sin(a), cos(a) * 0.5), int(_t * 4 + i) % 2, p, tone, absf(sin(_t * 12 + i)), i)
		_put("sentry", o + Vector2(28, 30), FOOT, tone)
	elif m.action == "gather":
		_put("cart", o + Vector2(66, -8), 62, tone)
		for i in 3:
			var beat := fposmod(_t * 0.62 + i * 0.36, 1.0)
			var p := o + Vector2(-40 + i * 42, 22 + (i % 2) * 24)
			_put("hoe0" if beat < 0.55 else "hoe1", p, 62 if beat < 0.55 else 47, tone, i == 2)
			if beat > 0.55 and beat < 0.8:
				_put("puff", p + Vector2(-20 if i == 2 else 20, 2), 20, Color(0.62, 0.48, 0.3, (0.8 - beat) * 2.4), false, p.y + 1, PLAIN)
		var go := fposmod(_t * 0.07, 1.0)
		var out := go < 0.5
		_put("porter", o + Vector2(lerpf(-70, 60, go * 2 if out else 2 - go * 2), 70 - absf(sin(_t * 7)) * 1.5), 60, tone, not out)
	else:
		_put("b_drum", o + Vector2(82, -6), 76, tone)
		var beat := fposmod(_t * 0.55, 1.0)
		for i in 6:
			var p := o + Vector2(-44 + (i % 3) * 42 + (i / 3) * 10, 18 + (i / 3) * 34)
			_man(arms[(i / 3) % arms.size()], "f", Vector2.RIGHT, 1 if beat > 0.5 and beat < 0.8 else 0, p, tone, 0, i)
	_flag(o + Vector2(-84, 14), tone, mark)

## 待发之师：先立中军帐，兵马从城中陆续赶来，列队渐满；同来集结者越多，营盘越大。
func _muster(m: Dictionary, o: Vector2, gate: Vector2, tone: Color, arms: Array, mark: String, far: bool) -> void:
	var part := clampf((G.now() - m.start) / maxf(m.end - m.start, 1), 0, 1) if m.status == "waiting" else 0.3
	var mates := 1
	if m.get("rallyId") != null:
		mates = world.marches.values().filter(func(x): return x.get("rallyId") == m.rallyId and x.status == "waiting").size()
	_put("dark", o + Vector2(20, 70), 190, Color(1, 1, 1, 0.28), false, GROUND + 5, PLAIN)
	_put("tent_big", o + Vector2(0, -16), 108 if not far else 120, tone)
	_flag(o + Vector2(-70, -2), tone, mark, false, 130 if not far else 150)
	if far:
		_man(arms[0], "w", Vector2.RIGHT, 0, o + Vector2(20, 30), tone)
		return
	for i in mini(mates, 4):
		_put("tent", o + Vector2(88 + 44 * (i % 2), -34 + i * 28), 64, tone)
	_put("campfire", o + Vector2(-62, 44), 52, tone)
	_glim(o + Vector2(-62, 32), 56)
	_put("rack", o + Vector2(62, 4), 58, tone)
	if m.action == "siege":
		_put("cat0", o + Vector2(-122, 14), 74, tone)
	var full := _heads(float(m.get("size", 2400))) + (mates - 1) * 3
	var here := int(4 + (full - 4) * minf(1.0, part * 1.15))
	for i in here:
		var p := o + Vector2(-24 + (i % 6) * 29 + (i / 6) * 9, 42 + (i / 6) * 25)
		_man(arms[(i / 6) % arms.size()], "w", Vector2.RIGHT, 1, p, tone, maxf(0, sin(_t * 1.6 + i * 2.4) - 0.9) * 8, i)
	if here < full:
		for i in 3:
			var k := fposmod(_t * 0.16 + i * 0.33, 1.0)
			_man(arms[i % arms.size()], "w", o - gate, int(_t * 5 + i) % 2, gate.lerp(o + Vector2(-20, 44), k) + Vector2(0, 14), Color(tone, minf(1, minf(k, 1 - k) * 8)), absf(sin(_t * 14 + i)) * 2)

# ── 烟火 ──

func _glim(o: Vector2, r: float) -> void:
	_put("glow", o, r * (1.0 + 0.1 * sin(_t * 11 + o.x)), Color(1.0, 0.55, 0.2, 0.5), false, o.y + 30, PLAIN | GLOW)

func _blaze(o: Vector2, high: float, k: float, seed_: int) -> void:
	var lick := 0.88 + 0.12 * sin(_t * 10 + seed_ * 2.0) + 0.05 * sin(_t * 23 + seed_)
	_put("fire", o, high * lick * k, Color(1, 1, 1, minf(1, k * 1.5)), int(_t * 7 + seed_) % 2 == 0, o.y + 60, PLAIN)
	_put("glow", o - Vector2(0, high * 0.2), high * 1.7 * lick * k, Color(1, 0.45, 0.12, 0.55), false, o.y + 61, PLAIN | GLOW)

func _smoke(o: Vector2, n: int, k: float, seed_: int) -> void:
	for i in n:
		var life := fposmod(_t * 0.16 + float(i) / n + _roll(seed_), 1.0)
		var s := (44 + life * 96) * (0.6 + k * 0.5)
		var grey := 0.16 + life * 0.22
		_spin("puff", o + Vector2(life * 40 + sin(_t + i * 2.0) * 5, -life * 160 + 8), s, s, i * 1.9 + seed_ + life * 0.8, Color(grey, grey * 0.95, grey * 0.9, 1.35 * k * minf(1, life * 5) * (1 - life)), o.y + 70 + i)

## 一支箭：自 a 抛向 b，k 为行程。
func _dart(a: Vector2, b: Vector2, k: float, arc: float, fiery: bool) -> void:
	var p := a.lerp(b, k) - Vector2(0, sin(k * PI) * arc)
	var d := (b - a) - Vector2(0, cos(k * PI) * PI * arc)
	_spin("dart", p, 36, 6, d.angle(), Color(1.2, 1.2, 1.2, 1), AIR)
	if fiery:
		_put("glow", p + d.normalized() * 10, 26, Color(1, 0.6, 0.2, 1.3), false, AIR + 1, PLAIN | GLOW)

func _clang(o: Vector2, i: int) -> void:
	var k := fposmod(_t * 2.2 + _roll(i), 1.0)
	if k < 0.24 and _roll(int(_t * 2.2 + _roll(i)) + i * 31) < 0.55:
		_spin("spark", o - Vector2(0, 26), 34 * (0.5 + k * 3), 34, i * 1.7, Color(1, 0.86, 0.5, 1 - k * 3.6), AIR + 2, PLAIN | GLOW)

# ── 交锋 ──

## 服务器来报：同一格几路人马先后抵达，并作一场。
func clash(d: Dictionary) -> void:
	var h := Vector2i(int(d.q), int(d.r))
	var m: Dictionary = world.marches.get(d.marchId, {})
	var o: Vector2 = world.pos(h.x, h.y)
	if d.kind in ["land", "camp"]:
		# 紧挨着城池的野战让开几步，免得压住城楼
		for e in world.EDGE:
			var x: Vector2i = h + e
			if world.homes.get(x) != null or world.cities.has(x):
				o += (o - world.pos(x.x, x.y)).normalized() * 34
	var from := o + Vector2(-S, S * 0.6)
	if m.has("from"):
		var pts: PackedVector2Array = _run(m).pts
		from = pts[maxi(0, pts.size() - 18)]
	for f in fights:
		if f.h == h and _t - f.at < f.last * 0.3:
			if not d.marchId in f.ids:
				f.ids.append(d.marchId)
				f.size += float(m.get("size", 2400))
			f.win = f.win or d.win
			f.fell = f.fell or d.fell
			f.bouts += int(d.bouts)
			return
	_t = Time.get_ticks_msec() / 1000.0
	# 同来集结的各路一并算上：前队已破城，后队便不另有战报
	var ids := [d.marchId]
	var strong := float(m.get("size", 2400))
	if m.get("rallyId") != null:
		for x in world.marches.values():
			if x.get("rallyId") == m.rallyId and x.id != d.marchId:
				ids.append(x.id)
				strong += float(x.get("size", 2400))
	var foe: Color = NEUTRAL
	var owner_ = world.homes.get(h) if world.homes.get(h) != null else world.nodes.get(h, {}).get("playerId")
	if owner_ != null:
		foe = _hue(world.relation(owner_))
	elif world.cities.get(h, {}).get("allianceId") != null:
		foe = _hue("ally" if world.cities[h].allianceId == G.player.allianceId else "enemy")
	var mine := {"playerId": d.playerId}
	var dir := (o - from).normalized()
	if absf(dir.x) < 0.3: # 迎面对阵太窄，略斜些才看得清
		dir = Vector2(0.45 * (1 if dir.x >= 0 else -1), dir.y).normalized()
	fights.append({"h": h, "o": o, "at": _t, "last": LAST[d.kind] + minf(int(d.bouts), 6) * 0.35, "kind": d.kind, "win": d.win, "fell": d.fell, "bouts": int(d.bouts),
		"troops": d.troops if d.troops.size() else ["spear", "shield", "bow"], "foe": d.foe, "size": strong, "tone": _tone(mine), "other": foe if foe != _tone(mine) else NEUTRAL, "dir": dir,
		"corps": _class(m if m.has("playerId") else mine), "foes": {"": int(d.get("foeRank", 1))}, "ids": ids, "then": [], "mine": d.playerId == G.player.id, "beat": 0, "r": _spread(h, d.kind), "name": _name(h, d.kind)})
	world.land.queue_redraw()

func at_war(h: Vector2i) -> bool:
	return fights.any(func(f): return f.h == h and f.then.size() + int((_t - f.at) / f.last < 0.86) > 0)

## 此格正在交锋，则待分出胜负再办；否则即刻就办。
func after(h: Vector2i, act: Callable) -> void:
	for f in fights:
		if f.h == h and (_t - f.at) / f.last < 0.86:
			f.then.append(act)
			return
	act.call()

## 战报与大事不可抢在图上分出胜负之前：眼前刚开打的一场，尚余几秒。
func left(any: bool) -> float:
	var s := 0.0
	for f in fights:
		if _t - f.at < 2.0 and (any or f.mine) and _view.has_point(f.o):
			s = maxf(s, f.last * 0.88 - (_t - f.at))
	return s

## 城名压在兵马之上，免得被遮住。
func _name(h: Vector2i, kind: String) -> String:
	if kind == "city":
		return world._city(world.tile(h).cityId).name
	if kind == "home":
		return G.player.name if world.homes.get(h) == G.player.id else str(world.names[h]) if world.names.get(h) != null else "主城"
	return world.holds[h].name if world.holds.has(h) else G.find(G.cfg.war.structures, world.builds[h].kind).name if world.builds.has(h) else "营寨"

## 城寨占地：半宽、顶高、底深，与 world 的画法一致。
func _spread(h: Vector2i, kind: String) -> Vector3:
	var w := S * 1.7
	var tall := 0.9
	if kind == "home":
		w = S * (2.7 if world.homes.get(h) == G.player.id else 2.1)
	elif kind == "city":
		var c: Dictionary = world._city(world.tile(h).cityId)
		w = S * (2.7 if c.kind == "gate" else 2.5 + 0.42 * int(c.tier))
	return Vector3(w * 0.5, w * tall * 0.72, w * tall * 0.28)

func _sound(f: Dictionary, age: float, list: Array) -> void:
	# 每隔一阵一声，离镜头远的不响
	if _t < _said or not Rect2(world.cam - size / 2 / world.zoom, size / world.zoom).has_point(f.o) or UI.has_modal():
		return
	_said = _t + randf_range(0.22, 0.5)
	if age < 0.86:
		Sfx.play(list[randi() % list.size()], 0.1, -9.0)

func _cue(f: Dictionary, n: int, id: String, db := -4.0) -> void:
	if f.beat < n:
		f.beat = n
		if not UI.has_modal() and Rect2(world.cam - size / 2 / world.zoom, size / world.zoom).has_point(f.o):
			Sfx.play(id, 0.05, db)
			if f.mine and n > 1:
				Sfx.buzz(30)

## 野战：两军列阵、冲撞、混战，败者四散，胜者立旗。
func _field(f: Dictionary, age: float) -> void:
	var o: Vector2 = f.o + Vector2(0, 14)
	var u: Vector2 = f.dir * Vector2(1, 0.8)
	var v := Vector2(-f.dir.y, f.dir.x * 0.62)
	v *= 1.0 + 0.5 * absf(f.dir.x) # 左右对阵时队列竖排，拉开些免得相叠
	var n := clampi(_heads(f.size), 9, 18)
	var fade := clampf((1.35 - age) / 0.25, 0, 1)
	var far: bool = world.zoom < 0.74
	if far:
		n = 6
	_cue(f, 1, "charge_horse" if "horse" in f.troops or "horsebow" in f.troops else "charge_foot")
	if age > 0.2:
		_sound(f, age, f.troops.map(func(t): return "hit_" + Crest.kin(t)))
	_put("dark", o + Vector2(0, 50), 130, Color(1.6, 1.3, 1, 0.3 * minf(1, age * 5) * fade), false, GROUND + 6, PLAIN)
	for side in 2:
		var troops: Array = f.troops if side == 0 else f.foe
		if troops.is_empty():
			continue
		var tone: Color = f.tone if side == 0 else f.other
		_corps = f.corps if side == 0 else f.foes
		var way := u if side == 0 else -u
		var won: bool = f.win == (side == 0)
		for i in n:
			var troop: String = troops[(i * troops.size() / n) % troops.size()]
			var rank := i / 6
			if troop in Crest.ARCHERS:
				rank += 1
			var id := i + side * 40
			var slot := o + v * ((i % 6) - 2.5) * 28 + Vector2(_roll(id, 2) - 0.5, _roll(id, 3) - 0.5) * 11
			var stand := slot - way * (26 + rank * 44)
			var p := stand - way * 110 * (1 - smoothstep(0.0, 0.2, age)) * (1.0 if side == 0 else 0.35)
			var falls := (0.3 + 0.5 * _roll(id, 5)) if _roll(id, 4) < (0.24 if won else 0.62) else 9.0
			if age > falls:
				var k := clampf((age - falls) * 9, 0, 1)
				_put(_fallen(troop), stand + Vector2(0, 2), (38 if not troop in Crest.RIDERS else 50), Color(tone, k * fade), way.x < 0, stand.y - 12)
				continue
			if age < 0.2:
				_man(troop, "w", way, int(_t * 6 + _roll(id)) % 2, p, tone, absf(sin(_t * 17 + id)) * 2, i)
			elif age < 0.84:
				var beat := fposmod(_t * 1.25 + _roll(id, 6), 1.0)
				var hit := beat > 0.55 and beat < 0.85
				if not troop in Crest.ARCHERS:
					p += way * (9.0 if hit else 0.0) + way * 6 * sin(_t * 1.3 + id)
				elif beat > 0.6 and not far:
					_dart(p - Vector2(0, 26), slot + way * 40 - Vector2(0, 12), (beat - 0.6) / 0.4, 34, false)
				_man(troop, "f", way, 1 if hit else 0, p, tone, 0, i)
				if rank == 0:
					_clang(p + way * 18, id)
			elif won:
				# 振臂高呼
				_man(troop, "f" if int(_t * 2 + _roll(id)) % 2 else "w", way, 0, p + way * 16 * smoothstep(0.84, 1.0, age), Color(tone, fade), absf(sin(_t * 7 + id)) * 6, i)
			else:
				var run := (age - 0.84) * 230 * (0.8 + _roll(id) * 0.6)
				_man(troop, "w", -way, int(_t * 7 + _roll(id)) % 2, p - way * run + v * (_roll(id, 7) - 0.5) * run * 0.6, Color(tone, clampf((1.2 - age) * 4, 0, 1)), absf(sin(_t * 19 + id)) * 3)
		if age < 0.84 or won:
			_flag(o - way * 124 + v * 24, Color(tone, fade), "", way.x > 0, 92)
	if age > 0.14 and age < 1.1:
		for i in 10:
			var life := fposmod(_t * 0.5 + i / 10.0, 1.0)
			var s := 46 + life * 70
			var y := (_roll(i, 9) - 0.5) * 110
			_spin("puff", o + Vector2((_roll(i, 8) - 0.5) * 190, y - life * 22), s, s * 0.8, i * 2.3 + life * 0.5, Color(0.88, 0.78, 0.6, 1.2 * (1 - life) * minf(1, life * 5) * clampf((1.1 - age) * 4, 0, 1)), o.y + y)
	if age > 0.84:
		_cue(f, 2, ("cheer" if f.win else "rout") if f.mine else "stamp", -5.0)
		if f.win:
			_corps = f.corps
			_plant(o + Vector2(0, 4), f.tone, (age - 0.84) / 0.12, fade, 128)

## 插旗：旗杆自空中落下，砸起一圈尘土。
func _plant(o: Vector2, tone: Color, k: float, fade: float, high: float) -> void:
	var drop := pow(1 - clampf(k, 0, 1), 2) * 90
	_put(Crest.flag("banner", int(_corps.get("", 1))), o - Vector2(0, drop), high, Color(tone.lightened(0.08), clampf(k * 3, 0, 1) * fade), false, o.y + 40, WAVE)
	if k > 1 and k < 3.4:
		var s := 40 + (k - 1) * 46
		_put("dustring", o + Vector2(0, s * 0.18), s, Color(0.9, 0.78, 0.58, 0.8 * (3.4 - k) / 2.4), false, o.y - 1, PLAIN)

## 攻城：四面列阵，投石、箭雨、云梯、冲车齐上，城头起火；破城则旌旗易主，不破则收兵，败则溃走。
func _siege(f: Dictionary, age: float) -> void:
	_corps = f.corps
	var o: Vector2 = f.o
	var r: Vector3 = f.r
	var far: bool = world.zoom < 0.74
	var fade := clampf((1.35 - age) / 0.22, 0, 1)
	var heat := smoothstep(0.22, 0.7, age) * (1.0 if f.win else 0.55) * clampf((1.35 - age) / 0.3, 0, 1)
	var storm: bool = age > 0.2 and age < 0.84
	_cue(f, 1, "march", -3.0)
	if storm:
		_sound(f, age, ["loose", "hit_shield", "hit_spear", "burn", "hit_bow", "charge_foot"])
	var away: float = maxf(0, age - 0.86)
	_put("dark", o + Vector2(0, 40), r.x * 3.6, Color(1.4, 1.1, 0.9, 0.4 * minf(1, age * 4) * fade), false, GROUND + 6, PLAIN)
	if world.zoom > 0.5:
		_text.append([o + Vector2(0, 66), f.name, NEUTRAL if f.other == NEUTRAL else f.other, true])
	var come := (-f.dir as Vector2).angle()
	var groups := 6
	var each := clampi(roundi(_heads(f.size) * 1.6 / groups), 3, 8)
	if far:
		each = 3
	for g in groups:
		# 南面两阵，东西各一，北面两阵；自来路分头绕城合围
		var a: float = [1.15, 1.99, 0.08, 3.06, -0.95, -2.19][g]
		var k := smoothstep(0.0, 0.18, age - g * 0.008)
		var arc := come + angle_difference(come, a) * k
		var reach := Vector2(r.x + 74, r.z + 70 if sin(arc) > 0 else r.y + 34)
		var at := o + Vector2(cos(arc), sin(arc)) * reach * lerpf(1.35, 1.0, k)
		var look := (o + Vector2(0, -20) - at).normalized()
		var side := Vector2(-look.y, look.x * 0.62).normalized()
		if absf(side.x) < 0.5:
			side = Vector2(0.35 * signf(look.y + 0.01), 0.8)
		var troop: String = f.troops[g % f.troops.size()]
		if age > 0.86 and not f.win:
			look = -look
		for i in each:
			var id := g * 11 + i
			var rank := i / 4
			var p := at + side * ((i % 4) - 1.5) * 25 - (o - at).normalized() * rank * 27 + Vector2(_roll(id, 2) - 0.5, _roll(id, 3) - 0.5) * 6
			var falls := 0.32 + 0.5 * _roll(id, 5) if _roll(id, 4) < (0.2 if f.win else 0.5) else 9.0
			if age > falls:
				_put(_fallen(troop), p, 36 if not troop in Crest.RIDERS else 48, Color(f.tone, clampf((age - falls) * 9, 0, 1) * fade), look.x < 0, p.y - 12)
				continue
			if age < 0.2:
				_man(troop, "w", look if k > 0.9 else (at - o).orthogonal() * signf(angle_difference(come, a)), int(_t * 5 + _roll(id)) % 2, p, f.tone, absf(sin(_t * 14 + id)) * 2, id)
			elif storm:
				var beat := fposmod(_t * 0.95 + _roll(id, 6), 1.0)
				# 前排一阵阵冲到墙下又退回
				var rush := 0.0 if troop in Crest.ARCHERS else maxf(0, sin(_t * 0.9 + g * 1.7 + rank)) * 20
				_man(troop, "f", look, 1 if beat > 0.5 and beat < 0.8 else 0, p + (o - at).normalized() * rush, f.tone, 0, id)
			elif f.fell:
				# 城破：蜂拥而入，余者欢呼
				var rush := clampf(away * 3.2 - _roll(id) * 0.35, 0, 1)
				_man(troop, "f" if i % 3 == 0 else "w", look, int(_t * 6 + _roll(id)) % 2, p.lerp(o + Vector2(0, r.z * 0.6), rush * (0.75 if i % 2 else 0.0)), Color(f.tone, fade * (1 - rush if i % 2 else 1.0)), absf(sin(_t * 8 + id)) * 5)
			else:
				var pace := 120.0 if f.win else 260.0 * (0.7 + _roll(id) * 0.6)
				_man(troop, "w", look if not f.win else -look, int(_t * (4 if f.win else 7) + _roll(id)) % 2, p + (at - o).normalized() * away * pace, Color(f.tone, clampf((1.25 - age) * 4, 0, 1)), absf(sin(_t * 15 + id)) * 2)
		if age < 0.95:
			_puff(at + Vector2(0, 12), g, look, 1.1)
			_puff(at + side * 40 + Vector2(0, 12), g + 7, look, 0.9)
		if age < 0.9 or f.win:
			_flag(at + side * 34 - Vector2(0, 2), Color(f.tone, fade), "", look.x > 0, 88)
		# 弓手齐射，城上还射；半数是火箭
		if storm and not far:
			for i in 7:
				var beat := fposmod(_t * 0.7 + g * 0.31 + i * 0.04, 1.0)
				var spot := o + Vector2((_roll(g * 5 + i) - 0.5) * r.x * 1.3, -r.y * (0.15 + 0.5 * _roll(i, g)))
				if beat < 0.6 and g % 2 == 0:
					_dart(at + side * (i - 3) * 13 - Vector2(0, 30), spot, beat / 0.6, 74, i % 2 == 0)
				elif beat < 0.5 and age < 0.72:
					_dart(spot, at + side * (i - 3) * 16, beat / 0.5, 30, false)
	if age > 0.12:
		var set_ := smoothstep(0.12, 0.22, age)
		var stay := fade if f.fell else clampf((1.02 - age) * 7, 0, 1)
		# 两架投石机居外，一轮三息
		for i in 2:
			var s := -1.0 if i == 0 else 1.0
			var p := o + Vector2(s * (r.x + 128 - 20 * set_), r.z + 26 + i * 12)
			var beat := fposmod(_t * 0.42 + i * 0.47, 1.0)
			var shot := beat > 0.3 and storm
			_put("cat1" if shot and beat < 0.75 else "cat0", p, 84 if shot and beat < 0.75 else 62, Color(f.tone, set_ * stay), s > 0)
			var goal := o + Vector2(-s * r.x * 0.1 + (_roll(int(_t * 0.42 + i * 0.47), i) - 0.5) * r.x * 0.9, -r.y * 0.42)
			if shot and beat < 0.62:
				var fly := (beat - 0.3) / 0.32
				var at := (p + Vector2(s * 14, -78)).lerp(goal, fly) - Vector2(0, sin(fly * PI) * 96)
				_spin("stone", at, 17, 17, _t * 7, Color.WHITE, AIR + 5)
				_put("glow", at + Vector2(0, 17), 34, Color(1, 0.5, 0.15, 0.7), false, AIR + 4, PLAIN | GLOW)
			elif shot and beat < 0.86:
				var hit := (beat - 0.62) / 0.24
				_put("boom", goal + Vector2(0, 26 + hit * 16), 40 + hit * 48, Color(1, 0.9, 0.75, 1 - hit), i == 0, AIR + 3, PLAIN | GLOW)
				_put("puff", goal + Vector2(0, 30), 44 + hit * 60, Color(0.5, 0.45, 0.4, 0.8 * (1 - hit)), false, AIR + 2, PLAIN)
		# 冲车撞门，云梯搭墙
		var ram := maxf(0, sin(_t * 3.4)) if storm else 0.0
		_put("ram", o + Vector2(-34 + ram * 12, r.z + 30), 62, Color(f.tone, set_ * stay))
		if ram > 0.96:
			_put("puff", o + Vector2(26, r.z + 14), 36, Color(0.85, 0.76, 0.6, 0.6), false, o.y + r.z + 32, PLAIN)
		if not far:
			for i in 2:
				_put("ladder", o + Vector2((-0.66 if i == 0 else 0.72) * r.x, r.z * (0.35 + 0.2 * i) + 10), 92 * smoothstep(0.2, 0.32, age - i * 0.05), Color(f.tone, stay), i == 1, o.y + r.z + 4)
			_put("tower", o + Vector2(r.x * 0.98, r.z * 0.55 + (1 - set_) * 50), 104, Color(f.tone, set_ * stay), true)
			_put("mantlet", o + Vector2(-r.x * 1.02, r.z + 14), 50, Color(f.tone, set_ * stay))
	# 城头烟火，越攻越盛
	for i in 5:
		var k := clampf(heat * 1.8 - i * 0.2, 0, 1)
		var p := o + Vector2([-0.42, 0.36, -0.05, 0.62, -0.7][i] * r.x, [-0.28, -0.42, -0.62, -0.1, -0.05][i] * r.y)
		if k > 0:
			_blaze(p + Vector2(0, 8), 46 if i < 3 else 36, k, i * 3)
			_smoke(p - Vector2(0, 10), 3 if far else 4, k, i)
	if age > 0.84:
		_cue(f, 2, "cheer" if f.fell else "rout" if not f.win else "stamp", -2.0)
		if f.fell:
			var k := (age - 0.84) / 0.1
			if k < 2.2:
				_put("boom", o + Vector2(0, r.z * 0.4 + k * 30), 120 + k * 90, Color(1, 0.88, 0.7, clampf(1.5 - k * 0.7, 0, 1)), false, AIR + 6, PLAIN | GLOW)
				_put("dustring", o + Vector2(0, r.z * 0.5 + k * 34), 90 + k * 110, Color(0.88, 0.76, 0.58, clampf(1.1 - k * 0.5, 0, 1)), false, o.y + r.z, PLAIN)
			_plant(o + Vector2(0, -r.y * 0.62), f.tone, k - 0.6, fade, 142)
		elif not f.win:
			_put("wreck", o + Vector2(-46, r.z + 34), 54, Color(f.tone, clampf((age - 0.84) * 8, 0, 1) * fade))

# ── 作战任务 ──

## 插旗标出任务地点。
func _orders() -> void:
	var g: Dictionary = world.main.panels.guild.info
	if g.is_empty() or G.player.allianceId == null:
		return
	for x in g.get("alliance", {}).get("orders", []):
		if float(x.until) < G.now():
			continue
		var o: Vector2 = world.pos(x.q, x.r)
		if _view.has_point(o):
			var lift := sin(_t * 3) * 6
			_put("b_banner", o + Vector2(0, lift), 92, Color("e6b25a"), false, AIR)
			_text.append([o + Vector2(0, -92 + lift), G.find(G.cfg.war.orders, x.type).name, Color("e6b25a"), true])
