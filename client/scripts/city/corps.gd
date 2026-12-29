class_name Corps extends Node
## 四营：训练、晋升、队列、伤兵四页共用一窗。上列四营，页内各块高度固定，换兵种、换等级都不推动别处。
var main
const ROMAN := ["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"]
const RED := Color("e08a72")
const GOLD := Color("f3dfae")
const TABS := [["train", "训练"], ["promote", "晋升"], ["queue", "队列"], ["heal", "伤兵"]]
var camp := "barracks"
var tab := "train"
var troop := "shield"
var tier := 1 ## 训练的等级，或晋升的目标
var from := 1 ## 晋升的原等级
var amount := -1 ## 负数为尚未拨动，取最多
var page: Control

# ---- 各处共用：名号、等级、库存 ----
static func parse(unit: String) -> Array:
	var cut := unit.length()
	while cut > 0 and unit[cut - 1].is_valid_int():
		cut -= 1
	return [unit.left(cut), int(unit.substr(cut))]

static func title(kind: String, level_: int) -> String:
	return "%s %s" % [Lang.say(G.get_cfg("troops", kind).name), ROMAN[clampi(level_, 1, 10) - 1]]

static func unit_name(unit: String) -> String:
	var x := parse(unit)
	return title(x[0], x[1])

static func camp_of(kind: String) -> Dictionary:
	return G.find(G.cfg.camps, G.get_cfg("troops", kind).camp)

## 一支兵的等级：各级按人数加权。
static func level(mix: Dictionary) -> int:
	var n := 0
	var sum := 0
	for k in mix:
		n += int(mix[k])
		sum += int(k) * int(mix[k])
	return maxi(1, roundi(float(sum) / n)) if n else 1

static func stock(kind: String) -> int:
	var n := 0
	for i in 10:
		n += int(G.player.troops.get(kind + str(i + 1), 0))
	return n

## 此级尚欠什么：[字样, 前往]；空为已开放。
static func lack(c: Dictionary, level_: int) -> Array:
	var b := G.get_cfg("buildings", c.id)
	if G.keep() < int(b.unlock):
		return ["主城%d级开放" % int(b.unlock), "keep", ""]
	if int(G.player.buildings[c.id]) < int(c.gates[level_ - 1].level):
		return ["%s%d级解锁" % [Lang.say(c.name), int(c.gates[level_ - 1].level)], c.id, ""]
	for i in level_:
		var t = c.gates[i].tech
		if t != null and not t in G.player.techs:
			return ["需研究「%s」" % Lang.say(G.get_cfg("techs", t).name), "", t]
	return []

static func best(kind: String) -> int:
	var c := camp_of(kind)
	var n := 1
	while n < 10 and lack(c, n + 1).is_empty():
		n += 1
	return n

## 战报摘要里的一军：code 形如 "horse3,shield10"；旧战报末尾或带一字母。
static func roll(code: String) -> String:
	var names := PackedStringArray()
	for x in code.split(","):
		names.append(unit_name(x.rstrip("ab") if x[-1] in ["a", "b"] else x))
	return (", " if Lang.en else "、").join(names)

static func job(id: String) -> Dictionary:
	for j in G.player.queues:
		if j.get("camp", "") == id:
			return j
	return {}

static func rates(id: String) -> Dictionary:
	return G.player.get("city", {}).get("camps", {}).get(id, {"batch": 0, "haste": 0, "elite": 0, "thrift": 0})

## 练成 n 人（或自 old 级晋升）的花费与工期（毫秒）。
static func price(kind: String, to: int, n: int, old := 0) -> Dictionary:
	var ts: Array = G.get_cfg("troops", kind).tiers
	var r := rates(G.get_cfg("troops", kind).camp)
	var cost := {}
	for k in ts[to - 1].cost:
		var each := float(ts[to - 1].cost[k]) - (float(ts[old - 1].cost.get(k, 0)) if old else 0.0)
		var sum := ceili(each * n * (100 - float(r.thrift)) / 100.0 - 0.0001)
		if sum > 0:
			cost[k] = sum
	var haste := float(r.haste) + (float(r.elite) if to >= int(G.cfg.rules.training.elite) else 0.0)
	var seconds := (float(ts[to - 1].seconds) - (float(ts[old - 1].seconds) if old else 0.0)) * n
	return {"cost": cost, "ms": G.ms(ceili(seconds * 100 / (100 + haste)))}

static func afford(kind: String, to: int, most: int, old := 0) -> int:
	var one: Dictionary = price(kind, to, 1000, old).cost
	for k in one:
		most = mini(most, floori(G.have(k) * 1000.0 / maxf(float(one[k]), 1)))
	return maxi(most, 0)

static func forces() -> int:
	var n := 0
	for pool in [G.player.troops, G.player.wounded]:
		for k in pool:
			n += int(pool[k])
	for j in G.player.queues:
		if j.kind in ["train", "heal", "corps"]:
			n += int(j.count)
	return n

## 哪一种兵此刻便可成批晋升；没有则为空。
func ready_line() -> String:
	if G.keep() < 4:
		return ""
	for t in G.cfg.troops:
		if not lack(camp_of(t.id), 1).is_empty() or not job(t.camp).is_empty():
			continue
		var top := best(t.id)
		for i in range(1, top):
			if int(G.player.troops.get(t.id + str(i), 0)) >= 200 and afford(t.id, top, 200, i) >= 200:
				return t.id
	return ""

# ---- 页面 ----
## unit 可为兵营、兵种或带级兵种。
func open(what := "", to := "train") -> void:
	if G.keep() < 4:
		UI.toast("主城 4 级后可训练士兵。此前收取物资时会自动补充少量乡勇")
		return
	tab = to
	if to == "promote" and what == "":
		what = ready_line()
	var kind := parse(what)[0] as String
	if G.find(G.cfg.camps, what).size():
		_choose(G.find(G.cfg.camps, what).troops[0])
	elif G.find(G.cfg.troops, kind).size():
		_choose(kind)
	else:
		_choose(troop)
	page = UI.page("兵营", "barracks", _build, 0.085)

func _choose(kind: String) -> void:
	troop = kind
	camp = camp_of(kind).id
	tier = best(kind)
	amount = -1
	from = 1
	for i in range(1, tier):
		if int(G.player.troops.get(kind + str(i), 0)) > 0:
			from = i
			break

func _again() -> void:
	UI.refresh_modal(true)

func _build(b: VBoxContainer) -> void:
	b.add_theme_constant_override("separation", 12)
	UI.tabs(b, TABS.map(func(x): return [x[0], x[1], x[0] == "promote" and tab != "promote" and ready_line() != ""]), tab, func(k):
		tab = k
		amount = -1)
	match tab:
		"queue": _queue(b)
		"heal": _heal(b)
		_: _drill(b)

func _camps(b: Node) -> void:
	var r := UI.row(b, 6)
	for c in G.cfg.camps:
		var why := lack(c, 1)
		var x := UI.button(c.name if why.is_empty() else "%s\n%s" % [Lang.say(c.name), Lang.say(why[0])], func():
			if not why.is_empty():
				UI.toast("%s：%s" % [Lang.say(c.name), Lang.say(why[0])])
				return
			_choose(c.troops[0])
			_again())
		x.custom_minimum_size = Vector2(0, 96)
		x.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		x.size_flags_stretch_ratio = 1.0
		x.clip_text = true
		x.add_theme_font_size_override("font_size", (24 if Lang.en else 32) if why.is_empty() else 22)
		for k in ["normal", "hover"]:
			x.add_theme_stylebox_override(k, UI.skin("tab_on" if c.id == camp else "tab", 8))
		if not why.is_empty():
			x.modulate = Color(0.7, 0.68, 0.65)
		r.add_child(x)

func _drill(b: Node) -> void:
	_camps(b)
	var up := tab == "promote"
	_field(b, up)
	if up:
		_strip(b, "原等级", from, true)
	_strip(b, "目标等级" if up else "兵种等级", tier, false)
	_detail(b, up)
	_order(b, up)

## 上半幅：左列兵种，中为方阵，右上委任之将。
func _field(b: Node, up: bool) -> void:
	var f := Control.new()
	f.custom_minimum_size.y = (400 if up else 470) + clampf(UI.root.size.y - 2060, 0, 260) # 屏幕高则方阵大
	f.clip_contents = true
	b.add_child(f)
	var ground := UI.image(UI.wash([Color(0.05, 0.036, 0.026, 0.05), Color(0.05, 0.036, 0.026, 0.55)], [0.3, 1.0]))
	ground.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	f.add_child(ground)
	var ranks := Control.new()
	UI.cover(ranks)
	ranks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ranks.draw.connect(_parade.bind(ranks, up))
	f.add_child(ranks)
	var kinds: Array = G.find(G.cfg.camps, camp).troops
	for i in kinds.size():
		var id: String = kinds[i]
		var c := UI.cell(Crest.path(id, best(id)), G.get_cfg("troops", id).name, Vector2(150, 0), id == troop, "", func():
			_choose(id)
			_again())
		c.position = Vector2(0, 4 + i * 130)
		c.size = Vector2(150, 124)
		f.add_child(c)
	var hero: String = G.player.get("stations", {}).get(camp, "")
	var post := UI.button("" if hero != "" else "委任" if Lang.en else "委任武将", func(): main.panels.build.post(camp))
	post.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	post.offset_left = -156
	post.offset_top = 4
	post.offset_right = 0
	post.offset_bottom = 160
	post.clip_text = true
	post.add_theme_font_size_override("font_size", 28)
	f.add_child(post)
	if hero != "":
		var face := UI.face(hero, Vector2(136, 140))
		face.position = Vector2(10, 8)
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		post.add_child(face)
	var r := rates(camp)
	var say := UI.label("单次上限 %s\n训练速度 +%d%%\n训练消耗 -%d%%" % [UI.num(r.batch), int(r.haste), int(r.thrift)], 25, UI.TEXT)
	say.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	say.offset_left = -300
	say.offset_right = -4
	say.offset_top = 168
	say.offset_bottom = 290
	say.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UI.outline(say, 8)
	f.add_child(say)

func _parade(c: Control, up: bool) -> void:
	var s := c.size
	if up:
		for k in 2:
			var lv := from if k == 0 else tier
			_figure(c, Crest.portrait(troop, lv), Vector2(s.x * (0.33 if k == 0 else 0.62), s.y - 16), s.y * (0.72 if k == 0 else 0.86), 1.0)
		var o := Vector2(s.x * 0.475, s.y * 0.55)
		c.draw_colored_polygon(PackedVector2Array([o + Vector2(-26, -12), o + Vector2(4, -12), o + Vector2(4, -32), o + Vector2(38, 0), o + Vector2(4, 32), o + Vector2(4, 12), o + Vector2(-26, 12)]), Color("e6b85c"))
		return
	var pic := Crest.portrait(troop, tier)
	var wagon := troop in Crest.ENGINES
	var shut := not lack(G.find(G.cfg.camps, camp), tier).is_empty()
	for row in 3:
		var n: int = [2, 2, 1][row] if wagon else [6, 5, 4][row]
		for i in n:
			var x: float = s.x * 0.47 + (i - (n - 1) / 2.0) * s.x * ([0.3, 0.36, 0.1] if wagon else [0.095, 0.115, 0.14])[row]
			_figure(c, pic, Vector2(x, s.y * [0.56, 0.75, 0.97][row]), s.y * [0.42, 0.52, 0.66][row], ([0.55, 0.75, 1.0][row]) * (0.4 if shut else 1.0))

func _figure(c: Control, t: Texture2D, foot: Vector2, high: float, light: float) -> void:
	var k := minf(high / t.get_height(), high * 1.25 / t.get_width())
	var z := t.get_size() * k
	c.draw_set_transform(foot, 0, Vector2(1, 0.22))
	c.draw_circle(Vector2.ZERO, z.x * 0.42, Color(0, 0, 0, 0.4))
	c.draw_set_transform(Vector2.ZERO)
	c.draw_texture_rect(t, Rect2(foot - Vector2(z.x / 2, z.y), z), false, Color(light, light, light))

## 一至十级一字排开，级下是现有人数；未解锁者压暗。
func _strip(b: Node, text: String, now: int, old: bool) -> void:
	b.add_child(UI.label(text, 26, UI.BRONZE))
	var r := UI.row(b, 4)
	var c: Dictionary = G.find(G.cfg.camps, camp)
	for i in range(1, 11):
		var shut := not lack(c, i).is_empty()
		var n := int(G.player.troops.get(troop + str(i), 0))
		var x := Button.new()
		x.custom_minimum_size = Vector2(0, 92)
		x.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		x.mouse_filter = Control.MOUSE_FILTER_PASS
		for k in ["normal", "hover", "pressed"]:
			x.add_theme_stylebox_override(k, UI.skin("slab_hot" if i == now else "slab", 6))
		x.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		for l in [[UI.title(ROMAN[i - 1], 32, GOLD if i == now else UI.TEXT), 6, 46], [UI.label(UI.num(n), 22, UI.BRONZE.lightened(0.2) if n else UI.DIM), 52, 86]]:
			l[0].set_anchors_preset(Control.PRESET_TOP_WIDE)
			l[0].offset_top = l[1]
			l[0].offset_bottom = l[2]
			UI.center(l[0])
			x.add_child(l[0])
		if shut:
			x.modulate = Color(0.5, 0.48, 0.46)
		UI.juice(x, "tab")
		x.pressed.connect(func():
			if old:
				from = i
			else:
				tier = i
			amount = -1
			_again())
		r.add_child(x)

func _detail(b: Node, up: bool) -> void:
	var t := G.get_cfg("troops", troop)
	var box := UI.slot(UI.card(b, UI.BRONZE), 246, 8)
	var h := UI.row(box)
	h.add_child(UI.title("%s → %s" % [title(troop, from), ROMAN[tier - 1]] if up else title(troop, tier), 40, GOLD))
	UI.spacer(h)
	h.add_child(UI.label("拥有 %s" % UI.num(G.player.troops.get(troop + str(from if up else tier), 0)), 28, UI.DIM))
	box.add_child(UI.fit(UI.label(t.role, 27, UI.DIM), 920))
	var g := UI.grid(box, 3, 4)
	var x: Dictionary = t.tiers[tier - 1]
	var was: Dictionary = t.tiers[from - 1]
	for k in [["攻击", "atk"], ["防御", "def"], ["生命", "hp"], ["行军速度", "speed"], ["负重", "load"], ["攻击距离", "range"]]:
		var r := UI.row(g, 8)
		r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.add_child(UI.label(k[0], 27, UI.BRONZE))
		r.add_child(UI.label("%d" % int(x[k[1]]), 29))
		if up and int(x[k[1]]) > int(was[k[1]]):
			r.add_child(UI.label("+%d" % (int(x[k[1]]) - int(was[k[1]])), 25, UI.GREEN.lightened(0.3)))
	var step := 3 if tier >= 10 else 2 if tier >= 7 else 1 if tier >= 4 else 0
	var gain := PackedStringArray()
	for k in t.skill.mods:
		gain.append("%s %d%%" % [Lang.say(UI.nm(k)), int(t.skill.mods[k][step])])
	box.add_child(UI.fit(UI.label("%s：%s（%s）" % [Lang.say(t.skill.name), Lang.say(t.skill.text), " ".join(gain)], 26, Color("e8b96a")), 920))

func _order(b: Node, up: bool) -> void:
	var c: Dictionary = G.find(G.cfg.camps, camp)
	var why := lack(c, tier)
	var j := job(camp)
	var most := int(rates(camp).batch)
	var note := ""
	if up:
		var have := _idle(troop, from)
		most = mini(most, have)
		note = "目标等级须高于原等级" if tier <= from else "没有可晋升的士兵" if have <= 0 else ""
		if note != "":
			most = 0
	else:
		var room := int(G.effect("levy").reserveCap) - forces()
		most = mini(most, room)
		note = "兵员已达上限，请升级征兵处" if room <= 0 else ""
	most = maxi(most, 0)
	var can := afford(troop, tier, most, from if up else 0) if most > 0 else 0
	if note == "" and can <= 0:
		note = "物资不足"
	var s := {"n": clampi(can if amount < 0 else amount, 0, most)}
	var n_l := UI.title("", 38, GOLD)
	n_l.custom_minimum_size.x = 150
	n_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var sl := HSlider.new()
	sl.max_value = maxi(most, 1)
	sl.step = 1
	sl.editable = most > 0
	sl.custom_minimum_size.y = 76
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.add_theme_stylebox_override("slider", UI.skin("bar", 8))
	for k in ["grabber_area", "grabber_area_highlight"]:
		sl.add_theme_stylebox_override(k, UI.fill("gold"))
	for k in ["grabber", "grabber_highlight"]:
		sl.add_theme_icon_override(k, UI.knob())
	var r := UI.row(b, 14)
	var minus := UI.button("－", func(): sl.value -= maxi(1, most / 20))
	var plus := UI.button("＋", func(): sl.value += maxi(1, most / 20))
	r.add_child(minus)
	r.add_child(sl)
	r.add_child(plus)
	r.add_child(n_l)
	var pay := UI.slot(b, 104, 0)
	# 队列占用时，此处换作进度；高度不变
	var line := UI.slot(b, 76, 0)
	if not j.is_empty():
		main.panels.haste.line(line, j, main.panels.haste.title_of(j) + "  ")
	elif not why.is_empty():
		line.add_child(UI.label(why[0], 28, RED))
	else:
		line.add_child(UI.label(note, 28, RED))
	var args := func() -> Dictionary: return {"from": troop + str(from), "unit": troop + str(tier), "count": s.n} if up else {"unit": troop + str(tier), "count": s.n}
	var type := "troop.promote" if up else "troop.train"
	var quick := UI.button("", func(): await _rush(type, args.call()))
	var go := UI.button("", func():
		if not why.is_empty():
			UI.close_all()
			if why[2] != "":
				main.panels.academy.open(why[2])
			else:
				main.panels.building(why[1])
		elif await G.req(type, args.call()) != null:
			amount = -1
			Sfx.play("build"), true)
	for x in [quick, go]:
		x.custom_minimum_size.y = 116
		x.add_theme_font_size_override("font_size", 32)
	UI.share(b, [quick, go])
	var show_ := func():
		n_l.text = str(int(s.n))
		var p := price(troop, tier, s.n, from if up else 0) if tier > from or not up else {"cost": {}, "ms": 0.0}
		UI.clear(pay)
		var f := UI.amounts(p.cost, true)
		pay.add_child(f)
		var ok: bool = s.n > 0 and j.is_empty() and why.is_empty() and UI.affordable(p.cost)
		var writs := _writs(p.ms)
		quick.text = "立即完成" + ("\n" + (Lang.say("免费") if writs.is_empty() else Lang.say("加速令 ×%d") % _sum(writs)) if ok and writs != {"short": 1} else "")
		quick.disabled = not ok or writs == {"short": 1}
		go.text = "前往解锁" if not why.is_empty() else "%s\n%s" % [Lang.say("晋升" if up else "训练"), UI.duration(p.ms)] if s.n > 0 else ("晋升" if up else "训练")
		go.disabled = not ok and why.is_empty()
	sl.value = s.n
	sl.value_changed.connect(func(v):
		s.n = int(v)
		amount = s.n
		show_.call())
	show_.call()

static func _sum(d: Dictionary) -> int:
	return d.values().reduce(func(a, x): return a + int(x), 0)

## 在外的队伍所带之兵不能动，余者可晋升。
static func _idle(kind: String, lv: int) -> int:
	var n := int(G.player.troops.get(kind + str(lv), 0))
	for t in G.player.teams.values():
		if G.away(t.teamId):
			for i in t.arms.size():
				if t.arms[i] == kind:
					n -= int(t.mix[i].get(str(lv), 0))
	return maxi(n, 0)

## 立即完成要用哪些加速令；空为免费，{"short": 1} 为不够。
func _writs(ms: float) -> Dictionary:
	if ms <= G.ms(G.cfg.rules.freeSeconds):
		return {}
	var p: Dictionary = main.panels.haste.plan(ms)
	var got := 0.0
	var out := {}
	for w in G.cfg.rules.writs:
		got += p[w.id] * float(w.seconds)
		if p[w.id]:
			out[w.id] = int(p[w.id])
	return out if ms - G.ms(got) <= G.ms(G.cfg.rules.freeSeconds) else {"short": 1}

func _rush(type: String, args: Dictionary) -> void:
	var origin := camp
	if await G.req(type, args) == null:
		return
	if camp == origin:
		amount = -1
	var j := job(origin)
	if j.is_empty() or j.target != args.unit:
		return
	var w := _writs(main.panels.haste.left(j))
	if w == {"short": 1}:
		return
	if not w.is_empty() and await G.req("queue.speed", {"queueId": j.id, "items": w}) == null:
		return
	if not G.find(G.player.queues, j.id).is_empty():
		if await G.req("queue.finish", {"queueId": j.id}) == null:
			return
	Sfx.play("level")
	UI.toast("%s +%d" % [unit_name(args.unit), int(args.count)])

# ---- 队列 ----
func _queue(b: Node) -> void:
	for c in G.cfg.camps:
		var v := UI.slot(UI.card(b, UI.BRONZE if not job(c.id).is_empty() else UI.EDGE), 190)
		var why := lack(c, 1)
		var j := job(c.id)
		var kind: String = parse(j.target)[0] if not j.is_empty() else c.troops[0]
		var r := UI.row(v, 18)
		var pic := UI.art(Crest.path(kind, parse(j.target)[1] if not j.is_empty() else best(kind)), 180)
		if j.is_empty():
			pic.modulate = Color(0.6, 0.58, 0.55)
		r.add_child(pic)
		var x := UI.wide(UI.col(r, 8)) as VBoxContainer
		x.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		x.add_child(UI.title(c.name, 34, GOLD))
		if not j.is_empty():
			x.add_child(UI.label("%s ×%s" % [Lang.say("晋升 %s" if j.kind == "corps" else "训练 %s") % unit_name(j.target), UI.num(j.count)], 28))
			main.panels.haste.line(x, j, "")
			var stop := UI.button("取消", func(): _cancel(j))
			stop.size_flags_vertical = Control.SIZE_SHRINK_END
			r.add_child(stop)
		elif not why.is_empty():
			x.add_child(UI.label(why[0], 28, UI.DIM))
		else:
			x.add_child(UI.label("空闲", 28, UI.DIM))
			var go := UI.button("训练", func():
				_choose(c.troops[0])
				tab = "train"
				_again(), true)
			go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			r.add_child(go)
	_total(b)

func _cancel(j: Dictionary) -> void:
	UI.modal("取消队列", func(b):
		b.add_child(UI.label("取消后返还物资，晋升中的士兵回到原等级。", 32, UI.TEXT, true))
		b.add_child(UI.button("确认取消", func():
			UI.close_modal()
			await G.req("city.cancel", {"queueId": j.id}), true)), 0.4)

func _total(b: Node) -> void:
	var cap := int(G.effect("levy").reserveCap)
	var n := forces()
	var v := UI.card(b)
	var r := UI.row(v)
	r.add_child(UI.label("总兵力", 32, UI.BRONZE))
	UI.spacer(r)
	r.add_child(UI.title("%s / %s" % [UI.num(n), UI.num(cap)], 36, GOLD))
	v.add_child(UI.bar(n, cap))
	v.add_child(UI.label("包含在册、伤兵与训练中的士兵。升级征兵处可提高上限。", 26, UI.DIM, true))

# ---- 伤兵 ----
func _heal(b: Node) -> void:
	var beds := int(G.effect("clinic").beds)
	var hurt := _sum(G.player.wounded)
	var top := UI.card(b, UI.BRONZE)
	var r := UI.row(top)
	r.add_child(UI.label("伤兵", 32, UI.BRONZE))
	UI.spacer(r)
	r.add_child(UI.title("%s / %s" % [UI.num(hurt), UI.num(beds)], 36, GOLD if hurt < beds else RED))
	top.add_child(UI.bar(hurt, beds))
	top.add_child(UI.label("超出容量的伤兵会阵亡。升级伤兵营可提高容量与治疗速度。", 26, UI.DIM, true))
	var busy := {}
	for j in G.player.queues:
		if j.kind == "heal":
			busy = j
	var line := UI.slot(top, 80)
	if not busy.is_empty():
		main.panels.haste.line(line, busy, "治疗 %s 人  " % UI.num(busy.count))
	else:
		line.add_child(UI.label("治疗队列空闲", 28, UI.DIM))
	var all := _cure(G.player.wounded)
	top.add_child(UI.amounts({"food": all.food}, true) if hurt else UI.label("暂无伤兵", 28, UI.DIM))
	UI.dock(b).add_child(UI.button("全部治疗（%s）" % UI.duration(all.ms) if hurt else "全部治疗", func(): await G.req("troop.heal"), true, hurt > 0 and busy.is_empty() and G.have("food") >= all.food))
	var units: Array = G.player.wounded.keys()
	units.sort_custom(func(x, y): return parse(x)[1] > parse(y)[1])
	for id in units:
		var one := _cure({id: G.player.wounded[id]})
		var row := UI.row(UI.card(b), 16)
		row.add_child(UI.art(Crest.path(parse(id)[0], parse(id)[1]), 110))
		var v := UI.wide(UI.col(row, 4)) as VBoxContainer
		v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		v.add_child(UI.label("%s  %s" % [unit_name(id), UI.num(G.player.wounded[id])], 32))
		v.add_child(UI.label("粮食 %s　%s" % [UI.num(one.food), UI.duration(one.ms)], 26, UI.DIM))
		var go := UI.button("治疗", func(): await G.req("troop.heal", {"units": {id: int(G.player.wounded[id])}}), false, busy.is_empty() and G.have("food") >= one.food)
		go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(go)

func _cure(units: Dictionary) -> Dictionary:
	var load_ := 0.0
	for id in units:
		load_ += int(units[id]) * (1 + (parse(id)[1] - 1) * float(G.cfg.rules.training.tierHeal))
	var speed := 1.0 + float(G.player.get("city", {}).get("bonuses", {}).get("clinic", 0)) / 100
	return {"food": ceili(load_ * float(G.cfg.rules.healFood)), "ms": G.ms(ceili(ceili(load_ / float(G.effect("clinic").healRate)) / speed))}

# ---- 兵营详情 ----
func about(id: String) -> void:
	var c: Dictionary = G.find(G.cfg.camps, id)
	UI.modal(c.name, func(b):
		b.add_child(UI.label(main.panels.build.BLURB[id], 30, UI.DIM, true))
		if c.counter.size():
			b.add_child(UI.label("克制%s，伤害 +%d%%" % [(", " if Lang.en else "、").join(c.counter.map(func(x): return Lang.say(G.find(G.cfg.camps, x).arm))), int(G.get_cfg("troops", c.troops[0]).bonus)], 30, UI.GREEN.lightened(0.25), true))
		var foes: Array = G.cfg.camps.filter(func(x): return id in x.counter)
		if foes.size():
			b.add_child(UI.label("被%s克制" % (", " if Lang.en else "、").join(foes.map(func(x): return Lang.say(x.arm))), 30, RED, true))
		for k in c.troops:
			var t := G.get_cfg("troops", k)
			var r := UI.row(UI.card(b, UI.BRONZE), 18)
			r.add_child(UI.art(Crest.path(k, best(k)), 170))
			var v := UI.wide(UI.col(r, 6)) as VBoxContainer
			v.add_child(UI.title(t.name, 38, GOLD))
			v.add_child(UI.label(t.role, 28, UI.DIM, true))
			v.add_child(UI.label("%s：%s" % [Lang.say(t.skill.name), Lang.say(t.skill.text)], 28, Color("e8b96a"), true))
			v.add_child(UI.label("现有 %s" % UI.num(stock(k)), 28, UI.TEXT))
		b.add_child(UI.label("解锁条件", 30, UI.BRONZE))
		var g := UI.grid(b, 2, 8)
		for x in c.gates:
			var ok := lack(c, int(x.tier)).is_empty()
			g.add_child(UI.wide(UI.label("%s　%s%s" % [ROMAN[int(x.tier) - 1], Lang.say("兵营 %d 级" % int(x.level)), "" if x.tech == null else " · " + Lang.say(G.get_cfg("techs", x.tech).name)], 27, UI.GREEN.lightened(0.25) if ok else UI.DIM)))
		b.add_child(UI.button("前往训练", func():
			UI.close_modal()
			open(id), true, lack(c, 1).is_empty())), 0.84)
