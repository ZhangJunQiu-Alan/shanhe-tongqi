class_name Corps extends Node
## 兵营：四系兵种的谱系树。上列四系现役之师，点之征兵疗伤；中为进阶之树，五阶起各分两支；底栏看详情。
var main
const D := 112.0
const RED := Color("e08a72")
## 英文名长，牌上折作两行，行距随之放宽
var pitch := 204.0
var tall := 74.0
var line := "shield"
var mode := "train"
var pick := {"rank": 1, "branch": ""}
var page: Control
var info: Label
var heads: HBoxContainer
var view: ScrollContainer
var canvas: Control
var dock: VBoxContainer
var nodes := {}
var cursor: ColorRect
var _known := {}
var _who := ""
var _sign := ""
var _tick := 0.0

# ---- 各处共用：名号、画件、现役 ----
static func of(troop: String) -> Dictionary:
	return G.player.get("corps", {}).get(troop, {"rank": 1})

static func tree(troop: String) -> Dictionary:
	return G.find(G.cfg.corps.lines, troop)

static func split() -> int:
	return int(G.cfg.corps.split)

static func branch_of(troop: String, id: String) -> Dictionary:
	return G.find(tree(troop).branches, id)

static func card(troop: String, rank: int, branch := "") -> Dictionary:
	var l := tree(troop)
	if rank < split():
		return l.ranks[rank - 1]
	if branch == "":
		return {"name": G.get_cfg("troops", troop).name, "note": ""}
	return branch_of(troop, branch).ranks[rank - split()]

static func numeral(rank: int) -> String:
	return str(rank) if Lang.en else ["一", "二", "三", "四", "五", "六", "七", "八"][rank - 1]

static func title(troop: String, rank: int, branch := "") -> String:
	return "%s · %s阶" % [card(troop, rank, branch).name, numeral(rank)]

## 某将实际带哪一支：另选之支须两支俱开。
static func fielded(hero: String, want = null) -> String:
	var c := of(G.get_cfg("heroes", hero).troop)
	if int(c.rank) < split():
		return ""
	return str(want) if want != null and c.get("both", false) else first(c)

## 先开的一支；尚未择定则为空。
static func first(c: Dictionary) -> String:
	return str(c.branch) if c.get("branch") != null else ""

## 旧档补来的品阶已过分支，却还没择支：选定即成，不费分文。
static func unsettled(c: Dictionary) -> bool:
	return int(c.rank) >= split() and first(c) == ""
static func title_of(hero: String, want = null) -> String:
	var t: String = G.get_cfg("heroes", hero).troop
	return title(t, int(of(t).rank), fielded(hero, want))

static func step_of(rank: int) -> String:
	return "Rank %d" % rank if Lang.en else "%s阶" % numeral(rank)

## 战报摘要里的一军：code 形如 "horse3,shield5a"。
static func roll(code: String) -> String:
	var names := PackedStringArray()
	var low := 8
	var high := 1
	for x in code.split(","):
		var at := x.length() - (1 if x[-1] in ["a", "b"] else 0) - 1
		var rank := int(x[at])
		names.append(Lang.say(card(x.left(at), rank, x.substr(at + 1)).name))
		low = mini(low, rank)
		high = maxi(high, rank)
	var list := (", " if Lang.en else "、").join(names)
	return "%s · %s阶" % [list, numeral(low)] if low == high else "%s · %s至%s阶" % [list, numeral(low), numeral(high)]

# ---- 判断 ----
func _job() -> Dictionary:
	for j in G.player.queues:
		if j.kind == "corps":
			return j
	return {}

func _opened(c: Dictionary, branch: String) -> bool:
	return branch == "" or c.get("both", false) or c.get("branch", "") == branch

func _state(troop: String, rank: int, branch: String) -> String:
	var c := of(troop)
	var now := int(c.rank)
	if rank <= now and _opened(c, branch):
		return "now" if rank == now else "done"
	var j := _job()
	if j.get("target", "") == troop:
		# 目标不高于现阶者，是在分支之后另开一支
		var to := split() if int(j.count) <= now else int(j.count)
		if rank == to and (branch == "" or j.get("branch", "") == branch or rank > split() and _opened(c, branch)):
			return "busy"
	if _next(c, rank, branch) and (unsettled(c) or _lack(troop, rank).is_empty()):
		return "open"
	return "shut"

## 眼下轮到的一步：下一阶，或在分支之后另开一支。
func _next(c: Dictionary, rank: int, branch: String) -> bool:
	return rank == int(c.rank) + 1 and (rank == split() or _opened(c, branch)) or rank == split() and int(c.rank) >= rank and not _opened(c, branch)

## 尚欠的门槛：[字样, 已足, 前往]
func _needs(troop: String, rank: int) -> Array:
	var s: Dictionary = tree(troop).steps[rank - 1]
	var out := [["主城%d级" % int(s.keep), G.keep() >= int(s.keep), func(): main.panels.building("keep")],
		["兵营%d级" % int(s.barracks), int(G.player.buildings.barracks) >= int(s.barracks), func(): main.panels.building("barracks")]]
	if s.tech != null:
		out.append([G.get_cfg("techs", s.tech).name, s.tech in G.player.techs, func(): main.panels.academy.open(s.tech)])
	return out

func _lack(troop: String, rank: int) -> Array:
	return _needs(troop, rank).filter(func(x): return not x[1])

func _price(troop: String, rank: int) -> Dictionary:
	if rank <= int(of(troop).rank) and unsettled(of(troop)):
		return {"cost": {}, "seconds": 0}
	var s: Dictionary = tree(troop).steps[rank - 1]
	var k := float(G.cfg.corps.second) if rank <= int(of(troop).rank) else 1.0
	var cost := {}
	for id in s.cost:
		cost[id] = ceili(s.cost[id] * k)
	return {"cost": cost, "seconds": s.seconds * k}

## 某系最该看的一步。
func _aim(troop: String) -> Dictionary:
	var c := of(troop)
	if unsettled(c):
		return {"rank": split(), "branch": "a"}
	var r := mini(int(c.rank) + 1, 8)
	return {"rank": r, "branch": "" if r < split() else first(c)}

## 有哪一系此刻便可进、也付得起；没有则为空。
func ready_line() -> String:
	if G.keep() < 4 or not _job().is_empty():
		return ""
	for l in G.cfg.corps.lines:
		var a := _aim(l.id)
		if _state(l.id, a.rank, a.branch) == "open" and UI.affordable(_price(l.id, a.rank).cost):
			return l.id
	return ""

# ---- 页面 ----
func open(promote := false) -> void:
	if G.keep() < 4:
		UI.toast("主城 4 级后可征兵。此前收取物资时会自动补充少量乡勇")
		return
	if _who != G.player.id:
		_who = G.player.id
		_known = G.player.corps.duplicate(true)
	pitch = 236.0 if Lang.en else 204.0
	tall = 106.0 if Lang.en else 74.0
	mode = "corps" if promote else "train"
	if promote:
		var j := _job()
		line = j.target if not j.is_empty() else ready_line() if ready_line() != "" else line
	pick = _aim(line)
	_sign = ""
	canvas = null
	page = UI.page("兵营", "barracks", func(_b): _sync(), 0.085)
	_frame()
	_sync()
	_reach.call_deferred(false)

func _frame() -> void:
	var v: VBoxContainer = page.get_child(2).get_child(0)
	page.get_meta("body").get_parent().visible = false
	v.add_theme_constant_override("separation", 12)
	info = UI.label("", 28, UI.TEXT)
	UI.outline(info, 10, Color(0.05, 0.03, 0.02, 0.9))
	v.add_child(info)
	heads = UI.row(v, 8)
	var hold := Control.new()
	hold.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hold.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(hold)
	var ground := UI.image(UI.wash([Color(0.045, 0.032, 0.024, 0.7), Color(0.07, 0.05, 0.036, 0.42), Color(0.045, 0.032, 0.024, 0.74)], [0.0, 0.5, 1.0]))
	ground.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ground.offset_left = -44
	ground.offset_right = 44
	hold.add_child(ground)
	view = ScrollContainer.new()
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view.offset_left = -44
	view.offset_right = 44
	view.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	view.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	view.scroll_deadzone = 16
	hold.add_child(view)
	var fade := UI.image(UI.wash([Color(0.05, 0.036, 0.026, 0.95), Color(0.05, 0.036, 0.026, 0)], [0.0, 1.0]))
	fade.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	fade.offset_left = -44
	fade.offset_right = 44
	fade.offset_bottom = 46
	hold.add_child(fade)
	var rule := UI.picture("res://art/orn/rule.png", Vector2.ZERO)
	rule.stretch_mode = TextureRect.STRETCH_SCALE
	rule.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	rule.offset_top = -9
	rule.offset_bottom = 9
	hold.add_child(rule)
	canvas = Control.new()
	canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	canvas.mouse_filter = Control.MOUSE_FILTER_PASS
	canvas.custom_minimum_size.y = _at("shield", 8, "a").y + 150
	view.add_child(canvas)
	dock = UI.card(v, UI.BRONZE)
	dock.add_theme_constant_override("separation", 12)
	dock.get_parent().size_flags_vertical = Control.SIZE_SHRINK_END

func _sync() -> void:
	if canvas == null or not is_instance_valid(canvas):
		return
	var p := G.player
	var total := 0
	for k in p.troops:
		total += int(p.troops[k]) + int(p.wounded[k])
	var e := G.effect("barracks")
	var bonuses: Dictionary = p.get("city", {}).get("bonuses", {})
	info.text = "兵营 %d 级　兵力 %s / %s　每秒征兵 %s" % [int(p.buildings.barracks), UI.num(total), UI.num(e.reserveCap), String.num(float(e.trainRate) * (100 + int(bonuses.get("train", 0))) / 100.0, 2)]
	var risen := ""
	for k in p.corps:
		if str(p.corps[k]) != str(_known.get(k, {})):
			risen = k
	var fresh: Dictionary = p.corps.get(risen, {})
	var second: bool = fresh.get("both", false) and not _known.get(risen, {}).get("both", false)
	_known = p.corps.duplicate(true)
	if risen != "" and mode == "corps":
		line = risen
		pick = _aim(risen)
	var now := str(p.corps, _job().get("id", ""), p.buildings, p.techs.size())
	if now != _sign:
		_sign = now
		_tree()
	_heads()
	_dock()
	_mark()
	if risen != "":
		var b: String = first(fresh) if not fresh.is_empty() else ""
		if second:
			b = "b" if b == "a" else "a"
		_rise(risen, int(fresh.rank), b, second)

func _heads() -> void:
	UI.clear(heads)
	var can := ready_line()
	for t in G.cfg.troops:
		var c := of(t.id)
		var on: bool = t.id == line
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, 258)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for k in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(k, UI.skin("slab_hot" if on else "slab", 8))
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		var i := UI.picture(Crest.path(t.id, int(c.rank), first(c)), Vector2.ZERO)
		i.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		i.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		i.offset_top = 12
		i.offset_left = 8
		i.offset_right = -8
		i.offset_bottom = -82
		b.add_child(i)
		var hurt := int(G.player.wounded[t.id])
		for x in [["%s %s" % [t.name, UI.num(G.player.troops[t.id])], -84, 29, Color("f8e6bd") if on else UI.TEXT], ["伤兵 %s" % UI.num(hurt) if hurt else step_of(int(c.rank)), -46, 25, RED if hurt else UI.BRONZE.lightened(0.2)]]:
			var l := UI.label(x[0], x[2], x[3])
			l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
			l.offset_top = x[1]
			l.offset_bottom = x[1] + 38
			UI.center(l)
			b.add_child(UI.fit(l, 220))
		UI.badge(b, -1 if t.id == can else 0)
		UI.juice(b, "tab")
		b.pressed.connect(func():
			line = t.id
			pick = _aim(line)
			_heads()
			_dock()
			_mark()
			if mode == "corps":
				_reach())
		heads.add_child(b)

# ---- 树 ----
func _at(troop: String, rank: int, branch := "") -> Vector2:
	var wide := UI.root.size.x * 0.92
	var i: int = ["shield", "spear", "bow", "horse"].find(troop)
	return Vector2(44 + wide * (i + 0.5) / 4 + {"": 0.0, "a": -wide / 16, "b": wide / 16}[branch], 92 + (rank - 1) * pitch + (34 if rank >= split() else 0))

func _key(troop: String, rank: int, branch: String) -> String:
	return "%s%d%s" % [troop, rank, branch]

func _tree() -> void:
	UI.clear(canvas)
	nodes.clear()
	var back := Control.new()
	UI.cover(back)
	canvas.add_child(back)
	var roads := []
	for l in G.cfg.corps.lines:
		var c := of(l.id)
		var trunk := PackedVector2Array([_at(l.id, 1), _at(l.id, split() - 1)])
		var got := PackedVector2Array([trunk[0], _at(l.id, mini(int(c.rank), split() - 1))])
		roads.append(trunk)
		if int(c.rank) > 1:
			canvas.add_child(_vein(got))
		for x in l.branches:
			var from: Vector2 = trunk[1]
			var to := _at(l.id, split(), x.id)
			var bend := PackedVector2Array([from])
			for k in 13:
				var u := k / 12.0
				var mid := Vector2(from.x, lerpf(from.y, to.y, 0.86))
				var knee := Vector2(to.x, lerpf(from.y, to.y, 0.5))
				bend.append(from.bezier_interpolate(mid, knee, to, u))
			var whole := bend.duplicate()
			whole.append(_at(l.id, 8, x.id))
			roads.append(whole)
			if int(c.rank) >= split() and _opened(c, x.id):
				bend.append(_at(l.id, int(c.rank), x.id))
				canvas.add_child(_vein(bend))
	# 未通之渠一次画完，不各占一层
	back.draw.connect(func():
		for r in roads:
			back.draw_polyline(r, Color(0.03, 0.02, 0.015, 0.9), 22, true)
		for r in roads:
			back.draw_polyline(r, Color(0.3, 0.235, 0.165), 13, true)
			back.draw_polyline(r, Color(0.085, 0.062, 0.045), 6, true))
	cursor = ColorRect.new()
	cursor.size = Vector2(210, 210)
	cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cursor.material = UI.shader("orb")
	cursor.material.set_shader_parameter("rim", D / 2)
	cursor.material.set_shader_parameter("size", 210.0)
	cursor.material.set_shader_parameter("picked", 1.0)
	canvas.add_child(cursor)
	for l in G.cfg.corps.lines:
		for r in range(1, 9):
			for b in [""] if r < split() else ["a", "b"]:
				var n := _node(l.id, r, b)
				canvas.add_child(n)
				nodes[_key(l.id, r, b)] = n

func _vein(path: PackedVector2Array) -> Line2D:
	var l := Line2D.new()
	l.points = path
	l.width = 16
	l.joint_mode = Line2D.LINE_JOINT_ROUND
	l.texture_mode = Line2D.LINE_TEXTURE_STRETCH
	var span := 0.0
	for i in path.size() - 1:
		span += path[i].distance_to(path[i + 1])
	l.material = UI.shader("vein")
	l.material.set_shader_parameter("state", 2.0)
	l.material.set_shader_parameter("len", span)
	return l

func _node(troop: String, rank: int, branch: String) -> Button:
	var s := _state(troop, rank, branch)
	var lit: bool = s != "shut"
	var w := UI.root.size.x * 0.92 / 8 if branch != "" else 176.0
	var b := Button.new()
	b.size = Vector2(w, D - 6 + tall)
	b.position = _at(troop, rank, branch) - Vector2(w / 2, D / 2)
	b.pivot_offset = Vector2(w / 2, D / 2)
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	for k in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(k, StyleBoxEmpty.new())
	# 只有轮到的下一步才呼吸，另开之支静候
	if s == "busy" or s == "open" and rank > int(of(troop).rank):
		var o := ColorRect.new()
		o.size = Vector2(210, 210)
		o.position = Vector2(w, D) / 2 - o.size / 2
		o.mouse_filter = Control.MOUSE_FILTER_IGNORE
		o.show_behind_parent = true
		o.material = UI.shader("orb")
		o.material.set_shader_parameter("state", 2.0 if s == "busy" else 1.0)
		o.material.set_shader_parameter("rim", D / 2)
		o.material.set_shader_parameter("size", 210.0)
		b.add_child(o)
		b.set_meta("orb", o)
	var disc := UI.tex("res://art/orn/boss.png")
	var figure := Crest.portrait(troop, rank, branch)
	var plate := UI.skin("slab_hot" if s == "now" else "tab_on" if s in ["open", "busy"] else "tab", 0)
	b.draw.connect(func():
		var m := Vector2(w, D) / 2
		var dim := Color.WHITE if lit else Color(0.6, 0.57, 0.53)
		b.draw_texture_rect(disc, Rect2(m - Vector2(D, D) / 2, Vector2(D, D)), false, dim)
		b.draw_circle(m, D * 0.405, Color("2a180d") if lit else Color("1c140e"), true, -1, true)
		if s == "now":
			b.draw_arc(m, D * 0.5, 0, TAU, 48, Color(1.0, 0.8, 0.42), 5, true)
		var f := figure.get_size() * minf(D * 1.12 / figure.get_height(), D * 1.12 / figure.get_width())
		b.draw_texture_rect(figure, Rect2(m - Vector2(f.x / 2, f.y - D * 0.46), f), false, dim)
		b.draw_style_box(plate, Rect2(0, D - 6, w, tall)))
	var name_l := UI.title(card(troop, rank, branch).name, 21 if Lang.en else 27, {"now": Color("ffe9b8"), "done": Color("e2c78f"), "shut": Color("a3967f")}.get(s, Color("fff0cf")))
	var low := UI.label("", 22, {"now": Color("ffcf7a"), "done": Color("b8965a"), "shut": Color("948570")}.get(s, Color("ffd9a0")))
	low.text = _low(troop, rank, branch, s)
	if Lang.en:
		name_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name_l.add_theme_constant_override("line_spacing", -7)
	for x in [[name_l, D - 4, tall - 40], [low, D + tall - 49, 30]]:
		x[0].position = Vector2(3, x[1])
		x[0].size = Vector2(w - 6, x[2])
		x[0].vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		UI.center(x[0])
		b.add_child(x[0] if Lang.en and x[0] == name_l else UI.fit(x[0], w - 10))
	b.set_meta("low", low)
	UI.juice(b, "tab")
	b.pressed.connect(func():
		line = troop
		pick = {"rank": rank, "branch": branch}
		mode = "corps"
		_heads()
		_dock()
		_mark())
	return b

func _low(troop: String, rank: int, branch: String, s: String) -> String:
	match s:
		"now": return "现役"
		"open": return "可选分支" if unsettled(of(troop)) else "可解锁" if rank <= int(of(troop).rank) else "可进阶"
		"shut":
			if rank == int(of(troop).rank) + 1 and _next(of(troop), rank, branch):
				return _lack(troop, rank)[0][0]
	return step_of(rank)

func _mark() -> void:
	if cursor != null and is_instance_valid(cursor):
		cursor.visible = mode == "corps"
		cursor.position = _at(line, pick.rank, pick.branch) - cursor.size / 2

func _reach(glide := true) -> void:
	for i in 2:
		await get_tree().process_frame
	if not is_instance_valid(view):
		return
	# 树上先看现役，再看下一步
	var y: float = clampf(_at(line, pick.rank, pick.branch).y + 20 - view.size.y * 0.55, 0, maxf(canvas.custom_minimum_size.y - view.size.y, 0))
	if glide:
		view.create_tween().tween_property(view, "scroll_vertical", int(y), 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		view.scroll_vertical = int(y)

func _process(delta: float) -> void:
	_tick -= delta
	if _tick > 0 or page == null or not is_instance_valid(page):
		return
	_tick = 0.25
	var j := _job()
	if j.is_empty():
		return
	for k in nodes:
		var n: Button = nodes[k]
		if n.has_meta("orb") and k.begins_with(j.target) and n.get_meta("orb").material.get_shader_parameter("state") == 2.0:
			n.get_meta("orb").material.set_shader_parameter("progress", clampf((G.now() - j.start) / maxf(j.end - j.start, 1), 0, 1))
			n.get_meta("low").text = UI.duration(j.end - G.now())

## 进阶既成：新节点一亮，全营换装。
func _rise(troop: String, rank: int, branch: String, second: bool) -> void:
	var c := card(troop, rank, branch)
	UI.banner(c.name, "%s解锁新分支，编队时可选" % G.get_cfg("troops", troop).name if second else "%s进阶至%s阶，兵种全员升级" % [G.get_cfg("troops", troop).name, numeral(rank)])
	var n: Button = nodes.get(_key(troop, rank, branch if rank >= split() else ""))
	if n == null:
		return
	UI.sparks(n.get_global_transform() * Vector2(n.size.x / 2, D / 2))
	var tw := n.create_tween()
	tw.tween_property(n, "modulate", Color(2.2, 1.9, 1.4), 0.1)
	tw.parallel().tween_property(n, "scale", Vector2.ONE * 1.25, 0.12)
	tw.tween_property(n, "modulate", Color.WHITE, 0.6)
	tw.parallel().tween_property(n, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

# ---- 底栏 ----
func _dock() -> void:
	UI.clear(dock)
	var turn := UI.row(dock, 6)
	for x in [["train", "征兵与治疗"], ["corps", "进阶"]]:
		var b := UI.button(x[1], func():
			mode = x[0]
			_dock()
			_mark()
			if mode == "corps":
				_reach())
		for g in b.get_groups():
			if str(g).begins_with("g_"):
				b.remove_from_group(g)
		b.custom_minimum_size = Vector2(0, 74)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for k in ["normal", "hover"]:
			b.add_theme_stylebox_override(k, UI.skin("tab_on" if x[0] == mode else "tab", 8))
		if x[0] == "corps" and mode != "corps" and ready_line() != "":
			UI.badge(b, -1)
		turn.add_child(b)
	if mode == "train":
		_train()
	else:
		_promote()

func _train() -> void:
	var p := G.player
	var e := G.effect("barracks")
	var t := G.get_cfg("troops", line)
	var c := of(line)
	var total := 0
	var hurt := 0
	for k in p.troops:
		total += int(p.troops[k]) + int(p.wounded[k])
		hurt += int(p.wounded[k])
	var training := false
	for j in p.queues:
		if j.kind in ["train", "heal"]:
			total += int(j.count)
			training = training or j.kind == "train"
			main.panels.haste.line(dock, j, "%s %s %d  " % ["征兵" if j.kind == "train" else "疗伤", G.get_cfg("troops", j.target).name, int(j.count)])
	var h := UI.row(dock)
	h.add_child(UI.fit(UI.title(title(line, int(c.rank), first(c)), 42, Color("f3dfae")), 560))
	UI.spacer(h)
	h.add_child(UI.label("伤兵 %s" % UI.num(p.wounded[line]), 28, RED if int(p.wounded[line]) else UI.DIM))
	dock.add_child(UI.label("克制%s，伤害 +%d%%。被%s所克。" % [G.get_cfg("troops", t.counter).name, int(t.bonus), G.cfg.troops.filter(func(x): return x.counter == line)[0].name], 28, UI.DIM, true))
	var most := int(e.reserveCap) - total
	var cost := {}
	for k in t.cost:
		most = mini(most, G.have(k) / int(t.cost[k]))
		cost[k] = int(t.cost[k]) * 100
	most = maxi(most, 0)
	var each := UI.row(dock)
	each.add_child(UI.label("每征 100 人", 28, UI.BRONZE))
	each.add_child(UI.amounts(cost, true))
	var heal := float(G.effect("clinic").healRate) * (100 + int(p.get("city", {}).get("bonuses", {}).get("clinic", 0))) / 100.0
	if hurt > 0:
		dock.add_child(UI.label("每秒治疗 %s" % String.num(heal, 2), 28, UI.DIM))
	var r := UI.row(dock)
	for n in [100, 500, most]:
		r.add_child(UI.wide(UI.button("征 %d" % n if n != most else "最多 %d" % n, func(): await G.req("troop.train", {"troop": line, "count": n}), n == most, not training and n > 0 and n <= most)))
	dock.add_child(UI.button("治疗全部伤兵（粮食 %d）" % (hurt * int(G.cfg.rules.healFood)) if hurt else "暂无伤兵", func(): await G.req("troop.heal"), true, hurt > 0))

func _promote() -> void:
	var j := _job()
	if not j.is_empty():
		main.panels.haste.line(dock, j, "%s  " % main.panels.haste.title_of(j))
	var rank: int = pick.rank
	var c := of(line)
	var s := _state(line, rank, pick.branch)
	var x := card(line, rank, pick.branch)
	var h := UI.row(dock, 22)
	var pic := UI.art(Crest.path(line, rank, pick.branch), 190)
	if s == "shut":
		pic.modulate = Color(0.62, 0.59, 0.55)
	h.add_child(pic)
	var v := UI.col(h, 6)
	var top := UI.row(v)
	top.add_child(UI.fit(UI.title(title(line, rank, pick.branch), 40, Color("f3dfae")), 540))
	UI.spacer(top)
	if s in ["now", "done"]:
		top.add_child(UI.label("现役" if s == "now" else "已获得", 28, UI.GREEN.lightened(0.2)))
	v.add_child(UI.label(x.note, 27, UI.DIM, true))
	var step := float(G.cfg.corps.step)
	var gain := UI.row(v, 12)
	gain.add_child(UI.label("武谋统", 28, UI.BRONZE.lightened(0.2)))
	if s in ["now", "done"] or rank <= int(c.rank):
		gain.add_child(UI.label("+%s%%" % _pct(step * (rank - 1)), 30, Color("f3dfae")))
	else:
		gain.add_child(UI.label("+%s%%" % _pct(step * (int(c.rank) - 1)), 30, UI.DIM))
		gain.add_child(UI.label("→", 30, UI.BRONZE))
		gain.add_child(UI.label("+%s%%" % _pct(step * (rank - 1)), 32, UI.GREEN.lightened(0.3)))
	if pick.branch != "":
		var b := branch_of(line, pick.branch)
		v.add_child(UI.label("%s：%s" % [b.name, b.trait], 27, Color("e8b96a"), true))
	if s in ["now", "done"]:
		if c.get("both", false) and rank >= split():
			dock.add_child(UI.label("双分支均已解锁，编队时每位武将可任选其一。", 27, UI.DIM, true))
		return
	var need := HFlowContainer.new()
	need.add_theme_constant_override("h_separation", 10)
	need.add_theme_constant_override("v_separation", 8)
	dock.add_child(need)
	for n in [] if unsettled(c) and rank <= int(c.rank) else _needs(line, rank):
		need.add_child(main.panels.academy._chip(n[0], null, n[1], n[2]))
	if s == "busy":
		return
	var price := _price(line, rank)
	var f := UI.row(dock, 20)
	var left := UI.col(f, 6)
	left.add_child(UI.amounts(price.cost, true))
	var why := ""
	var mine := _next(c, rank, pick.branch)
	if not mine:
		why = "需先解锁该分支" if rank > split() and int(c.rank) >= split() and not _opened(c, pick.branch) else "需逐级进阶"
	elif not j.is_empty() and not unsettled(c):
		why = "当前训练完成后才可继续进阶"
	left.add_child(UI.label(why if why != "" else "已达条件，选择后立即生效；另一分支可后续解锁" if unsettled(c) else "工期 %s" % UI.duration(G.ms(price.seconds)), 27, RED if why != "" else UI.DIM))
	var args := {"troop": line}
	if rank == split():
		args.branch = pick.branch
	var go := UI.button("选择该分支" if unsettled(c) and rank <= int(c.rank) else "解锁该分支" if rank <= int(c.rank) else "进阶", func(): await G.req("corps.promote", args), true, s == "open" and (j.is_empty() or unsettled(c)) and UI.affordable(price.cost))
	go.custom_minimum_size = Vector2(230, 100)
	go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	f.add_child(go)

func _pct(n: float) -> String:
	return str(int(n)) if n == floorf(n) else "%.1f" % n
