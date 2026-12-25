extends Node
## 编队与出征选队。
var main

func team(id: String) -> void:
	var t: Dictionary = G.player.teams.get(id, {})
	var s := {"ids": t.get("heroIds", []).duplicate(), "f": t.get("formation", "wedge"), "b": {}}
	var old: Array = t.get("branches", [null, null, null])
	for i in s.ids.size():
		s.b[s.ids[i]] = old[i]
	UI.modal("编成第%s队" % id, func(b):
		var limit := int(G.effect("drill").command)
		var used := 0
		var r := UI.row(b)
		for i in 3:
			var v := UI.col(r, 6)
			if i < s.ids.size():
				var c := G.get_cfg("heroes", s.ids[i])
				used += int(c.command)
				v.add_child(UI.hero_card(s.ids[i], Vector2(290, 400), "主将" if i == 0 else ""))
				v.add_child(UI.fit(UI.label(c.name, 26), 290))
				_arm(v, s, s.ids[i])
				v.add_child(UI.button("撤下", func():
					s.ids.remove_at(i)
					UI.refresh_modal(true)))
			else:
				var e := Panel.new()
				e.custom_minimum_size = Vector2(290, 400)
				e.add_theme_stylebox_override("panel", UI.skin("tab"))
				v.add_child(e)
				# 空位与有人时同高，上阵、撤下都不推挤下方
				v.add_child(UI.label(" ", 26))
				var gap := UI.label(" ", 25)
				gap.custom_minimum_size.y = _arm_high()
				v.add_child(gap)
				var none := UI.button("撤下", Callable(), false, false)
				none.modulate.a = 0
				v.add_child(none)
		var force := UI.row(b)
		force.custom_minimum_size.y = 64
		force.add_child(UI.label("统御 %d / %d" % [used, limit], 30, UI.TEXT if used <= limit else Color("d2705c")))
		UI.spacer(force)
		if s.ids.size() == 3 and used <= limit:
			force.add_child(UI.label("战力", 30, UI.BRONZE))
			_gauge(force, id, s)
		var ties := UI.slot(b, 84, 2)
		for x in G.cfg.bonds:
			if s.ids.filter(func(i): return G.hero_base(i) in x.heroIds).size() >= int(x.need):
				ties.add_child(UI.label("羁绊「%s」已激活：全队%s +%d%%" % [x.name, UI.nm(x.stat), int(x.bonus)], 28, UI.GREEN))
		var fr := UI.row(b, 8)
		for f in G.cfg.formations:
			var fb := UI.button("%s\n%s+%d%%" % [f.name, UI.nm(f.stat), int(f.bonus)], func():
				s.f = f.id
				UI.refresh_modal(true), s.f == f.id)
			fb.add_theme_font_size_override("font_size", 27)
			fb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			fr.add_child(fb)
		var a := UI.row(b)
		a.add_child(UI.button("一键上阵", func():
			s.ids = _best(id, limit)
			UI.refresh_modal(true)))
		a.add_child(UI.button("保存编队", func():
			if await G.save_team(id, s.ids, s.f, s.ids.map(func(h): return s.b.get(h))):
				UI.close_modal(), true, s.ids.size() == 3 and used <= limit))
		if G.player.teams.has(id):
			b.add_child(UI.button("沙盘推演", func(): main.panels.lab.open(id)))
		b.add_child(UI.label("点选武将上阵", 28, UI.DIM))
		var g := GridContainer.new()
		g.columns = 3
		b.add_child(g)
		var bases: Array = s.ids.map(G.hero_base)
		for hid in G.sorted_heroes():
			var other := G.hero_team(hid)
			if other != "" and other != id:
				continue
			# 已上阵的留在原位盖印，再点即撤下；名册不因选人而重排
			var on: bool = hid in s.ids
			var tile = preload("res://scripts/heroes/heroes.gd").hero_tile(hid, func():
				if on:
					s.ids.erase(hid)
					UI.refresh_modal(true)
				elif G.hero_base(hid) in bases:
					UI.toast("同一武将不能重复上阵")
				elif s.ids.size() < 3:
					s.ids.append(hid)
					UI.refresh_modal(true), Vector2(290, 418))
			if on:
				UI.stamp(tile, "已上阵")
			g.add_child(tile), 0.9)

func _arm_high() -> float:
	return 104.0 if G.player.corps.values().any(func(x): return x.get("both", false)) else 40.0

## 该将所带之兵：两支俱开时是一枚可换的按钮，否则只写名号。
func _arm(v: Node, s: Dictionary, hero: String) -> void:
	var troop: String = G.get_cfg("heroes", hero).troop
	var c := Corps.of(troop)
	if not c.get("both", false):
		var l := UI.fit(UI.label(Corps.title_of(hero), 25, UI.BRONZE), 290)
		# 与旁边可换支的按钮同高，下面的「撤下」方能齐平
		l.custom_minimum_size.y = _arm_high()
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		v.add_child(l)
		return
	var now := Corps.fielded(hero, s.b.get(hero))
	var b := UI.button("%s ⇄" % Corps.card(troop, int(c.rank), now).name, func():
		s.b[hero] = "b" if now == "a" else "a"
		var x := Corps.branch_of(troop, s.b[hero])
		UI.toast("%s：%s" % [x.name, x.trait])
		UI.refresh_modal(true))
	b.custom_minimum_size = Vector2(290, 104)
	b.icon = Crest.portrait(troop, int(c.rank), now)
	b.add_theme_constant_override("icon_max_width", 56)
	b.add_theme_font_size_override("font_size", 20 if Lang.en else 28)
	b.clip_text = true
	v.add_child(b)

## 试排的阵容由服务器估量；同一阵容只问一次。
func _gauge(r: Node, id: String, s: Dictionary) -> void:
	var arms: Array = s.ids.map(func(h): return s.b.get(h))
	var key := str(s.ids, s.f, arms)
	if s.get("asked", "") != key:
		var d = await G.req("power.team", {"teamId": id, "heroIds": s.ids.duplicate(), "formation": s.f, "branches": arms}, true)
		if d == null:
			return
		s.asked = key
		s.power = d.power
	if is_instance_valid(r) and s.asked == key:
		r.add_child(Power.chip(s.power, 40))

func _best(id: String, limit: int) -> Array:
	var pool := G.sorted_heroes().filter(func(h): return G.hero_team(h) in ["", id])
	var bases := pool.map(G.hero_base)
	var best := []
	var score := -1
	for i in pool.size():
		for j in range(i + 1, pool.size()):
			for k in range(j + 1, pool.size()):
				if bases[i] == bases[j] or bases[i] == bases[k] or bases[j] == bases[k]:
					continue
				var x := [pool[i], pool[j], pool[k]]
				var cost := 0
				var v := 0
				for h in x:
					cost += int(G.get_cfg("heroes", h).command)
					v += G.hero_power(h)
				if cost <= limit and v > score:
					score = v
					best = x
	return best

## 选一队行事。field 为空时只选队伍（战役等）；为 {at, action, times} 时是大地图出征，
## action 收到（队伍，{stay, arrive}），并可由野外驻地接着出发。
## foe 为敌军战力，full 为真则按满编演武计；大地图上由所指地块自行查得。
func pick_team(heading: String, action: Callable, field := {}, foe := 0, full := false, rank := 0) -> void:
	var s := {"arrive": 0.0, "stay": false}
	var away := {}
	var strikes := []
	if not field.is_empty():
		var d = await G.req("map.view", {"q": field.at.q, "r": field.at.r, "radius": 0}, true)
		if d == null:
			return
		var post := Power.guard(d, field)
		foe = int(post.get("power", 0))
		rank = int(post.get("rank", 0))
		for m in d.marches:
			if m.playerId == G.player.id:
				away[m.teamId] = m
		for o in main.panels.guild.info.get("alliance", {}).get("orders", []) if G.player.allianceId != null else []:
			if float(o.get("strike", 0)) > G.now() and int(o.q) == int(field.at.q) and int(o.r) == int(field.at.r):
				strikes.append([float(o.strike), "军令 %s" % G.hour(o.strike)])
	var kind: String = field.get("action", "")
	var world: Node = main.screen if main.current == "world" else null
	# 与人为敌之举会摘下自家的免战牌，点将时先说明白
	var hostile := false
	if world != null and kind in ["gather", "siege", "raze", "scout", "rally"]:
		var h := Vector2i(int(field.at.q), int(field.at.r))
		var holder = world.cities.get(h, {}).get("allianceId")
		hostile = world._rel(h) == "enemy" or world.nodes.get(h, {}).get("playerId") != null and world.nodes[h].playerId != G.player.id or holder != null and holder != G.player.allianceId
	var sheet := UI.modal(heading, func(b):
		if kind == "scout":
			main.panels.mailbox.scout_levels(b)
		if hostile and main.panels.bag.shield().size() and not G.rookie():
			b.add_child(UI.label("当前处于免战状态，此操作将解除免战。", 30, Color("e08a72"), true))
		if G.player.teams.is_empty():
			b.add_child(UI.label("尚未编成队伍。", 32, UI.DIM))
			b.add_child(UI.button("前往编队", func(): team("1"), true))
			return
		# 约时与留驻是会战的讲究，初来乍到者先不必看
		if world != null and not kind in ["", "rally"] and G.keep() >= 5:
			b.add_child(UI.label("抵达时间", 28, UI.BRONZE))
			world._times(b, s, "arrive", "立即", strikes)
		for t in G.player.teams.values():
			_team_card(b, t, away.get(t.teamId, {}), field, func(): await action.callv([t.teamId, s] if not field.is_empty() else [t.teamId]), foe, full, rank)
		b.add_child(UI.label("从主城或营地出征时，会自动补满兵力。", 26, UI.DIM)), 0.55 if field.is_empty() else 0.86)
	if field.is_empty():
		return
	# 队伍在外归来，页上随即可点，不必关了重开
	var heard := func(what: String, data):
		if what == "march.update" and data.playerId == G.player.id:
			if data.status == "done":
				away.erase(data.teamId)
			else:
				away[data.teamId] = data
			if UI.top_modal() == sheet:
				UI.refresh_modal(true)
	G.pushed.connect(heard)
	sheet.tree_exiting.connect(func(): G.pushed.disconnect(heard))

func _team_card(b: Node, t: Dictionary, m: Dictionary, field: Dictionary, go: Callable, foe := 0, full := false, rank := 0) -> void:
	var v := UI.card(b)
	var war: bool = not field.is_empty() and not field.action in ["garrison", "scout"]
	var cost := int(G.cfg.rules.vigor.rookie if G.rookie() else G.cfg.rules.vigor.cost) * int(field.get("times", 1)) if war else 0
	var idle: bool = m.is_empty() or m.status == "stationed"
	if not field.is_empty():
		var where: String = "在主城" if m.is_empty() else "驻于 %s" % G.xy(m.to.q, m.to.r) if m.status == "stationed" else "行军中或忙碌中"
		var h := UI.row(v)
		h.add_child(UI.label(where, 28, UI.DIM if m.is_empty() else UI.BRONZE))
		UI.spacer(h)
		var eta := UI.label("", 27, UI.DIM)
		h.add_child(eta)
		if idle:
			_eta(eta, UI.col(v, 0), t, field)
		elif m.status in ["outbound", "returning"]:
			h.add_child(UI.countdown(m.start, m.end, "返回 " if m.status == "returning" else "抵达 "))
	var based: bool = m.is_empty() or m.get("base") != null
	var mine := int(t.get("full" if full else "ready" if based else "power", 0))
	if foe > 0:
		Power.versus(v, mine, foe)
		Power.hint(v, t, mine, foe, rank)
	else:
		v.add_child(Power.chip(mine, 34))
	var r := UI.row(v)
	for i in 3:
		var c := UI.col(r, 2)
		c.add_child(UI.hero_card(t.heroIds[i], Vector2(216, 268)))
		var stock := G.vigor(t.heroIds[i])
		c.add_child(UI.label("兵 %d" % int(t.troops[i]), 25, UI.DIM))
		if not field.is_empty():
			c.add_child(UI.label("体力 %d" % stock, 25, UI.DIM if stock >= cost else Color("d2705c")))
	var fit := not war or G.team_vigor(t) >= cost
	if not fit and idle and main.panels.bag.has("vigor") > 0:
		v.add_child(UI.button("使用壮行酒，全队体力 +%d（剩余 %d）" % [int(G.get_cfg("items", "vigor").value), main.panels.bag.has("vigor")], func(): await main.panels.bag.toast_to(t.teamId)))
	r.add_child(UI.button("第%s队\n出征" % t.teamId if fit else "第%s队\n体力不足" % t.teamId, func():
		# 主城与营地里的队伍先补员；驻在野外的，有多少兵便带多少
		var base: bool = m.is_empty() or (m.get("base") != null and int(m.base.q) == int(m.to.q) and int(m.base.r) == int(m.to.r))
		if (field.is_empty() or base) and not await G.refill(t.teamId):
			return
		await go.call(), true, idle and fit))

## 该队的路程，以及目的地的地利于它是好是坏。
func _eta(l: Label, geo: Node, t: Dictionary, field: Dictionary) -> void:
	var d = await G.req("march.plan", {"teamId": t.teamId, "q": field.at.q, "r": field.at.r}, true)
	if d != null and is_instance_valid(l):
		l.text = "无法通行" if d.seconds == null else "行军 %s" % UI.duration(G.ms(d.seconds))
		if main.current == "world" and not field.action in ["scout", "gather"]:
			main.screen._edges(geo, d.ground, 1 if field.action == "garrison" else 0, t.heroIds)
