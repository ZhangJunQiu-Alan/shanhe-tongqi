class_name Army extends Node2D
## 两军士卒、倒卒残械与尘土，近大远小，按远近排序后合作一批绘制。
## 图集 army.png 由 art/army_atlas.py 拼成，ArmySheet 记每格位置、画在场上的大小与落脚点。

const POSES := ["stand", "run1", "run2", "wind", "strike", "cheer", "flee", "fall", "down"]
enum {STAND, RUN1, RUN2, WIND, STRIKE, CHEER, FLEE, FALL, DOWN}
const FORM := {"horse": Vector2i(5, 5), "shield": Vector2i(6, 6), "spear": Vector2i(6, 6), "bow": Vector2i(6, 6), "crossbow": Vector2i(6, 6), "horsebow": Vector2i(5, 5), "cart": Vector2i(2, 2), "ram": Vector2i(2, 2), "catapult": Vector2i(2, 2)}
const MOST := 540
const LITTER := 90
## 尘色与场上飘物，随地貌
const AIR := {
	"plain": {"dust": Color(0.6, 0.56, 0.4), "bit": "grass", "n": 9},
	"wood": {"dust": Color(0.56, 0.45, 0.33), "bit": "leaf", "n": 22},
	"rock": {"dust": Color(0.82, 0.86, 0.92), "bit": "chip", "n": 26},
	"river": {"dust": Color(0.74, 0.86, 0.9), "bit": "drop", "n": 14},
	"wall": {"dust": Color(0.66, 0.5, 0.38), "bit": "ember", "n": 18},
	"steppe": {"dust": Color(0.82, 0.68, 0.42), "bit": "sand", "n": 12}}

class Man:
	var x := 0.0
	var y := 0.0
	var vx := 0.0
	var vy := 0.0
	var a := randf()
	var b := randf()
	var tone := randf_range(0.84, 1.12)
	var age := 9.0
	var tick := randf() * 9.0

var clock := 0.0
var speed := 1.0
var engaged := false
var ground := "plain"
var mid := 0.0 ## 两军接战之线
var top := 0.0
var bottom := 0.0
var wide := 1080.0
var squads: Array[Squad] = []
var _air: Dictionary
var _id := {}
var _fr := PackedFloat32Array()
var _pose := {}
var _buf := PackedFloat32Array()
var _n := 0
var _live: MultiMeshInstance2D
var _still: MultiMeshInstance2D
var _litter := []
var _litter_at := 0.0
var _falls := [] ## 正在倒下的人
var _runs := [] ## 溃逃的人
var _puffs := []
var _queue := []
var _keys := PackedInt64Array()

func _ready() -> void:
	_air = AIR.get(ground, AIR.plain)
	for k in ArmySheet.CELLS:
		_id[k] = _id.size()
		_fr.append_array(PackedFloat32Array(ArmySheet.CELLS[k]))
	for t in FORM:
		for side in ["mine", "foe"]:
			var p := PackedInt32Array()
			for x in POSES:
				p.append(_id["%s_%s_%s" % [side, t, x]])
			_pose[side + t] = p
	_buf.resize(MOST * 16)
	_still = _batch(LITTER)
	_live = _batch(MOST)

func _batch(most: int) -> MultiMeshInstance2D:
	# 旗面要起伏，故横分六段
	var v := PackedVector2Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for i in 7:
		for y in 2:
			v.append(Vector2(i / 6.0 - 0.5, y - 1))
			uv.append(Vector2(i / 6.0, y))
		if i:
			idx.append_array([i * 2 - 2, i * 2 - 1, i * 2, i * 2, i * 2 - 1, i * 2 + 1])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var m := MultiMesh.new()
	m.use_colors = true
	m.use_custom_data = true
	m.mesh = mesh
	m.instance_count = most
	m.visible_instance_count = 0
	var n := MultiMeshInstance2D.new()
	n.multimesh = m
	n.texture = UI.tex("res://art/battle/army.png")
	n.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	n.material = UI.shader("army")
	add_child(n)
	RenderingServer.canvas_item_set_custom_rect(n.get_canvas_item(), true, Rect2(-600, -600, 2400, 3800))
	return n

## 前排立于接战线，其后成列。
func join(q: Squad) -> void:
	q.army = self
	var g: Vector2i = FORM[q.troop]
	q.full = g.x * g.y
	squads.append(q)
	for f in g.x:
		var line := []
		for r in g.y:
			var m := Man.new()
			var p := _slot(q, f, r, m, q.position)
			m.x = p.x
			m.y = p.y
			line.append(m)
		q.files.append(line)

func _big(y: float) -> float:
	return lerpf(0.8, 1.2, clampf((y - top) / (bottom - top), 0, 1))

## 行距随战场高矮伸缩。
func _tight() -> float:
	return clampf((bottom - top) / 1230.0, 0.6, 1.05)

func reach(q: Squad) -> float:
	return absf(q.home.y - mid) - (92.0 if q.far else 34.0)

func _slot(q: Squad, f: int, r: int, m: Man, at: Vector2) -> Vector2:
	var g: Vector2i = FORM[q.troop]
	var dir := 1.0 if q.foe else -1.0
	var gap := 336.0 / g.x
	var deep := (190.0 if q.engine else 84.0 if q.rider else 66.0) * _tight() * (0.96 if q.foe else 1.18)
	# 盾墙密，余者疏；愈靠后愈散
	var loose := 0.16 if q.troop == "shield" else 0.34
	return Vector2(
		at.x + (f - (g.x - 1) / 2.0 + (0.24 if r % 2 else -0.24)) * gap + (m.a - 0.5) * gap * loose * 1.4,
		at.y + dir * (reach(q) - r * deep + sin(f * 1.7 + q.home.x) * 9) + (m.b - 0.5) * deep * loose * 2.0)

func _process(d: float) -> void:
	var dt := d * speed
	clock += dt
	_n = 0
	_queue.clear()
	_keys.clear()
	for q in squads:
		_command(q, dt)
		var pose: PackedInt32Array = _pose[("foe" if q.foe else "mine") + q.troop]
		for f in q.files.size():
			var line: Array = q.files[f]
			for r in line.size():
				_man(q, line[r], f, r, dt, pose)
		if not q.routed:
			_flags(q, dt)
	_fly(dt)
	_flush(dt)
	if clock > _litter_at:
		_litter_at = clock + 0.15
		_rest()

## 每队每帧一次：倒下、补位、后排抛射。
func _command(q: Squad, dt: float) -> void:
	q.push *= exp(-dt * 5.0)
	while q.due.size() and q.due[0] <= clock:
		q.due.pop_front()
		_slay(q, false)
	if not engaged or q.routed or q.cheer:
		return
	if clock > q.next_fall:
		if q.next_fall > 0 and not q.far and not q.engine and not q.acting and q.count() > 4:
			_slay(q, true)
		q.next_fall = clock + randf_range(1.1, 2.6)
	if q.far and clock > q.next_volley and not q.acting:
		if q.next_volley > 0 and q.count() > (0 if q.engine else 3):
			q.loose()
			var v := Volley.new()
			v.from = q.home - Vector2(0, 40)
			v.to = Vector2(q.home.x + randf_range(-120, 120), mid + (150 if q.foe else -190))
			v.time = 0.62 / speed
			v.many = 2 if q.engine else 8
			v.stone = q.engine
			v.army = self
			add_child(v)
		q.next_volley = clock + randf_range(1.6, 2.8)

## 最长的一列里倒下一人；again 则自阵后补来一人，人数仍与战报相符。
func _slay(q: Squad, again: bool) -> void:
	var line: Array = []
	for f in q.files:
		if f.size() > line.size() or (f.size() == line.size() and randf() < 0.4):
			line = f
	if line.is_empty():
		return
	var m: Man = line.pop_at(0 if again or randf() < 0.7 else mini(1, line.size() - 1))
	_falls.append({"m": m, "q": q, "t": 0.0, "way": 1.0 if randf() > 0.5 else -1.0, "far": randf_range(24, 74), "high": randf_range(16, 60)})
	if again:
		var fresh := Man.new()
		fresh.x = m.x + randf_range(-30, 30)
		fresh.y = q.home.y - (1.0 if q.foe else -1.0) * 190.0
		fresh.age = 0.0
		line.append(fresh)

func scatter(q: Squad) -> void:
	for line in q.files:
		for m in line:
			_runs.append({"m": m, "q": q, "t": -randf() * 0.35, "side": randf_range(-1, 1), "pace": randf_range(230, 420) * (1.25 if q.rider else 1.0)})
		line.clear()
	q.due.clear()
	litter(Crest.flag("flag_foe" if q.foe else "flag_mine", q.rank), q.home + Vector2(randf_range(-60, 60), 30), 1.35 * (1 if randf() > 0.5 else -1), 0.82)

func _man(q: Squad, m: Man, f: int, r: int, dt: float, pose: PackedInt32Array) -> void:
	var dir := 1.0 if q.foe else -1.0
	var sent := q.acting and not q.far
	var away := sent and r > 2
	var p := _slot(q, f, r, m, q.home if away else q.position + q.push * (1.0 - r * 0.1))
	var form := STAND
	var lean := (m.a - 0.5) * 0.05
	var lift := 0.0
	var beat := fmod(clock / (1.15 + m.b * 0.75) + m.a, 1.0)
	var fierce := q.clash and not away
	if fierce:
		beat = fmod(clock / (0.42 + m.b * 0.2) + (r * 0.33 if q.troop == "spear" else m.a), 1.0)
	if q.cheer:
		form = CHEER if sin(clock * 3.1 + m.a * 9) > -0.55 else STAND
		lift = absf(sin(clock * 6.5 + m.b * 9)) * 11
	elif fierce or (engaged and not q.acting and r < 2 and not q.far):
		# 混战：各自趋前、蓄势、击出、收回；盾兵挤成一线，步子小
		var room := (26.0 if q.troop == "shield" or q.engine else 74.0) * _tight() * (1.0 if r == 0 else 1.25)
		var near := smoothstep(0.0, 0.3, beat) * (1 - smoothstep(0.72, 1.0, beat))
		p.y += dir * (room * near * (0.35 + m.a) + (0 if fierce else 14))
		p.x += sin(clock * 0.7 + m.b * 20) * 20 + (m.b - 0.5) * 40 * near
		if beat > 0.3 and beat < 0.5:
			form = WIND
		elif beat >= 0.5 and beat < 0.74:
			form = STRIKE
			p.y += dir * 20 * sin((beat - 0.5) / 0.24 * PI)
			lean += (0.1 if m.a > 0.5 else -0.1) * sin((beat - 0.5) / 0.24 * PI)
	elif q.far or q.acting:
		var since := clock - q.loose_at - m.a * 0.12
		if since >= 0 and since < 0.32:
			form = STRIKE
		elif q.acting and not away or (engaged and beat > 0.35 and beat < 0.92 and m.b > 0.25):
			form = WIND
	elif q.rider and beat > 0.93 and m.b > 0.55:
		form = WIND # 战马偶一扬蹄
	# 循阵而动，各有快慢；补位者自后赶上
	var rate := (15.0 if q.acting and not away else 5.5) * (0.7 + m.a * 0.6)
	var k := 1.0 - exp(-dt * rate)
	var dx := (p.x - m.x) * k
	var dy := (p.y - m.y) * k
	m.x += dx
	m.y += dy
	if dt > 0:
		var s := 1.0 - exp(-dt * 14)
		m.vx += (dx / dt - m.vx) * s
		m.vy += (dy / dt - m.vy) * s
	m.age += dt
	var pace := absf(m.vx) + absf(m.vy)
	m.tick += dt * clampf(pace / 60.0, 0.9, 9.0)
	var big := _big(m.y)
	if pace > 70 and form != STRIKE:
		form = RUN1 if fmod(m.tick, 2.0) < 1.0 else RUN2
		if q.turned and not away:
			form = FLEE
		lift += absf(sin(m.tick * PI)) * (9 if q.rider else 1 if q.engine else 6)
		lean += clampf(m.vx / 7000.0, -0.13, 0.13) + sin(m.tick * PI) * 0.03
		if pace > 190 and randf() < dt * 5.0:
			puff(m.x, m.y, 20.0, m.vx * -0.06, m.vy * -0.06)
	elif form == STAND:
		lean += sin(clock * 1.7 + m.a * 20) * (0.022 if q.rider else 0.0 if q.engine else 0.012)
	var tint := Color(m.tone, m.tone, m.tone * 1.02, minf(m.age * 3, 1))
	var y := m.y
	var x := m.x
	# 受创：前排后仰，吃重者被掀翻再爬起
	var h := clock - q.hit_at - m.b * 0.14 - r * 0.03
	if h > 0 and h < 0.6 and not q.acting:
		var kick := sin(minf(h / 0.42, 1) * PI) * (1.0 if q.hard else 0.6)
		var way := 1.0 if m.a > 0.5 else -1.0
		y -= dir * 20 * kick
		lean += way * 0.24 * kick
		var glow := 1.0 + kick * 0.9 * (1 if r < 3 else 0)
		tint = Color(tint.r * glow, tint.g * glow * 0.95, tint.b * glow * 0.88, tint.a)
		if q.hard and r < 4 and m.b > 0.66:
			form = FALL
			lift += 44 * kick
	tint.a += Crest.mark(q.troop, q.rank, q.foe)
	if q.engine:
		lean *= 0.15 # 车身沉重，不随人摇摆
	_add(pose[form], x, y, big, lean, tint, lift, m.b < 0.2 and not q.engine)
	# 背旗：我军背向，旗在身前；敌军面向，旗在身后
	if q.rank >= 5 and form != FLEE and form != FALL:
		var b := Crest.back(q.troop, q.rank, int(m.a * 97))
		if b != "":
			_add(_id[b + ("_foe" if q.foe else "_mine")], x, y + (-0.3 if q.foe else 0.3), big, lean, Color(m.tone, m.tone, m.tone, minf(m.age * 3, 1)), lift + (72 if q.rider else 46) * big, true)

## 每队两面旗，插在阵中，高出人头。
func _flags(q: Squad, dt: float) -> void:
	if q.count() == 0:
		return
	for i in 2:
		var line: Array = q.files[1 if i == 0 else q.files.size() - 2]
		if line.is_empty():
			continue
		var m: Man = line[mini(2 + i, line.size() - 1)]
		var at := Vector2(m.x + 14, m.y - 3)
		# 擎旗者倒下，后来者接过，旗不骤移
		q.poles[i] = at if q.poles[i] == Vector2.ZERO else q.poles[i].lerp(at, 1.0 - exp(-dt * (16.0 if q.acting else 5.0)))
		at = q.poles[i]
		var sway := sin(clock * 1.9 + i * 2 + q.home.x) * 0.045 + clampf(m.vx / 5000.0, -0.15, 0.15)
		_add(_id[Crest.flag("flag_foe" if q.foe else "flag_mine", q.rank)], at.x, at.y, _big(at.y) * (0.84 if i else 1.0) * Crest.flag_high(q.rank), sway, Color(1, 1, 1, 3), 10 * absf(sin(clock * 6)) if q.cheer else 0.0)

func _add(f: int, x: float, y: float, k: float, lean: float, c: Color, lift := 0.0, flip := false) -> void:
	_keys.append((int(y * 4 + 8192) << 16) | _queue.size())
	_queue.append([f, x, y, k, lean, c, lift, flip])

## 正在倒下者、溃逃者。
func _fly(dt: float) -> void:
	for i in range(_falls.size() - 1, -1, -1):
		var e: Dictionary = _falls[i]
		var m: Man = e.m
		e.t += dt / 0.46
		var back := -1.0 if e.q.foe else 1.0
		var pose: PackedInt32Array = _pose[("foe" if e.q.foe else "mine") + e.q.troop]
		var k: float = minf(e.t, 1)
		var x: float = m.x + e.way * 30 * k
		var y: float = m.y + back * e.far * k
		if e.t >= 1:
			_falls.remove_at(i)
			_lay(pose[DOWN], x, y, _big(y), (m.b - 0.5) * 0.5, m.a > 0.5, m.tone * 0.82, Crest.mark(e.q.troop, e.q.rank, e.q.foe))
			puff(x, y, 34, -20, 0)
			puff(x, y, 34, 20, 0)
			if m.b > 0.6:
				litter("broken" if m.b > 0.8 else "stuck", Vector2(x + e.way * 34, y + 8), (m.a - 0.5) * 0.9, 1.0)
			continue
		_add(pose[FALL], x, y, _big(y), e.way * 0.5 * k * k, Color(m.tone, m.tone, m.tone, 1 + Crest.mark(e.q.troop, e.q.rank, e.q.foe)), sin(k * PI) * e.high)
	for i in range(_runs.size() - 1, -1, -1):
		var e: Dictionary = _runs[i]
		var m: Man = e.m
		var back := -1.0 if e.q.foe else 1.0
		e.t += dt
		var t: float = maxf(e.t, 0)
		m.y += back * e.pace * minf(t * 1.8, 1) * dt
		m.x += (e.side * 130 + sin(t * 5 + m.a * 9) * 70) * dt
		var fade := 1.0 - smoothstep(1.5, 2.1, t)
		if fade <= 0:
			_runs.remove_at(i)
			continue
		m.tick += dt * 7
		if randf() < dt * 3.5:
			puff(m.x, m.y, 20, 0, -back * 40)
		_add(_pose[("foe" if e.q.foe else "mine") + e.q.troop][FLEE], m.x, m.y, _big(m.y), sin(m.tick * PI) * 0.06, Color(m.tone, m.tone, m.tone, fade + Crest.mark(e.q.troop, e.q.rank, e.q.foe)), absf(sin(m.tick * PI)) * 9)

func puff(x: float, y: float, r: float, vx: float, vy: float) -> void:
	if _puffs.size() < 90:
		_puffs.append([x + randf_range(-14, 14), y, r * randf_range(0.7, 1.3), vx + randf_range(-16, 16), vy, 0.0, randf_range(0.6, 1.1)])

func _screen(x: float, y: float) -> float:
	return wide / 2 + (x - wide / 2) * lerpf(0.93, 1.05, clampf((y - top) / (bottom - top), 0, 1))

func _flush(dt: float) -> void:
	_keys.sort()
	for key in _keys:
		var e: Array = _queue[key & 0xffff]
		_put(e[0], _screen(e[1], e[2]), e[2] - e[6], e[3], e[4], e[5], e[7])
	# 接战处尘土不息
	if engaged and randf() < dt * 26:
		puff(wide / 2 + randf_range(-500, 500), mid + randf_range(-60, 80), 34, 0, -8)
	var dust: Color = _air.dust
	var wet := ground == "river"
	for i in range(_puffs.size() - 1, -1, -1):
		var e: Array = _puffs[i]
		e[5] += dt / e[6]
		if e[5] >= 1:
			_puffs.remove_at(i)
			continue
		e[0] += e[3] * dt
		e[1] += e[4] * dt
		var z: float = e[5]
		if wet and i % 2 == 0:
			_put(_id.splash, _screen(e[0], e[1]), e[1] + 6, e[2] / 26.0 * (0.5 + z * 0.7), 0, Color(1, 1, 1, (1 - z) * 0.8), i % 4 == 0)
		else:
			_put(_id.puff, _screen(e[0], e[1]), e[1] + e[2] - z * 30, e[2] / 40.0 * (0.6 + z * 1.5), 0, Color(dust, 0.5 * (1 - z) * minf(z * 6, 1)), false)
	_drift()
	RenderingServer.multimesh_set_buffer(_live.multimesh.get_rid(), _buf)
	_live.multimesh.visible_instance_count = _n

## 场上飘物：落叶、飞雪、火星、沙尘，照时辰推算，不另存状态。
func _drift() -> void:
	var f: int = _id[_air.bit]
	var h := bottom - top + 300
	for i in int(_air.n):
		var a := fmod(i * 0.618, 1.0)
		var t := clock * (0.07 + a * 0.05) + a * 7
		var u := fposmod(t, 1.0)
		var c := Color(1, 1, 1, sin(u * PI))
		match String(_air.bit):
			"sand":
				_put(f, fposmod(i * 391.0 + t * 2600, wide + 500) - 250, top + fmod(i * 217.0, h), 1.0 + a, -0.04, Color(_air.dust, 0.3 * c.a), false)
			"ember":
				_put(f, fmod(i * 287.0, wide) + sin(t * 9) * 40, bottom - u * h, 0.6 + a * 0.6, 0, c, false)
			"drop":
				_put(f, fmod(i * 353.0, wide), top + fmod(i * 197.0, h) + sin(u * PI) * -40, 0.7 + a * 0.6, 0, Color(1, 1, 1, c.a * 0.6), false)
			_:
				_put(f, fposmod(i * 287.0 + u * 260 + sin(t * 14) * 46, wide), top - 200 + fposmod(i * 173.0 + u * h, h), 0.7 + a * 0.6, sin(t * 21) * 1.3 + i, c, false)

func litter(what: String, at: Vector2, lean: float, k: float) -> void:
	_lay(_id[what], at.x, at.y, _big(at.y) * k, lean, false, 0.9)

func _lay(f: int, x: float, y: float, k: float, lean: float, flip: bool, tone: float, mark := 0.0) -> void:
	_litter.append([f, x, y, k, lean, flip, tone, clock, mark])
	if _litter.size() > LITTER:
		_litter.pop_front()

## 倒卒残械：留在场上，久则淡去；变动甚少，另作一批，隔几帧才重画。
func _rest() -> void:
	if _litter.is_empty():
		return
	_litter = _litter.filter(func(e): return clock - e[7] < 26)
	var keep := _buf
	_buf = PackedFloat32Array()
	_buf.resize(LITTER * 16)
	_n = 0
	for e in _litter:
		var a := 1.0 - smoothstep(20, 26, clock - e[7])
		_put(e[0], _screen(e[1], e[2]), e[2], e[3], e[4], Color(e[6], e[6], e[6], a + e[8]), e[5])
	RenderingServer.multimesh_set_buffer(_still.multimesh.get_rid(), _buf)
	_still.multimesh.visible_instance_count = _n
	_buf = keep

func _put(f: int, x: float, y: float, k: float, lean: float, c: Color, flip: bool) -> void:
	if _n * 16 >= _buf.size():
		return
	var o := f * 8
	var w := _fr[o + 4] * k
	var h := _fr[o + 5] * k
	var cs := cos(lean)
	var sn := sin(lean)
	if flip:
		w = -w
	var ax := (0.5 - _fr[o + 6]) * w
	var ay := (1.0 - _fr[o + 7]) * h
	var p := _n * 16
	_n += 1
	_buf[p] = cs * w
	_buf[p + 1] = -sn * h
	_buf[p + 3] = x + cs * ax - sn * ay
	_buf[p + 4] = sn * w
	_buf[p + 5] = cs * h
	_buf[p + 7] = y + sn * ax + cs * ay
	_buf[p + 8] = c.r
	_buf[p + 9] = c.g
	_buf[p + 10] = c.b
	_buf[p + 11] = c.a
	_buf[p + 12] = _fr[o]
	_buf[p + 13] = _fr[o + 1]
	_buf[p + 14] = _fr[o + 2]
	_buf[p + 15] = _fr[o + 3]
