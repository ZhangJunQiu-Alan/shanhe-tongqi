extends Node
## 大地图上的经营：屯田练兵、分城营寨、主城攻防、迁城与流浪。
var world
var main

func work(here: Dictionary, action: String) -> void:
	var s := {"n": "1"}
	var w: Dictionary = G.cfg.war.work[action]
	UI.modal("屯田" if action == "farm" else "练兵", func(b):
		var n := int(s.n)
		var t: Dictionary = world.tile(Vector2i(int(here.q), int(here.r)))
		b.add_child(UI.art("res://art/map/%s.png" % ("cart" if action == "farm" else "b_drum"), 200))
		if action == "farm":
			b.add_child(UI.label("士卒下田，得本地 %d 个时辰的产出，相邻己方领地各添四成。" % (int(w.hours) * n), 30, UI.TEXT, true))
		else:
			b.add_child(UI.label("就地操演，得阅历 %d。领地等级越高，所得越多。" % (int(t.level) * int(w.xp) * n), 30, UI.TEXT, true))
		UI.tabs(b, range(1, int(G.cfg.war.work.maxTimes) + 1).map(func(i): return [str(i), "%d 次" % i]), s.n, func(k): s.n = k)
		var cost: Dictionary = G.cfg.rules.vigor
		b.add_child(UI.label("历时 %s，每将耗体力 %d。" % [UI.duration(G.ms(w.seconds) * n), n * int(cost.rookie if G.rookie() else cost.cost)], 28, UI.DIM, true))
		b.add_child(UI.button("选择队伍", func(): world._march(here, action, n), true)), 0.6)

# ---- 分城与营寨 ----
func raise(here: Dictionary, level: int) -> void:
	UI.modal("筑城立寨", func(b):
		var mine: Array = world.holds.values().filter(func(x): return x.playerId == G.player.id)
		for k in G.cfg.war.holds:
			var n := mine.filter(func(x): return x.kind == k.id).size()
			var limit: int = k.keep.filter(func(x): return int(x) <= G.keep()).size()
			var v := UI.card(b)
			var r := UI.row(v, 16)
			r.add_child(UI.art("res://art/map/%s.png" % ("b_keep" if k.id == "branch" else "camp"), 170))
			var c := UI.col(r, 4)
			c.add_child(UI.label("%s   可建 %d 处" % [k.name, limit], 36))
			c.add_child(UI.label(k.note, 27, UI.DIM, true))
			c.add_child(UI.label("工期 %s   城防 %s   需 %d 级地" % [UI.duration(G.ms(k.seconds)), UI.num(k.hp), int(k.level)], 25, UI.BRONZE, true))
			v.add_child(UI.amounts(k.cost, true))
			var next: Array = k.keep.filter(func(x): return int(x) > G.keep())
			if limit == 0:
				v.add_child(UI.label("主城 %d 级后开放" % int(next[0]), 27, Color("d2705c")))
			v.add_child(UI.button("动工", func():
				if await G.req("hold.raise", here.merged({"kind": k.id})) != null:
					UI.close_all()
					UI.toast("工队已出发"), true, n < limit and level >= int(k.level) and UI.affordable(k.cost))), 0.8)

func hold(b: Node, x: Dictionary, here: Dictionary, rel: String) -> Array:
	var k := G.find(G.cfg.war.holds, x.kind)
	var mine: bool = x.playerId == G.player.id
	var v := UI.card(b, UI.RED if rel == "enemy" else UI.GREEN)
	var r := UI.row(v, 18)
	r.add_child(UI.art("res://art/map/%s.png" % ("b_keep" if x.kind == "branch" else "camp"), 170))
	var c := UI.col(r, 4)
	c.add_child(UI.label("%s · %d级" % [x.name, int(x.level)], 36, Color("f3dfae")))
	c.add_child(UI.label("%s的%s" % [x.ownerName, k.name], 28, UI.DIM))
	c.add_child(UI.label("城防 %s / %s" % [UI.num(x.hp), UI.num(int(k.hp) * int(x.level))], 28, UI.BRONZE))
	var raising: bool = float(x.end) > G.now()
	if raising:
		c.add_child(UI.countdown(x.start, x.end, "营造中 "))
	if rel == "enemy":
		if float(x.calm) > G.now():
			b.add_child(UI.countdown(float(x.calm) - G.ms(G.cfg.war.home.calmHours * 3600), x.calm, "新遭战事，休养尚余 "))
		else:
			return _assault(b, here, x.name)
	elif mine:
		if int(x.level) < int(k.maxLevel):
			var cost := {}
			for i in k.cost:
				cost[i] = int(k.cost[i]) * (int(x.level) + 1)
			v.add_child(UI.amounts(cost, true))
			var need := int(x.level) * 3 + 7
			v.add_child(UI.button("扩建" if G.keep() >= need else "扩建（主城 %d 级）" % need, func():
				if await G.req("hold.upgrade", here) != null:
					UI.close_all(), true, not raising and G.keep() >= need and UI.affordable(cost)))
		return [["abandon", "拆除", func():
			if await G.req("hold.remove", here) != null:
				UI.close_all()]]
	return []

## 攻打城寨：独自出征，或召集盟友。
func _assault(b: Node, here: Dictionary, title_: String) -> Array:
	var near: bool = world._adjacent(Vector2i(int(here.q), int(here.r)))
	if not near:
		b.add_child(UI.label("须先占得与之相接的领地。", 28, Color("d2705c"), true))
	if G.keep() < 8:
		b.add_child(UI.label("主城 8 级后可攻打他人城寨。", 28, Color("d2705c"), true))
	var out := [["occupy", "攻城", func(): world._march(here, "siege"), true, near and G.keep() >= 8]]
	if world._officer():
		out.append(["order", "发起集结", func(): world._engine(here, title_), false, near])
	return out

# ---- 主城 ----
func home(b: Node, here: Dictionary, rel: String, d: Dictionary) -> Array:
	var v := UI.card(b, UI.BRONZE)
	var force := UI.row(v, 10)
	force.add_child(UI.label("战力", 30, UI.BRONZE))
	force.add_child(Power.chip(d.get("power", 0), 40))
	if d.hp == null:
		v.add_child(UI.label("烟幕四合，看不出城防虚实。", 32, UI.BRONZE))
	else:
		v.add_child(UI.label("城防 %s / %s" % [UI.num(d.hp), UI.num(d.max)], 32, UI.BRONZE))
		v.add_child(UI.bar(float(d.hp), float(d.max), 14))
	v.add_child(UI.label("城防每时自复 %d%%。归零即失守：失一成库存，臣服于人二十四小时，领地不失。" % int(G.cfg.war.home.regen), 27, UI.DIM, true))
	var lord = d.vassal
	if lord != null:
		v.add_child(UI.label("臣服于 %s" % Lang.say(lord.name), 30, Color("d2705c")))
		v.add_child(UI.countdown(float(lord.until) - G.ms(G.cfg.war.home.vassalHours * 3600), lord.until, "解除尚余 "))
	elif float(d.calm) > G.now():
		v.add_child(UI.countdown(float(d.calm) - G.ms(G.cfg.war.home.calmHours * 3600), d.calm, "休养尚余 "))
	var ward = d.get("shield")
	var calm := float(ward.from) if ward != null else float(d.protectedUntil)
	if calm > G.now():
		v.add_child(UI.countdown(calm - G.ms(G.cfg.map.protectionHours * 3600), calm, "新手保护尚余 "))
	if ward != null:
		v.add_child(UI.countdown(ward.from, ward.until, "免战牌高悬，尚余 ") if calm <= G.now() else UI.label("其后接续免战 %s" % UI.duration(float(ward.until) - calm), 27, UI.BRONZE))
	var brace = d.brace
	if brace != null and float(brace.until) > G.now():
		if float(brace.from) > G.now():
			v.add_child(UI.countdown(float(brace.from) - G.ms(G.cfg.war.brace.prepMinutes * 60), brace.from, "闭门整备，坚守尚余 "))
		else:
			v.add_child(UI.countdown(brace.from, brace.until, "坚守中，尚余 "))
	if rel == "enemy":
		if G.season.phase == G.cfg.season.phases[0].name:
			b.add_child(UI.label("开荒期内不可攻打主城。", 28, Color("d2705c"), true))
		elif float(d.protectedUntil) <= G.now() and float(d.calm) <= G.now():
			return _assault(b, here, d.name) + [["scout", "侦察", func(): world._march(here, "scout")]]
		return [["scout", "侦察", func(): world._march(here, "scout")]]
	if d.id != G.player.id:
		var near := [["move", "迁来近旁", func(): main.panels.bag.preview("move_ally", here)]] if main.panels.bag.has("move_ally") > 0 and _mate(d.id) else []
		if lord != null:
			b.add_child(UI.label("击退留守的敌军，便可为盟友解围。", 28, UI.DIM, true))
			return [["occupy", "解围", func(): world._march(here, "relieve"), true], ["garrison", "协防驻守", func(): world._march(here, "garrison")]] + near
		return [["garrison", "协防驻守", func(): world._march(here, "garrison"), true]] + near
	if lord != null:
		var cost := {}
		for k in ["food", "wood", "stone", "iron"]:
			cost[k] = int(G.cfg.war.home.ransom) * G.keep()
		v.add_child(UI.amounts(cost, true))
		v.add_child(UI.button("献资赎回", func():
			if await G.req("vassal.ransom") != null:
				UI.close_all()
				world._tile_panel()
				UI.toast("已脱离臣服"), true, UI.affordable(cost)))
	var c: Dictionary = G.cfg.war.brace
	b.add_child(UI.label("坚守：召回诸军闭门，%d 分钟后起四面城门紧闭 %d 小时，其间不可出兵，也无人能攻入。" % [int(c.prepMinutes), int(c.hours)], 27, UI.DIM, true))
	var bag: Node = main.panels.bag
	var out := []
	if ward == null and ["truce8", "truce24", "truce72"].any(func(k): return bag.has(k) > 0):
		out.append(["truce8", "免战", func(): bag.open("ward")])
	if float(d.hp) < float(d.max) and bag.has("mortar") > 0:
		v.add_child(UI.button("修城（夯土灰浆余 %d）" % bag.has("mortar"), func():
			if await bag.use("mortar", {}, "城墙已修葺") != null:
				UI.close_all()
				world._tile_panel()))
	if ["move_wild", "move_ally", "move_any"].any(func(k): return bag.has(k) > 0):
		out.append(["move_wild", "迁城", func(): bag.open("move")])
	return out + [["garrison", "闭门坚守", func():
		if await G.req("city.brace") != null:
			UI.close_all()
			world._tile_panel()
			UI.toast("号令已下，诸门将闭"), false, brace == null or float(brace.until) + G.ms(c.restHours * 3600) <= G.now()], ["abandon", "弃城流浪", _wander]]

func _mate(id: String) -> bool:
	return main.panels.guild.info.get("alliance", {}).get("roles", {}).has(id)

func move(here: Dictionary) -> void:
	var m: Dictionary = G.cfg.war.move
	var cost := {"coin": int(m.coin) * G.keep()}
	var next := float(G.player.get("moved", 0)) + G.ms(m.hours * 3600)
	UI.modal("迁城", func(b):
		b.add_child(UI.art("res://art/map/home2.png", 200))
		b.add_child(UI.label("举城迁往（%d，%d）。旧址留作领地，城中一切照旧。须先召回全部队伍，每日至多一次。" % [int(here.q), int(here.r)], 30, UI.TEXT, true))
		b.add_child(UI.amounts(cost, true))
		if next > G.now() and float(G.player.get("moved", 0)) > 0:
			b.add_child(UI.countdown(next - G.ms(m.hours * 3600), next, "再次迁城尚余 "))
		b.add_child(UI.button("启程", func():
			if await G.req("map.move", here) != null:
				UI.close_all()
				world._last_center.x = -999
				UI.toast("新城已立"), true, UI.affordable(cost) and (next <= G.now() or float(G.player.get("moved", 0)) == 0))), 0.55)

func _wander() -> void:
	UI.modal("弃城流浪", func(b):
		b.add_child(UI.label("放弃全部领地、分城与营寨，在出生州另择一地重来。建筑、武将、兵马与库存都随你走。", 31, UI.TEXT, true))
		b.add_child(UI.label("落脚后得 %d 小时保护，并有乡里接济物资。七日之内只能如此一次。" % int(G.cfg.map.protectionHours), 28, UI.BRONZE, true))
		b.add_child(UI.button("就此离去", func():
			if await G.req("map.wander") != null:
				UI.close_all()
				world._center(G.player.home)
				world._last_center.x = -999
				UI.toast("天地虽大，自有容身之处"), true)), 0.5)
